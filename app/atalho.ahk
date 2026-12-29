#Requires AutoHotkey v2.0 64-bit

; atalho: o fluxo que traz a sessão "Central" do app do Claude para a frente. Só define funções e valores;
; quem o chama é o auxiliar.ahk. Se a sessão não existir, cria: nova sessão de Claude Code na nuvem (no ambiente
; da configuração, "Começar do zero", sem repositório), cola o prompt.txt, envia, renomeia para "Central" e
; confere o botão de voz. Cada passo espera um estado da tela e, se não vier, para com um aviso dizendo onde parou.
; Achar botões e textos na tela é com o botoes.ahk; o que é de cada pessoa vem do configuracao.ahk.

; ============================== CONFIGURAÇÃO ==============================

; Título exato da sessão. A janela do app se chama "<título> — Claude".
global CentralTitle := "Central"

; Janelas do app do Claude (o Claude Code de terminal também é claude.exe, mas não é desta classe).
global CentralClaudeWin := "ahk_exe claude.exe ahk_class Chrome_WidgetWin_1"

; Link que o "Copiar link" da sessão põe na área de transferência, hoje
; https://claude.ai/code/cshk_<chave>. O programa o reabre trocando https:// por claude://.
global CentralSessionLinkPattern := "https://claude\.ai/code/(?:cshk|cse|session)_[\w-]+"

; Se a barra lateral estava recolhida e o programa a abriu para procurar a Central, recolhe de novo.
global CentralRestoreSidebar := true

; Esperas máximas (ms).
global CentralAppTimeout      := 60000  ; app abrir/vir para a frente
global CentralDraftTimeout    := 30000  ; rascunho carregar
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

