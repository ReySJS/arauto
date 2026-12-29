#Requires AutoHotkey v2.0 64-bit

; diagnostico: o texto que a pessoa pode copiar e mandar a quem for ajudar. Junta versões, escala, o passo em que o
; auxiliar parou e nomes de botões do app do Claude. Nunca leva o nome da pessoa, as regras, o ambiente, links ou
; títulos de sessões: os passos são textos fixos, os nomes passam por CentralIsInterfaceName e, no fim, tudo que está
; na configuração é riscado.

global DiagnosticFile := ProductData "\ultimo-passo.ini"            ; gravado pelo auxiliar a cada passo
; Nomes de botões do app em cada momento (menu aberto, durante a chamada...), para completar a tabela CentralNames
global CentralNamesFile := ProductData "\nomes-da-interface.txt"

DiagnosticText() {
    last := ReadPairs(DiagnosticFile)
    text := ProductName " " ProductVersion() "`n"
        . "Windows " A_OSVersion ", idioma " DiagnosticLanguage() ", escala da tela " Round(A_ScreenDPI / 96 * 100) "%`n"
        . DiagnosticClaude() "`n`n"
        . "Último uso do atalho: " last.Get("Quando", "nenhum") "`n"
        . "Resultado: " last.Get("Resultado", "nenhum") "`n"
        . "Parou em: " last.Get("Passo", "nenhum") (last.Has("Linha") ? " (linha " last["Linha"] ")" : "") "`n"
        . "Caminho: " last.Get("Caminho", "nenhum") "`n`n"
        . "Nomes de botões do app do Claude:`n"
    names := ReadPairs(CentralNamesFile)
    same := Map()
    for moment, found in names
        text .= "- " moment ": " (same.Has(found) ? "igual a " same[found] : found) "`n", same[found] := moment
    if !names.Count
        text .= "- nenhum guardado`n"
    return DiagnosticRedact(text)
}

CopyDiagnostic(*) {
    A_Clipboard := ""
    A_Clipboard := StrReplace(DiagnosticText(), "`n", "`r`n")
    return ClipWait(2)
}

ProductVersion() {
    try if A_IsCompiled
        return RegExReplace(FileGetVersion(A_ScriptFullPath), "^(\d+\.\d+\.\d+)\.0$", "$1")
    return "(pelo código-fonte)"
}

DiagnosticLanguage() {
    name := Buffer(170, 0)
    return DllCall("LCIDToLocaleName", "uint", Integer("0x" A_Language), "ptr", name, "int", 85, "uint", 0) ? StrGet(name, "UTF-16") : A_Language
}

DiagnosticClaude() {
    if !hwnd := WinExist("ahk_exe claude.exe ahk_class Chrome_WidgetWin_1")
        return "App do Claude: fechado"
    version := "?"
    try version := FileGetVersion(WinGetProcessPath(hwnd))
    return "App do Claude " version ", na escala " Round(DllCall("GetDpiForWindow", "ptr", hwnd, "uint") / 96 * 100) "%"
}

; Segunda rede: risca o que é da pessoa, mesmo que tenha entrado por um caminho não previsto.
DiagnosticRedact(text) {
    text := RegExReplace(text, "i)\b[a-z][\w-]*://\S+", "(link)")
    text := RegExReplace(text, "i)\b(?:env|ccpool|session|cshk|cse)_\w+", "(código)")
    values := CentralSavedAnswers(), private := [A_UserName, A_ComputerName]
    for key in ["Nome", "Tratamento", "EnvironmentName", "EnvironmentId", "Persona"]
        private.Push(values.Get(key, ""))
    for line in StrSplit(values["Regras"], "`n")
        private.Push(Trim(line))
    for value in private
        ; "Nuvem" and "nenhuma" are words of the interface, not of the person
        if StrLen(value) > 1 && value != "Nuvem" && value != "nenhuma"
            text := RegExReplace(text, "i)(*UCP)(?<!\w)\Q" StrReplace(value, "\E") "\E(?!\w)", "(oculto)")
    return text
}
