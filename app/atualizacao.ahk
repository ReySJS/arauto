#Requires AutoHotkey v2.0 64-bit

; atualizacao: avisa quando existe versão nova. Pergunta ao GitHub qual é a última publicada, com o programa já configurado:
; uma vez por dia, ao abrir ou enquanto ele estiver aberto. Nada é baixado nem instalado: a pessoa abre a página, se quiser.
; Da resposta sai só o número da versão, e apenas no formato 1.2.3. Sem internet ou sem resposta, não acontece nada.
; Os endereços são fixos, aqui no código: nenhum arquivo, variável do Windows ou resposta os muda.

global UpdateAddress := "https://api.github.com/repos/ReySJS/arauto/releases/latest"
global UpdatePage := "https://github.com/ReySJS/arauto/releases/latest"
global UpdateFile := ProductData "\atualizacao.ini"   ; Consulta (dia da última), Versao (a nova) e Avisada (já dita)
global UpdateInstalled := VersionNumber(ProductVersion())   ; "" when running from the source code
global UpdateFound := ""          ; the newer version, if any
global UpdateState := ""          ; of the question made by hand: "", "asking", "latest" or "failed"
global UpdateRequest := 0, UpdateLimit := 0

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

; O botão de Configurar. Vale também com a consulta de todo dia desligada.
UpdateByHand() {
    global UpdateState
    if UpdateState = "asking"
        return
    UpdateState := "asking"
    if !UpdateRequest
        UpdateAsk()
    UpdateShown()
}

; Pergunta sem esperar: quem recebe a resposta é o UpdateListen.
UpdateAsk() {
    global UpdateRequest, UpdateLimit
    try {
        request := ComObject("WinHttp.WinHttpRequest.5.1")
        request.Open("GET", UpdateAddress, true)
        request.SetTimeouts(5000, 5000, 5000, 8000)
        request.SetRequestHeader("User-Agent", ProductExe)   ; GitHub wants one; the same for everybody
        request.SetRequestHeader("Accept", "application/vnd.github+json")
        request.Send()
        UpdateRequest := request, UpdateLimit := A_TickCount + 10000
        SetTimer(UpdateListen, 200)
    } catch
        UpdateEnd("")
}

UpdateListen() {
    try {
        status := 0
        if UpdateRequest.WaitForResponse(0)
            status := UpdateRequest.Status
        else
            try status := UpdateRequest.Status   ; an error while there is no answer; under Wine only this tells
        if !status {
            if A_TickCount < UpdateLimit
                return
            UpdateRequest.Abort()
            return UpdateEnd("")
        }
        WritePairs(UpdateFile, Map("Consulta", A_YYYY A_MM A_DD))
        UpdateEnd(status = 200 ? UpdateRead(UpdateRequest.ResponseText) : "")
    } catch
        UpdateEnd("")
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
    SetTimer(UpdateListen, 0)
    byHand := UpdateState = "asking", UpdateState := !byHand ? "" : version = "" ? "failed" : "latest"
    Log("Versão nova: " (version = "" ? "não deu para conferir" : "a última é a " version))
    if version != ""
        UpdateTake(version, true, byHand)
    UpdateShown()
}

; asked: acabou de vir da internet. seen: a pessoa está vendo a resposta, então não precisa de aviso.
UpdateTake(version, asked := false, seen := false) {
    global UpdateFound := VersionIsNewer(version, UpdateInstalled) ? version : ""
    UpdateMenu(UpdateFound)
    try {
        if asked
            WritePairs(UpdateFile, Map("Versao", version))
        if UpdateFound = "" || ReadPairs(UpdateFile).Get("Avisada", "") = UpdateFound
            return
        WritePairs(UpdateFile, Map("Avisada", UpdateFound))   ; first: if it cannot be noted, it would be said every time
        if !seen
            UpdateTell(UpdateFound)
    }
}

UpdateOpenPage(*) {
    try Run(UpdatePage)
    catch
        AskPerson("A página não abriu", "Abra este endereço no navegador:`n" UpdatePage, [["Fechar", ""]], {trouble: true})
}

; ============================== NÚMEROS DE VERSÃO ==============================

; "1.2.3", ou "" se não for exatamente isso.
VersionNumber(text) => RegExMatch(text, "^(?:0|[1-9]\d{0,4})(?:\.(?:0|[1-9]\d{0,4})){2}\z") ? text : ""

; Número a número: 0.1.10 é mais nova que 0.1.9.
VersionIsNewer(version, than) {
    if version = "" || than = ""
        return false
    new := StrSplit(version, "."), old := StrSplit(than, ".")
    loop 3
        if new[A_Index] != old[A_Index]
            return Integer(new[A_Index]) > Integer(old[A_Index])
    return false
}
