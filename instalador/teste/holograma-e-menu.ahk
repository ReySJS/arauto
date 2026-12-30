#Requires AutoHotkey v2.0 64-bit

; Confere o holograma e o menu com o programa inteiro aberto. Argumentos: a pasta das fotos e "reaberto",
; usado por ele mesmo para conferir a posição livre depois de fechar e abrir.

#Warn All, Off
global Reopened := A_Args.Length > 1 && A_Args[2] = "reaberto"
if !Reopened {
    EnvSet("LOCALAPPDATA", A_Temp "\teste-holograma-" ProcessExist())
    try DirDelete(EnvGet("LOCALAPPDATA"), true)
    DirCreate(EnvGet("LOCALAPPDATA"))
    Prepare()
}
#Include "principal.ahk"
OnError(LogUnexpected, 0), OnError(TestUnexpected)
global Bad := 0, Clicks := 0
CoordMode("Mouse", "Screen"), CoordMode("Pixel", "Screen")
InWine := !!DllCall("GetProcAddress", "ptr", DllCall("GetModuleHandle", "str", "ntdll", "ptr"), "astr", "wine_get_version", "ptr")
if InWine   ; no WebView2 there: the window alone is enough
    SetTimer(StartWebView, 0), SetTimer(CheckStarted, 0)
SetTimer(() => (Note("FALHOU: o teste não terminou"), ExitApp(3)), InWine ? -40000 : Reopened ? -60000 : -170000)
if !InWine
    Expect("o desenho abriu", WaitUntil(() => Ready && OutlineSeen, 40000), true)
if Reopened
    CheckReopened()
else {
    CheckPlaces()
    if !InWine
        CheckCaptures(), CheckGlass(), CheckMouse()
    CheckMenu()
    if !InWine
        Reopen()
}
Note(Bad ? "falhas: " Bad : "tudo certo")
ExitApp(Bad ? 1 : 0)

Prepare() {
    folder := ""
    for path in [A_ScriptDir "\produto.ini", A_ScriptDir "\..\produto.ini"]
        if folder = "" && FileExist(path) && RegExMatch(FileRead(path, "UTF-8"), "m)^PastaDados\s*=\s*(\S+)", &found)
            folder := EnvGet("LOCALAPPDATA") "\" found[1]
    DirCreate(folder)
    FileAppend("Nome = Pessoa de Teste`nAvisarVersao = 0`n", folder "\config.ini", "UTF-8-RAW")
    FileAppend("Instruções de teste.", folder "\prompt.txt", "UTF-8-RAW")
}

