#Requires AutoHotkey v2.0 64-bit

; janela-visual: a aparência de todas as janelas do programa, num lugar só: cantos redondos, botões, caixas de marcar e
; campos, nas cores escolhidas pela pessoa (cores.ahk). Os controles são os comuns do Windows, só pintados: teclado e leitor
; de tela os tratam como tais.
; As caixas de marcar, as bolas e as listas são pintadas aqui do começo ao fim (TakePaint), sem contar com o tema: o AutoHotkey
; tira o tema de uma caixa de marcar com cor de texto, e sem tema o Windows não oferece a pintura a ninguém (NM_CUSTOMDRAW).
; Com o alto contraste do Windows ligado nada é pintado, e ficam as cores e os controles do sistema.
; A janela em si é um retângulo sem barra de título. Os cantos redondos, a borda e a sombra são de outra janela, logo atrás e
; um pouco maior, com transparência em cada ponto: por isso são lisos também no Windows 10, que não arredonda janelas.

#Include "cores.ahk"

class AppWindow extends Gui {
    static Open := Map()   ; by window handle
    static Rim := 5, Shadow := 14, Radius := 14   ; at 100% scale; the square corners of the window stay inside the round ones
    static Token := 0
    static Procedure := 0, Painters := Map()   ; control handle => what paints it
    static Under := 0   ; the painted control under the mouse

    ; settings: owner, topmost, passive (sem clique nem foco), menu (fixa)
    __New(title, settings := {}) {
        this.plain := AppWindow.HighContrast(), this.marks := [], this.fields := [], this.onSoft := Map(), this.behind := 0
        look := SavedLook(), this.colors := WindowColors(look.window, look.ground), this.iconColor := look.hologram
        this.passive := settings.HasOwnProp("passive"), this.hidden := false, this.menu := settings.HasOwnProp("menu")
        super.__New("-Caption -MinimizeBox +0x2000000" (this.plain ? " +Border" : "")   ; 0x2000000: never paints over its controls
            . (settings.HasOwnProp("topmost") ? " +AlwaysOnTop" : "") (this.passive ? " +ToolWindow +E0x08080020" : "") (this.menu ? " +ToolWindow -DPIScale" : "")
            . (settings.HasOwnProp("owner") && settings.owner ? " +Owner" settings.owner.Hwnd : ""), title)
        this.MarginX := 26, this.MarginY := 22
        if !this.plain
            this.BackColor := this.Hex("back")
        this.ShowIcon()
        AppWindow.Open[this.Hwnd] := this
        if !AppWindow.Token {
            input := Buffer(24, 0), NumPut("uint", 1, input), DllCall("LoadLibrary", "str", "gdiplus")
            DllCall("gdiplus\GdiplusStartup", "ptr*", &token := 0, "ptr", input, "ptr", 0), AppWindow.Token := token
            for message, action in Map(0x14, "Erase", 0x201, "Press", 0x47, "Moved", 0x112, "Command", 0x02, "Gone")
                OnMessage(message, ObjBindMethod(AppWindow, "On" action), 20)
            OnExit((*) => AppWindow.CloseAll())   ; while the script can still answer for its controls
        }
        this.Font()
    }

    Font(options := "s10 w400", color := "text") => this.SetFont(options (this.plain ? "" : " c" this.Hex(color)), "Segoe UI")

    ; Texto corrido. on: a cor em volta.
    Label(options, text, on := "back") {
        control := this.AddText(options (this.plain || on = "back" ? "" : " Background" this.Hex(on)), text)
        if on = "soft"
            this.onSoft[control.Hwnd] := true
        return control
    }

    ; O nome de um grupo de opções. Argumentos: os do Label.
    Title(options, text, on := "back") {
        this.Font("s10 w600"), control := this.Label(options, text, on), this.Font()
        return control
    }

    ; O nome da janela, com o desenho do programa ao lado. trouble: no lugar dele, uma exclamação.
    Heading(title, wide, trouble := false) {
        icon := trouble ? 0 : LookIcon(this.iconColor, AppWindow.Px(32))
        if trouble && !this.plain {
            this.SetFont("s15 w700 c" this.Hex("trouble"))
            this.AddText("xm+3 ym+3 w26 h26 Center 0x200 Background" this.Hex("soft"), "!")
            this.marks.Push({at: [this.MarginX - 4, this.MarginY - 4, 40, 40], radius: 20, fill: "soft", line: "rim"})
        } else if icon && !this.plain   ; painted, not a control: a screen reader would say the path of the file
            this.marks.Push({at: [this.MarginX, this.MarginY, 32, 32], icon: true})
        beside := !this.plain && (trouble || icon)
        this.Font("s14 w600")
        this.AddText(beside ? "xm+46 ym+2 w" wide - 46 : "xm ym w" wide, AppWindow.Literal(title))
        this.Font()
    }