; Devolve a janela da Central, ou 0 se a pessoa não quis criar. Erro: algum passo não deu certo.
CentralShow() {
    global CentralSessionSent := false
    global CentralSettings
    CentralSetStep("0 · ler a configuração")
    CentralSettings := CentralLoadConfig()
    CentralSetStep("1 · procurar a Central")
    ; Uma janela "Central" pode estar mostrando a Central arquivada: aí ela não serve.
    if hwnd := CentralFind() {
        CentralFocus(hwnd)
        if CentralState(hwnd, 3000) != "arquivada"
            return hwnd
    }
    savedClip := ClipboardAll()
    try {
        if hwnd := CentralOpenFromSidebar() {
            if !FileExist(CentralLinkFile)
                try CentralSaveLink(hwnd)  ; para achar a Central depois com a barra lateral fechada ou rolada
            return hwnd
        }
        state := CentralTryOpenSaved()
        if state = "ok"
            return CentralFind()
        ; Última tentativa antes de perguntar: abrir a barra lateral recolhida e procurar de novo.
        if hwnd := CentralOpenFromSidebar(true) {
            try CentralSaveLink(hwnd)  ; o link salvo faltava ou estava velho
            return hwnd
        }
        if !CentralAskCreate(state)
            return 0
        CentralPreflight()
        warnings := CentralCreate()
        TrayTip("Central criada" (warnings ? ". " warnings : " e com o botão de voz."), ProductName, 1)
        return CentralFind()
    } finally {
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
        throw Error("A Central está aberta, mas não achei o botão de voz. Ligue a voz pelo app.")
    if inCall()
        return "já havia uma chamada"
    if !WinActive(hwnd)
        throw Error("A janela da Central saiu da frente antes do clique. Não cliquei em nada.")
    CentralFinder.Press(button)
    if !CentralWaitFor(inCall, CentralCallTimeout)
        throw Error("Cliquei no botão de voz, mas a chamada não começou. Se o app pediu o microfone, permita e tente de novo.")
    CentralFinder.NoteNames(hwnd, "em_chamada")
    return "ligada"
}

; ---------- procurar / reabrir ----------

CentralFind() {
    for hwnd in WinGetList(CentralClaudeWin)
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
    if !hwnd := WinExist(CentralClaudeWin)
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

; "ok": abriu e tem voz · "arquivada" · "novoz": abriu sem voz · "notfound": não abriu · "none": sem link salvo
CentralTryOpenSaved() {
    if !FileExist(CentralLinkFile)
        return "none"
    link := Trim(FileRead(CentralLinkFile, "UTF-8"), " `t`r`n")
    if !RegExMatch(link, CentralSessionLinkPattern)
        return "none"
    CentralSetStep("1 · reabrir a Central pelo link salvo")
    Run(RegExReplace(link, "^https://", "claude://"))
    hwnd := CentralWaitFor(CentralFind, CentralLinkOpenTimeout)
    if !hwnd
        return "notfound"
    CentralFocus(hwnd)
    switch CentralState(hwnd, CentralVoiceTimeout) {
        case "ativa": return "ok"
        case "arquivada": return "arquivada"
        default: return "novoz"
    }
}

CentralAskCreate(state) {
    switch state {
        case "none":
            msg := "Não achei uma janela chamada `"" CentralTitle "`" nem um link salvo de Central.`n`n"
                . "Se a Central existe e só não está aberta, clique Não, abra-a no app e rode de novo.`n`n"
                . "Criar uma Central nova?"
        case "notfound":
            msg := "O link salvo (" CentralLinkFile ") não abriu uma sessão chamada `"" CentralTitle "`": "
                . "ela pode ter sido apagada ou renomeada.`n`nCriar uma Central nova?"
        case "arquivada":
            msg := "A Central que eu conhecia está arquivada e não achei outra ativa.`n`n"
                . "Criar uma Central nova?"
        case "novoz":
            msg := "A Central salva abriu, mas sem o botão de voz.`n`n"
                . "Criar uma Central nova? A antiga continua no app."
    }
    return MsgBox(msg, "Central", "YesNo Icon? Default2") = "Yes"
}

; ---------- criar ----------

CentralPreflight() {
    CentralSetStep("0 · conferir os arquivos")
    if (missing := CentralFinder.Missing()).Length {
        list := ""
        for path in missing
            list .= "`n  " path
        throw Error("Faltam arquivos:" list)
    }
}

; Devolve "" ou um aviso que não impede o uso da Central.
CentralCreate() {
    global CentralSessionSent
    prompt := CentralSettings.prompt

    CentralSetStep("2 · abrir uma sessão nova na nuvem")
    Run("claude://code/new?environment=" CentralSettings.environmentId)
    hwnd := WinWaitActive(CentralClaudeWin, , CentralAppTimeout / 1000)
    if !hwnd && !(hwnd := WinExist(CentralClaudeWin))
        throw Error("O app do Claude não abriu.")
    CentralFocus(hwnd)
    if !voice := CentralWaitFor(() => CentralFinder.Voice(hwnd), CentralDraftTimeout)
        throw Error("O rascunho de sessão nova não carregou: não vi o campo de mensagem vazio com o botão de voz.")

    CentralSetStep("2 · escolher " CentralSettings.environmentName " sem repositório (" CentralZeroLabel ")")
    envName := CentralSettings.environmentName
    chips := CentralWaitLabels(() => CentralFinder.DraftChips(hwnd, voice, [envName, CentralZeroLabel]), [envName], CentralPickerTimeout)
    if !chips
        throw Error("O rascunho não abriu no ambiente " envName ".")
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

    CentralSetStep("3 · colar o prompt")
    CentralPutClipboard(prompt)
    Send("^a^v")
    if !CentralWaitFor(() => CentralFinder.Send(hwnd, voice), CentralSendTimeout) {
        field := CentralFinder.Composer(voice)
        CentralClickAt(field.x, field.y)
        Send("^a^v")
        if !CentralWaitFor(() => CentralFinder.Send(hwnd, voice), CentralSendTimeout)
            throw Error("Colei o prompt, mas o botão de enviar não ficou ativo.`n"
                . "O campo de mensagem pode não ter recebido o foco: ajuste CentralComposerOffsetX/Y.")
    }

    CentralSetStep("3 · enviar o prompt")
    CentralFinder.NoteNames(hwnd, "texto_no_campo")
    CentralFinder.Press(CentralFinder.Send(hwnd, voice))
    if !CentralWaitFor(() => CentralFinder.SessionMenu(hwnd), CentralSessionTimeout)
        throw Error("Cliquei em enviar, mas a página da sessão (o ⋯ ao lado do título) não apareceu.")
    CentralSessionSent := true

    CentralSetStep("4 · renomear para `"" CentralTitle "`"")
    CentralRenameSession(hwnd)

    CentralSetStep("4 · fixar a Central")
    warning := CentralPinSession(hwnd)

    CentralSetStep("4 · guardar o link da Central")
    linkWarning := CentralSaveLink(hwnd)
    warning := warning && linkWarning ? warning " " linkWarning : warning linkWarning

    CentralSetStep("5 · conferir a janela e o botão de voz")
    if !CentralFind()
        throw Error("A janela `"" CentralTitle "`" sumiu depois de renomear.")
    if !CentralWaitFor(() => CentralFinder.Voice(hwnd), CentralVoiceTimeout)
        throw Error("A sessão `"" CentralTitle "`" existe, mas o botão de voz não apareceu.")
    return warning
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
            throw Error("Abri `"" CentralRenameLabel "`", mas o campo do nome não ficou com o foco. Nada foi digitado.")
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
    throw Error("Depois de 3 tentativas o título da janela não ficou `"" CentralTitle " — Claude`" (está `""
        . WinGetTitle(hwnd) "`").")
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
    return "Não consegui guardar o link dela; na próxima vez, se a janela estiver fechada, o programa vai perguntar antes de criar."
}

; Fixa a sessão pelo menu ⋯ e confere: no menu reaberto, a linha "Fixar" não aparece mais.
; Devolve "" ou um aviso (não fixar não impede o uso da Central).
CentralPinSession(hwnd) {
    if !item := CentralOpenSessionMenu(hwnd, CentralPinLabel)
        return "Não consegui fixá-la (não achei `"" CentralPinLabel "`" no menu ⋯)."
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
        throw Error("Não achei o ⋯ ao lado do título da sessão.")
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
        CentralLog("Nada abriu pelo nome, tento com um clique")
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
    CentralLog(name)
}

CentralFailureText(e) {
    text := "Parou no passo " CentralCurrentStep ".`n`n" e.Message
    if CentralSessionSent
        text .= "`n`nA sessão já foi criada e o prompt enviado. Não rode de novo: termine à mão o que faltou "
            . "(" CentralRenameLabel " para `"" CentralTitle "`" pelo menu ⋯ da sessão)."
    return text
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
