#Requires AutoHotkey v2.0 64-bit

; janela-configuracao: a primeira abertura e o item "Configurar…". Pergunta o que é de cada pessoa, grava o config.ini
; e monta o prompt.txt. Só o nome é obrigatório; as cores e o ambiente de nuvem ficam numa segunda coluna,
; recolhida. Um prompt.txt feito à mão só é trocado se a pessoa disser que sim.

global SettingsWindow := 0, SettingsFields := Map()
global SettingsReady := false                        ; every control is there. The download tells its progress at any moment
; The second column shows one of these at a time, or none: button key => {controls, panel}
global SettingsSides := Map()
global SettingsBefore := ""                           ; the answers when the window opened
global SettingsLook := 0                             ; the colours being tried; only "Salvar" keeps them

ShowSettings(*) {
    global SettingsWindow, SettingsFields, SettingsLook
    if SettingsWindow
        return SettingsWindow.Show()
    before := Critical("On")   ; nothing uses the window while it is half made
    saved := CentralSavedAnswers(), SettingsLook := SavedLook()
    for name in ["Cores", "Avancado", "Versao"]
        SettingsSides[name] := {controls: [], panel: 0}
    SettingsWindow := AppWindow(ProductName ": configurar"), wide := 460, second := SettingsWindow.MarginX + wide + 26
    MonitorGetWorkArea(, , &top, , &bottom), room := (bottom - top) * 96 / A_ScreenDPI, tight := room <= 640, gap := tight ? 4 : 12   ; tighter on a small screen
    SettingsWindow.Heading("Configurar o " ProductName, wide)
    SettingsWindow.AddText("xm y+" gap + 4 " w" wide, tight ? "Ficam só neste computador e viram as instruções da Central."
        : "Estas respostas ficam só neste computador. Elas viram as instruções da Central, a sessão do app do Claude com quem você conversa por voz.")
    Field("Nome", "Seu nome")
    Field("Tratamento", "Como quer ser chamado(a)? Em branco, uso o seu nome")
    Choice("Idioma", "Em que idioma ela deve responder?", ["português do Brasil", "inglês", "espanhol"])
    Choice("Persona", "Jeito de falar (escolha ou escreva o seu)", ["natural, sem personagem", "mordomo elegante e levemente irônico", "direta e bem-humorada"])
    SettingsWindow.AddText("xm y" SettingsWindow.below + gap " w" wide, tight ? "Regras extras (opcional), uma por linha" : "Regras extras (opcional): o que mais ela deve saber ou seguir, uma por linha")
    SettingsFields["Regras"] := SettingsWindow.Field("xm", 4, wide, saved["Regras"], room > 700 ? 5 : room > 640 ? 3 : 2)
    Check("LigarVoz", "Ligar a voz ao abrir a Central", saved.Get("LigarVoz", "0") = "1", "xm y" SettingsWindow.below + (tight ? 6 : 11), 250)
    Check("Iniciar", "Iniciar com o Windows", StartsWithWindows(), "x+10 yp", 200)
    Check("AvisarVersao", "Avisar quando houver versão nova", UpdateWanted(), "xm y+4", wide)
    SettingsWindow.Button("xm y+" (tight ? 10 : 18), "Salvar", (*) => SaveSettings(), true, 90).Opt("+Default")
    SettingsWindow.Button("x+10 yp", "Agora não", CloseSettings, false, 100)
    SettingsFields["Cores"] := SettingsWindow.Button("x+10 yp", "Cores", (*) => ShowSide(SideShown("Cores") ? "" : "Cores"), false, 80)
    SettingsFields["Avancado"] := SettingsWindow.Button("x+10 yp", "Opções avançadas", (*) => ShowSide(SideShown("Avancado") ? "" : "Avancado"), false, 160)
    bottom := AddVersion(tight, wide)
    AddNews(second, bottom)
    AddColors(second)

    ; Ambiente de nuvem, numa segunda coluna
    chosen := (saved.Get("EnvironmentName", "") . saved.Get("EnvironmentId", "")) != ""
    Advanced(SettingsWindow.Label("x" second + 16 " y" SettingsWindow.MarginY + 14 " w318", "Em qual ambiente de nuvem do Claude Code criar a Central?", "soft"))
    SettingsFields["AmbienteDoApp"] := Advanced(SettingsWindow.Mark("Radio", "xp y+10 w318 Group" (chosen ? "" : " Checked"), "O que o app já usa (recomendado)", "soft"))
    SettingsFields["AmbienteOutro"] := Advanced(SettingsWindow.Mark("Radio", "xp y+4 w318" (chosen ? " Checked" : ""), "Outro, que eu digo pelo nome", "soft"))
    Advanced(SettingsWindow.Label("xp y+14 w318", "Nome do ambiente, igual ao que aparece no app do Claude", "soft"))
    SettingsFields["EnvironmentName"] := Advanced(SettingsWindow.Field("xp", 4, 318, saved.Get("EnvironmentName", "")))
    Advanced(SettingsWindow.Label("x" second + 16 " y" SettingsWindow.below + 12 " w318", "Código do ambiente. Pode ficar em branco; se você souber, começa com env_", "soft"))
    SettingsFields["EnvironmentId"] := Advanced(SettingsWindow.Field("xp", 4, 318, saved.Get("EnvironmentId", "")))
    SettingsSides["Avancado"].panel := SettingsWindow.Panel(second, SettingsWindow.MarginY, 350, SettingsWindow.below + 16 - SettingsWindow.MarginY)
    for name in ["AmbienteDoApp", "AmbienteOutro"]
        SettingsFields[name].OnEvent("Click", (*) => MarkEnvironment())
    MarkEnvironment()
    global SettingsReady := true
    ShowSide(UpdateFound != "" ? "Versao" : chosen ? "Avancado" : ""), UpdateShown()
    global SettingsBefore := SettingsNow()

    SettingsWindow.OnEvent("Close", CloseSettings), SettingsWindow.OnEvent("Escape", CloseSettings)
    SettingsWindow.Show("AutoSize Center")
    SettingsFields["Nome"].Focus()
    Critical(before)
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
        SettingsSides["Avancado"].controls.Push(control)
        return control
    }
    Check(key, label, on, place, width) {
        SettingsFields[key] := SettingsWindow.Mark("Checkbox", place " w" width (on ? " Checked" : ""), label)
    }
}

