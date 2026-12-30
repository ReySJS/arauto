#Requires AutoHotkey v2.0 64-bit

; Confere, nos pontos da tela, a janela Configurar com cada painel aberto (a versão nova, Cores e Opções avançadas), nos três fundos: a cor em volta das opções, os cantos lisos
; das marcas e as listas sem borda própria. Confere também o teclado e o que um leitor de tela recebe.
; Existe porque o AutoHotkey tira o tema de uma caixa de marcar com cor de texto, e aí o Windows a desenha do jeito antigo.
; O workflow o copia com o comum.ahk para a pasta portátil montada e o roda lá. Argumento: pasta das fotos.

#Include "comum.ahk"
UpdateInstalled := "0.1.4"
Sides := [["Avancado", 5], ["Cores", 23]]   ; "Cores" last, for what comes next
if FileExist(A_ScriptDir "\atualizar.ahk")
    Sides.InsertAt(1, ["Versao", 3]), UpdateFound := "9.9.9", UpdateNews := {version: "9.9.9", state: "pronto", text: "Versão 9.9.9`r`n" StrReplace(Format("{:60}", ""), " ", "• Um ponto do que mudou, com o tamanho de uma frase comum.`r`n") "fim"}
InWine := DllCall("GetProcAddress", "ptr", DllCall("GetModuleHandle", "str", "ntdll", "ptr"), "astr", "wine_get_version", "ptr")
global Photo := 0   ; {bits, x, y, w, h} of the last one
WritePairs(CentralConfigFile, Map("Nome", "Pessoa de Teste"))

