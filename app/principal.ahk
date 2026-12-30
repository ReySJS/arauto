#Requires AutoHotkey v2.0 64-bit
#SingleInstance Force
Persistent

; principal: o programa com ícone perto do relógio. Junta o atalho Win+Alt+C, o holograma e a configuração.
; O trabalho do atalho roda no auxiliar.ahk, em outro processo: uma falha lá não fecha este.
; Avisos e erros ficam em registro.log, na pasta de dados (%LOCALAPPDATA%\<PastaDados do produto.ini>).

global HelperHandle := 0       ; process handle while the helper works
global NotifyAction := 0
global UpdateOffered := ""     ; version offered in the menu
global StartKey := "HKCU\Software\Microsoft\Windows\CurrentVersion\Run"

#Include "produto.ahk"
#Include "configuracao.ahk"
#Include "diagnostico.ahk"
#Include "medidor.ahk"
#Include "passos.ahk"
#Include "janela-menu.ahk"
#Include "barra.ahk"
#Include "holograma.ahk"
#Include "janela-pergunta.ahk"
#Include "janela-configuracao.ahk"
#Include "atualizacao.ahk"
#Include "atualizar.ahk"

Hotkey("#!c", OpenCentral)
Log("Atalho Win+Alt+C ligado")
OnMessage(0x404, NotifyClicked)
UpdateResume(), UpdateStart()
if problem := CentralConfigProblem() {
    Log("Falta configurar: " problem)
    ShowSettings()
} else
    Log("Configuração conferida")

; ============================== BANDEJA ==============================

CopyDiagnosticFromTray(*) {
    Notify(CopyDiagnostic() ? "Diagnóstico copiado. Cole onde quiser enviar." : "Não consegui copiar. Tente de novo.")
}

; O menu do programa, onde está o mouse. No ícone, usado pelo teclado, é o ícone que diz onde.
OpenMenu(fromIcon := false) {
    StopMoving()
    DllCall("GetCursorPos", "ptr", point := Buffer(8)), x := NumGet(point, 0, "int"), y := NumGet(point, 4, "int")
    if fromIcon {
        icon := Buffer(40, 0), NumPut("uint", 40, icon), NumPut("ptr", A_ScriptHwnd, "uint", 0x404, icon, 8), box := Buffer(16, 0)
        if !DllCall("shell32\Shell_NotifyIconGetRect", "ptr", icon, "ptr", box) && !DllCall("PtInRect", "ptr", box, "int64", x & 0xFFFFFFFF | y << 32)
            x := NumGet(box, 0, "int"), y := NumGet(box, 4, "int")
    }
    MenuWindow.Popup(ProgramItems(), x, y)
}

ProgramItems() {
    items := UpdateOffered = "" ? [] : [{text: "Atualizar para a versão " UpdateOffered, run: UpdateNow}, ""]
    items.Push({text: "Abrir a Central", hint: "Win+Alt+C", run: OpenCentral},
        {text: "Ligar a voz ao abrir a Central", run: () => CentralSetOption("LigarVoz", !CentralOption("LigarVoz")), on: CentralOption("LigarVoz")}, "")
    items.Push(HologramItems()*)   ; holograma.ahk
    items.Push("", {text: "Configurar…", run: ShowSettings},
        {text: "Iniciar com o Windows", run: () => SetStartWithWindows(!StartsWithWindows()), on: StartsWithWindows()},
        {text: "Medidores de som", run: ToggleDiagnostics, on: !!Diag},
        {text: "Copiar diagnóstico", run: CopyDiagnosticFromTray}, "",
        {text: "Sair", run: () => ExitApp()})
    return items
}

; O item da versão nova, no alto do menu; "" o tira.
UpdateMenu(version) {
    global UpdateOffered := version
}

; Uma vez por versão.
UpdateTell(version) => Notify("Versão " version " disponível. Clique aqui para atualizar, ou veja o que mudou em Configurar.", UpdateNow)

; O que a atualização tem a dizer, numa janela. trouble: não deu, e a página da versão é a saída.
UpdateSay(title, text, trouble := false) {
    buttons := trouble ? [["Abrir a página", "page"], ["Fechar", ""]] : [["Entendi", ""]]
    if AskPerson(title, text, buttons, {trouble: trouble, safe: buttons.Length, owner: SettingsWindow}) = "page"
        UpdateOpenPage()
}

; Aviso perto do relógio. action: o que o clique nele faz; só o do último aviso vale.
Notify(text, action := 0, icon := 1) {
    global NotifyAction := action
    TrayTip(text, ProductName, icon)
}

NotifyClicked(wParam, lParam, *) {
    global NotifyAction
    switch lParam & 0xFFFF {
        case 0x205: return (SetTimer(() => OpenMenu(true), -1), 0)   ; WM_RBUTTONUP on the icon
        case 0x203: return (SetTimer(ToggleVisible, -1), 0)          ; double click
    }
    if (lParam & 0xFFFF) = 0x405 && action := NotifyAction   ; NIN_BALLOONUSERCLICK
        NotifyAction := 0, SetTimer(action, -10)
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
    if UpdatePhase = "instalando"
        return Log("Atalho ignorado: o " ProductName " está sendo atualizado")
    if problem := CentralConfigProblem() {
        Log("Falta configurar: " problem)
        return ShowSettings()
    }
    StartWork()
    try Run(HelperCommand() " abrir" (CentralOption("LigarVoz") ? " voz" : "") (agreed == true ? " novo" : "") " aviso=" A_ScriptHwnd, A_ScriptDir, , &pid)
    catch as err {
        EndWork(false)
        Log("Auxiliar não abriu: " err.Message)
        return AskPerson("Não abriu", "Não consegui abrir a parte que cuida da Central.`n`n" err.Message, [["Fechar", ""]], {trouble: true})
    }
    DllCall("AllowSetForegroundWindow", "uint", pid)
    HelperHandle := DllCall("OpenProcess", "uint", 0x101000, "int", 0, "uint", pid, "ptr")   ; query, wait
    Log("Auxiliar aberto")
    SetTimer(WatchHelper, 300)
}

; O instalador só troca a cópia que ele mesmo pôs; uma pasta solta (dos zips) a pessoa troca à mão.
FromInstaller() => A_IsCompiled && FileExist(A_ScriptDir "\unins*.exe") != ""

; A Central está sendo aberta ou criada?
HelperBusy() => !!HelperHandle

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
        Notify("A parte que abre a Central parou sozinha. Tente o atalho de novo.", , 2)
}
