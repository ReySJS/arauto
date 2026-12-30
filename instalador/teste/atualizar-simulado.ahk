#Requires AutoHotkey v2.0 64-bit

; Prova o "Atualizar agora" (app/atualizar.ahk e app/baixar.ahk) e o que mudou, com um GitHub e um instalador de mentira.
; Quem abre é o atualizar-simulado.py. Argumentos: porta e parte. A instalação de verdade, com o programa montado, é do
; atualizar-de-verdade.ps1.

#Include "comum.ahk"
Real := [UpdateDetails, UpdateInstallers, UpdateTexts]
EnvSet("TESTE_PORTA", A_Args[1])
UpdateDetails := "http://127.0.0.1:" A_Args[1] "/detalhes/"
UpdateInstalled := "0.1.4", UpdateFound := "0.1.6"
WritePairs(CentralConfigFile, Map("Nome", "Pessoa de Teste"))
global Answered := []
Part := A_Args[2]
if Part ~= "^(Textos|Novidades|SemNovidades|NaoSalvo|Ocupada|Trava|Retomar|Cancelar|Montando)$"
    %Part%()
else
    Falha(Part)
ExitApp(Bad ? 1 : 0)

Notice() => AboutFields["Situacao"].Text
Click(key) => (Press(AboutFields[key].Hwnd), Sleep(50))
Wait(ready, seconds := 30) {
    limit := A_TickCount + seconds * 1000
    while !(ok := ready()) && A_TickCount < limit
        Sleep(30)
    return ok
}
Left() {   ; what stayed in the folder
    found := ""
    loop files UpdateFolder "\*"
        found .= A_LoopFileName " "
    return found
}
Last() => Said.Length ? Said[Said.Length] : ""
; Aperta um botão de uma pergunta quando ela aparecer, até ela fechar
Answer(title, button) {
    seen := 0, SetTimer(Look, 200)
    Look() {
        if seen && !WinExist("ahk_id " seen)
            return (SetTimer(Look, 0), Answered.Push(title))
        if !seen := WinExist(title " ahk_pid " ProcessExist())
            return
        for control in WinGetControlsHwnd(seen)
            if WinGetClass(control) = "Button" && ControlGetText(control) = button   ; the same text is also in a hidden label
                return Press(control)
    }
}

; Cada jeito de dar errado: diz por quê, apaga tudo, não deixa nada marcado e o programa segue como estava
Falha(name) {
    why := Map("SomaErrada", "não é igual ao da página", "Cortado", "não é igual ao da página", "Queda", "parou no meio", "Grande", "maior do que devia", "Recusado", "não entregou"
        , "SemSoma", "não diz o tamanho e a soma", "OutroArquivo", "não diz o tamanho e a soma", "Rascunho", "não diz o tamanho e a soma", "SemDetalhes", "código 404", "SemDisco", "Não consegui gravar"
        , "InstaladorFalha", "O instalador parou antes de terminar", "Devagar", "O instalador parou antes de terminar", "NaoAbre", "O Windows não deixou abrir o instalador")
    if name = "SemDisco"
        FileAppend("no lugar da pasta", UpdateFolder)
    if EnvGet("SONDA")
        Sonda(name)
    ShowAbout(), Expect("antes", Notice(), "A 0.1.6 está disponível.")
    Click("Atualizar"), Expect("começou", started := UpdatePhase != "" || Said.Length, true)
    if !started {   ; did the click not arrive, or was it undone?
        lines := ""
        for line in Logged
            lines .= line "; "
        FileAppend("registro: " lines "botão: " AboutFields["Atualizar"].Text ", ligado " AboutFields["Atualizar"].Enabled ", crítico " A_IsCritical ", novidades " UpdateNews.state "`n", "*", "UTF-8")
        Sleep(1000), late := UpdatePhase != "" || Said.Length
        if !late
            Click("Atualizar")
        FileAppend("depois de 1 s: " (late ? "começou sozinho" : "não; segundo clique: " (UpdatePhase != "" || Said.Length ? "começou" : "nada")) "`n", "*", "UTF-8")
    }
    Expect("terminou", Wait(() => UpdatePhase = "" && Said.Length), true)
    Expect("diz por quê [" Last() "]", !!InStr(Last(), "Não atualizei. ") && !!InStr(Last(), why[name]), true)
    Expect("diz em que versão continua", !!InStr(Last(), "continua na versão 0.1.4"), true)
    Expect("um aviso só", Said.Length, 1)
    Expect("volta a oferecer", Notice() " " AboutFields["Atualizar"].Text, "A 0.1.6 está disponível. Atualizar agora")
    Wait(() => UpdateNews.state != "lendo"), Expect("não sobrou nada baixado", Left(), "")
    Expect("nada marcado para a próxima abertura", ReadPairs(UpdateFile).Get("Instalando", ""), "")
    if name = "SemDisco"
        Expect("não mexeu no que não é dele", FileRead(UpdateFolder), "no lugar da pasta")
    CloseAbout()
}

