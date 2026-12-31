#Requires AutoHotkey v2.0 64-bit

; janela-configuracao: a primeira abertura e o item "Configurar…".
; Aba Central: o que é de cada pessoa. Grava o config.ini e monta o prompt.txt; só o nome é obrigatório.
; Aba Visual: o holograma e as cores, que mudam na hora e só ficam com "Salvar".
; No alto, o idioma do programa: a troca vale na hora, sem perder o que foi digitado, e também só fica com "Salvar".
; Um prompt.txt feito à mão só é trocado se a pessoa disser que sim.

global SettingsWindow := 0, SettingsFields := Map()
global SettingsTabs := ["Central", "Visual"]         ; the names on the screen are aba_central and aba_visual
global SettingsPages := Map()                        ; tab => {controls, panels}
global SettingsBefore := Map()                       ; the answers when the window opened
global SettingsLook := 0                             ; the colours being tried
global SettingsHologram := 0, SettingsHologramBefore := 0   ; the choices of the hologram: in the window, and when it opened
global SettingsTried := false                        ; the hologram is showing choices that were not saved
global SettingsLanguageBefore := ""                  ; the language of the program when the window opened
global SettingsLoose := ""                           ; the place marked for outside the taskbar, seen or not

; As opções de cada grupo; o texto de cada uma é o do prefixo com o nome dela (OptionText)
global SettingsWheres := ["taskbar", "loose"], SettingsSides := ["right", "left"], SettingsBodies := ["none", "glass", "full"], SettingsSizes := ["normal", "large"]
global SettingsPlaces := ["free", "top-left", "top-right", "bottom-left", "bottom-right"]
OptionText(name, option) => T(Map("where", "local_", "side", "lado_", "place", "lugar_", "body", "fundo_", "size", "tamanho_")[name] StrReplace(option, "-", "_"))

ShowSettings(*) {
    global SettingsLook, SettingsHologram, SettingsHologramBefore, SettingsLoose := HologramLoose(), SettingsBefore, SettingsTried := false, SettingsLanguageBefore
    if SettingsWindow
        return SettingsWindow.Show()
    before := Critical("On")   ; nothing uses the window while it is half made
    SettingsLook := SavedLook(), SettingsHologram := HologramChoices(), SettingsHologramBefore := SettingsHologram.Clone()
    SettingsLanguageBefore := CurrentLanguage(), BuildSettings(), SettingsBefore := SettingsNow()
    SettingsWindow.Show(SettingsWindow.size " Center")
    SettingsFields["Nome"].Focus()
    Critical(before)
    Log("Janela de configuração aberta")
}

; Monta a janela, ainda escondida, no idioma do programa. draft: o que estava digitado, se ela está sendo refeita em outro.
BuildSettings(draft := 0) {
    global SettingsWindow
    for name in SettingsTabs
        SettingsPages[name] := {controls: [], panels: []}
    SettingsWindow := AppWindow(T("config_janela", ProductName)), SettingsWindow.MarginX := 20, SettingsWindow.MarginY := 18
    reset := SettingsWindow.ButtonWidth(T("de_fabrica")), save := SettingsWindow.ButtonWidth(T("salvar")), cancel := SettingsWindow.ButtonWidth(T("agora_nao"))
    SettingsWindow.Heading(T("config_titulo", ProductName), 440)
    x := 754 + 16, wide := Map()
    for name in LanguageOrder   ; 30 before the text; the last text ends where the page does, and 16 separate them
        wide[name] := SettingsWindow.MarkWidth(LanguageNames[name]), x -= 30 + wide[name] + 16
    for name in LanguageOrder {   ; each one in its own language, whatever the one in use
        control := SettingsWindow.Mark("Radio", "x" x " y24 w" 30 + wide[name] + 8 (A_Index = 1 ? " Group" : "") (name = CurrentLanguage() ? " Checked" : ""), LanguageNames[name])
        SettingsFields["Idioma " name] := control, control.OnEvent("Click", LanguagePicked.Bind(name)), x += 30 + wide[name] + 16
    }
    SettingsFields["Abas"] := SettingsWindow.Tabs("x20 y58", 734, [T("aba_central"), T("aba_visual")], (control, *) => ShowPage(control.Value))
    bottom := Max(AddCentralPage(20, 394, 102, draft), AddVisualPage(20, 394, 102)) + 10
    SettingsWindow.Button("x20 y" bottom, T("salvar"), (*) => SaveSettings(), true, save > 110 ? save : 90).Opt("+Default")
    SettingsWindow.Button("x+10 yp", T("agora_nao"), CloseSettings, false, cancel)
    SettingsPages["Visual"].controls.Push(SettingsFields["Fabrica"] := SettingsWindow.Button("x" 754 - reset " yp", T("de_fabrica"), FactoryLook, false, reset))
    MarkEnvironment(), MarkLook(), ShowPage(1)
    SettingsWindow.OnEvent("Close", CloseSettings), SettingsWindow.OnEvent("Escape", CloseSettings)
    SettingsWindow.size := "w774 h" bottom + 54
}

