#Requires AutoHotkey v2.0 64-bit

#Warn All, Off
; Prova que o ambiente é achado na lista "Ambientes" como a UI Automation a mostra no app 20.10192.0.0: itens de rádio de nome comprido,
; cada um seguido de um botão "<nome>, configurações" que fica quase na altura do item SEGUINTE. O workflow o copia para a pasta
; portátil montada e o roda lá. Saída: 0 passou; 1 falhou, com a lista em stdout. Os nomes são inventados.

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

; word: o que o botão escreve depois do nome; "" para uma lista sem os botões.
Rows(names, word := ", configurações", marked := "", automatic := true) {
    rows := [Item(50009, "Ambientes", 116, 267), Item(50026, "", 46, 117)], y := 0
    Pair(name, about) {
        rows.Push(Item(50013, name about, y, , name = marked))
        if word != "" && (automatic || name != "Automático")
            rows.Push(Item(50000, name word, y + 20, 21))
        y += 23
    }
    Pair("Automático", " escolhe o melhor ambiente para cada tarefa")
    for name in names
        Pair(name, " ambiente remoto com acesso restrito a endereços de confiança")
    rows.Push(Item(50011, "Novo ambiente", y), Item(50026, "Outras máquinas", y + 85, 132), Item(50013, "Servidor este computador, conectado", y + 54), Item(50011, "Adicionar conexão SSH", y + 116))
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

FileAppend(Problems = "" ? "ok: a lista de ambientes, " Checks " conferências`n" : Problems, "*", "UTF-8")
ExitApp(Problems = "" ? 0 : 1)
