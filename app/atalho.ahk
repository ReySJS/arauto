#Requires AutoHotkey v2.0 64-bit

; atalho: o fluxo que traz a sessão "Central" do app do Claude para a frente. Só define funções e valores;
; quem o chama é o auxiliar.ahk. Se a sessão não existir, cria: nova sessão de Claude Code na nuvem (no ambiente que o
; app já usa ou no da configuração, "Começar do zero", sem repositório), cola o prompt.txt, envia, renomeia para "Central" e
; confere o botão de voz. Cada passo espera um estado da tela; se não vier, tenta a reserva e, se ela falhar, para
; com um aviso que diz o que a pessoa faz à mão. Antes de enviar, parar não deixa nada criado; depois de enviar, o
; pendente.txt lembra que já há uma sessão, para nunca criar a segunda.
; Os nomes dos passos são textos fixos: vão para o diagnóstico, que não pode levar nada da pessoa.
; O que ainda não foi visto no app real está marcado com A-CONFIRMAR-NO-APP, aqui e nos arquivos vizinhos.
; Achar botões e textos na tela é com o botoes.ahk; o que é de cada pessoa vem do configuracao.ahk.

; ============================== CONFIGURAÇÃO ==============================

; Título exato da sessão. A janela do app se chama "<título> — Claude".
global CentralTitle := "Central"

; Janelas do app do Claude (o Claude Code de terminal também é claude.exe, mas não é desta classe).
global CentralAppWin := "ahk_exe claude.exe ahk_class Chrome_WidgetWin_1"

; Link que o "Copiar link" da sessão põe na área de transferência, hoje
; https://claude.ai/code/cshk_<chave>. O programa o reabre trocando https:// por claude://.
global CentralSessionLinkPattern := "https://claude\.ai/code/(?:cshk|cse|session)_[\w-]+"

; Abre o rascunho de uma sessão nova. Com ?environment=<código> ele já vem no ambiente (visto no app real).
; A-CONFIRMAR-NO-APP: que sem o código ele também abra o rascunho. A documentação só mostra este link com ssh_host.
global CentralNewSessionLink := "claude://code/new"

; Se a barra lateral estava recolhida e o programa a abriu para procurar a Central, recolhe de novo.
global CentralRestoreSidebar := true

; Esperas máximas (ms).
global CentralAppTimeout      := 60000  ; app abrir/vir para a frente
global CentralDraftTimeout    := 30000  ; rascunho carregar
global CentralDraftFirstWait  := 12000  ; idem, antes de tentar a reserva
global CentralPickerTimeout   := 5000   ; seletor ou menu abrir/fechar
global CentralSendTimeout     := 10000  ; botão de enviar ficar ativo depois de colar
global CentralSessionTimeout  := 60000  ; página da sessão aparecer depois de enviar
global CentralRenameTimeout   := 10000  ; título virar "Central"
global CentralTitleStableMs   := 4000   ; o título tem de continuar "Central" por este tempo, contado enquanto ela é fixada
global CentralVoiceTimeout    := 20000  ; botão de voz aparecer
global CentralLinkOpenTimeout := 30000  ; link salvo abrir a Central
global CentralHangUpTimeout   := 10000  ; chamada de voz terminar depois do clique
global CentralCallTimeout     := 15000  ; chamada de voz começar depois do clique

; ==========================================================================

global CentralSettings := ""    ; o que o CentralLoadConfig devolveu
global CentralCurrentStep := ""
global CentralSessionSent := false
global CentralSessionSeen := false  ; the session page was seen after sending
global CentralCreating := false
global CentralCreated := ""     ; com a Central recém-criada, "pronta" ou o que ficou faltando
global CentralAgreed := false   ; a pessoa acabou de concordar com a criação, na janela da primeira vez
global CentralPath := ""        ; passos e reservas usados, para o diagnóstico
global CentralPendingFile := ProductData "\pendente.txt"   ; existe do envio até a sessão ganhar o nome