    ; width: 110, ou a do ButtonWidth para um texto maior. on: a cor em volta.
    ; A cor de botão principal pode mudar depois, em control.main.
    Button(place, text, action, main := false, width := 110, on := "back") {
        this.Font("s10 w600")
        control := this.AddButton(place " h36 w" width, text)
        this.Font()
        control.OnEvent("Click", action), control.main := main
        if !this.plain
            control.OnNotify(-12, (control, info) => this.PaintButton(control.main, on, control, info))   ; NM_CUSTOMDRAW
        return control
    }

    ; Antes de pôr outros controles: o texto usado na conta muda o lugar do próximo.
    ButtonWidth(text) {
        this.Font("s10 w600"), this.AddText("Hidden xm ym", text).GetPos(, , &width), this.Font()
        return Max(110, width + 36)
    }

    ; Só o texto de um Mark, que começa 30 depois do começo dele.
    MarkWidth(text) {
        this.AddText("Hidden xm ym", text).GetPos(, , &width)
        return width
    }

    ; type: Checkbox ou Radio. on: a cor em volta; em "soft", cada opção tem a sua moldura, como um botão.
    Mark(type, options, text, on := "back") {
        control := this.Add%type%(options " h24", text)
        if !this.plain
            AppWindow.TakePaint(control, (hdc, box) => this.PaintMark(type = "Radio", on, control, hdc, box))
        return control
    }

    ; Uma cor a escolher: uma bola com ela e o nome ao lado. É um Radio comum. fill: a cor; on: a cor em volta.
    Swatch(options, text, fill, on := "back") {
        control := this.AddRadio(options " h24", text)
        if !this.plain
            AppWindow.TakePaint(control, (hdc, box) => this.PaintSwatch(fill, on, control, hdc, box))
        return control
    }

    ; As abas de uma janela, numa faixa só delas: quem mostra e esconde os controles de cada uma é action.
    ; É o controle de abas do Windows: setas, Ctrl+Tab e leitor de tela são os dele.
    Tabs(place, wide, names, action) {
        this.Font(), quiet := this.AddText("Hidden xm ym", "x")
        this.Font("s10 w600"), control := this.AddTab2(place " w" wide " h34", names), control.UseTab(), this.Font()
        SendMessage(0x132B, 0, AppWindow.Px(16), control)                                   ; TCM_SETPADDING
        SendMessage(0x1329, 0, AppWindow.Px(80) | AppWindow.Px(32) << 16, control)          ; TCM_SETITEMSIZE
        control.OnEvent("Change", action)
        if !this.plain
            AppWindow.TakePaint(control, (hdc, box) => this.PaintTabs(names, quiet, control, hdc, box))
        return control
    }

    ; Um campo de uma linha, ou de várias com rows; com choices, uma lista em que também se escreve.
    ; Fica gap abaixo do controle anterior. below: onde a moldura acaba.
    Field(x, gap, wide, text, rows := 1, choices := 0) {
        if this.plain {
            control := choices ? this.AddComboBox("x" x " y+" gap " w" wide, choices) : this.AddEdit("x" x " y+" gap " w" wide " r" rows (rows > 1 ? " Multi WantReturn VScroll" : ""), text)
            control.GetPos(, &cy, , &ch), this.below := cy + ch
        } else {
            this.SetFont("s10")
            look := " Background" this.Hex("back")
            if choices
                control := this.AddComboBox("x" x + 7 " y+" gap + 5 " w" wide - 14 " -E0x200 -Border" look, choices)
            else
                control := this.AddEdit("x" x + 11 " y+" gap + 7 " w" wide - (rows > 1 ? 16 : 22) (rows > 1 ? " r" rows : " h20") " -E0x200 -Border" look (rows > 1 ? " Multi WantReturn VScroll" : ""), text)
            control.GetPos(&cx, &cy, , &ch)
            if choices   ; its height is up to Windows: centered in the 34 of the frame
                control.Move(, cy += 12 - ch / 2)
            high := choices ? 34 : ch + 14, left := cx - (choices ? 7 : 11)
            field := {control: control, at: [left, choices ? cy + ch / 2 - 17 : cy - 7, wide, high], choices: choices, bar: rows > 1}
            this.fields.Push(field), this.below := field.at[2] + high
            if this.colors.dark
                this.DressBars()
            if choices   ; behind the part to write in, only the ground
                AppWindow.CropList(control), AppWindow.TakePaint(control, (hdc, box) => AppWindow.Fill(hdc, box, this.colors.%control.Enabled ? "back" : "soft"%))
            if rows > 1
                AppWindow.FitBar(control, rows), control.OnEvent("Change", (*) => AppWindow.FitBar(control, rows))
            for event in ["Focus", "LoseFocus"]
                control.OnEvent(event, (*) => this.Refresh(field))
        }
        if choices
            control.Text := text
        return control
    }

    ; Uma área de apoio atrás de controles.
    Panel(x, y, w, h) {
        this.marks.Push(panel := {at: [x, y, w, h], radius: 10, fill: "soft", line: "soft"})
        return panel
    }

