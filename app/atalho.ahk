#Requires AutoHotkey v2.0 64-bit

; atalho: o fluxo que traz a sessão "Central" do app do Claude para a frente. Só define funções e valores;
; quem o chama é o auxiliar.ahk. Se a sessão não existir, cria: nova sessão de Claude Code na nuvem (no ambiente que o
; app já usa, com "Começar do zero", ou no da configuração; nunca com repositório), cola o prompt.txt, envia, renomeia para "Central" e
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
    CentralFinder.Refresh()
    CentralSetStep("passo_config")
    CentralSettings := CentralLoadConfig(), TestPrepare()
    CentralSetStep("passo_procurar")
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
            CentralSetStep("passo_sem_nome")
            choice := CentralAsk(T("falta_dar_nome"), T("falta_dar_nome_texto", AppSays("rename"), CentralTitle),
                [[T("ja_dei_nome"), "Yes"], [T("criar_outra"), "No"], [T("cancelar"), "Cancel"]])
            if choice = "Cancel"
                return 0
            if choice = "Yes" {
                if hwnd := CentralFind() || CentralOpenFromSidebar() || CentralOpenFromSidebar(true) {
                    CentralForgetPending(), CentralFocus(hwnd)
                    try CentralSaveLink(hwnd)
                    return hwnd
                }
                throw Trouble("ainda_nao_achei", CentralTitle)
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
    CentralSetStep("passo_voz")
    if inCall() {
        CentralFinder.NoteNames(hwnd, "em_chamada")
        return "já havia uma chamada"
    }
    CentralFocus(hwnd)
    if !button := CentralWaitFor(() => CentralFinder.Voice(hwnd), CentralPickerTimeout)
        throw Trouble("voz_sem_botao")
    if inCall()
        return "já havia uma chamada"
    if !WinActive(hwnd)
        throw Trouble("voz_saiu_da_frente")
    CentralFinder.Press(button)
    if !CentralWaitFor(inCall, CentralCallTimeout) {
        ; O botão continua lá, então acionar pelo nome não fez nada: uma vez, com um clique.
        if button.HasOwnProp("element") && (button := CentralFinder.Voice(hwnd)) && !inCall() && WinActive(hwnd) {
            CentralNote("nota_clique_voz")
            CentralClickAt(button.x, button.y)
        }
        if !CentralWaitFor(inCall, CentralCallTimeout)
            throw Trouble("voz_nao_comecou")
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
    CentralSetStep(expand ? "passo_barra_abrindo" : "passo_barra")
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
    CentralSetStep("passo_link")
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
            title := T("criar_titulo"), msg := T("criar_texto")
        case "notfound":
            title := T("criar_nova_titulo"), msg := T("criar_nova_sumiu", CentralTitle)
        case "arquivada":
            title := T("criar_nova_titulo"), msg := T("criar_nova_arquivada")
    }
    return CentralAsk(title, msg, [[T("criar_central"), "Yes"], [T("agora_nao"), "No"]], state = "none" ? 1 : 2) = "Yes"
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
    CentralSetStep("passo_em_conversa")
    if CentralAsk(T("encerrar_titulo"), T("encerrar_texto"), [[T("encerrar_continuar"), "Yes"], [T("agora_nao"), "No"]]) != "Yes"
        return false
    if button := HangUp()
        CentralFinder.Press(button)
    else if Talking()
        throw Trouble("encerrar_sem_botao")
    if !CentralWaitFor(() => !Talking(), CentralHangUpTimeout)
        throw Trouble("encerrar_nao_terminou")
    return true
}

CentralPreflight() {
    CentralSetStep("passo_arquivos")
    if (missing := CentralFinder.Missing()).Length {
        list := ""
        for path in missing
            list .= "`n  " path
        throw Trouble("faltam_arquivos", list)
    }
}

