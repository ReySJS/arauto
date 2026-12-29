#Requires AutoHotkey v2.0 64-bit

; janela-pergunta: a janela das perguntas e dos avisos do programa, no lugar das caixas padrão do Windows. Sem som e sem
; ícone de alerta, com as cores da cápsula do holograma. Usada pelo principal.ahk e pelo auxiliar.ahk.
; Os botões são botões comuns do Windows, só pintados: teclado e leitor de tela os tratam como tais. Com o alto contraste
; ligado, a janela inteira fica com as cores do sistema.

global AskColors := {back: "0F2140", rim: "3A5C8F", title: "E8F1FC", text: "C3D2E6", main: 0x3DB4FF, mainText: 0x0A1628, plain: 0x1D3560, plainText: 0xE8F1FC, trouble: "D9A441"}

; Mostra a pergunta e espera. buttons: [[texto, valor], ...], na ordem da tela; no lugar do valor, uma função que faz algo
; e devolve o texto novo do botão, com a janela aberta. Devolve o valor escolhido; fechar ou Esc é sempre o último botão.
; settings, todos opcionais: safe (qual botão o Enter aciona, 1 se faltar), seconds (fecha sozinha), owner (janela dona, que
; fica travada enquanto isso) e trouble (algo deu errado: uma linha âmbar no topo).
AskPerson(title, text, buttons, settings := {}) {
    answer := buttons[buttons.Length][2], plain := AskHighContrast()
    owner := settings.HasOwnProp("owner") ? settings.owner : 0
    window := Gui("-Caption -MinimizeBox +AlwaysOnTop" (owner ? " +Owner" owner.Hwnd : ""), ProductName ": " title)
    window.MarginX := 28, window.MarginY := 24
    if !plain
        window.BackColor := AskColors.back
    window.SetFont("s10 w600", "Segoe UI"), widths := [], wide := -10
    for button in buttons {
        window.AddText("Hidden xm ym", button[1]).GetPos(, , &width)
        widths.Push(Max(110, width + 36)), wide += widths[A_Index] + 10
    }
    wide := Max(480, wide)
    head := 0
    try head := window.AddPicture("xm ym w32 h32", A_ScriptDir "\holograma.ico")
    if head
        DllCall("SetWindowText", "ptr", head.Hwnd, "str", "")   ; or a screen reader would say the path of the file
    window.SetFont("s14 w600" (plain ? "" : " c" AskColors.title), "Segoe UI")
    window.AddText((head ? "x+14 yp+2 w" wide - 46 : "xm w" wide), StrReplace(title, "&", "&&"))   ; a lone "&" would turn the next letter, or the space bar, into a shortcut
    window.SetFont("s10 w400" (plain ? "" : " c" AskColors.text))
    window.AddText("xm y+16 w" wide, StrReplace(text, "&", "&&"))
    window.SetFont("s10 w600")
    for button in buttons {
        control := window.AddButton((A_Index = 1 ? "xm y+24" : "x+10 yp") " h36 w" widths[A_Index], button[1])
        control.OnEvent("Click", Chosen.Bind(button[2]))
        if !plain
            control.OnNotify(-12, AskPaintButton.Bind(A_Index = 1))   ; NM_CUSTOMDRAW
        if A_Index = (settings.HasOwnProp("safe") ? settings.safe : 1)
            control.Opt("+Default"), control.Focus()
    }
    window.OnEvent("Escape", Closing), window.OnEvent("Close", Closing)
    window.Show("Hide"), hwnd := window.Hwnd, window.GetClientPos(, , &width, &height)
    if !plain
        AskRim(window, width, height, settings.HasOwnProp("trouble") && settings.trouble ? AskColors.trouble : AskColors.rim)
    drag := (wParam, lParam, message, under) => under = hwnd ? PostMessage(0xA1, 2, 0, , "ahk_id " hwnd) : ""
    OnMessage(0x201, drag)   ; there is no title bar: the window is dragged by any empty part
    try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", hwnd, "uint", 33, "int*", 2, "uint", 4)   ; round corners, on Windows 11
    if owner
        owner.Opt("+Disabled")
    window.Show("Center")
    if settings.HasOwnProp("seconds")
        SetTimer((*) => WinExist("ahk_id " hwnd) ? Closing() : 0, -settings.seconds * 1000)
    WinWaitClose(hwnd)
    OnMessage(0x201, drag, 0)
    return answer

    Chosen(value, control, *) {
        if value is Func
            return control.Text := value()
        answer := value
        Closing()
    }
    Closing(*) {
        if owner   ; before this window goes, or the focus would land on another program
            owner.Opt("-Disabled")
        window.Destroy()
    }
}

