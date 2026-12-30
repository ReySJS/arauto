#Requires AutoHotkey v2.0 64-bit

; holograma: a esfera dentro de uma cápsula, em janela própria (WebView2).
; O clique passa por ela, menos o botão direito, que abre o menu, e o arrastar da posição livre.
; Reage à conversa pelos medidores de volume (medidor.ahk): não abre o microfone nem grava som.
; As escolhas do menu ficam em holograma.ini, na pasta de dados.

; ============================== CONFIGURAÇÃO ==============================

global EdgeMargin := 16    ; distância da borda da tela e da barra de tarefas, em px na escala 100%

; Uma leitura que não termina deixa o holograma fora das capturas por no máximo este tempo.
global ReadMaxMs := 30000

; Enquanto o auxiliar trabalha, a esfera gira depressa; sem notícia dele por este tempo, ela para.
global WorkMaxMs := 180000

; Intervalos de consulta em milissegundos
global PollActiveMs := 30      ; alguém falando
global PollCallMs   := 60      ; em chamada, em silêncio
global PollIdleMs   := 250     ; fora de chamada, com o Claude aberto
global ScanMs       := 1500    ; procura chamada, dispositivo novo ou o Claude reaberto

; =========================================================================

global PageFile   := A_ScriptDir "\holograma.html"
global LoaderFile := A_ScriptDir "\WebView2Loader.dll"
global LogFile    := ProductData "\registro.log"
global DataDir    := ProductData "\WebView2"
global ChoiceFile := LookFile()   ; cores.ahk

global States := [["idle", "Repouso"], ["listening", "Ouvindo"], ["thinking", "Pensando"], ["speaking", "Falando"]]
; key, name in the menu, size in px at 100% scale (the page draws the same sizes)
global Capsules := [["pill", "Pílula", 164, 56], ["porthole", "Escotilha", 128, 128]]
global Sizes := [["normal", "Normal"], ["large", "Grande"]]
global LargeFactor := 1.5
global EdgePad := 2            ; free strip around the capsule, in real px: the window never touches the outline
global Corners := [["bottom-right", "Inferior direito"], ["bottom-left", "Inferior esquerdo"], ["top-right", "Superior direito"], ["top-left", "Superior esquerdo"], ["free", "Livre: arrastar"]]
global Glasses := [["none", "Nenhuma"], ["body", "Só o fundo"], ["all", "Tudo"]]
global Capsule := ReadChoice("Capsula", Capsules), Size := ReadChoice("Tamanho", Sizes), Corner := ReadChoice("Posicao", Corners)
global Glass := ReadChoice("Transparencia", Glasses)
global FreeSpot := ReadSpot()  ; {monitor, x, y}: where the person dropped it, or 0
global Moving := 0             ; while the person places it: {x, y, hint}
global Reading := false   ; the helper is reading the screen
global Look := SavedLook()     ; the colours of the hologram and of the windows
global Smooth := true          ; false: this Windows cannot blend the edge, so the window is cut (CheckOutline)
global OutlineSeen := 0        ; 1 once CheckOutline saw it working on the screen
global EdgeNote := ""          ; result of CheckOutline, for the diagnostics
global Layout := "", LayoutId := 0   ; what the page was last asked to draw
global CurrentState := "idle"
global Working := false        ; the helper is bringing the Central: shown in place of the state
global WorkText := ""          ; what the pill says meanwhile, in place of the state
global ShownForWork := false   ; it was hidden before, and goes back to hidden if that fails
global Voice := VoiceState(), Meters := VoiceMeters()
global OutPeak := 0.0, MicPeak := 0.0
global Diag := 0, DiagText := 0, PollInterval := 0
global Visible := true
global Ready := false
global Closing := false
global Broken := false         ; the drawing failed; the rest of the program goes on without it
global Win := 0
global Env := 0, Controller := 0, View := 0   ; WebView2 COM interfaces
global Handlers := []                          ; keeps the callback objects alive

; Real pixels on every monitor, so the size follows the screen scale.
if !DllCall("SetThreadDpiAwarenessContext", "ptr", -4, "ptr")
    DllCall("SetThreadDpiAwarenessContext", "ptr", -3, "ptr")

OnError(LogUnexpected)
OnExit(Cleanup)
try FileDelete(LogFile)
Log("Início. Windows " A_OSVersion ", AutoHotkey " A_AhkVersion)

for needed in [PageFile, LoaderFile]
    if !FileExist(needed)
        Stop("Falta um arquivo na pasta do programa:`n" needed "`n`nDeixe todos os arquivos juntos na mesma pasta.")

BuildTray()
BuildWindow()
ListenToMouse()
SetTimer(StartWebView, -1)
SetTimer(CheckStarted, -30000)
SetTimer(ScanAudio, ScanMs)

; ============================== BANDEJA ==============================

BuildTray() {
    A_IconTip := ProductName
    ShowTrayIcon()
    A_TrayMenu.Delete()   ; the menu is the program's own (principal.ahk, OpenMenu)
}

