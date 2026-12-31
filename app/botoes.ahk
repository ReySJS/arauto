#Requires AutoHotkey v2.0 64-bit

; botoes: com o acessibilidade.ahk e o lista.ahk, a única parte que sabe achar botões e textos na tela do app. O atalho.ahk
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
;   Refresh()                          esquece o idioma do app, que é descoberto de novo a cada uso
;   Missing()                          arquivos que faltam para funcionar
;   Voice(hwnd)                        botão de voz do campo de mensagem vazio          {x, y} ou false
;   HangUp(hwnd)                       botão de encerrar a chamada de voz                {x, y} ou false
;   Send(hwnd, voice)                  botão de enviar, ativo                            {x, y} ou false
;   Composer(hwnd, voice)              um ponto dentro do campo de mensagem              {x, y}
;   SidebarToggle(hwnd)                botão que abre e fecha a barra lateral            {x, y} ou false
;   SidebarRow(hwnd, title)            linha da barra lateral com exatamente este título {x, y} ou false
;   SessionMenu(hwnd)                  "⋯" ao lado do título da sessão                   {x, y} ou false
;   Archived(hwnd)                     a sessão na tela está arquivada                   true ou false
;   Place(hwnd, voice, name)           onde a sessão nova vai nascer, pelos botões embaixo do campo, no rascunho:
;     {button} o que abre a lista de ambientes · {zero} mostra "Começar do zero" · {run} o botão "Executar em", ao lado dele, ou ""
;     {holds} o ambiente mostrado é name? "certo", "talvez" ou "" · {crowded} há na linha outro seletor, desconhecido
;     {seen} lido só pelo OCR · {sign} muda quando algum dos dois muda.  false: mais de um candidato · "": nada à vista
; Para o lista.ahk, que lê menus e seletores abertos:
;   Everything(hwnd, popups)           tudo que a janela mostra, com nome e tipo         [] sem a UI Automation
;   ListState(button)                  0 fechada, 1 aberta, "" não diz
;   Focused(hwnd)                      o elemento com o foco do teclado, nesta janela    {key, type} ou ""
;   FocusOn(button)                    põe o foco do teclado no botão                    true só com a certeza
;   SidebarEdge(hwnd)                  onde a barra lateral termina, em x

#Include "nomes-do-app.ahk"

; ============================== CONFIGURAÇÃO ==============================

; Os textos da interface estão no nomes-do-app.ahk. O OCR procura cada um como trecho, menos "Fixar", que tem de ser a linha
; inteira, para não casar "Desafixar". O texto lido é comparado sem acentos: ver Fold.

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
global CentralPickerLeft := -60, CentralPickerRight := 450    ; menus e seletores: em x, do botão -60 a +450

; Se colar sem clicar não ativar o botão de enviar, o programa clica no campo de mensagem
; neste deslocamento a partir do botão de voz e tenta de novo.
global CentralComposerOffsetX := -300
global CentralComposerOffsetY := -55

; ==========================================================================

; Chamado com true antes de ler a tela e com false depois (HelperOutOfCaptures, no auxiliar.ahk).
global CentralScreenGuard := 0

CentralHoldScreen(on) {
    static depth := 0   ; one reading may be inside another
    depth += on ? 1 : -1
    if CentralScreenGuard && depth = !!on
        CentralScreenGuard.Call(on)
}

CentralPx(n, hwnd) => Round(n * DllCall("GetDpiForWindow", "ptr", hwnd, "uint") / 96)

class CentralScreenFinder {
    foreign := false    ; o app parece estar em outro idioma
    ocrFailed := false
    noOcr := false      ; o Windows não tem leitura de texto em nenhum idioma

    Refresh() {
        this.foreign := false, UseApp("")
    }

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

    HangUp(hwnd) => false

    ; Na coluna do botão de voz, em qualquer altura: o campo cresce com o texto colado.
    ; Um ponto solto desta cor não basta: o holograma e as bordas das janelas, em laranja, âmbar ou coral, têm alguns. Só o
    ; botão tem um pedaço inteiro dela.
    Send(hwnd, voice) {
        WinGetPos(&wx, &wy, &ww, &wh, hwnd)
        CoordMode("Pixel", "Screen")
        half := CentralPx(CentralSendColumnHalf, hwnd), top := wy, bottom := wy + wh - 1
        CentralHoldScreen(true)
        try {
            while top <= bottom && PixelSearch(&px, &py, voice.x - half, top, voice.x + half, bottom, CentralSendColor, CentralSendColorVariation) {
                if this.SolidSend(px, py + CentralPx(2, hwnd), CentralPx(8, hwnd), CentralPx(3, hwnd))
                    return {x: px + CentralPx(6, hwnd), y: py + CentralPx(10, hwnd)}  ; primeiro pixel da borda de cima; o botão tem ~28 px
                top := py + CentralPx(3, hwnd)   ; menos que a altura do botão: ele nunca é pulado
            }
        } finally
            CentralHoldScreen(false)
        return false
    }