; Uma linha fina em volta, na cor da borda da cápsula.
AskRim(window, w, h, color) {
    for place in ["x0 y0 w" w " h3", "x0 y" h - 1 " w" w " h1", "x0 y0 w1 h" h, "x" w - 1 " y0 w1 h" h]
        window.AddText(place " Background" color)
}

AskHighContrast() {
    info := Buffer(16, 0), NumPut("uint", 16, info)   ; HIGHCONTRAST
    return DllCall("SystemParametersInfo", "uint", 0x42, "uint", 16, "ptr", info, "uint", 0) && NumGet(info, 4, "uint") & 1
}

; O Windows avisa antes de desenhar cada parte do botão; aqui ele é desenhado inteiro.
AskPaintButton(main, control, lParam) {
    if NumGet(lParam, 24, "uint") != 1   ; CDDS_PREPAINT
        return 0
    state := NumGet(lParam, 64, "uint"), hdc := NumGet(lParam, 32, "ptr"), box := lParam + 40
    hot := state & 0x41, focus := state & 0x10
    fill := main ? AskColors.main : AskColors.plain, ink := main ? AskColors.mainText : AskColors.plainText
    if hot
        fill := AskBlend(fill, 0xFFFFFF, .14)
    brush := DllCall("CreateSolidBrush", "uint", AskBgr(Integer("0x" AskColors.back)), "ptr")
    DllCall("FillRect", "ptr", hdc, "ptr", box, "ptr", brush), DllCall("DeleteObject", "ptr", brush)
    brush := DllCall("CreateSolidBrush", "uint", AskBgr(fill), "ptr")
    pen := DllCall("CreatePen", "int", 0, "int", focus ? 2 : 1, "uint", AskBgr(focus ? 0xE8F1FC : fill), "ptr")
    oldBrush := DllCall("SelectObject", "ptr", hdc, "ptr", brush, "ptr"), oldPen := DllCall("SelectObject", "ptr", hdc, "ptr", pen, "ptr")
    radius := 10 * A_ScreenDPI // 96
    DllCall("RoundRect", "ptr", hdc, "int", NumGet(box, 0, "int") + (focus ? 1 : 0), "int", NumGet(box, 4, "int") + (focus ? 1 : 0), "int", NumGet(box, 8, "int"), "int", NumGet(box, 12, "int"), "int", radius, "int", radius)
    DllCall("SelectObject", "ptr", hdc, "ptr", oldBrush), DllCall("SelectObject", "ptr", hdc, "ptr", oldPen)
    DllCall("DeleteObject", "ptr", brush), DllCall("DeleteObject", "ptr", pen)
    font := SendMessage(0x31, 0, 0, control), oldFont := DllCall("SelectObject", "ptr", hdc, "ptr", font, "ptr")
    DllCall("SetBkMode", "ptr", hdc, "int", 1), DllCall("SetTextColor", "ptr", hdc, "uint", AskBgr(ink))
    DllCall("DrawText", "ptr", hdc, "str", control.Text, "int", -1, "ptr", box, "uint", 0x825)   ; centered, one line, "&" as it is
    DllCall("SelectObject", "ptr", hdc, "ptr", oldFont)
    return 4   ; CDRF_SKIPDEFAULT
}

AskBgr(rgb) => (rgb & 0xFF) << 16 | rgb & 0xFF00 | rgb >> 16

AskBlend(a, b, share) {
    mixed := 0
    for shift in [16, 8, 0]
        mixed |= Round((a >> shift & 255) * (1 - share) + (b >> shift & 255) * share) << shift
    return mixed
}
