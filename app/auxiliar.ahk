#Requires AutoHotkey v2.0 64-bit
#SingleInstance Off
#NoTrayIcon

; auxiliar: o trabalho do atalho Win+Alt+C, num processo separado e sem ícone. Quem o abre é o principal.ahk.
; Mexe no app do Claude (janela, cliques, área de transferência); se falhar ou travar, o principal continua.
; Também é quem baixa a atualização, a pedido do principal, sem mexer em mais nada.
;   auxiliar abrir         traz a Central para a frente, ou a cria
;   auxiliar abrir voz     idem, e liga a voz se não houver chamada em andamento
;   auxiliar abrir ... novo   idem, sem perguntar se pode criar: a pessoa acabou de dizer que sim
;   auxiliar abrir ... aviso=N   idem, e conta à janela N, do principal, o que o holograma deve mostrar
;   auxiliar baixar ...    baixa o instalador ou o que mudou numa versão (baixar.ahk, com os códigos de saída dela)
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
#Include "janela-pergunta.ahk"
#Include "passos.ahk"
#Include "atalho.ahk"
#Include "baixar.ahk"

if A_Args.Length && A_Args[1] = "baixar"
    ExitApp(DownloadTask(A_Args))
; Um de cada vez no app do Claude; quem baixa não conta
HelperMutex := DllCall("CreateMutex", "ptr", 0, "int", 0, "str", "Local\" ProductExe "-auxiliar", "ptr")
if A_LastError = 183   ; ERROR_ALREADY_EXISTS
    ExitApp(0)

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
CentralScreenGuard := HelperOutOfCaptures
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
                    AskPerson("A sua Central está pronta", (voice ? "A voz já está ligada: pode falar." : "Para falar com ela, clique no botão de voz, à direita do campo de mensagem.")
                        . "`n`nDaqui em diante, Win+Alt+C abre essa mesma sessão." (ready = "pronta" ? "" : "`n`n" ready), [["Entendi", "Yes"]], {seconds: 60})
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
    Copied(ok) => ok ? "Copiado" : "Não copiou"
    buttons := [["Tentar de novo", "again"], ["Copiar diagnóstico", () => Copied(CopyDiagnostic())], ["Fechar", ""]]
    if withInstructions
        buttons.InsertAt(2, ["Copiar as instruções", () => Copied(HelperCopyPrompt())])
    return AskPerson(CentralByHand() ? "Não criei a Central" : "Parei antes de terminar", text, buttons, {trouble: true}) = "again"
}

; O principal cuida do holograma; estes números são os do ShowWork, no holograma.ahk.
; phrase: o número do que a pílula escreve (passos.ahk); 0 mantém o que estava.
CentralTellHologram(what, phrase := 0) {
    if HologramWindow
        try PostMessage(0x8011, Map("trabalhando", 1, "pessoa", 2, "pronto", 3, "parou", 4)[what], phrase, , HologramWindow)   ; the number itself: "ahk_id" would not find that hidden window
}

; Tira o holograma e a faixa da tela lida; se este processo morrer, o principal os põe de volta.
HelperOutOfCaptures(on) {
    answer := 0
    if HologramWindow
        try answer := SendMessage(0x8012, on, 0, , HologramWindow, , , , 1000)   ; holograma.ahk, HelperReads. 2: it was in the captures until now
    changed := CentralBanner("ler", on)
    if on && (answer = 2 || changed)
        loop 3
            DllCall("dwmapi\DwmFlush")
}

; Faixa no pé da tela enquanto a Central é criada. O clique passa por ela e as leituras de tela não a veem.
CentralBanner(on, reading := false) {
    static window := 0
    if on = "ler" {
        if !window
            return false
        window.OutOfCaptures(reading)
        return true
    }
    if window
        window.Destroy(), window := 0
    if !on
        return
    window := AppWindow("", {topmost: true, passive: true})
    window.MarginX := 22, window.MarginY := 10
    window.Font("s12 w400")
    window.AddText(, "Criando a sua Central. Não mexa no mouse nem no teclado até o aviso.")
    WinSetTransparent(255, window)   ; a layered window, so the click goes through
    MonitorGetWorkArea(, , , , &bottom)
    window.Show("NoActivate xCenter y" bottom - AppWindow.Px(76))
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
    TellTrouble("Parei antes de terminar", "Algo inesperado aconteceu.`n`nPara mandar a quem puder ajudar, clique com o botão direito no ícone do "
        . ProductName " e escolha Copiar diagnóstico.")
    ExitApp(1)
}