; Os itens do holograma no menu do programa.
HologramItems() {
    colors := []
    for c in LookColors
        colors.Push({text: c.name, run: ChooseColor.Bind(c.key), on: c.key = Look.hologram, swatch: c.lit})
    places := Options(Corners, Corner, ChooseCorner), places.InsertAt(places.Length, "")
    return [{text: "Mostrar o holograma", run: ToggleVisible, on: Visible},
        {text: "Cápsula", items: Options(Capsules, Capsule, ChooseCapsule)},
        {text: "Cor", items: colors},
        {text: "Tamanho", items: Options(Sizes, Size, ChooseSize)},
        {text: "Posição", items: places},
        {text: "Transparência", items: Options(Glasses, Glass, ChooseGlass)}]

    Options(list, chosen, choose) {
        items := []
        for one in list
            items.Push({text: one[2], run: choose.Bind(one[1]), on: one[1] = chosen})
        return items
    }
}

ChooseCapsule(key) {
    global Capsule := SaveChoice("Capsula", key)
    Place()
}

; The windows go along, unless they have a colour of their own.
ChooseColor(key) {
    chosen := {hologram: key, window: Look.apart ? Look.window : key, ground: Look.ground, apart: Look.apart}
    try UseLook(chosen)
    catch as err
        Log("Escolha não gravada: " err.Message)
    SettingsTakeLook()   ; the same choice, if that window is open
}

; Saves the colours and puts them to use. The windows read them when they open.
UseLook(chosen) {
    global Look := chosen
    ShowTrayIcon(), SendColor()
    SaveLook(chosen)
}

ShowTrayIcon() {
    if icon := LookIcon(Look.hologram, SysGet(49))   ; SM_CXSMICON
        TraySetIcon("HICON:*" icon)
}

; The page repaints at once, hidden or not; the window does not change. key: just to try it, without saving.
SendColor(key := Look.hologram) {
    if Ready
        ComCall(32, View, "wstr", '{"color":' HologramColor(key) "}")   ; PostWebMessageAsJson
}

ChooseSize(key) {
    global Size := SaveChoice("Tamanho", key)
    Place()
}

ChooseGlass(key) {
    global Glass := SaveChoice("Transparencia", key)
    Place()
}

; A livre só passa a valer quando a pessoa solta o holograma num lugar.
ChooseCorner(key) {
    if key = "free"
        return StartMoving()
    global Corner := SaveChoice("Posicao", key)
    Place()
}

; Também usada pela Configurar, ao salvar.
; Missing or unknown value: the first item is the default.
ReadChoice(name, items) {
    saved := ""
    try saved := IniRead(ChoiceFile, "Holograma", name, "")
    for item in items
        if item[1] = saved
            return saved
    return items[1][1]
}

SaveChoice(name, key) {
    try {
        DirCreate(DataDir)
        IniWrite(key, ChoiceFile, "Holograma", name)
    } catch as err
        Log("Escolha não gravada: " err.Message)
    return key
}

ToggleVisible(*) {
    if Broken
        return AskPerson("O holograma parou", "Para voltar com ele, clique em Sair e abra o programa de novo.", [["Fechar", ""]], {trouble: true})
    global Visible := !Visible, ShownForWork := false
    StopMoving()
    if !Ready
        return
    ComCall(4, Controller, "int", Visible)   ; put_IsVisible: hidden page stops drawing
    if Visible
        Place(), ShowWithoutFocus()
    else
        Win.Hide()
}

SendState(level := 0) {
    static lastSent := ""
    if !Ready
        return
    message := Working ? '{"state":"loading","simulate":true}'
        : '{"state":"' CurrentState '","level":' Format("{:.2f}", level) "}"
    if WorkText != ""
        message := SubStr(message, 1, -1) ',"text":"' WorkText '"}'
    if message != lastSent
        ComCall(32, View, "wstr", lastSent := message)   ; PostWebMessageAsJson
}

; ============================== CARREGANDO ==============================
; Do Win+Alt+C até a Central abrir (com a voz automática, até a chamada ligar), falhar ou ser cancelada. O auxiliar
; conta por onde anda (CentralTellHologram, no auxiliar.ahk); se ele morrer, o WatchHelper encerra.

OnMessage(0x8011, HelperTold)
HelperTold(what, phrase, *) {
    if HelperHandle
        SetTimer(ShowWork.Bind(what, phrase), -1)
}

; O auxiliar vai ler a tela, ou acabou de ler. 2: até agora o holograma estava nas capturas.
OnMessage(0x8012, HelperReads)
HelperReads(on, *) {
    global Reading
    SetTimer(StopReading, on ? -ReadMaxMs : -300)   ; the next reading usually comes at once: no blinking
    if on
        Reading := true
    return ApplyCapture()
}

StopReading() {
    global Reading := false
    SetTimer(StopReading, 0), ApplyCapture()
}

ShowWork(what, phrase) {
    static working := ""   ; the last step, to go back to after a question
    if !HelperHandle   ; it ended meanwhile
        return
    switch what {
        case 1: StartWork(working := StepPhrases.Has(phrase) ? StepPhrases[phrase] : working)
        case 2: SetWorking(false, WaitingPhrase)   ; a question on the screen: nothing is loading
        case 3: EndWork(true)
        case 4: EndWork(false)
    }
}

