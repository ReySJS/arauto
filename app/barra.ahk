#Requires AutoHotkey v2.0 64-bit

; barra: o lugar do holograma na barra de tarefas do monitor principal.
; É uma janela própria, por cima da barra: nada é posto dentro do Explorer.
; Lê onde estão os ícones, fica na ponta escolhida, ou na outra sem espaço, e acompanha a barra.
; Sem espaço em nenhuma, ou sem leitura, fica no último lugar solto até caber de novo.

; ============================== CONFIGURAÇÃO ==============================

global BarLookMs := 250      ; a barra mudou de lugar, sumiu ou ficou por cima? (barato)
global BarReadMs := 3000     ; onde estão os ícones (pergunta ao Explorer)
global BarGap    := 8        ; distância dos ícones, em px na escala 100%
global BarReturn := 24       ; folga a mais para voltar à barra ou à ponta escolhida, para não ficar indo e vindo
global BarWaitMs := 20000    ; o Explorer reiniciando: espera isto antes de desistir

; =========================================================================

global BarState := ""        ; "in": na barra; "out": não coube; "": ainda não se sabe
global BarSide := ""         ; "left" ou "right": em qual ponta da barra ele está
global BarHidden := false    ; a barra está recolhida ou coberta: o holograma some com ela
global BarHits := 0, BarMissed := 0, BarTold := false, BarCost := 0, BarNote := ""
global BarHook := 0, BarHookOf := 0

BarStart() {
    OnMessage(DllCall("RegisterWindowMessage", "str", "TaskbarCreated", "uint"), (*) => SetTimer(Place, -500))
    SetTimer(BarWatch, BarLookMs)
}

BarWindow() => DllCall("FindWindow", "str", "Shell_TrayWnd", "ptr", 0, "ptr")

; Onde ele fica na barra. 0: não cabe, use o lugar solto; -1: por enquanto, escondido.
BarSpot() {
    global BarState, BarSide, BarHits, BarMissed
    bar := BarRead(), why := bar.state
    if why = "hidden"
        return -1
    if why = "" {
        unit := bar.scale, tall := Max(20, Min(40, Round((bar.bottom - bar.top) / unit) - 8)), gap := Round(BarGap * unit)
        w := Round(HologramWidth(tall) * unit), h := Round(tall * unit)
        need := w + 2 * gap, spare := Round(BarReturn * unit), middle := (bar.left + bar.right) // 2
        room := BarChoose(bar.gaps, need + (BarState = "out" ? spare : 0), Choices.side, middle)
        if room && BarSide != "" && room.side != BarSide && room.to - room.from < need + spare   ; it only comes back with room to spare
            if (same := BarChoose(bar.gaps, need, BarSide, middle)) && same.side = BarSide
                room := same
        if room {
            if BarState = "out" && ++BarHits < 2
                return 0
            BarState := "in", BarSide := room.side, BarHits := BarMissed := 0
            return {x: room.side = "right" ? room.to - gap - w : room.from + gap, y: bar.top + (bar.bottom - bar.top - h) // 2
                , w: w, h: h, unit: unit, left: bar.left, top: bar.top, right: bar.right, bottom: bar.bottom}
        }
        why := "full"
    }
    BarHits := 0
    if BarState = "out"
        return 0
    if !BarMissed
        BarMissed := A_TickCount
    if A_TickCount - BarMissed < (why = "side" ? 0 : why != "full" ? BarWaitMs : BarState = "in" ? 600 : 0) {
        SetTimer(Place, -700)
        return -1
    }
    BarState := "out", BarMissed := 0
    Log("Fora da barra de tarefas: " why (BarNote = "" ? "" : " (" BarNote ")"))
    BarTell(why)
    return 0
}

; Um aviso só, até a pessoa escolher a barra outra vez.
BarTell(why) {
    global BarTold
    if BarTold
        return
    BarTold := true, end := " O holograma voltou para a posição anterior."
    text := why = "full" ? "A barra de tarefas está cheia." : why = "side" ? "O holograma não cabe na barra de tarefas em pé." : "Não consegui usar a barra de tarefas."
    SetTimer(() => Notify(text end), -10)
}

; Começa do zero, porque a escolha mudou. again: a barra acabou de ser escolhida, e pode avisar de novo.
BarForget(again := false) {
    global BarState := "", BarSide := "", BarHits := 0, BarMissed := 0, BarTold := BarTold && !again
}

; ============================== ESPAÇO LIVRE ==============================