; Devolve "" ou um aviso que não impede o uso da Central.
CentralCreate() {
    global CentralSessionSent, CentralSessionSeen := false
    prompt := CentralSettings.prompt, byCode := CentralSettings.environmentId != ""

    CentralSetStep("passo_sessao")
    try Run(CentralNewSessionLink (byCode ? "?environment=" CentralSettings.environmentId : ""))
    catch
        throw Trouble("sem_app")
    hwnd := WinWaitActive(CentralAppWin, , CentralAppTimeout / 1000)
    if !hwnd && !(hwnd := WinExist(CentralAppWin))
        throw Trouble("app_nao_abriu")
    CentralFocus(hwnd)
    ; Sem o código nada garante que o link trocou de tela: com o menu da sessão no topo, ainda é a sessão de antes.
    Draft() => !TestOnTheReal(hwnd) && (byCode || !CentralFinder.SessionMenu(hwnd)) && CentralFinder.Voice(hwnd)
    if !voice := CentralWaitFor(Draft, byCode ? CentralDraftTimeout : CentralDraftFirstWait) {
        ; Reserva: Ctrl+N, o atalho de sessão nova que a documentação do app dá para o Windows
        ; (https://code.claude.com/docs/en/desktop.md, "Keyboard shortcuts"). A-CONFIRMAR-NO-APP.
        ; O botão de sessão nova não é procurado: o link e o atalho bastam.
        if !byCode && WinActive(hwnd) {
            CentralNote("nota_ctrl_n")
            Send("^n")
            voice := CentralWaitFor(Draft, CentralDraftFirstWait)
        }
        if !voice
            throw Trouble(CentralFinder.HangUp(hwnd) ? "em_conversa" : "sem_rascunho")
    }

    name := CentralSettings.environmentName
    Proven := byCode ? CentralPrepareByCode(hwnd, voice, name) : name != "" ? CentralPrepareByName(hwnd, voice, name) : CentralPrepareAsIs(hwnd, voice)

    CentralSetStep("passo_colar"), TestLeaveTheReal(hwnd)
    CentralPutClipboard(prompt)
    Send("^a^v")
    byKey := false
    if !CentralWaitFor(() => CentralFinder.Send(hwnd, voice), CentralSendTimeout) && !(byKey := CentralComposerHas(prompt)) {
        CentralNote("nota_clique_campo")
        field := CentralFinder.Composer(hwnd, voice)
        CentralClickAt(field.x, field.y)
        CentralPutClipboard(prompt)
        Send("^a^v")
        if !CentralWaitFor(() => CentralFinder.Send(hwnd, voice), CentralSendTimeout) && !(byKey := CentralComposerHas(prompt))
            throw Trouble("nao_colei")
    }

    CentralSetStep("passo_enviar")
    button := CentralFinder.Send(hwnd, voice)
    if !CentralWaitFor(() => Proven(button ? button : voice), 1500)   ; the row moves with the text: measured from the send button
        throw Trouble("ambiente_mudou_antes")
    if !button && !byKey
        throw Trouble("enviar_sumiu")
    CentralFinder.NoteNames(hwnd, "texto_no_campo")
    TestLeaveTheReal(hwnd)
    ; Daqui em diante pode haver uma sessão criada, mesmo que algo falhe.
    try FileAppend(A_Now, CentralPendingFile)
    CentralSessionSent := true
    if button
        CentralFinder.Press(button)
    else {
        CentralNote("nota_enter")
        Send("{Enter}")
    }
    if !CentralWaitFor(() => CentralFinder.SessionMenu(hwnd), CentralSessionTimeout)
        throw Trouble("sessao_nao_vi")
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
                    throw Trouble("outra_sessao")
            } else {
                CentralSetStep("passo_renomear")
                CentralRenameSession(hwnd)
            }
            named := A_TickCount
        }
        if !extras.done
            CentralPinAndSaveLink(hwnd, extras)
        CentralSetStep("passo_conferir_nome")
        while (kept := CentralIsTitle(WinGetTitle(hwnd))) && A_TickCount - named < CentralTitleStableMs
            Sleep(200)
        if kept && extras.done
            break
        CentralNote("nota_nome_mudou")
    }
    if !kept
        throw Trouble("nome_trocado")
    CentralForgetPending()
    warning := extras.warning

    CentralSetStep("passo_conferir_janela")
    if !CentralFind()
        throw Trouble("janela_sumiu")
    if !CentralWaitFor(() => CentralFinder.Voice(hwnd), CentralVoiceTimeout)
        warning .= (warning = "" ? "" : " ") T("voz_ainda_nao")
    return warning
}

