#Requires AutoHotkey v2.0 64-bit
#SingleInstance Force
Persistent

; principal: o programa com ícone perto do relógio. Junta o atalho Win+Alt+C, o holograma e a configuração.
; O trabalho do atalho roda no auxiliar.ahk, em outro processo: uma falha lá não fecha este.
; Avisos e erros ficam em registro.log, na pasta de dados (%LOCALAPPDATA%\<PastaDados do produto.ini>).

global VoiceItem := "Ligar a voz ao abrir a Central", StartItem := "Iniciar com o Windows"
global ShortcutItem := "Abrir a Central`tWin+Alt+C"
global OldShortcutOpen := false
global HelperHandle := 0       ; process handle while the helper works
global StartKey := "HKCU\Software\Microsoft\Windows\CurrentVersion\Run"

#Include "produto.ahk"
#Include "configuracao.ahk"
if imported := ImportOldFiles()   ; before the hologram reads its choices
    SetTimer(() => Log("Aproveitado do Holograma de teste: " imported), -1)
#Include "diagnostico.ahk"
#Include "medidor.ahk"
#Include "holograma.ahk"
#Include "janela-configuracao.ahk"

Hotkey("#!c", OpenCentral, "Off")
WatchOldShortcut()
SetTimer(WatchOldShortcut, 5000)
if problem := CentralConfigProblem() {
    Log("Falta configurar: " problem)
    ShowSettings()
} else
    Log("Configuração conferida")

; ============================== BANDEJA ==============================

CopyDiagnosticFromTray(*) {
    TrayTip(CopyDiagnostic() ? "Diagnóstico copiado. Cole onde quiser enviar." : "Não consegui copiar. Tente de novo.", ProductName, 1)
}

; Called by BuildTray (holograma.ahk), above the hologram's own items.
AddProgramItems() {
    A_TrayMenu.Add(ShortcutItem, OpenCentral)
    A_TrayMenu.Add(VoiceItem, ToggleVoice)
    A_TrayMenu.Add()
    A_TrayMenu.Add("Configurar…", ShowSettings)
    A_TrayMenu.Add(StartItem, ToggleStart)
    A_TrayMenu.Add("Copiar diagnóstico", CopyDiagnosticFromTray)
    A_TrayMenu.Add()
    MarkProgramItems()
}

MarkProgramItems() {
    A_TrayMenu.%CentralOption("LigarVoz") ? "Check" : "Uncheck"%(VoiceItem)
    A_TrayMenu.%StartsWithWindows() ? "Check" : "Uncheck"%(StartItem)
}

ToggleVoice(*) {
    CentralSetOption("LigarVoz", !CentralOption("LigarVoz"))
    MarkProgramItems()
}

ToggleStart(*) {
    SetStartWithWindows(!StartsWithWindows())
    MarkProgramItems()
}

; ============================== INICIAR COM O WINDOWS ==============================
; Só para este usuário, na lista que o próprio Windows mostra em Configurações > Aplicativos > Inicialização.

StartCommand() => A_IsCompiled ? '"' A_ScriptFullPath '"' : '"' A_AhkPath '" "' A_ScriptFullPath '"'

StartsWithWindows() => RegRead(StartKey, ProductExe, "") = StartCommand()

SetStartWithWindows(on) {
    try {
        if on
            RegWrite(StartCommand(), "REG_SZ", StartKey, ProductExe)
        else if RegRead(StartKey, ProductExe, "") != ""
            RegDelete(StartKey, ProductExe)
    } catch as err
        Log("Iniciar com o Windows não gravado: " err.Message)
}

; ============================== ATALHO ==============================

; agreed: the person just said yes to creating it, on the first-time window.
OpenCentral(agreed := "", *) {
    global HelperHandle
    if HelperHandle
        return Log("Atalho ignorado: o anterior ainda está trabalhando")
    if problem := CentralConfigProblem() {
        Log("Falta configurar: " problem)
        return ShowSettings()
    }
    StartWork()
    try Run(HelperCommand() " abrir" (CentralOption("LigarVoz") ? " voz" : "") (agreed == true ? " novo" : "") " aviso=" A_ScriptHwnd, A_ScriptDir, , &pid)
    catch as err {
        EndWork(false)
        Log("Auxiliar não abriu: " err.Message)
        return MsgBox("Não consegui abrir a parte que cuida da Central.`n`n" err.Message, ProductName, "Icon!")
    }
    DllCall("AllowSetForegroundWindow", "uint", pid)
    HelperHandle := DllCall("OpenProcess", "uint", 0x101000, "int", 0, "uint", pid, "ptr")   ; query, wait
    Log("Auxiliar aberto")
    SetTimer(WatchHelper, 300)
}

HelperCommand() {
    if A_IsCompiled
        return '"' A_ScriptDir "\" ProductExe '-auxiliar.exe"'
    return '"' A_AhkPath '" "' A_ScriptDir '\auxiliar.ahk"'
}

; The helper shows its own messages; here only a crash is news.
WatchHelper() {
    global HelperHandle
    if HelperHandle && DllCall("WaitForSingleObject", "ptr", HelperHandle, "uint", 0, "uint") = 258   ; still running
        return
    SetTimer(WatchHelper, 0)
    code := -1
    if HelperHandle
        DllCall("GetExitCodeProcess", "ptr", HelperHandle, "uint*", &code), DllCall("CloseHandle", "ptr", HelperHandle)
    HelperHandle := 0
    EndWork(code = 0)   ; it already told so, unless it died
    Log("Auxiliar terminou, código " code)
    if code < 0 || code > 2
        TrayTip("A parte que abre a Central parou sozinha. Tente o atalho de novo.", ProductName, 2)
}

; An old test version of the shortcut answers to the same keys: with it open, ours stays off.
WatchOldShortcut() {
    global OldShortcutOpen
    static first := true
    hidden := DetectHiddenWindows(true), matching := SetTitleMatchMode(2)
    open := !!WinExist("\central-voz.ahk ahk_class AutoHotkey")
    DetectHiddenWindows(hidden), SetTitleMatchMode(matching)
    if open = OldShortcutOpen && !first
        return
    first := false, OldShortcutOpen := open
    Hotkey("#!c", open ? "Off" : "On")
    Log("Atalho Win+Alt+C " (open ? "desligado: um atalho de teste antigo está aberto" : "ligado"))
    if open
        SetTimer(WarnOldShortcut, -1)
}

WarnOldShortcut() {
    MsgBox("Um atalho de teste antigo está aberto e usa as mesmas teclas, Win+Alt+C.`n`n"
        . "Para usar o do " ProductName ", clique com o botão direito no ícone verde com um H, perto do relógio, e escolha Exit. "
        . "O atalho daqui liga sozinho em alguns segundos.", ProductName, "Icon!")
}
