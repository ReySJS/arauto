#Requires AutoHotkey v2.0 64-bit

; janela-sobre: a versão instalada, a atualização e o que mudou, a ajuda e as licenças.
; Abre pelo item "Sobre…", pela linha da versão nova no menu e pelo clique no aviso dela.

global AboutWindow := 0, AboutFields := Map()
global AboutReady := false      ; every control is there. The download tells its progress at any moment
global AboutNews := ""          ; whether the window has the part of the new version: "" before the first time

ShowAbout(*) {
    global AboutWindow, AboutReady, AboutNews := "", UpdateState
    if AboutWindow {
        AboutWindow.Show()
        return UpdateFound != "" ? AboutFields["Atualizar"].Focus() : 0
    }
    before := Critical("On")   ; nothing uses the window while it is half made
    if UpdateState != "asking"
        UpdateState := ""
    AboutWindow := AppWindow(ProductName ": sobre"), AboutWindow.MarginX := 20, AboutWindow.MarginY := 18, wide := 534
    AboutWindow.Heading("Sobre o " ProductName, wide)
    AboutFields["PainelVersao"] := AboutWindow.Panel(20, 58, wide, 0)
    AboutFields["Versao"] := AboutWindow.Title("x34 y66 w506", UpdateInstalled = "" ? "Versão do código-fonte" : "Versão " UpdateInstalled, "soft")
    AboutFields["Situacao"] := AboutWindow.Label("x34 y87 w506", "", "soft")
    AboutFields["Andamento"] := AboutWindow.Bar(34, 109, 506, 6), AboutWindow.Raise(AboutFields["Andamento"])
    AboutFields["TituloMudancas"] := AboutWindow.Label("x34 y119 w506", "O que mudou", "soft")
    AboutFields["Mudancas"] := AboutWindow.Field(34, 6, 506, "", 7), AboutFields["Mudancas"].Opt("+ReadOnly")
    AboutFields["Mudancas"].OnEvent("Focus", FromTheTop), AboutFields["Fim"] := AboutWindow.below + 10
    Button("Atualizar", 34, "Atualizar agora", (*) => UpdatePhase = "" ? UpdateNow() : UpdateCancel(), "soft")
    Button("Procurar", 34, "Procurar atualização agora", (*) => UpdateByHand(), "soft")
    AboutFields["AvisarVersao"] := AboutWindow.Mark("Checkbox", "x34 y0 w506" (UpdateWanted() ? " Checked" : ""), "Avisar quando houver versão nova", "soft")
    AboutFields["AvisarVersao"].OnEvent("Click", (control, *) => UpdateSetWanted(control.Value))
    AboutFields["PainelAjuda"] := AboutWindow.Panel(20, 0, wide, 78)
    AboutFields["TituloAjuda"] := AboutWindow.Title("x34 y0 w506", "Quando algo não funciona", "soft")
    Button("Diagnostico", 34, "Copiar diagnóstico", CopyFromAbout, "soft"), Button("Medidores", 0, "Medidores de som", ToggleDiagnostics, "soft")
    Button("Pagina", 20, "Página do projeto", (*) => OpenPage(ProjectPage)), Button("Licenca", 0, "Licença (MIT)", (*) => OpenPaper("LICENCA.txt", "..\LICENSE"))
    Button("Licencas", 0, "Licenças de terceiros", (*) => OpenPaper("LICENCAS.txt", "..\instalador\textos\LICENCAS.txt")), Button("Fechar", 20, "Fechar", CloseAbout)
    AboutReady := true, UpdateReadNews(true), UpdateShown()
    AboutWindow.OnEvent("Close", CloseAbout), AboutWindow.OnEvent("Escape", CloseAbout)
    AboutWindow.Show(AboutWindow.size)
    AboutFields[UpdateFound != "" ? "Atualizar" : "Fechar"].Focus()
    Critical(before)

    ; x: 0 para ficar ao lado do anterior. A altura vem depois, em ArrangeAbout.
    Button(key, x, text, action, on := "back") {
        static next := 0
        width := AboutWindow.ButtonWidth(text)
        AboutFields[key] := AboutWindow.Button("x" (x ? x : next) " y0", text, action, false, width, on), next := (x ? x : next) + width + 10
    }
    ; Tab selects everything, and the text would be shown from its end
    FromTheTop(control, *) {
        SendMessage(0xB0, start := Buffer(4), end := Buffer(4), control)   ; EM_GETSEL
        if !NumGet(start, "uint") && NumGet(end, "uint")
            SendMessage(0xB1, 0, 0, control), SendMessage(0xB7, 0, 0, control)   ; EM_SETSEL, EM_SCROLLCARET
    }
}

CloseAbout(*) {
    global AboutWindow, AboutReady := false
    before := Critical("On")
    AboutWindow.Destroy(), AboutWindow := 0, AboutFields.Clear()
    Critical(before)
}

