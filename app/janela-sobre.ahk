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
    AboutWindow := AppWindow(T("sobre_janela", ProductName)), AboutWindow.MarginX := 20, AboutWindow.MarginY := 18, wide := 534
    AboutWindow.Heading(T("sobre_titulo", ProductName), wide)
    AboutFields["PainelVersao"] := AboutWindow.Panel(20, 58, wide, 0)
    AboutFields["Versao"] := AboutWindow.Title("x34 y66 w506", UpdateInstalled = "" ? T("versao_fonte") : TestBuild != "" ? T("versao_teste", TestBuild) : T("versao", UpdateInstalled), "soft")
    AboutFields["Situacao"] := AboutWindow.Label("x34 y87 w506", "", "soft")
    AboutFields["Andamento"] := AboutWindow.Bar(34, 109, 506, 6), AboutWindow.Raise(AboutFields["Andamento"])
    AboutFields["TituloMudancas"] := AboutWindow.Label("x34 y119 w506", T("o_que_mudou"), "soft")
    AboutFields["Mudancas"] := AboutWindow.Field(34, 6, 506, "", 7), AboutFields["Mudancas"].Opt("+ReadOnly")
    AboutFields["Mudancas"].OnEvent("Focus", FromTheTop), AboutFields["Fim"] := AboutWindow.below + 10
    Button("Atualizar", 34, T("atualizar_agora"), (*) => UpdatePhase = "" ? UpdateNow() : UpdateCancel(), "soft")
    Button("Procurar", 34, T("procurar_agora"), (*) => UpdateByHand(), "soft")
    AboutFields["AvisarVersao"] := AboutWindow.Mark("Checkbox", "x34 y0 w506" (UpdateWanted() ? " Checked" : ""), T("avisar_versao"), "soft")
    AboutFields["AvisarVersao"].OnEvent("Click", (control, *) => UpdateSetWanted(control.Value))
    AboutFields["PainelAjuda"] := AboutWindow.Panel(20, 0, wide, 78)
    AboutFields["TituloAjuda"] := AboutWindow.Title("x34 y0 w506", T("quando_falha"), "soft")
    Button("Diagnostico", 34, T("copiar_diagnostico"), CopyFromAbout, "soft"), Button("Medidores", 0, T("medidores"), ToggleDiagnostics, "soft")
    Button("Pagina", 20, T("pagina_projeto"), (*) => OpenPage(ProjectPage)), Button("Licenca", 0, T("licenca"), (*) => OpenPaper("LICENCA.txt", "..\LICENSE"))
    Button("Licencas", 0, T("licencas"), (*) => OpenPaper(T("licencas_arquivo"), "..\instalador\textos\" T("licencas_arquivo"))), Button("Fechar", 20, T("fechar"), CloseAbout)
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

; A janela aberta, no idioma que acabou de ser escolhido em Configurar. Uma pergunta feita por ela a segura: aí fica como está.
RetellAbout() {
    if UpdateNews.HasOwnProp("raw") && UpdateNews.state = "pronto"   ; the headings
        UpdateNews.text := NewsBetween(UpdateNews.raw, UpdateInstalled, UpdateNews.version)
    if !AboutWindow || !DllCall("IsWindowEnabled", "ptr", AboutWindow.Hwnd)
        return
    WinGetPos(&x, &y, , , AboutWindow)
    CloseAbout(), ShowAbout(), WinMove(x, y, , , AboutWindow)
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
    Put("Atualizar", T(UpdatePhase = "" ? "atualizar_agora" : UpdatePhase = "instalando" ? "instalando" : "cancelar"))
    AboutFields["Atualizar"].Enabled := UpdatePhase != "instalando"
    AboutFields["Procurar"].Visible := UpdateInstalled != "" && UpdatePhase = ""
    if news {
        UpdateReadNews()
        text := UpdateNews.state = "pronto" ? UpdateNews.text : T(UpdateNews.state = "falhou" ? "mudancas_falhou" : "carregando")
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
        case "conferindo": return T("preparando_versao", UpdateJob.version)
        case "baixando": return T("baixando_versao", UpdateJob.version, Round(100 * done))
        case "esperando": return T("esperando_central", UpdateJob.version)
        case "instalando": return T("instalando_versao", UpdateJob.version, ProductName)
    }
    if UpdateInstalled = ""
        return T("sem_numero")
    if UpdateState = "asking"
        return T("procurando")
    there := UpdateFound = "" ? "" : T("versao_disponivel", UpdateFound)
    if UpdateState = "failed"
        return RTrim(T("nao_conferi") " " there)
    if there != ""
        return there
    ; Asked today, it is still true
    return UpdateState = "latest" || ReadPairs(UpdateFile).Get("Consulta", "") = A_YYYY A_MM A_DD && ReadPairs(UpdateFile).Get("Versao", "") != ""
        ? T("mais_nova") : T("instalada")
}

CopyFromAbout(control, *) {
    control.Text := T(CopyDiagnostic() ? "diagnostico_copiado" : "nao_copiei")
    SetTimer(Back, -1500)

    Back() {
        if AboutWindow
            AboutFields["Diagnostico"].Text := T("copiar_diagnostico")
    }
}

; Uma licença, no Bloco de Notas. source: onde ela está no repositório.
OpenPaper(name, source) {
    path := FileExist(A_ScriptDir "\" name) ? A_ScriptDir "\" name : A_ScriptDir "\" source
    try Run('notepad.exe "' path '"')
    catch
        AskPerson(T("licenca_nao_abriu"), T("licenca_nao_abriu_texto", path), [[T("fechar"), ""]], {trouble: true, owner: AboutWindow})
}
