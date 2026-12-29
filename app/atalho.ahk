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
global CentralTitleStableMs   := 4000   ; o título tem de continuar "Central" por este tempo
global CentralVoiceTimeout    := 20000  ; botão de voz aparecer
global CentralLinkOpenTimeout := 30000  ; link salvo abrir a Central
global CentralCallTimeout     := 15000  ; chamada de voz começar depois do clique

; ==========================================================================

global CentralSettings := ""    ; o que o CentralLoadConfig devolveu
global CentralCurrentStep := ""
global CentralSessionSent := false
global CentralCreating := false
global CentralCreated := ""     ; com a Central recém-criada, o que dizer à pessoa no fim
global CentralAgreed := false   ; a pessoa acabou de concordar com a criação, na janela da primeira vez
global CentralPath := ""        ; passos e reservas usados, para o diagnóstico
global CentralPendingFile := ProductData "\pendente.txt"   ; existe do envio até a sessão ganhar o nome

; Devolve a janela da Central, ou 0 se a pessoa não quis criar. Erro: algum passo não deu certo.
CentralShow() {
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
            choice := MsgBox("Da última vez criei uma sessão, mas não consegui dar a ela o nome Central.`n`n"
                . "No app do Claude, abra essa sessão (deve ser a mais recente), clique nos três pontos ao lado do título, escolha `"" CentralRenameLabel
                . "`" e escreva Central. Depois clique em Sim.`n`nSim: já dei o nome.`nNão: essa sessão não existe, crie outra.", ProductName, "YesNoCancel Icon?")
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
        CentralCreating := true
        CentralPreflight()
        CentralBanner(true)
        warnings := CentralCreate()
        CentralCreating := false
        CentralCreated := "A sua Central está pronta." (warnings ? "`n`n" warnings : "")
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
            msg := "Vou criar a sua Central no app do Claude. Pode ser?`n`n"
                . "Se você já tem uma, clique em Não, abra-a no app e aperte Win+Alt+C de novo."
        case "notfound":
            msg := "Não achei mais a sua Central: ela pode ter sido apagada ou estar com outro nome.`n`nCriar uma nova?`n`n"
                . "Se ela ainda existe, clique em Não, abra-a no app, mude o nome para Central e aperte Win+Alt+C de novo."
        case "arquivada":
            msg := "A sua Central está arquivada. Criar uma nova?"
    }
    return MsgBox(msg, ProductName, "YesNo Icon?" (state = "none" ? "" : " Default2")) = "Yes"
}

; ---------- criar ----------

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
    global CentralSessionSent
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
            throw Error("A tela de sessão nova não apareceu no app do Claude.")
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
        throw Error("Enviei as instruções, mas não vi a sessão abrir.")

    CentralSetStep("4 · renomear para `"" CentralTitle "`"")
    CentralRenameSession(hwnd)
    CentralForgetPending()

    CentralSetStep("4 · fixar a Central")
    warning := CentralPinSession(hwnd)

    CentralSetStep("4 · guardar o link da Central")
    linkWarning := CentralSaveLink(hwnd)
    warning := warning && linkWarning ? warning " " linkWarning : warning linkWarning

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
    if !chips.Has(CentralZeroLabel) {
        chip := chips[envName]
        items := CentralOpenList(hwnd, chip, () => CentralFinder.PickerItems(hwnd, chip, [CentralZeroLabel]), CentralZeroLabel, "seletor_de_ambiente")
        if !items {
            Send("{Esc}")
            throw Error("Abri o seletor do ambiente, mas não achei a opção `"" CentralZeroLabel "`".")
        }
        CentralFinder.Press(items[CentralZeroLabel])
    }
    ; Os dois chips juntos: "Começar do zero" (sem repositório) e o ambiente.
    both := [CentralZeroLabel, envName]
    if !CentralWaitLabels(() => CentralFinder.DraftChips(hwnd, voice, both), both, CentralPickerTimeout)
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
        items := CentralOpenPicker(hwnd, chip, () => CentralFinder.PickerExact(hwnd, chip, name))
        if items.Length != 1 {
            Send("{Esc}")
            throw Error(items.Length ? "Há mais de um ambiente chamado `"" name "`" no app. Mude o nome de um deles, ou use o código em Configurar."
                : "Não achei o ambiente `"" name "`" no app. Confira o nome em Configurar.")
        }
        CentralFinder.Press(items[1])
        ; Ou o botão passa a mostrar o nome, ou mostra só "Nuvem"
        if !CentralWaitFor(() => (now := CentralFinder.EnvironmentChip(hwnd, voice, [CentralCloudLabel, name])) && (now.label = name || now.label = CentralCloudLabel), CentralPickerTimeout)
            throw Error("Escolhi `"" name "`" no app, mas não consegui confirmar a troca.")
        chip := CentralEnvironmentNow(hwnd, voice, name)
    }

    CentralSetStep("2 · confirmar que é na nuvem")
    label := chip.label, ask := false
    if label != CentralCloudLabel {
        ; O botão mostra o nome: a nuvem é confirmada pelo grupo em que ele está no seletor.
        group := CentralOpenPicker(hwnd, chip, () => CentralFinder.PickerGroup(hwnd, chip, label))
        Send("{Esc}")
        Sleep(300)
        if group != CentralCloudLabel && group != "?" && group != ""
            throw Error("O ambiente que está escolhido no app não é de nuvem. No app, abra uma sessão nova, escolha um do grupo Nuvem e tente de novo.")
        ask := group = CentralCloudLabel ? "sim" : "sem prova"
        CentralNote("nuvem pelo seletor: " ask)
    }

    CentralSetStep("2 · escolher `"" CentralZeroLabel "`"")
    if !ZeroChosen() {
        items := CentralOpenList(hwnd, chip, () => CentralFinder.PickerItems(hwnd, chip, [CentralZeroLabel]), CentralZeroLabel, "seletor_de_ambiente")
        if !items {
            Send("{Esc}")
            throw Error("Abri o seletor do ambiente, mas não achei a opção `"" CentralZeroLabel "`".")
        }
        CentralFinder.Press(items[CentralZeroLabel])
    }
    Confirm()

    ; Quando a tela não mostra tudo (o nome e a nuvem no mesmo botão), quem confirma é a pessoa.
    if ask || name != "" && label != name {
        shown := name = "" ? label : name
        question := ask = "sem prova"
            ? "O app vai criar a Central no ambiente `"" shown "`", mas não consegui confirmar sozinho que ele é de nuvem.`n`n"
                . "Olhe na janela do Claude, embaixo do campo de mensagem. Esse ambiente é de nuvem, e não deste computador?`n`nNa dúvida, clique em Não: nada é criado."
            : "Vou criar a Central no ambiente `"" shown "`", de nuvem.`n`nÉ esse o que aparece na janela do Claude, embaixo do campo de mensagem?"
        CentralBanner(false)   ; it says not to touch the mouse
        if MsgBox(question, ProductName, "YesNo Icon?" (ask = "sem prova" ? " Default2" : "")) != "Yes"
            throw Error("Você não confirmou o ambiente.")
        CentralBanner(true)
        CentralFocus(hwnd)
        Confirm()
    }
    return label

    ZeroChosen() => CentralFinder.DraftChips(hwnd, voice, [CentralZeroLabel]).Has(CentralZeroLabel)

    ; "Começar do zero" só existe num rascunho: aqui também fica provado que não é uma sessão antiga.
    Confirm() {
        if !CentralWaitFor(() => ZeroChosen() && CentralSameEnvironmentShown(hwnd, voice, label), CentralPickerTimeout, 300)
            throw Error("Não consegui confirmar `"" CentralZeroLabel "`" e o ambiente de nuvem juntos na tela.")
    }
}

CentralEnvironmentNow(hwnd, voice, name) {
    names := name = "" ? [CentralCloudLabel] : [CentralCloudLabel, name]
    if chip := CentralWaitFor(() => CentralFinder.EnvironmentChip(hwnd, voice, names), CentralPickerTimeout)
        return chip
    throw Error("Não consegui ver em qual ambiente a sessão nova vai nascer.")
}

CentralSameEnvironmentShown(hwnd, voice, label) => (chip := CentralFinder.EnvironmentChip(hwnd, voice, [label])) && chip.label = label

; Abre o seletor do ambiente e repete look() até ele trazer algo; devolve o último resultado, com a lista ainda aberta.
; A-CONFIRMAR-NO-APP: que o seletor abra para baixo e mostre os ambientes sem submenu, como com o código.
CentralOpenPicker(hwnd, chip, look) {
    CentralFinder.Press(chip)
    found := CentralWaitFor(Look2, CentralPickerTimeout, 300)
    if !found && chip.HasOwnProp("element") {
        CentralNote("reserva: clique para abrir o seletor")
        CentralClickAt(chip.x, chip.y)
        found := CentralWaitFor(Look2, CentralPickerTimeout, 300)
    }
    CentralFinder.NoteNames(hwnd, "seletor_de_ambiente")
    return found ? found : look()

    Look2() {
        result := look()
        if result = "?"   ; the list may still be appearing: one more look before settling for it
            Sleep(600), result := look()
        return result is Array && !result.Length ? "" : result
    }
}

CentralRenameSession(hwnd) {
    loop 3 {
        if !item := CentralOpenSessionMenu(hwnd, CentralRenameLabel)
            continue
        CentralFinder.Press(item)
        Sleep(400)
        ; Só digita se o campo com foco for o do nome: copiar tem de trazer o título atual.
        ; Evita mandar "Central" como mensagem se o foco tiver ido para o campo de mensagem.
        A_Clipboard := ""
        Send("^a^c")
        ClipWait(1)
        field := A_Clipboard
        current := CentralSessionName(WinGetTitle(hwnd))
        if field = "" || InStr(field, "`n") || !(InStr(current, field) || InStr(field, current)) {
            Send("{Esc}")
            throw Error("Não consegui escrever o nome da sessão.")
        }
        Send("{Text}" CentralTitle)
        Send("{Enter}")
        if !CentralWaitFor(() => CentralIsTitle(WinGetTitle(hwnd)), CentralRenameTimeout)
            continue
        ; O título gerado automaticamente pode chegar depois e sobrescrever o nome.
        Sleep(CentralTitleStableMs)
        if CentralIsTitle(WinGetTitle(hwnd))
            return
    }
    throw Error("Não consegui mudar o nome da sessão.")
}

CentralSaveLink(hwnd) {
    if item := CentralOpenSessionMenu(hwnd, CentralCopyLinkLabel) {
        A_Clipboard := ""
        CentralFinder.Press(item)
        if ClipWait(3) && RegExMatch(A_Clipboard, CentralSessionLinkPattern, &m) {
            if FileExist(CentralLinkFile)
                FileDelete(CentralLinkFile)
            FileAppend(m[0], CentralLinkFile, "UTF-8-RAW")
            return ""
        }
        Send("{Esc}")
    }
    return "Não consegui guardar o link dela; se um dia o programa não a achar, abra-a no app antes de apertar Win+Alt+C."
}

; Fixa a sessão pelo menu ⋯ e confere: no menu reaberto, a linha "Fixar" não aparece mais.
; Devolve "" ou um aviso (não fixar não impede o uso da Central).
CentralPinSession(hwnd) {
    if !item := CentralOpenSessionMenu(hwnd, CentralPinLabel)
        return "Não consegui fixá-la na barra lateral; se quiser, escolha `"" CentralPinLabel "`" nos três pontos ao lado do título."
    CentralFinder.Press(item)
    check := CentralOpenSessionMenu(hwnd, CentralRenameLabel, &canPin)  ; "Mudar o nome" prova que o menu abriu
    if check
        Send("{Esc}")
    if !check || canPin
        return "Não consegui confirmar que ela ficou fixada."
    return ""
}

; Abre o menu ⋯ da sessão e devolve o centro do item pedido, ou false com o menu fechado.
; canPin: a mesma leitura achou "Fixar", ou seja, a sessão ainda não está fixada.
CentralOpenSessionMenu(hwnd, label, &canPin := false) {
    if !button := CentralFinder.SessionMenu(hwnd)
        throw Error("Não achei os três pontos ao lado do título da sessão.")
    if items := CentralOpenList(hwnd, button, () => CentralFinder.MenuItems(hwnd, button, [label, CentralPinLabel]), label, "menu_da_sessao") {
        canPin := items.Has(CentralPinLabel)
        return items[label]
    }
    Send("{Esc}")
    return false
}

; Abre um menu ou lista e espera o item pedido aparecer. Se acionar pelo nome não abriu nada, tenta uma vez com um clique.
CentralOpenList(hwnd, button, look, label, moment) {
    CentralFinder.Press(button)
    items := CentralWaitLabels(look, [label], CentralPickerTimeout)
    if !items && button.HasOwnProp("element") {
        CentralNote("reserva: clique para abrir a lista")
        CentralClickAt(button.x, button.y)
        items := CentralWaitLabels(look, [label], CentralPickerTimeout)
    }
    if items
        CentralFinder.NoteNames(hwnd, moment)
    return items
}

; ---------- utilitários ----------

CentralSetStep(name) {
    global CentralCurrentStep := name
    CentralNote(name)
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
        text := "Não criei a Central. " text
            . "`n`nTente de novo ou crie pelo próprio app do Claude:`n"
            . "1. Abra uma sessão nova do Claude Code e escolha um ambiente de nuvem, sem repositório.`n"
            . "2. Clique em `"Copiar as instruções`" aqui embaixo, cole no campo de mensagem e envie.`n"
            . "3. Clique nos três pontos ao lado do título, escolha `"" CentralRenameLabel "`" e escreva Central.`n`n"
            . "Depois disso, Win+Alt+C sempre abre essa sessão."
    } else if CentralCreating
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