    ; Uma barra de andamento. Só desenho: o número vai escrito ao lado, também para o leitor de tela.
    Bar(x, y, w, h) => {track: {at: [x, y, w, h], radius: h / 2, fill: "back", line: "rim", off: true}, filled: {at: [x, y, 0, h], radius: h / 2, fill: "main", line: "main", off: true}}

    ; Por cima das áreas já postas.
    Raise(bar) => this.marks.Push(bar.track, bar.filled)

    ; share: de 0 a 1, ou "" para esconder.
    Fill(bar, share) {
        width := share = "" ? 0 : Max(bar.track.at[4], bar.track.at[3] * share), bar.filled.at[3] := width
        for mark in [bar.track, bar.filled]
            share = "" ? mark.off := true : mark.DeleteProp("off")
        this.Refresh(bar.track)
    }

    ; Liga ou desliga um campo, com a cor de campo desligado.
    Enable(control, on) {
        control.Enabled := on
        if this.plain
            return
        control.Opt("Background" this.Hex(on ? "back" : "soft"))
        for field in this.fields
            if field.control = control
                this.Refresh(field)
    }

    ; Troca as cores com a janela aberta, enquanto a pessoa experimenta em Configurar.
    Recolor(color, ground, iconColor) {
        this.iconColor := iconColor, wasDark := this.colors.dark, this.colors := WindowColors(color, ground), this.ShowIcon()
        if !this.plain {
            this.BackColor := this.Hex("back")
            for hwnd, control in this {
                control.SetFont("c" this.Hex("text"))
                if this.onSoft.Has(hwnd)
                    control.Opt("Background" this.Hex("soft"))
            }
            for field in this.fields
                field.control.Opt("Background" this.Hex(field.control.Enabled ? "back" : "soft"))
            if wasDark != this.colors.dark
                this.DressBars()
            if this.behind
                this.behindSize := "", this.Follow()
        }
        this.Repaint()
    }

    ; A janela toda, quando muda o que ela mostra.
    Repaint() {
        for hwnd, control in this   ; the window goes last, over what a list draws outside its crop
            DllCall("RedrawWindow", "ptr", hwnd, "ptr", 0, "ptr", 0, "uint", 0x185)
        DllCall("InvalidateRect", "ptr", this.Hwnd, "ptr", 0, "int", 1)
    }

    ; O desenho na barra de tarefas e no Alt+Tab.
    ShowIcon() {
        for big in [0, 1]
            if icon := LookIcon(this.iconColor, SysGet(big ? 11 : 49))
                SendMessage(0x80, big, icon, this)   ; WM_SETICON
    }

    ; As barras de rolagem são do Windows: no fundo escuro, pede as escuras.
    DressBars() {
        for field in this.fields
            if field.bar
                DllCall("uxtheme\SetWindowTheme", "ptr", field.control.Hwnd, "str", this.colors.dark ? "DarkMode_Explorer" : "Explorer", "ptr", 0)
    }

    Refresh(field) {
        b := this.Box(field.at, 1), area := Buffer(16), NumPut("int", b[1], "int", b[2], "int", b[1] + b[3], "int", b[2] + b[4], area)
        DllCall("InvalidateRect", "ptr", this.Hwnd, "ptr", area, "int", 1)
    }

    Show(options := "") {
        if !this.plain && !DllCall("IsWindowVisible", "ptr", this.Hwnd)
            super.Show("Hide " options), this.Surround()   ; the one behind comes first, or the square corners would show for an instant
        hwnd := this.Hwnd
        super.Show(options)   ; a quick answer may close the window in here
        DllCall("InvalidateRect", "ptr", hwnd, "ptr", 0, "int", 1)   ; with a new size, everything is painted again
        if AppWindow.Open.Has(hwnd) && this.behind
            this.Follow()
    }

    ; Fora dos prints, das gravações e das leituras de tela. Um Windows antigo recusa.
    OutOfCaptures(on) {
        this.hidden := on
        for window in this.behind ? [this, this.behind] : [this]
            DllCall("SetWindowDisplayAffinity", "ptr", window.Hwnd, "uint", on ? 0x11 : 0)   ; WDA_EXCLUDEFROMCAPTURE
    }

    Destroy() {
        AppWindow.OnGone(0, 0, 0, this.Hwnd)
        super.Destroy()
    }

    static CloseAll() {
        for hwnd, window in AppWindow.Open.Clone()
            window.Destroy()
    }

    ; ---------- desenho ----------

    Hex(name) => Format("{:06X}", this.colors.%name%)
    static Px(n) => Round(n * A_ScreenDPI / 96)
    static Literal(text) => StrReplace(text, "&", "&&")   ; a lone "&" would turn the next letter, or the space bar, into a shortcut

    static HighContrast() {
        info := Buffer(16, 0), NumPut("uint", 16, info)   ; HIGHCONTRAST
        return DllCall("SystemParametersInfo", "uint", 0x42, "uint", 16, "ptr", info, "uint", 0) && NumGet(info, 4, "uint") & 1
    }

    Box(at, grow := 0) => [AppWindow.Px(at[1]) - grow, AppWindow.Px(at[2]) - grow, AppWindow.Px(at[3]) + 2 * grow, AppWindow.Px(at[4]) + 2 * grow]

