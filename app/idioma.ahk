#Requires AutoHotkey v2.0 64-bit

; idioma: os textos que a pessoa vê, em idiomas\pt.txt, en.txt e es.txt, e o idioma do programa. O principal e o auxiliar
; leem a mesma escolha, no idioma.ini da pasta de dados. O idioma em que a Central responde e o do app do Claude são outros:
; ver CentralComposePrompt, no configuracao.ahk, e o nomes-do-app.ahk.
; Os registros (registro.log e auxiliar.log) são técnicos e ficam sempre em português: TextIn("pt", ...).

global LanguageNames := Map("pt", "Português", "en", "English", "es", "Español")   ; cada um na própria língua
global LanguageOrder := ["pt", "en", "es"]
global Language := ""    ; o de agora; "" até o primeiro texto

; O texto desta chave no idioma do programa, com as partes no lugar de {1}, {2}... Uma chave que não existe volta como veio:
; é o caso dos passos gravados por extenso por uma versão antiga.
T(key, parts*) => TextIn(CurrentLanguage(), key, parts*)

TextIn(language, key, parts*) {
    texts := LanguageTexts(language)
    if !texts.Has(key)
        return key
    text := StrReplace(texts[key], "\n", "`n"), whole := "", from := 1
    while at := RegExMatch(text, "\{(\d)\}", &m, from)
        whole .= SubStr(text, from, at - from) (parts.Has(Integer(m[1])) ? parts[Integer(m[1])] : ""), from := at + 3
    return whole SubStr(text, from)
}

LanguageTexts(language) {
    static read := Map()
    if read.Has(language)
        return read[language]
    path := A_ScriptDir "\idiomas\" language ".txt"
    if !FileExist(path) {   ; without the texts there is no language to say it in
        MsgBox("Missing file / Arquivo ausente / Falta el archivo:`n" path, , "Icon!")   ; sem-idioma
        ExitApp(1)
    }
    return read[language] := ReadPairs(path)
}

CurrentLanguage() {
    if Language = ""
        UseLanguage(SavedLanguage())
    return Language
}

UseLanguage(chosen) {
    global Language := LanguageNames.Has(chosen) ? chosen : "en"
}

LanguageFile() => ProductData "\idioma.ini"

; "" quando ninguém escolheu ainda.
ChosenLanguage() {
    if ProductData = ""
        return ""
    chosen := ReadPairs(LanguageFile()).Get("Idioma", "")
    return LanguageNames.Has(chosen) ? chosen : ""
}

; O escolhido. Sem escolha, quem já usava o programa (há um nome no config.ini) continua em português; os outros recebem o do Windows.
SavedLanguage() {
    if (chosen := ChosenLanguage()) != ""
        return chosen
    if ProductData != "" && ReadPairs(ProductData "\config.ini").Get("Nome", "") != ""
        return "pt"
    return LanguageOfWindows(DllCall("GetUserDefaultUILanguage", "ushort"))
}

; Português e espanhol de qualquer país; o resto, inglês.
LanguageOfWindows(id) => (id & 0x3FF) = 0x16 ? "pt" : (id & 0x3FF) = 0x0A ? "es" : "en"

SaveLanguage(chosen) => WritePairs(LanguageFile(), Map("Idioma", chosen))

; Um erro com o texto que a pessoa lê e, em log, o mesmo em português para o registro. A linha é a de quem o lançou.
Trouble(key, parts*) {
    err := Error(T(key, parts*), -1), err.log := TextIn("pt", key, parts*)
    return err
}

LogText(err) => err.HasOwnProp("log") ? err.log : err.Message
