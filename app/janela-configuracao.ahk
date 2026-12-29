#Requires AutoHotkey v2.0 64-bit

; janela-configuracao: a primeira abertura e o item "Configurar…". Pergunta o que é de cada pessoa, grava o config.ini
; e monta o prompt.txt. Só o nome é obrigatório; o ambiente de nuvem fica nas opções avançadas, recolhidas. Um prompt.txt feito à mão só é trocado se a pessoa disser que sim.

global SettingsWindow := 0, SettingsFields := Map()
global SettingsAdvanced := [], AdvancedPanel := 0    ; the second column, hidden until asked for

ShowSettings(*) {
    global SettingsWindow, SettingsFields, SettingsAdvanced, AdvancedPanel
    if SettingsWindow
        return SettingsWindow.Show()
    saved := CentralSavedAnswers(), SettingsAdvanced := []
    SettingsWindow := AppWindow(ProductName ": configurar"), wide := 460, second := SettingsWindow.MarginX + wide + 26
    MonitorGetWorkArea(, , &top, , &bottom), room := (bottom - top) * 96 / A_ScreenDPI, tight := room <= 640, gap := tight ? 5 : 12   ; tighter on a small screen
    SettingsWindow.Heading("Configurar o " ProductName, wide)
    SettingsWindow.AddText("xm y+" gap + 4 " w" wide, "Estas respostas ficam só neste computador. Elas viram as instruções da Central, "
        . "a sessão do app do Claude com quem você conversa por voz.")
    Field("Nome", "Seu nome")
    Field("Tratamento", "Como quer ser chamado(a)? Em branco, uso o seu nome")
    Choice("Idioma", "Em que idioma ela deve responder?", ["português do Brasil", "inglês", "espanhol"])
    Choice("Persona", "Jeito de falar (escolha ou escreva o seu)", ["natural, sem personagem", "mordomo elegante e levemente irônico", "direta e bem-humorada"])
    SettingsWindow.AddText("xm y" SettingsWindow.below + gap " w" wide, "Regras extras (opcional): o que mais ela deve saber ou seguir, uma por linha")
    SettingsFields["Regras"] := SettingsWindow.Field("xm", 4, wide, saved["Regras"], room > 700 ? 5 : room > 640 ? 3 : 2)
    Check("LigarVoz", "Ligar a voz ao abrir a Central", saved.Get("LigarVoz", "0") = "1", "y" SettingsWindow.below + (tight ? 6 : 11))
    Check("Iniciar", "Iniciar com o Windows", StartsWithWindows(), "y+4")
    SettingsWindow.Button("xm y+" (tight ? 10 : 18), "Salvar", (*) => SaveSettings(), true).Opt("+Default")
    SettingsWindow.Button("x+10 yp", "Agora não", CloseSettings)
    SettingsFields["Avancado"] := SettingsWindow.Button("x" SettingsWindow.MarginX + wide - 170 " yp", "Opções avançadas", (*) => ShowAdvanced(!SettingsAdvanced[1].Visible), false, 170)

    ; Ambiente de nuvem, numa segunda coluna
    chosen := (saved.Get("EnvironmentName", "") . saved.Get("EnvironmentId", "")) != "", soft := SettingsWindow.plain ? "" : " Background" AppWindow.Hex("soft")
    Advanced(SettingsWindow.AddText("x" second + 16 " y" SettingsWindow.MarginY + 14 " w318" soft, "Em qual ambiente de nuvem do Claude Code criar a Central?"))
    SettingsFields["AmbienteDoApp"] := Advanced(SettingsWindow.Mark("Radio", "xp y+10 w318 Group" (chosen ? "" : " Checked"), "O que o app já usa (recomendado)", "soft"))
    SettingsFields["AmbienteOutro"] := Advanced(SettingsWindow.Mark("Radio", "xp y+4 w318" (chosen ? " Checked" : ""), "Outro, que eu digo pelo nome", "soft"))
    Advanced(SettingsWindow.AddText("xp y+14 w318" soft, "Nome do ambiente, igual ao que aparece no app do Claude"))
    SettingsFields["EnvironmentName"] := Advanced(SettingsWindow.Field("xp", 4, 318, saved.Get("EnvironmentName", "")))
    Advanced(SettingsWindow.AddText("x" second + 16 " y" SettingsWindow.below + 12 " w318" soft, "Código do ambiente. Pode ficar em branco; se você souber, começa com env_"))
    SettingsFields["EnvironmentId"] := Advanced(SettingsWindow.Field("xp", 4, 318, saved.Get("EnvironmentId", "")))
    AdvancedPanel := SettingsWindow.Panel(second, SettingsWindow.MarginY, 350, SettingsWindow.below + 16 - SettingsWindow.MarginY)
    for name in ["AmbienteDoApp", "AmbienteOutro"]
        SettingsFields[name].OnEvent("Click", (*) => MarkEnvironment())
    MarkEnvironment()
    ShowAdvanced(chosen)

    SettingsWindow.OnEvent("Close", CloseSettings), SettingsWindow.OnEvent("Escape", CloseSettings)
    SettingsWindow.Show("AutoSize Center")
    SettingsFields["Nome"].Focus()
    Log("Janela de configuração aberta")

    Field(key, label) {
        SettingsWindow.AddText("xm y" (key = "Nome" ? "+" gap : SettingsWindow.below + gap) " w" wide, label)
        SettingsFields[key] := SettingsWindow.Field("xm", 4, wide, saved.Get(key, ""))
    }
    Choice(key, label, options) {
        SettingsWindow.AddText("xm y" SettingsWindow.below + gap " w" wide, label)
        SettingsFields[key] := SettingsWindow.Field("xm", 4, wide, saved.Get(key, "") = "" ? options[1] : saved[key], 1, options)
    }
    Advanced(control) {
        SettingsAdvanced.Push(control)
        return control
    }
    Check(key, label, on, place) {
        SettingsFields[key] := SettingsWindow.Mark("Checkbox", "xm " place " w" wide (on ? " Checked" : ""), label)
    }
}

