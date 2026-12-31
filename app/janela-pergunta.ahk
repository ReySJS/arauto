#Requires AutoHotkey v2.0 64-bit

; janela-pergunta: a janela das perguntas e dos avisos do programa, no lugar das caixas padrão do Windows. Sem som e sem
; ícone de alerta. Usada pelo principal.ahk e pelo auxiliar.ahk; a aparência é a da janela-visual.ahk.

#Include "janela-visual.ahk"

; Mostra a pergunta e espera. buttons: [[texto, valor], ...], na ordem da tela; no lugar do valor, uma função que faz algo
; e devolve o texto novo do botão, com a janela aberta. Devolve o valor escolhido; fechar ou Esc é sempre o último botão.
; settings, todos opcionais: safe (qual botão o Enter aciona, 1 se faltar), seconds (fecha sozinha), owner (janela dona, que
; fica travada enquanto isso) e trouble (algo deu errado: uma exclamação ao lado do título).
AskPerson(title, text, buttons, settings := {}) {
    answer := buttons[buttons.Length][2], owner := settings.HasOwnProp("owner") ? settings.owner : 0
    window := AppWindow((ProductName = "" ? "" : ProductName ": ") title, {topmost: true, owner: owner}), widths := [], wide := -10
    for button in buttons
        widths.Push(window.ButtonWidth(button[1])), wide += widths[A_Index] + 10
    wide := Max(480, wide)
    window.Heading(title, wide, settings.HasOwnProp("trouble") && settings.trouble)
    window.AddText("xm y+16 w" wide, AppWindow.Literal(text))
    for button in buttons {
        control := window.Button(A_Index = 1 ? "xm y+24" : "x+10 yp", button[1], Chosen.Bind(button[2]), A_Index = 1, widths[A_Index])
        if A_Index = (settings.HasOwnProp("safe") ? settings.safe : 1)
            control.Opt("+Default"), control.Focus()
    }
    window.OnEvent("Escape", Closing), window.OnEvent("Close", Closing), hwnd := window.Hwnd
    if owner
        owner.Opt("+Disabled")
    window.Show("Center")
    if settings.HasOwnProp("seconds")
        SetTimer((*) => WinExist("ahk_id " hwnd) ? Closing() : 0, -settings.seconds * 1000)
    WinWaitClose(hwnd)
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

; Uma faixa de uma linha, que o clique atravessa. Quem pede a mostra.
BannerWindow(text) {
    window := AppWindow("", {topmost: true, passive: true})
    window.MarginX := 22, window.MarginY := 10
    window.Font("s12 w400")
    window.AddText(, text)
    WinSetTransparent(255, window)   ; a layered window, so the click goes through
    return window
}

; Um erro que não deixa seguir. Se nem a janela do programa abrir, fica a caixa do Windows.
TellTrouble(title, text) {
    try AskPerson(title, text, [[T("fechar"), ""]], {trouble: true})
    catch
        MsgBox(text, title, "Iconx")
}
