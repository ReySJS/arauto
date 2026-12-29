#Requires AutoHotkey v2.0 64-bit

; produto: nome do produto e pastas, lidos do produto.ini (ao lado do programa ou, no repositório, na pasta de cima).

#Include "janela-pergunta.ahk"   ; to say what is missing

global ProductName := "", ProductExe := "", ProductData := ""
LoadProduct()

LoadProduct() {
    global ProductName, ProductExe, ProductData
    for path in [A_ScriptDir "\produto.ini", A_ScriptDir "\..\produto.ini"]
        if FileExist(path) {
            values := ReadPairs(path), folder := values.Get("PastaDados", "")
            ProductName := values.Get("Nome", ""), ProductExe := values.Get("Exe", "")
            if ProductName != "" && ProductExe != "" && folder != "" {
                ProductData := EnvGet("LOCALAPPDATA") "\" folder
                DirCreate(ProductData)
                return
            }
        }
    TellTrouble("Programa incompleto", "Falta o arquivo produto.ini na pasta do programa:`n" A_ScriptDir "`n`nDeixe todos os arquivos juntos.")
    ExitApp(1)
}

; Lines "name = value" in UTF-8 (IniRead does not read UTF-8 accents). Missing file: empty map.
ReadPairs(path) {
    values := Map()
    if FileExist(path)
        for line in StrSplit(FileRead(path, "UTF-8"), "`n", "`r")
            if RegExMatch(line, "^\s*(\w+)\s*=\s*(.*?)\s*$", &m)
                values[m[1]] := m[2]
    return values
}

; Changes the given values and keeps the other lines, comments included.
WritePairs(path, changes) {
    text := FileExist(path) ? RTrim(FileRead(path, "UTF-8"), "`r`n") : ""
    lines := text = "" ? [] : StrSplit(text, "`n", "`r")
    for name, value in changes {
        done := false
        for i, line in lines
            if RegExMatch(line, "^\s*\Q" name "\E\s*=")
                lines[i] := name " = " value, done := true
        if !done
            lines.Push(name " = " value)
    }
    text := ""
    for line in lines
        text .= line "`r`n"
    ReplaceFile(path, text)
}

; Writes aside and swaps, so a failure in the middle never leaves the file cut.
ReplaceFile(path, text) {
    temp := path ".novo"
    try FileDelete(temp)
    FileAppend(text, temp, "UTF-8-RAW")
    FileMove(temp, path, 1)
}