; Depois do clique acabar: a janela em que ele foi dado vai embora.
LanguagePicked(chosen, *) => SetTimer(() => SettingsWindow && SettingsFields["Idioma " chosen].Value ? ChangeLanguage(chosen) : 0, -1)

; Refaz a janela no idioma escolhido, no mesmo lugar e na mesma aba, com o que já foi digitado. As cores e o holograma que
; estavam sendo experimentados continuam. Nada é gravado aqui.
ChangeLanguage(chosen) {
    if chosen = CurrentLanguage()
        return
    before := Critical("On"), draft := SettingsNow(), page := SettingsFields["Abas"].Value, old := SettingsWindow
    ; The language of the answers follows the one of the program while nobody chose it
    if CentralSavedAnswers().Get("Idioma", "") = "" && draft["Idioma"] == T("resposta_" CurrentLanguage())
        draft["Idioma"] := TextIn(chosen, "resposta_" chosen)
    for field in ["Idioma", "Persona"]
        draft[field] := AnswerIn(chosen, field, draft[field])
    WinGetPos(&x, &y, , , old), UseLanguage(chosen), RetellAbout(), RetellHologram()
    BuildSettings(draft), ShowPage(page)
    if !SameChoices(SavedLook(), SettingsLook)
        PaintWindows(SettingsLook)
    SettingsWindow.Show("Hide " SettingsWindow.size), WinMove(x, y, , , SettingsWindow), SettingsWindow.Show()
    SettingsFields["Idioma " chosen].Focus(), old.Destroy()
    Critical(before)
    Log("Idioma da janela: " chosen)
}

; Põe um controle ou uma área de apoio numa aba, para aparecer só com ela.
OnPage(name, item) {
    SettingsPages[name].%item is Gui.Control ? "controls" : "panels"%.Push(item)
    return item
}

ShowPage(number) {
    for i, name in SettingsTabs {
        for control in SettingsPages[name].controls
            control.Visible := i = number
        for panel in SettingsPages[name].panels
            i = number ? panel.DeleteProp("off") : panel.off := true
    }
    SettingsFields["Abas"].Value := number
    number = 2 ? ShowWindowColors() : SettingsWindow.Repaint()
}