    ; Um retângulo de cantos redondos e lisos. graphics: do GDI+; cores 0xAARRGGBB; line = 0: sem borda.
    static Round(graphics, box, radius, fill, line := 0, thick := 1) {
        x := box[1] + thick / 2, y := box[2] + thick / 2, w := box[3] - thick, h := box[4] - thick, d := Min(2 * radius, w, h)
        DllCall("gdiplus\GdipCreatePath", "int", 0, "ptr*", &path := 0)
        for corner in [[x, y, 180], [x + w - d, y, 270], [x + w - d, y + h - d, 0], [x, y + h - d, 90]]
            DllCall("gdiplus\GdipAddPathArc", "ptr", path, "float", corner[1], "float", corner[2], "float", d, "float", d, "float", corner[3], "float", 90)
        DllCall("gdiplus\GdipClosePathFigure", "ptr", path)
        DllCall("gdiplus\GdipCreateSolidFill", "uint", fill, "ptr*", &brush := 0)
        DllCall("gdiplus\GdipFillPath", "ptr", graphics, "ptr", brush, "ptr", path), DllCall("gdiplus\GdipDeleteBrush", "ptr", brush)
        if line {
            DllCall("gdiplus\GdipCreatePen1", "uint", line, "float", thick, "int", 2, "ptr*", &pen := 0)
            DllCall("gdiplus\GdipDrawPath", "ptr", graphics, "ptr", pen, "ptr", path), DllCall("gdiplus\GdipDeletePen", "ptr", pen)
        }
        DllCall("gdiplus\GdipDeletePath", "ptr", path)
    }

    static Lines(graphics, points, color, thick) {
        list := Buffer(8 * points.Length)
        for point in points
            NumPut("float", point[1], "float", point[2], list, 8 * (A_Index - 1))
        DllCall("gdiplus\GdipCreatePen1", "uint", color, "float", thick, "int", 2, "ptr*", &pen := 0)
        DllCall("gdiplus\GdipSetPenStartCap", "ptr", pen, "int", 2), DllCall("gdiplus\GdipSetPenEndCap", "ptr", pen, "int", 2)
        DllCall("gdiplus\GdipDrawLines", "ptr", graphics, "ptr", pen, "ptr", list, "int", points.Length), DllCall("gdiplus\GdipDeletePen", "ptr", pen)
    }

    ; Desenha com o GDI+ num contexto do Windows. draw recebe o graphics.
    static Paint(hdc, draw) {
        DllCall("gdiplus\GdipCreateFromHDC", "ptr", hdc, "ptr*", &graphics := 0)
        DllCall("gdiplus\GdipSetSmoothingMode", "ptr", graphics, "int", 4), DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", graphics, "int", 4)
        draw(graphics)
        DllCall("gdiplus\GdipDeleteGraphics", "ptr", graphics)
    }

    static Fill(hdc, box, color) {
        brush := DllCall("CreateSolidBrush", "uint", AppWindow.Bgr(color), "ptr")
        DllCall("FillRect", "ptr", hdc, "ptr", box, "ptr", brush), DllCall("DeleteObject", "ptr", brush)
    }

    static Bgr(rgb) => (rgb & 0xFF) << 16 | rgb & 0xFF00 | rgb >> 16

    ; O fundo, as áreas de apoio e as molduras dos campos. A do campo em uso tem a cor escolhida e é mais grossa.
    static OnErase(hdc, lParam, message, hwnd) {
        if !(window := AppWindow.Open.Get(hwnd, 0)) || window.plain
            return
        box := Buffer(16), DllCall("GetClientRect", "ptr", hwnd, "ptr", box), colors := window.colors, solid := 0xFF000000
        AppWindow.Fill(hdc, box, colors.back), focused := DllCall("GetFocus", "ptr"), px := A_ScreenDPI / 96
        AppWindow.Paint(hdc, Draw)
        if window.menu
            for y in window.rules
                NumPut("int", window.edge + AppWindow.Px(10), "int", y, "int", window.w - window.edge - AppWindow.Px(10), "int", y + 1, box), AppWindow.Fill(hdc, box, colors.rim)
        for mark in window.marks
            if mark.HasOwnProp("icon")
                b := window.Box(mark.at), DllCall("DrawIconEx", "ptr", hdc, "int", b[1], "int", b[2], "ptr", LookIcon(window.iconColor, AppWindow.Px(32)), "int", b[3], "int", b[4], "uint", 0, "ptr", 0, "uint", 3)
        return 1

        Draw(graphics) {
            for mark in window.marks
                if !mark.HasOwnProp("icon") && !mark.HasOwnProp("off")
                    b := window.Box(mark.at), AppWindow.Round(graphics, b, mark.radius * px, solid | colors.%mark.fill%, solid | colors.%mark.line%, px)
            for field in window.fields {
                if !DllCall("IsWindowVisible", "ptr", field.control.Hwnd)
                    continue
                on := focused && (focused = field.control.Hwnd || DllCall("GetParent", "ptr", focused, "ptr") = field.control.Hwnd)
                b := window.Box(field.at)
                AppWindow.Round(graphics, b, 8 * px, solid | (field.control.Enabled ? colors.back : colors.soft)
                    , solid | (on ? colors.focus : field.control.Enabled ? colors.field : colors.rim), (on ? 2 : 1) * px)
                if field.choices   ; the arrow
                    x := b[1] + b[3] - 20 * px, y := b[2] + b[4] / 2 - 2 * px, AppWindow.Lines(graphics, [[x, y], [x + 5 * px, y + 5 * px], [x + 10 * px, y]], solid | colors.text, 1.6 * px)
            }
        }
    }

