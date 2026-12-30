#Requires AutoHotkey v2.0 64-bit

; atualizar: "Atualizar agora". Só começa com um clique da pessoa, e a partir dele faz tudo: pergunta ao GitHub o tamanho e a
; soma (SHA-256) do instalador daquela versão, baixa com o auxiliar, confere e abre o instalador, que fecha o programa, instala
; por cima e o abre de novo (instalador.iss, com /REABRIR=1). Também busca o que mudou, para a janela Configurar.
;   A soma prova que chegou inteiro o arquivo que está na página da versão. Não prova quem o fez: isso é da assinatura digital.
;   Entre conferir e abrir, o arquivo fica preso: ninguém o troca nem o muda.
;   O programa só fecha quando o instalador já está rodando. Se algo falhar antes, continua aberto; depois, o instalador devolve
;   os arquivos e o abre de novo. A linha Instalando, no atualizacao.ini, é o que faz a próxima abertura contar como terminou.

global UpdatePhase := ""           ; "", "conferindo", "baixando", "esperando" (a Central) ou "instalando"
global UpdateJob := {}             ; of the one going on: version, ask, size, digest, got, worker
global UpdateNews := {version: "", state: "", text: ""}   ; what changed. state: "", "lendo", "pronto" or "falhou"

; O botão, o item do menu e o aviso.
UpdateNow(*) {
    global UpdatePhase, UpdateJob
    if UpdateFound = ""
        return
    if !FromInstaller()
        return UpdateOpenPage()
    if UpdatePhase = "" {
        if HelperBusy()
            return UpdateSay("Espere um instante", "A Central está sendo aberta ou criada. Quando ela ficar pronta, clique em atualizar de novo.")
        if !SettingsSettled() || UpdatePhase != ""
            return
        UpdateJob := {version: UpdateFound, got: 0, size: 0, worker: 0}, UpdatePhase := "conferindo"
        UpdateJob.ask := WebAsk(UpdateDetails "v" UpdateFound, UpdateDescribed), Log("Atualização: pedida, " UpdateFound)
    }
    ShowSettings(), ShowSide("Versao"), UpdateShown()
}

UpdateDescribed(status, text) {
    global UpdatePhase
    if status != 200
        return UpdateFail(status ? "O GitHub não respondeu como devia (código " status ")." : "Não consegui falar com o GitHub. Confira a internet.")
    if !item := InstallerDescribed(text, UpdateJob.version)
        return UpdateFail("A página da versão não diz o tamanho e a soma do instalador. Sem isso não dá para conferir o arquivo, então não o baixei.")
    UpdateClean()
    UpdateJob.size := item.size, UpdateJob.digest := item.digest, UpdatePhase := "baixando"
    try UpdateJob.worker := Fetch("instalador", UpdateJob.version, item.size)
    catch
        return UpdateFail("Não consegui abrir a parte que baixa.")
    SetTimer(UpdateWatch, 200), UpdateShown()
}

; Põe o auxiliar para baixar e devolve o processo dele.
Fetch(what, version, size := "") {
    Run(HelperCommand() " baixar " what " " version " " A_ScriptHwnd " " size, A_ScriptDir, "Hide", &pid)
    return DllCall("OpenProcess", "uint", 0x101001, "int", 0, "uint", pid, "ptr")   ; query, wait, end
}

; "" enquanto roda; depois, o código de saída, e o processo é solto.
Finished(process) {
    if process && DllCall("WaitForSingleObject", "ptr", process, "uint", 0, "uint") = 258
        return ""
    code := 20
    if process
        DllCall("GetExitCodeProcess", "ptr", process, "uint*", &code), DllCall("CloseHandle", "ptr", process)
    return code
}