; O servidor manda devagar: dá para ver o andamento, usar a janela e desistir
Cancelar() {
    ShowAbout(), Click("Atualizar")
    Expect("baixando", Wait(() => UpdatePhase = "baixando" && UpdateJob.got > 0), true)
    Expect("o andamento aparece [" Notice() "]", RegExMatch(Notice(), "^Baixando a 0\.1\.6: \d+%$"), 1)
    Expect("o botão cancela", AboutFields["Atualizar"].Text, "Cancelar")
    worst := 0, last := A_TickCount, SetTimer(Beat, 20), before := UpdateJob.got, Sleep(1500), SetTimer(Beat, 0)
    Expect("sem travar (maior pausa: " worst " ms)", worst < 400, true), Expect("o número anda", Wait(() => UpdateJob.got > before, 15), true)
    CloseAbout(), Sleep(300), Expect("fechar a Sobre não interrompe", UpdatePhase, "baixando")
    ShowAbout(), Expect("e ao abrir de novo ele está lá", !!InStr(Notice(), "Baixando"), true)
    UpdateNow(), Expect("pedir de novo não começa outro", UpdatePhase, "baixando")
    worker := DllCall("GetProcessId", "ptr", UpdateJob.worker), Click("Atualizar")
    Expect("parou", UpdatePhase, ""), Expect("o processo acabou", ProcessExist(worker), 0)
    Wait(() => UpdateNews.state != "lendo"), Expect("não sobrou nada baixado", Left(), ""), Expect("sem aviso de erro", Said.Length, 0)
    Expect("volta a oferecer", AboutFields["Atualizar"].Text, "Atualizar agora")
    Beat() {
        worst := Max(worst, A_TickCount - last), last := A_TickCount
    }
}

; O andamento chega a qualquer momento, também com a janela pela metade, abrindo ou fechando
Montando() {
    calls := 0, SetTimer(Tell, 1)
    loop 15
        ShowAbout(), Sleep(40), CloseAbout(), Sleep(10)
    SetTimer(Tell, 0), Expect("a janela abre e fecha com o andamento chegando", calls > 0 && !AboutWindow, true)
    Tell() => (calls++, UpdateShown())
}

; Conferido, o arquivo não pode ser mudado, trocado nem apagado até o instalador abrir
Trava() {
    global UpdateJob := {version: "0.1.6", size: 12, digest: "", worker: 0}
    DirCreate(UpdateFolder), path := UpdateFolder "\" InstallerName("0.1.6"), FileAppend("doze letras.", path, "UTF-8-RAW")
    UpdateJob.digest := "a14d265e33b1bae87409eaf6c8ee1636c9eee2b31c2083bc2871ab064de087ea"
    Expect("confere", UpdateChecked(), true)
    for what, change in Map("mudar", () => FileAppend("x", path), "apagar", () => FileDelete(path), "trocar", () => FileMove(A_ScriptFullPath, path, 1), "tirar do lugar", () => FileMove(path, path ".x")) {
        blocked := false
        try change()
        catch
            blocked := true
        Expect("preso: não dá para " what, blocked, true)
    }
    Expect("mas dá para ler", FileRead(path), "doze letras.")
    UpdateClean(), Expect("solto e apagado", Left(), "")
}

