#Requires AutoHotkey v2.0 64-bit

; baixar: os endereços da atualização, os números de versão e o download em si. O principal.ahk usa os dois primeiros; quem
; baixa é o auxiliar.ahk, em outro processo, para a janela e o atalho não esperarem.
; Os endereços são fixos, aqui no código, e só recebem um número de versão já conferido: nenhum arquivo, variável do Windows,
; parâmetro ou resposta da internet os muda. Tudo por https, também nos redirecionamentos.

global UpdateAddress := "https://api.github.com/repos/ReySJS/arauto/releases/latest"
global UpdateDetails := "https://api.github.com/repos/ReySJS/arauto/releases/tags/"          ; + v1.2.3
global ProjectPage := "https://github.com/ReySJS/arauto"
global UpdatePage := "https://github.com/ReySJS/arauto/releases/latest"
global UpdateInstallers := "https://github.com/ReySJS/arauto/releases/download/"              ; + v1.2.3/<nome do instalador>
global UpdateTexts := "https://raw.githubusercontent.com/ReySJS/arauto/refs/tags/"            ; + v1.2.3/CHANGELOG.md
global UpdateFolder := ProductData "\atualizacao"   ; só o que foi baixado; é limpa depois de usar

InstallerName(version) => ProductExe "-" version "-instalador.exe"

; O que o auxiliar baixa: {address, path, most}. most: o maior tamanho aceito, em bytes.
DownloadOf(what, version) {
    if VersionNumber(version) = ""
        throw Error("Versão inválida")
    switch what {
        case "instalador": return {address: UpdateInstallers "v" version "/" InstallerName(version), path: UpdateFolder "\" InstallerName(version), most: 60000000}
        case "mudancas": return {address: UpdateTexts "v" version "/CHANGELOG.md", path: UpdateFolder "\CHANGELOG-" version ".md", most: 262144}
    }
    throw Error("Não sei baixar isso")
}

; auxiliar baixar <o quê> <versão> <janela do principal> [tamanho esperado]. Saída: 0 pronto, 20 sem rede ou caiu no meio,
; 21 o servidor recusou, 22 maior do que devia, 23 não deu para gravar, 24 o principal fechou.
DownloadTask(args) {
    try {
        item := DownloadOf(args[2], args[3]), owner := Integer(args[4])
        if args.Length > 4
            item.most := Min(item.most, Integer(args[5]))
        temp := item.path ".parte"
        loop {   ; the folder may be on its way out, after an earlier download
            try {
                DirCreate(UpdateFolder), file := FileOpen(temp, "w")
                break
            } catch {
                if A_Index = 10
                    return 23
                Sleep(100)
            }
        }
        code := Download(item.address, item.most, Save, () => !DllCall("IsWindow", "ptr", owner))
        file.Close()
        if !code {
            try FileMove(temp, item.path, 1)
            catch
                code := 23
        }
        if code
            try FileDelete(temp)
        return code
    } catch
        return 20

    Save(data, size) {
        return file.RawWrite(data, size) = size && (file.Read(0), true)   ; Read(0) sends what was written to the disk
    }
}

; Baixa em pedaços, entregando cada um a save(buffer, tamanho). gone(): parar? Devolve um código do DownloadTask.
Download(address, most, save, gone) {
    static http := DllCall("LoadLibrary", "str", "winhttp", "ptr")
    if !RegExMatch(address, "^(https?)://([\w.-]+)(?::(\d+))?(/\S*)$", &part)
        return 20
    secure := part[1] = "https", port := part[3] != "" ? Integer(part[3]) : secure ? 443 : 80, handles := []
    try {
        Keep(DllCall("winhttp\WinHttpOpen", "str", ProductExe, "uint", 4, "ptr", 0, "ptr", 0, "uint", 0, "ptr"))   ; the proxy settings of Windows
        DllCall("winhttp\WinHttpSetTimeouts", "ptr", handles[1], "int", 10000, "int", 10000, "int", 15000, "int", 20000)
        Keep(DllCall("winhttp\WinHttpConnect", "ptr", handles[1], "str", part[2], "ushort", port, "uint", 0, "ptr"))
        request := Keep(DllCall("winhttp\WinHttpOpenRequest", "ptr", handles[2], "str", "GET", "str", part[4], "ptr", 0, "ptr", 0, "ptr", 0, "uint", secure ? 0x800000 : 0, "ptr"))
        Must(DllCall("winhttp\WinHttpSetOption", "ptr", request, "uint", 88, "uint*", 1, "uint", 4))     ; a redirect never goes from https to http
        Must(DllCall("winhttp\WinHttpSetOption", "ptr", request, "uint", 63, "uint*", 1 | 4, "uint", 4))   ; no cookies, no Windows sign-in
        Must(DllCall("winhttp\WinHttpSendRequest", "ptr", request, "ptr", 0, "uint", 0, "ptr", 0, "uint", 0, "uint", 0, "uptr", 0))
        Must(DllCall("winhttp\WinHttpReceiveResponse", "ptr", request, "ptr", 0))
        if Told(19) != 200
            return 21
        promised := Told(5), total := 0, data := Buffer(65536)
        if promised > most
            return 22
        loop {
            if gone()
                return 24
            Must(DllCall("winhttp\WinHttpReadData", "ptr", request, "ptr", data, "uint", data.Size, "uint*", &size := 0))
            if !size
                return promised >= 0 && total != promised ? 20 : 0
            if (total += size) > most
                return 22
            if !save(data, size)
                return 23
        }
    } catch
        return 20
    finally {
        while handles.Length
            DllCall("winhttp\WinHttpCloseHandle", "ptr", handles.Pop())
    }

    Must(ok) {
        if !ok
            throw OSError()
        return ok
    }
    Keep(handle) => (Must(handle), handles.Push(handle), handle)
    ; 19: the status; 5: the size. -1 if it was not said
    Told(which) => DllCall("winhttp\WinHttpQueryHeaders", "ptr", request, "uint", which | 0x20000000, "ptr", 0, "uint*", &value := 0, "uint*", 4, "ptr", 0) ? value : -1
}

; ============================== NÚMEROS DE VERSÃO ==============================

; "1.2.3", ou "" se não for exatamente isso.
VersionNumber(text) => RegExMatch(text, "^(?:0|[1-9]\d{0,4})(?:\.(?:0|[1-9]\d{0,4})){2}\z") ? text : ""

; Número a número: 0.1.10 é mais nova que 0.1.9.
VersionIsNewer(version, than) {
    if version = "" || than = ""
        return false
    new := StrSplit(version, "."), old := StrSplit(than, ".")
    loop 3
        if new[A_Index] != old[A_Index]
            return Integer(new[A_Index]) > Integer(old[A_Index])
    return false
}