    ; A área w x h a partir de (x, y) tem só a cor do botão de enviar?
    SolidSend(x, y, w, h) {
        if !bits := CentralCopyArea(x, y, w, h)
            return true
        loop w * h {
            dot := NumGet(bits, 4 * (A_Index - 1), "uint")
            for shift in [16, 8, 0]
                if Abs((dot >> shift & 0xFF) - (CentralSendColor >> shift & 0xFF)) > CentralSendColorVariation
                    return false
        }
        return true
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
        try return this.Labels([CentralApp.archived], hwnd, wx, wy + wh * 3 // 4, wx + ww, wy + wh).Count > 0
        return false
    }

    ; Sem a UI Automation só dá para reconhecer os textos esperados.
    Place(hwnd, voice, name) {
        zero := "", cloud := "", own := "", run := ""
        try lines := this.Read(hwnd, -99999, voice.y + CentralPx(CentralChipRowTop, hwnd), 99999, voice.y + CentralPx(CentralChipRowBottom, hwnd))
        catch
            return ""
        this.Detect(lines)
        for line in lines {
            text := CentralBare(line.text)
            if at := CentralFoundIn(text, CentralApp.zero, &size) {   ; the two buttons may be read as one line
                zero := {x: line.x + Min(line.w // 2, CentralPx(40, hwnd)), y: line.y + line.h // 2, w: CentralPx(80, hwnd), h: line.h}
                left := line.x + line.w * (at + size) // StrLen(text), end := line.x + line.w
                text := CentralBare(SubStr(text, at + size)), line := {x: left, y: line.y, w: end - left, h: line.h}
                zero.end := left
            }
            if start := CentralFoundIn(text, CentralApp.runsOn, &size)   ; "Executado em: ", when it is on the screen
                text := start = 1 ? CentralBare(SubStr(text, 1 + size)) : text
            if CentralSameText(text, CentralApp.cloud)
                cloud := this.Center(line)
            else if name != "" && Fold(text) = Fold(name)
                own := this.Center(line)
        }
        if !zero && !own
            return ""
        if zero && !cloud && !own   ; another name beside it: its list says whether it is in the cloud
            for line in lines
                if line.x >= zero.end - CentralPx(10, hwnd) && line.x < zero.end + CentralPx(60, hwnd) && Abs(line.y + line.h // 2 - zero.y) < line.h && !run
                    run := this.Center(line), run.name := CentralBare(line.text)
        if zero && (cloud || own)
            run := cloud || own, run.name := cloud ? AppWords(CentralApp.cloud)[1] : name
        return {button: zero || own, zero: !!zero, run: run, holds: own ? "certo" : "", crowded: false, seen: true, sign: !!zero "|" (run ? run.name : "")}
    }

    Everything(hwnd, popups := "") => []

    ListState(button) => ""

    Focused(hwnd) => ""

    FocusOn(button) => false

    SidebarEdge(hwnd) => 0

    ; ---------- como a tela é lida ----------

    ; Uma leitura da área: só os textos achados, com o centro da primeira linha de cada um. Não diferencia maiúsculas.
    Labels(labels, hwnd, x1, y1, x2, y2) {
        lines := this.Read(hwnd, x1, y1, x2, y2), found := Map()
        this.Detect(lines)
        for label in labels
            for line in lines
                if !found.Has(label) && (label = CentralApp.pin ? CentralSameText(Trim(line.text), label) : CentralFoundIn(line.text, label))
                    found[label] := this.Center(line)
        return found
    }

    ; Sem os nomes dos botões, o idioma do app sai do texto lido.
    Detect(lines) {
        if CentralAppLanguage != "" || !lines.Length
            return
        texts := []
        for line in lines
            texts.Push(CentralBare(line.HasOwnProp("text") ? line.text : line.name))
        if (language := DetectApp([], texts)) != "" {
            UseApp(language)
            CentralLog("App em " TextIn("pt", "lingua_" language) ", pelo texto na tela")
            if language != "pt"
                CentralNote("nota_app", "lingua_" language)
        }
    }

    Center(line) => {x: line.x + line.w // 2, y: line.y + line.h // 2, w: line.w, h: line.h}

    ; OCR do Windows num retângulo de tela, recortado aos limites da janela: [{x, y, w, h, text}] por linha.
    ; list: para uma lista aberta. Pode passar da borda da janela, e a foto é tirada aqui, antes de abrir o leitor de
    ; texto: se a lista fechar por causa dele, a leitura ainda vale.
    Read(hwnd, x1, y1, x2, y2, list := false) {
        if list
            wx := SysGet(76), wy := SysGet(77), ww := SysGet(78), wh := SysGet(79)   ; the virtual screen
        else
            WinGetPos(&wx, &wy, &ww, &wh, hwnd)
        x1 := Max(x1, wx), y1 := Max(y1, wy), x2 := Min(x2, wx + ww), y2 := Min(y2, wy + wh)
        if x2 - x1 < 4 || y2 - y1 < 4
            return []
        out := A_Temp "\" ProductExe "-ocr.txt"
        if FileExist(out)
            FileDelete(out)
        photo := list ? A_Temp "\" ProductExe "-ocr.bmp" : ""
        if list && !CentralSaveArea(photo, x1, y1, x2 - x1, y2 - y1)
            list := false
        if !list
            CentralHoldScreen(true)
        try code := RunWait('powershell.exe -NoProfile -ExecutionPolicy Bypass -File "' CentralOcrScript '"'
            . (list ? ' -File "' photo '"' : " -X " x1 " -Y " y1 " -Width " (x2 - x1) " -Height " (y2 - y1))
            . ' -Language "' (CentralAppLanguage = "" ? CurrentLanguage() : CentralAppLanguage) '" -Out "' out '"', , "Hide")
        finally {
            if !list
                CentralHoldScreen(false)
        }
        if photo != ""
            try FileDelete(photo)
        if code != 0 || !FileExist(out) {   ; no OCR installed (3), for one: the names of the buttons may be enough
            if !this.ocrFailed
                CentralNote(code = 3 ? "nota_sem_ocr" : "nota_ocr_falhou", code)
            this.ocrFailed := true, this.noOcr := code = 3
            return []
        }
        text := FileRead(out, "UTF-8")
        try FileDelete(out)   ; é texto da tela da pessoa: não fica guardado
        lines := []
        for raw in StrSplit(text, "`n", "`r")
            if RegExMatch(raw, "^(-?\d+) (-?\d+) (\d+) (\d+)\t(.*)$", &m)
                lines.Push({x: Integer(m[1]) + (list ? x1 : 0), y: Integer(m[2]) + (list ? y1 : 0), w: Integer(m[3]), h: Integer(m[4]), text: m[5]})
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
        CentralHoldScreen(true)
        try found := ImageSearch(&fx, &fy, wx, wy, wx + ww - 1, y2, "*w" iw " *h" ih " *" CentralImgVariation " " path)
        catch as err
            throw Trouble("sem_recorte", path, err.Message)
        finally
            CentralHoldScreen(false)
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

; Onde este campo da tabela está num texto lido da tela, sem contar acentos nem maiúsculas; 0 se não está. size: as letras dele.
CentralFoundIn(text, value, &size := 0) {
    for word in AppWords(value)
        if at := InStr(Fold(text), Fold(word)) {
            size := StrLen(word)
            return at
        }
    return 0
}

CentralSameText(text, value) {
    for word in AppWords(value)
        if Fold(text) = Fold(word)
            return true
    return false
}

; Grava um pedaço da tela em .bmp.
CentralSaveArea(path, x, y, w, h) {
    if !bits := CentralCopyArea(x, y, w, h)
        return false
    head := Buffer(54, 0)
    NumPut("ushort", 0x4D42, "uint", 54 + bits.Size, "uint", 0, "uint", 54, "uint", 40, "int", w, "int", h, "ushort", 1, "ushort", 32, head)
    try {
        file := FileOpen(path, "w"), file.RawWrite(head), file.RawWrite(bits), file.Close()
        return true
    }
    return false
}

; Os pontos de um pedaço da tela, 4 bytes cada, com a linha de baixo primeiro; 0 se não deu.
CentralCopyArea(x, y, w, h) {
    screen := DllCall("GetDC", "ptr", 0, "ptr"), dc := DllCall("CreateCompatibleDC", "ptr", screen, "ptr")
    info := Buffer(40, 0)
    NumPut("uint", 40, "int", w, "int", h, "ushort", 1, "ushort", 32, info)
    bitmap := DllCall("CreateDIBSection", "ptr", dc, "ptr", info, "uint", 0, "ptr*", &p := 0, "ptr", 0, "uint", 0, "ptr"), bits := 0
    if bitmap {
        old := DllCall("SelectObject", "ptr", dc, "ptr", bitmap, "ptr"), CentralHoldScreen(true)
        if DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", w, "int", h, "ptr", screen, "int", x, "int", y, "uint", 0xCC0020) {
            DllCall("GdiFlush")
            bits := Buffer(w * h * 4), DllCall("RtlMoveMemory", "ptr", bits, "ptr", p, "uptr", bits.Size)
        }
        CentralHoldScreen(false), DllCall("SelectObject", "ptr", dc, "ptr", old), DllCall("DeleteObject", "ptr", bitmap)
    }
    DllCall("DeleteDC", "ptr", dc), DllCall("ReleaseDC", "ptr", 0, "ptr", screen)
    return bits
}