; state: "" lida, "gone" sem barra, "hidden" recolhida, "side" em pé, "unreadable" sem resposta.
BarRead() {
    global BarCost, BarNote
    if !tray := BarWindow()
        return {state: "gone"}
    DllCall("GetWindowRect", "ptr", tray, "ptr", box := Buffer(16))
    left := NumGet(box, 0, "int"), top := NumGet(box, 4, "int"), right := NumGet(box, 8, "int"), bottom := NumGet(box, 12, "int")
    if right - left < bottom - top
        return {state: "side"}
    if !BarOnScreen(tray)
        return {state: "hidden"}
    start := A_TickCount
    try blocks := BarBlocks(tray), BarNote := ""
    catch as err
        blocks := [], BarNote := StrReplace(err.Message, "`n", " ")
    BarCost := A_TickCount - start
    if !blocks.Length
        return {state: "unreadable"}
    dpi := 0
    try dpi := DllCall("GetDpiForWindow", "ptr", tray, "uint")
    return {state: "", left: left, top: top, right: right, bottom: bottom, scale: (dpi || A_ScreenDPI) / 96, gaps: BarGaps(left, right, blocks)}
}

; O que ocupa a barra, em [começo, fim]: botões, relógio e janelas de outros programas.
BarBlocks(tray) {
    static uia := 0, cache := 0, all := 0
    static CONTAINERS := Map(50033, 1, 50032, 1, 50026, 1, 50021, 1, 50008, 1, 50018, 1, 50025, 1)   ; pane, window, group, toolbar, list, tabs, custom
    if !uia {
        uia := ComObject("{E22AD333-B25F-460C-83D0-0581107395C9}", "{34723AFF-0C9D-49D0-9896-7AB52DF8CD8A}")   ; CUIAutomation8, IUIAutomation2
        ComCall(61, uia, "uint", 1000), ComCall(63, uia, "uint", 1500)              ; connection and transaction timeouts: a stuck Explorer
        ComCall(20, uia, "ptr*", cache := ComValue(13, 0))                          ; CreateCacheRequest
        for id in [30001, 30003]                                                    ; rectangle, type
            ComCall(3, cache, "int", id)
        ComCall(21, uia, "ptr*", all := ComValue(13, 0))                            ; CreateTrueCondition
    }
    ComCall(6, uia, "ptr", tray, "ptr*", window := ComValue(13, 0))                 ; ElementFromHandle
    ComCall(8, window, "int", 4, "ptr", all, "ptr", cache, "ptr*", list := ComValue(13, 0))   ; FindAllBuildCache, descendants
    ComCall(3, list, "int*", &count := 0)
    DllCall("GetWindowRect", "ptr", tray, "ptr", rect := Buffer(16)), from := NumGet(rect, 0, "int"), wide := NumGet(rect, 8, "int") - from
    blocks := []
    loop count {
        ComCall(4, list, "int", A_Index - 1, "ptr*", element := ComValue(13, 0))
        ComCall(53, element, "int*", &type := 0), ComCall(75, element, "ptr", rect)
        if !CONTAINERS.Has(type)
            Add()
    }
    if !blocks.Length   ; nothing answered: better no place than one over the icons
        return blocks
    DllCall("GetWindowThreadProcessId", "ptr", tray, "uint*", &explorer := 0), child := 0
    while child := DllCall("FindWindowEx", "ptr", tray, "ptr", child, "ptr", 0, "ptr", 0, "ptr") {
        DllCall("GetWindowThreadProcessId", "ptr", child, "uint*", &owner := 0)
        DllCall("GetClassName", "ptr", child, "ptr", name := Buffer(128), "int", 64)
        if DllCall("IsWindowVisible", "ptr", child) && (owner != explorer || StrGet(name) = "TrayNotifyWnd")
            DllCall("GetWindowRect", "ptr", child, "ptr", rect), Add()
    }
    return blocks

    Add() {
        a := NumGet(rect, 0, "int"), b := NumGet(rect, 8, "int")
        if b > a && NumGet(rect, 12, "int") > NumGet(rect, 4, "int") && b - a < wide / 2 && b > from && a < from + wide
            blocks.Push([a, b])
    }
}

; Os espaços livres entre left e right.
BarGaps(left, right, blocks) {
    gaps := [], at := left, rest := blocks.Clone()
    while rest.Length {
        first := 1
        for i, one in rest
            if one[1] < rest[first][1]
                first := i
        one := rest.RemoveAt(first)
        if one[1] > at
            gaps.Push({from: at, to: Min(one[1], right)})
        at := Max(at, one[2])
    }
    if at < right
        gaps.Push({from: at, to: right})
    return gaps
}

