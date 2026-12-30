#Requires AutoHotkey v2.0 64-bit

; cores: a única tabela de cores do programa, usada pelas janelas, pelo holograma e pelos ícones, e a escolha da pessoa.
; Gravada em holograma.ini, na pasta de dados: a cor do holograma vale também para as janelas, a não ser que elas tenham a sua.
; Valor ausente ou desconhecido cai no padrão.

; O padrão de quem nunca escolheu
global DefaultColor := "blue", DefaultGround := "white"

; main e onMain: botão principal e o texto dele. focus e focusDark: foco e bordas, sobre fundo claro e sobre grafite.
; lit: a esfera, as marcas e o som do holograma. A cápsula é escrita em azul na página; com hue e chroma ela mantém o claro
; e o escuro e toma este tom, com esta parte da intensidade.
global LookColors := [
    {key: "mint", name: "Verde claro", main: 0x2FE0B0, onMain: 0x0D211B, focus: 0x0B7A5E, focusDark: 0x2FE0B0, lit: 0x2FE0B0, hue: 169, chroma: 0.7},
    {key: "orange", name: "Laranja", main: 0xFF8426, onMain: 0x2A1404, focus: 0xB34A00, focusDark: 0xFF8426, lit: 0xFF8426, hue: 52, chroma: 0.55},
    {key: "yellow", name: "Amarelo", main: 0xFFD93A, onMain: 0x261F03, focus: 0x806100, focusDark: 0xFFD93A, lit: 0xFFD93A, hue: 90, chroma: 0.45},
    {key: "amber", name: "Âmbar", main: 0xFFB02E, onMain: 0x291A03, focus: 0x945A00, focusDark: 0xFFB02E, lit: 0xFFB02E, hue: 74, chroma: 0.5},
    {key: "coral", name: "Coral", main: 0xFF6F61, onMain: 0x2B0B08, focus: 0xC0392B, focusDark: 0xFF8073, lit: 0xFF6F61, hue: 28, chroma: 0.6},
    {key: "turquoise", name: "Turquesa", main: 0x22D3E0, onMain: 0x06232A, focus: 0x0A7480, focusDark: 0x22D3E0, lit: 0x22D3E0, hue: 203, chroma: 0.75},
    {key: "violet", name: "Violeta", main: 0x7A4BE8, onMain: 0xFFFFFF, focus: 0x7A4BE8, focusDark: 0xB58CFF, lit: 0xB58CFF, hue: 299, chroma: 1},
    {key: "blue", name: "Azul", main: 0x0061FF, onMain: 0xFFFFFF, focus: 0x0061FF, focusDark: 0x6AA5FF, lit: 0x3DB4FF}]

; O fundo das janelas. soft: áreas de apoio e botões comuns; field e rim: bordas; trouble: a exclamação dos avisos de falha.
global LookGrounds := [
    {key: "white", name: "Branco", back: 0xFFFFFF, soft: 0xF7F5F2, softHot: 0xEBE7E1, text: 0x1E1919, rim: 0xD5D0C9, field: 0x8A837C, trouble: 0x8F4A00, dark: false},
    {key: "cream", name: "Creme", back: 0xFBF5E8, soft: 0xF1E8D6, softHot: 0xE5DBC6, text: 0x211B14, rim: 0xDACFB9, field: 0x847A69, trouble: 0x8F4A00, dark: false},
    {key: "graphite", name: "Grafite", back: 0x26282B, soft: 0x34373B, softHot: 0x3F4348, text: 0xF1F2F3, rim: 0x4C5055, field: 0x8B9096, trouble: 0xFFB45C, dark: true}]

; O item com esta chave, ou o do padrão.
LookItem(items, key) {
    for item in items
        if item.key = key || !IsSet(found) && item.key = (items = LookColors ? DefaultColor : DefaultGround)
            found := item
    return found
}

; Os nomes usados pelo desenho das janelas, com as cores desta escolha.
WindowColors(color, ground) {
    c := LookItem(LookColors, color), g := LookItem(LookGrounds, ground)
    return {back: g.back, soft: g.soft, softHot: g.softHot, text: g.text, rim: g.rim, field: g.field, trouble: g.trouble, dark: g.dark
        , main: c.main, mainText: c.onMain, focus: g.dark ? c.focusDark : c.focus
        , mainHot: c.onMain = 0xFFFFFF ? MixColors(c.main, 0, 0.18) : MixColors(c.main, c.onMain, 0.08)}
}

MixColors(from, to, share) {
    mixed := 0
    for shift in [16, 8, 0]
        a := from >> shift & 0xFF, b := to >> shift & 0xFF, mixed |= Round(a + (b - a) * share) << shift
    return mixed
}

; Sobre esta cor se lê melhor o branco que o preto?
ReadsWhite(color) => 0.299 * (color >> 16) + 0.587 * (color >> 8 & 0xFF) + 0.114 * (color & 0xFF) < 128

