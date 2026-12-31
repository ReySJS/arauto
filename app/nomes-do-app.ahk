#Requires AutoHotkey v2.0 64-bit

; nomes-do-app: a única tabela com os textos do app do Claude, um bloco por idioma. O idioma do app é descoberto pelo que está
; na tela (DetectApp, chamado pelo acessibilidade.ahk e pelo botoes.ahk) e não tem relação com o idioma do programa.
;
; Português: conferido no app em uso. Inglês e espanhol: lidos nos arquivos de tradução do instalador oficial do app
; (20.10192.1), pelo mesmo identificador de cada rótulo em português; a criação da Central com eles foi testada no app em 31/12/2026.
; Um campo é um texto ou uma lista de alternativas (o espanhol da América Latina e o da Espanha diferem em alguns). Um campo
; vazio nunca casa com nada: o programa para e diz como terminar à mão. Nome sem fonte fica vazio, nunca traduzido por palpite.
;   voice       botão de voz                dictate   fica logo à esquerda dele
;   hangUp      no lugar do de voz durante uma chamada, também no rascunho de uma sessão nova
;   more        antes do título: "⋯" da sessão, no topo e em cada linha da barra lateral
;   hideSidebar só existe com a barra aberta; showSidebar, só com ela fechada
;   environment antes do nome do ambiente, embaixo do campo de mensagem
;   runsOn      antes de cloud ou do nome do ambiente, no botão ao lado de zero; runIn é o título da lista dele
;   runFrame    quantas letras esse botão tem além do nome (só em português, onde foi contado antes de se conhecer o texto)
;   zero        item do seletor e chip de "sem repositório"
; A lista do primeiro botão tem environments. Lá dentro, vistos no app 20.10192.0.0: automatic, os ambientes de nuvem e
; newEnvironment; depois, sob machines, os computadores e as opções de adicionar mais. Um texto errado aqui faz parar ou perguntar.
;   settingsOf  o que vem depois do nome no botão de configurações de cada item dessa lista
;   newSession  o botão de sessão nova; só é citado nos avisos, nunca procurado
;   rename, copyLink e pin são itens do menu ⋯ da sessão; archived é o aviso no rodapé de uma sessão arquivada
;   known       outros textos de interface que podem aparecer inteiros no diagnóstico; dos demais sai só a forma (CentralListName)
;   shape       palavras com que o app descreve um item; no meio de um texto desconhecido só elas aparecem no diagnóstico
global AppNames := Map(
    "pt", {
        voice: "Falar com o Claude", hangUp: "Encerrar chamada", dictate: "Ditar", more: "Mais opções para ",
        hideSidebar: "Ocultar barra lateral", showSidebar: "Mostrar barra lateral",
        environment: "Ambiente: ", runsOn: "Executado em: ", runFrame: 14, runIn: "Executar em",
        zero: "Começar do zero", cloud: "Nuvem", local: "Local", environments: "Ambientes", automatic: "Automático",
        newEnvironment: "Novo ambiente", machines: "Outras máquinas", addSsh: "Adicionar conexão SSH", addComputer: "Adicionar um computador",
        folders: "Pastas", repositories: "Repositórios", openFolder: "Abrir uma pasta", recents: "Recentes", settingsOf: ", configurações",
        newSession: "Nova sessão", rename: "Mudar o nome", copyLink: "Copiar link", pin: "Fixar", unpin: "Desafixar", archived: "sessão está arquivada",
        add: "Adicionar", model: "Modelo",
        known: ["SSH", "WSL", "Ambiente", "Adicionar ambiente", "Criar ambiente", "Editar ambiente", "Editar ambiente de nuvem", "Gerenciar ambientes",
            "Repositório", "Adicionar repositório", "Selecionar repositório", "Sem repositório", "Nenhum repositório", "Nenhum", "Nenhuma", "Nenhuma pasta", "Este computador",
            "Procurar", "Buscar", "Pesquisar", "Padrão", "Renomear", "Arquivar", "Excluir", "Apagar", "Compartilhar", "Abrir em uma nova janela",
            "Pastas, repositórios, ambientes", "Enviar", "Menu"],
        shape: "|ambiente|ambientes|nuvem|local|editar|configurar|configuração|configurações|adicionar|pasta|repositório|computador|máquina|rede|acesso|modelo|"
            . "|executar|executando|executado|execução|rodar|rodando|onde|em|no|na|de|do|da|com|sem|para|e|ou|o|a|um|uma|selecionado|selecionada|marcado|atual|padrão|automático|"
            . "|sessão|sessões|tarefa|escolhe|escolher|usa|usar|melhor|cada|internet|restrito|restrita|completo|completa|limitado|limitada|confiável|conectado|desconectado|disponível|"},
    "en", {
        voice: "Talk to Claude", hangUp: "End call", dictate: "Dictate", more: "More options for ",
        hideSidebar: "Hide sidebar", showSidebar: "Show sidebar",
        environment: "Environment: ", runsOn: "Runs on: ", runFrame: 0, runIn: "Runs on",
        zero: "Start from scratch", cloud: "Cloud", local: "Local", environments: "Environments", automatic: "Auto",
        newEnvironment: "New environment", machines: "Other machines", addSsh: "Add SSH connection", addComputer: "Add a computer",
        folders: "Folders", repositories: "Repositories", openFolder: "Open a folder", recents: "Recent", settingsOf: ", settings",
        newSession: "New session", rename: "Rename", copyLink: "Copy link", pin: "Pin", unpin: "Unpin", archived: "session is archived",
        add: "Add", model: "Model",
        known: ["SSH", "WSL", "No folder", "This computer", "Search folders, repos, environments"],
        shape: "|environment|environments|cloud|local|edit|settings|add|folder|repository|computer|machine|network|access|model|"
            . "|run|runs|running|where|on|in|of|the|with|without|for|and|or|a|an|selected|checked|current|default|auto|automatic|"
            . "|session|sessions|task|choose|chooses|use|uses|best|each|internet|restricted|full|limited|trusted|connected|disconnected|available|"},
    "es", {
        voice: "Hablar con Claude", hangUp: "Finalizar llamada", dictate: "Dictar", more: "Más opciones para ",
        hideSidebar: "Ocultar barra lateral", showSidebar: "Mostrar barra lateral",
        environment: "Entorno: ", runsOn: "Se ejecuta en: ", runFrame: 0, runIn: "Se ejecuta en",
        zero: "Empezar desde cero", cloud: "Nube", local: "Local", environments: "Entornos", automatic: "Automático",
        newEnvironment: "Nuevo entorno", machines: "Otras máquinas", addSsh: ["Agregar conexión SSH", "Añadir conexión SSH"], addComputer: ["Agregar una computadora", "Añadir un ordenador"],
        folders: "Carpetas", repositories: "Repositorios", openFolder: "Abrir una carpeta", recents: "Recientes", settingsOf: [", configuración", ", ajustes"],
        newSession: "Nueva sesión", rename: ["Cambiar nombre", "Renombrar"], copyLink: "Copiar enlace", pin: "Fijar", unpin: "Desfijar", archived: "sesión está archivada",
        add: ["Agregar", "Añadir"], model: "Modelo",
        known: ["SSH", "WSL", "Sin carpeta", "Esta computadora", "Este ordenador", "Buscar carpetas, repos, entornos", "Carpetas, repositorios, entornos"],
        shape: "|entorno|entornos|nube|local|editar|configurar|configuración|ajustes|agregar|añadir|carpeta|repositorio|computadora|ordenador|máquina|red|acceso|modelo|"
            . "|ejecutar|ejecuta|ejecutando|se|dónde|en|de|del|el|la|con|sin|para|y|o|un|una|seleccionado|seleccionada|marcado|actual|predeterminado|automático|"
            . "|sesión|sesiones|tarea|elige|elegir|usa|usar|mejor|cada|internet|restringido|completo|limitado|confiable|conectado|desconectado|disponible|"})

