; comum: o que os testes das janelas têm em comum. Junta as janelas Configurar e Sobre sem o resto do programa,
; com uma pasta de dados temporária.

#Warn All, Off
#SingleInstance Off
EnvSet("LOCALAPPDATA", A_Temp "\teste-janelas-" ProcessExist())
try DirDelete(EnvGet("LOCALAPPDATA"), true)   ; left by a run that was stopped
DirCreate(EnvGet("LOCALAPPDATA"))
; Sem isto, um erro abre uma janela que ninguém vê, e o teste só para no prazo
OnError(TestUnexpected)
TestUnexpected(problem, *) {
    FileAppend("FALHOU: erro no teste: " problem.Message " | " problem.What " | " problem.Extra " | " problem.File ":" problem.Line "`n", "*", "UTF-8")
    ExitApp(2)
}
OnExit((*) => DirDelete(EnvGet("LOCALAPPDATA"), true))
#Include "produto.ahk"
#Include "configuracao.ahk"
#Include "diagnostico.ahk"
#Include "janela-pergunta.ahk"
#Include "janela-configuracao.ahk"
#Include *i janela-sobre.ahk
#Include *i atualizacao.ahk
#Include *i atualizar.ahk
; Os testes falam português, seja qual for o Windows em que rodam. As versões antes da 0.1.9 só falam português.
try %"UseLanguage"%("pt")
Log(text) => 0
StartsWithWindows() => false
SetStartWithWindows(on) => 0
MarkProgramItems() => 0
OpenCentral(*) => 0
SendColor(key := "") => 0
RetellHologram() => 0
UseLook(look) => SaveLook(look)
ToggleDiagnostics(*) => 0
; O holograma de mentira: o que está gravado, o que está à mostra e o que foi pedido a ele
global Kept := {place: "taskbar", side: "right", words: true, voice: true, body: "none", border: false, see: false, size: "normal"}, Seen := Kept.Clone(), Asked := ""
HologramChoices() => Kept.Clone()
HologramLoose() => "bottom-right"
HologramFactory() => {place: "taskbar", side: "right", words: true, voice: true, body: "none", border: false, see: false, size: "normal"}
HologramApply(choices, save := true) {
    global Seen := choices.Clone(), Kept := save ? choices.Clone() : Kept, Asked .= save ? "gravar " : "mostrar "
}
HologramSaved() {
    global Seen := Kept.Clone(), Asked .= "voltar "
}
global Told := [], Said := [], Noted := [], Busy := false, InMenu := "", Bad := 0
UpdateTell(version) => Told.Push(version)
UpdateSay(title, text, trouble := false) => Said.Push(title ". " text)
Notify(text, action := 0, icon := 1) => Noted.Push(text)
HelperBusy() => Busy is Func ? Busy() : Busy
FromInstaller() => true
; Quem baixa nos testes: o mesmo código, com os endereços deste computador
HelperCommand() => '"' A_AhkPath '" /ErrorStdOut=UTF-8 "' A_ScriptDir '\baixador.ahk"'
UpdateMenu(version) {
    global InMenu := version
}

Expect(what, got, wanted) {
    global Bad += got != wanted
    FileAppend((got = wanted ? "ok: " what : "FALHOU: " what ": veio [" got "], esperava [" wanted "]") "`n", "*", "UTF-8")
}

; Aperta um botão, com a janela na frente ou não: o Windows pode ignorar o BM_CLICK numa janela inativa, e os testes rodam juntos.
Press(button) => SendMessage(0x111, DllCall("GetDlgCtrlID", "ptr", button), button, , DllCall("GetParent", "ptr", button, "ptr"))   ; WM_COMMAND, BN_CLICKED