; A cor como a página do holograma a recebe. deep: a mesma, para se ler sobre a barra de tarefas clara.
HologramColor(color) {
    c := LookItem(LookColors, color)
    return '{"lit":"#' Format("{:06x}", c.lit) '","deep":"#' Format("{:06x}", c.focus) '"' (c.HasOwnProp("hue") ? ',"hue":' c.hue ',"chroma":' Format("{:.2f}", c.chroma) : "") "}"
}

LookFile() => ProductData "\holograma.ini"

; {hologram, window, ground, apart}. apart: as janelas têm uma cor só delas.
SavedLook() {
    own := Saved("Janelas", "Cor"), hologram := LookItem(LookColors, Saved("Holograma", "Cor")).key, apart := LookItem(LookColors, own).key = own
    return {hologram: hologram, window: apart ? own : hologram, ground: LookItem(LookGrounds, Saved("Janelas", "Fundo")).key, apart: apart}

    Saved(section, name) {
        try return ProductData = "" ? "" : IniRead(LookFile(), section, name, "")
        return ""
    }
}

; Só o que mudou: quem nunca escolheu continua no padrão, mesmo que ele mude.
SaveLook(look) {
    was := SavedLook()
    if look.hologram != was.hologram
        IniWrite(look.hologram, LookFile(), "Holograma", "Cor")
    if look.ground != was.ground
        IniWrite(look.ground, LookFile(), "Janelas", "Fundo")
    if look.apart
        IniWrite(look.window, LookFile(), "Janelas", "Cor")
    else if was.apart
        IniDelete(LookFile(), "Janelas", "Cor")
}

; O desenho do programa (holograma.ico, que é azul) na cor dada, com size px. Uma vez feito, fica guardado.
; marked: com o ponto da versão nova.
LookIcon(color, size, marked := false) {
    static made := Map()
    if made.Has(name := color " " size " " marked)
        return made[name]
    icon := DllCall("LoadImage", "ptr", 0, "str", A_ScriptDir "\holograma.ico", "uint", 1, "int", size, "int", size, "uint", 0x10, "ptr")
    c := LookItem(LookColors, color)
    if icon && c.HasOwnProp("hue")
        icon := PaintIcon(icon, size, TintDot.Bind(c.lit))
    return made[name] := icon && marked ? PaintIcon(icon, size, MarkDot.Bind(size)) : icon
}

; Cada ponto do ícone é o fundo escuro, mais a luz azul, mais um pouco de branco: troca só a luz.
TintDot(lit, dot, *) {
    light := Max(0, ((dot & 0xFF) - 27) / 228), white := Max(0, (dot >> 16 & 0xFF) - 10 - 51 * light) / 194
    return light ? dot & 0xFF000000 | MixColors(MixColors(0x0A0E1B, lit, Min(1, light)), 0xFFFFFF, Min(1, white)) : dot
}

; Um ponto branco com anel escuro no canto de cima, à direita.
MarkDot(size, dot, x, y) {
    unit := size / 16, away := Sqrt((x + 0.5 - 12.2 * unit) ** 2 + (y + 0.5 - 3.8 * unit) ** 2)
    ring := Max(0, Min(1, 3.8 * unit - away + 0.5)), white := Max(0, Min(1, 2.7 * unit - away + 0.5))
    if !ring
        return dot
    alpha := dot >> 24 & 0xFF, under := alpha ? dot & 0xFFFFFF : 0x10131C
    return Round(alpha + (255 - alpha) * ring) << 24 | MixColors(MixColors(under, 0x10131C, ring), 0xFFFFFF, white)
}

; Um ícone novo, com cada ponto trocado por change(ponto, x, y).
PaintIcon(icon, size, change) {
    info := Buffer(32, 0), head := Buffer(40, 0), bits := Buffer(4 * size * size)
    if !DllCall("GetIconInfo", "ptr", icon, "ptr", info)
        return icon
    NumPut("uint", 40, "int", size, "int", -size, "ushort", 1, "ushort", 32, head)
    mask := NumGet(info, 16, "ptr"), bitmap := NumGet(info, 24, "ptr"), screen := DllCall("GetDC", "ptr", 0, "ptr")
    if DllCall("GetDIBits", "ptr", screen, "ptr", bitmap, "uint", 0, "uint", size, "ptr", bits, "ptr", head, "uint", 0) {
        loop size * size
            at := A_Index - 1, NumPut("uint", change(NumGet(bits, 4 * at, "uint"), Mod(at, size), at // size), bits, 4 * at)
        DllCall("SetDIBits", "ptr", screen, "ptr", bitmap, "uint", 0, "uint", size, "ptr", bits, "ptr", head, "uint", 0)
        icon := DllCall("CreateIconIndirect", "ptr", info, "ptr")
    }
    DllCall("ReleaseDC", "ptr", 0, "ptr", screen), DllCall("DeleteObject", "ptr", mask), DllCall("DeleteObject", "ptr", bitmap)
    return icon
}
