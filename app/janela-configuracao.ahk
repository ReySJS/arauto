#Requires AutoHotkey v2.0 64-bit

; janela-configuracao: a primeira abertura e o item "Configurar…". Pergunta o que é de cada pessoa, grava o config.ini
; e monta o prompt.txt. Um prompt.txt feito à mão só é trocado se a pessoa disser que sim.

global SettingsWindow := 0, SettingsFields := Map()

ShowSettings(*) {
    global SettingsWindow, SettingsFields
    if SettingsWindow
        return SettingsWindow.Show()
    saved := ReadPairs(CentralConfigFile)
    SettingsWindow := Gui("+OwnDialogs", ProductName ": configurar")
    SettingsWindow.SetFont("s10", "Segoe UI")
    SettingsWindow.MarginX := 20, SettingsWindow.MarginY := 16
    SettingsWindow.AddText("w480", "Estas respostas ficam só neste computador. Elas viram as instruções da Central, "
        . "a sessão do app do Claude com quem você conversa por voz.")
    Field("Nome", "Seu nome")
    Field("Tratamento", "Como quer ser chamado(a)? Ex.: Ana, chefe, doutora")
    Choice("Idioma", "Em que idioma ela deve responder?", ["português do Brasil", "inglês", "espanhol"])
    Choice("Persona", "Jeito de falar (escolha ou escreva o seu)", ["nenhuma", "mordomo elegante e levemente irônico", "direta e bem-humorada"])
    Field("EnvironmentName", "Nome do seu ambiente de nuvem, igual ao que aparece no app do Claude, embaixo do campo de mensagem")
    Field("EnvironmentId", "Código desse ambiente. Começa com env_. Para achar, peça a uma sessão do Claude Code na nuvem: "
        . "`"liste os meus ambientes com os IDs`"")
    Check("LigarVoz", "Ligar a voz ao abrir a Central", saved.Get("LigarVoz", "0") = "1", "y+20")
    Check("Iniciar", "Iniciar com o Windows", StartsWithWindows(), "y+8")
    SettingsWindow.AddButton("xm y+20 w110 Default", "Salvar").OnEvent("Click", (*) => SaveSettings())
    SettingsWindow.AddButton("x+10 w110", "Agora não").OnEvent("Click", CloseSettings)
    SettingsWindow.OnEvent("Close", CloseSettings), SettingsWindow.OnEvent("Escape", CloseSettings)
    SettingsWindow.Show()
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
    Check(key, label, on, place) {
        SettingsFields[key] := SettingsWindow.AddCheckbox("xm " place (on ? " Checked" : ""), label)
    }
}

CloseSettings(*) {
    global SettingsWindow
    SettingsWindow.Destroy(), SettingsWindow := 0
    SettingsFields.Clear()
}

SaveSettings() {
    values := Map(), before := ReadPairs(CentralConfigFile)
    for key in ["Nome", "Tratamento", "Idioma", "Persona", "EnvironmentName", "EnvironmentId"]
        values[key] := Trim(SettingsFields[key].Text, " `t")
    hasPrompt := true
    try CentralReadPrompt()
    catch
        hasPrompt := false
    handmade := hasPrompt && CentralPromptIsHandmade(before)
    prompt := CentralComposePrompt(values)
    changed := prompt != "" && !(prompt == CentralComposePrompt(before))

    if problem := CentralEnvironmentProblem(values)
        return MsgBox(problem, ProductName, "Icon!")
    if prompt = "" && !handmade
        return MsgBox("Falta o seu nome ou como quer ser chamado(a).", ProductName, "Icon!")
    if handmade && changed
        changed := MsgBox("As instruções da Central (prompt.txt) foram escritas à mão.`n`nTrocar pelas montadas com estas respostas? "
            . "As atuais ficam guardadas em prompt-anterior.txt.", ProductName, "YesNo Icon? Default2") = "Yes"

    values["LigarVoz"] := SettingsFields["LigarVoz"].Value
    try {
        if !FileExist(CentralConfigFile)
            ReplaceFile(CentralConfigFile, "; Configuração do " ProductName ". Só neste computador: não publique este arquivo.`r`n")
        WritePairs(CentralConfigFile, values)
        if changed || !hasPrompt
            CentralWritePrompt(prompt, handmade)
    } catch as err
        return MsgBox("Não consegui gravar a configuração.`n`n" err.Message, ProductName, "Icon!")
    if SettingsFields["Iniciar"].Value != StartsWithWindows()
        SetStartWithWindows(SettingsFields["Iniciar"].Value)
    MarkProgramItems()
    CloseSettings()
    Log("Configuração gravada")
    TrayTip("Pronto. Win+Alt+C abre a sua Central.", ProductName, 1)
}
