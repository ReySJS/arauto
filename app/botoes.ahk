#Requires AutoHotkey v2.0 64-bit

; botoes: com o acessibilidade.ahk, a única parte que sabe achar botões e textos na tela do app do Claude. O atalho.ahk
; pede por finalidade ("botão de voz", "menu da sessão") e não sabe como cada coisa foi achada.
;
; CentralFinder é quem atende: primeiro pelo nome do botão (acessibilidade.ahk); se não achar, por este arquivo:
; ícones por imagem (ImageSearch), botão de enviar pela cor e textos pelo OCR do Windows (ocr.ps1). O botão de enviar
; é sempre por aqui: o nome dele no app ainda não é conhecido.
; O OCR é usado porque o texto do app tem antisserrilhado colorido que muda com a fração de pixel em que cai, então
; um recorte de texto deixa de bater quando o layout muda.
;
; Cada método olha a tela uma vez e devolve na hora; quem espera é o atalho.ahk. Posições em px de tela.
;   Press(target)                      aciona o que um dos outros métodos devolveu
;   NoteNames(hwnd, moment)            anota nomes de interface ainda desconhecidos
;   SidebarOpen(hwnd)                  a barra lateral está aberta? false também quando não sabe
;   Missing()                          arquivos que faltam para funcionar
;   Voice(hwnd)                        botão de voz do campo de mensagem vazio          {x, y} ou false
;   Send(hwnd, voice)                  botão de enviar, ativo                            {x, y} ou false
;   Composer(hwnd, voice)              um ponto dentro do campo de mensagem              {x, y}
;   SidebarToggle(hwnd)                botão que abre e fecha a barra lateral            {x, y} ou false
;   SidebarRow(hwnd, title)            linha da barra lateral com exatamente este título {x, y} ou false
;   SessionMenu(hwnd)                  "⋯" ao lado do título da sessão                   {x, y} ou false
;   Archived(hwnd)                     a sessão na tela está arquivada                   true ou false
;   DraftChips(hwnd, voice, labels)    botões embaixo do campo, no rascunho              Map texto → {x, y}
;   EnvironmentChip(hwnd, voice, names) botão do ambiente, no rascunho                   {x, y, label}, false (mais de um) ou ""
;   PickerExact(hwnd, chip, name)      itens da lista com exatamente este nome           [{x, y}]
;   PickerGroup(hwnd, chip, name)      grupo da lista em que está este nome              texto, "?" (li o nome, não o grupo) ou ""
;   PickerItems(hwnd, chip, labels)    itens da lista aberta por um desses botões        Map texto → {x, y}
;   MenuItems(hwnd, button, labels)    itens do menu "⋯" aberto                          Map texto → {x, y}

; ============================== CONFIGURAÇÃO ==============================

; Textos da interface (como aparecem no app em português). O OCR procura cada um como trecho,
; menos os de CentralWholeLabels, que têm de ser a linha inteira.
global CentralZeroLabel     := "Começar do zero"    ; item do seletor e chip de "sem repositório"
global CentralCloudLabel    := "Nuvem"              ; ambiente de nuvem, em "Ambiente: Nuvem" e no grupo do seletor
; A-CONFIRMAR-NO-APP: os títulos dos grupos do seletor. A documentação em inglês fala em "Cloud" e "Local" e cita SSH,
; WSL e "Other machines"; os textos em português ainda não foram vistos. Um título errado aqui faz parar, não criar.
global CentralGroupLabels   := [CentralCloudLabel, "Local", "SSH", "WSL", "Outras máquinas"]
global CentralRenameLabel   := "Mudar o nome"       ; item do menu ⋯ da sessão
global CentralCopyLinkLabel := "Copiar link"        ; item do menu ⋯ da sessão
global CentralPinLabel      := "Fixar"              ; item do menu ⋯ da sessão (linha inteira, para não casar "Desafixar")
global CentralArchivedLabel := "sessão está arquivada"  ; aviso no rodapé de uma sessão arquivada
global CentralWholeLabels   := [CentralPinLabel]

global CentralOcrScript  := A_ScriptDir "\ocr.ps1"     ; leitor de texto da tela (OCR do Windows)
global CentralImgDir     := A_ScriptDir "\imagens"     ; recortes de tela dos ícones

