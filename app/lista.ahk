#Requires AutoHotkey v2.0 64-bit

; lista: abre um menu ou seletor do app do Claude e acha um item nele, sem supor onde a lista aparece nem de que tipo
; são os itens. Compara o que havia antes com o que surgiu depois: elementos novos na janela, janelas novas do app e a
; parte da imagem que mudou. O OCR é a última leitura, primeiro nessas áreas e depois acima e abaixo do botão.
;
; Ordem para abrir: pelo nome, com um clique, pelo teclado. Antes de cada ação confere se a lista já não abriu, porque o
; mesmo botão também fecha. Uma lista aberta que não se deixa ler não é acionada de novo.
; Tudo que foi tentado e visto vai para o diagnóstico, sem nenhum nome que não seja texto conhecido da interface.

global CentralListOpenTime := 2500   ; espera a lista aparecer depois de cada ação (ms)
global CentralListNearPx   := 420    ; altura lida pelo OCR acima e abaixo do botão, quando nada indica onde a lista está
global CentralHiddenName := ""       ; o ambiente do rascunho, para o diagnóstico o trocar por "(nome)"
global CentralGridPx       := 8      ; a imagem da janela é comparada em quadrados deste tamanho

; Textos de interface que podem aparecer inteiros no diagnóstico; dos outros sai só a forma: ver CentralListName.
global CentralKnownTexts := ["Começar do zero", "Nuvem", "Local", "SSH", "WSL", "Outras máquinas", "Ambiente", "Ambientes", "Adicionar", "Adicionar ambiente",
    "Criar ambiente", "Editar ambiente", "Editar ambiente de nuvem", "Gerenciar ambientes", "Repositório", "Repositórios", "Adicionar repositório", "Selecionar repositório",
    "Sem repositório", "Nenhum repositório", "Nenhum", "Nenhuma", "Recentes", "Procurar", "Buscar", "Pesquisar", "Padrão", "Mudar o nome", "Renomear", "Copiar link", "Fixar",
    "Desafixar", "Arquivar", "Excluir", "Apagar", "Compartilhar", "Abrir em uma nova janela", "Pastas", "Abrir uma pasta", "Pastas, repositórios, ambientes", "Ditar", "Falar com o Claude", "Enviar", "Menu",
    "Executar em", "Automático", "Novo ambiente", "Adicionar conexão SSH", "Adicionar um computador"]

; Palavras com que o app descreve um item. No meio de um texto desconhecido só elas aparecem; o resto vira contagem de letras.
global CentralShapeWords := "|ambiente|ambientes|nuvem|local|editar|configurar|configuração|configurações|adicionar|pasta|repositório|computador|máquina|rede|acesso|modelo|"
    . "|executar|executando|execução|rodar|rodando|onde|em|no|na|de|do|da|com|sem|para|e|ou|o|a|um|uma|selecionado|selecionada|marcado|atual|padrão|automático|"
    . "|sessão|sessões|tarefa|escolhe|escolher|usa|usar|melhor|cada|internet|restrito|restrita|completo|completa|limitado|limitada|confiável|conectado|desconectado|disponível|"

class CentralList {
    static MENU := Map(50011, 1, 50007, 1, 50013, 1, 50002, 1, 50009, 1, 50008, 1, 50024, 1)   ; the control types only a list has here
    static TYPES := Map(50000, "botão", 50031, "botão duplo", 50011, "item de menu", 50007, "item de lista", 50013, "item de rádio", 50002, "caixa", 50009, "menu", 50008, "lista",
        50024, "item de árvore", 50020, "texto", 50026, "grupo", 50004, "campo", 50003, "seletor", 50006, "imagem", 50032, "janela", 50033, "painel", 50038, "separador", 50005, "link", 50025, "outro")
    fresh := [], rows := [], why := "", popups := [], change := "", log := [], read := Map(), found := false, clean := true, field := "", outer := ""

    ; parent: a lista já aberta em que este botão é um item que abre outra ao lado.
    __New(hwnd, button, moment, parent := "") {
        this.hwnd := hwnd, this.button := button, this.moment := moment
        if parent
            this.outer := parent.Box()
        if this.State() = 1 {   ; open before we did anything: closing first is what lets the comparison work
            parent ? CentralFinder.Press(button) : Send("{Esc}")   ; Esc would close the parent too
            this.clean := !!CentralWaitFor(() => this.State() != 1, 1500)
            this.log.Push("já estava aberta" (this.clean ? ", fechei" : " e não fechou"))
        }
        this.known := Map(), this.windows := Map()
        for b in CentralFinder.Everything(hwnd)
            if b.usable
                this.known[b.key] := 1
        for window in this.AppWindows()
            this.windows[window] := 1
        this.before := CentralPicture(hwnd)
        Sleep(250)
        this.moving := CentralChangedCells(this.before, CentralPicture(hwnd))   ; animations of the page, not the list
    }