    ; Sem barra de título, a janela é arrastada por qualquer parte vazia. Na seta de um campo, o clique abre a lista.
    static OnPress(wParam, lParam, message, hwnd) {
        if !(window := AppWindow.Open.Get(hwnd, 0)) || window.menu
            return
        x := lParam & 0xFFFF, y := lParam >> 16 & 0xFFFF
        for field in window.fields
            if field.choices && (b := window.Box(field.at)) && x >= b[1] && x < b[1] + b[3] && y >= b[2] && y < b[2] + b[4] {
                field.control.Focus()
                return (PostMessage(0x14F, 1, 0, field.control), 0)   ; CB_SHOWDROPDOWN
            }
        PostMessage(0xA1, 2, 0, , "ahk_id " hwnd)
        return 0
    }

    ; Da lista fica à mostra só a parte em que se escreve, medida pela própria janela dela: a moldura e a seta são as daqui.
    static CropList(control) {
        whole := Buffer(16), part := Buffer(16)
        if !(inner := DllCall("GetWindow", "ptr", control.Hwnd, "uint", 5, "ptr"))   ; GW_CHILD
            return
        DllCall("GetWindowRect", "ptr", control.Hwnd, "ptr", whole), DllCall("GetWindowRect", "ptr", inner, "ptr", part)
        DllCall("OffsetRect", "ptr", part, "int", -NumGet(whole, 0, "int"), "int", -NumGet(whole, 4, "int"))
        DllCall("SetWindowRgn", "ptr", control.Hwnd, "ptr", DllCall("CreateRectRgnIndirect", "ptr", part, "ptr"), "int", 1)
    }

    ; A barra de rolagem é a do Windows. Ela só aparece quando o texto passa das linhas do campo.
    static FitBar(control, rows) {
        Show(on) => DllCall("ShowScrollBar", "ptr", control.Hwnd, "int", 1, "int", on)
        Show(false)
        if SendMessage(0xBA, 0, 0, control) > rows   ; EM_GETLINECOUNT
            Show(true)
    }

    ; ---------- controles pintados aqui ----------

    ; O controle continua o do Windows em tudo (nome, papel, estado, teclado); só a pintura deixa de ser dele.
    static TakePaint(control, paint) {
        if !AppWindow.Procedure
            AppWindow.Procedure := CallbackCreate(ObjBindMethod(AppWindow, "OnControl"), , 6)
        AppWindow.Painters[control.Hwnd] := paint
        DllCall("uxtheme\SetWindowTheme", "ptr", control.Hwnd, "ptr", 0, "ptr", 0)   ; without it, Windows would also draw outside WM_PAINT
        DllCall("comctl32\SetWindowSubclass", "ptr", control.Hwnd, "ptr", AppWindow.Procedure, "uptr", 1, "uptr", 0)
    }

    static OnControl(hwnd, message, wParam, lParam, id, data) {
        static changes := Map(0x07, 1, 0x08, 1, 0x0A, 1, 0x0C, 1, 0x30, 1, 0xF1, 1, 0xF3, 1, 0x128, 1, 0x14F, 1, 0x201, 1, 0x202, 1, 0x203, 1, 0x215, 1, 0x130C, 1, 0x2A3, 1, 0x31A, 1)
        if paint := AppWindow.Painters.Get(hwnd, 0) {
            switch message {
                case 0x14: return 1                     ; WM_ERASEBKGND: all in the painting
                case 0x85: return 0                     ; WM_NCPAINT: no border of its own
                case 0x0F:                              ; WM_PAINT
                    info := Buffer(72, 0), hdc := DllCall("BeginPaint", "ptr", hwnd, "ptr", info, "ptr")
                    AppWindow.PaintWhole(hwnd, hdc, paint), DllCall("EndPaint", "ptr", hwnd, "ptr", info)
                    return 0
                case 0x318:                             ; WM_PRINTCLIENT
                    AppWindow.PaintWhole(hwnd, wParam, paint)
                    return 0
                case 0x82:                              ; WM_NCDESTROY
                    AppWindow.Painters.Delete(hwnd)
                    DllCall("comctl32\RemoveWindowSubclass", "ptr", hwnd, "ptr", AppWindow.Procedure, "uptr", id)
            }
        }
        if paint && message = 0x200 && AppWindow.Under != hwnd {   ; WM_MOUSEMOVE: it came in
            AppWindow.Under := hwnd, DllCall("InvalidateRect", "ptr", hwnd, "ptr", 0, "int", 0)
            info := Buffer(24, 0), NumPut("uint", 24, "uint", 2, "ptr", hwnd, info), DllCall("TrackMouseEvent", "ptr", info)   ; TME_LEAVE
        } else if message = 0x2A3 && AppWindow.Under = hwnd   ; WM_MOUSELEAVE
            AppWindow.Under := 0
        result := DllCall("comctl32\DefSubclassProc", "ptr", hwnd, "uint", message, "ptr", wParam, "ptr", lParam, "ptr")
        if paint && changes.Has(message)
            DllCall("InvalidateRect", "ptr", hwnd, "ptr", 0, "int", 0)
        return result
    }

