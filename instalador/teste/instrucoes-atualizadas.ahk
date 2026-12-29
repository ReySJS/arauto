#Requires AutoHotkey v2.0 64-bit

#Warn All, Off
; Prova que uma atualização leva as regras novas às instruções da Central montadas pela janela, sem tocar nas feitas à mão.
; O workflow o copia para a pasta portátil montada e o roda lá, com uma pasta de dados temporária.
; Saída: 0 passou; 1 falhou, com a lista em stdout.

EnvSet("LOCALAPPDATA", A_Temp "\teste-instrucoes-" A_TickCount)
DirCreate(EnvGet("LOCALAPPDATA"))
#Include "produto.ahk"
#Include "configuracao.ahk"

try DirCreate(ProductData)
WritePairs(CentralConfigFile, Map("Nome", "Zuleica Prado", "Idioma", "português do Brasil", "Persona", "natural"))
CentralWriteRules("Fale devagar.`nAvise no fim.")
answers := CentralSavedAnswers(), problems := ""
Check(ok, what) {
    global problems .= ok ? "" : what "`n"
}
old := CentralComposePrompt(answers, CentralOldPromptModel), new := CentralComposePrompt(answers)
Check(old != "" && old != new, "os dois modelos deveriam ser diferentes")
Check(InStr(new, "Eu ouço, não leio") && InStr(new, "avisar a Central por mensagem") && !RegExMatch(new, "\{[A-Z]+\}"), "falta a regra nova ou sobrou um campo por preencher")

CentralWritePrompt(old, false)
Check(CentralLoadConfig().prompt == StrReplace(new, "`n", "`r`n"), "as instruções do modelo antigo não foram atualizadas")
Check(!CentralPromptIsHandmade(answers), "as atualizadas parecem feitas à mão")

edited := old "`nLinha minha."
CentralWritePrompt(edited, false)
before := FileRead(CentralPromptFile, "UTF-8")
CentralLoadConfig()
Check(FileRead(CentralPromptFile, "UTF-8") == before, "as instruções mudadas à mão foram trocadas")

DirDelete(EnvGet("LOCALAPPDATA"), true)
FileAppend(problems = "" ? "Instruções: passou`n" : problems, "*", "UTF-8")
ExitApp(problems = "" ? 0 : 1)
