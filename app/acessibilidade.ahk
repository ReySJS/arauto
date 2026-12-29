#Requires AutoHotkey v2.0 64-bit

; acessibilidade: acha os botões do app do Claude pelo nome, com a UI Automation (o recurso dos leitores de tela), e os
; aciona sem mexer no mouse. É o caminho principal; quando um botão não aparece por aqui, vale o de botoes.ahk (imagem,
; cor e OCR). Funciona em qualquer escala de tela para o que está na tabela CentralNames.
;
; O app só monta a lista de botões depois do primeiro pedido, e a lista muda: a primeira consulta costuma vir vazia.
; Por isso ReadyFor() repete até a página aparecer, e quem chama repete a busca com limite de tempo.
; Se a mesma busca der mais de um botão, nada é acionado. Os identificadores internos do app mudam e não são usados.

; ============================== CONFIGURAÇÃO ==============================

; Nomes por idioma do app. Só entram nomes vistos no app real; outro idioma é mais uma linha igual a esta.
; Português: conferido no app 20.3155.2.0. Inglês: ainda sem fonte, então o app em inglês usa imagem e OCR.
;   voice       botão de voz                dictate   fica logo à esquerda dele
;   hangUp      no lugar do de voz durante uma chamada, também no rascunho de uma sessão nova
;   more        antes do título: "⋯" da sessão, no topo e em cada linha da barra lateral
;   hideSidebar só existe com a barra aberta (o nome com ela fechada não é conhecido)
;   environment antes do nome do ambiente, embaixo do campo de mensagem
global CentralNames := Map(
    "português", {voice: "Falar com o Claude", hangUp: "Encerrar chamada", dictate: "Ditar", more: "Mais opções para ", hideSidebar: "Ocultar barra lateral", environment: "Ambiente: "}
)

global CentralPageTimeout := 4000    ; espera a página aparecer na primeira consulta (ms)
global CentralPageRetry   := 10000   ; se não apareceu, só tenta de novo depois disto (ms)

; ==========================================================================

; Os mesmos métodos públicos do CentralScreenFinder. Um alvo achado aqui traz também o elemento, para o Press.
class CentralAccessibilityFinder extends CentralScreenFinder {
    static TYPES := Map(50000, "botão", 50031, "botão duplo", 50011, "item de menu", 50007, "item de lista")
    static INVOKE := 10000, EXPAND := 10005
    uia := 0, ready := 0, waitUntil := 0, lastNote := ""

    Voice(hwnd) {
        button := this.One(hwnd, "voz", (b, n) => b.invoke && b.name == n.voice)
        return button == "" ? super.Voice(hwnd) : button
    }

    HangUp(hwnd) => this.One(hwnd, "encerrar chamada", (b, n) => b.invoke && b.name == n.hangUp) || false

    SessionMenu(hwnd) {
        button := this.One(hwnd, "menu da sessão", (b, n) => b.expand && b.top && InStr(b.name, n.more, true) = 1)
        return button == "" ? super.SessionMenu(hwnd) : button
    }

    SidebarToggle(hwnd) {
        button := this.One(hwnd, "barra lateral", (b, n) => b.expand && b.name == n.hideSidebar)
        return button == "" ? super.SidebarToggle(hwnd) : button
    }

    SidebarOpen(hwnd) => !!(this.One(hwnd, "barra lateral", (b, n) => b.expand && b.name == n.hideSidebar))

    ; O "⋯" de cada linha leva o título da sessão. O clique é no corpo da linha, à esquerda dele.
    SidebarRow(hwnd, title) {
        row := this.One(hwnd, "linha da barra lateral", (b, n) => b.expand && !b.top && b.name == n.more title)
        if row == ""
            return super.SidebarRow(hwnd, title)
        return row ? {x: row.x - 7 * row.w, y: row.y} : false
    }