; Devolve a janela da Central, ou 0 se a pessoa não quis criar. Erro: algum passo não deu certo.
; inCall() é a mesma do CentralStartVoice.
CentralShow(inCall := () => false) {
    global CentralSessionSent := false, CentralCreating := false, CentralCreated := "", CentralPath := ""
    global CentralSettings, CentralCreating, CentralCreated
    CentralSetStep("0 · ler a configuração")
    CentralSettings := CentralLoadConfig()
    CentralSetStep("1 · procurar a Central")
    ; Uma janela "Central" pode estar mostrando a Central arquivada: aí ela não serve.
    if hwnd := CentralFind() {
        CentralFocus(hwnd)
        if CentralState(hwnd, 3000) != "arquivada" {
            CentralForgetPending()
            return hwnd
        }
    }
    savedClip := ClipboardAll()
    try {
        if hwnd := CentralOpenFromSidebar() {
            CentralForgetPending()
            if !FileExist(CentralLinkFile)
                try CentralSaveLink(hwnd)  ; para achar a Central depois com a barra lateral fechada ou rolada
            return hwnd
        }
        state := CentralTryOpenSaved()
        if state = "ok"
            return CentralFind()
        ; Última tentativa antes de perguntar: abrir a barra lateral recolhida e procurar de novo.
        if hwnd := CentralOpenFromSidebar(true) {
            CentralForgetPending()
            try CentralSaveLink(hwnd)  ; o link salvo faltava ou estava velho
            return hwnd
        }
        if FileExist(CentralPendingFile) {
            CentralSetStep("1 · há uma sessão criada sem o nome")
            choice := CentralAsk("Falta dar o nome à sua Central", "Da última vez criei uma sessão, mas não consegui dar a ela o nome Central.`n`n"
                . "No app do Claude, abra essa sessão (deve ser a mais recente), clique nos três pontos ao lado do título, escolha `"" CentralRenameLabel
                . "`" e escreva Central. Depois clique em `"Já dei o nome`".`n`nSe essa sessão não existe mais, crio outra.",
                [["Já dei o nome", "Yes"], ["Criar outra", "No"], ["Cancelar", "Cancel"]])
            if choice = "Cancel"
                return 0
            if choice = "Yes" {
                if hwnd := CentralFind() || CentralOpenFromSidebar() || CentralOpenFromSidebar(true) {
                    CentralForgetPending(), CentralFocus(hwnd)
                    try CentralSaveLink(hwnd)
                    return hwnd
                }
                throw Error("Ainda não achei uma sessão chamada Central. Deixe-a aberta na janela do app e tente de novo.")
            }
        } else if !(CentralAgreed && state = "none") && !CentralAskCreate(state)
            return 0
        if !CentralEndCall(inCall)
            return 0
        CentralCreating := true
        CentralPreflight()
        CentralBanner(true)
        warnings := CentralCreate()
        CentralCreating := false
        CentralCreated := warnings ? warnings : "pronta"
        return CentralFind()
    } finally {
        CentralBanner(false)
        A_Clipboard := savedClip
    }
}

; Clica no botão de voz da Central, só com a certeza de que não há chamada: com uma em andamento, o clique poderia
; mexer nela. inCall() devolve true ou false e dá erro quando não dá para saber.
CentralStartVoice(hwnd, inCall) {
    CentralSetStep("6 · ligar a voz")
    if inCall() {
        CentralFinder.NoteNames(hwnd, "em_chamada")
        return "já havia uma chamada"
    }
    CentralFocus(hwnd)
    if !button := CentralWaitFor(() => CentralFinder.Voice(hwnd), CentralPickerTimeout)
        throw Error("A Central está aberta, mas não achei o botão de voz.`n`nClique você nele: fica à direita do campo de mensagem. Se houver texto no campo, apague antes, porque ele esconde o botão.")
    if inCall()
        return "já havia uma chamada"
    if !WinActive(hwnd)
        throw Error("A janela da Central saiu da frente antes do clique. Não cliquei em nada.")
    CentralFinder.Press(button)
    if !CentralWaitFor(inCall, CentralCallTimeout) {
        ; O botão continua lá, então acionar pelo nome não fez nada: uma vez, com um clique.
        if button.HasOwnProp("element") && (button := CentralFinder.Voice(hwnd)) && !inCall() && WinActive(hwnd) {
            CentralNote("reserva: clique no botão de voz")
            CentralClickAt(button.x, button.y)
        }
        if !CentralWaitFor(inCall, CentralCallTimeout)
            throw Error("Cliquei no botão de voz, mas a chamada não começou.`n`nSe o app pediu o microfone, permita. Depois clique você no botão de voz, à direita do campo de mensagem.")
    }
    CentralFinder.NoteNames(hwnd, "em_chamada")
    return "ligada"
}

; ---------- procurar / reabrir ----------

CentralFind() {
    for hwnd in WinGetList(CentralAppWin)
        if CentralIsTitle(WinGetTitle(hwnd))
            return hwnd
    return 0
}

; O app separa com travessão ("Central — Claude"); aceita hífen e meia-risca também.
CentralIsTitle(title) => RegExMatch(title, "^\Q" CentralTitle "\E\s+[-–—]\s+Claude$")

CentralSessionName(title) => RegExReplace(title, "\s+[-–—]\s+Claude$")

; A Central aberta numa sessão que não está na tela: procura a linha "Central" na barra lateral
; (só sessões ativas aparecem nela), clica e espera o título. Devolve a janela, ou 0.
; Com expand, primeiro clica no ícone da barra lateral (para quando ela está recolhida) e,
; com CentralRestoreSidebar, clica de novo no fim para deixá-la como estava.
CentralOpenFromSidebar(expand := false) {
    CentralSetStep("1 · procurar a Central na barra lateral" (expand ? " (abrindo a barra)" : ""))
    if !hwnd := WinExist(CentralAppWin)
        return 0
    CentralFocus(hwnd)
    if expand {
        if CentralFinder.SidebarOpen(hwnd) || !toggle := CentralFinder.SidebarToggle(hwnd)
            return 0
        CentralFinder.Press(toggle)
        row := CentralWaitFor(() => CentralFinder.SidebarRow(hwnd, CentralTitle), CentralPickerTimeout)
    } else
        row := CentralFinder.SidebarRow(hwnd, CentralTitle)
    found := false
    if row {
        CentralFinder.Press(row)
        ; Espera a Central clicada (ativa) substituir uma Central arquivada que estivesse na tela.
        found := CentralWaitFor(() => CentralFind() && CentralState(hwnd, 0) != "arquivada", CentralLinkOpenTimeout)
    }
    if expand && CentralRestoreSidebar && (toggle := CentralFinder.SidebarToggle(hwnd))
        CentralFinder.Press(toggle)
    return found ? hwnd : 0
}

