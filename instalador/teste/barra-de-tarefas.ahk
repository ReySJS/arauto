#Requires AutoHotkey v2.0 64-bit

; Confere o holograma na barra de tarefas de verdade, com o programa inteiro aberto.
; Argumento: a pasta das fotos.
; As contas do espaço livre rodam em qualquer lugar; o resto precisa do Windows.

#Warn All, Off
global Reopened := false, Bad := 0
EnvSet("LOCALAPPDATA", A_Temp "\teste-barra-" ProcessExist())
try DirDelete(EnvGet("LOCALAPPDATA"), true)
DirCreate(EnvGet("LOCALAPPDATA"))
Prepare()
#Include "principal.ahk"
#Include "programa-aberto.ahk"
OnError(LogUnexpected, 0), OnError(TestUnexpected)
CoordMode("Mouse", "Screen"), CoordMode("Pixel", "Screen")
InWine := !!DllCall("GetProcAddress", "ptr", DllCall("GetModuleHandle", "str", "ntdll", "ptr"), "astr", "wine_get_version", "ptr")
if InWine
    SetTimer(StartWebView, 0), SetTimer(CheckStarted, 0)
SetTimer(() => (Note("FALHOU: o teste não terminou"), ExitApp(3)), InWine ? -40000 : -200000)
CheckGaps(), CheckIcon()
if InWine
    CheckNoBar()
else
    CheckBar()
Note(Bad ? "falhas: " Bad : "tudo certo")
ExitApp(Bad ? 1 : 0)

CheckGaps() {
    Text(gaps) {
        out := ""
        for gap in gaps
            out .= gap.from "-" gap.to " "
        return RTrim(out)
    }
    centre := BarGaps(0, 1920, [[1700, 1920], [700, 740], [740, 1200], [720, 760]])
    Expect("vãos com os ícones no centro", Text(centre), "0-700 1200-1700")
    Side(blocks, room, side) => (one := BarChoose(BarGaps(0, 1920, blocks), room, side, 960)) ? one.side " " one.from "-" one.to : "não cabe"
    icons := [[700, 1200], [1700, 1920]]
    Expect("à direita, junto do relógio", Side(icons, 200, "right"), "right 1200-1700"), Expect("à esquerda, na outra ponta", Side(icons, 200, "left"), "left 0-700")
    Expect("sem caber à direita, vai para a esquerda", Side(icons, 600, "right"), "left 0-700"), Expect("e o contrário", Side([[0, 1200], [1700, 1920]], 200, "left"), "right 1200-1700")
    Expect("não cabe em nenhum", Side(icons, 701, "right"), "não cabe")
    Expect("ícones à esquerda: junto do relógio", Side([[0, 300], [1700, 1920]], 200, "right"), "right 300-1700"), Expect("ou junto dos ícones", Side([[0, 300], [1700, 1920]], 200, "left"), "left 300-1700")
    Expect("a sobra depois do relógio não conta", Side([[700, 1200], [1700, 1910]], 200, "right"), "right 1200-1700")
    Expect("com o botão do tempo à esquerda", Text(BarGaps(0, 1920, [[0, 150], [700, 1200], [1700, 1920]])), "150-700 1200-1700")
    Expect("barra lotada", BarGaps(0, 1000, [[0, 600], [600, 1000]]).Length, 0)
}