; Recortes de ícones, tirados na escala 100%; em outra, a procura estica o recorte (acerta menos, é só reserva).
global CentralImgVoz    := "voz.png"     ; botão de voz (ondas) do campo de mensagem vazio
global CentralImgMenu   := "menu.png"    ; "⋯" ao lado do título da sessão, no topo
global CentralImgBarra  := "barra.png"   ; ícone que abre/fecha a barra lateral (2º no canto superior esquerdo)

; Botão de enviar: o quadrado laranja que substitui o de voz quando há texto no campo.
; Achado pela cor (a seta dentro muda de pixels com o layout), na coluna do botão de voz.
; O mascote acima do campo é outro laranja (D67656), fora da tolerância.
global CentralSendColor          := 0xC6613F
global CentralSendColorVariation := 10
global CentralSendColumnHalf     := 30   ; px para cada lado do centro do botão de voz

global CentralImgVariation := 40   ; tolerância de cor do ImageSearch (0 = exato, 255 = qualquer)
global CentralTopStripPx   := 70   ; faixa, a partir do topo da janela, onde fica o título com o "⋯" (~22 px)
global CentralSidebarPx    := 450  ; largura, a partir da esquerda da janela, onde a barra lateral é lida no OCR

; As medidas em px deste arquivo são da escala 100%; CentralPx converte para a da janela.
; Regiões lidas pelo OCR, a partir do centro do botão de voz (vx, vy)
; ou do item clicado.
global CentralChipRowTop := 15, CentralChipRowBottom := 75    ; linha dos chips: de vy+15 a vy+75 (chips em ~vy+40)
global CentralPickerLeft := -60, CentralPickerRight := 450    ; seletor de ambiente: em x, do chip -60 a +450
global CentralPickerTop := 15, CentralPickerBottom := 420     ;   e em y, do chip +15 a +420
global CentralMenuLeft := -40, CentralMenuRight := 350        ; menu ⋯: em x, do botão -40 a +350
global CentralMenuTop := 10, CentralMenuBottom := 420         ;   e em y, do botão +10 a +420

; Se colar sem clicar não ativar o botão de enviar, o programa clica no campo de mensagem
; neste deslocamento a partir do botão de voz e tenta de novo.
global CentralComposerOffsetX := -300
global CentralComposerOffsetY := -55

; ==========================================================================

CentralPx(n, hwnd) => Round(n * DllCall("GetDpiForWindow", "ptr", hwnd, "uint") / 96)

class CentralScreenFinder {
    foreign := false    ; o app parece estar em outro idioma
    ocrFailed := false

