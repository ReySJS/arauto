#Requires AutoHotkey v2.0 64-bit

; atualizacao: avisa quando existe versão nova. Pergunta ao GitHub qual é a última publicada, com o programa já configurado:
; uma vez por dia, ao abrir ou enquanto ele estiver aberto. Nada é baixado nem instalado sem um clique: isso é do atualizar.ahk.
; Da resposta sai só o número da versão, e apenas no formato 1.2.3. Sem internet ou sem resposta, não acontece nada.

#Include "baixar.ahk"

global UpdateFile := ProductData "\atualizacao.ini"   ; Consulta (dia da última), Versao (a nova), Avisada (já dita) e Instalando
global UpdateInstalled := VersionNumber(ProductVersion())   ; "" when running from the source code
global UpdateFound := ""          ; the newer version, if any
global UpdateState := ""          ; of the question made by hand: "", "asking", "latest" or "failed"
global UpdateRequest := 0

; Ao abrir o programa. O que a última consulta achou continua valendo sem perguntar de novo.
UpdateStart() {
    try {
        if UpdateInstalled != "" && UpdateWanted()
            UpdateTake(VersionNumber(ReadPairs(UpdateFile).Get("Versao", "")))
    }
    SetTimer(UpdateTick, 3600000), UpdateSoon()
}

; Também depois de Salvar. Um pouco depois, para não disputar com o holograma.
UpdateSoon() => SetTimer(() => UpdateTick(), -3000)

; Uma vez por dia. Conta o dia em que o GitHub respondeu, mesmo com erro; sem resposta nenhuma (sem internet, por exemplo),
; tenta de novo na próxima hora ou na próxima abertura.
UpdateTick() {
    if UpdateInstalled = "" || UpdateRequest
        return
    try {
        if UpdateWanted() && CentralConfigProblem() = "" && ReadPairs(UpdateFile).Get("Consulta", "") != A_YYYY A_MM A_DD
            UpdateAsk()
    }
}

UpdateWanted() => ReadPairs(CentralConfigFile).Get("AvisarVersao", "1") != "0"

; Liga ou desliga o aviso: a consulta de todo dia, a linha do menu e as marcas. Vale na hora.
UpdateSetWanted(on) {
    CentralSetOption("AvisarVersao", on)
    if on && UpdateFound = ""
        try UpdateTake(VersionNumber(ReadPairs(UpdateFile).Get("Versao", "")), , true)
    UpdateOffer(), UpdateShown()
    if on
        UpdateSoon()
}

UpdateOffer() => UpdateMenu(UpdateWanted() ? UpdateFound : "")

; O botão da janela Sobre. Vale também com a consulta de todo dia desligada.
UpdateByHand() {
    global UpdateState
    if UpdateState = "asking"
        return
    UpdateState := "asking"
    if !UpdateRequest
        UpdateAsk()
    UpdateShown()
}

UpdateAsk() {
    global UpdateRequest := WebAsk(UpdateAddress, UpdateAnswered)
}

UpdateAnswered(status, text) {
    try {
        if status
            WritePairs(UpdateFile, Map("Consulta", A_YYYY A_MM A_DD))
    }
    UpdateEnd(status = 200 ? UpdateRead(text) : "")
}

; Pergunta ao GitHub sem esperar: depois chama done(status, texto); status 0 é resposta nenhuma. Com stop, ninguém é chamado.
WebAsk(address, done) {
    static wine := DllCall("GetProcAddress", "ptr", DllCall("GetModuleHandle", "str", "ntdll", "ptr"), "astr", "wine_get_version", "ptr")
    ask := {stop: false}, request := 0, limit := A_TickCount + 10000
    try {
        request := ComObject("WinHttp.WinHttpRequest.5.1")
        request.Open("GET", address, true)
        request.SetTimeouts(5000, 5000, 5000, 8000)
        request.SetRequestHeader("User-Agent", ProductExe)   ; GitHub wants one; the same for everybody
        request.SetRequestHeader("Accept", "application/vnd.github+json")
        request.Send()
    } catch
        request := 0
    SetTimer(Listen, 200)
    return ask

    Listen() {
        status := 0, text := ""
        try {
            if request && !ask.stop {
                if request.WaitForResponse(0)   ; the whole answer. Status alone is there before the text
                    status := request.Status
                else if wine                    ; there it never says so: compare the size
                    try status := StrPut(request.ResponseText, "UTF-8") > Integer(request.GetResponseHeader("Content-Length")) ? request.Status : 0
                if !status && A_TickCount < limit
                    return
            }
            status ? text := request.ResponseText : request ? request.Abort() : 0
        }
        SetTimer(Listen, 0), request := 0
        if !ask.stop
            done(status, text)
    }
}

; O número da versão na resposta, ou "". Rascunho e pré-lançamento não contam.
; Quotes inside the texts of the answer come escaped, so these names only match the real ones.
UpdateRead(text) {
    if !RegExMatch(text, '"draft"\s*:\s*false\b') || !RegExMatch(text, '"prerelease"\s*:\s*false\b')
        return ""
    return RegExMatch(text, '"tag_name"\s*:\s*"v([\d.]{5,17})"', &found) ? VersionNumber(found[1]) : ""
}

UpdateEnd(version) {
    global UpdateRequest := 0, UpdateState
    byHand := UpdateState = "asking", UpdateState := !byHand ? "" : version = "" ? "failed" : "latest"
    Log("Versão nova: " (version = "" ? "não deu para conferir" : "a última é a " version))
    if version != ""
        UpdateTake(version, true, byHand)
    UpdateShown()
}

; asked: acabou de vir da internet. seen: a pessoa está vendo a resposta, então não precisa de aviso.
UpdateTake(version, asked := false, seen := false) {
    if UpdatePhase != ""   ; one is being installed: the next question will tell
        return
    global UpdateFound := VersionIsNewer(version, UpdateInstalled) ? version : ""
    UpdateOffer()
    try {
        if asked
            WritePairs(UpdateFile, Map("Versao", version))
        if UpdateFound = "" || !(seen || UpdateWanted()) || ReadPairs(UpdateFile).Get("Avisada", "") = UpdateFound
            return
        WritePairs(UpdateFile, Map("Avisada", UpdateFound))   ; first: if it cannot be noted, it would be said every time
        if !seen
            UpdateTell(UpdateFound)
    }
}

UpdateOpenPage() => OpenPage(UpdatePage)

OpenPage(address) {
    try Run(address)
    catch
        AskPerson("A página não abriu", "Abra este endereço no navegador:`n" address, [["Fechar", ""]], {trouble: true, owner: AboutWindow})
}