StartWork(text := "") {
    global ShownForWork
    StopMoving()
    if !Visible && !Broken
        ToggleVisible(), ShownForWork := true
    SetWorking(true, text)
}

EndWork(opened) {
    global ShownForWork
    StopReading()
    SetWorking(false)
    if ShownForWork && !opened && Visible && !Broken
        ToggleVisible()
    ShownForWork := false
}

SetWorking(on, text := "") {
    global Working := on, WorkText := text
    SetTimer(StopWorking, on ? -WorkMaxMs : 0)
    SendState()
}

StopWorking() {
    Log("Carregando há tempo demais, a animação parou")
    SetWorking(false)
}

; ============================== CONVERSA ==============================

Watching() => Ready && (Diag || Visible)

ScanAudio() {
    if !Watching()
        return Repoll(0)
    Meters.Scan()
    if !PollInterval && (Meters.outputs.Length || Meters.InCall || Voice.state != "idle")
        Repoll(PollCallMs)
}

PollAudio() {
    global OutPeak, MicPeak, CurrentState
    OutPeak := Meters.Peak(Meters.outputs), MicPeak := Meters.Peak(Meters.microphones)
    level := Voice.Update(A_TickCount, Meters.InCall, OutPeak, MicPeak)
    CurrentState := Voice.state
    SendState(level)
    if !Watching() || (Voice.state = "idle" && !Meters.outputs.Length && !Meters.InCall)
        Repoll(0)   ; no conversation: only ScanAudio keeps running
    else
        Repoll(Voice.Hearing || Voice.state = "speaking" || Voice.state = "listening" ? PollActiveMs
            : Meters.InCall ? PollCallMs : PollIdleMs)
}

Repoll(ms) {
    global PollInterval
    if ms != PollInterval
        SetTimer(PollAudio, PollInterval := ms)
}

ToggleDiagnostics(*) {
    global Diag, DiagText
    if Diag {
        SetTimer(ShowDiagnostics, 0)
        Diag.Destroy(), Diag := 0
        return
    }
    Diag := AppWindow("Holograma: diagnóstico", {topmost: true})
    Diag.Heading("Medidores de som", 660)
    Diag.SetFont("s10", "Consolas")
    DiagText := Diag.AddText("xm y+16 w660 r19")
    Diag.Button("xm y+16", "Fechar", ToggleDiagnostics, true).Opt("+Default")
    Diag.OnEvent("Close", ToggleDiagnostics), Diag.OnEvent("Escape", ToggleDiagnostics)
    ShowDiagnostics()
    Diag.Show()
    SetTimer(ShowDiagnostics, 150)
}

ShowDiagnostics() {
    if !Diag
        return
    names := Map()
    for s in States
        names[s[1]] := s[2]
    text := "Estado percebido: " names[Voice.state]
        . "`nEm chamada:       " (Meters.InCall ? "sim (" ClaudeProcess " está usando um microfone)" : "não")
        . "`n`nVoz do Claude " Bar(OutPeak) "  mínimo " Format("{:.3f}", OutMin)
        . "`n  saída: " DeviceList(Meters.outputs) (Meters.usingFallback ? "  [alternativa]" : "")
        . "`nSua voz       " Bar(MicPeak) "  mínimo " Format("{:.3f}", Voice.micThreshold)
        . "`n  microfone: " DeviceList(Meters.microphones)
        . "`n`nBorda: " (Smooth ? "lisa" : "recortada") (EdgeNote = "" ? "" : " (" EdgeNote ")")
        . "`nCápsula: " Layout ", " Corner "   Fora das capturas de tela: " (HiddenFromCapture() ? "sim" : "não")
        . "`nOutros programas usando microfone: " (Meters.others.Length ? Join(Meters.others) : "nenhum")
        . "`nÚltima busca: " Meters.scanMs " ms   Consulta: " (PollInterval ? "a cada " PollInterval " ms" : "parada")
        . "`nErro: " (Meters.lastError = "" ? "nenhum" : Meters.lastError)
    if text != DiagText.Value
        DiagText.Value := text
}

HiddenFromCapture() => DllCall("GetWindowDisplayAffinity", "ptr", Win.Hwnd, "uint*", &affinity := 0) && affinity = 0x11

Bar(peak) {
    filled := Round(20 * VoiceState.Scale(peak, 0.001))
    return StrReplace(Format("{:" filled "}", ""), " ", "█") StrReplace(Format("{:" 20 - filled "}", ""), " ", "·") Format(" {:.3f}", peak)
}

DeviceList(list) {
    names := []
    for item in list
        names.Push(item.device)
    return names.Length ? Join(names) : "-"
}

Join(items) {
    text := ""
    for item in items
        text .= (A_Index = 1 ? "" : ", ") item
    return text
}

; ============================== JANELA ==============================

