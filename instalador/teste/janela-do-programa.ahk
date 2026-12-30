#Requires AutoHotkey v2.0 64-bit
#NoTrayIcon
#SingleInstance Off

; Ajuda do atualizar-de-verdade.py. Argumentos: caminho do .exe instalado e, se quiser, uma ação:
;   aviso           o clique no aviso perto do relógio, como o Windows o conta ao programa
;   prender <arq>   segura um arquivo sem deixar apagar, por 60 s
; Escreve: processo do programa (0 se fechado) e versão do arquivo.

if A_Args.Length > 2 && A_Args[2] = "prender" {
    held := FileOpen(A_Args[3], "r -d"), Sleep(60000)
    ExitApp()
}
DetectHiddenWindows(true), SetTitleMatchMode(3)
hwnd := WinExist(A_Args[1] " ahk_class AutoHotkey"), version := ""
try version := FileGetVersion(A_Args[1])
if hwnd && A_Args.Length > 1 && A_Args[2] = "aviso"
    PostMessage(0x404, 0, 0x405, hwnd)
FileAppend((hwnd ? WinGetPID(hwnd) : 0) " " version, "*")