CheckIcon() {
    for size in [16, 20, 24, 32] {
        for color in ["blue", "amber"] {
            plain := Dots(LookIcon(color, size), size), marked := Dots(LookIcon(color, size, true), size), at := Round(12.2 * size / 16), up := Round(3.8 * size / 16) - 1
            Expect("ícone de " size ", " color ": o ponto da versão nova", Format("{:08X}", marked[up * size + at]) " " (marked[size * size // 2 + size // 4] = plain[size * size // 2 + size // 4]), "FFFFFFFF 1")
        }
    }
    Dots(icon, size) {
        info := Buffer(32, 0), DllCall("GetIconInfo", "ptr", icon, "ptr", info), head := Buffer(40, 0), NumPut("uint", 40, "int", size, "int", -size, "ushort", 1, "ushort", 32, head), bits := Buffer(4 * size * size)
        DllCall("GetDIBits", "ptr", hdc := DllCall("GetDC", "ptr", 0, "ptr"), "ptr", NumGet(info, 24, "ptr"), "uint", 0, "uint", size, "ptr", bits, "ptr", head, "uint", 0), DllCall("ReleaseDC", "ptr", 0, "ptr", hdc)
        list := []
        loop size * size
            list.Push(NumGet(bits, 4 * (A_Index - 1), "uint"))
        return list
    }
}

; Sem barra que se possa ler: espera um pouco e vai para o canto, com um aviso só.
CheckNoBar() {
    global BarWaitMs := 1500, Told := 0
    BarForget(), Place(), Expect("sem barra: espera escondido", BarHidden, true)
    Expect("e vai para o canto", WaitUntil(() => Where = "bottom-right" && !BarHidden, 6000), true)
    Expect("com o aviso dado", BarTold, true), Expect("sem trocar a escolha", HologramChoices().place, "taskbar")
    HologramApply({place: "top-left"}), HologramApply({place: "taskbar"}), Expect("o último lugar solto é lembrado", WaitUntil(() => Where = "top-left", 6000), true)
    Expect("também no arquivo", IniRead(ChoiceFile, "Holograma", "LugarSolto", ""), "top-left")
}

CheckBar() {
    MarkUpdate(true)   ; before the drawing is ready
    Expect("o desenho abriu na barra", WaitUntil(() => Ready && Where = "taskbar" && !BarHidden, 40000), true), Sleep(1500)
    Describe(), CheckPlace("de fábrica"), Expect("a marca pedida antes de abrir", Format("{:06X}", MarkColor()), "FFFFFF")
    MarkUpdate(false), Sleep(400), Expect("sem a marca", Format("{:06X}", MarkColor()) != "FFFFFF", true)
    s := Spot(), Photo("barra.png", 0, s.y - 40, A_ScreenWidth, s.h + 60)
    Expect("a borda lisa foi conferida na barra", WaitUntil(() => OutlineSeen, 40000) " " Smooth, "1 1")
    Note("esfera " Shades(s.x + 4, s.y + 4, s.h - 8, s.h - 8).text "; texto " Shades(s.x + s.h, s.y + 6, 70, s.h - 12).text "; barra vazia " Format("{:06X}", Dot(s.x + s.w + 3, s.cy)))

    key := "HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", theme := RegRead(key, "SystemUsesLightTheme", 0)
    CheckTheme(1), CheckTheme(0), CheckTheme(1)
    RegWrite(theme, "REG_DWORD", key, "SystemUsesLightTheme"), DllCall("SendMessageTimeout", "ptr", 0xFFFF, "uint", 0x1A, "ptr", 0, "str", "ImmersiveColorSet", "uint", 2, "uint", 3000, "ptr*", 0), Sleep(1500)

    for one in [[0, 0], [1, 0], [0, 1], [1, 1]] {
        HologramApply({words: one[1], voice: one[2]}), Sleep(900), CheckPlace("detalhes " one[1] ", voz " one[2])
    }
    CheckSides()
    MarkUpdate(true), Sleep(400), Expect("a marca da versão nova", Format("{:06X}", MarkColor()), "FFFFFF"), MarkUpdate(false)

    WinActivate("ahk_class Shell_TrayWnd"), Sleep(400), Expect("a barra em uso não passa por cima dele", AboveBar(), true)
    Expect("o mouse o acha na barra", OverAt(s.cx, s.cy), true)
    PushMouse(8, s.cx, s.cy), Expect("o direito abre o menu do programa", WaitUntil(() => MenuWindow.Chain.Length = 1), true), Sleep(500)
    Expect("e ele não some com o menu aberto", BarHidden, false), MenuWindow.Dismiss()

    full := Gui("-Caption -DPIScale"), full.BackColor := "204060", full.Show("x0 y0 w" A_ScreenWidth " h" A_ScreenHeight), WinActivate(full)
    Expect("tela cheia: some", WaitUntil(() => BarHidden, 4000), true), Note("na frente, no lugar dele: " WindowAt(s.cx, s.cy))
    full.Destroy(), Expect("e volta depois", WaitUntil(() => !BarHidden && AboveBar(), 5000), true)

    data := Buffer(48, 0), NumPut("uint", 48, data), NumPut("ptr", BarWindow(), data, 8), was := DllCall("shell32\SHAppBarMessage", "uint", 4, "ptr", data, "uptr")
    DllCall("SetCursorPos", "int", 300, "int", 200), NumPut("ptr", was | 1, data, 40), DllCall("shell32\SHAppBarMessage", "uint", 10, "ptr", data), WinActivate("ahk_class Progman")
    Expect("barra recolhida: some com ela", WaitUntil(() => BarHidden, 8000), true), Expect("sem trocar de lugar", Where, "taskbar")
    NumPut("ptr", was, data, 40), DllCall("shell32\SHAppBarMessage", "uint", 10, "ptr", data), Expect("de volta com a barra", WaitUntil(() => !BarHidden, 8000), true), Sleep(1000)

    ; Janelas de outro programa dentro da barra, como as dos medidores de rede, ocupando o que sobra
    other := A_ScriptDir "\ocupar.ahk"
    try FileDelete(other)
    FileAppend('
    (
        Persistent
        SetTimer(ExitApp, -120000)
        tray := DllCall("FindWindow", "str", "Shell_TrayWnd", "ptr", 0, "ptr"), WinGetPos(, , &w, &h, tray), kept := []
        loop 3 {
            block := Gui("-Caption +E0x08000000 -DPIScale"), block.BackColor := "803020", kept.Push(block)
            DllCall("SetWindowLongPtr", "ptr", block.Hwnd, "int", -16, "ptr", 0x40000000, "ptr"), DllCall("SetParent", "ptr", block.Hwnd, "ptr", tray)
            DllCall("SetWindowPos", "ptr", block.Hwnd, "ptr", 0, "int", w * (A_Index - 1) // 3, "int", 0, "int", w // 3 + 1, "int", h, "uint", 0x50)
        }
    )', other, "UTF-8")
    Run('"' A_AhkPath '" "' other '"', , , &filler)
    Expect("sem espaço: vai para o canto", WaitUntil(() => Where = "bottom-right" && !BarHidden, 15000), true), Expect("com um aviso", BarTold, true), Describe()
    Expect("sem trocar a escolha", HologramChoices().place " " ReadChoices().place, "taskbar taskbar"), Photo("barra-cheia.png", 0, A_ScreenHeight - 200, A_ScreenWidth, 200)
    ProcessClose(filler)
    Expect("com espaço, volta para a barra", WaitUntil(() => Where = "taskbar", 45000), true), Sleep(1000), CheckPlace("de volta")

    ; O Windows lê o lado dos ícones ao reabrir a barra
    advanced := "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced", align := RegRead(advanced, "TaskbarAl", ""), RegWrite(0, "REG_DWORD", advanced, "TaskbarAl")
    old := BarWindow(), RunWait('taskkill /f /im explorer.exe', , "Hide")
    if !WaitUntil(() => BarWindow() && BarWindow() != old, 10000)
        Run("explorer.exe")
    Expect("o Explorer reabre a barra", WaitUntil(() => BarWindow() && BarWindow() != old, 25000), true)
    Expect("e o holograma volta para ela", WaitUntil(() => Where = "taskbar" && !BarHidden && AboveBar(), 25000), true), Sleep(3500), Describe(), CheckPlace("depois do Explorer"), CheckIconsLeft()
    align = "" ? RegDelete(advanced, "TaskbarAl") : RegWrite(align, "REG_DWORD", advanced, "TaskbarAl")
    s := Spot(), Photo("barra-depois.png", 0, s.y - 40, A_ScreenWidth, s.h + 60)

    ; Só a esfera cabe dos dois lados desta tela pequena
    CheckSides() {
        HologramApply({words: 0, voice: 0}), CheckSide("esfera à direita", "right"), HologramApply({side: "left"}), CheckSide("esfera à esquerda", "left")
        HologramApply({side: "right", words: 1, voice: 1}), Sleep(900), s := Spot()
    }
    ; Com os ícones à esquerda, ele inteiro cabe junto do relógio e junto deles
    CheckIconsLeft() {
        first := A_ScreenWidth
        for block in BarBlocks(BarWindow())
            first := Min(first, block[1])
        if first > 100
            return Note("pulado: este Windows não pôs os ícones à esquerda (o primeiro está em " first ")")
        CheckSide("ícones à esquerda, ele à direita", "right"), Photo("barra-direita.png", 0, Spot().y - 40, A_ScreenWidth, Spot().h + 60)
        HologramApply({side: "left"}), CheckSide("ícones à esquerda, ele junto deles", "left"), HologramApply({side: "right"}), Sleep(900)
    }
    ; Encostado no que vem depois dele, à direita, ou antes, à esquerda
    CheckSide(what, side) {
        Sleep(900), CheckPlace(what), Expect(what ": o lado", BarSide, side), mine := Spot(), near := 9999
        box := Spot(BarWindow()), blocks := BarBlocks(BarWindow()), blocks.Push([box.x - 1, box.x], [box.x + box.w, box.x + box.w + 1])
        for block in blocks
            if (away := side = "right" ? block[1] - (mine.x + mine.w - EdgePad) : mine.x + EdgePad - block[2]) >= 0
                near := Min(near, away)
        Expect(what ": encostado", near, Round(BarGap * BarRead().scale))
    }
    CheckTheme(light) {
        RegWrite(light, "REG_DWORD", key, "SystemUsesLightTheme"), DllCall("SendMessageTimeout", "ptr", 0xFFFF, "uint", 0x1A, "ptr", 0, "str", "ImmersiveColorSet", "uint", 2, "uint", 3000, "ptr*", 0)
        Expect("tema " (light ? "claro" : "escuro") ": muda sem reabrir", WaitUntil(() => !!InStr(Layout, " clara") = light, 8000), true), Sleep(1500)
        words := Shades(s.x + s.h, s.y + 6, 70, s.h - 12), Note("texto no tema " (light ? "claro: " : "escuro: ") words.text ", barra " Format("{:06X}", Dot(s.x + s.w + 3, s.cy)))
        Expect("e o texto se lê", light ? words.low < 80 : words.high > 200, true), Photo("barra-" (light ? "clara" : "escura") ".png", 0, s.y - 40, A_ScreenWidth, s.h + 60)
    }
}

MarkColor() {
    s := Spot(), d := 18.5 * 0.7071 * (s.h - 2 * EdgePad) / 40
    return Dot(Round(s.x + s.h / 2 + d), Round(s.y + s.h / 2 - d))
}

Describe() {
    bar := BarRead(), text := ""
    if bar.state = ""
        for gap in bar.gaps
            text .= gap.from "-" gap.to " "
    s := Spot(), Note("barra [" bar.state "] " (bar.state = "" ? bar.left "," bar.top "," bar.right "," bar.bottom " escala " bar.scale : "") "; livres " text "; leitura " BarCost " ms " BarNote "; holograma " s.x "," s.y " " s.w "x" s.h " " Where " " Layout)
    text := ""
    try for block in BarBlocks(BarWindow())
        text .= block[1] "-" block[2] " "
    Note("ocupado: " text)
}

; Dentro da barra, sem cobrir nada, por cima dela e à vista
CheckPlace(what) {
    s := Spot(), box := Spot(BarWindow()), x := s.x + EdgePad, w := s.w - 2 * EdgePad, over := ""
    for block in BarBlocks(BarWindow())
        if x < block[2] && x + w > block[1]
            over .= block[1] "-" block[2] " "
    Expect(what ": dentro da barra", Where " " (x >= box.x && x + w <= box.x + box.w && s.y + EdgePad >= box.y && s.y + s.h - EdgePad <= box.y + box.h), "taskbar 1")
    Expect(what ": sem cobrir ícone nem relógio", over, ""), Expect(what ": por cima da barra", AboveBar(), true)
}
AboveBar() {
    tray := BarWindow(), above := Win.Hwnd
    while A_Index < 1000 && above := DllCall("GetWindow", "ptr", above, "uint", 3, "ptr")
        if above = tray
            return false
    return !!DllCall("IsWindowVisible", "ptr", Win.Hwnd)
}