    ; Abre e repete look() até trazer algo; devolve o resultado com a lista ainda aberta, ou "".
    Open(look) {
        named := this.button.HasOwnProp("element")
        for way in named ? ["nome", "clique", "teclado"] : ["clique", "clique"] {
            state := this.State(), sign := this.Sign()
            if sign = "" {
                if way != "nome" && named
                    CentralNote("reserva: " (way = "clique" ? "clique para abrir a lista" : "teclado para abrir a lista"))
                if !this.Act(way)
                    continue
                sign := CentralWaitFor(() => this.Sign(), CentralListOpenTime)
            } else
                way := "sem ação"
            this.Look()
            this.log.Push(way ": estado " CentralStateName(state) " > " CentralStateName(this.State()) ", sinal " (sign = "" ? "nenhum" : sign)
                ", novos " this.fresh.Length ", janelas " this.popups.Length (this.change ? ", imagem " this.Where(this.change) : ""))
            ; No sign of a list: one reading is enough, in case only the sign was missed.
            result := CentralWaitFor(look, sign = "" ? 0 : CentralPickerTimeout, 300), sure := sign != "" && sign != "imagem"
            if sure && !this.Strong() {   ; for one, a list that closes when the app loses the focus
                this.log.Push("fechou durante a leitura")
                if result && this.Act(way = "sem ação" ? "clique" : way)
                    CentralWaitFor(() => this.Sign(), CentralListOpenTime)
            }
            if result {
                this.found := true, this.Save()
                return result
            }
            if this.Strong()
                break
            if sign != "" {
                this.Save(), Send("{Esc}")
                Sleep(300)
            }
        }
        this.Save()
        return ""
    }

    Act(way) {
        switch way {
            case "nome": CentralFinder.Press(this.button)
            case "clique": CentralClickAt(this.button.x, this.button.y)
            case "teclado":
                if !WinActive(this.hwnd) || !CentralFinder.FocusOn(this.button) {
                    this.log.Push("teclado: o botão não recebeu o foco")
                    return false
                }
                Send("{Enter}")
                if !CentralWaitFor(() => this.Sign(), 1000) && CentralFinder.FocusOn(this.button)
                    Send("{Down}")
        }
        return true
    }

    State() => CentralFinder.ListState(this.button)

    ; A lista está aberta com certeza: o botão diz, ou surgiu o campo de busca dela ou itens que só uma lista tem. Com o
    ; botão dizendo que está fechada, itens de lista soltos podem ser a página terminando de carregar e não bastam.
    Strong() {
        if this.State() = 1
            return "estado"
        this.Look(false), closed := this.State() = 0
        for b in this.fresh
            if b.type = 50004 || b.type = 50003
                return "campo de busca"
            else if b.type = 50011 || b.type = 50013 || b.type = 50009 || !closed && CentralList.MENU.Has(b.type)
                return "itens"
        return this.popups.Length ? "janela" : ""
    }

    ; Também vale uma mudança grande de imagem perto do botão, para quando os nomes não ajudam.
    Sign() {
        if sign := this.Strong()
            return sign
        this.Compare()
        c := this.change, near := CentralPx(600, this.hwnd)
        return c && Abs(c.x - this.button.x) - c.w / 2 < near && Abs(c.y - this.button.y) - c.h / 2 < near ? "imagem" : ""
    }