; ---------- onde a Central nasce ----------
; Cada CentralPrepare… deixa o rascunho no ambiente certo, com o prompt ainda não colado, e devolve uma função que diz se a
; tela ainda mostra o mesmo; ela é chamada de novo logo antes do envio. Em qualquer dúvida para ou pergunta à pessoa.
; O app aceita [Começar do zero + Nuvem], [Começar do zero + ambiente] e [só o ambiente]: ver Place, no botoes.ahk.

; Ambiente com código: o link já abriu o rascunho nele. Falta ver o nome na tela.
CentralPrepareByCode(hwnd, voice, name) {
    CentralSetStep("passo_codigo")
    global CentralHiddenName := name   ; in the diagnosis it shows as "(nome)"
    if !place := CentralSettled(hwnd, voice, name, CentralInEnvironment) {
        CentralFinder.NoteNames(hwnd, "rascunho")
        throw Trouble("codigo_nao_abriu", name)
    }
    return CentralConfirmed(hwnd, voice, name, place, place.holds = "certo" || place.run && CentralButtonProves(hwnd, place.run, name) ? "" : "nome")
}

; Ambiente só com o nome. O rascunho pode já abrir em [Começar do zero + esse ambiente]: aí não há o que escolher. Senão, escolhe na
; lista do primeiro botão, em "Ambientes >", o que tiver exatamente esse nome.
CentralPrepareByName(hwnd, voice, name) {
    CentralSetStep("passo_ambiente")
    global CentralHiddenName := name
    CentralFinder.NoteNames(hwnd, "rascunho")
    for option in CentralNotEnvironments()
        if name = option
            throw Trouble("nao_e_ambiente", name)
    CentralPlaceNow(hwnd, voice, name)
    Ready(place) => place.zero && place.run && CentralInEnvironment(place)
    if (now := CentralFinder.Place(hwnd, voice, name)) && Ready(now) && CentralButtonProves(hwnd, now.run, name)
        && (place := CentralSettled(hwnd, voice, name, Ready)) && place.sign == now.sign {
        CentralNote("nota_ja_no_ambiente")
        return CentralConfirmed(hwnd, voice, name, place, "")
    }
    CentralSetStep("passo_ambiente_nome")
    picked := CentralPickEnvironment(hwnd, voice, name)

    CentralSetStep("passo_nuvem")
    place := CentralSettled(hwnd, voice, name, CentralInEnvironment)
    CentralFinder.NoteNames(hwnd, "ambiente_escolhido")
    if !place
        throw Trouble("troca_sem_prova", "`"" name "`"")
    return CentralConfirmed(hwnd, voice, name, place, !picked.cloud ? "nuvem" : place.holds = "certo" || picked.clear || place.run && CentralButtonProves(hwnd, place.run, name) ? "" : "nome")
}

; Sem ambiente escolhido: "Começar do zero", na nuvem, com o que o app mostrar ao lado, "Nuvem" ou o último ambiente usado.
CentralPrepareAsIs(hwnd, voice) {
    CentralSetStep("passo_ambiente")
    CentralFinder.NoteNames(hwnd, "rascunho")
    place := CentralPlaceNow(hwnd, voice, "")
    if !place.zero {
        CentralSetStep("passo_zero")
        global CentralHiddenName := CentralEnvironmentIn(place.button.HasOwnProp("name") ? place.button.name : "")
        CentralChooseZero(hwnd, voice, place)
    }
    CentralSetStep("passo_zero_nuvem")
    place := CentralSettled(hwnd, voice, "", CentralFromZero)
    CentralFinder.NoteNames(hwnd, "sem_pasta")
    if !place
        throw Trouble("zero_sem_lugar", AppSays("zero"))
    cloud := AppWords(CentralApp.cloud)[1]
    if CentralNameHolds(place.run.name, cloud) = "certo" || CentralButtonProves(hwnd, place.run, cloud)
        return CentralConfirmed(hwnd, voice, "", place, "")
    ; O botão mostra um nome. Se ele é de nuvem, "Nuvem" está marcado na lista dele; se não, é só escolher.
    cloud := CentralRunInCloud(hwnd, voice, place)
    if !place := CentralSettled(hwnd, voice, "", CentralFromZero)
        throw Trouble("zero_sem_nuvem", AppSays("zero"))
    return CentralConfirmed(hwnd, voice, "", place, cloud ? "" : "nuvem")
}

CentralInEnvironment(place) => place.holds != "" && !place.crowded
CentralFromZero(place) => place.zero && place.run && !place.crowded

CentralPlaceNow(hwnd, voice, name) {
    if place := CentralWaitFor(() => CentralFinder.Place(hwnd, voice, name), CentralPickerTimeout)
        return place
    throw Trouble("sem_lugar")
}

; O que está na tela, se servir e ficar parado: os botões podem mudar um depois do outro.
CentralSettled(hwnd, voice, name, fits) {
    Look() {
        if !(one := CentralFinder.Place(hwnd, voice, name)) || !fits(one)
            return ""
        Sleep(400)
        return (two := CentralFinder.Place(hwnd, voice, name)) && fits(two) && two.sign == one.sign ? two : ""
    }
    return CentralWaitFor(Look, CentralPickerTimeout, 300)
}

; doubt: "" quando a tela prova tudo; "nuvem" quando falta provar que é de nuvem; "nome" quando o botão não mostra o nome com
; clareza. Aí quem confirma é a pessoa. Devolve a função que confere se nada mudou.
CentralConfirmed(hwnd, voice, name, place, doubt) {
    static confirmed := ""   ; one answer is enough, also when the person asks to try again
    Same(anchor) => (now := CentralFinder.Place(hwnd, anchor, name)) && !now.crowded && now.sign == place.sign
    if doubt = "" || confirmed == doubt "|" name "|" place.sign
        return Same
    CentralNote(doubt = "nuvem" ? "nota_nuvem_sem_prova" : "nota_nome_sem_prova")
    ; without a name, the button itself is what the person compares
    question := doubt = "nome" ? T("confirma_nome", name) : T("confirma_nuvem", name = "" ? T("confirma_nuvem_do_app", AppSays("zero")) : T("confirma_nuvem_nome", name))
    CentralBanner(false)   ; it says not to touch the mouse
    answer := CentralAsk(T(doubt = "nome" ? "confirma_nome_titulo" : "confirma_nuvem_titulo"), question,
        [[T(doubt = "nome" ? "confirma_nome_sim" : "confirma_nuvem_sim"), "Yes"], [T("nao_criar"), "No"]], doubt = "nome" ? 1 : 2)
    if answer != "Yes"
        throw Trouble("nao_confirmou")
    confirmed := doubt "|" name "|" place.sign
    CentralBanner(true)
    CentralFocus(hwnd)
    if !CentralWaitFor(() => Same(voice), CentralPickerTimeout, 300)
        throw Trouble("mudou_na_pergunta")
    return Same
}

; A-CONFIRMAR-NO-APP: o programa já abriu "Ambientes >" no app; falta vê-lo escolher ali e reconhecer o botão depois.
; Deixa o ambiente escolhido, com as listas fechadas: {cloud, clear}. cloud: a lista prova que é de nuvem. clear: um botão que só
; termina com o nome não pode ser de outro, porque nenhum outro da lista termina assim ou porque o nome não estava lá antes.
; Nada além do nome pedido é acionado: "Automático", "Novo ambiente" e "Adicionar…" ficam de fora (CentralNotEnvironments).
CentralPickEnvironment(hwnd, voice, name) {
    Now() => CentralFinder.Place(hwnd, voice, name)
    Done() => (seen := Now()) && CentralInEnvironment(seen)
    place := CentralPlaceNow(hwnd, voice, name)
    list := CentralList(hwnd, place.button, "onde_nasce"), looks := 0, last := ""
    if entry := list.Open(() => list.Entry(CentralApp.environments)) {
        inner := CentralList(hwnd, entry, "ambientes", list)
        ; "?" e "não" podem ser a lista ainda aparecendo: só valem na segunda leitura
        ; (ou se o tempo acabar nela: o OCR é lento)
        Look() => (last := inner.Environment(name)).where = "nuvem" || last.where = "outra" || last.where != "" && ++looks > 1 ? last : ""
        found := inner.Open(Look) || last || {where: "", items: []}
        group := Map("nuvem", "grupo_nuvem", "outra", "grupo_outra", "não", "grupo_nao")
        inner.log.Push(T("lista_grupo", T(found.where = "" ? "lista_ilegivel" : found.where = "?" ? "lista_sem_prova" : group[found.where]))), inner.Save()
        if found.where = ""
            CentralNote("nota_lista_ilegivel", last ? last.why : "grupo_nao_abriu")
        else
            CentralNote("nota_lista_ambientes", found.where = "?" ? "grupo_sem_prova" : group[found.where])
        Leave(why := "", parts*) {
            inner.Close(), list.Close()
            if why != ""
                throw Trouble(why, parts*)
        }
        if found.where = "outra"
            Leave("e_computador", name, AppSays("machines"))
        if found.items.Length > 1
            Leave("ambiente_repetido", name)
        if found.items.Length {
            marked := inner.Marked(name), alone := inner.Alone(name) && (marked || marked = "")   ; not marked: what the button shows is another one
            if found.where = "nuvem" && marked {   ; that is the proof: nothing to choose, the button is checked by the caller
                CentralNote("nota_ja_marcado")
                Leave()
                return {cloud: true, clear: true}
            }
            if found.where = "nuvem" && !place.crowded && !place.seen && (place.holds = "certo" || place.holds != "" && alone) {
                CentralNote("nota_ja_escolhido")
                Leave()
                return {cloud: true, clear: true}
            }
            if !inner.Choose(found.items[1], name, () => Done() && !inner.Strong())
                Leave("troca_sem_prova", "`"" name "`"")
            return {cloud: found.where = "nuvem", clear: alone || place.holds = ""}
        }
        Leave()
    } else
        list.Close()

    ; Reserva: o nome entre os recentes ou pela busca da lista. Ali uma pasta ou um repositório pode ter o mesmo nome, então só
    ; vale se o botão passar a mostrar o ambiente, e a nuvem fica sem prova.
    CentralNote("nota_recentes")
    list := CentralList(hwnd, CentralPlaceNow(hwnd, voice, name).button, "busca")
    Exact() => (seen := list.Exact(name)).Length ? seen : ""
    items := list.Open(() => list.Entry(CentralApp.environments) || Exact()) ? Exact() : ""
    if !items && list.Strong() && list.Search(name)
        items := CentralWaitFor(Exact, CentralPickerTimeout, 300), list.found := !!items, list.Save()
    if !items || items.Length != 1 {
        list.Close()
        throw Trouble(items ? "item_repetido" : "sem_ambiente", name)
    }
    if !list.Choose(items[1], name, () => Done() && !list.Strong()) {
        list.Close()
        throw Trouble("troca_sem_ambiente", name)
    }
    return {cloud: false, clear: false}
}

