#Requires AutoHotkey v2.0 64-bit

; versao-de-teste: o que só vale no instalador de teste, montado antes de publicar (gerar.py --teste N). Quem testa já tem uma
; Central em uso, e ela não pode ser aberta, renomeada nem trocada: aqui o atalho procura e cria outra, com o nome "Central teste PT",
; "EN" ou "ES", conforme o idioma do app, com link e pendência em arquivos próprios e instruções que só pedem para responder.
; Quem liga isto é o TestBuild, do diagnostico.ahk, vazio na versão publicada. O resto do caminho é o mesmo.

; Antes de procurar qualquer coisa: descobre o idioma do app e troca o nome, os arquivos e as instruções. Sem saber o idioma, para.
TestPrepare() {
    global CentralTitle, CentralLinkFile, CentralPendingFile, CentralSettings
    if TestBuild = ""
        return
    if !hwnd := WinExist(CentralAppWin) {
        try Run(CentralNewSessionLink)
        catch
            throw Trouble("sem_app")
        if !hwnd := WinWait(CentralAppWin, , CentralAppTimeout / 1000)
            throw Trouble("app_nao_abriu")
    }
    CentralFocus(hwnd)
    if !CentralFinder.ReadyFor(hwnd)
        CentralFinder.SidebarRow(hwnd, "")   ; no row has an empty title: only for the text on the screen to be read
    if CentralAppLanguage = ""
        throw Trouble("teste_sem_idioma")
    CentralTitle := "Central teste " StrUpper(CentralAppLanguage)
    CentralLinkFile := ProductData "\link-teste-" CentralAppLanguage ".txt", CentralPendingFile := ProductData "\pendente-teste-" CentralAppLanguage ".txt"
    CentralSettings.prompt := TestPrompt()
    CentralLog("Versão de teste: a sessão é a " CentralTitle)
}

; As instruções da sessão de teste, no idioma do app.
TestPrompt() => TextIn(CentralAppLanguage = "" ? CurrentLanguage() : CentralAppLanguage, "teste_instrucoes")

; A Central de verdade está nesta janela? Então nada pode ser escrito nem trocado nela.
TestOnTheReal(hwnd) => TestBuild != "" && RegExMatch(WinGetTitle(hwnd), "^Central\s+[-–—]\s+Claude$")

TestLeaveTheReal(hwnd) {
    if TestOnTheReal(hwnd)
        throw Trouble("teste_na_de_verdade")
}