; A faixa da versão, embaixo dos botões: a instalada e o botão de procurar ou, havendo uma nova, o que mostra a coluna dela.
; Devolve onde a faixa acaba.
AddVersion(tight, wide) {
    global UpdateState
    if UpdateState != "asking"
        UpdateState := ""
    SettingsFields["Avancado"].GetPos(, &top, , &high), top += high + (tight ? 8 : 16), left := SettingsWindow.MarginX
    inside := tight ? 4 : 8
    SettingsFields["Faixa"] := SettingsWindow.Panel(left, top, wide, 36 + 2 * inside)
    SettingsFields["Versao"] := SettingsWindow.Label("x" left + 14 " y" top + inside " w" wide - 254 " h38", "", "soft")
    SettingsFields["Procurar"] := SettingsWindow.Button("x" left + wide - 228 " y" top + inside, "", (*) => UpdateFound = "" ? UpdateByHand() : ShowSide(SideShown("Versao") ? "" : "Versao"), false, 220, "soft")
    SettingsFields["Procurar"].Visible := UpdateInstalled != ""   ; the source code has no number to compare
    return top + 36 + 2 * inside
}

; A coluna da versão nova: o aviso, "Atualizar agora" com o andamento e, logo abaixo, o que mudou desde a instalada.
AddNews(left, bottom) {
    x := left + 16, y := SettingsWindow.MarginY + 14
    line := SettingsWindow.LineHeight(), rows := Max(6, Floor((bottom - 16 - (y + 148 + line)) / line))
    SettingsFields["Aviso"] := Side(SettingsWindow.Label("x" x " y" y " w318 h40", "", "soft"))
    SettingsFields["Andamento"] := SettingsWindow.Bar(x, y + 46, 318, 6)
    SettingsFields["Atualizar"] := Side(SettingsWindow.Button("x" x " y" y + 60, "Atualizar agora", (*) => UpdatePhase = "" ? UpdateNow() : UpdateCancel(), true, 318, "soft"))
    Side(SettingsWindow.Label("x" x " y" y + 112 " w318", "O que mudou", "soft"))
    SettingsFields["Mudancas"] := Side(SettingsWindow.Field("xp", 4, 318, "", rows)), SettingsFields["Mudancas"].Opt("+ReadOnly")
    SettingsFields["Mudancas"].rows := rows, SettingsFields["Mudancas"].OnEvent("Focus", FromTheTop)
    SettingsSides["Versao"].panel := SettingsWindow.Panel(left, SettingsWindow.MarginY, 350, Max(SettingsWindow.below + 16, bottom) - SettingsWindow.MarginY)
    SettingsWindow.Raise(SettingsFields["Andamento"])

    ; Tab selects everything, and the text would be shown from its end
    FromTheTop(control, *) {
        SendMessage(0xB0, start := Buffer(4), end := Buffer(4), control)   ; EM_GETSEL
        if !NumGet(start, "uint") && NumGet(end, "uint")
            SendMessage(0xB1, 0, 0, control), SendMessage(0xB7, 0, 0, control)   ; EM_SETSEL, EM_SCROLLCARET
    }
    Side(control) {
        SettingsSides["Versao"].controls.Push(control)
        return control
    }
}