; Escolhe "Começar do zero", que deixa a sessão sem pasta nem repositório.
CentralChooseZero(hwnd, voice, place) {
    Done() => (now := CentralFinder.Place(hwnd, voice, "")) && now.zero
    list := CentralList(hwnd, place.button, "comecar_do_zero")
    Look() => (label := CentralApp.zero, found := list.Labels([label])).Has(label) ? found[label] : ""
    item := list.Open(Look)
    if !item && list.Strong() && list.Search(AppWords(CentralApp.zero)[1]) {   ; open, with the focus in its search field: go by keyboard
        CentralNote("nota_busca")
        if !item := CentralWaitFor(Look, 2000, 300) {
            Send("{Down}{Enter}")   ; whatever this picks is checked: only "Começar do zero" in place goes on
            if CentralWaitFor(Done, CentralPickerTimeout, 300)
                return
        }
    }
    if item && list.Choose(item, CentralApp.zero, Done)
        return
    list.found := false, list.Save(), list.Close()
    throw Trouble(item ? "troca_sem_prova" : "zero_nao_achei", AppSays("zero"))
}

; Em "Executar em", deixa "Nuvem" marcado. true: está; false: a lista não disse.
CentralRunInCloud(hwnd, voice, place) {
    list := CentralList(hwnd, place.run, "executar_em")
    if !(items := list.Open(() => (found := list.Exact(CentralApp.cloud)).Length ? found : "")) || items.Length != 1 {
        list.Close(), CentralNote("nota_executar_sem_nuvem")
        return false
    }
    marked := list.Marked(CentralApp.cloud)   ; "" is not read as a yes: chosen again below, and then the person is asked
    CentralNote("nota_executar_nuvem", marked = "" ? "marca_sem" : marked ? "marca_sim" : "marca_escolhi")
    if marked {
        list.Close()
        return true
    }
    Changed() => (now := CentralFinder.Place(hwnd, voice, "")) && CentralFromZero(now) && !(now.sign == place.sign)
    if !list.Choose(items[1], CentralApp.cloud, () => !list.Strong() && (marked = "" || Changed())) {
        list.Close()
        throw Trouble("fora_da_nuvem", AppSays("cloud"), AppSays("runIn"), AppSays("newSession"))
    }
    return marked != ""
}