; Mudanças não salvas em Configurar
NaoSalvo() {
    ShowAbout(), ShowSettings(), Expect("aberta, nada mudou", SettingsChanged(), false)
    SettingsFields["Tratamento"].Text := "chefe", Expect("mudou", SettingsChanged(), true)
    Answer("Salvar antes de atualizar?", "Não atualizar"), Click("Atualizar"), Wait(() => Answered.Length = 1)
    Sleep(300), Expect("desistiu: nada começou", UpdatePhase, ""), Expect("o que foi escrito continua lá", SettingsFields["Tratamento"].Text, "chefe")
    Answer("Salvar antes de atualizar?", "Salvar e atualizar"), Click("Atualizar"), Wait(() => Said.Length = 1)
    Expect("salvou", ReadPairs(CentralConfigFile).Get("Tratamento", ""), "chefe"), Expect("e seguiu", !!InStr(Last(), "não é igual"), true)
    Expect("Configurar fechou ao salvar", SettingsWindow, 0), ShowSettings(), SettingsFields["Tratamento"].Text := "outro"
    Answer("Salvar antes de atualizar?", "Atualizar sem salvar"), Click("Atualizar"), Wait(() => Said.Length = 2)
    Expect("não salvou", ReadPairs(CentralConfigFile).Get("Tratamento", ""), "chefe"), Expect("mas seguiu", Said.Length, 2)
}

; Enquanto a Central é criada, não atualiza
Ocupada() {
    global Busy := true
    ShowAbout(), Click("Atualizar"), Expect("não começa", UpdatePhase, ""), Expect("e diz por quê", !!InStr(Last(), "A Central está sendo aberta ou criada"), true)
    Busy := () => UpdatePhase != "", Click("Atualizar")   ; busy as soon as the update has started, however fast it goes
    Expect("baixado, espera a Central", Wait(() => UpdatePhase = "esperando"), true), Sleep(1500)
    Expect("continua esperando", UpdatePhase, "esperando"), Expect("e diz isso", !!InStr(Notice(), "Esperando a Central"), true), Expect("sem abrir o instalador", UpdateJob.worker, 0)
    Busy := false, Expect("depois abre", Wait(() => Said.Length = 2), true), Expect("o instalador de mentira", !!InStr(Last(), "O instalador parou"), true)
}