Note(text) => FileAppend(text "`n", Reopened ? A_ScriptDir "\reaberto.txt" : "*", "UTF-8")
Expect(what, got, wanted) {
    global Bad += got != wanted
    Note(got = wanted ? "ok: " what : "FALHOU: " what ": veio [" got "], esperava [" wanted "]")
}
TestUnexpected(problem, *) {
    Note("FALHOU: erro no teste: " problem.Message " | " problem.What " | " problem.Extra " | " problem.File ":" problem.Line)
    ExitApp(2)
}
WaitUntil(check, ms := 3000) {
    start := A_TickCount
    while !(found := check()) && A_TickCount - start < ms
        Sleep(30)
    return !!found
}
Spot(window := Win) {
    WinGetPos(&x, &y, &w, &h, window)
    return {x: x, y: y, w: w, h: h, cx: x + w // 2, cy: y + h // 2}
}
Dot(x, y) {
    loop 3
        DllCall("dwmapi\DwmFlush")
    return Integer(PixelGetColor(x, y))
}

CheckPlaces() {
    Expect("pílula: centro e cantos", InsideCapsule(82, 28, 164, 56) "" InsideCapsule(2, 2, 164, 56) "" InsideCapsule(161, 3, 164, 56) "" InsideCapsule(1, 28, 164, 56), "1001")
    Expect("escotilha: centro e canto", InsideCapsule(64, 64, 128, 128) "" InsideCapsule(12, 12, 128, 128), "10")
    far := SpotIn(5000, -300, 164, 56, 0, 0, 1920, 1040), Expect("fora da tela vira a borda", far.x = 1 && far.y = 0, true)
    MonitorGetWorkArea(MonitorGetPrimary(), &left, &top, &right, &bottom)
    global Corner := "free", FreeSpot
    for one in [["monitor de sempre", MonitorGetName(MonitorGetPrimary()), 0.25, 0.5], ["monitor que sumiu", "\\.\NAO-EXISTE", 1, 1]] {
        FreeSpot := {monitor: one[2], x: one[3], y: one[4]}
        Place(), Sleep(200), s := Spot()
        Expect("posição livre, " one[1], s.x + EdgePad "," s.y + EdgePad, left + Round(one[3] * (right - left - s.w + 2 * EdgePad)) "," top + Round(one[4] * (bottom - top - s.h + 2 * EdgePad)))
    }
    MoveCapsule(right - 40, top - 30), DropCapsule(), s := Spot()
    Expect("solto com um pedaço fora: volta inteiro", s.x + s.w - EdgePad "," s.y + EdgePad, right "," top)
    kept := ReadSpot(), Expect("o lugar fica lembrado", ReadChoice("Posicao", Corners) " " kept.monitor " " (kept.x = 1 && kept.y = 0), "free " MonitorGetName(MonitorGetPrimary()) " 1")
    ChooseSize("large"), Sleep(200), s := Spot(), Expect("com outro tamanho, continua inteiro na tela", s.x + s.w - EdgePad, right), ChooseSize("normal")
    if !InWine {
        ; Another resolution, as when a monitor changes: Windows warns and it goes back in
        mode := Buffer(220, 0), NumPut("ushort", 220, mode, 68), NumPut("uint", 0x180000, mode, 72), NumPut("uint", 1280, "uint", 720, mode, 172)
        if A_ScreenWidth != 1280 && !DllCall("ChangeDisplaySettings", "ptr", mode, "uint", 0) {
            Expect("outra resolução: inteiro na tela", WaitUntil(() => A_ScreenWidth = 1280 && (s := Spot()).x + s.w - EdgePad = 1280 && s.y >= -EdgePad, 5000), true)
            DllCall("ChangeDisplaySettings", "ptr", 0, "uint", 0), Sleep(1500)
        } else
            Note("pulado: este computador não muda de resolução")
    }
    ChooseCorner("bottom-right"), Sleep(300), s := Spot()
    MonitorGetWorkArea(MonitorGetPrimary(), &left, &top, &right, &bottom)
    Expect("de volta ao canto", s.x + s.w - EdgePad < right && s.y + s.h - EdgePad < bottom && s.x > (left + right) / 2, true)
}

CheckCaptures() {
    Reads(on) => SendMessage(0x8012, on, 0, , A_ScriptHwnd)
    s := Spot(), Expect("aparece nas capturas", HiddenFromCapture(), false), with := Dot(s.x + s.w * 2 // 3, s.y + s.h // 6)
    Expect("uma leitura o tira na hora", Reads(true) " " HiddenFromCapture(), "2 1"), without := Dot(s.x + s.w * 2 // 3, s.y + s.h // 6)
    Expect("e a tela lida não o tem", with != without, true)
    Expect("a segunda leitura não espera de novo", Reads(true), 1)
    Reads(false), Expect("volta logo depois", WaitUntil(() => !HiddenFromCapture(), 1000), true)
    global ReadMaxMs := 400
    Reads(true), Expect("volta mesmo se a leitura não acabar", WaitUntil(() => !HiddenFromCapture(), 1500), true)
    ReadMaxMs := 30000, Reads(true), EndWork(true), Expect("volta quando o auxiliar termina", HiddenFromCapture(), false)
}

CheckGlass() {
    for back in ["FFFFFF", "7A3010"] {
        ground := Gui("-Caption +AlwaysOnTop +E0x08000000 -DPIScale"), ground.BackColor := back
        s := Spot(), ground.Show("NoActivate x" s.x - 200 " y" s.y - 100 " w500 h300"), WinMoveTop(Win), seen := Map()
        for one in Glasses {
            ChooseGlass(one[1]), Sleep(900), Photo("transparencia-" one[1] "-" back ".png", s.x - 60, s.y - 40, s.w + 80, s.h + 60)
            seen[one[1]] := Dot(s.x + s.w * 2 // 3, s.y + s.h // 8), seen[one[1] " esfera"] := Dot(s.x + EdgePad + AppWindow.Px(7), s.cy)
        }
        Expect("sobre " back ": só o fundo deixa ver atrás", (seen["body"] >> 16) - (seen["none"] >> 16) > 20, true)
        Expect("sobre " back ": a esfera só com tudo", (seen["all esfera"] >> 16) - (seen["body esfera"] >> 16) > 10, true)
        ground.Destroy()
    }
    ChooseGlass("none"), Sleep(500)
}

CheckMouse() {
    s := Spot(), behind := Gui("-Caption +E0x08000000 -DPIScale"), behind.Show("NoActivate x" s.x - 300 " y" s.y - 300 " w" s.w + 310 " h" s.h + 310), WinMoveTop(Win), back := behind.Hwnd
    for message in [0x201, 0x204]
        OnMessage(message, Counted)
    PushMouse(2, s.cx, s.cy), Expect("esquerdo sobre a cápsula: atravessa", WaitUntil(() => Clicks = 1), true)
    PushMouse(8, s.x + EdgePad + 1, s.y + EdgePad + 1), Expect("direito no canto, fora do desenho: atravessa", WaitUntil(() => Clicks = 2), true)
    Expect("e não abre o menu", MenuWindow.Chain.Length, 0)
    Expect("a cápsula está à vista", OverAt(s.cx, s.cy), true)
    PushMouse(8, s.cx, s.cy), Expect("direito sobre a cápsula: abre o menu", WaitUntil(() => MenuWindow.Chain.Length = 1), true)
    Expect("e não atravessa", Clicks, 2)
    Expect("o menu fica em uso", WaitUntil(() => MenuWindow.Chain.Length && WinActive(MenuWindow.Chain[1].Hwnd)), true)
    PushMouse(2, s.x - 280, s.y - 280), Expect("clique fora: fecha", WaitUntil(() => !MenuWindow.Chain.Length), true)

    Drag(-60, -60), Expect("num canto, não arrasta", Spot().x "," Spot().y " " Corner, s.x "," s.y " bottom-right")
    StartMoving(), Sleep(200), was := Clicks
    Drag(-200, -150), Expect("arrastado, fica onde foi solto", (!Moving) " " Corner, "1 free"), now := Spot()
    Expect("no ponto certo", Abs(now.x - s.x + 200) < 4 && Abs(now.y - s.y + 150) < 4, true)
    CheckAgain("arrastado de novo, sem o menu", 60, 40), CheckAgain("e mais uma vez", -80, -30)
    Expect("arrastar não clica no que está atrás", Clicks, was)
    now := Spot(), Drag(0, 0), Expect("na livre, o clique curto atravessa", WaitUntil(() => Clicks = was + 1), true)
    Drag(0, 0), Expect("e outro logo depois também", WaitUntil(() => Clicks = was + 2), true)
    Expect("sem sair do lugar", Spot().x "," Spot().y, now.x "," now.y)
    PushMouse(8, now.cx, now.cy), Expect("na livre, o direito abre o menu", WaitUntil(() => MenuWindow.Chain.Length = 1), true), MenuWindow.Dismiss()
    StartMoving(), Press(0x25), Press(0x26), Sleep(100), mid := Spot(), Expect("setas movem", mid.x - now.x "," mid.y - now.y, "-10,-10")
    Press(0x1B), Expect("Esc desiste", WaitUntil(() => !Moving) " " (Spot().x - now.x), "1 0")
    StartMoving(), Press(0x27), Press(0x0D), Expect("Enter confirma", WaitUntil(() => !Moving) " " (Spot().x - now.x), "1 10")
    behind.Destroy(), ChooseCorner("bottom-right"), Sleep(300)

    Counted(wParam, lParam, message, hwnd) {
        global Clicks
        if hwnd = back
            Clicks += 1
    }
}
CheckAgain(what, right, down) {
    was := Spot(), Drag(right, down), now := Spot()
    Expect(what, Abs(now.x - was.x - right) < 4 && Abs(now.y - was.y - down) < 4 && !Moving, true)
}
; Pelo relógio: enquanto o holograma é arrastado, quem apertou o botão espera.
Drag(right, down) {
    s := Spot(), steps := 0, SetTimer(DragStep, 25), WaitUntil(() => steps > 14, 5000), Sleep(300)

    DragStep() {
        steps += 1, part := Max(0, Min(steps - 3, 10)) / 10
        DllCall("SetCursorPos", "int", s.cx + Round(right * part), "int", s.cy + Round(down * part))
        if steps = 2 || steps = 15
            MouseButton(steps = 2 ? 2 : 4), steps = 15 && SetTimer(DragStep, 0)
    }
}

; Outro nome de arquivo, porque o programa só deixa um dele aberto por vez.
Reopen() {
    StartMoving(), Drag(-150, -120), last := Spot(), ToggleVisible(), again := A_ScriptDir "\holograma-reaberto.ahk"
    FileCopy(A_ScriptFullPath, again, true), EnvSet("ULTIMO_LUGAR", last.x "," last.y)
    code := RunWait('"' A_AhkPath '" /ErrorStdOut=UTF-8 "' again '" "' (A_Args.Length ? A_Args[1] : "") '" reaberto')
    try Note(FileRead(A_ScriptDir "\reaberto.txt", "UTF-8"))
    Expect("fechado e aberto de novo", code, 0), ToggleVisible(), ChooseCorner("bottom-right")
}
CheckReopened() {
    Expect("reaberto: no mesmo lugar", Corner " " Spot().x "," Spot().y, "free " EnvGet("ULTIMO_LUGAR"))
    CheckAgain("reaberto: arrasta sem o menu", -70, -50), CheckAgain("reaberto: e de novo", 50, 30)
}
OverAt(x, y) => (DllCall("SetCursorPos", "int", x, "int", y), Sleep(80), OverCapsule())
MouseButton(event) => DllCall("mouse_event", "uint", event, "int", 0, "int", 0, "uint", 0, "uptr", 0)
PushMouse(down, x, y) {
    DllCall("SetCursorPos", "int", x, "int", y), Sleep(80), MouseButton(down), Sleep(60), MouseButton(down * 2), Sleep(150)
}
Press(key) {
    extended := key >= 0x21 && key <= 0x28 ? 1 : 0
    DllCall("keybd_event", "uchar", key, "uchar", 0, "uint", extended, "uptr", 0), Sleep(30)
    DllCall("keybd_event", "uchar", key, "uchar", 0, "uint", extended | 2, "uptr", 0), Sleep(150)
}

CheckMenu() {
    chain := MenuWindow.Chain, MonitorGetWorkArea(MonitorGetPrimary(), &left, &top, &right, &bottom)
    for point in [[left, top], [right - 1, top], [left, bottom - 1], [right - 1, bottom - 1]] {
        OpenAt(point*), chain[1].OpenSub(IndexOf(chain[1], "Cor")), out := ""
        for menu in chain {
            s := Spot(menu), rim := menu.Around()
            if s.x - rim < left || s.y - rim < top || s.x + s.w + rim > right || s.y + s.h + rim > bottom
                out .= A_Index ": " s.x "," s.y " " s.w "x" s.h "; "
        }
        Expect("cabe na tela aberto em " point[1] "," point[2] ", com submenu", chain.Length " " out, "2 "), MenuWindow.Dismiss()
    }
    Expect("fechado, não sobra janela", chain.Length " " (WinExist("Menu do " ProductName) ? 1 : 0), "0 0")
    texts := ""
    for item in ProgramItems()
        texts .= IsObject(item) ? item.text "|" : ""
    Expect("sem estados forçados no menu", !!RegExMatch(texts, "Automático|Repouso|Ouvindo|Pensando|Falando"), false)

    for ground in LookGrounds {
        SaveLook({hologram: "blue", window: "blue", ground: ground.key, apart: false})
        OpenAt(right - 60, bottom - 40), menu := chain[1], WaitUntil(() => WinActive(menu.Hwnd))
        i := IndexOf(menu, A_Index = 1 ? "Posição" : A_Index = 2 ? "Cor" : "Transparência"), menu.Light(i), menu.OpenSub(i), chain[2].Light(2), Sleep(400), box := Spot(menu)
        Photo("menu-" ground.key ".png", box.x - 260, box.y - 20, box.w + 300, box.h + 40)
        Expect("fundo do menu: " ground.name, Dot(box.x + 6, box.y + menu.controls[2].top + 2), ground.back)
        if !InWine {
            s := Spot(chain[2].controls[2])   ; the submenu is in sight without being the window in use
            Expect("submenu à vista: " ground.name, Dot(s.x + s.w - 14, s.cy), ground.softHot)
        }
        MenuWindow.Dismiss(), Sleep(100)
    }
    SaveLook({hologram: "blue", window: "blue", ground: "white", apart: false})

    OpenAt(right - 60, bottom - 40), menu := chain[1]
    Expect("aberto, recebe o teclado", WaitUntil(() => WinActive(menu.Hwnd)), true)
    Press(0x28), Expect("seta para baixo: o primeiro", menu.hot, 1)
    Press(0x26), Expect("seta para cima: dá a volta", menu.controls[menu.hot].item.text, "Sair")
    Press(0x50), Expect("letra: o item que começa com ela", menu.controls[menu.hot].item.text, "Posição")
    Press(0x27), Expect("seta para a direita: entra no submenu", chain.Length " " (chain.Length = 2 ? chain[2].hot : ""), "2 1")
    Sleep(200), box := Spot(menu), Photo("menu-teclado.png", box.x - 260, box.y - 20, box.w + 300, box.h + 40)
    Press(0x25), Expect("seta para a esquerda: volta", chain.Length " " menu.controls[menu.hot].item.text, "1 Posição")
    Press(0x0D), Press(0x28), Press(0x0D), Expect("Enter escolhe e fecha", WaitUntil(() => !chain.Length && Corner = "bottom-left"), true)
    MenuWindow.Dismiss(), ChooseCorner("bottom-right")
    OpenAt(right - 60, bottom - 40), menu := chain[1], WaitUntil(() => WinActive(menu.Hwnd)), Press(0x1B), Expect("Esc fecha", chain.Length, 0)

    if !InWine {
        OpenAt(right - 60, bottom - 40), menu := chain[1], WaitUntil(() => WinActive(menu.Hwnd)), s := Spot(menu.controls[IndexOf(menu, "Tamanho")])
        DllCall("SetCursorPos", "int", s.cx - 9, "int", s.cy), Sleep(60), DllCall("SetCursorPos", "int", s.cx, "int", s.cy)
        Expect("parar o mouse num item abre o submenu", WaitUntil(() => chain.Length = 2), true)
        s := Spot(chain[2].controls[2]), PushMouse(2, s.cx, s.cy), Expect("o clique escolhe", WaitUntil(() => !chain.Length && Size = "large"), true), ChooseSize("normal")
        CheckReader(), MenuWindow.Dismiss()
        PostMessage(0x404, 0, 0x205, , A_ScriptHwnd), Expect("botão direito no ícone: o mesmo menu", WaitUntil(() => chain.Length = 1), true), MenuWindow.Dismiss()
    }

    OpenAt(x, y) => MenuWindow.Popup(ProgramItems(), x, y)
    IndexOf(menu, text) {
        for i, control in menu.controls
            if control.item.text = text
                return i
    }
    ; Papel 44: caixa de marcar; 43: botão
    CheckReader() {
        OpenAt(right - 60, bottom - 40), menu := chain[1]
        DllCall("LoadLibrary", "str", "oleacc", "ptr"), DllCall("ole32\CLSIDFromString", "str", "{618736E0-3C3D-11CF-810C-00AA00389B71}", "ptr", id := Buffer(16))
        for one in [["Mostrar o holograma", "Mostrar o holograma, 44, 1"], ["Cor", "Cor, submenu, 43, 0"]] {
            DllCall("oleacc\AccessibleObjectFromWindow", "ptr", menu.controls[IndexOf(menu, one[1])].Hwnd, "uint", 0xFFFFFFFC, "ptr", id, "ptr*", &found := 0)
            reader := ComValue(9, found), Expect("leitor de tela: " one[1], reader.accName(0) ", " reader.accRole(0) ", " (reader.accState(0) & 0x10 ? 1 : 0), one[2])
        }
    }
}

Photo(name, x, y, w, h) {
    if !A_Args.Length
        return
    screen := DllCall("GetDC", "ptr", 0, "ptr"), hdc := DllCall("CreateCompatibleDC", "ptr", screen, "ptr"), bitmap := DllCall("CreateCompatibleBitmap", "ptr", screen, "int", w, "int", h, "ptr")
    old := DllCall("SelectObject", "ptr", hdc, "ptr", bitmap, "ptr"), DllCall("BitBlt", "ptr", hdc, "int", 0, "int", 0, "int", w, "int", h, "ptr", screen, "int", x, "int", y, "uint", 0xCC0020)
    DllCall("SelectObject", "ptr", hdc, "ptr", old), DllCall("gdiplus\GdipCreateBitmapFromHBITMAP", "ptr", bitmap, "ptr", 0, "ptr*", &image := 0)
    DllCall("ole32\CLSIDFromString", "str", "{557CF406-1A04-11D3-9A73-0000F81EF32E}", "ptr", png := Buffer(16))
    DllCall("gdiplus\GdipSaveImageToFile", "ptr", image, "wstr", A_Args[1] "\" name, "ptr", png, "ptr", 0), DllCall("gdiplus\GdipDisposeImage", "ptr", image)
    DllCall("DeleteObject", "ptr", bitmap), DllCall("DeleteDC", "ptr", hdc), DllCall("ReleaseDC", "ptr", 0, "ptr", screen)
}
