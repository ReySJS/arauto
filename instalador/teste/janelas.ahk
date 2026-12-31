#Requires AutoHotkey v2.0 64-bit

; Confere, nos pontos da tela, as abas de Configurar e a janela Sobre, nos três fundos:
; a cor em volta das opções, os cantos lisos das marcas e as listas sem borda própria.
; Confere também o teclado, o que um leitor de tela recebe e o que as escolhas fazem.
; Existe porque o AutoHotkey tira o tema de uma caixa de marcar com cor de texto, e aí o Windows a desenha do jeito antigo.
; O workflow o copia com o comum.ahk para a pasta portátil montada e o roda lá. Argumentos: pasta das fotos e o
; idioma (pt se faltar). Em português confere tudo; nos outros, o desenho, e em todos que nenhum texto fica cortado.
; Na 0.1.3, que tinha o defeito, confere só o desenho: ela não tem as abas nem a Sobre.

#Include "comum.ahk"
#Include *i janela-menu.ahk
global Tongue := A_Args.Length > 1 ? A_Args[2] : "pt"
if Tongue != "pt"
    UseLanguage(Tongue)
UpdateInstalled := "0.1.4"
Tabbed := FileExist(A_ScriptDir "\janela-sobre.ahk") != ""
if Tabbed
    UpdateFound := "9.9.9", UpdateNews := {version: "9.9.9", state: "pronto", text: "Versão 9.9.9`r`n" StrReplace(Format("{:60}", ""), " ", "• Um ponto do que mudou, com o tamanho de uma frase comum que passa de uma linha.`r`n") "fim"}
InWine := DllCall("GetProcAddress", "ptr", DllCall("GetModuleHandle", "str", "ntdll", "ptr"), "astr", "wine_get_version", "ptr")
global Photo := 0   ; {bits, x, y, w, h} of the last one
WritePairs(CentralConfigFile, Map("Nome", "Pessoa de Teste"))
if Tabbed
    SaveLanguage(Tongue)
if Tabbed
    WritePairs(UpdateFile, Map("Consulta", A_YYYY A_MM A_DD))   ; so that nothing is asked to the internet

for ground in LookGrounds {
    SaveLook({hologram: "mint", window: "blue", ground: ground.key, apart: true})
    ShowSettings(), WinSetAlwaysOnTop(1, SettingsWindow), WinActivate(SettingsWindow)
    if !Tabbed {
        for one in [["Avancado", 4], ["Cores", 22]]
            ShowSide(one[1]), Sleep(700), TakePhoto(one[1] "-" ground.key), CheckLook(ground, one[1] ", " ground.key, one[2])
        CloseSettings()
        continue
    }
    for one in [["Central", 4 + 3], ["Visual", 9 + 4 + 1 + 19 + 3]]   ; 3: the languages
        ShowPage(A_Index), Sleep(700), TakePhoto(one[1] "-" ground.key), CheckLook(ground, one[1] ", " ground.key, one[2]), Expect(one[1] ", " ground.key ": nenhum texto cortado", Cuts(SettingsWindow), "")
    if A_Index = 1 && Tongue = "pt"
        CheckTabs(), CheckKeyboard(), CheckChoices(), CheckLanguages(), InWine ? Skip("leitor de tela") : CheckReader()
    CloseSettings(), ShowAbout(), WinSetAlwaysOnTop(1, AboutWindow), WinActivate(AboutWindow), Sleep(700)
    TakePhoto("Sobre-" ground.key, AboutWindow), CheckLook(ground, "Sobre, " ground.key, 1, AboutFields, AboutWindow), Expect("Sobre, " ground.key ": nenhum texto cortado", Cuts(AboutWindow), "")
    if A_Index = 1 && Tongue = "pt"
        CheckAbout(), CheckAlt(AboutWindow)
    CloseAbout()
}
if Tabbed
    CheckEveryText()
ExitApp(Bad ? 1 : 0)

Skip(what) => FileAppend("pulado: " what " (só no Windows)`n", "*", "UTF-8")

; Alt alone must not leave the window waiting inside the menu of the system
CheckAlt(window) {
    info := Buffer(72, 0), NumPut("uint", 72, info)
    SetTimer(Look, -400), PostMessage(0x112, 0xF100, 0, , window), Sleep(600)
    Expect("Alt sozinho não prende a janela", NumGet(info, 4, "uint") & 4, 0)
    Look() {
        DllCall("GetGUIThreadInfo", "uint", DllCall("GetCurrentThreadId"), "ptr", info)
        if NumGet(info, 4, "uint") & 4
            DllCall("EndMenu"), PostMessage(0x1F, 0, 0, , window)   ; WM_CANCELMODE
    }
}

