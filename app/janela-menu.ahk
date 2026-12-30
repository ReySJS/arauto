#Requires AutoHotkey v2.0 64-bit

; janela-menu: o menu do programa. Item: {text, run, hint?, on?, swatch?, items?}; "" é uma linha.

#Include "janela-visual.ahk"

class MenuWindow extends AppWindow {
    static Chain := []          ; the open ones, from the menu to its last submenu
    static Before := 0          ; the window in use before the menu
    static Seen := false        ; the menu got to be the window in use
    static Waiting := 0         ; what the mouse, by resting on an item, is about to do
    static LastPoint := ""

    ; x, y: um ponto da tela. O menu abre para o lado em que couber.
    static Popup(items, x, y) {
        static ready := false
        MenuWindow.Dismiss()
        if !ready {
            ready := true
            for message, action in Map(0x200, "Move", 0x201, "Swallow", 0x202, "Release", 0x204, "Swallow", 0x205, "Release", 0x100, "Key", 0x104, "Key")
                OnMessage(message, ObjBindMethod(MenuWindow, "On" action), 5)
        }
        MenuWindow.Before := DllCall("GetForegroundWindow", "ptr"), MenuWindow.Seen := false
        DllCall("GetCursorPos", "int64*", &point := 0), MenuWindow.LastPoint := point
        menu := MenuWindow(items, x, y, 0), menu.Put(x, x, y)
        menu.Appear(), menu.Activate()
        SetTimer(MenuWindow.Watching, 40)
        return menu
    }

    static Dismiss() {
        MenuWindow.Wait(0), SetTimer(MenuWindow.Watching, 0)
        if MenuWindow.Holds(DllCall("GetForegroundWindow", "ptr")) && MenuWindow.Before
            DllCall("SetForegroundWindow", "ptr", MenuWindow.Before)
        MenuWindow.Trim(0)
    }

    static Trim(keep) {
        while MenuWindow.Chain.Length > keep
            MenuWindow.Chain.Pop().Destroy()
    }

    ; O menu de uma janela ou de um controle dela.
    static Holds(hwnd) {
        root := hwnd ? DllCall("GetAncestor", "ptr", hwnd, "uint", 2, "ptr") : 0
        for menu in MenuWindow.Chain
            if menu.Hwnd = root
                return menu
        return 0
    }

    static Watching := ObjBindMethod(MenuWindow, "Watch")
    static Watch() {
        if !MenuWindow.Chain.Length
            return SetTimer(MenuWindow.Watching, 0)
        if MenuWindow.Holds(active := DllCall("GetForegroundWindow", "ptr"))
            MenuWindow.Seen := true
        else if MenuWindow.Seen && active   ; 0: Windows is changing from one to another
            return MenuWindow.Dismiss()
        for button in [1, 2, 4]
            if DllCall("GetAsyncKeyState", "int", button, "short") & 0x8000 {
                DllCall("GetCursorPos", "ptr", point := Buffer(8))
                for menu in MenuWindow.Chain
                    if menu.Contains(NumGet(point, 0, "int"), NumGet(point, 4, "int"))
                        return
                return MenuWindow.Dismiss()
            }
    }

    static Wait(action) {
        if MenuWindow.Waiting
            SetTimer(MenuWindow.Waiting, 0)
        if MenuWindow.Waiting := action
            SetTimer(action, -220)
    }