CentralRenameSession(hwnd) {
    loop 3 {
        TestLeaveTheReal(hwnd)
        if !item := CentralOpenSessionMenu(hwnd, CentralApp.rename)
            continue
        item.list.Choose(item.target, CentralApp.rename, () => !item.list.Strong())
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
            throw Trouble("nao_escrevi_nome")
        }
        TestLeaveTheReal(hwnd)
        Send("{Text}" CentralTitle)
        Send("{Enter}")
        if CentralWaitFor(() => CentralIsTitle(WinGetTitle(hwnd)), CentralRenameTimeout)
            return
    }
    throw Trouble("nao_mudei_nome")
}

; canPin: o menu ainda oferece "Fixar"; "" quando ele não abriu.
CentralSaveLink(hwnd, &canPin := "") {
    canPin := ""
    if item := CentralOpenSessionMenu(hwnd, CentralApp.copyLink, &canPin) {
        A_Clipboard := "", m := ""
        HasLink() => RegExMatch(A_Clipboard, CentralSessionLinkPattern, &m)   ; one read: a second one could come back empty
        copied := item.list.Choose(item.target, CentralApp.copyLink, HasLink)
        if copied && CentralIsTitle(WinGetTitle(hwnd)) {
            if FileExist(CentralLinkFile)
                FileDelete(CentralLinkFile)
            FileAppend(m[0], CentralLinkFile, "UTF-8-RAW")
            return ""
        }
        Send("{Esc}")
    }
    return T("link_nao_guardei")
}