BuildWindow() {
    global Win
    ; 0x80000 layered + 0x20 transparent: clicks go to what is behind; 0x8000000: never takes focus.
    ; -E0x20000: no static edge, which would draw a light line along the window's four sides.
    Win := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale +E0x08080020 -E0x20000", "Holograma")
    ; Windows 11 adds nothing of its own around the capsule: no rounded corners, no border
    for attribute, value in Map(33, 1, 34, 0xFFFFFFFE)
        DllCall("dwmapi\DwmSetWindowAttribute", "ptr", Win.Hwnd, "uint", attribute, "uint*", value, "uint", 4)
    PrepareOutline()
    SetAlpha(255)
    ApplyCapture()
    Win.OnEvent("Close", (*) => ExitApp())
    Place()
    for msg in [0x7E, 0x1A, 0x2E0]   ; display, work area or scale changed
        OnMessage(msg, (*) => SetTimer(Place, -400))
}

; Durante uma leitura, fora das capturas. 1: já estava certo; 2: mudou agora; 0: não deu.
ApplyCapture() {
    if !Win || VerCompare(A_OSVersion, "10.0.19041") < 0   ; an older Windows would show a black box
        return 0
    if HiddenFromCapture() = Reading
        return 1
    if DllCall("SetWindowDisplayAffinity", "ptr", Win.Hwnd, "uint", Reading ? 0x11 : 0)
        return 2
    Log("O Windows não mudou a presença do holograma nas capturas de tela (erro " A_LastError ")")
    return 0
}

; A new shape or size stays invisible until the page says it is drawn (OnPageMessage).
Place() {
    global Layout, LayoutId
    if !Visible || Broken || Moving
        return
    free := Corner = "free" && FreeSpot, chosen := MonitorGetPrimary()
    if free   ; its monitor may be gone: then the same spot of the main one, until it comes back
        loop MonitorGetCount()
            if MonitorGetName(A_Index) = FreeSpot.monitor
                chosen := A_Index
    MonitorGetWorkArea(chosen, &left, &top, &right, &bottom)
    point := (right - 1) & 0xFFFFFFFF | (bottom - 1) << 32
    monitor := DllCall("MonitorFromPoint", "int64", point, "uint", 1, "ptr")
    dpi := 96
    try DllCall("shcore\GetDpiForMonitor", "ptr", monitor, "int", 0, "uint*", &dpi, "uint*", &dpiY := 0, "hresult")
    scale := dpi / 96 * (Size = "large" ? LargeFactor : 1)
    for c in Capsules
        if c[1] = Capsule
            w := Round(c[3] * scale), h := Round(c[4] * scale)
    gap := Round(EdgeMargin * dpi / 96)
    x := free ? left + Round(FreeSpot.x * (right - left - w)) : InStr(Corner, "left") ? left + gap : right - w - gap
    y := free ? top + Round(FreeSpot.y * (bottom - top - h)) : InStr(Corner, "top") ? top + gap : bottom - h - gap
    wanted := Capsule " " w "x" h (Glass = "none" ? "" : " " Glass) (Smooth ? "" : " recortada")
    changed := Layout != wanted
    if changed && Ready
        SetAlpha(0)
    DllCall("SetWindowPos", "ptr", Win.Hwnd, "ptr", -1, "int", x - EdgePad, "int", y - EdgePad
        , "int", w + 2 * EdgePad, "int", h + 2 * EdgePad, "uint", 0x10)   ; topmost, no activation
    if changed
        CutWindow(w, h)
    if Controller {
        SetBounds(w + 2 * EdgePad, h + 2 * EdgePad)
        ComCall(23, Controller)   ; NotifyParentWindowPositionChanged
    }
    if changed && Ready {
        Layout := wanted
        ComCall(32, View, "wstr", '{"capsule":"' Capsule '","width":' w ',"height":' h ',"pad":' EdgePad ',"glass":"' Glass '","smooth":' (Smooth ? "true" : "false") ',"id":' (++LayoutId) "}")
        SetTimer(Reveal, -1000)   ; if the answer never comes, show it anyway
    }
    Log("Janela: " wanted ", " w "x" h " px em " x "," y ", escala " Round(dpi / 96 * 100) "%, área " left "," top "," right "," bottom)
}

; ============================== MOUSE ==============================
; O gancho do Windows só entrega ao programa o clique dado em cima do desenho; os outros seguem.

ListenToMouse() {
    HotIf((*) => OverCapsule())
    Hotkey("RButton", (*) => (KeyWait("RButton", "T2"), OpenMenu()))
    HotIf(HoldsLeft)
    Hotkey("LButton", DragCapsule)
    HotIf((*) => HoldsLeft("?"))
    Hotkey("LButton Up", (*) => DragEnded())
    HotIf((*) => Moving)
    for key, step in Map("Left", [-10, 0], "Right", [10, 0], "Up", [0, -10], "Down", [0, 10])
        Hotkey(key, ((x, y, *) => MoveCapsule(Moving.x += x, Moving.y += y)).Bind(step*))
    Hotkey("Enter", (*) => DropCapsule()), Hotkey("Escape", (*) => StopMoving())
    HotIf()
}