; Os campos que são itens da interface: em português são os que as listas mostram, e nenhum é o nome de um ambiente.
global AppOptions := ["zero", "cloud", "local", "environments", "automatic", "newEnvironment", "machines", "addSsh", "addComputer", "folders", "repositories", "openFolder", "recents"]

global CentralAppLanguage := ""             ; o do app, ou "" enquanto não foi descoberto
global CentralApp := AppNames["pt"]         ; o bloco em uso; sem descobrir, vale o português

UseApp(language) {
    global CentralAppLanguage := language, CentralApp := AppNames[language = "" ? "pt" : language]
}

; As alternativas de um campo, ou de um texto ou lista já lidos dele, sem os vazios.
AppWords(value) {
    words := []
    for word in value is Array ? value : [value]
        if word != ""
            words.Push(word)
    return words
}

AppIs(text, value) {
    for word in AppWords(value)
        if text = word
            return true
    return false
}

; O mesmo, com maiúsculas e minúsculas iguais: para os nomes de botões, que não podem se confundir com o título de uma sessão.
AppNamed(text, value) {
    for word in AppWords(value)
        if text == word
            return true
    return false
}

; Quantas letras do começo do texto são este campo; 0 se ele não começa assim.
AppStart(text, value) {
    for word in AppWords(value)
        if InStr(text, word, true) = 1
            return StrLen(word)
    return 0
}

