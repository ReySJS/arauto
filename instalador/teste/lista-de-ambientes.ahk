#Requires AutoHotkey v2.0 64-bit

#Warn All, Off
; Prova que o ambiente é achado na lista "Ambientes" como a UI Automation a mostra no app 20.10192.0.0: itens de rádio de nome comprido,
; cada um seguido de um botão "<nome>, configurações" que fica quase na altura do item SEGUINTE. O workflow o copia para a pasta
; portátil montada e o roda lá. Saída: 0 passou; 1 falhou, com a lista em stdout. Os nomes são inventados.
; Faz o mesmo com o app em inglês e em espanhol, da América Latina e da Espanha, com os rótulos do nomes-do-app.ahk, e confere que o idioma do
; app é descoberto pelos botões, sem que um nome igual em dois idiomas vire dois candidatos, e que um idioma desconhecido para. As listas são simuladas.

#Include "produto.ahk"
#Include "configuracao.ahk"
#Include "diagnostico.ahk"
#Include "botoes.ahk"
#Include "acessibilidade.ahk"
#Include "lista.ahk"
#Include "passos.ahk"
#Include "atalho.ahk"
CentralLog(text) => 0
CentralBanner(on) => 0
CentralTellHologram(what, phrase := 0) => 0
global CentralFinder := {Read: (*) => []}, Problems := "", Checks := 0   ; the text reader sees nothing: the names have to be enough

Item(type, name, y, h := 24, chosen := false) => {type: type, name: name, x: type = 50000 ? 202 : 244, y: y, w: type = 50000 ? 142 : 224, h: h, key: type name y,
    invoke: true, expand: false, select: type = 50013, toggle: false, chosen: chosen, popup: false}

; O rótulo do app neste idioma; at: qual das alternativas.
Own(field, at := 1) => (words := AppWords(CentralApp.%field%))[Min(at, words.Length)]

; word: o que o botão escreve depois do nome; "" para uma lista sem os botões.
Rows(names, word := ", configurações", marked := "", automatic := true, at := 1) {
    auto := Own("automatic")
    rows := [Item(50009, Own("environments"), 116, 267), Item(50026, "", 46, 117)], y := 0
    Pair(name, about) {
        rows.Push(Item(50013, name about, y, , name = marked))
        if word != "" && (automatic || name != auto)
            rows.Push(Item(50000, name word, y + 20, 21))
        y += 23
    }
    Pair(auto, " escolhe o melhor ambiente para cada tarefa")
    for name in names
        Pair(name, " ambiente remoto com acesso restrito a endereços de confiança")
    rows.Push(Item(50011, Own("newEnvironment"), y), Item(50026, Own("machines"), y + 85, 132), Item(50013, "Servidor este computador, conectado", y + 54), Item(50011, Own("addSsh", at), y + 116))
    return rows
}

; O que o programa decide para o nome: grupo, quantidade, posição do item e se é o marcado.
Decide(rows, name) {
    list := {base: CentralList.Prototype, hwnd: 0, fresh: rows, rows: CentralTitled(rows)}
    list.ByStart(name), found := CentralEnvironmentAmong(list.rows, name)
    return found.where " " found.items.Length (found.items.Length = 1 && found.where = "nuvem" ? " em " found.items[1].y " " (list.Marked(name) ? "marcado" : "livre") : "")
}

Expect(what, got, wanted) {
    global Checks += 1
    if got != wanted
        global Problems .= what ": " got ", e não " wanted "`n"
}

names := ["Azul", "Nuvem Teste", "Nuvem Teste Dois", "Mar Azul"]
for label, make in Map("com os botões", (marked) => Rows(names, , marked), "outra palavra nos botões", (marked) => Rows(names, " | opções", marked),
    "sem o botão de Automático", (marked) => Rows(names, , marked, false), "sem os botões", (marked) => Rows(names, "", marked))
    for name in names {
        Expect(label ", " name, Decide(make("Automático"), name), "nuvem 1 em " 23 * A_Index " livre")
        Expect(label ", " name " marcado", Decide(make(name), name), "nuvem 1 em " 23 * A_Index " marcado")
    }
Expect("só o começo de outro", Decide(Rows(["Azul Claro"]), "Azul"), "não 0")
Expect("só o fim de outro", Decide(Rows(["Mar Azul"]), "Azul"), "não 0")
Expect("repetido", Decide(Rows(["Azul", "Verde", "Azul"]), "Azul"), "nuvem 2")
Expect("só em Outras máquinas", Decide(Rows(["Azul"]), "Servidor"), "outra 1")
for row in CentralTitled(Rows(names))
    if row.type = 50000
        Problems .= "o botão de configurações continua na lista: " row.name "`n"

; O segundo botão do rascunho: 14 letras além do nome
for text, wanted in Map("Configuração: Azul", "certo sim", "Executando em Azul", "talvez sim", "Configuração: Mar Azul", "talvez não", "Configuração: Verde", " não", "Configuração: Azul Claro", " não")
    Expect(text, CentralNameHolds(text, "Azul") " " (CentralInFrame(text, "Azul") ? "sim" : "não"), wanted)