; A resposta ou o andamento mudou: põe na faixa e na coluna, se a janela estiver aberta.
UpdateShown() {
    if !SettingsReady
        return
    before := Critical("On")   ; the window does not close halfway
    now := "Versão " UpdateInstalled "`n", shown := SideShown("Versao")
    Put("Versao", UpdateInstalled = "" ? "Versão do código-fonte" : now (UpdateFound != "" ? "A " UpdateFound " está disponível."
        : UpdateState = "asking" ? "Procurando…" : UpdateState = "latest" ? "Você já tem a mais nova." : UpdateState = "failed" ? "Não deu para conferir agora." : "Instalada neste computador."))
    Put("Procurar", UpdateFound = "" ? "Procurar atualização agora" : shown ? "Esconder a versão nova" : "Ver a versão nova")
    SettingsFields["Faixa"].line := UpdateFound = "" ? "soft" : "focus"

    done := UpdatePhase = "baixando" && UpdateJob.size ? Min(1, UpdateJob.got / UpdateJob.size) : UpdatePhase = "esperando" || UpdatePhase = "instalando" ? 1 : 0
    going := "Versão " (UpdatePhase = "" ? UpdateFound : UpdateJob.version)
    switch UpdatePhase {
        case "": Put("Aviso", going " disponível`nA sua é a " UpdateInstalled ".")
        case "conferindo": Put("Aviso", going "`nPreparando…")
        case "baixando": Put("Aviso", going "`nBaixando: " Round(100 * done) "% de " StrReplace(Round(UpdateJob.size / 1048576, 1), ".", ",") " MB")
        case "esperando": Put("Aviso", going " baixada`nEsperando a Central terminar de abrir…")
        case "instalando": Put("Aviso", "Instalando a versão " UpdateJob.version "`nO " ProductName " fecha e abre de novo sozinho.")
    }
    Put("Atualizar", UpdatePhase = "" ? "Atualizar agora" : UpdatePhase = "instalando" ? "Instalando…" : "Cancelar")
    SettingsFields["Atualizar"].Enabled := UpdatePhase != "instalando"
    SettingsWindow.Fill(SettingsFields["Andamento"], shown && UpdatePhase != "" ? done : "")
    if shown {
        UpdateReadNews()
        news := UpdateNews.state = "pronto" ? UpdateNews.text : UpdateNews.state = "falhou" ? "Não deu para carregar o que mudou. Você pode atualizar mesmo assim." : "Carregando…"
        if Put("Mudancas", news) && !SettingsWindow.plain
            AppWindow.FitBar(SettingsFields["Mudancas"], SettingsFields["Mudancas"].rows)
    }
    Critical(before)

    ; Only what changed: a screen reader and the scrolling stay where they were
    Put(key, text) {
        control := SettingsFields[key]
        if StrReplace(control.Text, "`r") == StrReplace(text, "`r")
            return false
        control.Text := text
        return true
    }
}