    Look(picture := true) {
        this.fresh := [], this.popups := [], edge := this.clean ? 0 : CentralFinder.SidebarEdge(this.hwnd), b := this.button
        for window in this.AppWindows()
            if !this.windows.Has(window) {
                try {
                    WinGetPos(&x, &y, &w, &h, window)
                    if w > 60 && h > 30
                        this.popups.Push({x: x + w // 2, y: y + h // 2, w: w, h: h, hwnd: window})
                }
            }
        for e in CentralFinder.Everything(this.hwnd, this.popups)
            if e.usable && !this.known.Has(e.key) && e.type != 50022 && !(Abs(e.x - b.x) < 6 && Abs(e.y - b.y) < 6)   ; 50022: tooltip
                && (this.clean || e.x > edge && !e.top) && !this.InOuter(e)
                this.fresh.Push(e)
        this.rows := CentralTitled(this.fresh)
        if picture
            this.Compare()
    }

    Compare() => this.change := CentralChangedArea(this.hwnd, this.before, CentralPicture(this.hwnd), this.moving)

    ; Digita no campo de busca da lista. Só com o foco nele: senão o texto iria para o campo de mensagem.
    Search(text) {
        this.Look(false), focused := CentralFinder.Focused(this.hwnd)
        for b in this.fresh
            if focused && (b.type = 50004 || b.type = 50003) && b.key = focused.key {
                before := this.Items(), this.field := b   ; the OCR must not take what was typed there for an item
                Send("^a{Text}" text)
                Sleep(700)
                this.log.Push("antes da busca: " before), this.log.Push("digitei no campo de busca")
                return true
            }
        this.log.Push("campo de busca sem o foco")
        return false
    }

    ; A área da lista aberta, ou "".
    Box() {
        box := ""
        for e in this.fresh
            if CentralList.MENU.Has(e.type)
                box := box ? {x1: Min(box.x1, e.x - e.w // 2), y1: Min(box.y1, e.y - e.h // 2), x2: Max(box.x2, e.x + e.w // 2), y2: Max(box.y2, e.y + e.h // 2)}
                    : {x1: e.x - e.w // 2, y1: e.y - e.h // 2, x2: e.x + e.w // 2, y2: e.y + e.h // 2}
        if !box && (c := this.change)
            box := {x1: c.x - c.w // 2, y1: c.y - c.h // 2, x2: c.x + c.w // 2, y2: c.y + c.h // 2}
        return box
    }

    ; A lista de fora continua na tela: o que está sobre ela não é da que abriu ao lado.
    InOuter(e) => (o := this.outer) && e.x > o.x1 && e.x < o.x2 && e.y > o.y1 && e.y < o.y2

    ; O item que abre outra lista, ou "". Uma pasta entre os recentes pode ter o mesmo nome: o do app vem depois deles.
    Entry(name) {
        this.Look(), best := ""
        for e in this.rows
            if e.expand && CentralBare(e.name) = name && (!best || e.y > best.y)
                best := e
        if best
            return best
        for spot in this.Exact(name)
            if !best || spot.y > best.y
                best := spot
        return best
    }

    ; Onde o nome está na lista de ambientes: {where, items}.
    ;   "nuvem": entre "Automático" e "Novo ambiente", que é o grupo da nuvem · "outra": sob "Outras máquinas"
    ;   "?": está na lista, sem prova do grupo · "não": li o grupo da nuvem inteiro e não está · "": nada legível
    Environment(name) {
        this.Look()
        this.ByStart(name)
        best := CentralEnvironmentAmong(this.rows, name), this.why := "pelo nome: " best.why
        if best.where = "nuvem" || best.where = "outra"
            return best
        for area in this.Areas() {
            seen := CentralEnvironmentAmong(this.ReadArea(area), name), this.why .= "; OCR " area.name ": " seen.why
            if seen.where = "nuvem" || seen.where = "outra"
                return seen
            best := best.where = "" || best.where = "não" && seen.where = "?" ? seen : best
        }
        return best
    }

    ; Segunda via, para quando os itens não têm ao lado o botão que diz o nome: o nome do item começa pelo do ambiente. O texto na
    ; tela, que é só o nome, desempata ("Nuvem" e "Nuvem Teste"); sem ele, vale o de menor sobra, se a dos outros termina com ela.
    ByStart(name) {
        found := []
        for e in this.rows {
            if e.type != 50013 || e.HasOwnProp("long")
                continue
            if CentralBare(e.name) = name   ; nothing to find out
                return
            if RegExMatch(CentralBare(e.name), "i)(*UCP)^\Q" name "\E(?![\w-])")
                found.Push(e)
        }
        if !found.Length
            return
        exact := [], open := []
        for e in found {
            text := CentralSeenText(this.hwnd, e, true)
            if text = name
                exact.Push(e)
            else if !RegExMatch(text, "i)(*UCP)^\Q" name "\E(?!\w)")   ; a longer name on the screen is another environment
                open.Push(e)
        }
        if !exact.Length && open.Length {
            short := open[1], sure := true
            for e in open
                short := StrLen(e.name) < StrLen(short.name) ? e : short
            rest := SubStr(CentralBare(short.name), StrLen(name) + 1)
            for e in open
                sure := sure && (e == short || StrLen(e.name) > StrLen(short.name) && SubStr(CentralBare(e.name), -StrLen(rest)) == rest)
            if sure
                exact.Push(short)
        }
        for e in exact
            for i, row in this.rows
                if row == e
                    this.rows[i] := CentralRenamed(e, name)
    }

    ; O item com este nome é o marcado? "" quando a lista não diz.
    Marked(name) {
        for e in this.rows
            if e.select && CentralBare(e.name) = name
                return e.chosen
        return ""
    }

    ; O nome está legível e nenhum outro item termina com ele: um botão que termina assim só pode ser o dele.
    Alone(name) {
        seen := false
        for e in this.rows {
            text := CentralBare(e.name), whole := e.type != 50013 || e.HasOwnProp("long")   ; else a description may follow the name
            if text = name
                seen := true
            else if RegExMatch(text, "i)(*UCP)(?<!\w)\Q" name "\E" (whole ? "$" : "(?!\w)"))
                return false
        }
        return seen
    }

    AppWindows() {
        try return WinGetList("ahk_pid " WinGetPID(this.hwnd))
        return []
    }

    ; ---------- leitura ----------

    ; Map texto → alvo. Se o primeiro texto aparece pelo nome, a lista está legível e o OCR é dispensado.
    Labels(labels) {
        this.Look()
        found := CentralLabelsIn(this.rows, labels)
        if found.Has(labels[1])
            return found
        for area in this.Areas()
            if (found := CentralLabelsIn(this.ReadArea(area), labels)).Has(labels[1])
                return found
        return Map()
    }

    ; Itens com exatamente este nome.
    Exact(name) {
        this.Look()
        if (found := CentralSpots(this.rows, name)).Length
            return found
        for area in this.Areas()
            if (found := CentralSpots(this.ReadArea(area), name)).Length
                return found
        return []
    }

    ; Onde o OCR procura, do indício mais forte para o mais fraco.
    Areas() {
        areas := [], b := this.button, near := CentralPx(CentralListNearPx, this.hwnd), gap := CentralPx(15, this.hwnd)
        for popup in this.popups
            areas.Push({name: "janela", x1: popup.x - popup.w // 2, y1: popup.y - popup.h // 2, x2: popup.x + popup.w // 2, y2: popup.y + popup.h // 2})
        if this.fresh.Length && box := this.Box()
            areas.Push({name: "itens", x1: box.x1 - gap, y1: box.y1 - gap, x2: box.x2 + gap, y2: box.y2 + gap})
        if c := this.change
            areas.Push({name: "imagem", x1: c.x - c.w // 2 - gap, y1: c.y - c.h // 2 - gap, x2: c.x + c.w // 2 + gap, y2: c.y + c.h // 2 + gap})
        x1 := b.x + Min(CentralPx(CentralPickerLeft, this.hwnd), -(b.HasOwnProp("w") ? b.w : 0) // 2 - CentralPx(20, this.hwnd)), x2 := b.x + CentralPx(CentralPickerRight, this.hwnd)
        areas.Push({name: "abaixo", x1: x1, y1: b.y + gap, x2: x2, y2: b.y + near}, {name: "acima", x1: x1, y1: b.y - near, x2: x2, y2: b.y - gap})
        if o := this.outer {   ; beside the outer list, not over it
            areas.Push({name: "ao lado", x1: o.x2, y1: b.y - near, x2: o.x2 + CentralPx(CentralPickerRight, this.hwnd), y2: b.y + near})
            for area in areas
                if area.x1 < o.x2 && area.x2 > o.x2
                    area.x1 := o.x2
        }
        return areas
    }

    ReadArea(area) {
        lines := [], known := ""
        for line in CentralFinder.Read(this.hwnd, area.x1, area.y1, area.x2, area.y2, true) {
            spot := {x: line.x + line.w // 2, y: line.y + line.h // 2, w: line.w, h: line.h, name: line.text}
            if (f := this.field) && Abs(spot.x - f.x) <= f.w / 2 && Abs(spot.y - f.y) <= f.h / 2
                continue
            lines.Push(spot)
            if (text := CentralListName(line.text)) != "" && !CentralIsHidden(text)
                known .= (known = "" ? "" : ", ") text " " this.Where(spot)
        }
        this.read[area.name] := lines.Length " linhas" (known = "" ? "" : ", " known)
        return lines
    }

    ; ---------- escolher e fechar ----------

    ; Aciona o item. Se done() não vier e a lista continuar aberta com o mesmo item, uma vez com um clique no centro dele.
    Choose(target, label, done) {
        CentralFinder.Press(target)
        if CentralWaitFor(done, target.HasOwnProp("element") ? 1500 : CentralPickerTimeout, 200)
            return true
        if target.HasOwnProp("element") && this.Strong() && (again := this.Again(target, label)) {
            if spot := this.FreeSpot(again) {
                CentralNote("reserva: clique no item da lista")
                CentralClickAt(spot.x, spot.y)
            } else
                CentralNote("item coberto por outro botão, sem clique")
        }
        return !!CentralWaitFor(done, CentralPickerTimeout, 200)
    }

    ; O mesmo item na lista de agora: o próprio elemento ou, se a lista foi redesenhada, o de mesmo texto.
    Again(target, label) {
        for e in this.rows
            if e.key = target.key
                return e
        return (found := CentralLabelsIn(this.rows, [label])).Has(label) ? found[label] : ""
    }

    ; Onde clicar no item: o centro. Na lista de ambientes, o botão de configurações de um item fica por cima do centro do item
    ; seguinte; aí vale a sobra à direita dele, e "" se não houver sobra.
    FreeSpot(e) {
        right := ""
        for b in this.fresh
            if b.type = 50000 && Abs(b.x - e.x) <= b.w / 2 && Abs(b.y - e.y) <= b.h / 2
                right := Max(right = "" ? 0 : right, b.x + b.w / 2)
        if right = ""
            return {x: e.x, y: e.y}
        end := e.x + e.w / 2
        return end - right >= CentralPx(16, this.hwnd) ? {x: Round((right + end) / 2), y: e.y} : ""
    }

    ; Só com sinal de lista aberta: numa sessão, um Esc solto interromperia a resposta.
    Close() {
        if this.Sign() = ""
            return
        Send("{Esc}")
        CentralWaitFor(() => !this.Strong(), 1000, 200)
    }

    ; ---------- diagnóstico ----------

    ; Posição em relação ao botão: "acima +12,-180 240x28".
    Where(spot) {
        dx := spot.x - this.button.x, dy := spot.y - this.button.y, row := CentralPx(14, this.hwnd)
        return (Abs(dy) <= row ? "na linha" : dy < 0 ? "acima" : "abaixo") " " (dx < 0 ? "" : "+") Round(dx) "," (dy < 0 ? "" : "+") Round(dy)
            . (spot.HasOwnProp("w") && spot.HasOwnProp("h") ? " " spot.w "x" spot.h : "")
    }

    Save() {
        text := ""
        for part in this.log
            text .= (text = "" ? "" : "; ") part
        if this.why != "" && this.outer
            text .= "; leitura " this.why
        if !this.found || this.outer {   ; the list of environments: always, its insides are still little known
            text .= " | Novos: " this.Items()
            for name, seen in this.read
                text .= " | OCR " name ": " seen
            if !this.found   ; it reads the screen, and the list may close when the reader starts
                text .= " | " CentralZeroLabel ": " this.Sightings()
        }
        try WritePairs(CentralNamesFile, Map("lista_" this.moment, SubStr(text, 1, 3000)))
    }

    Items() {
        shown := 0, items := ""
        for e in this.fresh {
            if e.type = 50020 && CentralInside(e, this.fresh) && CentralIsHidden(CentralListName(e.name))   ; the text of an item already in the list
                continue
            if ++shown > 22
                break
            items .= (items = "" ? "" : "; ") CentralDescribe(e) " " this.Where(e) (e.popup ? " (janela própria)" : "")
        }
        return items = "" ? "nenhum" : items
    }

    ; Todo lugar da janela em que o texto está, na lista ou não: pelo nome e, com o OCR, na janela inteira.
    Sightings() {
        text := "", edge := CentralFinder.SidebarEdge(this.hwnd)
        for e in CentralFinder.Everything(this.hwnd, this.popups)
            if e.x > edge && InStr(e.name, CentralZeroLabel)
                text .= (text = "" ? "" : ", ") CentralDescribe(e) " " this.Where(e) (e.usable ? "" : " (fora da tela)")
        WinGetPos(&x, &y, &w, &h, this.hwnd)
        for line in CentralFinder.Read(this.hwnd, Max(x, edge), y, x + w, y + h)
            if InStr(line.text, CentralZeroLabel)
                text .= (text = "" ? "" : ", ") "OCR " CentralListName(line.text) " " this.Where({x: line.x + line.w // 2, y: line.y + line.h // 2, w: line.w, h: line.h})
        return text = "" ? "não visto" : text
    }
}

; Um elemento, sem revelar nomes: "item de menu [Invoke, marcado] Começar do zero".
CentralDescribe(e) {
    traits := (e.invoke ? "Invoke," : "") (e.expand ? "Expand," : "") (e.select ? "Seleção," : "") (e.toggle ? "Toggle," : "") (e.chosen ? "marcado," : "")
    return CentralList.TYPES.Get(e.type, "tipo " e.type) (traits = "" ? "" : " [" RTrim(traits, ",") "]") " " (e.name = "" ? "sem nome" : CentralListName(e.name))
}

CentralStateName(state) => state = "" ? "?" : state = 0 ? "fechada" : state = 1 ? "aberta" : String(state)

; O nome de um item sem revelar o que é da pessoa. Um texto conhecido da interface sai inteiro. Dos outros sai a forma: "(nome)" no
; lugar do ambiente procurado, as palavras de CentralShapeWords, a pontuação e, entre colchetes, quantas letras tem cada trecho
; escondido. "[13]: (nome)", por exemplo, mostra o que o app escreve em volta do nome sem dizer qual é.
CentralListName(name) {
    name := CentralBare(name)
    for known in CentralKnownTexts
        if name = known
            return known
    shape := "", at := 1
    while at <= StrLen(name) {
        hidden := StrLen(CentralHiddenName) > 2 ? InStr(name, CentralHiddenName, , at) : 0, zero := InStr(name, CentralZeroLabel, , at)
        next := hidden && zero ? Min(hidden, zero) : hidden || zero
        shape .= CentralShape(next ? SubStr(name, at, next - at) : SubStr(name, at))
        if !next
            break
        shape .= next = zero ? CentralZeroLabel : "(nome)"
        at := next + StrLen(next = zero ? CentralZeroLabel : CentralHiddenName)
    }
    return shape
}

; As palavras do app e a pontuação ficam; cada trecho seguido de outras palavras vira a quantidade de letras.
CentralShape(text) {
    shape := "", hidden := "", at := 1
    while at <= StrLen(text) {
        RegExMatch(text, "(*UCP)\G(?:\s+|[,:;()\x{2013}\x{2014}\x{B7}]|[^\s,:;()\x{2013}\x{2014}\x{B7}]+)", &m, at)
        piece := m[0], at += StrLen(piece)
        if RegExMatch(piece, "^\s") {
            (hidden = "" ? shape .= " " : hidden .= " ")
            continue
        }
        if !InStr(CentralShapeWords, "|" piece "|") && !RegExMatch(piece, "^[,:;()\x{2013}\x{2014}\x{B7}]$") {
            hidden .= piece
            continue
        }
        shape .= Count() piece
    }
    return shape Count()

    Count() {
        size := StrLen(RTrim(hidden)), space := SubStr(hidden, -1) = " " ? " " : "", hidden := ""
        return size ? "[" size "]" space : ""
    }
}

CentralIsHidden(shape) => RegExMatch(shape, "\[\d+\]")

CentralInside(e, others) {
    for b in others
        if b.type != 50020 && b.w * b.h < 200000 && Abs(e.x - b.x) <= b.w / 2 && Abs(e.y - b.y) <= b.h / 2
            return true
    return false
}

; ---------- itens com um botão ao lado ----------
; Na lista "Ambientes" (app 20.10192.0.0) cada item é um item de rádio de nome comprido, o do ambiente mais uma descrição, e logo
; depois dele vem um botão "<nome>, configurações". O botão dá o nome exato. A posição engana: ele fica quase na altura do item
; SEGUINTE. Por isso o par é feito pela ordem na árvore, e esse botão sai da lista: nunca é acionado.

; As mesmas linhas, com os itens que têm par levando o nome exato (o original fica em long) e sem os botões dos pares.
CentralTitled(rows) {
    pairs := Map(), taken := Map()
    for i, e in rows {
        if e.type != 50013
            continue
        j := i + 1
        while j <= rows.Length && (rows[j].type = 50020 || rows[j].type = 50006)   ; the text and the icon of the item
            j++
        if j <= rows.Length && rows[j].type = 50000
            pairs[i] := rows[j], taken[j] := 1
    }
    frame := CentralPairFrame(rows, pairs), titled := []
    for i, e in rows {
        if taken.Has(i)
            continue
        if frame && pairs.Has(i) && (title := CentralUnframed(pairs[i].name, frame)) != "" && InStr(e.name, title, true)
            e := CentralRenamed(e, title)
        titled.Push(e)
    }
    return titled
}

CentralRenamed(e, name) {
    twin := e.Clone(), twin.long := e.name, twin.name := name
    return twin
}

; O que o botão escreve em volta do nome: {before, after}, ou "". O par de "Automático", de nome conhecido, mostra; sem ele, o fim
; igual em todos os botões, da última pontuação em diante.
CentralPairFrame(rows, pairs) {
    names := []
    for i, button in pairs {
        name := Trim(button.name), names.Push(name)
        if InStr(CentralBare(rows[i].name), CentralAutomaticLabel) = 1 && at := InStr(name, CentralAutomaticLabel)
            return {before: SubStr(name, 1, at - 1), after: SubStr(name, at + StrLen(CentralAutomaticLabel))}
    }
    if !names.Length || !RegExMatch(names[1], "\s*[,:;(\x{2013}\x{2014}\x{B7}][^,:;(\x{2013}\x{2014}\x{B7}]*$", &m)
        return ""
    for name in names
        if SubStr(name, -StrLen(m[0])) != m[0]
            return ""
    return {before: "", after: m[0]}
}

CentralUnframed(name, frame) {
    name := Trim(name), size := StrLen(name) - StrLen(frame.before) - StrLen(frame.after)
    if size < 1 || SubStr(name, 1, StrLen(frame.before)) != frame.before || frame.after != "" && SubStr(name, -StrLen(frame.after)) != frame.after
        return ""
    return CentralBare(SubStr(name, StrLen(frame.before) + 1, size))
}

; O texto que a tela mostra dentro de um elemento, numa linha só, ou "". Um texto cortado com reticências não serve.
CentralSeenText(hwnd, e, list := false) {
    try lines := CentralFinder.Read(hwnd, e.x - e.w // 2 - 2, e.y - e.h // 2 - 2, e.x + e.w // 2 + 2, e.y + e.h // 2 + 2, list)
    catch
        return ""
    text := ""
    for line in lines
        if line.y + line.h // 2 > e.y - e.h // 2 && line.y + line.h // 2 < e.y + e.h // 2
            text .= " " line.text
    return RegExMatch(text, "\x{2026}|\.\.") ? "" : CentralBare(text)
}

; ---------- textos da lista ----------
; Servem para elementos e para linhas do OCR: cada um tem name, x e y (centro), w e h.

; O texto sem ícones, marcas e reticências nas pontas.
CentralBare(text) => RegExReplace(Trim(RegExReplace(text, "\s+", " ")), "^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$")

; Os lugares com este nome. O item e o texto dentro dele contam como um só, e fica o que dá para acionar.
CentralSpots(rows, name, mode := "igual", except := []) {
    spots := []
    for e in rows {
        text := CentralBare(e.name), skip := false
        for other in except
            skip := skip || text = other
        if skip
            continue
        if mode = "igual" ? text != name : mode = "começo" ? !RegExMatch(text, "i)(*UCP)^\Q" name "\E(?!\w)") : !InStr(text, name)
            continue
        same := 0
        for i, spot in spots
            if Abs(spot.x - e.x) * 2 < spot.w + e.w && Abs(spot.y - e.y) * 2 < spot.h + e.h
                same := i
        if !same
            spots.Push(e)
        else if CentralActs(e) > CentralActs(spots[same]) || CentralActs(e) = CentralActs(spots[same]) && e.w * e.h < spots[same].w * spots[same].h
            spots[same] := e
    }
    targets := []
    for e in spots
        targets.Push(CentralActs(e) = 2 ? e : {x: e.x, y: e.y, w: e.w, h: e.h})   ; without Invoke, a click
    return targets
}

CentralActs(e) => !e.HasOwnProp("type") ? 0 : e.invoke || e.select ? 2 : CentralList.MENU.Has(e.type) && e.type != 50009 && e.type != 50008 ? 1 : 0

; Primeiro o nome exato; depois com algo a mais no fim (descrição, tecla de atalho) e por último em qualquer ponto da
; linha (um ícone lido como letra). Dois lugares diferentes com o mesmo texto: nenhum.
CentralLabelsIn(rows, labels) {
    found := Map()
    for label in labels {
        whole := false
        for exact in CentralWholeLabels
            whole := whole || exact = label
        for mode in whole ? ["igual"] : ["igual", "começo", "contém"]
            if (spots := CentralSpots(rows, label, mode)).Length {
                if spots.Length = 1
                    found[label] := spots[1]
                break
            }
    }
    return found
}

; As linhas da lista de ambientes, de cima para baixo: "Automático", os de nuvem, "Novo ambiente", "Outras máquinas", os computadores.
; O grupo da nuvem não tem título. Há prova com o começo e o fim dele à vista ou, nos elementos da janela, onde a lista de fora não
; se mistura, com "Novo ambiente", que o fecha, antes de "Outras máquinas". Só vale o nome igual: um com algo a mais pode ser outro ambiente.
; Nos computadores, que têm uma segunda linha, algo a mais no fim serve, porque ali é só para recusar.
CentralEnvironmentAmong(rows, name) {
    Top(e) => e.y - e.h / 2
    auto := "", end := "", machines := ""
    for spot in CentralSpots(rows, CentralAutomaticLabel)
        auto := auto = "" ? Top(spot) : Min(auto, Top(spot))
    for spot in CentralSpots(rows, CentralMachinesLabel)
        machines := machines = "" ? Top(spot) : Min(machines, Top(spot))
    for label in [CentralNewLabel, CentralMachinesLabel, "Adicionar conexão SSH", "Adicionar um computador"]
        for spot in CentralSpots(rows, label)
            if auto != "" && Top(spot) > auto
                end := end = "" ? Top(spot) : Min(end, Top(spot))
    if auto = "" && rows.Length && rows[1].HasOwnProp("type")
        for spot in CentralSpots(rows, CentralNewLabel)
            if machines = "" || Top(spot) < machines
                auto := -99999, end := Top(spot)
    whole := auto != "" && end != ""
    why := (auto = "" ? "sem " : auto = -99999 ? "supus " : "") "Automático, " (end = "" ? "sem fim do grupo" : "com fim do grupo") ", " (machines = "" ? "sem " : "") CentralMachinesLabel
        . ", com o nome: igual " CentralSpots(rows, name).Length ", no começo " CentralSpots(rows, name, "começo").Length ", contido " CentralSpots(rows, name, "contém").Length
    cloud := [], other := [], loose := []
    for spot in CentralSpots(rows, name, "igual", CentralNotEnvironments)
        (machines != "" && Top(spot) > machines ? other : whole && Top(spot) > auto && Top(spot) < end ? cloud : loose).Push(spot)
    if cloud.Length
        return {where: "nuvem", items: cloud, why: why}
    if loose.Length
        return {where: "?", items: loose, why: why}
    if !other.Length && machines != ""
        for spot in CentralSpots(rows, name, "começo", CentralNotEnvironments)
            if Top(spot) > machines
                other.Push(spot)
    if other.Length
        return {where: "outra", items: other, why: why}
    return {where: whole ? "não" : "", items: [], why: why}
}

; ---------- imagem ----------

; A janela reduzida, um ponto por quadrado: {bits, w, h, x, y, step}, ou "".
CentralPicture(hwnd) {
    try WinGetPos(&x, &y, &w, &h, hwnd)
    catch
        return ""
    step := CentralPx(CentralGridPx, hwnd), gw := w // step, gh := h // step
    if gw < 4 || gh < 4
        return ""
    screen := DllCall("GetDC", "ptr", 0, "ptr"), dc := DllCall("CreateCompatibleDC", "ptr", screen, "ptr")
    info := Buffer(40, 0)
    NumPut("uint", 40, "int", gw, "int", -gh, "ushort", 1, "ushort", 32, info)
    bitmap := DllCall("CreateDIBSection", "ptr", dc, "ptr", info, "uint", 0, "ptr*", &p := 0, "ptr", 0, "uint", 0, "ptr")
    picture := ""
    if bitmap {
        old := DllCall("SelectObject", "ptr", dc, "ptr", bitmap, "ptr")
        DllCall("SetStretchBltMode", "ptr", dc, "int", 4), DllCall("SetBrushOrgEx", "ptr", dc, "int", 0, "int", 0, "ptr", 0)   ; HALFTONE: averages
        if DllCall("StretchBlt", "ptr", dc, "int", 0, "int", 0, "int", gw, "int", gh, "ptr", screen, "int", x, "int", y, "int", gw * step, "int", gh * step, "uint", 0xCC0020) {
            DllCall("GdiFlush")
            bits := Buffer(gw * gh * 4)
            DllCall("RtlMoveMemory", "ptr", bits, "ptr", p, "uptr", bits.Size)
            picture := {bits: bits, w: gw, h: gh, x: x, y: y, step: step}
        }
        DllCall("SelectObject", "ptr", dc, "ptr", old), DllCall("DeleteObject", "ptr", bitmap)
    }
    DllCall("DeleteDC", "ptr", dc), DllCall("ReleaseDC", "ptr", 0, "ptr", screen)
    return picture
}

; Map índice → 1 dos quadrados que mudaram.
CentralChangedCells(a, b) {
    cells := Map()
    if !a || !b || a.w != b.w || a.h != b.h || a.x != b.x || a.y != b.y
        return cells
    loop a.w * a.h {
        p := NumGet(a.bits, (A_Index - 1) * 4, "uint"), q := NumGet(b.bits, (A_Index - 1) * 4, "uint")
        if p != q && (Abs((p & 255) - (q & 255)) > 4 || Abs((p >> 8 & 255) - (q >> 8 & 255)) > 4 || Abs((p >> 16 & 255) - (q >> 16 & 255)) > 4)
            cells[A_Index - 1] := 1
    }
    return cells
}

; A maior mancha que mudou, sem as animações: {x, y, w, h}, ou "" se nenhuma tem tamanho de lista.
CentralChangedArea(hwnd, a, b, moving) {
    cells := CentralChangedCells(a, b), best := "", size := 0
    for cell in moving
        for dy in [-1, 0, 1]
            for dx in [-1, 0, 1]
                if cells.Has(other := cell + dy * a.w + dx)
                    cells.Delete(other)
    while cells.Count {
        cells.__Enum(1)(&first)
        cells.Delete(first), queue := [first], left := right := Mod(first, a.w), top := bottom := first // a.w
        while queue.Length {
            cell := queue.Pop(), cx := Mod(cell, a.w), cy := cell // a.w
            left := Min(left, cx), right := Max(right, cx), top := Min(top, cy), bottom := Max(bottom, cy)
            loop 25 {   ; neighbors up to 2 squares away
                nx := cx + Mod(A_Index - 1, 5) - 2, ny := cy + (A_Index - 1) // 5 - 2
                if nx >= 0 && nx < a.w && cells.Has(next := ny * a.w + nx)
                    cells.Delete(next), queue.Push(next)
            }
        }
        w := (right - left + 1) * a.step, h := (bottom - top + 1) * a.step
        if w >= CentralPx(90, hwnd) && h >= CentralPx(50, hwnd) && w * h > size
            size := w * h, best := {x: a.x + left * a.step + w // 2, y: a.y + top * a.step + h // 2, w: w, h: h}
    }
    return best
}