; O app nos outros idiomas. "Automático" é o nome mais arriscado: "Auto", em inglês, também é o começo de outras palavras
for one in [["en", 1], ["es", 1], ["es", 2]] {
    UseApp(one[1]), at := one[2], label := one[1] " " at, word := Own("settingsOf", at), names := ["Azul", "Autobahn Test", "Test Cloud", "Mar Azul"]
    for name in names {
        Expect(label ", " name, Decide(Rows(names, word, Own("automatic"), , at), name), "nuvem 1 em " 23 * A_Index " livre")
        Expect(label ", " name " marcado", Decide(Rows(names, word, name, false, at), name), "nuvem 1 em " 23 * A_Index " marcado")
        Expect(label ", " name " sem os botões", Decide(Rows(names, "", name, , at), name), "nuvem 1 em " 23 * A_Index " marcado")
    }
    Expect(label ", só o começo de outro", Decide(Rows(["Azul Claro"], word, , , at), "Azul"), "não 0")
    Expect(label ", só em outras máquinas", Decide(Rows(["Azul"], word, , , at), "Servidor"), "outra 1")
    Expect(label ", repetido", Decide(Rows(["Azul", "Verde", "Azul"], word, , , at), "Azul"), "nuvem 2")
    for name in AppWords(CentralApp.automatic)
        Expect(label ", opção do app não é ambiente", Decide(Rows(["Azul"], word, , , at), name), "não 0")
    for text, wanted in Map("Azul", "certo sim", "Azul Claro", " não", "Mar Azul", " não")
        Expect(label ", o segundo botão com " text, CentralNameHolds(Own("runsOn") text, "Azul") " " (CentralInFrame(Own("runsOn") text, "Azul") ? "sim" : "não"), wanted)
    Expect(label ", sem o começo de sempre não é prova", CentralInFrame("Azul 12345678901234", "Azul"), 0)
}

; O idioma do app pelos botões à vista
Screen(language, at := 1) {
    UseApp(language), names := ["Azul"]
    for field in ["hideSidebar", "dictate", "voice"]
        names.Push(Own(field, at))
    names.Push(Own("more", at) "Minha sessão", Own("environment", at) "Azul")
    return names
}
for one in [["pt", 1], ["en", 1], ["es", 1], ["es", 2]]
    Expect("idioma do app " one[1] " " one[2], DetectApp(Screen(one*)), one[1])
Expect("alemão, que não conheço", DetectApp(["Seitenleiste ausblenden", "Diktieren", "Mit Claude sprechen", "Weitere Optionen für Test", "Umgebung: Test"]), "")
Expect("só um nome igual em dois idiomas não decide", DetectApp(["Ocultar barra lateral"]), ""), Expect("nada na tela", DetectApp([]), "")
Expect("pelo texto lido, com os acentos trocados", DetectApp([], ["Mover", "Cambiar nombre", "Copiar enlace"]) DetectApp([], ["Mudar o nome", "Copiar link"]) DetectApp([], ["Rename", "Copy link"]) DetectApp([], ["Umbenennen"]), "espten")

; Cada botão conta uma vez só, também o que tem o mesmo nome em português e em espanhol, e a troca de idioma vale no uso seguinte
class Simulated extends CentralAccessibilityFinder {
    list := [], notes := ""
    Buttons(hwnd) => this.list
    Note(text) => this.notes .= text "`n"
}
finder := Simulated()
for language in ["pt", "es", "en", "pt"] {
    finder.list := [], finder.notes := ""
    for name in Screen(language)
        finder.list.Push({name: name, usable: true, expand: true, invoke: true, top: true, x: 9, y: 9, w: 9, h: 9})
    names := []
    for b in finder.list
        names.Push(b.name)
    UseApp(DetectApp(names))
    Expect("um candidato, em " language, (finder.SidebarToggle(0) != false) (finder.Voice(0) != false) (finder.SessionMenu(0) != false) InStr(finder.notes, "candidatos"), "1110")
}

; O roteiro à mão cita o app da pessoa, com as alternativas; sem saber o idioma dele, o do programa
UseApp("es"), UseLanguage("en"), Expect("rótulos do app no roteiro", AppSays("rename"), '"Cambiar nombre" or "Renombrar"')
UseApp(""), UseLanguage("en"), Expect("app desconhecido: os do programa", AppSays("rename"), '"Rename"'), UseLanguage("pt")
Expect("um campo vazio nunca casa", AppIs("", "") AppNamed("", []) AppStart("x", "") (RegExMatch("x", AppPattern("")) > 0), "0000")
for language, id in Map("pt", 0x816, "es", 0x80A, "en", 0x407)
    Expect("Windows " id, LanguageOfWindows(id), language)

FileAppend(Problems = "" ? "ok: a lista de ambientes, " Checks " conferências`n" : Problems, "*", "UTF-8")
ExitApp(Problems = "" ? 0 : 1)