; Fixa a sessão pelo menu ⋯ e guarda o link. O menu aberto para copiar o link também confere se fixou: nele, a linha
; "Fixar" não aparece mais. extras lembra o que já foi feito: se o nome na tela mudar no meio, nada mais é acionado, e quem
; chama tenta o resto de novo. O aviso em extras.warning não impede o uso da Central.
CentralPinAndSaveLink(hwnd, extras) {
    Here() => CentralIsTitle(WinGetTitle(hwnd))
    if extras.pinned = "" {
        CentralSetStep("passo_fixar")
        item := CentralOpenSessionMenu(hwnd, CentralApp.pin)
        if !Here() {
            if item
                item.list.Close()
            return
        }
        if item
            item.list.Choose(item.target, CentralApp.pin, () => !item.list.Strong())
        extras.pinned := item ? "acionado" : "não"
    }
    CentralSetStep("passo_guardar_link")
    warning := CentralSaveLink(hwnd, &canPin)
    if !Here()
        return
    if extras.pinned = "não"
        pinWarning := T("nao_fixei", AppSays("pin"))
    else
        pinWarning := canPin == false ? "" : T("fixada_sem_prova")   ; "": the menu did not open
    extras.warning := pinWarning && warning ? pinWarning " " warning : pinWarning warning, extras.done := true
}