    ; O texto dos chips continua vindo do OCR. Onde houver um único botão de ambiente embaixo do texto, ele é o alvo.
    DraftChips(hwnd, voice, labels) {
        found := super.DraftChips(hwnd, voice, labels)
        for button in this.Buttons(hwnd)   ; what the OCR did not read
            for label in labels
                if !found.Has(label) && button.usable && Abs(button.y - voice.y) < CentralPx(CentralChipRowBottom, hwnd)
                    && (InStr(button.name, CentralZeroLabel) && label = CentralZeroLabel || this.IsEnvironment(button.name, label))
                    found[label] := button
        if beside := this.BesideZero(hwnd)
            for label in labels
                if label != CentralZeroLabel && CentralNameHolds(beside.name, label) = "certo"
                    found[label] := beside
        for label, chip in found {
            point := chip   ; a loop variable cannot be read inside the function below
            button := this.One(hwnd, "ambiente", (b, n) => b.expand && InStr(b.name, n.environment, true) = 1
                && Abs(point.x - b.x) <= b.w / 2 + 4 && Abs(point.y - b.y) <= b.h / 2 + 4)
            if button
                found[label] := button
        }
        return found
    }

    IsEnvironment(name, label) {
        for language, names in CentralNames
            if name == names.environment label
                return true
        return false
    }