    ; Desenha à parte e copia pronto, sem piscar. O que é de um controle de dentro fica de fora.
    static PaintWhole(hwnd, hdc, paint) {
        box := Buffer(16), DllCall("GetClientRect", "ptr", hwnd, "ptr", box), w := NumGet(box, 8, "int"), h := NumGet(box, 12, "int")
        if child := DllCall("GetWindow", "ptr", hwnd, "uint", 5, "ptr") {
            inner := Buffer(16), DllCall("GetWindowRect", "ptr", child, "ptr", inner), DllCall("MapWindowPoints", "ptr", 0, "ptr", hwnd, "ptr", inner, "uint", 2)
            DllCall("ExcludeClipRect", "ptr", hdc, "int", NumGet(inner, 0, "int"), "int", NumGet(inner, 4, "int"), "int", NumGet(inner, 8, "int"), "int", NumGet(inner, 12, "int"))
        }
        copy := DllCall("CreateCompatibleDC", "ptr", hdc, "ptr"), bitmap := DllCall("CreateCompatibleBitmap", "ptr", hdc, "int", w, "int", h, "ptr")
        old := DllCall("SelectObject", "ptr", copy, "ptr", bitmap, "ptr")
        paint(copy, box)
        DllCall("BitBlt", "ptr", hdc, "int", 0, "int", 0, "int", w, "int", h, "ptr", copy, "int", 0, "int", 0, "uint", 0xCC0020)
        DllCall("SelectObject", "ptr", copy, "ptr", old), DllCall("DeleteObject", "ptr", bitmap), DllCall("DeleteDC", "ptr", copy)
    }

    ; O Windows avisa antes de desenhar cada parte do botão; aqui ele é desenhado inteiro.
    PaintButton(main, on, control, lParam) {
        if NumGet(lParam, 24, "uint") != 1   ; CDDS_PREPAINT
            return 0
        state := NumGet(lParam, 64, "uint"), hdc := NumGet(lParam, 32, "ptr"), box := lParam + 40, colors := this.colors
        hot := state & 0x41, focus := state & 0x10, solid := 0xFF000000, px := A_ScreenDPI / 96
        AppWindow.Fill(hdc, box, colors.%on%)
        x := NumGet(box, 0, "int"), y := NumGet(box, 4, "int"), w := NumGet(box, 8, "int") - x, h := NumGet(box, 12, "int") - y
        AppWindow.Paint(hdc, Draw)
        AppWindow.Write(hdc, box, control, main ? colors.mainText : colors.text, 0x825)   ; centered, one line, "&" as it is
        return 4   ; CDRF_SKIPDEFAULT

        Draw(graphics) {
            fill := solid | (main ? hot ? colors.mainHot : colors.main : hot ? colors.softHot : on = "soft" ? colors.back : colors.soft)
            AppWindow.Round(graphics, [x, y, w, h], 8 * px, fill, main ? fill : solid | (focus ? colors.focus : colors.rim), (focus ? 2 : 1) * px)
            if main && focus
                AppWindow.Round(graphics, [x + 2 * px, y + 2 * px, w - 4 * px, h - 4 * px], 6 * px, fill, solid | colors.mainText, 2 * px)
        }
    }