; O espaço onde cabe `room` mais perto da ponta pedida, e em que ponta dele ficar. 0: não cabe.
BarChoose(gaps, room, side, middle) {
    best := 0
    for gap in gaps
        if gap.to - gap.from >= room && (!best || side = "right")
            best := gap
    ; All of it on the other half of the taskbar: it goes to that end
    return best && {from: best.from, to: best.to, side: best.to <= middle ? "left" : best.from >= middle ? "right" : side}
}

; ============================== ACOMPANHAR ==============================

BarWatch() {
    static last := "", read := 0
    if Choices.place != "taskbar" || !Visible || Broken || !Ready || Moving
        return
    tray := BarWindow(), BarListen(tray), now := tray
    for window in [tray, DllCall("FindWindowEx", "ptr", tray, "ptr", 0, "str", "TrayNotifyWnd", "ptr", 0, "ptr")] {   ; the clock area grows
        DllCall("GetWindowRect", "ptr", window, "ptr", box := Buffer(16, 0))
        now .= " " NumGet(box, 0, "int") "," NumGet(box, 4, "int") "," NumGet(box, 8, "int") "," NumGet(box, 12, "int")
    }
    if now != last || A_TickCount - read > Max(BarReadMs, Min(15000, 50 * BarCost))
        last := now, read := A_TickCount, Place()
    if BarState = "in"
        BarKeep(tray)
}

; Some junto com a barra e fica por cima dela, sem passar por cima do que cobre a barra.
BarKeep(tray) {
    hide := !tray || !BarOnScreen(tray) || BarCovered(tray)
    if hide != BarHidden
        return BarShow(!hide)
    if hide
        return
    above := Win.Hwnd
    while A_Index < 1000 && above := DllCall("GetWindow", "ptr", above, "uint", 3, "ptr")   ; GW_HWNDPREV
        if above = tray
            return DllCall("SetWindowPos", "ptr", Win.Hwnd, "ptr", -1, "int", 0, "int", 0, "int", 0, "int", 0, "uint", 0x13)
}

BarShow(on) {
    global BarHidden := !on
    if on && Visible && Ready
        ShowWithoutFocus()
    else if !on
        Win.Hide()
}

; Inteira na tela? Recolhida sozinha, ela desce e deixa só uma linha.
BarOnScreen(tray) {
    DllCall("GetWindowRect", "ptr", tray, "ptr", box := Buffer(16)), info := Buffer(40, 0), NumPut("uint", 40, info)
    if !DllCall("IsWindowVisible", "ptr", tray) || !DllCall("GetMonitorInfo", "ptr", DllCall("MonitorFromWindow", "ptr", tray, "uint", 2, "ptr"), "ptr", info)
        return false
    return NumGet(box, 4, "int") >= NumGet(info, 8, "int") - 2 && NumGet(box, 12, "int") <= NumGet(info, 16, "int") + 2
}

; Um programa em tela cheia, ou outra janela, está na frente da barra onde o holograma fica?
BarCovered(tray) {
    WinGetPos(&x, &y, , &h, Win), at := x + h // 2 & 0xFFFFFFFF | (y + h // 2) << 32   ; the middle of the sphere
    under := DllCall("WindowFromPoint", "int64", at, "ptr"), under := under && DllCall("GetAncestor", "ptr", under, "uint", 2, "ptr")
    return under && under != tray && !MenuWindow.Holds(under)   ; the program's own menu does not count
}

; O Windows avisa na hora quando a barra se mexe ou outra janela vem para a frente.
BarListen(tray) {
    global BarHook, BarHookOf
    static heard := CallbackCreate(BarHeard, , 7), front := DllCall("SetWinEventHook", "uint", 3, "uint", 3, "ptr", 0, "ptr", heard, "uint", 0, "uint", 0, "uint", 0, "ptr")
    if tray = BarHookOf
        return
    if BarHook
        DllCall("UnhookWinEvent", "ptr", BarHook)
    BarHookOf := tray, thread := tray ? DllCall("GetWindowThreadProcessId", "ptr", tray, "uint*", &owner := 0, "uint") : 0
    ; show, hide, order and place
    BarHook := thread ? DllCall("SetWinEventHook", "uint", 0x8002, "uint", 0x800B, "ptr", 0, "ptr", heard, "uint", owner, "uint", thread, "uint", 0, "ptr") : 0
}

BarHeard(hook, event, hwnd, object, *) {
    if event = 3 || hwnd = BarHookOf && !(object & 0xFFFFFFFF)
        SetTimer(BarSoon, -1)
}
BarSoon() => BarWatch()

; A barra é clara? Vale o tema do Windows, não o dos programas.
BarIsLight() => RegRead("HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "SystemUsesLightTheme", 0) = 1
