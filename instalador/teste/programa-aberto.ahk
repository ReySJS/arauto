#Requires AutoHotkey v2.0 64-bit

; Partes comuns dos testes com o programa inteiro aberto. Quem inclui tem os globais Bad e Reopened.

global Received := []   ; clicks that reached the test window, whatever the script was doing: [message, extra information]

Prepare(look := "") {
    folder := ""
    for path in [A_ScriptDir "\produto.ini", A_ScriptDir "\..\produto.ini"]
        if folder = "" && FileExist(path) && RegExMatch(FileRead(path, "UTF-8"), "m)^PastaDados\s*=\s*(\S+)", &found)
            folder := EnvGet("LOCALAPPDATA") "\" found[1]
    DirCreate(folder)
    FileAppend("Nome = Pessoa de Teste`nAvisarVersao = 0`n", folder "\config.ini", "UTF-8-RAW")
    FileAppend("Instruções de teste.", folder "\prompt.txt", "UTF-8-RAW")
    if look != ""
        FileAppend("[Holograma]`n" look, folder "\holograma.ini", "UTF-16")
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

; O que a janela recebe, sem passar pelo OnMessage: ele perde o que chega em hora ininterrompível.
Receive(window) {
    static old := Map(), hears := CallbackCreate(Heard, "F", 4)
    old[window.Hwnd] := DllCall("SetWindowLongPtr", "ptr", window.Hwnd, "int", -4, "ptr", hears, "ptr")

    Heard(hwnd, message, wParam, lParam) {
        if message = 0x201 || message = 0x203 || message = 0x204
            Received.Push([message, DllCall("GetMessageExtraInfo", "ptr")])
        return DllCall("CallWindowProc", "ptr", old[hwnd], "ptr", hwnd, "uint", message, "ptr", wParam, "ptr", lParam, "ptr")
    }
}
ReceivedText() {
    text := ""
    for one in Received
        text .= Format("0x{:X}/{:X} ", one[1], one[2] & 0xFFFFFFFF)
    return text
}
WindowAt(x, y) {
    under := DllCall("WindowFromPoint", "int64", x & 0xFFFFFFFF | y << 32, "ptr"), under := under && DllCall("GetAncestor", "ptr", under, "uint", 2, "ptr")
    try return WinGetClass(under) " " under
    return "nenhuma"
}

; O ponto mais escuro e o mais claro de uma área da tela, e quantos tons há entre os dois.
Shades(x, y, w, h) {
    loop 3
        DllCall("dwmapi\DwmFlush")
    screen := DllCall("GetDC", "ptr", 0, "ptr"), hdc := DllCall("CreateCompatibleDC", "ptr", screen, "ptr"), bitmap := DllCall("CreateCompatibleBitmap", "ptr", screen, "int", w, "int", h, "ptr")
    old := DllCall("SelectObject", "ptr", hdc, "ptr", bitmap, "ptr"), DllCall("BitBlt", "ptr", hdc, "int", 0, "int", 0, "int", w, "int", h, "ptr", screen, "int", x, "int", y, "uint", 0x40CC0020)
    DllCall("SelectObject", "ptr", hdc, "ptr", old), head := Buffer(40, 0), NumPut("uint", 40, "int", w, "int", -h, "ushort", 1, "ushort", 32, head), bits := Buffer(4 * w * h)
    DllCall("GetDIBits", "ptr", hdc, "ptr", bitmap, "uint", 0, "uint", h, "ptr", bits, "ptr", head, "uint", 0)
    DllCall("DeleteObject", "ptr", bitmap), DllCall("DeleteDC", "ptr", hdc), DllCall("ReleaseDC", "ptr", 0, "ptr", screen)
    seen := Map(), low := 999, high := -1, dark := light := 0
    loop w * h {
        dot := NumGet(bits, 4 * (A_Index - 1), "uint") & 0xFFFFFF, sum := (dot >> 16) + (dot >> 8 & 0xFF) + (dot & 0xFF), seen[sum] := 1
        if sum < low
            low := sum, dark := dot
        if sum > high
            high := sum, light := dot
    }
    return {dark: dark, light: light, low: low // 3, high: high // 3, count: seen.Count, text: Format("{:06X} a {:06X}, {} tons", dark, light, seen.Count)}
}