ShowAdvanced(on) {
    for control in SettingsAdvanced
        control.Visible := on
    if on
        AdvancedPanel.DeleteProp("off")
    else
        AdvancedPanel.off := true
    SettingsFields["Avancado"].Text := on ? "Menos opções" : "Opções avançadas"
    if DllCall("IsWindowVisible", "ptr", SettingsWindow.Hwnd)
        SettingsWindow.Show("AutoSize Center")
}

; Nome e código só valem para "outro".
MarkEnvironment() {
    for name in ["EnvironmentName", "EnvironmentId"]
        SettingsWindow.Enable(SettingsFields[name], SettingsFields["AmbienteOutro"].Value)
}

CloseSettings(*) {
    global SettingsWindow
    SettingsWindow.Destroy(), SettingsWindow := 0
    SettingsFields.Clear()
}

SaveSettings() {
    values := Map(), before := CentralSavedAnswers()
    for key in ["Nome", "Tratamento", "Idioma", "Persona", "EnvironmentName", "EnvironmentId"]
        values[key] := Trim(SettingsFields[key].Text, " `t")
    values["Regras"] := CentralTidyRules(SettingsFields["Regras"].Text)
    problem := ""
    if !SettingsFields["AmbienteOutro"].Value
        values["EnvironmentName"] := values["EnvironmentId"] := ""
    else if values["EnvironmentName"] = "" && values["EnvironmentId"] = ""
        problem := "Falta o nome do ambiente. Se não souber, escolha `"O que o app já usa`"."
    if problem = ""
        problem := CentralEnvironmentProblem(values)
    hasPrompt := true
    try CentralReadPrompt()
    catch
        hasPrompt := false
    handmade := hasPrompt && CentralPromptIsHandmade(before)
    prompt := CentralComposePrompt(values)
    changed := prompt != "" && !(prompt == CentralComposePrompt(before))

    if problem != "" {
        ShowAdvanced(true)
        return Tell("Confira o ambiente", problem)
    }
    if prompt = "" && !handmade
        return Tell("Falta o seu nome", "É com ele que a Central vai tratar você. O resto pode ficar como está.")
    if handmade && changed
        changed := AskPerson("Trocar as instruções da Central?", "As atuais (prompt.txt) foram escritas à mão.`n`n"
            . "Se trocar pelas montadas com estas respostas, elas ficam guardadas em prompt-anterior.txt. Se deixar como estão, as respostas e as regras extras novas não entram.",
            [["Trocar", "Yes"], ["Deixar como estão", "No"]], {safe: 2, owner: SettingsWindow}) = "Yes"

    first := !before.Has("Nome")
    values["LigarVoz"] := SettingsFields["LigarVoz"].Value
    try {
        if !FileExist(CentralConfigFile)
            ReplaceFile(CentralConfigFile, "; Configuração do " ProductName ". Só neste computador: não publique este arquivo.`r`n")
        rules := values.Delete("Regras")   ; several lines: it has a file of its own
        WritePairs(CentralConfigFile, values)
        CentralWriteRules(rules)
        if changed || !hasPrompt
            CentralWritePrompt(prompt, handmade)
    } catch as err
        return Tell("Não consegui gravar a configuração", err.Message, true)
    if SettingsFields["Iniciar"].Value != StartsWithWindows()
        SetStartWithWindows(SettingsFields["Iniciar"].Value)
    MarkProgramItems()
    CloseSettings()
    Log("Configuração gravada")
    if !first
        return TrayTip("Pronto. Win+Alt+C abre a sua Central.", ProductName, 1)
    if AskPerson("Tudo pronto", "Para conversar, aperte Win+Alt+C: a sua Central abre no app do Claude. Na primeira vez ela é criada: não mexa no mouse nem no teclado até aparecer o aviso de que ficou pronta.`n`n"
        . "Quer abrir agora?", [["Abrir agora", "Yes"], ["Depois", "No"]]) = "Yes"
        OpenCentral(true)

    Tell(title, text, trouble := false) => AskPerson(title, text, [["Entendi", ""]], {owner: SettingsWindow, trouble: trouble})
}
