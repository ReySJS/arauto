#Requires AutoHotkey v2.0 64-bit

; Prova o aviso de versão nova (app/atualizacao.ahk) e a faixa dele em Configurar, com um GitHub de mentira neste computador.
; Quem abre é o aviso-de-versao.py, que copia a pasta portátil e cria o servidor. Argumentos: porta e parte.
; O programa não tem entrada que troque o endereço: quem troca é este arquivo, que não vai nos pacotes.

#Include "comum.ahk"
RealAddress := UpdateAddress, RealPage := UpdatePage
UpdateInstalled := "0.1.9"
global LastBeat := 0, WorstBeat := 0
%A_Args[2]%()
ExitApp(Bad ? 1 : 0)

At(answer) {
    global UpdateAddress := "http://127.0.0.1:" A_Args[1] "/" answer
}
Row() => StrReplace(SettingsFields["Versao"].Text, "`n", " / ")
Click() => (SendMessage(0xF5, 0, 0, SettingsFields["Procurar"]), Sleep(50))   ; BM_CLICK, and the time for it to be handled
Beat() {
    global WorstBeat := Max(WorstBeat, A_TickCount - LastBeat), LastBeat := A_TickCount
}
; Espera a resposta. Devolve o maior intervalo sem o programa atender, em ms.
Wait() {
    global LastBeat := A_TickCount, WorstBeat := 0
    SetTimer(Beat, 20)
    while UpdateRequest
        Sleep(20)
    SetTimer(Beat, 0)
    return WorstBeat
}
Configured() {
    WritePairs(CentralConfigFile, Map("Nome", "Pessoa de Teste"))
    CentralWritePrompt(CentralComposePrompt(CentralSavedAnswers()), false)
}
; Outro dia
Forget() => WritePairs(UpdateFile, Map("Consulta", "20200101"))
; Outra abertura do programa
Reopen() {
    global UpdateFound := "", UpdateState := ""
    UpdateMenu(""), UpdateStart(), Sleep(3400)
    return Wait()
}

Numeros() {
    for pair in [["0.1.10", "0.1.9", true], ["0.1.9", "0.1.10", false], ["0.1.9", "0.1.9", false], ["0.2.0", "0.1.99", true], ["1.0.0", "0.99.99", true], ["", "0.1.9", false], ["0.1.10", "", false]]
        Expect("[" pair[1] "] é mais nova que [" pair[2] "]", VersionIsNewer(pair[1], pair[2]), pair[3])
    for text in ["0.1", "0.1.9.1", "0.1.x", "01.1.1", "0.1.9 ", "0.1.9`n", "", "123456.1.1", "0..1", "-0.1.9"]
        Expect("não é versão: [" text "]", VersionNumber(text), "")
    Expect("é versão", VersionNumber("10.20.30"), "10.20.30")
    Expect("endereço da consulta", RealAddress, "https://api.github.com/repos/ReySJS/arauto/releases/latest")
    Expect("endereço da página", RealPage, "https://github.com/ReySJS/arauto/releases/latest")
}

; O botão, com cada resposta
Botao() {
    Configured(), ShowSettings(), unknown := "Não deu para conferir agora.", same := "Você já tem a mais nova."
    Expect("antes de procurar", Row(), "Versão 0.1.9 / Instalada neste computador.")
    for pair in [["igual", same], ["antiga", same], ["404", unknown], ["403", unknown], ["500", unknown], ["lixo", unknown], ["vazia", unknown], ["rascunho", unknown],
        ["previa", unknown], ["estranha", unknown], ["engano", same], ["corta", unknown]] {
        At(pair[1]), UpdateByHand()
        Expect(pair[1] ": enquanto pergunta", Row(), "Versão 0.1.9 / Procurando…")
        Wait(), Expect(pair[1], Row(), "Versão 0.1.9 / " pair[2])
    }
    Expect("nenhum aviso até aqui", Told.Length, 0), Expect("nada no menu", InMenu, "")
    At("nova"), Click(), Wait()
    Expect("nova", Row(), "Versão 0.1.9 / A 0.1.10 está disponível.")
    Expect("a coluna da versão nova se abre", SideShown("Versao"), true), Expect("e o botão passa a escondê-la", SettingsFields["Procurar"].Text, "Esconder a versão nova")
    Expect("no menu do ícone", InMenu, "0.1.10"), Expect("quem viu na janela não recebe aviso", Told.Length, 0)
    Expect("a página não veio da resposta", UpdatePage, RealPage)
    CloseSettings()
}