; O mouse está sobre o desenho da cápsula, sem outra janela por cima?
OverCapsule() {
    if !Visible || !Ready
        return false
    DllCall("GetCursorPos", "ptr", point := Buffer(8)), x := NumGet(point, 0, "int"), y := NumGet(point, 4, "int")
    DllCall("GetWindowRect", "ptr", Win.Hwnd, "ptr", box := Buffer(16))
    left := NumGet(box, 0, "int") + EdgePad, top := NumGet(box, 4, "int") + EdgePad
    if !InsideCapsule(x - left, y - top, NumGet(box, 8, "int") - EdgePad - left, NumGet(box, 12, "int") - EdgePad - top)
        return false
    ; The capsule lets the click through, so this is the window that would get it: is it above the capsule?
    under := DllCall("WindowFromPoint", "int64", x & 0xFFFFFFFF | y << 32, "ptr"), under := under && DllCall("GetAncestor", "ptr", under, "uint", 2, "ptr")
    above := Win.Hwnd
    while under && A_Index < 1000 && above := DllCall("GetWindow", "ptr", above, "uint", 3, "ptr")   ; GW_HWNDPREV
        if above = under
            return false
    return true
}

; Vale para as duas: a escotilha é uma pílula tão larga quanto alta. x, y: a partir do canto dela.
InsideCapsule(x, y, w, h) => (x - Max(h / 2, Min(x, w - h / 2))) ** 2 + (y - h / 2) ** 2 <= (h / 2) ** 2

; Na posição livre, o esquerdo sobre o desenho é do holograma. "?": o último aperto foi dele?
HoldsLeft(asked, *) {
    static held := false
    return asked = "?" ? held : held := (Moving || Corner = "free") && OverCapsule()
}

; Escolher a posição livre no menu: até soltar, as setas também movem o holograma.
StartMoving() {
    global Moving
    StopMoving()
    if !Visible
        ToggleVisible()
    if Broken || !Ready
        return
    WinGetPos(&x, &y, , , Win), Moving := {x: x, y: y, hint: 0}
    hint := AppWindow("", {topmost: true, passive: true}), hint.MarginX := 22, hint.MarginY := 10
    hint.AddText(, "Arraste o holograma para onde quiser. As setas também movem; Enter confirma e Esc cancela.")
    WinSetTransparent(255, hint)   ; a layered window, so the click goes through
    hint.Show("NoActivate Hide"), WinGetPos(, , &wide, &high, hint)
    MonitorGetWorkArea(MonitorAt(x, y), &left, &top, &right, &bottom)
    above := y > (top + bottom) / 2   ; on the side with more room
    hint.Show("NoActivate x" Max(left + 24, Min(x, right - wide - 24)) " y" (above ? y - high - AppWindow.Px(28) : y + AppWindow.Px(160)))
    Moving.hint := hint
    SetTimer(StopMoving, -60000)
}

; Volta ao lugar de antes.
StopMoving() {
    global Moving
    if !Moving
        return
    hint := Moving.hint, Moving := 0, SetTimer(StopMoving, 0)
    if hint
        hint.Destroy()
    Place()
}

MoveCapsule(x, y) {
    DllCall("SetWindowPos", "ptr", Win.Hwnd, "ptr", 0, "int", x, "int", y, "int", 0, "int", 0, "uint", 0x15)
    if Controller
        ComCall(23, Controller)   ; NotifyParentWindowPositionChanged
}

; Um clique feito por outro programa, como os de acesso remoto, não conta como botão apertado na mão.
DragEnded(ended := true) {
    static done := true
    return ended = "?" ? done : done := ended
}

; Na posição livre, o clique que não vira arrasto é devolvido ao que está atrás.
DragCapsule(*) {
    global Moving
    DragEnded(false), byHand := GetKeyState("LButton", "P"), guided := !!Moving, moved := false, start := A_TickCount
    DllCall("GetCursorPos", "ptr", from := Buffer(8)), WinGetPos(&x, &y, , , Win)
    while !DragEnded("?") && (byHand ? GetKeyState("LButton", "P") : A_TickCount - start < 60000) {
        DllCall("GetCursorPos", "ptr", now := Buffer(8))
        dx := NumGet(now, 0, "int") - NumGet(from, 0, "int"), dy := NumGet(now, 4, "int") - NumGet(from, 4, "int")
        if !moved && Abs(dx) + Abs(dy) > AppWindow.Px(4) {
            moved := true
            if !guided
                Moving := {x: x, y: y, hint: 0}
        }
        if (guided || moved) && !Moving   ; given up: Esc, the menu or the shortcut
            return
        if moved
            MoveCapsule(Moving.x := x + dx, Moving.y := y + dy)
        Sleep(10)
    }
    if moved
        DropCapsule()
    else if !guided
        SendEvent("{Click}")
}

