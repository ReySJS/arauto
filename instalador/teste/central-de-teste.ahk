#Requires AutoHotkey v2.0 64-bit

; Confere o que muda no instalador de teste e que, sem ele, nada disso existe. Uma janela daqui faz de app do Claude, com a Central
; de verdade na tela: o link dela não pode ser lido nem trocado, e a janela não pode receber nada.

#Warn All, Off
EnvSet("LOCALAPPDATA", A_Temp "\teste-versao-" A_TickCount), DirCreate(EnvGet("LOCALAPPDATA"))
#Include "produto.ahk"
#Include "configuracao.ahk"
#Include "diagnostico.ahk"
#Include "medidor.ahk"
#Include "botoes.ahk"
#Include "acessibilidade.ahk"
#Include "lista.ahk"
#Include "janela-pergunta.ahk"
#Include "passos.ahk"
#Include "atalho.ahk"
#Include "versao-de-teste.ahk"
global Bad := 0, Logged := "", CentralFinder := FakeFinder()
UseLanguage("en")

CentralLog(text) {
    global Logged .= text "`n"
}
CentralBanner(on, reading := false) => 0
CentralTellHologram(what, phrase := 0) => 0
Expect(what, got, wanted) {
    global Bad += !(got == wanted)
    FileAppend((got == wanted ? "ok: " what : "FALHOU: " what ": veio [" got "], esperava [" wanted "]") "`n", "*", "UTF-8")
}

; O app: em que idioma está e as linhas da barra lateral que foram procuradas
class FakeFinder {
    app := "", asked := "", foreign := false, noOcr := false
    Refresh() => UseApp("")
    ReadyFor(hwnd) => (UseApp(this.app), this.app != "")
    SidebarRow(hwnd, title) {
        this.asked .= title = "" ? "" : title "|"
        return false
    }
    SidebarOpen(hwnd) => true
    Voice(hwnd) => {x: 0, y: 0}
    Archived(hwnd) => false
    HangUp(hwnd) => false
    SessionMenu(hwnd) => false
    Missing() => []
    NoteNames(hwnd, moment) => 0
}

; "" se deu certo, com a janela no fim; senão, a chave do que parou
Try_() {
    global Logged := "", CentralAgreed := true
    CentralFinder.asked := ""
    try return CentralShow() = App.Hwnd ? "abriu" : "não abriu"
    catch as err
        return err.Message
}

for pair in [["0.1.8.900", "0.1.9"], ["0.1.8.65535", "0.1.9"], ["1.2.0.901", "1.2.1"], ["0.1.9.0", ""], ["0.1.9.899", ""], ["0.0.98.0", ""], ["9.9.9.0", ""], ["", ""], ["0.1.9", ""]]
    Expect("número [" pair[1] "]", TestedVersion(pair[1]), pair[2])
Expect("a partir do código não é teste", TestBuild, "")

App := Gui(, "Central — Claude"), typed := App.AddEdit("w300 h100"), App.Show("NoActivate"), typed.Focus()
CentralAppWin := "ahk_id " App.Hwnd, CentralNewSessionLink := A_ComSpec " /c exit"
CentralDraftFirstWait := 300, CentralPickerTimeout := 300, CentralLinkOpenTimeout := 300, CentralAppTimeout := 3000
WritePairs(CentralConfigFile, Map("Nome", "Pessoa de Teste")), ReplaceFile(CentralPromptFile, "As instruções de verdade."), mine := "https://claude.ai/code/session_deverdade"
ReplaceFile(ProductData "\link.txt", mine), files := CentralLinkFile "|" CentralPendingFile

; A versão publicada: "Central", o link e as instruções de sempre, sem perguntar pelo idioma antes
CentralFinder.app := "es", Expect("publicada: abre a Central", Try_(), "abriu")
Expect("publicada: nada trocado", CentralTitle " " (files = CentralLinkFile "|" CentralPendingFile) " " CentralSettings.prompt, "Central 1 As instruções de verdade.")
Expect("publicada: nada de teste no registro", InStr(Logged, "teste"), 0), TestPrepare(), TestLeaveTheReal(App.Hwnd)
Expect("publicada: preparar e proteger não fazem nada", CentralTitle " " TestOnTheReal(App.Hwnd), "Central 0")

TestBuild := "0.1.9"
CentralFinder.app := "", Expect("teste, idioma do app desconhecido: para", Try_(), T("teste_sem_idioma"))
Expect("e não procurou nada", CentralFinder.asked CentralTitle, "Central")
for language in LanguageOrder {
    title := "Central teste " StrUpper(language), CentralFinder.app := language, App.Title := "Central — Claude"
    Expect(title ": com a de verdade na tela, para sem tocar nela", Try_(), T("sem_rascunho"))
    Expect(title ": só ela foi procurada", RegExReplace(CentralFinder.asked, "\Q" title "\E\|"), "")
    Expect(title ": arquivos próprios", CentralLinkFile " " CentralPendingFile, ProductData "\link-teste-" language ".txt " ProductData "\pendente-teste-" language ".txt")
    Expect(title ": instruções no idioma do app", CentralSettings.prompt == TextIn(language, "teste_instrucoes") && StrLen(CentralSettings.prompt) > 80, true)
    App.Title := title " — Claude", Expect(title ": aberta, é ela que vem", Try_(), "abriu")
}
App.Title := "Central — Claude"
try CentralRenameSession(App.Hwnd), stopped := "mudou"
catch as err
    stopped := err.Message
Expect("mudar o nome da de verdade: para", stopped, T("teste_na_de_verdade"))
Expect("nada escrito na janela, e o link dela igual", typed.Value FileRead(ProductData "\link.txt"), mine)
folder := EnvGet("LOCALAPPDATA")
try DirDelete(folder, 1)
ExitApp(Bad ? 1 : 0)
