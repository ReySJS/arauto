#Requires AutoHotkey v2.0 64-bit

; As instruções da Central ao vir da 0.1.8. Roda duas vezes, com a mesma pasta de dados:
;   instrucoes.ahk gravar <pasta>     dentro da 0.1.8: respostas de vários jeitos e o prompt.txt que ela monta
;   instrucoes.ahk conferir <pasta>   dentro desta: o que ela montou é reconhecido e uma Central nova nasce com o texto de agora;
;                                     o escrito à mão não muda

#Warn All, Off
#SingleInstance Off
EnvSet("LOCALAPPDATA", A_Args[2])
#Include "produto.ahk"
#Include "configuracao.ahk"
global Bad := 0
Expect(what, got, wanted) {
    global Bad += !(got == wanted)
    FileAppend((got == wanted ? "ok: " what : "FALHOU: " what ": veio [" SubStr(got, 1, 300) "], esperava [" SubStr(wanted, 1, 300) "]") "`n", "*", "UTF-8")
}
Compose := CentralComposePrompt   ; by name: the 0.1.8 has it without the language
Cases := [["só o nome", Map("Nome", "Pessoa de Teste", "Tratamento", "", "Idioma", "português do Brasil", "Persona", "natural, sem personagem", "EnvironmentName", ""), ""],
    ["tudo preenchido", Map("Nome", "Zé & Cia", "Tratamento", "chefe", "Idioma", "inglês", "Persona", "um jeito meu", "EnvironmentName", "Ambiente de Teste"), "Primeira regra.`nSegunda: ação {NOME}."]]

for one in Cases {
    folder := ProductData "\caso" A_Index, DirCreate(folder)
    CentralConfigFile := folder "\config.ini", CentralRulesFile := folder "\regras.txt", CentralPromptFile := folder "\prompt.txt"
    if A_Args[1] = "gravar" {
        WritePairs(CentralConfigFile, one[2]), CentralWriteRules(one[3]), CentralWritePrompt(Compose(CentralSavedAnswers()), false)
        Expect(one[1] ": montado pela 0.1.8", CentralPromptIsHandmade(CentralSavedAnswers()), 0)
        continue
    }
    was := FileRead(CentralPromptFile, "UTF-8"), answers := CentralSavedAnswers(), fresh := Compose(answers, "pt")
    Expect(one[1] ": o texto da 0.1.8 não é o de agora", !InStr(was, "SendUserFile") && InStr(fresh, "SendUserFile") > 0, true)
    Expect(one[1] ": não conta como feito à mão", CentralPromptIsHandmade(answers), false)
    Expect(one[1] ": uma Central nova nasce com as instruções novas", CentralLoadConfig().prompt, fresh)
    Expect(one[1] ": o prompt.txt fica como estava", FileRead(CentralPromptFile, "UTF-8"), was)
    ReplaceFile(CentralPromptFile, mine := StrReplace(was, "Seu papel:", "Seu papel, do meu jeito:"))
    Expect(one[1] ": mudado à mão é feito à mão", CentralPromptIsHandmade(answers), true)
    Expect(one[1] ": e uma Central nova nasce com ele", CentralLoadConfig().prompt, Trim(mine, " `t`r`n"))
    for language in LanguageOrder {
        text := Compose(answers, language), CentralWritePrompt(text, false)
        Expect(one[1] ", em " language ": nenhum campo sobrando", RegExMatch(StrReplace(text, one[3]), "\{\w*\}"), 0)
        Expect(one[1] ", em " language ": montado aqui, vale como está", CentralPromptIsHandmade(answers) " " (StrReplace(CentralLoadConfig().prompt, "`r") == text), "0 1")
    }
}
ExitApp(Bad ? 1 : 0)
