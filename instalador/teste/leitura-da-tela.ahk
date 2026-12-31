#Requires AutoHotkey v2.0 64-bit

; Confere que cada leitura tira o programa da tela uma vez só e o põe de volta, mesmo se falhar.

#Warn All, Off
#Include "produto.ahk"
#Include "botoes.ahk"
global Bad := 0, Calls := ""
CentralNote(key, parts*) => 0
CentralScreenGuard := Hold
Hold(on) {
    global Calls .= on ? "+" : "-"
}
Expect(what, wanted) {
    global Bad += Calls != wanted, Calls
    FileAppend((Calls = wanted ? "ok: " what : "FALHOU: " what ": veio [" Calls "], esperava [" wanted "]") "`n", "*", "UTF-8"), Calls := ""
}
finder := CentralScreenFinder(), window := Gui("-Caption"), window.BackColor := SubStr(CentralSendColor, -6), window.Show("x100 y100 w300 h200"), Sleep(300)
CentralCopyArea(100, 100, 20, 20), Expect("foto de um pedaço", "+-")
finder.Send(window.Hwnd, {x: 200, y: 200}), Expect("botão de enviar, com fotos por dentro", "+-")
finder.Voice(window.Hwnd), Expect("recorte", "+-")
CentralImgVoz := "nao-e-imagem.txt", CentralImgDir := A_Temp, FileAppend("x", A_Temp "\nao-e-imagem.txt")
try finder.Image(CentralImgVoz, window.Hwnd, "all")
Calls := StrReplace(Calls, "+-"), Expect("recorte que não abre", "")
ExitApp(Bad ? 1 : 0)
