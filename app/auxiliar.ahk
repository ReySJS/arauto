#Requires AutoHotkey v2.0 64-bit
#SingleInstance Ignore
#NoTrayIcon

; auxiliar: o trabalho do atalho Win+Alt+C, num processo separado e sem ícone. Quem o abre é o principal.ahk.
; Mexe no app do Claude (janela, cliques, área de transferência); se falhar ou travar, o principal continua.
;   auxiliar abrir         traz a Central para a frente, ou a cria
;   auxiliar abrir voz     idem, e liga a voz se não houver chamada em andamento
;   auxiliar conferir      só confere os arquivos do programa e a configuração
; Saída: 0 pronto, 1 falhou (o aviso já foi mostrado), 2 a pessoa não quis criar a Central.
; O registro de cada passo fica em auxiliar.log, na pasta de dados.

#Include "produto.ahk"
#Include "configuracao.ahk"
#Include "medidor.ahk"
#Include "botoes.ahk"
#Include "acessibilidade.ahk"
#Include "atalho.ahk"

global CentralLogFile := ProductData "\auxiliar.log"
global CentralFinder := CentralAccessibilityFinder()
DllCall("SetThreadDpiAwarenessContext", "ptr", -4, "ptr")   ; real pixels on every monitor, as UI Automation reports
OnError(HelperUnexpected)
try FileDelete(CentralLogFile)
ExitApp(HelperRun(A_Args.Length ? A_Args[1] : "", A_Args.Length > 1 && A_Args[2] = "voz"))

HelperRun(task, voice) {
    try {
        switch task {
            case "abrir":
                hwnd := CentralShow()
                if hwnd && voice
                    CentralLog("Voz: " CentralStartVoice(hwnd, HelperInCall))
                CentralLog(hwnd ? "Pronto" : "Nada foi criado")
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
        if task != "conferir"
            MsgBox(CentralFailureText(err), ProductName, "Icon!")
        return 1
    }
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
    MsgBox("Erro inesperado: " err.Message " (linha " err.Line ")", ProductName, "Iconx")
    ExitApp(1)
}