; A consulta sozinha: depois de configurado, uma vez por dia, com um aviso por versão
Sozinha() {
    global UpdateInstalled
    At("sem-configurar"), Reopen(), Expect("sem configurar, não consulta", FileExist(UpdateFile), "")
    Configured(), At("nova"), Reopen()
    Expect("primeira abertura avisa", Told.Length, 1), Expect("a versão avisada", Told.Length ? Told[1] : "", "0.1.10"), Expect("no menu", InMenu, "0.1.10")
    At("segunda-no-dia"), Reopen(), Expect("no mesmo dia, o menu continua", InMenu, "0.1.10"), Expect("sem outro aviso", Told.Length, 1)
    ShowSettings(), Expect("a faixa está em Configurar", Row(), "Versão 0.1.9 / A 0.1.10 está disponível."), CloseSettings()
    Forget(), At("nova"), Reopen(), Expect("no outro dia, a mesma versão não avisa de novo", Told.Length, 1)
    Forget(), At("maisnova"), Reopen(), Expect("outra versão avisa", Told.Length, 2), Expect("a outra versão", Told.Length ? Told[Told.Length] : "", "0.2.0")
    Forget(), At("404-sozinha"), Reopen(), Expect("falha em silêncio", Told.Length, 2), Expect("e o que já se sabia fica", InMenu, "0.2.0")
    ShowSettings(), Expect("sem erro na faixa", Row(), "Versão 0.1.9 / A 0.2.0 está disponível."), CloseSettings()
    At("depois-da-falha"), Reopen()   ; the server must not see this one
    Forget(), At("corta"), Reopen(), Expect("sem resposta nenhuma, em silêncio", Told.Length, 2)
    At("maisnova"), Reopen()   ; and this time it asks again on the same day
    UpdateInstalled := "0.2.0", Reopen(), Expect("depois de atualizar, nada no menu", InMenu, "")
}

Desligada() {
    Configured(), ShowSettings(), Expect("vem ligada", SettingsFields["AvisarVersao"].Value, 1)
    SettingsFields["AvisarVersao"].Value := 0, At("desligada"), SaveSettings(), Sleep(3500)
    Expect("gravada desligada", ReadPairs(CentralConfigFile).Get("AvisarVersao", ""), "0")
    Reopen(), Expect("desligada, não consulta", FileExist(UpdateFile), "")
    ShowSettings(), Expect("continua desmarcada", SettingsFields["AvisarVersao"].Value, 0)
    At("igual"), Click(), Wait(), Expect("o botão funciona", Row(), "Versão 0.1.9 / Você já tem a mais nova.")
    SettingsFields["AvisarVersao"].Value := 1, Forget(), At("nova"), SaveSettings(), Sleep(3500), Wait()
    Expect("ligada de novo, consulta", Told.Length, 1)
}

; O GitHub não responde: desiste em cerca de 10 s, e o programa segue atendendo
Lenta() {
    global UpdateAddress
    Configured(), ShowSettings(), At("lenta"), start := A_TickCount, Click()
    Expect("clicar não espera a resposta", A_TickCount - start < 1000, true)
    worst := Wait(), took := A_TickCount - start
    Expect("desistiu no prazo (" took " ms)", took > 7000 && took < 13000, true)
    Expect("sem travar (maior pausa: " worst " ms)", worst < 500, true)
    Expect("resposta", Row(), "Versão 0.1.9 / Não deu para conferir agora.")
    UpdateAddress := "http://127.0.0.1:1/"   ; nobody there
    Click(), worst := Wait(), Expect("sem ninguém do outro lado, sem travar (" worst " ms)", worst < 500, true)
    Expect("resposta sem ninguém", Row(), "Versão 0.1.9 / Não deu para conferir agora.")
}
