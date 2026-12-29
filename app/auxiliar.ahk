#Requires AutoHotkey v2.0 64-bit
#SingleInstance Ignore
#NoTrayIcon

; auxiliar: o trabalho do atalho Win+Alt+C, num processo separado e sem ícone. Quem o abre é o principal.ahk.
; Mexe no app do Claude (janela, cliques, área de transferência); se falhar ou travar, o principal continua.
;   auxiliar abrir         traz a Central para a frente, ou a cria
;   auxiliar abrir voz     idem, e liga a voz se não houver chamada em andamento
;   auxiliar abrir ... novo   idem, sem perguntar se pode criar: a pessoa acabou de dizer que sim
;   auxiliar abrir ... aviso=N   idem, e conta à janela N, do principal, o que o holograma deve mostrar
;   auxiliar conferir      só confere os arquivos do programa e a configuração
; Saída: 0 pronto, 1 falhou (o aviso já foi mostrado), 2 a pessoa não quis criar a Central.
; O registro de cada passo fica em auxiliar.log e ultimo-passo.ini, na pasta de dados.

#Include "produto.ahk"
#Include "configuracao.ahk"
#Include "diagnostico.ahk"
#Include "medidor.ahk"
#Include "botoes.ahk"
#Include "acessibilidade.ahk"
#Include "lista.ahk"
#Include "atalho.ahk"

global CentralLogFile := ProductData "\auxiliar.log"
global CentralFinder := CentralAccessibilityFinder()
DllCall("SetThreadDpiAwarenessContext", "ptr", -4, "ptr")   ; real pixels on every monitor, as UI Automation reports
OnError(HelperUnexpected)
try FileDelete(CentralLogFile)
options := " "
for arg in A_Args
    options .= arg " "
CentralAgreed := !!InStr(options, " novo ")
global HologramWindow := RegExMatch(options, " aviso=(\d+) ", &notify) ? Integer(notify[1]) : 0
loop
    exitCode := HelperRun(A_Args.Length ? A_Args[1] : "", !!InStr(options, " voz "))
until exitCode >= 0   ; -1: the person asked to try again
ExitApp(exitCode)

HelperRun(task, voice) {
    try {
        switch task {
            case "abrir":
                hwnd := CentralShow(HelperInCall), ready := CentralCreated
                if hwnd && voice
                    CentralLog("Voz: " CentralStartVoice(hwnd, HelperInCall))
                CentralTrail(hwnd ? "Pronto" : "A pessoa não quis criar")
                CentralTellHologram(hwnd ? "pronto" : "parou")
                if ready != ""   ; closes by itself, so it never holds the shortcut
                    MsgBox(ready "`n`n" (voice ? "A voz já está ligada: pode falar." : "Para falar com ela, clique no botão de voz, à direita do campo de mensagem.")
                        . "`n`nDaqui em diante, Win+Alt+C abre essa mesma sessão.", ProductName, "Iconi T60")
                return hwnd ? 0 : 2
            case "conferir":
                CentralPreflight()
                CentralLoadConfig()
                CentralLog("Arquivos e configuração conferidos")
                return 0
            default:
                throw Error("Este programa é aberto pelo " ProductName ". Abra o " ProductName ".")
        }
    } catch as err {
        CentralLog("ERRO: " StrReplace(err.Message, "`n", " "))
        if task = "conferir"
            return 1
        CentralTrail("Falhou", err.Line)
        if claude := WinExist(CentralAppWin)
            CentralFinder.NoteNames(claude, "na_falha")
        CentralTellHologram("parou")
        if !HelperNotice(CentralFailureText(err), CentralByHand())
            return 1
        CentralTellHologram("trabalhando")
        return -1
    }
}

; O aviso de falha. Os botões de copiar deixam a janela aberta. Devolve true para tentar de novo.
HelperNotice(text, withInstructions) {
    again := false
    window := Gui("+AlwaysOnTop -MinimizeBox", ProductName)
    window.SetFont("s10", "Segoe UI")
    window.MarginX := 20, window.MarginY := 16
    window.AddText("w470", text)
    button := window.AddButton("xm y+18 h30 Default", "Tentar de novo")
    button.OnEvent("Click", (*) => (again := true, window.Destroy()))
    if withInstructions
        window.AddButton("x+8 hp", "Copiar as instruções").OnEvent("Click", (b, *) => Copied(b, HelperCopyPrompt()))
    window.AddButton("x+8 hp", "Copiar diagnóstico").OnEvent("Click", (b, *) => Copied(b, CopyDiagnostic()))
    window.AddButton("x+8 hp", "Fechar").OnEvent("Click", (*) => window.Destroy())
    window.OnEvent("Escape", (*) => window.Destroy())
    window.Show(), hwnd := window.Hwnd
    WinWaitClose(hwnd)
    return again

    Copied(b, ok) => b.Text := ok ? "Copiado" : "Não copiou"
}

; O principal cuida do holograma; estes números são os do ShowWork, no holograma.ahk.
CentralTellHologram(what) {
    if HologramWindow
        try PostMessage(0x8011, Map("trabalhando", 1, "pessoa", 2, "pronto", 3, "parou", 4)[what], 0, , "ahk_id " HologramWindow)
}

; Faixa no pé da tela enquanto a Central é criada. O clique passa por ela e as leituras de tela não a veem.
CentralBanner(on) {
    static window := 0
    if window
        window.Destroy(), window := 0
    if !on
        return
    window := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x08080020")
    window.BackColor := "1F2430", window.MarginX := 24, window.MarginY := 12
    window.SetFont("s12 cFFFFFF", "Segoe UI")
    window.AddText(, "Criando a sua Central. Não mexa no mouse nem no teclado até o aviso.")
    DllCall("SetWindowDisplayAffinity", "ptr", window.Hwnd, "uint", 0x11)   ; WDA_EXCLUDEFROMCAPTURE
    WinSetTransparent(235, window)   ; a layered window, so the click goes through
    MonitorGetWorkArea(, , , , &bottom)
    window.Show("NoActivate xCenter y" bottom - 70)
}

HelperCopyPrompt() {
    try {
        CentralPutClipboard(CentralReadPrompt())
        return true
    }
    return false
}

; Alguma chamada em andamento no app do Claude? Se os medidores do Windows não responderem, erro.
HelperInCall() {
    static meters := VoiceMeters()
    meters.Scan()
    if meters.InCall
        return true
    if meters.lastError != ""
        throw Error("Não consegui saber se já há uma chamada de voz, então não cliquei em nada. Ligue a voz pelo app.")
    return false
}

CentralLog(text) {
    try FileAppend(FormatTime(, "yyyy-MM-dd HH:mm:ss") "  " text "`n", CentralLogFile, "UTF-8")
}

HelperUnexpected(err, mode) {
    CentralLog("ERRO inesperado: " err.Message " (linha " err.Line ")")
    CentralTrail("Erro inesperado", err.Line)
    CentralTellHologram("parou")
    MsgBox("Algo inesperado aconteceu e parei antes de terminar.`n`nPara mandar a quem puder ajudar, clique com o botão direito no ícone do "
        . ProductName " e escolha Copiar diagnóstico.", ProductName, "Iconx")
    ExitApp(1)
}