; Abre o menu ⋯ da sessão e devolve {list, target} com o item pedido, ou false com o menu fechado.
; canPin: a mesma leitura achou "Fixar", ou seja, a sessão ainda não está fixada.
CentralOpenSessionMenu(hwnd, label, &canPin := false) {
    if !button := CentralWaitFor(() => CentralFinder.SessionMenu(hwnd), 3000)   ; the page may be redrawing the title
        throw Trouble("sem_tres_pontos")
    list := CentralList(hwnd, button, "menu_da_sessao")
    if items := list.Open(() => (found := list.Labels([label, CentralApp.pin])).Has(label) ? found : "") {
        canPin := items.Has(CentralApp.pin)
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

; step: a chave do texto do passo.
CentralSetStep(step) {
    global CentralCurrentStep := step
    CentralNote(step)
    if phrase := StepPhraseOf.Get(step, 0)
        CentralTellHologram("trabalhando", phrase)
}

; Registra, em português, e guarda a chave no caminho do diagnóstico, que a traduz ao mostrar (DiagnosticSteps). Só textos fixos:
; nada da pessoa nem do app. parts: outras chaves ou textos técnicos.
CentralNote(key, parts*) {
    global CentralPath
    item := key, texts := []
    for part in parts
        item .= "|" RegExReplace(part, "[|>]", "/"), texts.Push(TextIn("pt", part))
    CentralPath .= (CentralPath = "" ? "" : " > ") item
    CentralLog(TextIn("pt", key, texts*))
    CentralTrail("resultado_nao_terminou")
}

CentralTrail(result, line := "") {
    try WritePairs(DiagnosticFile, Map("Quando", FormatTime(, "yyyy-MM-dd HH:mm"), "Resultado", result,
        "Passo", CentralCurrentStep, "Linha", line, "Caminho", CentralPath))
}

; Falhou antes de enviar: a pessoa ainda pode criar a sessão com as próprias mãos.
CentralByHand() => CentralCreating && !CentralSessionSent

CentralFailureText(e) {
    text := e.Message
    if CentralCreating
        text := T(CentralByHand() ? "a_mao_antes" : CentralSessionSeen ? "a_mao_depois" : "a_mao_talvez", text, AppSays("rename"), CentralTitle, AppSays("newSession"))
    if CentralFinder.foreign
        text .= "`n`n" T("app_outro_idioma")
    if CentralFinder.noOcr
        text .= "`n`n" T("sem_ocr")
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
        throw Trouble("sem_transferencia")
}

; Clica e devolve o mouse para onde estava, para o hover não mudar a cara dos botões.
CentralClickAt(x, y) {
    CoordMode("Mouse", "Screen")
    MouseGetPos(&mx, &my)
    Click(x, y)
    MouseMove(mx, my, 0)
    Sleep(300)
}