UpdateWatch() {
    static said := Map(20, "O download parou no meio. Confira a internet.", 21, "O GitHub não entregou o instalador.", 22, "O arquivo que veio é maior do que devia."
        , 23, "Não consegui gravar o arquivo neste computador. Confira o espaço em disco.")
    if UpdatePhase != "baixando"
        return SetTimer(UpdateWatch, 0)
    code := Finished(UpdateJob.worker)
    if code = "" {
        try UpdateJob.got := FileOpen(UpdateFolder "\" InstallerName(UpdateJob.version) ".parte", "r").Length
        return UpdateShown()
    }
    SetTimer(UpdateWatch, 0), UpdateJob.worker := 0
    if code
        return UpdateFail(said.Get(code, said[20]))
    if !UpdateChecked()
        return UpdateFail("O arquivo que veio não é igual ao da página da versão, então o apaguei sem abrir.")
    Log("Atualização: arquivo conferido")
    UpdateInstall()
}

; Prende o arquivo e o confere. Preso, ele pode ser lido e executado, mas não mudado, trocado nem apagado.
UpdateChecked() {
    file := DllCall("CreateFile", "str", UpdateFolder "\" InstallerName(UpdateJob.version), "uint", 0x80000000, "uint", 1, "ptr", 0, "uint", 3, "uint", 0x08000000, "ptr", 0, "ptr")
    if file = -1
        return false
    UpdateJob.lock := file
    return DllCall("GetFileSizeEx", "ptr", file, "int64*", &size := 0) && size = UpdateJob.size && FileDigest(file) == UpdateJob.digest
}

; Com o arquivo conferido e preso. Espera a Central, se ela estiver sendo criada, e pergunta de novo pelo que não foi salvo.
UpdateInstall() {
    global UpdatePhase
    if UpdatePhase != "baixando" && UpdatePhase != "esperando"
        return
    UpdatePhase := "esperando", UpdateShown()
    if HelperBusy()
        return SetTimer(UpdateInstall, -500)
    if !SettingsSettled()
        return UpdateCancel()
    if HelperBusy()   ; the shortcut was pressed during the question
        return SetTimer(UpdateInstall, -500)
    if UpdatePhase != "esperando"
        return
    UpdatePhase := "instalando", UpdateShown()
    try WritePairs(UpdateFile, Map("Instalando", UpdateJob.version))
    path := UpdateFolder "\" InstallerName(UpdateJob.version), start := Buffer(104, 0), NumPut("uint", 104, start), made := Buffer(24, 0)
    line := '"' path '" /SILENT /SUPPRESSMSGBOXES /NORESTART /REABRIR=1'
    if !DllCall("CreateProcess", "str", path, "str", line, "ptr", 0, "ptr", 0, "int", 0, "uint", 0, "ptr", 0, "str", UpdateFolder, "ptr", start, "ptr", made)
        return UpdateFail("O Windows não deixou abrir o instalador (código " A_LastError "). Se foi a proteção do Windows, não a desligue.")
    DllCall("CloseHandle", "ptr", NumGet(made, 8, "ptr")), UpdateJob.worker := NumGet(made, 0, "ptr")
    Log("Atualização: instalador aberto"), SetTimer(UpdateInstalling, 500)
}

; Quem fecha este programa é o instalador. Se ele acabou e o programa continua aqui, não instalou.
UpdateInstalling() {
    if (code := Finished(UpdateJob.worker)) = ""
        return
    SetTimer(UpdateInstalling, 0), UpdateJob.worker := 0
    UpdateFail("O instalador parou antes de terminar (código " code ").")
}

UpdateCancel(*) {
    global UpdatePhase
    if UpdatePhase = "" || UpdatePhase = "instalando"
        return
    UpdatePhase := "", UpdateJob.ask.stop := true
    if UpdateJob.worker {
        DllCall("TerminateProcess", "ptr", UpdateJob.worker, "uint", 24), DllCall("WaitForSingleObject", "ptr", UpdateJob.worker, "uint", 2000)
        DllCall("CloseHandle", "ptr", UpdateJob.worker), UpdateJob.worker := 0
    }
    UpdateClean(), Log("Atualização: cancelada"), UpdateShown()
}

UpdateFail(why) {
    global UpdatePhase := ""
    UpdateClean()
    try WritePairs(UpdateFile, Map("Instalando", ""))
    Log("Atualização: não deu. " why), UpdateShown()
    UpdateSay("Não atualizei", why "`n`nO " ProductName " continua na versão " UpdateInstalled ", como estava. Você pode tentar de novo ou baixar pela página da versão.", true)
}

; Apaga o que foi baixado. false: ainda não deu, porque o instalador está aberto.
UpdateClean() {
    if UpdateJob.HasOwnProp("lock")
        DllCall("CloseHandle", "ptr", UpdateJob.DeleteProp("lock"))
    left := false
    loop files UpdateFolder "\" ProductExe "-*-instalador.exe*"
        try FileDelete(A_LoopFileFullPath)
        catch
            left := true
    try DirDelete(UpdateFolder)   ; only when empty
    return !left
}

; Ao abrir o programa: conta como terminou a atualização que o fechou, e limpa o que ela deixou.
UpdateResume() {
    wanted := ""
    try {
        if (wanted := VersionNumber(ReadPairs(UpdateFile).Get("Instalando", ""))) != ""
            WritePairs(UpdateFile, Map("Instalando", ""))   ; first: if it cannot be noted, it would be said every time
    } catch
        wanted := ""
    if wanted != "" && !VersionIsNewer(wanted, UpdateInstalled)
        Log("Atualização: pronta, " wanted), Notify("Atualizado para a versão " wanted ". A sua configuração continua a mesma.")
    else if wanted != "" && UpdateInstalled != ""
        SetTimer(() => UpdateFail("A instalação da versão " wanted " não terminou."), -1500)
    tries := 0, SetTimer(Clean, 5000)

    Clean() {
        if UpdatePhase != "" || UpdateClean() || ++tries > 24   ; the installer closes a little after opening this
            SetTimer(Clean, 0)
    }
}

; ============================== CONFERÊNCIA ==============================

; {size, digest} do instalador desta versão, na resposta do GitHub, ou "" se faltar algo.
InstallerDescribed(text, version) {
    try {
        release := ReadJson(text)
        if !(release["tag_name"] == "v" version) || release["draft"] || release["prerelease"]
            return ""
        for file in release["assets"]
            if file["name"] == InstallerName(version) && file["size"] is Integer && file["size"] > 0 && RegExMatch(file["digest"], "^sha256:([0-9a-f]{64})\z", &found)
                return {size: file["size"], digest: found[1]}
    }
    return ""
}

; Objetos viram Map e listas viram Array. Os textos ficam como estão, com as barras. Texto errado: erro.
ReadJson(text) {
    if StrLen(text) > 3000000
        throw ValueError("Resposta grande demais")
    at := 1, result := Value(0)
    if Next() != ""
        throw ValueError("Sobrou texto")
    return result

    Next() => SubStr(text, at := RegExMatch(text, "[^ \t\r\n]", , at) || StrLen(text) + 1, 1)
    Take(wanted) {
        if Next() != wanted
            throw ValueError("Faltou " wanted)
        at++
    }
    Value(depth) {
        if depth > 20
            throw ValueError("Fundo demais")
        switch Next() {
            case "{":
                at++, made := Map()
                if Next() = "}"
                    return (at++, made)
                loop {
                    Next(), key := Text_(), Take(":"), made[key] := Value(depth + 1)
                    if Next() = "}"
                        return (at++, made)
                    Take(",")
                }
            case "[":
                at++, made := []
                if Next() = "]"
                    return (at++, made)
                loop {
                    made.Push(Value(depth + 1))
                    if Next() = "]"
                        return (at++, made)
                    Take(",")
                }
            case '"': return Text_()
            default:
                if !RegExMatch(text, "\G(?:(true)|(false|null)|(-?\d{1,18})(?![\d.eE])|-?[\d.eE+-]+)", &m, at)
                    throw ValueError("Valor desconhecido")
                at += m.Len
                return m[1] != "" ? true : m[2] = "null" ? "" : m[2] != "" ? false : m[3] != "" ? Integer(m[3]) : m[0]
        }
    }
    Text_() {
        Take('"'), start := at
        loop {
            if !(end := InStr(text, '"', true, at))
                throw ValueError("Texto sem fim")
            at := end + 1, bars := 0
            while SubStr(text, end - 1 - bars, 1) = "\" && end - 1 - bars >= start
                bars++
            if !Mod(bars, 2)
                return SubStr(text, start, end - start)
        }
    }
}

; SHA-256 de um arquivo aberto, em hexadecimal, ou "".
FileDigest(file) {
    DllCall("LoadLibrary", "str", "bcrypt"), hash := 0, sum := Buffer(32), text := ""
    if DllCall("bcrypt\BCryptOpenAlgorithmProvider", "ptr*", &maker := 0, "str", "SHA256", "ptr", 0, "uint", 0)
        return ""
    ok := !DllCall("bcrypt\BCryptCreateHash", "ptr", maker, "ptr*", &hash, "ptr", 0, "uint", 0, "ptr", 0, "uint", 0, "uint", 0), data := Buffer(1048576)
    DllCall("SetFilePointerEx", "ptr", file, "int64", 0, "ptr", 0, "uint", 0)
    while ok && (ok := DllCall("ReadFile", "ptr", file, "ptr", data, "uint", data.Size, "uint*", &size := 0, "ptr", 0)) && size
        ok := !DllCall("bcrypt\BCryptHashData", "ptr", hash, "ptr", data, "uint", size, "uint", 0)
    if ok && !DllCall("bcrypt\BCryptFinishHash", "ptr", hash, "ptr", sum, "uint", 32, "uint", 0)
        loop 32
            text .= Format("{:02x}", NumGet(sum, A_Index - 1, "uchar"))
    if hash
        DllCall("bcrypt\BCryptDestroyHash", "ptr", hash)
    DllCall("bcrypt\BCryptCloseAlgorithmProvider", "ptr", maker, "uint", 0)
    return text
}

; ============================== O QUE MUDOU ==============================

; Busca o CHANGELOG.md daquela versão, uma vez, quando a pessoa vai vê-lo. Sem ele, dá para atualizar do mesmo jeito.
; again: se falhou antes, tenta de novo.
UpdateReadNews(again := false) {
    global UpdateNews
    if UpdateFound = "" || UpdateNews.version = UpdateFound && !(again && UpdateNews.state = "falhou")
        return
    UpdateNews := news := {version: UpdateFound, state: "lendo", text: ""}
    try process := Fetch("mudancas", news.version)
    catch
        return news.state := "falhou"
    SetTimer(Watch, 200)

    Watch() {
        if (code := Finished(process)) = ""
            return
        SetTimer(Watch, 0), path := DownloadOf("mudancas", news.version).path
        try {
            if !code
                news.text := NewsBetween(FileRead(path, "UTF-8 m262144"), UpdateInstalled, news.version)
        }
        try FileDelete(path)
        if UpdatePhase = ""   ; otherwise the installer is about to use the folder
            try DirDelete(UpdateFolder)   ; only when empty
        news.state := news.text = "" ? "falhou" : "pronto"
        Log("O que mudou: " news.state), UpdateShown()
    }
}

; Os pontos de todas as versões depois de "than", até "upto", como texto puro, ou "" se a "upto" não estiver lá.
; O texto vem da internet: só passam títulos "## 1.2.3 - data" e linhas "- ponto", sem caracteres de controle e com limite.
NewsBetween(text, than, upto) {
    out := "", taking := false, seen := false, points := 0
    for line in StrSplit(text, "`n", "`r") {
        if SubStr(line, 1, 3) = "## " {
            version := RegExMatch(line, "^## ([\d.]{5,17})(?: - (\d{4})-(\d\d)-(\d\d))?\s*$", &title) ? VersionNumber(title[1]) : ""
            if taking := version != "" && VersionIsNewer(version, than) && !VersionIsNewer(version, upto)
                seen := seen || version = upto, out .= (out = "" ? "" : "`r`n") "Versão " version (title[2] = "" ? "" : ", de " title[4] "/" title[3] "/" title[2]) "`r`n"
        } else if taking && RegExMatch(line, "^- (.+)", &point) {
            if ++points > 200 || StrLen(out) > 20000 {
                out .= "`r`nTem mais na página da versão.`r`n"
                break
            }
            out .= "• " PlainText(point[1], 300) "`r`n"
        }
    }
    return seen && points ? RTrim(out, "`r`n") : ""
}

; Uma linha só, sem o que é invisível, muda o sentido da escrita ou empilha acentos.
PlainText(text, most) {
    text := RegExReplace(text, "[\x{0}-\x{1F}\x{7F}-\x{9F}\x{AD}\x{61C}\x{200B}-\x{200F}\x{2028}-\x{202E}\x{2060}-\x{206F}\x{E000}-\x{F8FF}\x{FEFF}\x{FFF0}-\x{10FFFF}]")
    text := Trim(RegExReplace(text, "[\x{300}-\x{36F}]{3,}"))
    return StrLen(text) > most ? RTrim(SubStr(text, 1, most)) "…" : text
}
