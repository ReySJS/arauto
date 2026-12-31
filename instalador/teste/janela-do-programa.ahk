#Requires AutoHotkey v2.0 64-bit
#NoTrayIcon
#SingleInstance Off

; Ajuda do atualizar-de-verdade.py. Argumentos: caminho do .exe instalado e, se quiser, uma ação:
;   aviso           o clique no aviso perto do relógio, como o Windows o conta ao programa
;   atualizar       o clique em "Atualizar agora" (ou "Update now"), na janela Sobre que o aviso abriu
;   sobre           escreve também os textos da janela Sobre, já aberta pelo aviso
;   atalho          aperta Win+Alt+C
;   prender <arq>   segura um arquivo sem deixar apagar, até ser morto ou por 5 min. O instalador pede ao Windows que feche quem
;                   usa os arquivos (CloseApplications): aqui a resposta é não, como a de um antivírus
; Escreve: processo do programa (0 se fechado) e versão do arquivo.

if A_Args.Length > 2 && A_Args[2] = "prender" {
    OnMessage(0x11, (*) => 0), OnExit((*) => Held)   ; WM_QUERYENDSESSION
    Held := 1, locked := FileOpen(A_Args[3], "r -d"), Sleep(300000), Held := 0
    ExitApp()
}
DetectHiddenWindows(true), SetTitleMatchMode(3)
hwnd := WinExist(A_Args[1] " ahk_class AutoHotkey"), version := ""
try version := FileGetVersion(A_Args[1])
if hwnd && A_Args.Length > 1 && A_Args[2] = "aviso"
    PostMessage(0x404, 0, 0x405, hwnd)
if hwnd && A_Args.Length > 1 && A_Args[2] = "atalho"
    SendInput("#!c")
about := 0, texts := ""
if hwnd && A_Args.Length > 1 && (A_Args[2] = "atualizar" || A_Args[2] = "sobre") {
    SetTitleMatchMode(2)
    loop 100 {
        for name in [": sobre", ": about"]
            about := about || WinExist(name " ahk_pid " WinGetPID(hwnd))
        if about
            break
        Sleep(200)
    }
    Sleep(500)   ; found as soon as it exists: its buttons may not answer yet
    for control in about ? WinGetControlsHwnd(about) : []
        texts .= "|" ControlGetText(control)
    for control in about ? WinGetControlsHwnd(about) : []
        if WinGetClass(control) = "Button" && ControlGetText(control) ~= "^(Atualizar agora|Update now)$"
            A_Args[2] = "sobre" || PostMessage(0x111, DllCall("GetDlgCtrlID", "ptr", control), control, , about)   ; WM_COMMAND, BN_CLICKED
}
FileAppend((hwnd ? WinGetPID(hwnd) : 0) " " version (A_Args.Length > 1 && A_Args[2] = "sobre" ? StrReplace(texts, "`n", " ") : ""), "*", "UTF-8-RAW")