    ; Na linha do botão do ambiente, qualquer elemento com o texto; um pouco mais longe, só um seletor que o mostre.
    Chosen(hwnd, chip, label) {
        if this.ListState(chip) = 1   ; the open list shows the same text
            return false
        edge := this.SidebarEdge(hwnd), row := Max(CentralPx(14, hwnd), chip.HasOwnProp("h") ? chip.h // 2 : 0)
        for b in this.Everything(hwnd)
            if b.usable && b.x > edge && InStr(b.name, label) && (Abs(b.y - chip.y) <= row || b.expand && Abs(b.y - chip.y) <= CentralPx(120, hwnd))
                return true
        return super.Chosen(hwnd, chip, label)
    }

    ; Prova só com tudo explicado: o botão de adicionar repositório está na linha e nada nela tem nome desconhecido, que
    ; poderia ser um repositório. A-CONFIRMAR-NO-APP: esse botão foi visto numa sessão aberta, não no rascunho.
    NoRepository(hwnd, chip) {
        adds := false
        for b in this.Row(hwnd, chip) {
            if b.name = "" || Abs(b.x - chip.x) < 6
                continue
            text := CentralListName(b.name)
            if text = "Adicionar repositório" || text = "Selecionar repositório"
                adds := true
            else if InStr(text, "[oculto") && !RegExMatch(b.name, "i)^(claude )?(opus|sonnet|haiku|fable) [\d.]+$")
                return false
        }
        return adds
    }

    RowButtons(hwnd, chip) {
        found := []
        for b in this.Row(hwnd, chip) {
            if !b.expand || Abs(b.x - chip.x) < 6 || CentralListName(b.name) = "Adicionar" || RegExMatch(b.name, "i)\b(opus|sonnet|haiku|fable)\b")
                continue
            at := found.Length + 1
            while at > 1 && Abs(found[at - 1].x - chip.x) > Abs(b.x - chip.x)
                at--
            found.InsertAt(at, b)   ; nearest first
        }
        return found
    }

    Row(hwnd, chip) {
        found := [], edge := this.SidebarEdge(hwnd)
        for b in this.Everything(hwnd)
            if b.usable && b.x > edge && b.h < CentralPx(60, hwnd) && Abs(b.y - chip.y) <= CentralPx(14, hwnd)
                found.Push(b)
        return found
    }

    ; Todos os tipos de elemento, também os das janelas próprias (popups) e os vizinhos do que está com o foco.
    Everything(hwnd, popups := "") {
        if !this.ReadyFor(hwnd)
            return []
        try all := this.Read_(hwnd, 0)
        catch as err {
            this.Note("Leitura da janela falhou: " this.Short(err))
            return []
        }
        if popups {
            seen := Map()
            for b in all
                seen[b.key] := 1
            for popup in popups
                try for b in this.Read_(popup.hwnd, 0)
                    b.popup := true, seen[b.key] := 1, all.Push(b)
            try for b in this.AroundFocus(hwnd)
                if !seen.Has(b.key)
                    seen[b.key] := 1, all.Push(b)
        }
        return all
    }

    ; O pai do elemento com foco, com tudo dentro: uma lista pode ficar fora da árvore da janela.
    AroundFocus(hwnd) {
        ComCall(8, this.uia, "ptr*", element := ComValue(13, 0))                   ; GetFocusedElement
        ComCall(20, element, "int*", &pid := 0)                                    ; get_CurrentProcessId
        if pid != WinGetPID(hwnd)
            return []
        ComCall(14, this.uia, "ptr*", walker := ComValue(13, 0))                   ; get_ControlViewWalker
        ComCall(3, walker, "ptr", element, "ptr*", &p := 0)                        ; GetParentElement
        return p ? this.Read_(hwnd, 0, ComValue(13, p)) : []
    }

    Focused(hwnd) {
        try {
            ComCall(12, this.uia, "ptr", this.Cache(true), "ptr*", element := ComValue(13, 0))   ; GetFocusedElementBuildCache
            ComCall(20, element, "int*", &pid := 0)
            WinGetPos(&wx, &wy, &ww, &wh, hwnd)
            if pid = WinGetPID(hwnd) {
                b := this.Describe(element, wx, wy, ww, wh, 0), b.key := this.Key(element, b)
                return b
            }
        }
        return ""
    }

    ListState(button) {
        if !button.HasOwnProp("element") || !button.expand
            return ""
        try {
            ComCall(5, this.Pattern(button, CentralAccessibilityFinder.EXPAND, "{619BE086-1F4E-4EE4-BAFA-210128738730}"), "int*", &state := 0)
            return state
        }
        return ""
    }

    FocusOn(button) {
        if !button.HasOwnProp("element")
            return false
        try {
            ComCall(3, button.element)                                             ; SetFocus
            Sleep(150)
            ComCall(8, this.uia, "ptr*", focused := ComValue(13, 0))               ; GetFocusedElement
            ComCall(3, this.uia, "ptr", button.element, "ptr", focused, "int*", &same := 0)   ; CompareElements
            return !!same
        }
        return false
    }

    ; O "⋯" de cada sessão fica na ponta direita da linha: o mais à direita marca o fim da barra.
    SidebarEdge(hwnd) {
        edge := 0
        for b in this.Buttons(hwnd)
            for language, names in CentralNames
                if b.usable && !b.top && InStr(b.name, names.more, true) = 1
                    edge := Max(edge, b.x + b.w)
        return edge
    }

    ; Com uma pasta ou um repositório, o rascunho tem um botão só, "Ambiente: <nome>", que abre a lista de tudo. Com "Começar do
    ; zero" escolhido são dois: um que termina em "Começar do zero" e, logo à direita, outro que não começa por "Ambiente: "
    ; (visto no app 20.3155.2.0; o texto inteiro dele ainda não é conhecido). Devolve esse outro, ou false.
    BesideZero(hwnd) {
        zeros := [], edge := this.SidebarEdge(hwnd)
        for b in this.Buttons(hwnd)
            if b.usable && b.expand && !b.top && b.x > edge && RegExMatch(CentralBare(b.name), "\Q" CentralZeroLabel "\E$")
                zeros.Push(b)
        if zeros.Length != 1
            return false
        zero := zeros[1], best := false
        for b in this.Row(hwnd, zero)
            if b.expand && b.name != "" && b.x > zero.x + 6 && (!best || b.x < best.x)
                best := b
        gap := best ? best.x - best.w / 2 - zero.x - zero.w / 2 : 0
        if !best || gap > CentralPx(40, hwnd) || CentralListName(best.name) = "Adicionar" || RegExMatch(best.name, "i)\b(opus|sonnet|haiku|fable)\b")
            return false
        return best
    }

    ; "Ambiente: Nuvem" foi visto numa sessão aberta e "Ambiente: <nome do ambiente>" no rascunho; label traz o que vier depois de "Ambiente: ", e quem chama decide.
    ; full é o nome inteiro do botão. loose: não dá para ter certeza de que label é o nome do ambiente, e quem confirma é a pessoa.
    EnvironmentChip(hwnd, voice, names) {
        prefix := ""
        button := this.One(hwnd, "ambiente do rascunho", (b, n) => b.expand && InStr(b.name, n.environment, true) = 1 && (prefix := n.environment) != "")
        if button {
            button.label := Trim(SubStr(button.name, StrLen(prefix) + 1)), button.full := button.name, button.loose := false
            return button
        }
        if button == false
            return false
        if button := this.BesideZero(hwnd) {
            button.full := button.name, button.loose := true, button.label := CentralBare(RegExReplace(button.name, "^.*:\s+"))
            for sure in ["certo", "talvez"]
                for name in names
                    if button.loose && CentralNameHolds(button.name, name) = sure {
                        button.label := name, button.loose := sure != "certo"
                        return button
                    }
            return button
        }
        return super.EnvironmentChip(hwnd, voice, names)
    }

    ; Aciona pelo próprio botão. Sem elemento (achado por imagem ou OCR), clica.
    Press(target) {
        if !target.HasOwnProp("element")
            return super.Press(target)
        try {
            if target.invoke
                ComCall(3, this.Pattern(target, CentralAccessibilityFinder.INVOKE, "{FB377FBE-8EA6-46D5-9C73-6499642D3059}"))   ; Invoke
            else {
                pattern := this.Pattern(target, CentralAccessibilityFinder.EXPAND, "{619BE086-1F4E-4EE4-BAFA-210128738730}")
                ComCall(5, pattern, "int*", &state := 0)       ; get_CurrentExpandCollapseState: 0 collapsed
                ComCall(state = 0 ? 3 : 4, pattern)            ; Expand, Collapse
            }
            CentralLog("Acionado pelo nome")
        } catch as err   ; may have worked all the same: never a second action here, the caller checks the screen
            CentralLog("Acionar pelo nome deu erro: " this.Short(err))
        Sleep(300)
    }

    Pattern(target, id, iid) {
        ComCall(16, target.element, "int", id, "ptr*", &p := 0)   ; GetCurrentPattern
        if !p
            throw Error("o botão não aceita a ação")
        return ComObjQuery(ComValue(13, p), iid)
    }

    ; O único botão que atende ao teste; false se houver mais de um; "" se nenhum, para tentar a reserva.
    One(hwnd, what, test) {
        found := []
        for b in this.Buttons(hwnd)
            for language, names in CentralNames
                if b.usable && test(b, names)
                    found.Push(b)
        if found.Length > 1 {
            this.Note(what ": " found.Length " candidatos, não aciono nenhum")
            return false
        }
        if found.Length
            return found[1]
        this.Note(what ": não achei pelo nome, vou pela imagem ou pelo texto")
        return ""
    }

    Note(text) {
        if text != this.lastNote
            CentralLog(this.lastNote := text)
    }

    ; ---------- leitura ----------

    Buttons(hwnd) {
        if !this.ReadyFor(hwnd)
            return []
        try return this.Read_(hwnd, [50000, 50031])
        catch as err {
            this.Note("Leitura dos botões falhou: " this.Short(err))
            return []
        }
    }

    ; A página já aparece? Os botões da moldura (minimizar, fechar) não contam.
    ReadyFor(hwnd) {
        if this.ready = hwnd
            return true
        if A_TickCount < this.waitUntil || !WinExist(hwnd)
            return false
        deadline := A_TickCount + CentralPageTimeout
        loop {
            unknown := 0
            try {
                if !this.uia
                    this.uia := ComObject("{ff48dba4-60ef-4201-aa87-54103eef594e}", "{30cbe57d-d9d0-452a-ab13-7ac5ac4825ee}")
                for b in this.Read_(hwnd, [50000]) {
                    unknown += b.usable && b.name != ""
                    for language, names in CentralNames
                        if b.name == names.hideSidebar || b.name == names.dictate || InStr(b.name, names.more, true) = 1 {
                            this.ready := hwnd, this.lastNote := "", this.foreign := false
                            CentralLog("Botões do app visíveis pelo nome")
                            return true
                        }
                }
            } catch as err {
                this.Note("UI Automation não respondeu: " this.Short(err))
                break
            }
            if A_TickCount >= deadline
                break
            Sleep(300)
        }
        this.waitUntil := A_TickCount + CentralPageRetry
        ; Many buttons, none known: another language, or the interface changed. The frame has 3 or 4 of its own.
        if unknown > 7 && !this.foreign
            this.foreign := true, CentralNote("nenhum botão com nome conhecido")
        this.Note("Botões do app não apareceram pelo nome, vou pela imagem e pelo texto")
        return false
    }

    ; Method numbers are the positions in UIAutomationClient.h.
    ; types 0: every element, with the details the lista.ahk needs. root: another element to read, in place of the window.
    Read_(hwnd, types, root := 0) {
        uia := this.uia, window := root
        if !root
            ComCall(6, uia, "ptr", hwnd, "ptr*", window := ComValue(13, 0))        ; ElementFromHandle
        cache := this.Cache(!types), condition := 0
        if !types
            ComCall(21, uia, "ptr*", condition := ComValue(13, 0))                 ; CreateTrueCondition
        else for type in types {
            value := Buffer(24, 0)                                                 ; VARIANT, VT_I4; by address on x64
            NumPut("ushort", 3, value, 0), NumPut("int", type, value, 8)
            ComCall(23, uia, "int", 30003, "ptr", value, "ptr*", one := ComValue(13, 0))   ; CreatePropertyCondition
            if condition
                ComCall(28, uia, "ptr", condition, "ptr", one, "ptr*", both := ComValue(13, 0)), condition := both   ; CreateOrCondition
            else
                condition := one
        }
        ComCall(8, window, "int", 4, "ptr", condition, "ptr", cache, "ptr*", &p := 0)   ; FindAllBuildCache, descendants
        items := []
        if !p
            return items
        list := ComValue(13, p)
        ComCall(3, list, "int*", &count := 0)                                      ; get_Length
        WinGetPos(&wx, &wy, &ww, &wh, hwnd)
        strip := CentralPx(CentralTopStripPx, hwnd)
        loop count {
            ComCall(4, list, "int", A_Index - 1, "ptr*", element := ComValue(13, 0))   ; GetElement
            items.Push(b := this.Describe(element, wx, wy, ww, wh, strip))
            if !types {
                b.select := this.Has(element, 30036), b.toggle := this.Has(element, 30041), b.chosen := b.select && this.Has(element, 30079)
                b.key := this.Key(element, b)
            }
        }
        return items
    }

    Cache(details) {
        ComCall(20, this.uia, "ptr*", cache := ComValue(13, 0))                    ; CreateCacheRequest
        for id in [30001, 30003, 30005, 30010, 30022, 30031, 30028]                ; rect, type, name, enabled, offscreen, invoke, expand
            ComCall(3, cache, "int", id)                                           ; AddProperty
        if details
            for id in [30000, 30036, 30041, 30079]                                 ; runtime id, selection item, toggle, selected
                ComCall(3, cache, "int", id)
        return cache
    }

    Describe(element, wx, wy, ww, wh, strip) {
        ComCall(53, element, "int*", &type := 0), ComCall(55, element, "ptr*", &name := 0)
        ComCall(60, element, "int*", &enabled := 0), ComCall(70, element, "int*", &offscreen := 0)
        ComCall(75, element, "ptr", rect := Buffer(16, 0))
        x := NumGet(rect, 0, "int"), y := NumGet(rect, 4, "int"), w := NumGet(rect, 8, "int") - x, h := NumGet(rect, 12, "int") - y
        b := {element: element, type: type, x: x + w // 2, y: y + h // 2, w: w, h: h, name: "", top: y + h // 2 < wy + strip, popup: false}
        if name
            b.name := StrGet(name, "UTF-16"), DllCall("oleaut32\SysFreeString", "ptr", name)
        b.usable := enabled && !offscreen && w > 4 && h > 4 && b.x > wx && b.x < wx + ww && b.y > wy && b.y < wy + wh
        b.invoke := this.Has(element, 30031), b.expand := this.Has(element, 30028)
        return b
    }

    Has(element, property) {
        ComCall(12, element, "int", property, "ptr", value := Buffer(24, 0))       ; GetCachedPropertyValue
        yes := NumGet(value, 0, "ushort") = 11 && NumGet(value, 8, "short")
        DllCall("oleaut32\VariantClear", "ptr", value)
        return !!yes
    }

    ; O que identifica o elemento enquanto ele existir.
    Key(element, b) {
        ComCall(12, element, "int", 30000, "ptr", value := Buffer(24, 0)), key := ""
        if NumGet(value, 0, "ushort") = 0x2003 && (list := NumGet(value, 8, "ptr"))   ; VT_ARRAY of VT_I4
            loop NumGet(list, 24, "uint")
                key .= NumGet(NumGet(list, 16, "ptr"), (A_Index - 1) * 4, "int") "."
        DllCall("oleaut32\VariantClear", "ptr", value)
        return key != "" ? key : b.type "|" b.name "|" b.x "|" b.y
    }

    Short(err) => SubStr(RegExReplace(err.Message, "\s+", " "), 1, 90)

    ; ---------- nomes para completar a tabela ----------

    ; Vai para o diagnóstico que a pessoa pode copiar. Guarda os nomes de interface na tela neste momento (menu_da_sessao, em_chamada...). Só palavras comuns em
    ; interfaces, sem a barra lateral e sem nada que contenha o título de uma sessão.
    NoteNames(hwnd, moment) {
        try {
            if !this.ReadyFor(hwnd) && !this.foreign
                return
            elements := this.Read_(hwnd, [50000, 50031, 50011, 50007]), titles := [CentralSessionName(WinGetTitle(hwnd))], edge := 0
            if titles[1] = "Claude"   ; a draft: that is the app, not a session, and it would hide "Falar com o Claude"
                titles := []
            for b in elements
                for language, names in CentralNames
                    if InStr(b.name, names.more, true) = 1 {
                        titles.Push(SubStr(b.name, StrLen(names.more) + 1))
                        if !b.top
                            edge := Max(edge, b.x + b.w)
                    }
            seen := Map(), text := "", chip := ""
            for b in elements
                for language, names in CentralNames
                    if b.usable && b.expand && InStr(b.name, names.environment, true) = 1
                        chip := b
            if !chip
                chip := this.BesideZero(hwnd) || ""
            for b in elements   ; beside the environment there may be a repository: there only the texts known one by one
                if b.usable && !(b.x < edge && !b.top) && (name := chip && Abs(b.y - chip.y) <= CentralPx(14, hwnd) ? CentralListName(b.name) : CentralInterfaceName(b.name, titles)) != "" && !seen.Has(name "|" b.type) {
                    seen[name "|" b.type] := 1
                    text .= (text = "" ? "" : "; ") name " (" CentralAccessibilityFinder.TYPES[b.type] (b.invoke ? ", Invoke" : "") (b.expand ? ", ExpandCollapse" : "") ")"
                }
            WritePairs(CentralNamesFile, Map(moment, text))
        } catch as err
            CentralLog("Nomes não guardados: " this.Short(err))
    }
}

; O nome do ambiente dentro do nome de um botão: "certo" quando é tudo ou está separado do resto por pontuação, "talvez" quando só
; um espaço os separa (pode ser o fim ou o começo de outro nome, maior) e "" quando não está.
CentralNameHolds(full, name) {
    full := CentralBare(full), quoted := "\Q" name "\E"
    if name = "" || InStr(name, "\E")
        return ""
    if full == name || RegExMatch(full, "(*UCP)[:;,(\[\x{2013}\x{2014}\x{B7}]\s*" quoted "$") || RegExMatch(full, "(*UCP)^" quoted "\s*[:;,(\x{2013}\x{2014}\x{B7}]")
        return "certo"
    return RegExMatch(full, "(*UCP)(?<![\w-])" quoted "$") || RegExMatch(full, "(*UCP)^" quoted "(?![\w-])") ? "talvez" : ""
}

; O nome que pode ser guardado, ou "". Do ambiente e das sessões fica só o começo, que é da interface.
CentralInterfaceName(name, titles) {
    for language, names in CentralNames {
        if InStr(name, names.more, true) = 1
            return names.more "(título)"
        if InStr(name, names.environment, true) = 1 && SubStr(name, StrLen(names.environment) + 1) != CentralCloudLabel
            return names.environment "(nome)"
    }
    return CentralIsInterfaceName(name, titles) ? Trim(RegExReplace(name, "\s+", " ")) : ""
}

; Todas as palavras são comuns em interfaces e o nome não contém nenhum dos títulos.
CentralIsInterfaceName(name, titles) {
    static words := "|a|o|as|os|de|da|do|das|dos|e|em|no|na|para|por|com|um|uma|ao|à|claude|"
        . "|abrir|fechar|enviar|nova|novo|sessão|conversa|mais|opções|voz|usar|modo|mensagem|barra|lateral|copiar|parar|adicionar|configurações|buscar|procurar|voltar|avançar|"
        . "|minimizar|maximizar|restaurar|iniciar|começar|zero|encerrar|terminar|sair|chamada|ligar|desligar|microfone|mudo|botão|menu|janela|aba|painel|página|lista|ações|opção|"
        . "|ativar|desativar|silenciar|reativar|som|áudio|falar|ouvir|ditar|ditado|conversar|pausar|continuar|retomar|cancelar|confirmar|salvar|editar|excluir|apagar|remover|renomear|"
        . "|pasta|executar|executando|onde|atual|trocar|selecionado|selecionada|remoto|mudar|nome|fixar|desafixar|arquivar|desarquivar|compartilhar|link|anexar|arquivo|arquivos|mostrar|ocultar|exibir|expandir|recolher|tudo|interromper|resposta|"
        . "|selecionar|escolher|alterar|modelo|esforço|ambiente|ambientes|nuvem|local|repositório|"
        . "|open|close|send|new|session|conversation|chat|more|options|for|voice|use|mode|message|sidebar|copy|stop|add|settings|search|back|forward|minimize|maximize|restore|"
        . "|start|scratch|from|end|exit|leave|call|microphone|mute|unmute|button|window|tab|panel|page|list|actions|turn|on|off|sound|audio|talk|speak|listen|dictate|dictation|"
        . "|pause|resume|cancel|confirm|save|edit|delete|remove|rename|name|pin|unpin|archive|unarchive|share|attach|file|files|show|hide|expand|collapse|all|response|select|"
        . "|choose|change|model|effort|environment|environments|cloud|repository|to|the|with|your|"
    name := Trim(RegExReplace(name, "\s+", " "))
    if name = "" || StrLen(name) > 60 || RegExMatch(name, "[\d@/\\]")
        return false
    for title in titles
        if title != "" && InStr(name, title)
            return false
    for word in StrSplit(Trim(RegExReplace(StrLower(name), "[^\p{L}]+", " ")), " ")
        if !InStr(words, "|" word "|")
            return false
    return true
}