; Para usar no meio de uma expressão regular; um campo vazio vira algo que nunca casa.
AppPattern(value) {
    pattern := ""
    for word in AppWords(value)
        pattern .= (pattern = "" ? "" : "|") "\Q" word "\E"
    return pattern = "" ? "(?!)" : "(?:" pattern ")"
}

; O rótulo como a pessoa o vê no app dela, entre aspas, com as alternativas. App não descoberto: os do idioma do programa.
AppSays(field) {
    text := ""
    for word in AppWords((CentralAppLanguage = "" ? AppNames[CurrentLanguage()] : CentralApp).%field%)
        text .= (text = "" ? "" : " " T("ou") " ") "`"" word "`""
    return text
}

; O idioma do app pelos textos que estão na tela, ou "". "Ocultar barra lateral" e "Automático" são iguais em português e em
; espanhol: só contam os nomes que decidem. names: de botões. lines: lidas pelo OCR. Empate não decide.
DetectApp(names, lines := []) {
    best := "", most := 0, tied := false
    for language, app in AppNames {
        seen := Map()
        for name in names
            for field in ["voice", "hangUp", "dictate", "zero", "more", "environment", "runsOn"]
                if A_Index > 4 ? AppStart(name, app.%field%) : AppNamed(name, app.%field%)
                    seen[field] := 1
        for line in lines
            for field in ["zero", "rename", "copyLink", "archived", "environments", "newEnvironment", "machines", "runsOn"]
                for word in AppWords(app.%field%)
                    if field = "zero" || field = "archived" || field = "runsOn" ? InStr(Fold(line), Fold(word)) : Fold(line) = Fold(word)
                        seen[field] := 1
        if seen.Count > most
            best := language, most := seen.Count, tied := false
        else if seen.Count = most
            tied := true
    }
    return most && !tied ? best : ""
}

; O texto sem acentos, do mesmo tamanho, para comparar o que o OCR leu: o reconhecedor de um idioma erra os acentos de outro.
Fold(text) {
    static plain := Map("á", "a", "à", "a", "â", "a", "ã", "a", "ä", "a", "é", "e", "ê", "e", "è", "e", "ë", "e", "í", "i", "î", "i", "ì", "i", "ï", "i",
        "ó", "o", "ô", "o", "õ", "o", "ò", "o", "ö", "o", "ú", "u", "ü", "u", "ù", "u", "û", "u", "ç", "c", "ñ", "n")
    out := ""
    for letter in StrSplit(StrLower(text))
        out .= plain.Get(letter, letter)
    return out
}