; Fica onde está, ou no ponto visível mais perto.
DropCapsule() {
    global FreeSpot, Corner
    WinGetPos(&x, &y, &w, &h, Win), monitor := MonitorAt(x + w // 2, y + h // 2)
    MonitorGetWorkArea(monitor, &left, &top, &right, &bottom)
    FreeSpot := SpotIn(x + EdgePad, y + EdgePad, w - 2 * EdgePad, h - 2 * EdgePad, left, top, right, bottom), FreeSpot.monitor := MonitorGetName(monitor)
    SaveChoice("Livre", FreeSpot.monitor "|" FreeSpot.x "|" FreeSpot.y)
    Corner := SaveChoice("Posicao", "free")
    StopMoving(), Place()
}

; O lugar como parte do espaço livre, de 0 a 1: serve para qualquer resolução, escala e tamanho.
SpotIn(x, y, w, h, left, top, right, bottom) {
    Share(at, room) => room > 0 ? Round(Max(0, Min(1, at / room)), 5) : 0
    return {x: Share(x - left, right - left - w), y: Share(y - top, bottom - top - h)}
}

ReadSpot() {
    saved := ""
    try saved := IniRead(ChoiceFile, "Holograma", "Livre", "")
    if RegExMatch(saved, "^([^|]+)\|([01](?:\.\d+)?)\|([01](?:\.\d+)?)$", &part)
        return {monitor: part[1], x: Min(1, Number(part[2])), y: Min(1, Number(part[3]))}
    return 0
}

; O monitor do ponto, ou o mais perto dele.
MonitorAt(x, y) {
    nearest := MonitorGetPrimary(), distance := ""
    loop MonitorGetCount() {
        MonitorGet(A_Index, &left, &top, &right, &bottom)
        away := (x - Max(left, Min(x, right - 1))) ** 2 + (y - Max(top, Min(y, bottom - 1))) ** 2
        if distance = "" || away < distance
            nearest := A_Index, distance := away
    }
    return nearest
}

; Reserve mode only: whole pixels, so curves show steps. The page paints the rim's colour past the outline, and the
; cut follows the outline from outside: the rim stays complete. Windows leaves out the last row and column of
; round regions, hence the + 1.
CutWindow(w, h) {
    if Smooth
        return WinSetRegion(, Win)
    p := EdgePad
    WinSetRegion(p "-" p " W" w + 1 " H" h + 1 (Capsule = "pill" ? " R" h "-" h : " E"), Win)
}

; Smooth: every pixel of the window counts with its own transparency. Three layers have to be empty for that: the
; page, WebView2's background and the window, whose black is transparent once DWM honours its alpha (empty blur
; region, the way the tao library does it).
PrepareOutline() {
    global Smooth, EdgeNote
    if Controller {
        controller2 := ComObjQuery(Controller, "{C979903E-D4CA-4228-92EB-47EE3FA96EAB}")
        try ComCall(27, controller2, "uint", Smooth ? 0 : 0x1D110AFF)   ; put_DefaultBackgroundColor, bytes A R G B
        catch as err {
            if Smooth {
                Smooth := false, EdgeNote := "este WebView2 não aceita fundo transparente"
                Log("Borda recortada: " EdgeNote " (" err.Message ")")
            }
        }
    }
    region := DllCall("CreateRectRgn", "int", 0, "int", 0, "int", -1, "int", -1, "ptr")
    blur := Buffer(24, 0)                              ; DWM_BLURBEHIND: enable + region
    NumPut("uint", 3, "int", Smooth, "ptr", region, blur)
    result := DllCall("dwmapi\DwmEnableBlurBehindWindow", "ptr", Win.Hwnd, "ptr", blur, "uint")
    DllCall("DeleteObject", "ptr", region)
    if Smooth && result {
        Smooth := false, EdgeNote := "o Windows recusou a transparência"
        Log("Borda recortada: " EdgeNote Format(" (0x{:08X})", result))
        return PrepareOutline()
    }
    Win.BackColor := Smooth ? "000000" : "0A111D"
}

SetOutline(on, note) {
    global Smooth := on, EdgeNote := note, OutlineSeen := 0
    Log("Borda " (on ? "lisa" : "recortada") ": " note)
    PrepareOutline()
    Place()
}

; Looks at the screen once to see if transparency really works. The usual failure is a solid black or white
; rectangle around the capsule: then goes back to the cut window until the next start.
; First look: without the hologram (excluded from capture). Second: with it, for an instant.
CheckOutline() {
    global EdgeNote, OutlineSeen
    static failures := 0
    if !Smooth || !Visible || !Ready || OutlineSeen
        return
    if Working || Moving   ; the look below lets captures see the capsule for an instant, and the helper may be reading the screen
        return SetTimer(CheckOutline, -3000)
    if VerCompare(A_OSVersion, "10.0.19041") < 0
        return EdgeNote := "sem conferência neste Windows"
    if !DllCall("SetWindowDisplayAffinity", "ptr", Win.Hwnd, "uint", 0x11)
        return EdgeNote := "não deu para conferir"
    behind := LookAtWindow()
    DllCall("SetWindowDisplayAffinity", "ptr", Win.Hwnd, "uint", 0)
    shown := LookAtWindow()
    ApplyCapture()
    switch JudgeOutline(behind, shown) {
        case "ok":
            OutlineSeen := 1, failures := 0, EdgeNote := "conferida"
            Log("Borda lisa conferida na tela")
        case "solid":
            if ++failures >= 2 {
                failures := 0
                return SetOutline(false, "apareceu um retângulo em volta, voltei ao recorte")
            }
            SetTimer(CheckOutline, -500)
        default:
            EdgeNote := "ainda não conferida"
            SetTimer(CheckOutline, -30000)
    }
}

