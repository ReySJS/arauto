#Requires AutoHotkey v2.0 64-bit

; janela-configuracao: a primeira abertura e o item "Configurar…". Pergunta o que é de cada pessoa, grava o config.ini
; e monta o prompt.txt. Só o nome é obrigatório; o ambiente de nuvem fica nas opções avançadas, recolhidas. Um prompt.txt feito à mão só é trocado se a pessoa disser que sim.

global SettingsWindow := 0, SettingsFields := Map()
global SettingsAdvanced := []    ; controls of the second column, hidden until asked for

ShowSettings(*) {
    global SettingsWindow, SettingsFields, SettingsAdvanced
    if SettingsWindow
        return SettingsWindow.Show()
    saved := CentralSavedAnswers(), SettingsAdvanced := []
    SettingsWindow := Gui("+OwnDialogs", ProductName ": configurar")
    SettingsWindow.SetFont("s10", "Segoe UI")
    SettingsWindow.MarginX := 20, SettingsWindow.MarginY := 16
    SettingsWindow.AddText("w480", "Estas respostas ficam só neste computador. Elas viram as instruções da Central, "
        . "a sessão do app do Claude com quem você conversa por voz.")
    Field("Nome", "Seu nome")
    Field("Tratamento", "Como quer ser chamado(a)? Em branco, uso o seu nome")
    Choice("Idioma", "Em que idioma ela deve responder?", ["português do Brasil", "inglês", "espanhol"])
    Choice("Persona", "Jeito de falar (escolha ou escreva o seu)", ["natural, sem personagem", "mordomo elegante e levemente irônico", "direta e bem-humorada"])
    SettingsWindow.AddText("xm y+12 w480", "Regras extras (opcional): o que mais ela deve saber ou seguir, uma por linha")
    SettingsFields["Regras"] := SettingsWindow.AddEdit("xm y+4 w480 r5 Multi WantReturn VScroll", saved["Regras"])
    Check("LigarVoz", "Ligar a voz ao abrir a Central", saved.Get("LigarVoz", "0") = "1", "y+14")
    Check("Iniciar", "Iniciar com o Windows", StartsWithWindows(), "y+8")
    SettingsWindow.AddButton("xm y+20 w110 Default", "Salvar").OnEvent("Click", (*) => SaveSettings())
    SettingsWindow.AddButton("x+10 w110", "Agora não").OnEvent("Click", CloseSettings)
    SettingsFields["Avancado"] := SettingsWindow.AddButton("x+90 w160", "")
    SettingsFields["Avancado"].OnEvent("Click", (*) => ShowAdvanced(!SettingsAdvanced[1].Visible))

    ; Ambiente de nuvem, numa segunda coluna
    chosen := (saved.Get("EnvironmentName", "") . saved.Get("EnvironmentId", "")) != ""
    Advanced("Text", "xm+510 ym w360", "Em qual ambiente de nuvem do Claude Code criar a Central?")
    SettingsFields["AmbienteDoApp"] := Advanced("Radio", "xp y+10 w360 Group" (chosen ? "" : " Checked"), "O que o app já usa (recomendado)")
    SettingsFields["AmbienteOutro"] := Advanced("Radio", "xp y+8 w360" (chosen ? " Checked" : ""), "Outro, que eu digo pelo nome")
    Advanced("Text", "xp y+14 w360", "Nome do ambiente, igual ao que aparece no app do Claude")
    SettingsFields["EnvironmentName"] := Advanced("Edit", "xp y+4 w360 r1", saved.Get("EnvironmentName", ""))
    Advanced("Text", "xp y+14 w360", "Código do ambiente. Pode ficar em branco; se você souber, começa com env_")
    SettingsFields["EnvironmentId"] := Advanced("Edit", "xp y+4 w360 r1", saved.Get("EnvironmentId", ""))
    for name in ["AmbienteDoApp", "AmbienteOutro"]
        SettingsFields[name].OnEvent("Click", (*) => MarkEnvironment())
    MarkEnvironment()
    ShowAdvanced(chosen)

    SettingsWindow.OnEvent("Close", CloseSettings), SettingsWindow.OnEvent("Escape", CloseSettings)
    SettingsWindow.Show("AutoSize Center")
    SettingsFields["Nome"].Focus()
    Log("Janela de configuração aberta")

    Field(key, label) {
        SettingsWindow.AddText("xm y+12 w480", label)
        SettingsFields[key] := SettingsWindow.AddEdit("xm y+4 w480 r1", saved.Get(key, ""))
    }
    Choice(key, label, options) {
        SettingsWindow.AddText("xm y+12 w480", label)
        SettingsFields[key] := SettingsWindow.AddComboBox("xm y+4 w480", options)
        SettingsFields[key].Text := saved.Get(key, "") = "" ? options[1] : saved[key]
    }
    Advanced(type, options, text) {
        control := SettingsWindow.Add%type%(options, text)
        SettingsAdvanced.Push(control)
        return control
    }
    Check(key, label, on, place) {
        SettingsFields[key] := SettingsWindow.AddCheckbox("xm " place (on ? " Checked" : ""), label)
    }
}

ShowAdvanced(on) {
    for control in SettingsAdvanced
        control.Visible := on
    SettingsFields["Avancado"].Text := on ? "Menos opções" : "Opções avançadas"
    if DllCall("IsWindowVisible", "ptr", SettingsWindow.Hwnd)
        SettingsWindow.Show("AutoSize Center")
}

; Nome e código só valem para "outro".
MarkEnvironment() {
    for name in ["EnvironmentName", "EnvironmentId"]
        SettingsFields[name].Enabled := SettingsFields["AmbienteOutro"].Value
}

CloseSettings(*) {
    global SettingsWindow
    SettingsWindow.Opt("-OwnDialogs")   ; a later message of this thread must not belong to a window that is gone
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
