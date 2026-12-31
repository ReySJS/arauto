#Requires AutoHotkey v2.0 64-bit

; Confere o holograma e o menu com o programa inteiro aberto. Argumentos: a pasta das fotos e "reaberto",
; usado por ele mesmo para conferir a posição livre depois de fechar e abrir.

#Warn All, Off
global Reopened := A_Args.Length > 1 && A_Args[2] = "reaberto"
if !Reopened {
    EnvSet("LOCALAPPDATA", A_Temp "\teste-holograma-" ProcessExist())
    try DirDelete(EnvGet("LOCALAPPDATA"), true)
    DirCreate(EnvGet("LOCALAPPDATA"))
    ; Left by an older version, with names and values that no longer exist
    Prepare("Capsula=porthole`nPosicao=free`nTransparencia=all`nFundo=nada disso`nBorda=talvez`nLugar=bottom-right`n")
}
#Include "principal.ahk"
#Include "programa-aberto.ahk"
OnError(LogUnexpected, 0), OnError(TestUnexpected)
global Bad := 0
CoordMode("Mouse", "Screen"), CoordMode("Pixel", "Screen")
InWine := !!DllCall("GetProcAddress", "ptr", DllCall("GetModuleHandle", "str", "ntdll", "ptr"), "astr", "wine_get_version", "ptr")
if InWine   ; no WebView2 there: the window alone is enough
    SetTimer(StartWebView, 0), SetTimer(CheckStarted, 0)
SetTimer(() => (Note("FALHOU: o teste não terminou"), ExitApp(3)), InWine ? -55000 : Reopened ? -60000 : -170000)
if !InWine {   ; over a black desktop the program cannot tell whether the edge is smooth
    backdrop := Gui("-Caption +E0x08000000 -DPIScale"), backdrop.BackColor := "808080"
    backdrop.Show("NoActivate x0 y0 w" A_ScreenWidth " h" A_ScreenHeight)
    Expect("o desenho abriu", WaitUntil(() => Ready && OutlineSeen, 40000), true), backdrop.Destroy()
}
if Reopened
    CheckReopened()
else {
    CheckPlaces()
    if !InWine
        CheckCaptures(), CheckGlass(), CheckMouse(), CheckTongues()
    CheckMenu(), CheckSettings()
    if !InWine
        Reopen()
}
Note(Bad ? "falhas: " Bad : "tudo certo")
ExitApp(Bad ? 1 : 0)