TextWidth(control, text := control.Text) {
    hdc := DllCall("GetDC", "ptr", control.Hwnd, "ptr"), old := DllCall("SelectObject", "ptr", hdc, "ptr", SendMessage(0x31, 0, 0, control), "ptr")
    DllCall("GetTextExtentPoint32", "ptr", hdc, "str", text, "int", StrLen(text), "ptr", size := Buffer(8))
    DllCall("SelectObject", "ptr", hdc, "ptr", old), DllCall("ReleaseDC", "ptr", control.Hwnd, "ptr", hdc)
    return NumGet(size, 0, "int")
}

; Os textos à mostra que não cabem no seu controle
; A exclamação sozinha é um desenho: não conta
Cuts(window) {
    cut := ""
    for hwnd, control in window {
        if !control.Visible || StrLen(control.Text) < 2 || control is Gui.Edit || control is Gui.ComboBox
            continue
        control.GetPos(, , &w, &h), w := AppWindow.Px(w), h := AppWindow.Px(h)
        if control is Gui.Tab {
            for name in [T("aba_central"), T("aba_visual")]
                if TextWidth(control, name) + AppWindow.Px(16) > w
                    cut .= name "; "
        } else if control is Gui.Text {
            if TextHeight(control, w) > h + 1
                cut .= control.Text "; "
        } else if TextWidth(control) + AppWindow.Px(control is Gui.Button ? 16 : 26 + 3) > w
            cut .= control.Text " [" TextWidth(control) "]; "
    }
    return cut
}
; Quanto o texto ocupa numa linha só, com a letra do controle, ou quebrado nesta largura
TextHeight(control, wide) {
    hdc := DllCall("GetDC", "ptr", control.Hwnd, "ptr"), old := DllCall("SelectObject", "ptr", hdc, "ptr", SendMessage(0x31, 0, 0, control), "ptr"), box := Buffer(16, 0)
    NumPut("int", wide, box, 8), high := DllCall("DrawText", "ptr", hdc, "str", control.Text, "int", -1, "ptr", box, "uint", 0x410)   ; DT_CALCRECT | DT_WORDBREAK
    DllCall("SelectObject", "ptr", hdc, "ptr", old), DllCall("ReleaseDC", "ptr", control.Hwnd, "ptr", hdc)
    return NumGet(box, 8, "int") > wide ? 9999 : high
}

