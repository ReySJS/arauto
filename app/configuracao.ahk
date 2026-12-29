#Requires AutoHotkey v2.0 64-bit

; configuracao: tudo que é de cada pessoa, em %LOCALAPPDATA%\<PastaDados do produto.ini>, fora da pasta do programa e do Git.
;   config.ini      respostas da janela "Configurar" e opções
;   prompt.txt      instruções iniciais da Central, montadas a partir do prompt-modelo.txt; podem ser editadas à mão
;   link.txt        link da Central criada (o programa grava); dá acesso à sessão
;   holograma.ini   aparência do holograma
; Só define funções e valores.

global CentralConfigFile  := ProductData "\config.ini"
global CentralPromptFile  := ProductData "\prompt.txt"
global CentralLinkFile    := ProductData "\link.txt"
global CentralPromptModel := A_ScriptDir "\prompt-modelo.txt"
; config.ini key, placeholder in prompt-modelo.txt
global CentralPromptKeys := [["Nome", "{NOME}"], ["Tratamento", "{TRATAMENTO}"], ["Idioma", "{IDIOMA}"], ["Persona", "{PERSONA}"], ["EnvironmentName", "{AMBIENTES}"]]

; {environmentId, environmentName, prompt}, ou um erro dizendo o que falta preencher.
; É lida a cada uso: mudar os arquivos não exige reabrir o programa.
CentralLoadConfig() {
    values := ReadPairs(CentralConfigFile)
    if problem := CentralEnvironmentProblem(values)
        throw Error(problem)
    return {environmentId: values["EnvironmentId"], environmentName: values["EnvironmentName"], prompt: CentralReadPrompt()}
}

; "" quando está completa; senão, o que falta.
CentralConfigProblem() {
    try CentralLoadConfig()
    catch as err
        return err.Message
    return ""
}

CentralEnvironmentProblem(values) {
    if !RegExMatch(values.Get("EnvironmentId", ""), "^env_\w+$")
        return "Falta o código do seu ambiente de nuvem. Ele começa com env_."
    if values.Get("EnvironmentName", "") = ""
        return "Falta o nome do seu ambiente de nuvem, igual ao que aparece no app do Claude."
    return ""
}

CentralReadPrompt() {
    text := FileExist(CentralPromptFile) ? Trim(FileRead(CentralPromptFile, "UTF-8"), " `t`r`n") : ""
    if text = ""
        throw Error("Faltam as instruções da Central (prompt.txt).")
    if SubStr(text, 1, 1) = "[" || InStr(text, "<PREENCHA")
        throw Error("O prompt.txt ainda está com o texto de exemplo.")
    return text
}

; Instruções da Central com as respostas da janela. Sem nome ou tratamento, "" (não dá para montar).
CentralComposePrompt(values) {
    if values.Get("Nome", "") = "" || values.Get("Tratamento", "") = ""
        return ""
    text := StrReplace(FileRead(CentralPromptModel, "UTF-8"), "`r")
    for pair in CentralPromptKeys
        text := StrReplace(text, pair[2], values.Get(pair[1], ""))
    return Trim(text, " `t`n")
}

; O prompt.txt existe e não é o que a janela montaria com estas respostas: foi escrito ou mudado à mão.
CentralPromptIsHandmade(values) {
    if !FileExist(CentralPromptFile)
        return false
    current := Trim(StrReplace(FileRead(CentralPromptFile, "UTF-8"), "`r"), " `t`n")
    return current != "" && !(current == CentralComposePrompt(values))
}

; Troca o prompt.txt; um texto feito à mão fica guardado em prompt-anterior.txt.
CentralWritePrompt(text, keepCopy) {
    if keepCopy
        FileCopy(CentralPromptFile, ProductData "\prompt-anterior.txt", 1)
    ReplaceFile(CentralPromptFile, StrReplace(text, "`n", "`r`n") "`r`n")
}

CentralOption(name) => ReadPairs(CentralConfigFile).Get(name, "0") = "1"

CentralSetOption(name, on) => WritePairs(CentralConfigFile, Map(name, on ? 1 : 0))

; Aproveita o que versões de teste deixaram. Só copia, só para o que ainda não existe, e não mexe nos originais.
; Devolve os nomes copiados.
ImportOldFiles() {
    copied := "", base := EnvGet("LOCALAPPDATA")
    if !FileExist(CentralConfigFile)
        for name in ["config.ini", "prompt.txt", "link.txt"]
            Bring(base "\CentralClaude\" name, name)
    Bring(base "\Holograma\holograma.ini", "holograma.ini")
    return copied

    Bring(from, name) {
        if FileExist(from) && !FileExist(ProductData "\" name)
            try FileCopy(from, ProductData "\" name), copied .= (copied = "" ? "" : ", ") name
    }
}
