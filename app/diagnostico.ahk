#Requires AutoHotkey v2.0 64-bit

; diagnostico: o texto que a pessoa pode copiar e mandar a quem for ajudar. Junta versões, escala, o passo em que o
; auxiliar parou e nomes de botões do app do Claude. Nunca leva o nome da pessoa, as regras, o ambiente, links ou
; títulos de sessões: os passos e as notas são chaves dos textos do programa, os nomes passam por CentralIsInterfaceName e, no fim, tudo que está
; na configuração é riscado.

#Include "nomes-do-app.ahk"

global DiagnosticFile := ProductData "\ultimo-passo.ini"            ; gravado pelo auxiliar a cada passo
; Nomes de botões do app em cada momento (menu aberto, durante a chamada...), para completar a tabela do nomes-do-app.ahk
global CentralNamesFile := ProductData "\nomes-da-interface.txt"

; A versão em teste, ou "" na publicada. Só o número gravado no próprio .exe diz isso: 0.1.8.900 em diante é teste da 0.1.9, e na
; publicada o último é 0. O que muda no atalho está no versao-de-teste.ahk.
global TestBuild := A_IsCompiled ? TestedVersion(FileGetVersion(A_ScriptFullPath)) : ""

TestedVersion(fileVersion) => RegExMatch(fileVersion, "^(\d+\.\d+\.)(\d+)\.(\d+)\z", &m) && m[3] >= 900 ? m[1] (m[2] + 1) : ""

DiagnosticText() {
    last := ReadPairs(DiagnosticFile), none := T("nenhum"), result := last.Get("Resultado", "")
    text := ProductName " " ProductVersion() (TestBuild = "" ? "" : " (" T("versao_teste", TestBuild) ", " FileGetVersion(A_ScriptFullPath) ")") "`n"
        . T("diag_windows", A_OSVersion, DiagnosticLanguage(), Round(A_ScreenDPI / 96 * 100)) "`n"
        . (CurrentLanguage() = "pt" ? "" : T("diag_programa", T("lingua_" CurrentLanguage())) "`n")
        . DiagnosticClaude() "`n`n"
        . T("diag_uso", last.Get("Quando", none)) "`n"
        . T("diag_resultado", result = "" ? none : T(result)) "`n"
        . T("diag_parou", last.Has("Passo") ? DiagnosticSteps(last["Passo"]) : none) (last.Get("Linha", "") != "" ? " " T("diag_linha", last["Linha"]) : "") "`n"
        . T("diag_caminho", last.Has("Caminho") ? DiagnosticSteps(last["Caminho"]) : none) "`n`n"
        . T("diag_nomes") "`n"
    names := ReadPairs(CentralNamesFile)
    same := Map()
    for moment, found in names {
        shown := T("momento_" moment)
        shown := shown = "momento_" moment ? moment : shown
        text .= "- " shown ": " (same.Has(found) ? T("diag_igual", same[found]) : found) "`n", same[found] := shown
    }
    if !names.Count
        text .= "- " T("diag_nenhum_guardado") "`n"
    return DiagnosticRedact(text)
}

; O caminho gravado pelo CentralNote, "chave|parte > chave", com os textos no idioma do programa.
DiagnosticSteps(path) {
    text := ""
    for item in StrSplit(path, " > ") {
        parts := StrSplit(item, "|"), key := parts.Length ? parts.RemoveAt(1) : ""
        for i, part in parts
            parts[i] := T(part)
        text .= (text = "" ? "" : " > ") T(key, parts*)
    }
    return text
}

CopyDiagnostic(*) {
    A_Clipboard := ""
    A_Clipboard := StrReplace(DiagnosticText(), "`n", "`r`n")
    return ClipWait(2)
}

; Só os três primeiros números; o quarto é da versão de teste.
ProductVersion() {
    try if A_IsCompiled
        return RegExReplace(FileGetVersion(A_ScriptFullPath), "^(\d+\.\d+\.\d+)\.\d+$", "$1")
    return T("diag_codigo_fonte")
}

DiagnosticLanguage() {
    name := Buffer(170, 0)
    return DllCall("LCIDToLocaleName", "uint", Integer("0x" A_Language), "ptr", name, "int", 85, "uint", 0) ? StrGet(name, "UTF-16") : A_Language
}

DiagnosticClaude() {
    if !hwnd := WinExist("ahk_exe claude.exe ahk_class Chrome_WidgetWin_1")
        return T("diag_claude_fechado")
    version := "?"
    try version := FileGetVersion(WinGetProcessPath(hwnd))
    return T("diag_claude", version, Round(DllCall("GetDpiForWindow", "ptr", hwnd, "uint") / 96 * 100))
}

; Segunda rede: risca o que é da pessoa, mesmo que tenha entrado por um caminho não previsto.
DiagnosticRedact(text) {
    text := RegExReplace(text, "i)\b[a-z][\w-]*://\S+", T("oculto_link"))
    text := RegExReplace(text, "i)\b(?:env|ccpool|session|cshk|cse)_\w+", T("oculto_codigo"))
    values := CentralSavedAnswers(), private := [A_UserName, A_ComputerName]
    for key in ["Nome", "Tratamento", "EnvironmentName", "EnvironmentId", "Persona"]
        private.Push(values.Get(key, ""))
    for line in StrSplit(values["Regras"], "`n")
        private.Push(Trim(line))
    common := []   ; words of the interface, not of the person
    for language, app in AppNames
        common.Push(TextIn(language, "nenhuma"), AppWords(app.cloud)*)
    for value in private
        if StrLen(value) > 1 && !AppIs(value, common)
            text := RegExReplace(text, "i)(*UCP)(?<!\w)\Q" StrReplace(value, "\E") "\E(?!\w)", T("oculto"))
    return text
}