; Estado de uma janela que mostra a Central: "ativa" (botão de voz), "arquivada" (aviso no rodapé)
; ou "incerta" (nenhum dos dois até o tempo acabar, ex.: texto digitado no campo de mensagem).
CentralState(hwnd, timeoutMs) {
    deadline := A_TickCount + timeoutMs
    loop {
        if CentralFinder.Voice(hwnd)
            return "ativa"
        if CentralFinder.Archived(hwnd)
            return "arquivada"
        if A_TickCount >= deadline
            return "incerta"
        Sleep(250)
    }
}

; "ok": abriu · "arquivada" · "notfound": não abriu · "none": sem link salvo
CentralTryOpenSaved() {
    if !FileExist(CentralLinkFile)
        return "none"
    link := Trim(FileRead(CentralLinkFile, "UTF-8"), " `t`r`n")
    if !RegExMatch(link, CentralSessionLinkPattern)
        return "none"
    CentralSetStep("1 · reabrir a Central pelo link salvo")
    try Run(RegExReplace(link, "^https://", "claude://"))
    catch
        return "notfound"
    hwnd := CentralWaitFor(CentralFind, CentralLinkOpenTimeout)
    if !hwnd
        return "notfound"
    CentralFocus(hwnd)
    return CentralState(hwnd, CentralVoiceTimeout) = "arquivada" ? "arquivada" : "ok"
}

CentralAskCreate(state) {
    switch state {
        case "none":
            title := "Criar a sua Central?"
            msg := "Vou criar a sua Central no app do Claude.`n`n"
                . "Se você já tem uma, clique em `"Agora não`", abra-a no app e aperte Win+Alt+C de novo."
        case "notfound":
            title := "Criar uma Central nova?"
            msg := "Não achei mais a sua Central: ela pode ter sido apagada ou estar com outro nome.`n`n"
                . "Se ela ainda existe, clique em `"Agora não`", abra-a no app, mude o nome para Central e aperte Win+Alt+C de novo."
        case "arquivada":
            title := "Criar uma Central nova?"
            msg := "A sua Central está arquivada."
    }
    return CentralAsk(title, msg, [["Criar a Central", "Yes"], ["Agora não", "No"]], state = "none" ? 1 : 2) = "Yes"
}

; ---------- criar ----------

; Durante uma chamada de voz o app esconde o botão de voz, que serve de referência para achar o resto do rascunho, e o texto
; colado poderia ir para a conversa em andamento. Então a chamada termina antes, se a pessoa deixar. False: não deixou.
CentralEndCall(inCall) {
    HangUp() {
        for hwnd in WinGetList(CentralAppWin)
            if button := CentralFinder.HangUp(hwnd)
                return button
        return false
    }
    Talking() {
        if HangUp()
            return true
        try return inCall()
        return false   ; the meters did not answer: the button is what counts
    }
    if !Talking()
        return true
    CentralSetStep("1 · há uma conversa por voz em andamento")
    if CentralAsk("Encerrar a conversa por voz?", "Há uma conversa por voz em andamento no app do Claude. Para criar a Central nova, preciso encerrá-la.",
        [["Encerrar e continuar", "Yes"], ["Agora não", "No"]]) != "Yes"
        return false
    if button := HangUp()
        CentralFinder.Press(button)
    else if Talking()
        throw Error("Não achei o botão de encerrar a conversa por voz. Encerre você no app do Claude e aperte Win+Alt+C de novo.")
    if !CentralWaitFor(() => !Talking(), CentralHangUpTimeout)
        throw Error("A conversa por voz não terminou. Encerre você no app do Claude e aperte Win+Alt+C de novo.")
    return true
}

CentralPreflight() {
    CentralSetStep("0 · conferir os arquivos")
    if (missing := CentralFinder.Missing()).Length {
        list := ""
        for path in missing
            list .= "`n  " path
        throw Error("Faltam arquivos do programa. Instale de novo.`n" list)
    }
}