CheckPlaces() {
    Expect("pílula: centro e cantos", InsideCapsule(82, 28, 164, 56) "" InsideCapsule(2, 2, 164, 56) "" InsideCapsule(161, 3, 164, 56) "" InsideCapsule(1, 28, 164, 56), "1001")
    Expect("só a esfera: centro e canto", InsideCapsule(28, 28, 56, 56) "" InsideCapsule(4, 4, 56, 56), "10")
    c := HologramChoices(), Expect("arquivo antigo: o desconhecido vira o de fábrica", c.place " " c.words c.voice " " c.body " " c.border c.see " " c.size, "bottom-right 11 none 00 normal")
    c := HologramFactory(), Expect("de fábrica", c.place " " c.words c.voice " " c.body " " c.border c.see " " c.size, "taskbar 11 none 00 normal")
    ; The drawing that was still opening is refused when the program closes: no message may hold it
    global Closing := true
    OnController(0x80004004, 0), Closing := false, Expect("fechar durante a abertura não vira erro", Broken, false)
    far := SpotIn(5000, -300, 164, 56, 0, 0, 1920, 1040), Expect("fora da tela vira a borda", far.x = 1 && far.y = 0, true)
    MonitorGetWorkArea(MonitorGetPrimary(), &left, &top, &right, &bottom)
    global FreeSpot
    HologramApply({place: "free"})
    for one in [["monitor de sempre", MonitorGetName(MonitorGetPrimary()), 0.25, 0.5], ["monitor que sumiu", "\\.\NAO-EXISTE", 1, 1]] {
        FreeSpot := {monitor: one[2], x: one[3], y: one[4]}
        Place(), Sleep(200), s := Spot()
        Expect("posição livre, " one[1], s.x + EdgePad "," s.y + EdgePad, left + Round(one[3] * (right - left - s.w + 2 * EdgePad)) "," top + Round(one[4] * (bottom - top - s.h + 2 * EdgePad)))
    }
    MoveCapsule(right - 40, top - 30), DropCapsule(), s := Spot()
    Expect("solto com um pedaço fora: volta inteiro", s.x + s.w - EdgePad "," s.y + EdgePad, right "," top)
    kept := ReadSpot(), Expect("o lugar fica lembrado", ReadChoices().place " " kept.monitor " " (kept.x = 1 && kept.y = 0), "free " MonitorGetName(MonitorGetPrimary()) " 1")
    HologramApply({size: "large"}), Sleep(200), s := Spot(), Expect("com outro tamanho, continua inteiro na tela", s.x + s.w - EdgePad " " s.h - 2 * EdgePad, right " " Round(84 * A_ScreenDPI / 96)), HologramApply({size: "normal"})
    HologramApply({words: 0, voice: 0, place: "top-left"}, false), s := Spot(), Expect("só experimentar: vale na hora", (s.w = s.h) " " (s.x < 100 && s.y < 100), "1 1")
    Expect("e não fica gravado", ReadChoices().words " " ReadChoices().place, "1 free")
    HologramSaved(), Expect("desistir volta ao gravado", HologramChoices().words " " Where " " (Spot().w > Spot().h), "1 free 1")
    if !InWine {
        ; Another resolution, as when a monitor changes: Windows warns and it goes back in
        mode := Buffer(220, 0), NumPut("ushort", 220, mode, 68), NumPut("uint", 0x180000, mode, 72), NumPut("uint", 1280, "uint", 720, mode, 172)
        if A_ScreenWidth != 1280 && !DllCall("ChangeDisplaySettings", "ptr", mode, "uint", 0) {
            Expect("outra resolução: inteiro na tela", WaitUntil(() => A_ScreenWidth = 1280 && (s := Spot()).x + s.w - EdgePad = 1280 && s.y >= -EdgePad, 5000), true)
            DllCall("ChangeDisplaySettings", "ptr", 0, "uint", 0), Sleep(1500)
        } else
            Note("pulado: este computador não muda de resolução")
    }
    HologramApply({place: "bottom-right"}), Sleep(300), s := Spot()
    MonitorGetWorkArea(MonitorGetPrimary(), &left, &top, &right, &bottom)
    Expect("de volta ao canto", s.x + s.w - EdgePad < right && s.y + s.h - EdgePad < bottom && s.x > (left + right) / 2, true)
}