    __New(items, x, y, parent) {
        super.__New("Menu do " ProductName, {topmost: true, menu: true, owner: parent})
        this.items := items, this.parent := parent, this.hot := 0, this.byKey := false, this.controls := [], this.index := Map()
        if this.plain
            this.colors := MenuWindow.SystemColors(), this.BackColor := this.Hex("back")
        this.area := MenuWindow.AreaAt(x, y), this.scale := this.area.scale, u := n => Round(n * this.scale)
        this.face := DllCall("CreateFont", "int", -u(13.33), "int", 0, "int", 0, "int", 0, "int", 400, "uint", 0, "uint", 0, "uint", 0, "uint", 1, "uint", 0, "uint", 0, "uint", 5, "uint", 0, "str", "Segoe UI", "ptr")
        rows := 0, lines := 0, wide := 0
        for item in items
            if IsObject(item)
                rows++, wide := Max(wide, this.TextWidth(item.text) + (item.HasOwnProp("hint") ? this.TextWidth(item.hint) + u(24) : item.HasOwnProp("items") ? u(24) : 0))
            else
                lines++
        wide := Max(u(168), wide + u(34 + 16)), this.edge := this.plain ? u(4) : u(1), gap := u(11)
        ; On a small screen the lines get tighter, and everything still fits
        high := Min(u(32), (this.area.bottom - this.area.top - lines * gap - 2 * this.edge - 2 * this.Around()) // rows)
        y := this.edge, this.rules := []
        for i, item in items {
            if !IsObject(item) {
                this.rules.Push(y + gap // 2), y += gap
                continue
            }
            said := item.text (item.HasOwnProp("hint") ? ", " item.hint : item.HasOwnProp("items") ? ", submenu" : "")
            place := "x" this.edge " y" y " w" wide " h" high
            control := item.HasOwnProp("on") ? this.AddCheckbox(place (item.on ? " Checked" : ""), said) : this.AddButton(place, said)
            this.controls.Push(control), this.index[control.Hwnd] := this.controls.Length, control.item := item, control.top := y
            AppWindow.TakePaint(control, ObjBindMethod(this, "PaintItem", control)), y += high
        }
        this.w := wide + 2 * this.edge, this.h := y + this.edge
    }

    ; O que a borda ocupa em volta da janela.
    Around() => this.plain ? 1 : AppWindow.Px(AppWindow.Rim)

    ; Abre à direita de right ou, sem espaço, à esquerda de left. Sempre inteiro na área de trabalho.
    Put(right, left, y) {
        around := this.Around(), w := this.w + 2 * around, h := this.h + 2 * around, area := this.area
        x := right + w <= area.right ? right : left - w
        if !this.parent && y + h > area.bottom
            y -= h
        this.x := Max(area.left, Min(x, area.right - w)) + around, this.y := Max(area.top, Min(y, area.bottom - h)) + around
    }

    Appear() {
        MenuWindow.Chain.Push(this)
        this.Show("NoActivate x" this.x " y" this.y " w" this.w " h" this.h)
        DllCall("SetWindowPos", "ptr", this.Hwnd, "ptr", -1, "int", 0, "int", 0, "int", 0, "int", 0, "uint", 0x13)   ; on top, not in use yet
        if this.behind
            this.Follow()
    }

    Activate() {
        if WinExist(this.Hwnd)
            WinActivate(this.Hwnd)
    }

    Contains(x, y) {
        box := Buffer(16), DllCall("GetWindowRect", "ptr", this.Hwnd, "ptr", box), more := this.Around()
        return x >= NumGet(box, 0, "int") - more && y >= NumGet(box, 4, "int") - more && x < NumGet(box, 8, "int") + more && y < NumGet(box, 12, "int") + more
    }

    Light(i, byKey := false) {
        was := this.hot, this.hot := i, this.byKey := byKey
        for one in [was, i]
            if one
                DllCall("InvalidateRect", "ptr", this.controls[one].Hwnd, "ptr", 0, "int", 0)
        if i && WinActive(this.Hwnd)
            this.controls[i].Focus()
    }

    Level() {
        for i, menu in MenuWindow.Chain
            if menu = this
                return i
        return 0
    }

    ; byKey: o teclado passa para o submenu.
    OpenSub(i, byKey := false) {
        if !(level := this.Level())
            return
        control := this.controls[i], next := MenuWindow.Chain.Length > level ? MenuWindow.Chain[level + 1] : 0
        if !next || next.from != i {
            MenuWindow.Trim(level)
            next := MenuWindow(control.item.items, this.x, this.y, this), next.from := i
            next.Put(this.x + this.w - this.edge, this.x + this.edge, this.y + control.top - next.edge - next.Around()), next.Appear()
        }
        if byKey
            next.Activate(), next.Light(1, true)
    }

    CloseSubs() {
        if !(level := this.Level()) || MenuWindow.Chain.Length = level
            return
        if (active := MenuWindow.Holds(DllCall("GetForegroundWindow", "ptr"))) && active != this
            this.Activate()
        MenuWindow.Trim(level)
    }

    Choose(i, byKey := false) {
        item := this.controls[i].item
        if item.HasOwnProp("items")
            return this.OpenSub(i, byKey)
        MenuWindow.Dismiss()
        run := item.run, SetTimer(() => run(), -1)
    }

    Destroy() {
        super.Destroy()
        if this.face
            DllCall("DeleteObject", "ptr", this.face), this.face := 0
    }

    ; ---------- mouse e teclado ----------

    static OnSwallow(wParam, lParam, message, hwnd) {
        if MenuWindow.Holds(hwnd)
            return 0
    }

    static OnRelease(wParam, lParam, message, hwnd) {
        if !menu := MenuWindow.Holds(hwnd)
            return
        if i := menu.index.Get(hwnd, 0)
            MenuWindow.Wait(0), menu.Light(i), menu.Choose(i)
        return 0
    }

    static OnMove(wParam, lParam, message, hwnd) {
        if !menu := MenuWindow.Holds(hwnd)
            return
        DllCall("GetCursorPos", "int64*", &point := 0)   ; a menu that opens under a still mouse also gets this message
        if point = MenuWindow.LastPoint
            return
        MenuWindow.LastPoint := point, i := menu.index.Get(hwnd, 0)
        if !i || i = menu.hot && !menu.byKey
            return
        menu.Light(i)
        if menu.parent && menu.parent.hot != menu.from
            menu.parent.Light(menu.from)
        MenuWindow.Wait(menu.controls[i].item.HasOwnProp("items") ? () => menu.OpenSub(i) : () => menu.CloseSubs())
    }

    static OnKey(key, lParam, message, hwnd) {
        if !menu := MenuWindow.Holds(hwnd)
            return
        MenuWindow.Wait(0), last := menu.controls.Length, i := menu.hot, sub := i && menu.controls[i].item.HasOwnProp("items")
        switch key {
            case 0x26: menu.CloseSubs(), menu.Light(i > 1 ? i - 1 : last, true)   ; up
            case 0x28, 0x09: menu.CloseSubs(), menu.Light(i && i < last ? i + 1 : 1, true)   ; down, Tab
            case 0x24: menu.CloseSubs(), menu.Light(1, true)
            case 0x23: menu.CloseSubs(), menu.Light(last, true)
            case 0x27: (sub && menu.OpenSub(i, true))
            case 0x0D, 0x20: (i && menu.Choose(i, true))
            case 0x25: (menu.parent && menu.Back())
            case 0x1B: (menu.parent ? menu.Back() : MenuWindow.Dismiss())
            case 0x12, 0x79: MenuWindow.Dismiss()   ; Alt, F10
            default:
                loop key >= 0x41 && key <= 0x5A ? last : 0 {   ; the next one that starts with this letter
                    next := Mod(i + A_Index - 1, last) + 1
                    if SubStr(menu.controls[next].item.text, 1, 1) = Chr(key) {
                        menu.CloseSubs(), menu.Light(next, true)
                        break
                    }
                }
        }
        return 0
    }

    Back() {
        parent := this.parent, from := this.from
        parent.CloseSubs(), parent.Light(from, true)
    }

    ; ---------- desenho ----------

    PaintItem(control, hdc, box) {
        item := control.item, colors := this.colors, k := this.scale, hot := this.hot && this.controls[this.hot] = control
        x := 0, w := NumGet(box, 8, "int"), h := NumGet(box, 12, "int"), solid := 0xFF000000
        ink := hot && this.plain ? colors.hotText : colors.text, mark := hot && this.plain ? ink : colors.focus
        AppWindow.Fill(hdc, box, colors.back)
        AppWindow.Paint(hdc, Draw)
        this.Text(hdc, item.text, 34 * k, w, h, ink, 0x824)
        if item.HasOwnProp("hint")
            this.Text(hdc, item.hint, 0, w - 16 * k, h, hot && this.plain ? ink : MixColors(colors.text, colors.back, 0.3), 0x826)

        Draw(graphics) {
            if hot
                AppWindow.Round(graphics, [0, 0, w, h], 7 * k, solid | colors.softHot, this.byKey ? solid | colors.focus : 0, 1.5 * k)
            y := h / 2
            if item.HasOwnProp("swatch")
                AppWindow.Round(graphics, [10 * k, y - 8 * k, 16 * k, 16 * k], 8 * k, solid | item.swatch, solid | colors.field, k)
            if item.HasOwnProp("on") && item.on
                AppWindow.Lines(graphics, [[13 * k, y + 0.5 * k], [16.5 * k, y + 4 * k], [23 * k, y - 3.5 * k]]
                    , solid | (item.HasOwnProp("swatch") ? ReadsWhite(item.swatch) ? 0xFFFFFF : 0x1E1919 : mark), 2 * k)
            if item.HasOwnProp("items")
                AppWindow.Lines(graphics, [[w - 18 * k, y - 4 * k], [w - 14 * k, y], [w - 18 * k, y + 4 * k]], solid | ink, 1.6 * k)
        }
    }

    Text(hdc, text, left, right, h, color, format) {
        place := Buffer(16), NumPut("int", Round(left), "int", 0, "int", Round(right), "int", h, place)
        old := DllCall("SelectObject", "ptr", hdc, "ptr", this.face, "ptr")
        DllCall("SetBkMode", "ptr", hdc, "int", 1), DllCall("SetTextColor", "ptr", hdc, "uint", AppWindow.Bgr(color))
        DllCall("DrawText", "ptr", hdc, "str", text, "int", -1, "ptr", place, "uint", format)
        DllCall("SelectObject", "ptr", hdc, "ptr", old)
    }

    TextWidth(text) {
        hdc := DllCall("GetDC", "ptr", 0, "ptr"), old := DllCall("SelectObject", "ptr", hdc, "ptr", this.face, "ptr"), size := Buffer(8, 0)
        DllCall("GetTextExtentPoint32", "ptr", hdc, "str", text, "int", StrLen(text), "ptr", size)
        DllCall("SelectObject", "ptr", hdc, "ptr", old), DllCall("ReleaseDC", "ptr", 0, "ptr", hdc)
        return NumGet(size, 0, "int")
    }

    ; A área de trabalho e a escala do monitor em que o ponto está.
    static AreaAt(x, y) {
        monitor := DllCall("MonitorFromPoint", "int64", x & 0xFFFFFFFF | y << 32, "uint", 2, "ptr"), info := Buffer(40, 0), NumPut("uint", 40, info)
        DllCall("GetMonitorInfo", "ptr", monitor, "ptr", info), dpi := A_ScreenDPI
        try DllCall("shcore\GetDpiForMonitor", "ptr", monitor, "int", 0, "uint*", &dpi, "uint*", &same := 0, "hresult")
        return {left: NumGet(info, 20, "int"), top: NumGet(info, 24, "int"), right: NumGet(info, 28, "int"), bottom: NumGet(info, 32, "int"), scale: dpi / 96}
    }

    ; No alto contraste, as cores que o Windows usa nos menus.
    static SystemColors() {
        Color(i) => AppWindow.Bgr(DllCall("GetSysColor", "int", i, "uint"))
        return {back: Color(4), text: Color(7), softHot: Color(13), hotText: Color(14), focus: Color(7), rim: Color(7), field: Color(7), dark: false}
    }
}