; A coluna das cores: as das janelas e do holograma, o fundo e, se a pessoa quiser, outra cor só para o holograma.
AddColors(left) {
    x := left + 16, y := SettingsWindow.MarginY + 14
    SettingsFields["CorDe"] := Title("")   ; ShowSide says whose colour it is
    Group("window", LookColors, "main")
    Title("Fundo das janelas")
    Group("ground", LookGrounds, "back")
    SettingsFields["HologramaAparte"] := Side(SettingsWindow.Mark("Checkbox", "x" x " y" y " w318" (SettingsLook.apart ? " Checked" : ""), "Outra cor no holograma", "soft"))
    SettingsFields["HologramaAparte"].OnEvent("Click", (*) => TryLook()), y += 34
    if SettingsWindow.plain
        Side(SettingsWindow.Label("x" x " y" y " w318", "Com o alto contraste do Windows ligado, as janelas usam as cores dele.")), y += 44
    SettingsSides["Cores"].panel := SettingsWindow.Panel(left, SettingsWindow.MarginY, 350, 0), SettingsSides["Cores"].short := y - SettingsWindow.MarginY
    Group("hologram", LookColors, "lit"), SettingsSides["Cores"].tall := y - SettingsWindow.MarginY

    Title(text) {
        y += 24
        return Side(SettingsWindow.Label("x" x " y" y - 24 " w318", text, "soft"))
    }
    ; Three to a row; the arrow keys go through them in this order
    Group(name, items, tone) {
        for item in items {
            control := Side(SettingsWindow.Swatch("x" x + 106 * Mod(A_Index - 1, 3) " y" y + 32 * ((A_Index - 1) // 3) " w106"
                . (A_Index = 1 ? " Group" : "") (item.key = SettingsLook.%name% ? " Checked" : ""), item.name, item.%tone%, "soft"))
            SettingsFields[name " " item.key] := control, control.OnEvent("Click", (*) => TryLook())
        }
        y += 32 * Ceil(items.Length / 3) + 12
    }
    Side(control) {
        SettingsSides["Cores"].controls.Push(control)
        return control
    }
}

; O que está marcado passa a valer na janela Configurar e no holograma, sem gravar.
TryLook() {
    global SettingsLook
    before := SettingsLook, apart := SettingsFields["HologramaAparte"].Value, window := Marked("window", LookColors)
    SettingsLook := {window: window, ground: Marked("ground", LookGrounds), apart: apart, hologram: apart && before.apart ? Marked("hologram", LookColors) : window}
    ShowLook()
    if apart != before.apart
        ShowSide("Cores")

    Marked(name, items) {
        for item in items
            if SettingsFields[name " " item.key].Value
                return item.key
    }
}

; Marca a escolha em SettingsLook e pinta a janela e o holograma com ela.
ShowLook() {
    for name, items in Map("window", LookColors, "ground", LookGrounds, "hologram", LookColors)
        for item in items
            SettingsFields[name " " item.key].Value := item.key = SettingsLook.%name%
    SettingsFields["HologramaAparte"].Value := SettingsLook.apart
    SettingsWindow.Recolor(SettingsLook.window, SettingsLook.ground, SettingsLook.hologram)
    SendColor(SettingsLook.hologram)   ; holograma.ahk
}

; Uma cor foi escolhida no menu do ícone, e já está gravada.
SettingsTakeLook() {
    global SettingsLook
    if SettingsReady
        SettingsLook := SavedLook(), ShowLook(), SideShown("Cores") ? ShowSide("Cores") : 0
}

SideShown(key) => !SettingsSides[key].panel.HasOwnProp("off")

; key: "Cores", "Avancado", "Versao" ou "" para nenhuma.
ShowSide(key) {
    for name, side in SettingsSides {
        for control in side.controls
            control.Visible := name = key
        if name = key
            side.panel.DeleteProp("off")
        else
            side.panel.off := true
    }
    for item in LookColors
        SettingsFields["hologram " item.key].Visible := key = "Cores" && SettingsLook.apart
    SettingsFields["CorDe"].Text := SettingsLook.apart ? "Cor das janelas" : "Cor das janelas e do holograma"
    SettingsSides["Cores"].panel.at[4] := SettingsLook.apart ? SettingsSides["Cores"].tall : SettingsSides["Cores"].short
    SettingsFields["Avancado"].Text := key = "Avancado" ? "Menos opções" : "Opções avançadas"
    if key = "Versao"
        UpdateReadNews(true)
    UpdateShown()
    if DllCall("IsWindowVisible", "ptr", SettingsWindow.Hwnd)
        SettingsWindow.Show("AutoSize Center")
}

; Nome e código só valem para "outro".
MarkEnvironment() {
    for name in ["EnvironmentName", "EnvironmentId"]
        SettingsWindow.Enable(SettingsFields[name], SettingsFields["AmbienteOutro"].Value)
}

CloseSettings(*) {
    global SettingsWindow, SettingsReady := false
    before := Critical("On")
    SettingsWindow.Destroy(), SettingsWindow := 0
    SettingsFields.Clear(), SettingsSides.Clear()
    Critical(before)
    SendColor()   ; back to the saved one, if another was being tried
}

; O que está na janela, para saber se algo mudou sem ser salvo. As cores são comparadas com as gravadas.
SettingsNow() {
    text := ""
    for key in ["Nome", "Tratamento", "Idioma", "Persona", "Regras", "EnvironmentName", "EnvironmentId"]
        text .= SettingsFields[key].Text "`n"
    for key in ["LigarVoz", "Iniciar", "AvisarVersao", "AmbienteOutro"]
        text .= SettingsFields[key].Value "`n"
    return text
}

SettingsChanged() {
    saved := SavedLook()
    return !(SettingsNow() == SettingsBefore) || SettingsLook.window != saved.window || SettingsLook.ground != saved.ground || SettingsLook.hologram != saved.hologram
}

; Antes de atualizar, que fecha o programa. false: a pessoa desistiu, ou falta acertar algo para salvar.
SettingsSettled() {
    if !SettingsWindow || !SettingsChanged()
        return true
    answer := AskPerson("Salvar antes de atualizar?", "Você mudou respostas em Configurar e ainda não salvou. Para atualizar, o " ProductName " fecha e abre de novo.",
        [["Salvar e atualizar", "save"], ["Atualizar sem salvar", "drop"], ["Não atualizar", ""]], {owner: SettingsWindow})
    if answer = "drop"
        CloseSettings()
    return answer = "drop" || answer = "save" && SaveSettings(true) = true
}

; quiet: grava e fecha, sem dizer mais nada. Devolve true se gravou.
SaveSettings(quiet := false) {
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
        ShowSide("Avancado")
        return Tell("Confira o ambiente", problem)
    }
    if prompt = "" && !handmade
        return Tell("Falta o seu nome", "É com ele que a Central vai tratar você. O resto pode ficar como está.")
    if handmade && changed
        changed := AskPerson("Trocar as instruções da Central?", "As atuais (prompt.txt) foram escritas à mão.`n`n"
            . "Se trocar pelas montadas com estas respostas, elas ficam guardadas em prompt-anterior.txt. Se deixar como estão, as respostas e as regras extras novas não entram.",
            [["Trocar", "Yes"], ["Deixar como estão", "No"]], {safe: 2, owner: SettingsWindow}) = "Yes"

    first := !before.Has("Nome")
    for key in ["LigarVoz", "AvisarVersao"]
        values[key] := SettingsFields[key].Value
    try {
        if !FileExist(CentralConfigFile)
            ReplaceFile(CentralConfigFile, "; Configuração do " ProductName ". Só neste computador: não publique este arquivo.`r`n")
        rules := values.Delete("Regras")   ; several lines: it has a file of its own
        WritePairs(CentralConfigFile, values)
        CentralWriteRules(rules)
        if changed || !hasPrompt
            CentralWritePrompt(prompt, handmade)
        UseLook(SettingsLook)
    } catch as err
        return Tell("Não consegui gravar a configuração", err.Message, true)
    if SettingsFields["Iniciar"].Value != StartsWithWindows()
        SetStartWithWindows(SettingsFields["Iniciar"].Value)
    MarkProgramItems()
    CloseSettings()
    Log("Configuração gravada")
    if quiet
        return true
    UpdateSoon()
    if !first
        return (Notify("Pronto. Win+Alt+C abre a sua Central."), true)
    if AskPerson("Tudo pronto", "Para conversar, aperte Win+Alt+C: a sua Central abre no app do Claude. Na primeira vez ela é criada: não mexa no mouse nem no teclado até aparecer o aviso de que ficou pronta.`n`n"
        . "Quer abrir agora?", [["Abrir agora", "Yes"], ["Depois", "No"]]) = "Yes"
        OpenCentral(true)

    Tell(title, text, trouble := false) => AskPerson(title, text, [["Entendi", ""]], {owner: SettingsWindow, trouble: trouble})
}