for ground in LookGrounds {
    SaveLook({hologram: "mint", window: "blue", ground: ground.key, apart: true})
    ShowSettings(), WinSetAlwaysOnTop(1, SettingsWindow), WinActivate(SettingsWindow)
    for one in Sides {
        side := one[1], options := one[2], ShowSide(side), Sleep(700), TakePhoto(A_Args[1] "\" side "-" ground.key ".png")
        CheckLook(ground, side ", " ground.name, options)
    }
    if A_Index = 1
        CheckNews(), ShowSide("Cores"), CheckKeyboard(), InWine ? Skip("leitor de tela") : CheckReader()
    CloseSettings()
}
ExitApp(Bad ? 1 : 0)

Skip(what) => FileAppend("pulado: " what " (só no Windows)`n", "*", "UTF-8")

CheckLook(ground, where, options) {
    marks := Map()
    for name, control in SettingsFields
        if (control is Gui.Radio || control is Gui.CheckBox) && control.Visible
            marks[name] := control
    wrong := "", rough := ""
    for name, control in marks {
        b := Place(control), around := name ~= "^(window|ground|hologram) |^HologramaAparte$|^Ambiente" ? ground.soft : ground.back
        ; Where neither the mark nor the text reaches: the four corners and the far end of the line
        for point in [[1, 1], [b.w - 2, 1], [1, b.h - 2], [b.w - 2, b.h - 2], [b.w - 2, b.h // 2]]
            if (seen := Dot(b.x + point[1], b.y + point[2])) != around {
                wrong .= name " " Format("{:06X}", seen) "; "
                break
            }
        ; A smooth circle or corner has many shades between two colors; the one Windows draws without a theme has a handful
        colors := Map(), side := Min(b.h, AppWindow.Px(27))
        loop side * side
            colors[Dot(b.x + Mod(A_Index - 1, side), b.y + (b.h - side) // 2 + (A_Index - 1) // side)] := 1
        if colors.Count < 10
            rough .= name " " colors.Count "; "
    }
    Expect(where ": opções conferidas", marks.Count, options)
    Expect(where ": em volta de cada opção, a cor do painel ou da janela", wrong, "")
    if InWine   ; it does not smooth at 100%
        Skip(where ": marcas de cantos lisos")
    else
        Expect(where ": marcas de cantos lisos", rough, "")
    lines := ""
    WinGetClientPos(&cx, &cy, , , SettingsWindow)
    for field in SettingsWindow.fields
        if field.choices {
            ; Down and across the frame, from inside its border, where there is no text: one color only
            f := SettingsWindow.Box(field.at), x := cx + f[1], y := cy + f[2], edge := AppWindow.Px(3), side := AppWindow.Px(8)
            loop f[4] - 2 * edge
                for share in [0.7, 0.9]
                    if (seen := Dot(x + Round(f[3] * share), y + edge + A_Index - 1)) != ground.back
                        lines .= Format("{:06X}", seen) " "
            loop f[3] - 2 * side
                for row in [edge, f[4] - edge - 1]
                    if (seen := Dot(x + side + A_Index - 1, y + row)) != ground.back
                        lines .= Format("{:06X}", seen) " "
        }
    Expect(where ": listas sem outra borda dentro da moldura", SubStr(lines, 1, 60), "")
}

; O que mudou, com texto longo: dentro da janela, com foco pelo Tab e rolando pelo teclado
CheckNews() {
    if Sides[1][1] != "Versao"
        return
    ShowSide("Versao"), Sleep(200), news := SettingsFields["Mudancas"], b := Place(news), all := Place(SettingsWindow), button := Place(SettingsFields["Atualizar"])
    Expect("o que mudou: logo abaixo do botão", b.y > button.y + button.h && b.y - button.y - button.h < AppWindow.Px(60), true)
    Expect("o que mudou: dentro da janela", b.x > all.x && b.y + b.h < all.y + all.h && b.x + b.w < all.x + all.w, true)
    MonitorGetWorkArea(1, &left, &top, &right, &bottom)
    Expect("a janela cabe na tela [" all.w "x" all.h " em " right - left "x" bottom - top "]", all.w <= right - left && all.h <= bottom - top, true)
    first := SendMessage(0xCE, 0, 0, news), Expect("o texto começa do alto", first, 0)   ; EM_GETFIRSTVISIBLELINE
    SettingsFields["Atualizar"].Focus(), Key(0x09), Expect("Tab: do botão para o que mudou", ControlGetFocus(SettingsWindow), news.Hwnd)
    Expect("e continua no alto", SendMessage(0xCE, 0, 0, news), 0), Key(0x22), Expect("Page Down: rola o texto", SendMessage(0xCE, 0, 0, news) > 0, true)
    TakePhoto(A_Args[1] "\rolado.png")
    was := news.Text, PostMessage(0x102, 0x41, 1, news), Sleep(100), Expect("não dá para escrever nele", news.Text == was, true)
}

; Setas entre as opções, espaço nas caixas e Tab para sair do grupo
CheckKeyboard() {
    SettingsFields["window blue"].Focus(), Key(0x25)   ; left: the one before
    Expect("seta: marca a opção vizinha", SettingsFields["window violet"].Value " " SettingsFields["window blue"].Value, "1 0")
    Expect("seta: o foco vai junto", ControlGetFocus(SettingsWindow), SettingsFields["window violet"].Hwnd)
    Expect("seta: a cor vale na hora", SettingsLook.window, "violet")
    Key(0x09), Expect("Tab: sai para o grupo do fundo", ControlGetFocus(SettingsWindow), SettingsFields["ground white"].Hwnd)
    SettingsFields["LigarVoz"].Focus(), Key(0x20)
    Expect("espaço: marca a caixa", SettingsFields["LigarVoz"].Value, 1)
    TakePhoto(A_Args[1] "\foco-na-caixa.png"), b := Place(SettingsFields["LigarVoz"]), ring := 0
    loop AppWindow.Px(24)
        ring += Dot(b.x + A_Index - 1, b.y + b.h // 2) = SettingsWindow.colors.focus
    Expect("foco e marca à vista na caixa", ring > 0, true)
    Key(0x20), Expect("espaço: desmarca", SettingsFields["LigarVoz"].Value, 0)
    SettingsFields["window violet"].Value := 0, SettingsFields["window blue"].Value := 1, TryLook()
}
Key(code) {
    PostMessage(0x100, code, 1, ControlGetFocus(SettingsWindow)), PostMessage(0x101, code, 0xC0000001, ControlGetFocus(SettingsWindow)), Sleep(250)
}

; Nome, papel e estado, pela interface que os leitores de tela usam. Papel 45: opção; 44: caixa de marcar
CheckReader() {
    DllCall("LoadLibrary", "str", "oleacc", "ptr")   ; DllCall frees what it loads, and the objects below live in it
    id := Buffer(16), DllCall("ole32\CLSIDFromString", "str", "{618736E0-3C3D-11CF-810C-00AA00389B71}", "ptr", id)
    if Sides[1][1] = "Versao" {
        ShowSide("Versao")
        if !DllCall("oleacc\AccessibleObjectFromWindow", "ptr", SettingsFields["Mudancas"].Hwnd, "uint", 0xFFFFFFFC, "ptr", id, "ptr*", &found := 0)
            reader := ComValue(9, found), Expect("leitor de tela: o que mudou", reader.accName(0) ", papel " reader.accRole(0) ", só leitura " (reader.accState(0) & 0x40 ? 1 : 0), "O que mudou, papel 42, só leitura 1")
        ShowSide("Cores")
    }
    for item in [["window blue", "Azul", 45, 1], ["window violet", "Violeta", 45, 0], ["HologramaAparte", "Outra cor no holograma", 44, 1], ["Iniciar", "Iniciar com o Windows", 44, 0]] {
        said := "sem resposta", FileAppend("perguntando: " item[2] "`n", "*", "UTF-8")
        if !DllCall("oleacc\AccessibleObjectFromWindow", "ptr", SettingsFields[item[1]].Hwnd, "uint", 0xFFFFFFFC, "ptr", id, "ptr*", &found := 0)
            reader := ComValue(9, found), said := reader.accName(0) ", papel " reader.accRole(0) ", marcada " (reader.accState(0) & 0x10 ? 1 : 0)
        Expect("leitor de tela: " item[2], said, item[2] ", papel " item[3] ", marcada " item[4])
    }
}

Place(control) {
    WinGetPos(&x, &y, &w, &h, control)
    return {x: x, y: y, w: w, h: h}
}

; A janela como está na tela, com um pouco em volta, guardada em PNG
TakePhoto(path) {
    global Photo
    WinGetPos(&x, &y, &w, &h, SettingsWindow), x -= 20, y -= 20, w += 40, h += 40
    info := Buffer(40, 0), NumPut("uint", 40, "int", w, "int", -h, "ushort", 1, "ushort", 32, info)
    screen := DllCall("GetDC", "ptr", 0, "ptr"), hdc := DllCall("CreateCompatibleDC", "ptr", screen, "ptr")
    bitmap := DllCall("CreateDIBSection", "ptr", screen, "ptr", info, "uint", 0, "ptr*", &bits := 0, "ptr", 0, "uint", 0, "ptr")
    old := DllCall("SelectObject", "ptr", hdc, "ptr", bitmap, "ptr")
    DllCall("BitBlt", "ptr", hdc, "int", 0, "int", 0, "int", w, "int", h, "ptr", screen, "int", x, "int", y, "uint", 0xCC0020)
    copy := Buffer(4 * w * h), DllCall("RtlMoveMemory", "ptr", copy, "ptr", bits, "uptr", 4 * w * h), Photo := {bits: copy, x: x, y: y, w: w, h: h}
    DllCall("gdiplus\GdipCreateBitmapFromHBITMAP", "ptr", bitmap, "ptr", 0, "ptr*", &image := 0)
    DllCall("ole32\CLSIDFromString", "str", "{557CF406-1A04-11D3-9A73-0000F81EF32E}", "ptr", png := Buffer(16))
    DllCall("gdiplus\GdipSaveImageToFile", "ptr", image, "wstr", path, "ptr", png, "ptr", 0), DllCall("gdiplus\GdipDisposeImage", "ptr", image)
    DllCall("SelectObject", "ptr", hdc, "ptr", old), DllCall("DeleteObject", "ptr", bitmap), DllCall("DeleteDC", "ptr", hdc), DllCall("ReleaseDC", "ptr", 0, "ptr", screen)
}
Dot(x, y) => NumGet(Photo.bits, 4 * ((y - Photo.y) * Photo.w + x - Photo.x), "uint") & 0xFFFFFF