    Missing() {
        missing := []
        for path in [CentralImgDir "\" CentralImgVoz, CentralImgDir "\" CentralImgMenu, CentralOcrScript]
            if !FileExist(path)
                missing.Push(path)
        return missing
    }

    Press(target) => CentralClickAt(target.x, target.y)

    NoteNames(hwnd, moment) => ""

    SidebarOpen(hwnd) => false

    Voice(hwnd) => this.Image(CentralImgVoz, hwnd, "all")

    ; Na coluna do botão de voz, em qualquer altura: o campo cresce com o texto colado.
    Send(hwnd, voice) {
        WinGetPos(&wx, &wy, &ww, &wh, hwnd)
        CoordMode("Pixel", "Screen")
        if PixelSearch(&px, &py, voice.x - (half := CentralPx(CentralSendColumnHalf, hwnd)), wy, voice.x + half, wy + wh - 1, CentralSendColor, CentralSendColorVariation)
            return {x: px + CentralPx(6, hwnd), y: py + CentralPx(10, hwnd)}  ; primeiro pixel da borda de cima; o botão tem ~28 px
        return false
    }

    Composer(hwnd, voice) => {x: voice.x + CentralPx(CentralComposerOffsetX, hwnd), y: voice.y + CentralPx(CentralComposerOffsetY, hwnd)}

    SidebarToggle(hwnd) => FileExist(CentralImgDir "\" CentralImgBarra) ? this.Image(CentralImgBarra, hwnd, "top") : false

    ; O ícone sai em outra linha do OCR. Barra ilegível (OCR falhou) conta como "não achou".
    SidebarRow(hwnd, title) {
        WinGetPos(&wx, &wy, &ww, &wh, hwnd)
        found := []
        try for line in this.Read(hwnd, wx, wy + CentralPx(CentralTopStripPx, hwnd), wx + CentralPx(CentralSidebarPx, hwnd), wy + wh)
            if Trim(line.text) == title
                found.Push(this.Center(line))
        return found.Length = 1 ? found[1] : false   ; duas sessões com o mesmo título: não escolhe nenhuma
    }

    ; Por imagem; se o recorte não bater, pelo fim da linha do título lida no OCR.
    SessionMenu(hwnd) {
        if found := this.Image(CentralImgMenu, hwnd, "top")
            return found
        WinGetPos(&wx, &wy, &ww, , hwnd)
        for line in this.Read(hwnd, wx, wy, wx + ww // 2, wy + CentralPx(CentralTopStripPx, hwnd))
            if RegExMatch(line.text, "(•••|···|\.\.\.)\s*$")
                return {x: line.x + line.w - 6, y: line.y + line.h // 2}
        return false
    }

    Archived(hwnd) {
        WinGetPos(&wx, &wy, &ww, &wh, hwnd)
        try return this.Labels([CentralArchivedLabel], hwnd, wx, wy + wh * 3 // 4, wx + ww, wy + wh).Count > 0
        return false
    }

    DraftChips(hwnd, voice, labels) => this.Labels(labels, hwnd, -99999, voice.y + CentralPx(CentralChipRowTop, hwnd), 99999, voice.y + CentralPx(CentralChipRowBottom, hwnd))

    PickerItems(hwnd, chip, labels) => this.Labels(labels, hwnd, this.PickerLeft(hwnd, chip), chip.y + CentralPx(CentralPickerTop, hwnd), chip.x + CentralPx(CentralPickerRight, hwnd), chip.y + CentralPx(CentralPickerBottom, hwnd))

    ; Só reconhece um dos nomes dados: sem a UI Automation não dá para saber qual texto é o do ambiente.
    EnvironmentChip(hwnd, voice, names) {
        found := []
        try for line in this.Read(hwnd, -99999, voice.y + CentralPx(CentralChipRowTop, hwnd), 99999, voice.y + CentralPx(CentralChipRowBottom, hwnd))
            for name in names
                if Trim(line.text) = name
                    chip := this.Center(line), chip.label := name, found.Push(chip)
        return found.Length ? (found.Length = 1 ? found[1] : false) : ""
    }

    PickerExact(hwnd, chip, name) {
        found := []
        for line in this.ReadPicker(hwnd, chip)
            if Trim(line.text) = name
                found.Push(this.Center(line))
        return found
    }

    ; O título de grupo logo acima do nome. Só o diz com os grupos "Nuvem" e "Local" à vista, uma vez cada, e o nome uma
    ; vez só: sem isso a leitura pode estar incompleta e a resposta é "?".
    PickerGroup(hwnd, chip, name) {
        seen := Map(), at := [], groups := []
        for line in this.ReadPicker(hwnd, chip) {
            text := Trim(line.text)
            if text = name
                at.Push(line.y)
            for label in CentralGroupLabels
                if text = label
                    groups.Push({label: label, y: line.y}), seen[label] := seen.Get(label, 0) + 1
        }
        if !at.Length
            return ""
        if at.Length > 1 || seen.Get(CentralCloudLabel, 0) != 1 || seen.Get("Local", 0) != 1
            return "?"
        above := {label: "", y: -99999}
        for group in groups
            if group.y < at[1] && group.y > above.y
                above := group
        return above.label = "" ? "?" : above.label
    }

    ReadPicker(hwnd, chip) => this.Read(hwnd, this.PickerLeft(hwnd, chip), chip.y + CentralPx(CentralPickerTop, hwnd), chip.x + CentralPx(CentralPickerRight, hwnd), chip.y + CentralPx(CentralPickerBottom, hwnd))

    ; A lista começa junto da ponta esquerda do botão, que num nome comprido fica longe do centro.
    PickerLeft(hwnd, chip) => chip.x + Min(CentralPx(CentralPickerLeft, hwnd), -chip.w // 2 - CentralPx(20, hwnd))

    MenuItems(hwnd, button, labels) => this.Labels(labels, hwnd, button.x + CentralPx(CentralMenuLeft, hwnd), button.y + CentralPx(CentralMenuTop, hwnd), button.x + CentralPx(CentralMenuRight, hwnd), button.y + CentralPx(CentralMenuBottom, hwnd))

    ; ---------- como a tela é lida ----------

    ; Uma leitura da área: só os textos achados, com o centro da primeira linha de cada um. Não diferencia maiúsculas.
    Labels(labels, hwnd, x1, y1, x2, y2) {
        lines := this.Read(hwnd, x1, y1, x2, y2), found := Map()
        for label in labels {
            whole := false
            for exact in CentralWholeLabels
                whole := whole || exact = label
            for line in lines
                if !found.Has(label) && (whole ? Trim(line.text) = label : InStr(line.text, label))
                    found[label] := this.Center(line)
        }
        return found
    }

    Center(line) => {x: line.x + line.w // 2, y: line.y + line.h // 2, w: line.w}

    ; OCR do Windows num retângulo de tela, recortado aos limites da janela: [{x, y, w, h, text}] por linha.
    Read(hwnd, x1, y1, x2, y2) {
        WinGetPos(&wx, &wy, &ww, &wh, hwnd)
        x1 := Max(x1, wx), y1 := Max(y1, wy), x2 := Min(x2, wx + ww), y2 := Min(y2, wy + wh)
        if x2 - x1 < 4 || y2 - y1 < 4
            return []
        out := A_Temp "\" ProductExe "-ocr.txt"
        if FileExist(out)
            FileDelete(out)
        code := RunWait('powershell.exe -NoProfile -ExecutionPolicy Bypass -File "' CentralOcrScript '"'
            . " -X " x1 " -Y " y1 " -Width " (x2 - x1) " -Height " (y2 - y1)
            . ' -Out "' out '"', , "Hide")
        if code != 0 || !FileExist(out) {   ; no OCR for this Windows language, for one: the names of the buttons may be enough
            if !this.ocrFailed
                CentralNote("leitura de texto do Windows falhou (" code ")")
            this.ocrFailed := true
            return []
        }
        text := FileRead(out, "UTF-8")
        try FileDelete(out)   ; é texto da tela da pessoa: não fica guardado
        lines := []
        for raw in StrSplit(text, "`n", "`r")
            if RegExMatch(raw, "^(-?\d+) (-?\d+) (\d+) (\d+)\t(.*)$", &m)
                lines.Push({x: Integer(m[1]), y: Integer(m[2]), w: Integer(m[3]), h: Integer(m[4]), text: m[5]})
        return lines
    }

    ; Centro de um recorte achado na janela (region "top" = faixa do título), ou false.
    Image(name, hwnd, region) {
        path := CentralImgDir "\" name
        if !WinExist(hwnd)
            return false
        WinGetPos(&wx, &wy, &ww, &wh, hwnd)
        y2 := region = "top" ? wy + CentralPx(CentralTopStripPx, hwnd) : wy + wh - 1
        CoordMode("Pixel", "Screen")
        this.ImageSize(path, &iw, &ih)
        iw := CentralPx(iw, hwnd), ih := CentralPx(ih, hwnd)
        try found := ImageSearch(&fx, &fy, wx, wy, wx + ww - 1, y2, "*w" iw " *h" ih " *" CentralImgVariation " " path)
        catch as err
            throw Error("Não consegui usar o recorte " path ": " err.Message)
        if !found
            return false
        return {x: fx + iw // 2, y: fy + ih // 2}
    }

    ImageSize(path, &w, &h) {
        static cache := Map()
        if !cache.Has(path) {
            hbm := LoadPicture(path)
            bmp := Buffer(32, 0)
            DllCall("GetObject", "ptr", hbm, "int", bmp.Size, "ptr", bmp)
            DllCall("DeleteObject", "ptr", hbm)
            cache[path] := [NumGet(bmp, 4, "int"), NumGet(bmp, 8, "int")]
        }
        w := cache[path][1], h := cache[path][2]
    }
}