; Colours of the screen at the four window corners (always outside the capsule) and at its centre.
LookAtWindow() {
    loop 3
        DllCall("dwmapi\DwmFlush")
    WinGetPos(&x, &y, &w, &h, Win)
    screen := DllCall("GetDC", "ptr", 0, "ptr"), memory := DllCall("CreateCompatibleDC", "ptr", screen, "ptr")
    bitmap := DllCall("CreateCompatibleBitmap", "ptr", screen, "int", w, "int", h, "ptr")
    old := DllCall("SelectObject", "ptr", memory, "ptr", bitmap, "ptr")
    DllCall("BitBlt", "ptr", memory, "int", 0, "int", 0, "int", w, "int", h, "ptr", screen, "int", x, "int", y, "uint", 0x40CC0020)
    colors := []
    for p in [[1, 1], [w - 2, 1], [1, h - 2], [w - 2, h - 2], [w // 2, h // 2]]
        colors.Push(DllCall("GetPixel", "ptr", memory, "int", p[1], "int", p[2], "uint"))
    DllCall("SelectObject", "ptr", memory, "ptr", old), DllCall("DeleteObject", "ptr", bitmap)
    DllCall("DeleteDC", "ptr", memory), DllCall("ReleaseDC", "ptr", 0, "ptr", screen)
    return colors
}

; "ok", "solid" (rectangle) or "" (cannot tell: the capture does not show the capsule, or behind it is that same colour)
JudgeOutline(behind, shown) {
    if behind[5] = shown[5]
        return ""
    solid := shown[1] = 0 || shown[1] = 0xFFFFFF || shown[1] = 0x1D110A
    same := true
    loop 4 {
        solid := solid && shown[A_Index] = shown[1]
        same := same && behind[A_Index] = shown[A_Index]
    }
    return !solid ? "ok" : same ? "" : "solid"
}

SetAlpha(alpha) {
    DllCall("SetLayeredWindowAttributes", "ptr", Win.Hwnd, "uint", 0, "uchar", alpha, "uint", 2)
}

Reveal() {
    SetTimer(Reveal, 0)
    SetAlpha(255)
    SetTimer(CheckOutline, -1000)
}

; Gui.Show would resize the window to its (empty) contents on the first call.
ShowWithoutFocus() {
    DllCall("ShowWindow", "ptr", Win.Hwnd, "int", 8)   ; SW_SHOWNA
}

SetBounds(w, h) {
    rect := Buffer(16, 0)
    NumPut("int", w, "int", h, rect, 8)
    ComCall(6, Controller, "ptr", rect)   ; put_Bounds (x64 passes the struct by address)
}

; ============================== WEBVIEW2 ==============================
; Method numbers are the positions in the interfaces of Microsoft's WebView2.h (SDK 1.0.4443.33).

StartWebView() {
    if !DllCall("LoadLibrary", "str", LoaderFile, "ptr") {
        code := A_LastError
        Fail("O Windows não deixou abrir o WebView2Loader.dll (erro " code ")."
            . (code = 4551 ? "`nO bloqueio veio do Controle Inteligente de Aplicativos." : ""))
    }
    DirCreate(DataDir)
    result := DllCall(LoaderFile "\CreateCoreWebView2EnvironmentWithOptions", "ptr", 0, "str", DataDir, "ptr", 0
        , "ptr", NewHandler("{4E8A3389-C9D8-4BD2-B6B5-124FEE6CC14D}", OnEnvironment), "uint")
    CheckResult(result, "iniciar o WebView2")
}

OnEnvironment(result, environment) {
    global Env
    if Broken
        return
    CheckResult(result, "iniciar o WebView2")
    ObjAddRef(environment), Env := environment
    Log("WebView2 iniciado")
    ComCall(3, Env, "ptr", Win.Hwnd   ; CreateCoreWebView2Controller
        , "ptr", NewHandler("{6C4819F3-C9B7-4260-8127-C9F5BDE7F68C}", OnController))
}

OnController(result, newController) {
    global Controller, View
    if Broken
        return
    CheckResult(result, "criar a janela do WebView2")
    ObjAddRef(newController), Controller := newController

    PrepareOutline()                                   ; before the first frame, so the page never flashes white
    ComCall(25, Controller, "ptr*", &View := 0)        ; get_CoreWebView2
    ComCall(3, View, "ptr*", &settings := 0)           ; get_Settings
    for index in [8, 10, 12, 14, 16, 18]               ; dialogs, status bar, devtools, menu, host objects, zoom
        ComCall(index, settings, "int", 0)
    ObjRelease(settings)

    ComCall(15, View, "ptr", NewHandler("{D33A35BF-1C49-4F98-93AB-006E0533FE1C}", OnPageLoaded), "int64*", 0)
    ComCall(25, View, "ptr", NewHandler("{79E0AEA4-990B-42D9-AA1D-0FCC2E5BC7F1}", OnProcessFailed), "int64*", 0)
    ComCall(34, View, "ptr", NewHandler("{57213F19-00E6-49FA-8E07-898EA01ECBD2}", OnPageMessage), "int64*", 0)
    Place()
    ComCall(4, Controller, "int", 1)                   ; put_IsVisible
    ComCall(5, View, "wstr", FileUrl(PageFile))        ; Navigate
}

OnPageLoaded(sender, args) {
    global Ready
    if Broken
        return
    ComCall(3, args, "int*", &success := 0)            ; get_IsSuccess
    if !success {
        ComCall(4, args, "int*", &status := 0)         ; get_WebErrorStatus
        Fail("O desenho não abriu (erro " status " do WebView2).")
    }
    Ready := true
    Log("Desenho aberto")
    SendColor()
    ComCall(4, Controller, "int", Visible)
    if Visible
        Place(), ShowWithoutFocus()
    SendState()
}

; The page answers with the id of the layout it has just put on screen.
OnPageMessage(sender, args) {
    ComCall(5, args, "ptr*", &p := 0)                  ; TryGetWebMessageAsString
    text := StrGet(p)
    DllCall("ole32\CoTaskMemFree", "ptr", p)
    if text = String(LayoutId)
        Reveal()
}

OnProcessFailed(sender, args) {
    if Closing || Broken
        return
    ComCall(3, args, "int*", &kind := 0)               ; get_ProcessFailedKind
    Log("Processo do WebView2 parou, tipo " kind)
    if kind <= 1   ; browser or page process; the others recover by themselves
        SetTimer(() => Fail("O desenho parou de funcionar. Para voltar com ele, clique em Sair e abra o programa de novo."), -1)
}

CheckStarted() {
    if !Ready && !Broken
        Fail("O desenho não abriu em 30 segundos.")
}

FileUrl(path) {
    size := 2084, url := Buffer(size * 2)
    DllCall("shlwapi\UrlCreateFromPathW", "str", path, "ptr", url, "uint*", &size, "uint", 0, "hresult")
    return StrGet(url)
}

; Minimal COM object with one method, Invoke(a, b), that WebView2 calls when something is done.
NewHandler(iid, method) {
    handler := Buffer(A_PtrSize * 5)
    NumPut("ptr", handler.Ptr + A_PtrSize
        , "ptr", CallbackCreate(QueryInterface, , 3)
        , "ptr", CallbackCreate((*) => 1, , 1)         ; AddRef
        , "ptr", CallbackCreate((*) => 1, , 1)         ; Release
        , "ptr", CallbackCreate(Invoke, , 3), handler)
    Handlers.Push(handler)
    return handler.Ptr

    QueryInterface(this, riid, result) {
        text := Buffer(78)
        DllCall("ole32\StringFromGUID2", "ptr", riid, "ptr", text, "int", 39)
        known := StrGet(text) = iid || StrGet(text) = "{00000000-0000-0000-C000-000000000046}"
        NumPut("ptr", known ? this : 0, result)
        return known ? 0 : 0x80004002
    }
    Invoke(this, a, b) {
        method(a, b)
        return 0
    }
}

; ============================== AVISOS ==============================

CheckResult(result, action) {
    result &= 0xFFFFFFFF
    if !result
        return
    code := Format("0x{:08X}", result)
    if result = 0x80070002
        Fail("Falta o componente Microsoft Edge WebView2 Runtime neste computador.`nEle é gratuito, da Microsoft: procure por `"WebView2 Runtime`" no site da Microsoft e instale.")
    Fail("Não consegui " action " (erro " code ").")
}

Log(text) {
    try FileAppend(FormatTime(, "yyyy-MM-dd HH:mm:ss") "  " text "`n", LogFile, "UTF-8")
}

; The drawing cannot go on: hides it and ends this thread. Tray, shortcut and settings keep working.
Fail(text) {
    global Broken := true, Ready := false, Controller := 0, View := 0, Visible := false
    Log("ERRO: " StrReplace(text, "`n", " "))
    SetTimer(ScanAudio, 0), Repoll(0)
    if Win
        Win.Hide()
    TellTrouble("O holograma não vai aparecer", "O resto do programa continua funcionando.`n`n" text "`n`nDetalhes em:`n" LogFile)
    Exit()
}

; Nothing works without this: says so and closes.
Stop(text) {
    Log("ERRO: " StrReplace(text, "`n", " "))
    if Win
        Win.Hide()
    TellTrouble("O " ProductName " precisa fechar", text "`n`nDetalhes em:`n" LogFile)
    ExitApp(1)
}

LogUnexpected(err, mode) {
    Stop("Erro inesperado: " err.Message " (linha " err.Line ")" (err.Extra = "" ? "" : ": " err.Extra))
}

Cleanup(*) {
    global Closing := true
    if Controller
        try ComCall(24, Controller)   ; Close
}