; Devolve "" ou um aviso que não impede o uso da Central.
CentralCreate() {
    global CentralSessionSent, CentralSessionSeen := false
    prompt := CentralSettings.prompt, byCode := CentralSettings.environmentId != ""

    CentralSetStep("2 · abrir uma sessão nova na nuvem")
    try Run(CentralNewSessionLink (byCode ? "?environment=" CentralSettings.environmentId : ""))
    catch
        throw Error("Não achei o app do Claude neste computador. Instale-o, entre na sua conta e tente de novo.")
    hwnd := WinWaitActive(CentralAppWin, , CentralAppTimeout / 1000)
    if !hwnd && !(hwnd := WinExist(CentralAppWin))
        throw Error("O app do Claude não abriu. Abra-o, entre na sua conta e tente de novo.")
    CentralFocus(hwnd)
    ; Sem o código nada garante que o link trocou de tela: com o menu da sessão no topo, ainda é a sessão de antes.
    Draft() => (byCode || !CentralFinder.SessionMenu(hwnd)) && CentralFinder.Voice(hwnd)
    if !voice := CentralWaitFor(Draft, byCode ? CentralDraftTimeout : CentralDraftFirstWait) {
        ; Reserva: Ctrl+N, o atalho de sessão nova que a documentação do app dá para o Windows
        ; (https://code.claude.com/docs/en/desktop.md, "Keyboard shortcuts"). A-CONFIRMAR-NO-APP.
        ; O nome do botão de sessão nova ainda não é conhecido, então ele não é procurado.
        if !byCode && WinActive(hwnd) {
            CentralNote("reserva: Ctrl+N")
            Send("^n")
            voice := CentralWaitFor(Draft, CentralDraftFirstWait)
        }
        if !voice
            throw Error(CentralFinder.HangUp(hwnd) ? "Há uma conversa por voz em andamento no app do Claude. Encerre-a e tente de novo." : "A tela de sessão nova não apareceu no app do Claude.")
    }

    if byCode
        CentralPrepareByCode(hwnd, voice)
    else
        environment := CentralPrepareByName(hwnd, voice, CentralSettings.environmentName)

    CentralSetStep("3 · colar o prompt")
    CentralPutClipboard(prompt)
    Send("^a^v")
    byKey := false
    if !CentralWaitFor(() => CentralFinder.Send(hwnd, voice), CentralSendTimeout) && !(byKey := CentralComposerHas(prompt)) {
        CentralNote("reserva: clique no campo de mensagem")
        field := CentralFinder.Composer(hwnd, voice)
        CentralClickAt(field.x, field.y)
        CentralPutClipboard(prompt)
        Send("^a^v")
        if !CentralWaitFor(() => CentralFinder.Send(hwnd, voice), CentralSendTimeout) && !(byKey := CentralComposerHas(prompt))
            throw Error("Não consegui colar as instruções no campo de mensagem.")
    }

    CentralSetStep("3 · enviar o prompt")
    button := CentralFinder.Send(hwnd, voice)
    if !byCode && !CentralSameEnvironmentShown(hwnd, button ? button : voice, environment)   ; the row moves with the text: measured from the send button
        throw Error("O ambiente mudou antes do envio, então não enviei. O texto ficou no campo de mensagem: pode apagar.")
    if !button && !byKey
        throw Error("O botão de enviar sumiu antes do clique, então não enviei. O texto ficou no campo de mensagem.")
    CentralFinder.NoteNames(hwnd, "texto_no_campo")
    ; Daqui em diante pode haver uma sessão criada, mesmo que algo falhe.
    try FileAppend(A_Now, CentralPendingFile)
    CentralSessionSent := true
    if button
        CentralFinder.Press(button)
    else {
        CentralNote("reserva: Enter para enviar")
        Send("{Enter}")
    }
    if !CentralWaitFor(() => CentralFinder.SessionMenu(hwnd), CentralSessionTimeout)
        throw Error("Tentei enviar as instruções, mas não vi a sessão abrir.")
    CentralSessionSeen := true

    ; O menu da sessão só existe depois do envio: no rascunho ainda não há sessão para ganhar nome ou ser fixada.
    ; O título gerado pelo app pode chegar depois e sobrescrever o nome. Em vez de parar para vigiar, o programa fixa a sessão
    ; e guarda o link nesse tempo, e confere o nome no fim.
    named := A_TickCount, extras := {pinned: "", done: false, warning: ""}
    loop 4 {
        if !CentralIsTitle(WinGetTitle(hwnd)) {
            ; Com uma "Central" já na barra lateral, o que mudou foi a sessão na tela: volta para ela, sem dar o nome a outra.
            if A_Index > 1 && CentralFinder.SidebarRow(hwnd, CentralTitle) {
                if !CentralOpenFromSidebar()
                    throw Error("Outra sessão foi aberta no app enquanto eu terminava.")
            } else {
                CentralSetStep("4 · renomear para `"" CentralTitle "`"")
                CentralRenameSession(hwnd)
            }
            named := A_TickCount
        }
        if !extras.done
            CentralPinAndSaveLink(hwnd, extras)
        CentralSetStep("4 · conferir o nome")
        while (kept := CentralIsTitle(WinGetTitle(hwnd))) && A_TickCount - named < CentralTitleStableMs
            Sleep(200)
        if kept && extras.done
            break
        CentralNote("o nome na tela mudou")
    }
    if !kept
        throw Error("O app trocou o nome da sessão depois que o mudei.")
    CentralForgetPending()
    warning := extras.warning

    CentralSetStep("5 · conferir a janela e o botão de voz")
    if !CentralFind()
        throw Error("A janela da Central sumiu depois de ganhar o nome.")
    if !CentralWaitFor(() => CentralFinder.Voice(hwnd), CentralVoiceTimeout)
        warning .= (warning = "" ? "" : " ") "Ainda não vi o botão de voz dela: ele aparece à direita do campo de mensagem quando o campo está vazio."
    return warning
}

; Ambiente com código: o rascunho já abriu nele; falta tirar o repositório.
CentralPrepareByCode(hwnd, voice) {
    CentralSetStep("2 · escolher sem repositório, com o código do ambiente")
    envName := CentralSettings.environmentName
    chips := CentralWaitLabels(() => CentralFinder.DraftChips(hwnd, voice, [envName, CentralZeroLabel]), [envName], CentralPickerTimeout)
    if !chips
        throw Error("A sessão nova não abriu no ambiente `"" envName "`". Confira o nome e o código em Configurar, nas opções avançadas.")
    ChipNow() => CentralFinder.DraftChips(hwnd, voice, [envName]).Get(envName, "")
    CentralChooseZero(hwnd, ChipNow)
    ; Os dois chips juntos: "Começar do zero" (sem repositório) e o ambiente.
    if !CentralWaitFor(() => CentralWithoutRepository(hwnd, ChipNow()), CentralPickerTimeout, 300)
        throw Error("Depois de `"" CentralZeroLabel "`" os chips não ficaram `"" CentralZeroLabel "`" + `"" envName "`".")
}

; Ambiente sem código: o que o app já usa ou, com nome, o que tiver exatamente esse nome no seletor. Só devolve o texto
; do botão do ambiente com a certeza de que é nuvem; em qualquer dúvida para, com o prompt ainda não colado.
CentralPrepareByName(hwnd, voice, name) {
    CentralSetStep("2 · conferir o ambiente")
    CentralFinder.NoteNames(hwnd, "rascunho")
    chip := CentralEnvironmentNow(hwnd, voice, name)
    if name != "" && chip.label != name {
        CentralSetStep("2 · escolher o ambiente pelo nome")
        list := CentralList(hwnd, chip, "nome_do_ambiente")
        Look() => (found := list.Exact(name)).Length ? found : ""
        items := list.Open(Look)
        ; O seletor abre só com os recentes; os outros aparecem pela busca. A-CONFIRMAR-NO-APP: que a busca os traga.
        if !items && list.Search(name)
            items := CentralWaitFor(Look, CentralPickerTimeout, 300), list.found := !!items, list.Save()
        if !items || items.Length != 1 {
            list.Close()
            throw Error(items ? "Há mais de um ambiente chamado `"" name "`" no app. Mude o nome de um deles, ou use o código em Configurar."
                : "Não achei o ambiente `"" name "`" no app. Confira o nome em Configurar.")
        }
        ; Ou o botão passa a mostrar o nome, ou mostra só "Nuvem"
        if !list.Choose(items[1], name, () => !list.Strong() && (now := CentralFinder.EnvironmentChip(hwnd, voice, [CentralCloudLabel, name])) && (now.loose || now.label = name || now.label = CentralCloudLabel)) {
            list.Close()
            throw Error("Escolhi `"" name "`" no app, mas não consegui confirmar a troca.")
        }
        chip := CentralEnvironmentNow(hwnd, voice, name)
    }

    CentralSetStep("2 · confirmar que é na nuvem")
    global CentralHiddenName := chip.label   ; in the diagnosis it shows as "(nome)"
    label := chip.label, ask := false, guessed := chip.loose
    if label != CentralCloudLabel {
        group := CentralKindOf(hwnd, chip, label)
        if group != CentralCloudLabel && group != ""
            throw Error("O ambiente que está escolhido no app não é de nuvem. No app, abra uma sessão nova, escolha um de nuvem e tente de novo.")
        ask := group = CentralCloudLabel ? "sim" : "sem prova"
        CentralNote("nuvem pelo seletor: " ask)
    }

    CentralSetStep("2 · escolher `"" CentralZeroLabel "`"")
    ChipNow() => CentralFinder.EnvironmentChip(hwnd, voice, [label])
    CentralChooseZero(hwnd, ChipNow)
    ; Com "Começar do zero" o app troca o botão do ambiente por outro, com outro nome. Se ele não mostrar com certeza o mesmo
    ; ambiente de antes, a pessoa compara com a tela; daqui até o envio, o botão tem de continuar exatamente o mesmo.
    CentralSetStep("2 · confirmar `"" CentralZeroLabel "`" e o ambiente")
    Settled() {   ; the two buttons may change one after the other: the same answer twice
        if !(one := ChipNow()) || !CentralWithoutRepository(hwnd, one)
            return ""
        Sleep(400)
        return (two := ChipNow()) && two.full == one.full ? two : ""
    }
    chip := CentralWaitFor(Settled, CentralPickerTimeout, 300)
    CentralFinder.NoteNames(hwnd, "sem_pasta")
    if !chip
        throw Error("Depois de `"" CentralZeroLabel "`", não consegui ver o ambiente ao lado dele na tela.")
    visual := guessed || chip.loose || chip.label != label
    if visual
        CentralNote("o botão do ambiente não prova o nome")
    Confirm()

    ; Quando a tela não mostra tudo (o nome e a nuvem no mesmo botão), quem confirma é a pessoa.
    static confirmed := ""   ; one answer is enough, also when the person asks to try again
    shown := name = "" ? label : name
    if guessed && name = ""
        shown := CentralFinder.Visible(hwnd, chip) || label   ; the text the person sees, without the rest of the button's name
    if visual
        ask := "sem prova"
    if (ask || visual || name != "" && label != name) && confirmed != shown "|" chip.full {
        question := ask = "sem prova"
            ? "A Central vai nascer no ambiente `"" shown "`"."
                . (visual ? " Confira se é esse o que aparece na janela do Claude, embaixo do campo de mensagem, ao lado de `"" CentralZeroLabel "`"." : "") "`n`n"
                . "Ele é de nuvem? Na lista de ambientes do app do Claude, os de nuvem têm o desenho de uma nuvem ao lado do nome.`n`n"
                . "Se não for, ou se você não tiver certeza, não crio nada."
            : "Vou criar a Central no ambiente `"" shown "`", de nuvem.`n`nÉ esse o que aparece na janela do Claude, embaixo do campo de mensagem?"
        CentralBanner(false)   ; it says not to touch the mouse
        answer := CentralAsk(ask = "sem prova" ? "Este ambiente é de nuvem?" : "É este o ambiente certo?", question,
            [[ask = "sem prova" ? "É de nuvem, criar" : "É esse, criar", "Yes"], ["Não criar", "No"]], ask = "sem prova" ? 2 : 1)
        if answer != "Yes"
            throw Error("Você não confirmou o ambiente.")
        confirmed := shown "|" chip.full
        CentralBanner(true)
        CentralFocus(hwnd)
        Confirm()
    }
    return chip

    ; "Começar do zero" só existe num rascunho: aqui também fica provado que não é uma sessão antiga.
    Confirm() {
        if !CentralWaitFor(() => CentralSameEnvironmentShown(hwnd, voice, chip) && CentralWithoutRepository(hwnd, ChipNow()), CentralPickerTimeout, 300)
            throw Error("Não consegui confirmar `"" CentralZeroLabel "`" e o ambiente de nuvem juntos na tela.")
    }
}

CentralEnvironmentNow(hwnd, voice, name) {
    names := name = "" ? [CentralCloudLabel] : [CentralCloudLabel, name]
    if chip := CentralWaitFor(() => CentralFinder.EnvironmentChip(hwnd, voice, names), CentralPickerTimeout)
        return chip
    throw Error("Não consegui ver em qual ambiente a sessão nova vai nascer.")
}

; O mesmo botão de ambiente de antes, com o mesmo nome inteiro.
CentralSameEnvironmentShown(hwnd, voice, chip) => (now := CentralFinder.EnvironmentChip(hwnd, voice, [chip.label])) && now.label == chip.label && (now.full == chip.full || !now.loose && !chip.loose)

; "Nuvem", outro grupo ou "" (sem prova). O seletor do app abre com "Recentes", sem dizer o tipo; os grupos podem estar
; em "Ambientes >". A-CONFIRMAR-NO-APP: o que há lá dentro.
CentralKindOf(hwnd, chip, name) {
    list := CentralList(hwnd, chip, "nuvem"), looks := 0
    Look(from) {
        kind := from.Kind(name)
        return kind != "" ? kind : from.Group(name)
    }
    ; "?" may be the list still appearing: a second look before settling for it
    First() {
        seen := Look(list)
        if seen != "" && seen != "?" || ++looks < 2
            return seen = "?" ? "" : seen
        ; the open list has other names and the way to all of them: waiting longer would not bring this one
        return seen = "" && looks > 2 && list.Strong() && list.Exact("Ambientes").Length ? "?" : seen
    }
    kind := list.Open(First)
    if kind = "?"
        list.found := false, list.Save()   ; keeps what it had, for the diagnosis
    if (kind = "?" || kind = "") && list.Strong() && (more := list.Exact("Ambientes")).Length = 1
        && !(more[1].HasOwnProp("type") && more[1].type = 50009) {   ; 50009: that menu itself, already open
        CentralNote("procurar a nuvem em Ambientes")
        inner := CentralList(hwnd, more[1], "ambientes"), looks := 0
        kind := inner.Open(() => (seen := Look(inner)) = "?" && !looks++ ? "" : seen)
        inner.Close()
    }
    list.Close()
    return kind = "?" ? "" : kind
}

; Deixa a sessão nova sem repositório. now() devolve o botão do ambiente como está na tela. Quem chama ainda confirma.
CentralChooseZero(hwnd, now) {
    if !chip := CentralWaitFor(now, CentralPickerTimeout)
        throw Error("Não consegui ver em qual ambiente a sessão nova vai nascer.")
    if CentralWaitFor(() => CentralFinder.Chosen(hwnd, chip, CentralZeroLabel), 1000) {
        CentralNote("sem repositório: já estava escolhido")
        return
    }
    if CentralFinder.NoRepository(hwnd, chip) {
        CentralNote("sem repositório: nenhum na linha dos botões")
        return
    }
    Done() => (chip := now()) && CentralFinder.Chosen(hwnd, chip, CentralZeroLabel)
    list := CentralList(hwnd, chip, "comecar_do_zero")
    Look() => (found := list.Labels([CentralZeroLabel])).Has(CentralZeroLabel) ? found : ""
    items := list.Open(Look)
    if !items && list.Strong() && list.Search(CentralZeroLabel) {   ; open, with the focus in its search field: go by keyboard
        CentralNote("reserva: busca da lista")
        if !items := CentralWaitFor(Look, 2000, 300) {
            Send("{Down}{Enter}")   ; whatever this picks is checked: only "Começar do zero" in place goes on
            if CentralWaitFor(Done, CentralPickerTimeout, 300)
                return
        }
    }
    if items {
        if !list.Choose(items[CentralZeroLabel], CentralZeroLabel, Done)
            list.found := false, list.Save(), list.Close()   ; the caller's check decides, and stops
        return
    }
    list.Close()
    ; A opção pode estar na lista de um botão vizinho, como o do repositório. Abrir e fechar não muda nada.
    for button in CentralFinder.RowButtons(hwnd, chip) {
        if A_Index > 3
            break
        CentralNote("reserva: lista do botão vizinho " A_Index)
        beside := CentralList(hwnd, button, "vizinho_" A_Index)
        if items := beside.Open(() => (found := beside.Labels([CentralZeroLabel])).Has(CentralZeroLabel) ? found : "") {
            beside.Choose(items[CentralZeroLabel], CentralZeroLabel, Done)
            return
        }
        beside.Close()
    }
    throw Error("Não achei a opção `"" CentralZeroLabel "`" no app, que deixa a sessão sem repositório.")
}

CentralWithoutRepository(hwnd, chip) => chip && (CentralFinder.Chosen(hwnd, chip, CentralZeroLabel) || CentralFinder.NoRepository(hwnd, chip))

CentralRenameSession(hwnd) {
    loop 3 {
        if !item := CentralOpenSessionMenu(hwnd, CentralRenameLabel)
            continue
        item.list.Choose(item.target, CentralRenameLabel, () => !item.list.Strong())
        Sleep(400)
        ; Só digita se o campo com foco for o do nome: copiar tem de trazer o título atual.
        ; Evita mandar "Central" como mensagem se o foco tiver ido para o campo de mensagem.
        A_Clipboard := ""
        Send("^a^c")
        ClipWait(1)
        field := A_Clipboard
        current := CentralSessionName(WinGetTitle(hwnd))
        if field = "" || InStr(field, "`n") || !(InStr(current, field) || InStr(field, current)) {
            if A_Index < 3 {
                item.list.Close()
                continue
            }
            Send("{Esc}")
            throw Error("Não consegui escrever o nome da sessão.")
        }
        Send("{Text}" CentralTitle)
        Send("{Enter}")
        if CentralWaitFor(() => CentralIsTitle(WinGetTitle(hwnd)), CentralRenameTimeout)
            return
    }
    throw Error("Não consegui mudar o nome da sessão.")
}

; canPin: o menu ainda oferece "Fixar"; "" quando ele não abriu.
CentralSaveLink(hwnd, &canPin := "") {
    canPin := ""
    if item := CentralOpenSessionMenu(hwnd, CentralCopyLinkLabel, &canPin) {
        A_Clipboard := "", m := ""
        HasLink() => RegExMatch(A_Clipboard, CentralSessionLinkPattern, &m)   ; one read: a second one could come back empty
        copied := item.list.Choose(item.target, CentralCopyLinkLabel, HasLink)
        if copied && CentralIsTitle(WinGetTitle(hwnd)) {
            if FileExist(CentralLinkFile)
                FileDelete(CentralLinkFile)
            FileAppend(m[0], CentralLinkFile, "UTF-8-RAW")
            return ""
        }
        Send("{Esc}")
    }
    return "Não consegui guardar o link dela; se um dia o programa não a achar, abra-a no app antes de apertar Win+Alt+C."
}

; Fixa a sessão pelo menu ⋯ e guarda o link. O menu aberto para copiar o link também confere se fixou: nele, a linha
; "Fixar" não aparece mais. extras lembra o que já foi feito: se o nome na tela mudar no meio, nada mais é acionado, e quem
; chama tenta o resto de novo. O aviso em extras.warning não impede o uso da Central.
CentralPinAndSaveLink(hwnd, extras) {
    Here() => CentralIsTitle(WinGetTitle(hwnd))
    if extras.pinned = "" {
        CentralSetStep("4 · fixar a Central")
        item := CentralOpenSessionMenu(hwnd, CentralPinLabel)
        if !Here() {
            if item
                item.list.Close()
            return
        }
        if item
            item.list.Choose(item.target, CentralPinLabel, () => !item.list.Strong())
        extras.pinned := item ? "acionado" : "não"
    }
    CentralSetStep("4 · guardar o link da Central")
    warning := CentralSaveLink(hwnd, &canPin)
    if !Here()
        return
    if extras.pinned = "não"
        pinWarning := "Não consegui fixá-la na barra lateral; se quiser, escolha `"" CentralPinLabel "`" nos três pontos ao lado do título."
    else
        pinWarning := canPin == false ? "" : "Não consegui confirmar que ela ficou fixada."   ; "": the menu did not open
    extras.warning := pinWarning && warning ? pinWarning " " warning : pinWarning warning, extras.done := true
}

; Abre o menu ⋯ da sessão e devolve {list, target} com o item pedido, ou false com o menu fechado.
; canPin: a mesma leitura achou "Fixar", ou seja, a sessão ainda não está fixada.
CentralOpenSessionMenu(hwnd, label, &canPin := false) {
    if !button := CentralWaitFor(() => CentralFinder.SessionMenu(hwnd), 3000)   ; the page may be redrawing the title
        throw Error("Não achei os três pontos ao lado do título da sessão.")
    list := CentralList(hwnd, button, "menu_da_sessao")
    if items := list.Open(() => (found := list.Labels([label, CentralPinLabel])).Has(label) ? found : "") {
        canPin := items.Has(CentralPinLabel)
        return {list: list, target: items[label]}
    }
    list.Close()
    return false
}

; ---------- utilitários ----------

; Uma pergunta: enquanto ela espera a pessoa, o holograma não mostra que está trabalhando.
CentralAsk(title, text, buttons, safe := 1) {
    CentralTellHologram("pessoa")
    answer := AskPerson(title, text, buttons, {safe: safe})
    CentralTellHologram("trabalhando")
    return answer
}

CentralSetStep(name) {
    global CentralCurrentStep := name
    CentralNote(name)
    if phrase := StepPhraseOf.Get(name, 0)
        CentralTellHologram("trabalhando", phrase)
}

; Registra e guarda no caminho do diagnóstico. Só textos fixos: nada da pessoa nem do app.
CentralNote(text) {
    global CentralPath .= (CentralPath = "" ? "" : " > ") text
    CentralLog(text)
    CentralTrail("Não terminou")
}

CentralTrail(result, line := "") {
    try WritePairs(DiagnosticFile, Map("Quando", FormatTime(, "yyyy-MM-dd HH:mm"), "Resultado", result,
        "Passo", CentralCurrentStep, "Linha", line, "Caminho", CentralPath))
}

; Falhou antes de enviar: a pessoa ainda pode criar a sessão com as próprias mãos.
CentralByHand() => CentralCreating && !CentralSessionSent

CentralFailureText(e) {
    text := e.Message
    if CentralByHand() {
        text .= "`n`nTente de novo ou crie pelo próprio app do Claude:`n"
            . "1. Abra uma sessão nova do Claude Code e escolha um ambiente de nuvem, sem repositório.`n"
            . "2. Clique em `"Copiar as instruções`" aqui embaixo, cole no campo de mensagem e envie.`n"
            . "3. Clique nos três pontos ao lado do título, escolha `"" CentralRenameLabel "`" e escreva Central.`n`n"
            . "Depois disso, Win+Alt+C sempre abre essa sessão."
    } else if CentralCreating && !CentralSessionSeen
        text .= "`n`nNão sei se a sessão foi criada. Olhe no app do Claude: se o texto ainda estiver no campo de mensagem, ela não foi. "
            . "Se foi, clique nos três pontos ao lado do título dela, escolha `"" CentralRenameLabel "`" e escreva Central. Depois, use Win+Alt+C de novo."
    else if CentralCreating
        text .= "`n`nA sessão já foi criada: não precisa criar outra. No app do Claude, clique nos três pontos ao lado do título dela, escolha `""
            . CentralRenameLabel "`" e escreva Central. Depois, Win+Alt+C sempre abre essa sessão."
    if CentralFinder.foreign
        text .= "`n`nParece que o app do Claude está em outro idioma. Por enquanto só conheço os botões dele em português."
    return text
}

CentralForgetPending() {
    try FileDelete(CentralPendingFile)
}

; O campo com foco tem o texto colado? Compara só as letras: o app pode mudar espaços e marcadores.
CentralComposerHas(prompt) {
    A_Clipboard := ""
    Send("^a^c")
    ClipWait(1)
    Send("^{End}")   ; a key pressed over the selection would replace it
    letters := (text) => RegExReplace(text, "[^\p{L}]+")
    found := letters(A_Clipboard)
    return found != "" && found == letters(prompt)
}

CentralFocus(hwnd) {
    if WinGetMinMax(hwnd) = -1
        WinRestore(hwnd)
    WinActivate(hwnd)
    WinWaitActive(hwnd, , 3)
}

; Repete fn() até devolver algo verdadeiro ou o tempo acabar; devolve o último resultado.
CentralWaitFor(fn, timeoutMs, intervalMs := 250) {
    deadline := A_TickCount + timeoutMs
    loop {
        if result := fn()
            return result
        if A_TickCount >= deadline
            return result
        Sleep(intervalMs)
    }
}

CentralPutClipboard(text) {
    A_Clipboard := ""
    A_Clipboard := text
    if !ClipWait(2)
        throw Error("Não consegui pôr o prompt na área de transferência.")
}

; Repete look() até todos os textos aparecerem; devolve o que foi lido, ou false.
CentralWaitLabels(look, labels, timeoutMs) {
    return CentralWaitFor(Complete, timeoutMs, 300)

    Complete() {
        found := look()
        for label in labels
            if !found.Has(label)
                return false
        return found
    }
}

; Clica e devolve o mouse para onde estava, para o hover não mudar a cara dos botões.
CentralClickAt(x, y) {
    CoordMode("Mouse", "Screen")
    MouseGetPos(&mx, &my)
    Click(x, y)
    MouseMove(mx, my, 0)
    Sleep(300)
}