; left, right, top: onde começam as duas colunas, de 360 cada. Devolve onde a mais comprida acaba.
; draft: as respostas a mostrar, no lugar das gravadas.
AddCentralPage(left, right, top, draft := 0) {
    saved := draft || CentralSavedAnswers(), languages := ["resposta_" CurrentLanguage()], ways := []
    for name in LanguageOrder
        if name != CurrentLanguage()
            languages.Push("resposta_" name)
    for i, key in languages
        languages[i] := T(key)
    for key in ReadyAnswers["Persona"]
        ways.Push(T(key))
    Label("x" left " y" top " w360", T("seu_nome")), Field("Nome", left)
    Below(left, T("tratamento")), Field("Tratamento", left)
    Below(left, T("idioma_resposta")), Field("Idioma", left, , languages)
    Below(left, T("jeito")), Field("Persona", left, , ways)
    y := SettingsWindow.below + 10
    Check("LigarVoz", T("ligar_voz"), draft ? draft["LigarVoz"] : CentralOption("LigarVoz"))
    Check("Iniciar", T("iniciar"), draft ? draft["Iniciar"] : StartsWithWindows()), end := y

    Label("x" right " y" top " w360", T("regras")), Field("Regras", right, 360, , 4)
    top := SettingsWindow.below + 10, x := right + 14
    chosen := draft ? draft["AmbienteOutro"] : (saved.Get("EnvironmentName", "") . saved.Get("EnvironmentId", "")) != ""
    OnPage("Central", SettingsWindow.Title("x" x " y" top + 8 " w332", T("ambiente"), "soft"))
    for one in [["AmbienteDoApp", T("ambiente_do_app"), !chosen], ["AmbienteOutro", T("ambiente_outro"), chosen]] {
        control := SettingsWindow.Mark("Radio", "x" x " y" top + 2 + 28 * A_Index " w332" (A_Index = 1 ? " Group" : "") (one[3] ? " Checked" : ""), one[2], "soft")
        SettingsFields[one[1]] := OnPage("Central", control), control.OnEvent("Click", (*) => MarkEnvironment())
    }
    Label("x" x " y" top + 90 " w332", T("ambiente_nome"), "soft"), Field("EnvironmentName", x, 332)
    Below(x, T("ambiente_codigo"), 332, "soft"), Field("EnvironmentId", x, 332)
    OnPage("Central", SettingsWindow.Panel(right, top, 360, SettingsWindow.below + 14 - top))
    return Max(end, SettingsWindow.below + 14)

    Label(options, text, on := "back") => OnPage("Central", SettingsWindow.Label(options, text, on))
    Below(x, text, wide := 360, on := "back") => Label("x" x " y" SettingsWindow.below + 9 " w" wide, text, on)
    Field(key, x, wide := 360, choices := 0, rows := 1) {
        text := AnswerIn(CurrentLanguage(), key, saved.Get(key, ""))
        SettingsFields[key] := OnPage("Central", SettingsWindow.Field(x, 4, wide, choices && text = "" ? choices[1] : text, rows, choices))
    }
    Check(key, text, on) {
        SettingsFields[key] := OnPage("Central", SettingsWindow.Mark("Checkbox", "x" left " y" y " w360" (on ? " Checked" : ""), text)), y += 28
    }
}