; A abertura depois do instalador
Retomar() {
    global UpdateInstalled := "0.1.6", UpdateFound := ""
    DirCreate(UpdateFolder), FileAppend("x", UpdateFolder "\" InstallerName("0.1.6")), FileAppend("da pessoa", UpdateFolder "\outro.txt")
    WritePairs(UpdateFile, Map("Instalando", "0.1.6")), UpdateResume()
    Expect("conta que atualizou", Noted.Length = 1 && InStr(Noted[1], "Atualizado para a versão 0.1.6") = 1, true)
    Expect("limpa o que baixou", Wait(() => Left() = "outro.txt ", 20), true)
    UpdateResume(), Expect("uma vez só", Noted.Length, 1)
    UpdateInstalled := "0.1.4", WritePairs(UpdateFile, Map("Instalando", "0.1.6")), UpdateResume()
    Expect("ou que não deu", Wait(() => Said.Length = 1, 20), true), Expect("com a versão", !!InStr(Last(), "A instalação da versão 0.1.6 não terminou"), true)
    UpdateResume(), Sleep(2000), Expect("também uma vez só", Said.Length, 1)
}

; O que mudou, na janela
Novidades() {
    ShowAbout()
    Expect("carregou", Wait(() => UpdateNews.state = "pronto"), true)
    text := AboutFields["Mudancas"].Text
    Expect("as duas versões que faltam, e só elas", StrReplace(text, "`r`n", "|"), "Versão 0.1.6, de 31/12/2026|• Ponto da 0.1.6.|• Outro ponto.||Versão 0.1.5|• Ponto da 0.1.5.")
    Expect("só para ler", !!(ControlGetStyle(AboutFields["Mudancas"]) & 0x800), true)
    CloseAbout(), ShowAbout(), Expect("ao abrir de novo não pergunta outra vez", AboutFields["Mudancas"].Text, text)
    Expect("não sobrou arquivo", FileExist(UpdateFolder), "")
    global UpdatePhase := "baixando", UpdateJob := {version: "0.1.6", got: 0, size: 1, worker: 0}, UpdateNews := {version: "", state: "", text: ""}
    UpdateReadNews(), Wait(() => UpdateNews.state = "pronto"), Expect("lido durante o download: a pasta fica", FileExist(UpdateFolder), "D")
    UpdatePhase := "", DirDelete(UpdateFolder)
}

SemNovidades() {
    ShowAbout(), Expect("tentou", Wait(() => UpdateNews.state = "falhou"), true)
    Sleep(1000), Expect("e parou de tentar", UpdateNews.state, "falhou"), Expect("diz que não deu", AboutFields["Mudancas"].Text, "Não deu para carregar o que mudou. Você pode atualizar mesmo assim.")
    Click("Atualizar"), Expect("e atualiza mesmo assim", Wait(() => UpdatePhase = "baixando" || Said.Length), true), Wait(() => Said.Length)
}

Textos() {
    Expect("endereço dos detalhes", Real[1], "https://api.github.com/repos/ReySJS/arauto/releases/tags/")
    UpdateInstallers := Real[2], UpdateTexts := Real[3]
    Expect("endereço do instalador", DownloadOf("instalador", "0.1.6").address, "https://github.com/ReySJS/arauto/releases/download/v0.1.6/Arauto-0.1.6-instalador.exe")
    Expect("endereço do que mudou", DownloadOf("mudancas", "0.1.6").address, "https://raw.githubusercontent.com/ReySJS/arauto/refs/tags/v0.1.6/CHANGELOG.md")
    for bad in ["0.1", "../x", "0.1.6/../../y", "", "0.1.6 "] {
        refused := false
        try DownloadOf("instalador", bad)
        catch
            refused := true
        Expect("não monta endereço com [" bad "]", refused, true)
    }

    good := '{"tag_name":"v0.1.6","draft":false,"prerelease":false,"body":"\"assets\": [ \\\\","n":[1,-2.5,{"a":null}],"assets":[{"name":"outro.zip","size":1,"digest":"sha256:' Repeat("b", 64) '"},{"name":"Arauto-0.1.6-instalador.exe","uploader":{"name":"x"},"size":7,"digest":"sha256:' Repeat("a", 64) '"}]}'
    found := InstallerDescribed(good, "0.1.6"), Expect("tamanho e soma do arquivo certo", found = "" ? "" : found.size " " found.digest, "7 " Repeat("a", 64))
    for what, text in Map("outra versão", StrReplace(good, "v0.1.6", "v0.1.7"), "rascunho", StrReplace(good, '"draft":false', '"draft":true'), "prévia", StrReplace(good, '"prerelease":false', '"prerelease":true')
        , "sem soma", StrReplace(good, '"sha256:' Repeat("a", 64) '"', "null"), "soma curta", StrReplace(good, Repeat("a", 64), "aaaa"), "outra conta", StrReplace(good, "sha256:a", "sha512:a"), "tamanho em texto", StrReplace(good, ":7,", ':"7",')
        , "tamanho zero", StrReplace(good, ":7,", ":0,"), "cortado", SubStr(good, 1, -9), "com sobra", good "}", "vazio", "", "lixo", "<html>", "aninhado demais", Repeat("[", 500))
        Expect("não serve: " what, InstallerDescribed(text, "0.1.6"), "")

    log := "# Título`n## 9.9.9`n- futura`n## 0.1.6 - 2026-12-31`n- a`n- b`n`n## 0.1.5`n- c`n## 0.1.4 - 2026-12-30`n- velha`n"
    Expect("pula várias versões", StrReplace(NewsBetween(log, "0.1.4", "0.1.6"), "`r`n", "|"), "Versão 0.1.6, de 31/12/2026|• a|• b||Versão 0.1.5|• c")
    Expect("sem a versão nova, não serve", NewsBetween(log, "0.1.4", "0.1.7"), "")
    Expect("texto que não é a lista", NewsBetween("<html>404</html>", "0.1.4", "0.1.6"), "")
    odd := "## 0.1.6`n- a" Chr(0x202E) "b" Chr(7) Chr(0x200B) "c " Chr(0x1F600) "`n## 0.1.5 <script>`n- escondido`n- também`n##0.1.5`nsolto`n"
    Expect("sem caracteres que enganam, e título estranho não conta", StrReplace(NewsBetween(odd, "0.1.4", "0.1.6"), "`r`n", "|"), "Versão 0.1.6|• abc")
    Expect("um ponto gigante é cortado", StrLen(NewsBetween("## 0.1.6`n- " Repeat("x", 100000), "0.1.4", "0.1.6")) < 340, true)
    many := "## 0.1.6`n" Repeat("- " Repeat("y", 250) "`n", 900), start := A_TickCount, text := NewsBetween(many, "0.1.4", "0.1.6")
    Expect("texto gigante tem limite (" StrLen(text) " letras, " A_TickCount - start " ms)", StrLen(text) < 21000 && InStr(text, "Tem mais na página da versão.") && A_TickCount - start < 1500, true)

    Repeat(text, times) => StrReplace(Format("{:" times "}", ""), " ", text)
}

Sonda(name) {
    global Trace := []
    OnMessage(0x111, (w, l, *) => (Trace.Push("comando " Format("{:X}", w) " " A_TickCount), ""))
    if Mod(StrLen(name), 2)
        DllCall("SetWindowsHookEx", "int", 3, "ptr", CallbackCreate(Seen3, "Fast", 3), "ptr", 0, "uint", DllCall("GetCurrentThreadId"), "ptr")
    lost := 0
    stop := A_TickCount + 110000
    while A_TickCount < stop {
        n := A_Index, Trace := [], Wait(() => UpdateNews.state != "lendo"), UpdateNews.state := "falhou", ShowAbout()
        AboutFields["Atualizar"].OnEvent("Click", (*) => Trace.Push("evento " A_TickCount " fase[" UpdatePhase "]"))
        if Mod(n, 3)
            DllCall("Sleep", "uint", n * 3)
        Trace.Push("clica " A_TickCount " " UpdateNews.state), Click("Atualizar"), ok := UpdatePhase != "" || Said.Length
        if !ok {
            lost++, line := ""
            for one in Trace
                line .= one "; "
            FileAppend("PERDEU " n ": " line " fim " A_TickCount " " UpdateNews.state "`n", "*", "UTF-8")
        }
        Wait(() => UpdatePhase = "" && (Said.Length || !ok)), Said.Length := 0, CloseAbout()
    }
    FileAppend("perdidos " lost " de " n ", gancho " Mod(StrLen(name), 2) "`n", "*", "UTF-8")
    Seen3(code, removed, at) {
        number := NumGet(at, 8, "uint")
        if number >= 0x400 && number < 0x8000
            Trace.Push((removed ? "tirou " : "olhou ") Format("{:X}", number) " " NumGet(at, 16, "ptr") " " A_TickCount)
        return DllCall("CallNextHookEx", "ptr", 0, "int", code, "ptr", removed, "ptr", at, "ptr")
    }
    ExitApp(0)
}