; As perguntas, a faixa, o menu e o que a pílula escreve, no idioma do teste
CheckEveryText() {
    asked := [["nao_criei", T("a_mao_antes", T("sem_ocr"), AppSays("rename"), "Central", AppSays("newSession")), [T("tentar_de_novo"), T("copiar_instrucoes"), T("copiar_diagnostico"), T("fechar")], true],
        ["encerrar_titulo", T("encerrar_texto"), [T("encerrar_continuar"), T("agora_nao")], false], ["criar_nova_titulo", T("criar_nova_sumiu", "Central"), [T("criar_central"), T("agora_nao")], false],
        ["antes_de_atualizar", T("antes_de_atualizar_texto", ProductName), [T("salvar_e_atualizar"), T("atualizar_sem_salvar"), T("nao_atualizar")], false],
        ["trocar_instrucoes", T("trocar_instrucoes_texto"), [T("trocar"), T("deixar")], false], ["tudo_pronto", T("tudo_pronto_texto"), [T("abrir_agora"), T("depois")], false],
        ["nao_atualizei", T("nao_atualizei_texto", T("falha_sem_soma"), ProductName, "0.1.4"), [T("abrir_pagina"), T("fechar")], true], ["falta_dar_nome", T("falta_dar_nome_texto", AppSays("rename"), "Central"), [T("agora_nao")], false]]
    for one in asked {
        buttons := []
        for text in one[3]
            buttons.Push([text, text])
        SetTimer(Look.Bind(one[1]), -500), AskPerson(T(one[1]), one[2], buttons, {trouble: one[4]})
    }
    banner := BannerWindow(T("criando")), banner.Show("NoActivate Center"), Sleep(400), TakePhoto("faixa", banner), WinGetPos(, , &w, , banner)
    Expect("faixa: inteira na tela, numa linha", Cuts(banner) (w < A_ScreenWidth), "1"), banner.Destroy()
    menu := MenuWindow.Popup([{text: T("menu_atualizar", "9.9.9"), run: 0, lead: true}, "", {text: T("menu_abrir"), run: 0, hint: "Win+Alt+C"}, {text: T("menu_configurar"), run: 0}, "",
        {text: T("ligar_voz"), run: 0, on: true}, {text: T("menu_mostrar"), run: 0, on: true}, {text: T("iniciar"), run: 0, on: false}, "", {text: T("menu_sobre"), run: 0}, {text: T("menu_sair"), run: 0}], 300, 300)
    Sleep(400), TakePhoto("menu", menu), wide := 0
    for control in menu.controls
        wide := Max(wide, menu.TextWidth(control.item.text, control.item.HasOwnProp("lead")) + Round(48 * menu.scale))
    Expect("menu: cada linha cabe nele", wide <= menu.w, true), MenuWindow.Dismiss()
    ; The capsule is drawn by the page; its room and letters, in pixels at 100%: see wrap() in holograma.html
    pill := Gui(), long := ""
    for state in ["idle", "listening", "thinking", "speaking", "loading"]
        if Span(T("estado_" state), 11) > 70 * 11 / 9.5   ; 13, or a little smaller to fit beside the sound on the taskbar
            long .= T("estado_" state) "; "
    loop 15 {
        phrase := T(A_Index = 15 ? "frase_esperando" : "frase_" A_Index), best := Span(phrase, 11), at := 0
        while at := InStr(phrase, " ", , at + 1)   ; in two lines, broken where the longer one is shortest
            best := Min(best, Max(Span(SubStr(phrase, 1, at - 1), 11), Span(SubStr(phrase, at + 1), 11)))
        if best > 96 * 11 / 9.5   ; it gets smaller to fit, but not too small to read
            long .= phrase " [" best "]; "
    }
    Expect("pílula: estados e passos cabem", long, ""), pill.Destroy()

    Look(name) {
        window := AppWindow.Open.Get(WinExist(T(name) " ahk_pid " ProcessExist()) || WinExist(ProductName ": " T(name)), 0)
        Expect("pergunta aberta: " name, window != 0, true)
        if window
            Sleep(200), TakePhoto("pergunta-" name, window), Expect("pergunta " name ": nenhum texto cortado", Cuts(window), ""), window.Hide(), PostMessage(0x10, 0, 0, , window)
    }
    Span(text, size) {
        pill.SetFont("s" size * 0.75 " w600", "Segoe UI"), one := pill.AddText(, text)
        return TextWidth(one) * 96 / A_ScreenDPI
    }
}

