#Requires AutoHotkey v2.0 64-bit

; configuracao: tudo que é de cada pessoa, em %LOCALAPPDATA%\<PastaDados do produto.ini>, fora da pasta do programa e do Git.
;   config.ini      respostas da janela "Configurar" e opções
;   regras.txt      regras extras escritas na janela, com as quebras de linha
;   prompt.txt      instruções iniciais da Central, montadas a partir do prompt-modelo.txt, no idioma do programa; podem ser editadas à mão
;   link.txt        link da Central criada (o programa grava); dá acesso à sessão
;   holograma.ini   aparência do holograma e cores das janelas
; Só define funções e valores.

global CentralConfigFile  := ProductData "\config.ini"
global CentralPromptFile  := ProductData "\prompt.txt"
global CentralRulesFile   := ProductData "\regras.txt"
global CentralLinkFile    := ProductData "\link.txt"
; config.ini key, placeholder in prompt-modelo.txt
global CentralPromptKeys := [["Nome", "{NOME}"], ["Tratamento", "{TRATAMENTO}"], ["Idioma", "{IDIOMA}"], ["Persona", "{PERSONA}"], ["EnvironmentName", "{AMBIENTES}"]]

; As respostas prontas da janela, pelo nome delas nos textos do programa. Uma pronta é a mesma em qualquer idioma; o que a pessoa
; escreveu nunca muda.
global ReadyAnswers := Map("Idioma", ["resposta_pt", "resposta_en", "resposta_es"], "Persona", ["jeito_natural", "jeito_mordomo", "jeito_direta"])

; A resposta no idioma dado, se for uma das prontas; senão, como veio.
AnswerIn(language, field, text) {
    for key in ReadyAnswers.Get(field, [])
        for other in LanguageOrder
            if text == TextIn(other, key)
                return TextIn(language, key)
    return text
}

; O modelo das instruções em cada idioma. O primeiro é em português e guarda o nome de sempre.
CentralPromptModel(language) => A_ScriptDir "\prompt-modelo" (language = "pt" ? "" : "." language) ".txt"
; O das versões 0.1.7 e 0.1.8, só para reconhecer o prompt.txt que elas montaram e a pessoa não mexeu.
CentralOldPromptModel() => A_ScriptDir "\prompt-modelo-0.1.8.txt"

; {environmentId, environmentName, prompt}, ou um erro dizendo o que falta preencher. O ambiente tem três formas:
; código e nome (abre direto nele), só o nome (escolhe no app) ou nada (o que o app já usa).
; É lida a cada uso: mudar os arquivos não exige reabrir o programa.
CentralLoadConfig() {
    values := ReadPairs(CentralConfigFile)
    if problem := CentralEnvironmentProblem(values)
        throw Trouble(problem)
    return {environmentId: values.Get("EnvironmentId", ""), environmentName: values.Get("EnvironmentName", ""), prompt: CentralReadPrompt()}
}

; "" quando está completa; senão, o que falta, para o registro.
CentralConfigProblem() {
    try CentralLoadConfig()
    catch as err
        return LogText(err)
    return ""
}

; "" ou a chave do que está errado.
CentralEnvironmentProblem(values) {
    id := values.Get("EnvironmentId", "")
    if id = ""
        return ""
    if !RegExMatch(id, "^env_\w+$")
        return "codigo_errado"
    if values.Get("EnvironmentName", "") = ""
        return "codigo_sem_nome"
    return ""
}

; As instruções para uma Central nova. O texto montado pela 0.1.8 dá lugar ao de agora, com as mesmas respostas; o prompt.txt fica
; como está até a pessoa salvar uma mudança.
CentralReadPrompt() {
    text := FileExist(CentralPromptFile) ? Trim(FileRead(CentralPromptFile, "UTF-8"), " `t`r`n") : "", answers := CentralSavedAnswers()
    if text != "" && CentralPromptIsOld(StrReplace(text, "`r"), answers)
        return CentralComposePrompt(answers, "pt")
    if text = ""
        throw Trouble("sem_instrucoes")
    if SubStr(text, 1, 1) = "[" || InStr(text, "<PREENCHA")
        throw Trouble("instrucoes_de_exemplo")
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

; Instruções da Central com as respostas da janela, no idioma dado. Sem nome, "" (não dá para montar).
CentralComposePrompt(answers, language, model := "") {
    values := answers.Clone()
    if values.Get("Nome", "") = ""
        return ""
    if values.Get("Tratamento", "") = ""
        values["Tratamento"] := values["Nome"]
    if values.Get("EnvironmentName", "") = ""
        values["EnvironmentName"] := TextIn(language, "prompt_mesmo_ambiente")   ; it starts in the one the app already uses
    text := StrReplace(FileRead(model = "" ? CentralPromptModel(language) : model, "UTF-8"), "`r")
    for pair in CentralPromptKeys
        text := StrReplace(text, pair[2], AnswerIn(language, pair[1], values.Get(pair[1], "")))
    text := Trim(text, " `t`n")
    ; Last, so nothing written there is taken for a placeholder
    if (rules := values.Get("Regras", "")) != ""
        text .= "`n`n" TextIn(language, "prompt_regras") "`n" rules
    return text
}

; O prompt.txt existe e não é o que a janela montaria com estas respostas, em nenhum idioma nem na 0.1.8: foi escrito ou mudado à mão.
CentralPromptIsHandmade(values) {
    if !FileExist(CentralPromptFile)
        return false
    current := Trim(StrReplace(FileRead(CentralPromptFile, "UTF-8"), "`r"), " `t`n")
    for language in LanguageOrder
        if current == CentralComposePrompt(values, language)
            return false
    return current != "" && !CentralPromptIsOld(current, values)
}

CentralPromptIsOld(text, answers) => text == CentralComposePrompt(answers, "pt", CentralOldPromptModel())

; Troca o prompt.txt; um texto feito à mão fica guardado em prompt-anterior.txt.
CentralWritePrompt(text, keepCopy) {
    if keepCopy
        FileCopy(CentralPromptFile, ProductData "\prompt-anterior.txt", 1)
    ReplaceFile(CentralPromptFile, StrReplace(text, "`n", "`r`n") "`r`n")
}

CentralOption(name) => ReadPairs(CentralConfigFile).Get(name, "0") = "1"

CentralSetOption(name, on) => WritePairs(CentralConfigFile, Map(name, on ? 1 : 0))