AddVisualPage(left, right, top) {
    x := left, y := top
    Group(T("local"), 1), Choose("where", SettingsWheres, [[0, 0, 152], [152, 0, 184]]), End()
    Group(T("posicao"), 2), Choose("side", SettingsSides, [[0, 0, 152], [0, 1, 152]]), y -= 56   ; one of the two is seen (ShowPlaces)
    Choose("place", SettingsPlaces, [[0, 0, 64], [64, 0, 146], [210, 0, 130], [64, 1, 146], [210, 1, 130]]), End()
    Group(T("mostrar"), 1), Check("words", T("mostrar_texto"), 0, 188), Check("voice", T("mostrar_voz"), 188, 148), y += 28, End()
    Group(T("fundo"), 2), Choose("body", SettingsBodies, thirds := [[0, 0, 112], [112, 0, 112], [224, 0, 112]])
    Check("border", T("borda"), 0, 112), Check("see", T("esfera_translucida"), 112, 148), y += 28, End()
    SettingsFields["TituloTamanho"] := Group(T("tamanho"), 1), Choose("size", SettingsSizes, thirds), End(), bottom := y
    x := right, y := top
    Group(T("cor_holograma"), 3), Swatches("hologram", LookColors, "main"), End()
    Group(T("cor_janelas"), 1), Check("same", T("cor_igual"), 0, 172), y += 28, Swatches("window", LookColors, "main")
    y -= 84, End(), SettingsPages["Visual"].last := [Group(T("fundo_janelas"), 1), Swatches("ground", LookGrounds, "back")*]
    if SettingsWindow.plain
        OnPage("Visual", SettingsWindow.Label("x" right " y" y + 12 + 84 " w360", T("alto_contraste")))
    return Max(bottom, y + 12 + 84)

    ; O nome do grupo e a área de apoio com esta quantidade de linhas.
    Group(title, rows) {
        OnPage("Visual", SettingsWindow.Panel(x, y, 360, 34 + 28 * rows))
        y += 28
        return OnPage("Visual", SettingsWindow.Title("x" x + 14 " y" y - 22 " w332", title, "soft"))
    }
    End() => y += 12
    ; cells: de cada opção, onde começa, em que linha e a largura, das 340 do grupo
    Choose(name, list, cells) {
        for i, one in list {
            control := SettingsWindow.Mark("Radio", Cell(cells[i]*) (i = 1 ? " Group" : ""), OptionText(name, one), "soft")
            SettingsFields[name " " one] := OnPage("Visual", control), control.OnEvent("Click", (*) => TryLook())
        }
        y += 28 * (cells[list.Length][2] + 1)
    }
    Swatches(name, items, tone) {
        made := []
        for i, item in items {
            control := OnPage("Visual", SettingsWindow.Swatch(Cell(112 * Mod(i - 1, 3), (i - 1) // 3, 112) (i = 1 ? " Group" : ""), T("cor_" item.key), item.%tone%, "soft"))
            SettingsFields[name " " item.key] := control, control.OnEvent("Click", (*) => TryLook()), made.Push(control)
        }
        y += 28 * Ceil(items.Length / 3)
        return made
    }
    Check(name, text, over, wide) {
        SettingsFields[name] := OnPage("Visual", SettingsWindow.Mark("Checkbox", Cell(over, 0, wide), text, "soft"))
        SettingsFields[name].OnEvent("Click", (*) => TryLook())
    }
    Cell(over, row, wide) => "x" x + 12 + over " y" y + 28 * row " w" wide - 4
}

; Na barra de tarefas, o lado; fora dela, o lugar.
ShowPlaces() {
    for name, items in Map("side", SettingsSides, "place", SettingsPlaces)
        for item in items
            SettingsFields[name " " item].Visible := (name = "side") = (SettingsHologram.place = "taskbar")
}

; As cores das janelas só aparecem se não forem a do holograma, e empurram o grupo de baixo.
ShowWindowColors() {
    ShowPlaces(), page := SettingsPages["Visual"], more := SettingsLook.apart ? 84 : 0
    for item in LookColors
        SettingsFields["window " item.key].Visible := SettingsLook.apart
    panels := page.panels, panels[-2].at[4] := 62 + more, panels[-1].at[2] := panels[-2].at[2] + 68 + more
    for control in page.last
        control.Move(, panels[-1].at[2] + (A_Index = 1 ? 6 : 28))
    SettingsWindow.Repaint()
}

; O que está marcado na aba Visual passa a valer nas janelas e no holograma, sem gravar.
TryLook() {
    global SettingsLook, SettingsHologram, SettingsLoose := Marked("place", SettingsPlaces)
    was := SettingsLook, apart := !SettingsFields["same"].Value, hologram := Marked("hologram", LookColors)
    SettingsLook := {hologram: hologram, window: apart && was.apart ? Marked("window", LookColors) : hologram, ground: Marked("ground", LookGrounds), apart: apart}
    made := {place: SettingsFields["where taskbar"].Value ? "taskbar" : SettingsLoose, side: Marked("side", SettingsSides), body: Marked("body", SettingsBodies), size: Marked("size", SettingsSizes)}
    for name in ["words", "voice", "border", "see"]
        made.%name% := !!SettingsFields[name].Value
    before := SettingsHologram, SettingsHologram := made
    ShowLook(was, before)

    Marked(name, items) {
        for item in items
            if SettingsFields[name " " (key := item is String ? item : item.key)].Value
                return key
    }
}

FactoryLook(*) {
    global SettingsLook, SettingsHologram
    was := SettingsLook, before := SettingsHologram
    SettingsLook := {hologram: DefaultColor, window: DefaultColor, ground: DefaultGround, apart: false}, SettingsHologram := HologramFactory()
    ShowLook(was, before)
}

; Marca a escolha na janela e a mostra: só o que mudou desde was e before.
ShowLook(was, before) {
    global SettingsTried
    MarkLook()
    if !SameChoices(was, SettingsLook)
        PaintWindows(SettingsLook), SendColor(SettingsLook.hologram)   ; holograma.ahk
    if !SameChoices(before, SettingsHologram)
        HologramApply(SettingsHologram, false), SettingsTried := true
}

MarkLook() {
    for name, items in Map("window", LookColors, "ground", LookGrounds, "hologram", LookColors)
        for item in items
            Put(name " " item.key, item.key = SettingsLook.%name%)
    for name, items in Map("side", SettingsSides, "body", SettingsBodies, "size", SettingsSizes)
        for item in items
            Put(name " " item, item = SettingsHologram.%name%)
    for name in ["words", "voice", "border", "see"]
        Put(name, SettingsHologram.%name%)
    Put("same", !SettingsLook.apart), inBar := SettingsHologram.place = "taskbar"
    Put("where taskbar", inBar), Put("where loose", !inBar)
    for item in SettingsPlaces
        Put("place " item, item = (inBar ? SettingsLoose : SettingsHologram.place))
    for one in SettingsSizes
        if SettingsFields["size " one].Enabled = inBar
            SettingsFields["size " one].Enabled := !inBar
    title := T(inBar ? "tamanho_na_barra" : "tamanho")
    if SettingsFields["TituloTamanho"].Text != title
        SettingsFields["TituloTamanho"].Text := title
    if SettingsFields["Abas"].Value = 2 && (SettingsFields["window " DefaultColor].Visible != SettingsLook.apart || SettingsFields["side right"].Visible != inBar)
        ShowWindowColors()

    Put(key, on) {   ; only what changed: a screen reader stays where it was
        if SettingsFields[key].Value != on
            SettingsFields[key].Value := on
    }
}

SameChoices(a, b) {
    for name, value in a.OwnProps()
        if !(b.%name% = value)
            return false
    return true
}

; Pinta as janelas abertas com estas cores.
PaintWindows(look) {
    for window in [SettingsWindow, AboutWindow]
        if window
            window.Recolor(look.window, look.ground, look.hologram)
}

; Uma opção que também está no menu mudou por ele.
SettingsTell(key, on) {
    if SettingsWindow
        SettingsFields[key].Value := on, SettingsBefore[key] := on
}

; Nome e código só valem para "outro".
MarkEnvironment() {
    for name in ["EnvironmentName", "EnvironmentId"]
        SettingsWindow.Enable(SettingsFields[name], SettingsFields["AmbienteOutro"].Value)
}

; keep: o holograma já está como foi escolhido.
; O idioma volta ao gravado, junto com o resto.
CloseSettings(keep := false, *) {
    keep := keep == true
    global SettingsWindow
    before := Critical("On")
    SettingsWindow.Destroy(), SettingsWindow := 0
    SettingsFields.Clear(), SettingsPages.Clear()
    Critical(before)
    look := SavedLook()
    if !SameChoices(look, SettingsLook)   ; back to the saved ones, if others were being tried
        PaintWindows(look), SendColor()
    if SettingsTried && !keep
        HologramSaved()
    if (language := SavedLanguage()) != CurrentLanguage()
        UseLanguage(language), RetellAbout(), RetellHologram()
}

; As respostas da aba Central, para saber se algo mudou sem ser salvo.
SettingsNow() {
    now := Map()
    for key in ["Nome", "Tratamento", "Idioma", "Persona", "Regras", "EnvironmentName", "EnvironmentId"]
        now[key] := SettingsFields[key].Text
    for key in ["LigarVoz", "Iniciar", "AmbienteOutro"]
        now[key] := SettingsFields[key].Value
    return now
}

SettingsChanged() {
    if CurrentLanguage() != SettingsLanguageBefore
        return true
    for key, value in SettingsNow()   ; a ready answer is the same one in any language
        if !(AnswerIn("pt", key, value) == AnswerIn("pt", key, SettingsBefore[key]))
            return true
    return !SameChoices(SavedLook(), SettingsLook) || !SameChoices(SettingsHologramBefore, SettingsHologram)
}

; Antes de atualizar, que fecha o programa. false: a pessoa desistiu, ou falta acertar algo para salvar.
SettingsSettled() {
    if !SettingsWindow || !SettingsChanged()
        return true
    answer := AskPerson(T("antes_de_atualizar"), T("antes_de_atualizar_texto", ProductName),
        [[T("salvar_e_atualizar"), "save"], [T("atualizar_sem_salvar"), "drop"], [T("nao_atualizar"), ""]], {owner: AboutWindow || SettingsWindow})
    if !SettingsWindow   ; closed during the question
        return answer != ""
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
        problem := "falta_ambiente"
    if problem = ""
        problem := CentralEnvironmentProblem(values)
    hasPrompt := true
    try CentralReadPrompt()
    catch
        hasPrompt := false
    handmade := hasPrompt && CentralPromptIsHandmade(before)
    ; What was written by hand is only at stake if an answer changed. The ones built here also follow the language of the program
    language := CurrentLanguage(), prompt := CentralComposePrompt(values, language)
    changed := prompt != "" && (!(prompt == CentralComposePrompt(before, language)) || !handmade && language != SavedLanguage())

    if problem != "" {
        ShowPage(1)
        return Tell(T("confira_ambiente"), T(problem))
    }
    if prompt = "" && !handmade
        return (ShowPage(1), Tell(T("falta_nome"), T("falta_nome_texto")))
    if handmade && changed
        changed := AskPerson(T("trocar_instrucoes"), T("trocar_instrucoes_texto"), [[T("trocar"), "Yes"], [T("deixar"), "No"]], {safe: 2, owner: SettingsWindow}) = "Yes"

    first := !before.Has("Nome")
    values["LigarVoz"] := SettingsFields["LigarVoz"].Value
    try {
        if !FileExist(CentralConfigFile)
            ReplaceFile(CentralConfigFile, "; " T("config_cabecalho", ProductName) "`r`n")
        if language != ChosenLanguage()
            SaveLanguage(language)
        rules := values.Delete("Regras")   ; several lines: it has a file of its own
        WritePairs(CentralConfigFile, values)
        CentralWriteRules(rules)
        if changed || !hasPrompt
            CentralWritePrompt(prompt, handmade)
        UseLook(SettingsLook)
        if keep := !SameChoices(SettingsHologramBefore, SettingsHologram)   ; else, what it has is its own business
            HologramApply(SettingsHologram, true)
    } catch as err
        return Tell(T("nao_gravei"), err.Message, true)
    if SettingsFields["Iniciar"].Value != StartsWithWindows()
        SetStartWithWindows(SettingsFields["Iniciar"].Value)
    CloseSettings(keep)
    Log("Configuração gravada")
    if quiet
        return true
    UpdateSoon()
    if !first
        return (Notify(T("pronto_salvo")), true)
    if AskPerson(T("tudo_pronto"), T("tudo_pronto_texto"), [[T("abrir_agora"), "Yes"], [T("depois"), "No"]]) = "Yes"
        OpenCentral(true)

    Tell(title, text, trouble := false) => AskPerson(title, text, [[T("entendi"), ""]], {owner: SettingsWindow, trouble: trouble})
}