    PaintMark(dot, on, control, hdc, box) {
        focus := DllCall("GetFocus", "ptr") = control.Hwnd, colors := this.colors
        solid := 0xFF000000, px := A_ScreenDPI / 96, checked := SendMessage(0xF0, 0, 0, control) = 1   ; BM_GETCHECK
        Tone(name) => control.Enabled ? colors.%name% : MixColors(colors.%name%, colors.%on%, 0.55)   ; faded when it is off
        framed := on = "soft"
        AppWindow.Fill(hdc, box, colors.%on%)
        x := NumGet(box, 0, "int") + (framed ? 6 : 2) * px, side := (framed ? 14 : 18) * px, y := (NumGet(box, 4, "int") + NumGet(box, 12, "int") - side) / 2
        AppWindow.Paint(hdc, Draw)
        AppWindow.Write(hdc, box, control, Tone("text"), 0x824, Round((framed ? 26 : 30) * px))

        Draw(graphics) {
            if framed
                this.PaintFrame(graphics, control, box, checked, focus)
            else if focus   ; the focus: a ring around the mark
                AppWindow.Round(graphics, [x - 2 * px, y - 2 * px, side + 4 * px, side + 4 * px], (dot ? 11 : 7) * px, solid | colors.%on%, solid | colors.focus, 1.5 * px)
            inset := focus && !framed ? 1.5 * px : 0, grow := side / (18 * px)
            AppWindow.Round(graphics, [x + inset, y + inset, side - 2 * inset, side - 2 * inset], (dot ? 9 : 5) * px * grow
                , solid | (checked ? Tone("main") : colors.back), solid | (checked ? Tone("focus") : Tone("field")), px)
            if checked && dot
                AppWindow.Round(graphics, [x + 6 * px * grow, y + 6 * px * grow, 6 * px * grow, 6 * px * grow], 3 * px * grow, solid | colors.mainText)
            else if checked
                AppWindow.Lines(graphics, [[x + 5 * px * grow, y + 9.3 * px * grow], [x + 8 * px * grow, y + 12.2 * px * grow], [x + 13 * px * grow, y + 6.3 * px * grow]], solid | colors.mainText, 2 * px)
        }
    }

    ; A moldura de uma opção: mais forte na escolhida, escura e grossa com o foco, com outro fundo sob o mouse.
    PaintFrame(graphics, control, box, checked, focus) {
        colors := this.colors, solid := 0xFF000000, px := A_ScreenDPI / 96, thick := (focus ? 2 : checked ? 1.5 : 1) * px
        line := !control.Enabled ? colors.rim : focus ? colors.text : checked ? colors.focus : colors.field
        AppWindow.Round(graphics, [0, 0, NumGet(box, 8, "int"), NumGet(box, 12, "int")], 6 * px
            , solid | (control.Enabled ? AppWindow.Under = control.Hwnd ? colors.softHot : colors.back : colors.soft), solid | line, thick)
    }

    ; A aba aberta: nome em negrito e um traço de cor. quiet: um controle com a letra das outras.
    PaintTabs(names, quiet, control, hdc, box) {
        colors := this.colors, solid := 0xFF000000, px := A_ScreenDPI / 96, chosen := SendMessage(0x130B, 0, 0, control) + 1   ; TCM_GETCURSEL
        focus := DllCall("GetFocus", "ptr") = control.Hwnd, one := Buffer(16), bottom := NumGet(box, 12, "int")
        AppWindow.Fill(hdc, box, colors.back)
        Stroke(NumGet(box, 0, "int"), NumGet(box, 8, "int"), AppWindow.Px(1), colors.rim)
        for i, name in names {
            SendMessage(0x130A, i - 1, one, control)   ; TCM_GETITEMRECT
            left := NumGet(one, 0, "int"), right := NumGet(one, 8, "int"), NumPut("int", 0, one, 4), NumPut("int", bottom - AppWindow.Px(4), one, 12)
            if i = chosen {
                Stroke(left, right, AppWindow.Px(3), colors.focus)
                if focus
                    AppWindow.Paint(hdc, (graphics) => AppWindow.Round(graphics, [left + px, px, right - left - 2 * px, bottom - 6 * px], 7 * px, solid | colors.back, solid | colors.focus, 1.5 * px))
            }
            AppWindow.Write(hdc, one, i = chosen ? control : quiet, colors.text, 0x825, 0, name)
        }

        Stroke(from, to, thick, color) {
            NumPut("int", from, "int", bottom - thick, "int", to, "int", bottom, part := Buffer(16)), AppWindow.Fill(hdc, part, color)
        }
    }

    PaintSwatch(color, on, control, hdc, box) {
        focus := DllCall("GetFocus", "ptr") = control.Hwnd, colors := this.colors
        solid := 0xFF000000, px := A_ScreenDPI / 96, checked := SendMessage(0xF0, 0, 0, control) = 1
        AppWindow.Fill(hdc, box, colors.%on%)
        x := NumGet(box, 0, "int"), y := NumGet(box, 4, "int"), h := NumGet(box, 12, "int") - y
        AppWindow.Paint(hdc, Draw)
        AppWindow.Write(hdc, box, control, colors.text, 0x824, Round(27 * px))

        Draw(graphics) {
            this.PaintFrame(graphics, control, box, checked, focus)
            left := x + 5 * px, top := y + h / 2 - 8 * px
            AppWindow.Round(graphics, [left, top, 16 * px, 16 * px], 8 * px, solid | color, solid | colors.field, px)
            if checked
                AppWindow.Lines(graphics, [[left + 4.6 * px, top + 8.2 * px], [left + 7 * px, top + 10.6 * px], [left + 11.4 * px, top + 5.8 * px]], solid | (ReadsWhite(color) ? 0xFFFFFF : 0x1E1919), 1.8 * px)
        }
    }