; Os lugares de cada coisa, com a parte da versão nova ou sem ela.
ArrangeAbout(news) {
    global AboutNews := news
    for key in ["TituloMudancas", "Mudancas", "Atualizar"]
        AboutFields[key].Visible := news
    y := news ? AboutFields["Fim"] : 114
    AboutFields["Atualizar"].Move(, y), AboutFields["Atualizar"].GetPos(&x, , &w), AboutFields["Procurar"].Move(news ? x + w + 10 : x, y)
    if UpdateInstalled != ""   ; the source code has no number to compare
        y += 44
    AboutFields["AvisarVersao"].Move(, y), y += 32, AboutFields["PainelVersao"].at[4] := y - 58, y += 8
    AboutFields["PainelAjuda"].at[2] := y, AboutFields["TituloAjuda"].Move(, y + 8)
    for key in ["Diagnostico", "Medidores"]
        AboutFields[key].Move(, y + 32)
    for key in ["Pagina", "Licenca", "Licencas"]
        AboutFields[key].Move(, y + 88)
    AboutFields["Fechar"].Move(, y + 132)
    AboutFields["Atualizar"].main := news, AboutFields["Fechar"].main := !news
    AboutFields[news ? "Atualizar" : "Fechar"].Opt("+Default")
    AboutWindow.size := "w574 h" y + 186 " Center"
    if DllCall("IsWindowVisible", "ptr", AboutWindow.Hwnd)
        AboutWindow.Show(AboutWindow.size), AboutWindow.Repaint()
}

; A resposta ou o andamento mudou: põe na janela, se ela estiver aberta.
UpdateShown() {
    if !AboutReady
        return
    before := Critical("On")   ; the window does not close halfway
    if (news := UpdateFound != "" || UpdatePhase != "") != AboutNews
        ArrangeAbout(news)
    done := UpdatePhase = "baixando" && UpdateJob.size ? Min(1, UpdateJob.got / UpdateJob.size) : UpdatePhase = "esperando" || UpdatePhase = "instalando" ? 1 : 0
    Put("Situacao", UpdateSituation(done))
    AboutWindow.Fill(AboutFields["Andamento"], UpdatePhase = "" ? "" : done)

    AboutFields["Atualizar"].main := UpdatePhase = ""   ; before the text, which paints it
    Put("Atualizar", UpdatePhase = "" ? "Atualizar agora" : UpdatePhase = "instalando" ? "Instalando…" : "Cancelar")
    AboutFields["Atualizar"].Enabled := UpdatePhase != "instalando"
    AboutFields["Procurar"].Visible := UpdateInstalled != "" && UpdatePhase = ""
    if news {
        UpdateReadNews()
        text := UpdateNews.state = "pronto" ? UpdateNews.text : UpdateNews.state = "falhou" ? "Não deu para carregar o que mudou. Você pode atualizar mesmo assim." : "Carregando…"
        if Put("Mudancas", text) && !AboutWindow.plain
            AppWindow.FitBar(AboutFields["Mudancas"], 7)
    }
    Critical(before)

    ; Only what changed: a screen reader and the scrolling stay where they were
    Put(key, text) {
        control := AboutFields[key]
        if StrReplace(control.Text, "`r") == StrReplace(text, "`r")
            return false
        control.Text := text
        return true
    }
}

UpdateSituation(done) {
    switch UpdatePhase {
        case "conferindo": return "Preparando a " UpdateJob.version "…"
        case "baixando": return "Baixando a " UpdateJob.version ": " Round(100 * done) "%"
        case "esperando": return "A " UpdateJob.version " foi baixada. Esperando a Central terminar de abrir…"
        case "instalando": return "Instalando a " UpdateJob.version ". O " ProductName " fecha e abre de novo sozinho."
    }
    if UpdateInstalled = ""
        return "Sem número para comparar com a última publicada."
    if UpdateState = "asking"
        return "Procurando…"
    there := UpdateFound = "" ? "" : "A " UpdateFound " está disponível."
    if UpdateState = "failed"
        return RTrim("Não deu para conferir agora. " there)
    if there != ""
        return there
    ; Asked today, it is still true
    return UpdateState = "latest" || ReadPairs(UpdateFile).Get("Consulta", "") = A_YYYY A_MM A_DD && ReadPairs(UpdateFile).Get("Versao", "") != ""
        ? "Você já tem a mais nova." : "Instalada neste computador."
}

CopyFromAbout(control, *) {
    control.Text := CopyDiagnostic() ? "Diagnóstico copiado" : "Não consegui copiar"
    SetTimer(Back, -1500)

    Back() {
        if AboutWindow
            AboutFields["Diagnostico"].Text := "Copiar diagnóstico"
    }
}

; Uma licença, no Bloco de Notas. source: onde ela está no repositório.
OpenPaper(name, source) {
    path := FileExist(A_ScriptDir "\" name) ? A_ScriptDir "\" name : A_ScriptDir "\" source
    try Run('notepad.exe "' path '"')
    catch
        AskPerson("A licença não abriu", "O arquivo está em:`n" path, [["Fechar", ""]], {trouble: true, owner: AboutWindow})
}