CheckCaptures() {
    Reads(on) => SendMessage(0x8012, on, 0, , A_ScriptHwnd)
    s := Spot(), Expect("aparece nas capturas", HiddenFromCapture(), false), with := Dot(s.x + s.h // 2, s.y + s.h // 6)
    Expect("uma leitura o tira na hora", Reads(true) " " HiddenFromCapture(), "2 1"), without := Dot(s.x + s.h // 2, s.y + s.h // 6)
    Expect("e a tela lida não o tem", with != without, true)
    Expect("a segunda leitura não espera de novo", Reads(true), 1)
    Reads(false), Expect("volta logo depois", WaitUntil(() => !HiddenFromCapture(), 1000), true)
    global ReadMaxMs := 400
    Reads(true), Expect("volta mesmo se a leitura não acabar", WaitUntil(() => !HiddenFromCapture(), 1500), true)
    ReadMaxMs := 30000, Reads(true), EndWork(true), Expect("volta quando o auxiliar termina", HiddenFromCapture(), false)
}

CheckGlass() {
    for back in ["FFFFFF", "7A3010", "000000"] {
        ground := Gui("-Caption +AlwaysOnTop +E0x08000000 -DPIScale"), ground.BackColor := back
        s := Spot(), ground.Show("NoActivate x" s.x - 200 " y" s.y - 100 " w500 h300"), WinMoveTop(Win), seen := Map()
        for one in [["none", 0], ["glass", 0], ["glass", 1], ["full", 0]] {
            HologramApply({body: one[1], see: one[2]}), Sleep(900), Photo("fundo-" one[1] one[2] "-" back ".png", s.x - 60, s.y - 40, s.w + 80, s.h + 60)
            seen[one[1] one[2]] := Dot(s.x + s.w * 2 // 3, s.y + s.h // 8), seen["esfera " one[1] one[2]] := Dot(s.x + EdgePad + AppWindow.Px(7), s.cy)
            words := Shades(s.x + AppWindow.Px(62), s.y + AppWindow.Px(12), AppWindow.Px(70), AppWindow.Px(16))
            Note("cores sobre " back ", " one[1] one[2] ": fundo " Format("{:06X}", seen[one[1] one[2]]) ", esfera " Format("{:06X}", seen["esfera " one[1] one[2]]) ", texto " words.text)
            Expect("sobre " back ", " one[1] ": o texto se lê", words.high > 170 && words.low < 60 && words.count > 20, true)
        }
        Expect("sobre " back ": sem fundo, o que está atrás aparece igual", Format("{:06X}", seen["none0"]), back)
        Expect("sobre " back ": transparente deixa ver, cheio não", Format("{:06X}", seen["glass0"]) != Format("{:06X}", seen["full0"]) || back = "000000", true)
        Expect("sobre " back ": a esfera só quando a pessoa quer", (seen["esfera glass1"] >> 16) - (seen["esfera glass0"] >> 16) > 10 || back = "000000", true)
        ground.Destroy()
    }
    HologramApply({body: "none", see: 0, border: 1}), Sleep(900), s := Spot()
    Note("borda: " Shades(s.x + s.w // 2, s.y, 4, 6).text), HologramApply({border: 0}), Sleep(500)
}

; O que a pílula escreve em cada idioma, trocado com o programa aberto: as fotos, e nenhuma letra na borda dela
CheckTongues() {
    SetTimer(ScanAudio, 0), HologramApply({place: "bottom-right", words: 1, voice: 1, body: "none"}), Sleep(500)
    s := Spot(), behind := Gui("-Caption +AlwaysOnTop +E0x08000000 -DPIScale"), behind.BackColor := "808080"
    behind.Show("NoActivate x" s.x - 40 " y" s.y - 40 " w" s.w + 80 " h" s.h + 80), WinMoveTop(Win), long := ""
    global CurrentState
    for language in ["en", "es", "pt"] {
        UseLanguage(language), RetellHologram()
        for state in ["idle", "listening", "thinking", "speaking", "frase_1", "frase_5", "frase_9", "frase_13", "frase_esperando"] {
            if step := InStr(state, "frase") = 1
                SetWorking(true, state)
            else
                CurrentState := state, SetWorking(false)
            Sleep(700), Photo("pilula-" language "-" A_Index ".png", s.x - 10, s.y - 10, s.w + 20, s.h + 20)
            edge := Shades(s.x + s.w - EdgePad - 3, s.cy - 14, 3, 28)
            if edge.high - edge.low > 40
                long .= language " " state " " edge.text "; "
        }
        SetWorking(false)
    }
    Expect("pílula: nenhuma letra na borda, nos três idiomas", long, ""), behind.Destroy()
    CurrentState := "idle", SendState(), SetTimer(ScanAudio, ScanMs)
}

CheckMouse() {
    ; Out of the way, or it comes in front when the menu closes and gets the clicks
    for terminal in WinGetList("ahk_class CASCADIA_HOSTING_WINDOW_CLASS")
        WinMinimize(terminal)
    s := Spot(), behind := Gui("-Caption +E0x08000000 -DPIScale"), behind.Show("NoActivate x" s.x - 300 " y" s.y - 300 " w" s.w + 310 " h" s.h + 310), WinMoveTop(Win), Receive(behind)
    back := behind.Hwnd, heard := 0, OnMessage(0x201, Hear)
    Clicks() => Received.Length
    PushMouse(2, s.cx, s.cy), Expect("esquerdo sobre o holograma: atravessa", WaitUntil(() => Clicks() = 1), true)
    PushMouse(8, s.x + EdgePad + 1, s.y + EdgePad + 1), Expect("direito no canto, fora do desenho: atravessa", WaitUntil(() => Clicks() = 2), true)
    Expect("e não abre o menu", MenuWindow.Chain.Length, 0)
    Expect("o holograma está à vista", OverAt(s.cx, s.cy), true)
    PushMouse(8, s.cx, s.cy), Expect("direito sobre o holograma, entre as letras: abre o menu", WaitUntil(() => MenuWindow.Chain.Length = 1), true)
    Expect("e não atravessa", Clicks(), 2)
    Expect("o menu fica em uso", WaitUntil(() => MenuWindow.Chain.Length && WinActive(MenuWindow.Chain[1].Hwnd)), true)
    PushMouse(2, s.x - 280, s.y - 280), Expect("clique fora: fecha", WaitUntil(() => !MenuWindow.Chain.Length), true)

    Drag(-60, -60), Expect("num canto, não arrasta", Spot().x "," Spot().y " " Where, s.x "," s.y " bottom-right")
    global FreeSpot := 0
    HologramApply({place: "free"}), Expect("escolher Livre não o tira do lugar", Spot().x "," Spot().y " " Moving, s.x "," s.y " 0"), was := Clicks()
    Drag(-200, -150), Expect("arrastado, fica onde foi solto", (!Moving) " " Where, "1 free"), now := Spot()
    Expect("no ponto certo", Abs(now.x - s.x + 200) < 4 && Abs(now.y - s.y + 150) < 4, true)
    CheckAgain("arrastado de novo, sem o menu", 60, 40), CheckAgain("e mais uma vez", -80, -30)
    Expect("arrastar não clica no que está atrás", Clicks(), was)
    now := Spot(), was := Clicks(), Short("na livre, o clique curto atravessa", 1), Short("e outro logo depois também", 2)
    for hold in [1, 1, 2, 3, 1, 5, 2, 1]   ; quick ones too, also as a double click
        Short("clique de " hold * 25 " ms", A_Index + 2, hold)
    Expect("sem sair do lugar", Spot().x "," Spot().y, now.x "," now.y)
    PushMouse(8, now.cx, now.cy), Expect("na livre, o direito abre o menu", WaitUntil(() => MenuWindow.Chain.Length = 1), true), MenuWindow.Dismiss()
    steps := 0, SetTimer(GiveUp, 40), WaitUntil(() => steps > 12, 5000), Sleep(300)
    Expect("Esc no meio do arrasto desiste", Spot().x "," Spot().y " " Moving, now.x "," now.y " 0")
    OnMessage(0x201, Hear, 0), behind.Destroy(), HologramApply({place: "bottom-right"}), Sleep(300)

    Hear(wParam, lParam, message, hwnd) {
        heard += hwnd = back
    }
    ; heard: o que o OnMessage contou; 0x201 com informação extra é o clique reenviado pelo programa
    Short(what, wanted, hold := 13) {
        before := heard, Drag(0, 0, hold), WaitUntil(() => Resent() = wanted)
        Note("clique curto: chegou [" ReceivedText() "], OnMessage contou " heard - before ", sob o ponto " WindowAt(now.cx, now.cy))
        Expect(what ": a janela de trás está sob o ponto", InStr(WindowAt(now.cx, now.cy), " " behind.Hwnd) > 0, true)
        Expect(what, Resent(), wanted)
    }
    Resent() {   ; a machine too slow for the hook also lets the first click through: it shows in the line above
        count := 0
        for one in Received
            count += one[2] != 0
        return count
    }
    GiveUp() {
        steps += 1
        if steps = 1
            DllCall("SetCursorPos", "int", now.cx, "int", now.cy), MouseButton(2)
        else if steps < 6
            DllCall("SetCursorPos", "int", now.cx + 10 * steps, "int", now.cy)
        else if steps = 6 || steps = 7
            DllCall("keybd_event", "uchar", 0x1B, "uchar", 0, "uint", steps = 6 ? 0 : 2, "uptr", 0)
        else if steps = 12
            MouseButton(4), SetTimer(GiveUp, 0)
    }
}
CheckAgain(what, right, down) {
    was := Spot(), Drag(right, down), now := Spot()
    Expect(what, Abs(now.x - was.x - right) < 4 && Abs(now.y - was.y - down) < 4 && !Moving, true)
}
; Pelo relógio: enquanto o holograma é arrastado, quem apertou o botão espera.
Drag(right, down, hold := 13) {
    s := Spot(), steps := 0, SetTimer(DragStep, 25), WaitUntil(() => steps > hold + 1, 5000), Sleep(hold < 13 ? 60 : 300)

    DragStep() {
        steps += 1, part := Max(0, Min(steps - 3, 10)) / 10
        DllCall("SetCursorPos", "int", s.cx + Round(right * part), "int", s.cy + Round(down * part))
        if steps = 2 || steps = hold + 2
            MouseButton(steps = 2 ? 2 : 4), steps > 2 && SetTimer(DragStep, 0)
    }
}

; Outro nome de arquivo, porque o programa só deixa um dele aberto por vez.
Reopen() {
    HologramApply({place: "free"}), Drag(-150, -120), last := Spot(), ToggleVisible(), again := A_ScriptDir "\holograma-reaberto.ahk"
    FileCopy(A_ScriptFullPath, again, true), EnvSet("ULTIMO_LUGAR", last.x "," last.y)
    code := RunWait('"' A_AhkPath '" /ErrorStdOut=UTF-8 "' again '" "' (A_Args.Length ? A_Args[1] : "") '" reaberto')
    try Note(FileRead(A_ScriptDir "\reaberto.txt", "UTF-8"))
    Expect("fechado e aberto de novo", code, 0), ToggleVisible(), HologramApply({place: "bottom-right"})
}
CheckReopened() {
    Expect("reaberto: no mesmo lugar", Where " " Spot().x "," Spot().y, "free " EnvGet("ULTIMO_LUGAR"))
    CheckAgain("reaberto: arrasta sem o menu", -70, -50), CheckAgain("reaberto: e de novo", 50, 30)
}
; A janela Configurar com o holograma de verdade: experimentar, desistir, voltar ao de fábrica e salvar.
CheckSettings() {
    ShowSettings(), Pick("place bottom-right", 0), Pick("place top-left"), Expect("Configurar: experimentar vale na hora", Where " " ReadChoices().place, "top-left bottom-right")
    Pick("words", 0), Pick("size large"), s := Spot(), Expect("e o tamanho também", Round((s.h - 2 * EdgePad) * 96 / A_ScreenDPI), 84)
    CloseSettings(), Expect("fechar sem salvar volta tudo", Where " " Choices.words " " Choices.size, "bottom-right 1 normal")
    ShowSettings(), Pick("body full"), Pick("border", 1), FactoryLook(), c := HologramChoices()
    Expect("voltar ao de fábrica mostra", c.place " " c.side " " c.words c.voice " " c.body " " c.border c.see " " c.size, "taskbar right 11 none 00 normal"), Expect("sem gravar", ReadChoices().place, "bottom-right")
    for name in ["Idioma", "Persona"]   ; as saved: with new answers it would ask about the instructions
        SettingsFields[name].Text := ""
    Pick("where taskbar", 0), Pick("where loose"), Pick("place bottom-right", 0), Pick("place top-right"), Pick("voice", 0), Expect("salvar", SaveSettings(true), true), Sleep(300)
    c := ReadChoices(), Expect("fica gravado e à vista", c.place " " c.words c.voice " " Where, "top-right 10 top-right")
    UpdateMenu("9.9.9"), Expect("versão nova: a marca", Marked, true), UpdateMenu(""), Expect("sem versão nova: sem marca", Marked, false)
    HologramApply({place: "bottom-right", voice: 1})

    Pick(name, value := 1) {
        SettingsFields[name].Value := value, TryLook()
    }
}

CheckMenu() {
    chain := MenuWindow.Chain, MonitorGetWorkArea(MonitorGetPrimary(), &left, &top, &right, &bottom)
    UpdateMenu("9.9.9"), Expect("com versão nova, a primeira linha", Texts(), "Atualizar para a 9.9.9||Abrir a Central|Configurar…||Ligar a voz ao abrir a Central|Mostrar o holograma|Iniciar com o Windows||Sobre…|Sair|")
    for point in [[left, top], [right - 1, top], [left, bottom - 1], [right - 1, bottom - 1]] {
        OpenAt(point*), s := Spot(chain[1]), rim := chain[1].Around()
        Expect("cabe na tela aberto em " point[1] "," point[2] " [" s.x "," s.y " " s.w "x" s.h "]", s.x - rim >= left && s.y - rim >= top && s.x + s.w + rim <= right && s.y + s.h + rim <= bottom, true), MenuWindow.Dismiss()
    }
    Expect("fechado, não sobra janela", chain.Length " " (WinExist("Menu do " ProductName) ? 1 : 0), "0 0")

    for ground in LookGrounds {
        SaveLook({hologram: "blue", window: "blue", ground: ground.key, apart: false})
        OpenAt(right - 60, bottom - 40), menu := chain[1], WaitUntil(() => WinActive(menu.Hwnd)), menu.Light(3), Sleep(400), box := Spot(menu)
        Photo("menu-" ground.key ".png", box.x - 20, box.y - 20, box.w + 40, box.h + 40)
        s := Spot(menu.controls[4]), Expect("fundo do menu: " ground.key, Dot(s.x + s.w - 14, s.cy), ground.back)
        s := Spot(menu.controls[1]), Expect("versão nova em destaque: " ground.key, Dot(s.x + s.w - 14, s.cy), LookItem(LookColors, "blue").main)
        MenuWindow.Dismiss(), Sleep(100)
    }
    SaveLook({hologram: "blue", window: "blue", ground: "white", apart: false})
    for language in ["en", "es", "pt"] {
        UseLanguage(language), OpenAt(right - 60, bottom - 40), menu := chain[1], Sleep(300), box := Spot(menu), Photo("menu-" language ".png", box.x - 20, box.y - 20, box.w + 40, box.h + 40)
        Expect("menu em " language, SubStr(Texts(), 1, StrLen(first := TextIn(language, "menu_atualizar", "9.9.9"))), first), MenuWindow.Dismiss(), Sleep(100)
    }
    OpenAt(right - 60, bottom - 40), menu := chain[1], WaitUntil(() => WinActive(menu.Hwnd)), Press(0x28), Press(0x0D)
    Expect("a linha da versão nova abre a Sobre", WaitUntil(() => AboutWindow), true), CloseAbout()
    UpdateMenu(""), Expect("sem versão nova, sem a linha", SubStr(Texts(), 1, 27), "Abrir a Central|Configurar…")

    OpenAt(right - 60, bottom - 40), menu := chain[1]
    Expect("aberto, recebe o teclado", WaitUntil(() => WinActive(menu.Hwnd)), true)
    Press(0x28), Expect("seta para baixo: o primeiro", menu.hot, 1)
    Press(0x26), Expect("seta para cima: dá a volta", menu.controls[menu.hot].item.text, "Sair")
    Press(0x4D), Expect("letra: o item que começa com ela", menu.controls[menu.hot].item.text, "Mostrar o holograma")
    Sleep(200), box := Spot(menu), Photo("menu-teclado.png", box.x - 20, box.y - 20, box.w + 40, box.h + 40)
    was := CentralOption("LigarVoz"), Press(0x26), Press(0x0D), Expect("Enter escolhe e fecha", WaitUntil(() => !chain.Length && CentralOption("LigarVoz") != was), true)
    CentralSetOption("LigarVoz", was)
    OpenAt(right - 60, bottom - 40), menu := chain[1], WaitUntil(() => WinActive(menu.Hwnd)), Press(0x1B), Expect("Esc fecha", chain.Length, 0)

    if !InWine {
        OpenAt(right - 60, bottom - 40), menu := chain[1], WaitUntil(() => WinActive(menu.Hwnd)), s := Spot(menu.controls[IndexOf(menu, "Configurar…")])
        PushMouse(2, s.cx, s.cy), Expect("o clique escolhe", WaitUntil(() => !chain.Length && SettingsWindow), true), CloseSettings()
        CheckReader(), MenuWindow.Dismiss()
        PostMessage(0x404, 0, 0x205, , A_ScriptHwnd), Expect("botão direito no ícone: o mesmo menu", WaitUntil(() => chain.Length = 1), true), MenuWindow.Dismiss()
    }

    OpenAt(x, y) => MenuWindow.Popup(ProgramItems(), x, y)
    Texts() {
        said := ""
        for item in ProgramItems()
            said .= (IsObject(item) ? item.text : "") "|"
        return said
    }
    IndexOf(menu, text) {
        for i, control in menu.controls
            if control.item.text = text
                return i
    }
    ; Papel 44: caixa de marcar; 43: botão
    CheckReader() {
        OpenAt(right - 60, bottom - 40), menu := chain[1]
        DllCall("LoadLibrary", "str", "oleacc", "ptr"), DllCall("ole32\CLSIDFromString", "str", "{618736E0-3C3D-11CF-810C-00AA00389B71}", "ptr", id := Buffer(16))
        for one in [["Mostrar o holograma", "Mostrar o holograma, 44, 1"], ["Abrir a Central", "Abrir a Central, Win+Alt+C, 43, 0"]] {
            DllCall("oleacc\AccessibleObjectFromWindow", "ptr", menu.controls[IndexOf(menu, one[1])].Hwnd, "uint", 0xFFFFFFFC, "ptr", id, "ptr*", &found := 0)
            reader := ComValue(9, found), Expect("leitor de tela: " one[1], reader.accName(0) ", " reader.accRole(0) ", " (reader.accState(0) & 0x10 ? 1 : 0), one[2])
        }
    }
}
