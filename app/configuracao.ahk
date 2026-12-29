#Requires AutoHotkey v2.0 64-bit

; configuracao: tudo que é de cada pessoa, em %LOCALAPPDATA%\<PastaDados do produto.ini>, fora da pasta do programa e do Git.
;   config.ini      respostas da janela "Configurar" e opções
;   regras.txt      regras extras escritas na janela, com as quebras de linha
;   prompt.txt      instruções iniciais da Central, montadas a partir do prompt-modelo.txt; podem ser editadas à mão
;   link.txt        link da Central criada (o programa grava); dá acesso à sessão
;   holograma.ini   aparência do holograma
; Só define funções e valores.

global CentralConfigFile  := ProductData "\config.ini"
global CentralPromptFile  := ProductData "\prompt.txt"
global CentralRulesFile   := ProductData "\regras.txt"
global CentralLinkFile    := ProductData "\link.txt"
global CentralPromptModel := A_ScriptDir "\prompt-modelo.txt"
global CentralOldPromptModel := A_ScriptDir "\prompt-modelo-antigo.txt"  ; o modelo até a 0.1.1
; config.ini key, placeholder in prompt-modelo.txt
global CentralPromptKeys := [["Nome", "{NOME}"], ["Tratamento", "{TRATAMENTO}"], ["Idioma", "{IDIOMA}"], ["Persona", "{PERSONA}"], ["EnvironmentName", "{AMBIENTES}"]]

; Sem ambiente escolhido, a Central nasce no que o app já usa; é isto que as instruções dizem dele.
global CentralSameEnvironment := "o mesmo desta sessão, se eu não disser outro"

; {environmentId, environmentName, prompt}, ou um erro dizendo o que falta preencher. O ambiente tem três formas:
; código e nome (abre direto nele), só o nome (escolhe no app) ou nada (o que o app já usa).
; É lida a cada uso: mudar os arquivos não exige reabrir o programa.
CentralLoadConfig() {
    values := ReadPairs(CentralConfigFile)
    if problem := CentralEnvironmentProblem(values)
        throw Error(problem)
    CentralRefreshPrompt()
    return {environmentId: values.Get("EnvironmentId", ""), environmentName: values.Get("EnvironmentName", ""), prompt: CentralReadPrompt()}
}

; "" quando está completa; senão, o que falta.
CentralConfigProblem() {
    try CentralLoadConfig()
    catch as err
        return err.Message
    return ""
}

CentralEnvironmentProblem(values) {
    id := values.Get("EnvironmentId", "")
    if id = ""
        return ""
    if !RegExMatch(id, "^env_\w+$")
        return "O código do ambiente está errado: ele começa com env_. Se não souber qual é, deixe em branco."
    if values.Get("EnvironmentName", "") = ""
        return "Para usar o código, escreva também o nome do ambiente, igual ao que aparece no app do Claude."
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

; As respostas gravadas, com as regras extras em "Regras".
CentralSavedAnswers() {
    values := ReadPairs(CentralConfigFile)
    values["Regras"] := CentralTidyRules(FileExist(CentralRulesFile) ? FileRead(CentralRulesFile, "UTF-8") : "")
    return values
}

CentralWriteRules(text) {
    if text != ""
        ReplaceFile(CentralRulesFile, StrReplace(text, "`n", "`r`n") "`r`n")
    else if FileExist(CentralRulesFile)
        FileDelete(CentralRulesFile)
}

; Só tira o vazio das pontas: linhas, recuos e acentos ficam como a pessoa escreveu.
CentralTidyRules(text) => RTrim(RegExReplace(StrReplace(text, "`r"), "^(?:[ \t]*\n)+"), " `t`n")

; Instruções da Central com as respostas da janela. Sem nome, "" (não dá para montar).
CentralComposePrompt(answers, model := CentralPromptModel) {
    values := answers.Clone()
    if values.Get("Nome", "") = ""
        return ""
    if values.Get("Tratamento", "") = ""
        values["Tratamento"] := values["Nome"]
    if values.Get("EnvironmentName", "") = ""
        values["EnvironmentName"] := CentralSameEnvironment
    text := StrReplace(FileRead(model, "UTF-8"), "`r")
    for pair in CentralPromptKeys
        text := StrReplace(text, pair[2], values.Get(pair[1], ""))
    text := Trim(text, " `t`n")
    ; Last, so nothing written there is taken for a placeholder
    if (rules := values.Get("Regras", "")) != ""
        text .= "`n`nRegras extras, que valem junto com as de cima:`n" rules
    return text
}

; O prompt.txt existe e não é o que a janela montaria com estas respostas: foi escrito ou mudado à mão.
CentralPromptIsHandmade(values, model := CentralPromptModel) {
    if !FileExist(CentralPromptFile)
        return false
    current := Trim(StrReplace(FileRead(CentralPromptFile, "UTF-8"), "`r"), " `t`n")
    return current != "" && !(current == CentralComposePrompt(values, model))
}

; Depois de uma atualização, instruções montadas pelo modelo antigo passam para o atual, e a próxima Central já nasce com
; as regras novas. As escritas ou mudadas à mão não mudam. Uma falha aqui não impede o uso: ficam as que já existem.
CentralRefreshPrompt() {
    try {
        values := CentralSavedAnswers()
        if FileExist(CentralPromptFile) && values.Get("Nome", "") != "" && CentralPromptIsHandmade(values) && !CentralPromptIsHandmade(values, CentralOldPromptModel)
            CentralWritePrompt(CentralComposePrompt(values), false)
    }
}

; Troca o prompt.txt; um texto feito à mão fica guardado em prompt-anterior.txt.
CentralWritePrompt(text, keepCopy) {
    if keepCopy
        FileCopy(CentralPromptFile, ProductData "\prompt-anterior.txt", 1)
    ReplaceFile(CentralPromptFile, StrReplace(text, "`n", "`r`n") "`r`n")
}

CentralOption(name) => ReadPairs(CentralConfigFile).Get(name, "0") = "1"

CentralSetOption(name, on) => WritePairs(CentralConfigFile, Map(name, on ? 1 : 0))