    static Write(hdc, box, control, color, format, indent := 0, text := control.Text) {
        place := Buffer(16), DllCall("CopyRect", "ptr", place, "ptr", box), NumPut("int", NumGet(place, 0, "int") + indent, place)
        font := SendMessage(0x31, 0, 0, control), oldFont := DllCall("SelectObject", "ptr", hdc, "ptr", font, "ptr")
        DllCall("SetBkMode", "ptr", hdc, "int", 1), DllCall("SetTextColor", "ptr", hdc, "uint", AppWindow.Bgr(color))
        DllCall("DrawText", "ptr", hdc, "str", text, "int", -1, "ptr", place, "uint", format)
        DllCall("SelectObject", "ptr", hdc, "ptr", oldFont)
    }

    ; ---------- a janela de trás: cantos, borda e sombra ----------

    Surround() {
        if !this.behind {
            this.behind := Gui("-Caption +ToolWindow -DPIScale +E0x08080020" (WinGetExStyle(this) & 8 ? " +AlwaysOnTop" : ""))   ; the click goes through it
            this.behindSize := ""
            if this.hidden
                this.OutOfCaptures(true)
        }
        this.Follow()
    }

    Follow() {
        box := Buffer(16), DllCall("GetWindowRect", "ptr", this.Hwnd, "ptr", box), more := AppWindow.Px(AppWindow.Rim) + AppWindow.Px(AppWindow.Shadow)
        x := NumGet(box, 0, "int"), y := NumGet(box, 4, "int"), w := NumGet(box, 8, "int") - x + 2 * more, h := NumGet(box, 12, "int") - y + 2 * more
        if this.behindSize != w "x" h
            this.behindSize := w "x" h, AppWindow.Backdrop(this.behind.Hwnd, x - more, y - more, w, h, this.colors)
        DllCall("SetWindowPos", "ptr", this.behind.Hwnd, "ptr", this.Hwnd, "int", x - more, "int", y - more, "int", 0, "int", 0, "uint", 0x51)   ; right behind it, no activation
    }

    static Backdrop(hwnd, x, y, w, h, colors) {
        info := Buffer(40, 0), NumPut("uint", 40, "int", w, "int", -h, "ushort", 1, "ushort", 32, info), px := A_ScreenDPI / 96
        screen := DllCall("GetDC", "ptr", 0, "ptr"), hdc := DllCall("CreateCompatibleDC", "ptr", screen, "ptr")
        bitmap := DllCall("CreateDIBSection", "ptr", screen, "ptr", info, "uint", 0, "ptr*", &bits := 0, "ptr", 0, "uint", 0, "ptr")
        old := DllCall("SelectObject", "ptr", hdc, "ptr", bitmap, "ptr")
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", w, "int", h, "int", 4 * w, "int", 0xE200B, "ptr", bits, "ptr*", &image := 0)   ; premultiplied ARGB
        DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", image, "ptr*", &graphics := 0)
        DllCall("gdiplus\GdipSetSmoothingMode", "ptr", graphics, "int", 4), DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", graphics, "int", 4)
        edge := AppWindow.Px(AppWindow.Shadow), down := 3 * px
        loop 11 {
            grow := (12 - A_Index) * px
            AppWindow.Round(graphics, [edge - grow, edge - grow + down, w - 2 * edge + 2 * grow, h - 2 * edge + 2 * grow], AppWindow.Radius * px + grow, 0x05000000)
        }
        AppWindow.Round(graphics, [edge, edge, w - 2 * edge, h - 2 * edge], AppWindow.Radius * px, 0xFF000000 | colors.back, 0xFF000000 | colors.rim, px)
        DllCall("gdiplus\GdipDeleteGraphics", "ptr", graphics), DllCall("gdiplus\GdipDisposeImage", "ptr", image)
        place := Buffer(8), NumPut("int", x, "int", y, place), size := Buffer(8), NumPut("int", w, "int", h, size), zero := Buffer(8, 0)
        DllCall("UpdateLayeredWindow", "ptr", hwnd, "ptr", screen, "ptr", place, "ptr", size, "ptr", hdc, "ptr", zero, "uint", 0, "uint*", 0x01FF0000, "uint", 2)
        DllCall("SelectObject", "ptr", hdc, "ptr", old), DllCall("DeleteObject", "ptr", bitmap)
        DllCall("DeleteDC", "ptr", hdc), DllCall("ReleaseDC", "ptr", 0, "ptr", screen)
    }

    static OnMoved(wParam, lParam, message, hwnd) {
        if (window := AppWindow.Open.Get(hwnd, 0)) && window.behind
            window.Follow()
    }

    ; O Alt sozinho, que o AutoHotkey aperta para vir à frente, prenderia a janela num menu que não aparece.
    static OnCommand(wParam, lParam, message, hwnd) {
        if (wParam & 0xFFF0) = 0xF100 && !lParam && AppWindow.Open.Has(hwnd)   ; SC_KEYMENU; Alt+space brings lParam
            return 0
    }

    static OnGone(wParam, lParam, message, hwnd) {
        if !window := AppWindow.Open.Get(hwnd, 0)
            return
        AppWindow.Open.Delete(hwnd)
        if window.behind
            window.behind.Destroy(), window.behind := 0
    }
}