; Trocar o idioma com a janela aberta: vale na hora, não perde o que foi digitado e só fica com Salvar
CheckLanguages() {
    compose := CentralComposePrompt   ; by name, as below: the 0.1.3 has another one
    WritePairs(CentralConfigFile, Map("Idioma", "", "Persona", ""))   ; nobody chose the language of the answers yet
    ShowPage(1), SettingsFields["Idioma"].Text := T("resposta_pt"), SettingsFields["Nome"].Text := "Digitado", SettingsFields["Persona"].Text := "um jeito meu", old := SettingsWindow, was := Place(SettingsWindow)
    SettingsFields["Regras"].Text := "Uma regra", SettingsFields["AmbienteOutro"].Value := 1, SettingsFields["EnvironmentName"].Text := "Um lugar"
    Expect("as três línguas, cada uma no nome dela", SettingsFields["Idioma pt"].Text " " SettingsFields["Idioma en"].Text " " SettingsFields["Idioma es"].Text " " SettingsFields["Idioma pt"].Value, "Português English Español 1")
    ends := []
    for name in LanguageOrder
        SettingsFields["Idioma " name].GetPos(&x, , &w), ends.Push(x, x + 30 + TextWidth(SettingsFields["Idioma " name]) * 96 / A_ScreenDPI)
    Expect("o mesmo espaço entre as três, até a borda do conteúdo", Abs((ends[3] - ends[2]) - (ends[5] - ends[4])) <= 1 && Abs(ends[6] - 754) <= 1, true)
    Expect("à vista nas duas abas", Shown("Idioma pt", "Idioma es") (ShowPage(2), Shown("Idioma pt", "Idioma es")), "1 11 1"), ShowPage(1)
    SettingsFields["Idioma pt"].Focus(), Key(0x27), Sleep(500)   ; the right arrow, as anyone without a mouse
    Expect("seta para o lado: a janela em inglês", CurrentLanguage() " " (SettingsWindow != old) " " WinGetTitle(SettingsWindow), "en 1 " T("config_janela", ProductName))
    now := Place(SettingsWindow), Expect("no mesmo lugar e do mesmo tamanho", now.x "," now.y " " now.w "x" now.h, was.x "," was.y " " was.w "x" was.h)
    Expect("o foco fica no idioma", ControlGetFocus(SettingsWindow), SettingsFields["Idioma en"].Hwnd)
    Expect("o digitado continua", SettingsFields["Nome"].Text "|" SettingsFields["Persona"].Text "|" SettingsFields["Regras"].Text "|" SettingsFields["AmbienteOutro"].Value "|" SettingsFields["EnvironmentName"].Text, "Digitado|um jeito meu|Uma regra|1|Um lugar")
    Expect("a resposta que ninguém escolheu acompanha", SettingsFields["Idioma"].Text, "English"), Expect("há o que salvar", SettingsChanged(), true), Expect("sem gravar", ChosenLanguage(), "pt")
    SettingsFields["Persona"].Text := T("jeito_mordomo"), ShowPage(2), Pick("hologram coral"), ShowAbout()
    ChangeLanguage("es"), Expect("em espanhol, na mesma aba e com a cor experimentada", SettingsFields["Abas"].Value " " SettingsFields["hologram coral"].Value " " SettingsLook.hologram, "2 1 coral")
    Expect("a resposta pronta vem traduzida", SettingsFields["Persona"].Text == TextIn("es", "jeito_mordomo"), true)
    Expect("a Sobre vai junto", AboutFields["Fechar"].Text, TextIn("es", "fechar")), CloseAbout()
    CloseSettings(), Expect("fechar sem salvar volta ao português", CurrentLanguage() " " ChosenLanguage(), "pt pt")
    WritePairs(CentralConfigFile, Map("Nome", "Pessoa de Teste", "Idioma", "", "Persona", "direta e bem-humorada"))
    ReplaceFile(CentralPromptFile, compose(CentralSavedAnswers(), "pt")), Expect("o montado não é feito à mão", CentralPromptIsHandmade(CentralSavedAnswers()), false)
    ShowSettings(), Expect("sem mexer, nada a salvar", SettingsChanged(), false), ChangeLanguage("en")
    Expect("em inglês, a mesma pronta", SettingsFields["Persona"].Text == TextIn("en", "jeito_direta"), true), was := FileRead(CentralPromptFile, "UTF-8")
    Expect("nada regravado antes de Salvar", was == compose(CentralSavedAnswers(), "pt"), true)
    save := SaveSettings, save(true), now := FileRead(CentralPromptFile, "UTF-8")
    Expect("Salvar grava o idioma e as instruções nele", ChosenLanguage() " " CurrentLanguage() " " (SubStr(now, 1, 8)), "en en You are ")
    ShowSettings(), ChangeLanguage("pt"), save(true), Expect("e de volta", ChosenLanguage() " " (SubStr(FileRead(CentralPromptFile, "UTF-8"), 1, 7)), "pt Você é ")
    ReplaceFile(CentralPromptFile, "Feitas à mão."), ShowSettings(), ChangeLanguage("es"), save(true)
    Expect("as feitas à mão ficam como estão", FileRead(CentralPromptFile, "UTF-8") " " CurrentLanguage(), "Feitas à mão. es")
    FileDelete(CentralPromptFile), UseLanguage("pt"), SaveLanguage("pt"), WritePairs(CentralConfigFile, Map("Nome", "Pessoa de Teste", "Idioma", "", "Persona", ""))
    SaveLook({hologram: "mint", window: "blue", ground: "white", apart: true}), ShowSettings(), WinSetAlwaysOnTop(1, SettingsWindow), WinActivate(SettingsWindow), ShowPage(2)
}
CheckLook(ground, where, options, fields := SettingsFields, window := SettingsWindow) {
    marks := Map()
    for name, control in fields
        if (control is Gui.Radio || control is Gui.CheckBox) && control.Visible
            marks[name] := control
    wrong := "", rough := "", cut := ""
    for name, control in marks {
        b := Place(control), around := name ~= "^(window|ground|hologram|where|side|place|body|size) |^(HologramaAparte|same|words|voice|border|see|AvisarVersao)$|^Ambiente" ? ground.soft : ground.back
        ; Where neither the mark nor the text reaches: the four corners and the far end of the line
        for point in [[0, 0], [b.w - 1, 0], [0, b.h - 1], [b.w - 1, b.h - 1], [b.w - AppWindow.Px(5), b.h // 2]]
            if (seen := Dot(b.x + point[1], b.y + point[2])) != (A_Index = 5 && around = ground.soft && control.Enabled ? ground.back : around) {
                wrong .= name " " Format("{:06X}", seen) "; "
                break
            }
        if around = ground.soft && TextWidth(control) + AppWindow.Px(26 + 3) > b.w
            cut .= name " "
        ; A smooth circle or corner has many shades between two colors; the one Windows draws without a theme has a handful
        colors := Map(), side := Min(b.h, AppWindow.Px(27))
        loop side * side
            colors[Dot(b.x + Mod(A_Index - 1, side), b.y + (b.h - side) // 2 + (A_Index - 1) // side)] := 1
        if colors.Count < 10
            rough .= name " " colors.Count "; "
    }
    Expect(where ": opções conferidas", marks.Count, options)
    Expect(where ": texto dentro da moldura", cut, "")
    Expect(where ": em volta de cada opção, a cor do painel ou da janela", wrong, "")
    if InWine   ; it does not smooth at 100%
        Skip(where ": marcas de cantos lisos")
    else
        Expect(where ": marcas de cantos lisos", rough, "")
    lines := ""
    WinGetClientPos(&cx, &cy, , , window)
    for field in window.fields
        if field.choices && field.control.Visible {
            ; Down and across the frame, from inside its border, where there is no text: one color only
            f := window.Box(field.at), x := cx + f[1], y := cy + f[2], edge := AppWindow.Px(3), side := AppWindow.Px(8)
            loop f[4] - 2 * edge
                for share in [0.7, 0.9]
                    if (seen := Dot(x + Round(f[3] * share), y + edge + A_Index - 1)) != ground.back
                        lines .= Format("{:06X}", seen) " "
            loop f[3] - 2 * side
                for row in [edge, f[4] - edge - 1]
                    if (seen := Dot(x + side + A_Index - 1, y + row)) != ground.back
                        lines .= Format("{:06X}", seen) " "
        }
    Expect(where ": listas sem outra borda dentro da moldura", SubStr(lines, 1, 60), "")
}

; Uma aba de cada vez, na mesma janela, pelo mouse ou pelo teclado
CheckTabs() {
    tabs := SettingsFields["Abas"], all := Place(SettingsWindow)
    MonitorGetWorkArea(1, &left, &top, &right, &bottom), px := A_ScreenDPI / 96
    Expect("Configurar cabe em 640 de altura [" Round(all.h / px) "] e na tela", all.h <= 640 * px && all.h <= bottom - top && all.w <= right - left, true)
    ShowPage(1), SettingsFields["Nome"].Focus(), Expect("na Central, nada da Visual", Shown("Nome", "words", "Fabrica"), "1 0 0")
    Chord(0x11, 0x09), Expect("Ctrl+Tab: vai para a Visual", tabs.Value " " Shown("Nome", "words", "Fabrica"), "2 0 1 1")
    Expect("a janela não muda de tamanho", Place(SettingsWindow).h, all.h)
    tabs.Focus(), Key(0x25), Expect("seta: volta para a Central", tabs.Value " " Shown("Nome", "words", "Fabrica"), "1 1 0 0")
    TakePhoto("foco-na-aba"), Key(0x27), Expect("seta: e de novo a Visual", tabs.Value, 2)
    inside := ""
    for name, control in SettingsFields
        if control.Visible && (b := Place(control)) && (b.x < all.x || b.y < all.y || b.x + b.w > all.x + all.w || b.y + b.h > all.y + all.h)
            inside .= name " "
    Expect("tudo dentro da janela", inside, "")
}
Shown(keys*) {
    out := ""
    for one in keys
        out .= " " SettingsFields[one].Visible
    return LTrim(out)
}

; O que cada escolha faz na hora, e o que fica depois de salvar ou desistir
CheckChoices() {
    global Kept, Asked := ""
    Expect("na barra, só o lado", Shown("side right", "side left", "place free", "place bottom-right"), "1 1 0 0")
    one := SettingsFields["side left"], b := Place(one), SendMessage(0x200, 0, 0x50005, one), Expect("mouse em cima: percebido", AppWindow.Under, one.Hwnd)
    SendMessage(0x2A3, 0, 0, one), Expect("e a saída também", AppWindow.Under, 0)
    Sleep(100), AppWindow.Under := one.Hwnd, WinRedraw(one), Sleep(50), TakePhoto("mouse-em-cima"), Expect("mouse em cima: outro fundo", Dot(b.x + b.w - AppWindow.Px(5), b.y + b.h // 2), SettingsWindow.colors.softHot)
    AppWindow.Under := 0, WinRedraw(one)
    Pick("side left"), Expect("o lado: na hora, sem gravar", Seen.place " " Seen.side " " Kept.side, "taskbar left right"), Asked := ""
    Pick("where loose"), Expect("fora dela, só o lugar", Seen.place " " Shown("side right", "side left", "place free", "place bottom-right"), "bottom-right 0 0 1 1")
    Sleep(200), TakePhoto("fora-da-barra"), CheckLook(LookGrounds[1], "fora da barra", 9 + 3 + 4 + 1 + 19 + 3), Asked := ""
    Pick("place free"), Expect("lugar: na hora, sem gravar", Seen.place " " Kept.place " " Asked, "free taskbar mostrar ")
    Expect("fora da barra, o tamanho vale", SettingsFields["size large"].Enabled " " SettingsFields["TituloTamanho"].Text, "1 Tamanho")
    Pick("size large"), Pick("body glass"), Pick("words"), Pick("see"), Pick("border")
    Expect("o resto também", Seen.size " " Seen.body " " Seen.words Seen.voice Seen.see Seen.border, "large glass 0111")
    Pick("where taskbar"), Expect("na barra, o tamanho não vale", SettingsFields["size large"].Enabled " " SettingsFields["TituloTamanho"].Text, "0 Tamanho (na barra, a altura dela manda)")
    Sleep(200), TakePhoto("tamanho-desligado")
    was := Asked, Pick("ground cream"), Expect("cor não mexe no holograma", SettingsLook.ground " " (Asked = was), "cream 1")
    Pick("same"), Expect("igual à do holograma: some a lista", SettingsLook.window " " SettingsFields["window blue"].Visible, "mint 0"), Sleep(200), TakePhoto("mesma-cor")
    Pick("hologram coral"), Expect("e a janela vai junto", SettingsLook.window " " Format("{:06X}", SettingsWindow.colors.main), "coral FF6F61")
    Pick("same"), Expect("separada, começa da mesma", SettingsLook.window " " SettingsLook.apart " " SettingsFields["window coral"].Visible, "coral 1 1")
    Expect("nada disso foi gravado", SavedLook().hologram " " SavedLook().window " " SavedLook().ground, "mint blue white")
    Press(SettingsFields["Fabrica"].Hwnd), Sleep(100), Expect("de fábrica", Seen.place " " Seen.side " " Seen.body " " Seen.words " " SettingsLook.hologram " " SettingsLook.window " " SettingsLook.ground " " SettingsFields["same"].Value, "taskbar right none 1 blue blue white 1")
    Pick("where loose"), Pick("place top-left"), Asked := "", CloseSettings(), Expect("desistir volta ao que estava", Seen.place " " Asked, "taskbar voltar ")
    Asked := "", ShowSettings(), CloseSettings(), Expect("sem mexer, não pede nada", Asked, "")
    ShowSettings(), ShowPage(2), Pick("where loose"), Pick("place bottom-left"), Pick("hologram violet"), Expect("há o que salvar", SettingsChanged(), true)
    Asked := "", SettingsFields["Tratamento"].Text := "chefe", save := SaveSettings, save(true)   ; by name: the 0.1.3 has another one, and would not load
    Expect("Salvar grava as duas abas", Kept.place " " Asked SavedLook().hologram " " ReadPairs(CentralConfigFile).Get("Tratamento", ""), "bottom-left gravar violet chefe")
    ShowSettings(), Expect("e abre como ficou", SettingsFields["place bottom-left"].Value SettingsFields["hologram violet"].Value SettingsChanged(), "110")
    SettingsTell("LigarVoz", true), Expect("mudar pelo menu não é mudança por salvar", SettingsFields["LigarVoz"].Value SettingsChanged(), "10")
    Kept := HologramFactory(), CloseSettings(), SaveLook({hologram: "mint", window: "blue", ground: "white", apart: true})
    ShowSettings(), WinSetAlwaysOnTop(1, SettingsWindow), WinActivate(SettingsWindow), ShowPage(2)
}
Pick(key) {
    control := SettingsFields[key], control.Value := control is Gui.Radio ? 1 : !control.Value
    if control is Gui.Radio
        for other, one in SettingsFields
            if one is Gui.Radio && other != key && StrSplit(other, " ")[1] = StrSplit(key, " ")[1]
                one.Value := 0
    TryLook()
}

; O que mudou, com texto longo: dentro da janela, com foco pelo Tab e rolando pelo teclado
CheckAbout() {
    news := AboutFields["Mudancas"], b := Place(news), all := Place(AboutWindow), button := Place(AboutFields["Atualizar"])
    Expect("o que mudou: logo acima do botão", button.y > b.y + b.h && button.y - b.y - b.h < AppWindow.Px(30), true)
    Expect("o que mudou: dentro da janela", b.x > all.x && b.y + b.h < all.y + all.h && b.x + b.w < all.x + all.w, true)
    Expect("a Sobre cabe em 640 de altura [" Round(all.h * 96 / A_ScreenDPI) "]", all.h <= AppWindow.Px(640), true)
    Expect("abre com o foco em atualizar", ControlGetFocus(AboutWindow), AboutFields["Atualizar"].Hwnd)
    Expect("o texto começa do alto", SendMessage(0xCE, 0, 0, news), 0)   ; EM_GETFIRSTVISIBLELINE
    Chord(0x10, 0x09, AboutWindow), Expect("Shift+Tab: do botão para o que mudou", ControlGetFocus(AboutWindow), news.Hwnd)
    Expect("e continua no alto", SendMessage(0xCE, 0, 0, news), 0), Key(0x22, AboutWindow), Expect("Page Down: rola o texto", SendMessage(0xCE, 0, 0, news) > 0, true)
    TakePhoto("rolado", AboutWindow)
    was := news.Text, PostMessage(0x102, 0x41, 1, news), Sleep(100), Expect("não dá para escrever nele", news.Text == was, true)
    if !InWine
        Expect("leitor de tela: o que mudou", Reader(news), "O que mudou, papel 42, marcada 0, só leitura 1")
    AboutFields["AvisarVersao"].Focus(), Key(0x20, AboutWindow), Expect("desligar o aviso vale na hora", UpdateWanted() " [" InMenu "]", "0 []")
    Key(0x20, AboutWindow), Expect("e ligar também", UpdateWanted() " [" InMenu "]", "1 [9.9.9]")
    for name in ["LICENCA.txt", "LICENCAS.txt"]
        Expect("vai no pacote: " name, FileExist(A_ScriptDir "\" name) != "" || !!InWine, true)
    global UpdateFound := "", UpdateState := "latest"
    UpdateShown(), Sleep(300), TakePhoto("Sobre-sem-versao-nova", AboutWindow)
    Expect("sem versão nova, a janela encolhe", Place(AboutWindow).h < all.h - AppWindow.Px(100) && !news.Visible && !AboutFields["Atualizar"].Visible, true)
    global UpdateFound := "9.9.9", UpdateState := ""
    global UpdatePhase := "baixando", UpdateJob := {version: "9.9.9", size: 100, got: 40, worker: 0}
    UpdateShown(), Sleep(300), TakePhoto("Sobre-baixando", AboutWindow), Expect("baixando", AboutFields["Situacao"].Text " " AboutFields["Atualizar"].Text " " AboutFields["Procurar"].Visible, "Baixando a 9.9.9: 40% Cancelar 0")
    UpdatePhase := "", UpdateShown()
}

; Setas entre as opções, espaço nas caixas e Tab para sair do grupo
CheckKeyboard() {
    ShowPage(2), SettingsFields["window blue"].Focus(), Key(0x25)   ; left: the one before
    Expect("seta: marca a opção vizinha", SettingsFields["window violet"].Value " " SettingsFields["window blue"].Value, "1 0")
    Expect("seta: o foco vai junto", ControlGetFocus(SettingsWindow), SettingsFields["window violet"].Hwnd)
    Expect("seta: a cor vale na hora", SettingsLook.window, "violet")
    Key(0x09), Expect("Tab: sai para o grupo do fundo", ControlGetFocus(SettingsWindow), SettingsFields["ground white"].Hwnd)
    ShowPage(1), SettingsFields["LigarVoz"].Focus(), Key(0x20)
    Expect("espaço: marca a caixa", SettingsFields["LigarVoz"].Value, 1)
    TakePhoto("foco-na-caixa"), b := Place(SettingsFields["LigarVoz"]), ring := 0
    loop AppWindow.Px(24)
        ring += Dot(b.x + A_Index - 1, b.y + b.h // 2) = SettingsWindow.colors.focus
    Expect("foco e marca à vista na caixa", ring > 0, true)
    Key(0x20), Expect("espaço: desmarca", SettingsFields["LigarVoz"].Value, 0)
    ShowPage(2), SettingsFields["window violet"].Value := 0, SettingsFields["window blue"].Value := 1, TryLook()
}
Key(code, window := SettingsWindow) {
    PostMessage(0x100, code, 1, ControlGetFocus(window)), PostMessage(0x101, code, 0xC0000001, ControlGetFocus(window)), Sleep(250)
}
; Com uma tecla presa, como o Windows a mostra a este programa
Chord(held, code, window := SettingsWindow) {
    state := Buffer(256, 0), DllCall("GetKeyboardState", "ptr", state), NumPut("uchar", 0x80, state, held), DllCall("SetKeyboardState", "ptr", state)
    Key(code, window), NumPut("uchar", 0, state, held), DllCall("SetKeyboardState", "ptr", state)
}

; Nome, papel e estado, pela interface que os leitores de tela usam.
; Papel 45: opção; 44: caixa de marcar; 60: lista de abas; 37: aba
CheckReader() {
    ShowPage(2)
    for item in [["window blue", "Azul", 45, 1], ["window violet", "Violeta", 45, 0], ["where taskbar", "Na barra de tarefas", 45, 1], ["side right", "Lado direito", 45, 1], ["same", "Igual à do holograma", 44, 0]]
        FileAppend("perguntando: " item[2] "`n", "*", "UTF-8"), Expect("leitor de tela: " item[2], Reader(SettingsFields[item[1]]), item[2] ", papel " item[3] ", marcada " item[4] ", só leitura 0")
    tabs := ReaderOf(SettingsFields["Abas"]), said := ""
    loop 2
        said .= tabs.accName(A_Index) " " tabs.accRole(A_Index) " " (tabs.accState(A_Index) & 2 ? "aberta" : "fechada") "; "
    Expect("leitor de tela: abas", tabs.accRole(0) " " said, "60 Central 37 fechada; Visual 37 aberta; ")
}
Reader(control) => (r := ReaderOf(control), r.accName(0) ", papel " r.accRole(0) ", marcada " (r.accState(0) & 0x10 ? 1 : 0) ", só leitura " (r.accState(0) & 0x40 ? 1 : 0))
ReaderOf(control) {
    static library := DllCall("LoadLibrary", "str", "oleacc", "ptr")   ; DllCall frees what it loads, and the objects live in it
    DllCall("ole32\CLSIDFromString", "str", "{618736E0-3C3D-11CF-810C-00AA00389B71}", "ptr", id := Buffer(16))
    if DllCall("oleacc\AccessibleObjectFromWindow", "ptr", control.Hwnd, "uint", 0xFFFFFFFC, "ptr", id, "ptr*", &found := 0)
        throw Error("O leitor de tela não teve resposta")
    return ComValue(9, found)
}

Place(control) {
    WinGetPos(&x, &y, &w, &h, control)
    return {x: x, y: y, w: w, h: h}
}

; A janela como está na tela, com um pouco em volta, guardada em PNG
TakePhoto(name, window := SettingsWindow) {
    global Photo
    WinGetPos(&x, &y, &w, &h, window), x -= 20, y -= 20, w += 40, h += 40
    info := Buffer(40, 0), NumPut("uint", 40, "int", w, "int", -h, "ushort", 1, "ushort", 32, info)
    screen := DllCall("GetDC", "ptr", 0, "ptr"), hdc := DllCall("CreateCompatibleDC", "ptr", screen, "ptr")
    bitmap := DllCall("CreateDIBSection", "ptr", screen, "ptr", info, "uint", 0, "ptr*", &bits := 0, "ptr", 0, "uint", 0, "ptr")
    old := DllCall("SelectObject", "ptr", hdc, "ptr", bitmap, "ptr")
    DllCall("BitBlt", "ptr", hdc, "int", 0, "int", 0, "int", w, "int", h, "ptr", screen, "int", x, "int", y, "uint", 0xCC0020)
    copy := Buffer(4 * w * h), DllCall("RtlMoveMemory", "ptr", copy, "ptr", bits, "uptr", 4 * w * h), Photo := {bits: copy, x: x, y: y, w: w, h: h}
    DllCall("gdiplus\GdipCreateBitmapFromHBITMAP", "ptr", bitmap, "ptr", 0, "ptr*", &image := 0)
    DllCall("ole32\CLSIDFromString", "str", "{557CF406-1A04-11D3-9A73-0000F81EF32E}", "ptr", png := Buffer(16))
    DllCall("gdiplus\GdipSaveImageToFile", "ptr", image, "wstr", A_Args[1] "\" name ".png", "ptr", png, "ptr", 0), DllCall("gdiplus\GdipDisposeImage", "ptr", image)
    DllCall("SelectObject", "ptr", hdc, "ptr", old), DllCall("DeleteObject", "ptr", bitmap), DllCall("DeleteDC", "ptr", hdc), DllCall("ReleaseDC", "ptr", 0, "ptr", screen)
}
Dot(x, y) => NumGet(Photo.bits, 4 * ((y - Photo.y) * Photo.w + x - Photo.x), "uint") & 0xFFFFFF
