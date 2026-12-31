#Requires AutoHotkey v2.0 64-bit

; passos: o que a pílula escreve enquanto a Central abre ou é criada. O auxiliar só manda o número da frase (CentralSetStep);
; quem escreve é o principal, com frase_1, frase_2... no idioma do programa. Nada da pessoa nem do ambiente. Cada frase cabe em
; duas linhas da pílula.

; A chave da frase deste número, ou "".
StepPhrase(number) => number >= 1 && number <= 14 ? "frase_" number : ""
global WaitingPhrase := "frase_esperando"

; Cada passo do atalho.ahk e a sua frase. Um passo que pergunta algo não tem frase: ali vale a WaitingPhrase.
global StepPhraseOf := Map(
    "passo_config", 1,
    "passo_arquivos", 1,
    "passo_procurar", 2,
    "passo_barra", 2,
    "passo_barra_abrindo", 2,
    "passo_link", 3,
    "passo_sem_nome", 0,
    "passo_em_conversa", 0,
    "passo_sessao", 4,
    "passo_ambiente", 5,
    "passo_ambiente_nome", 5,
    "passo_nuvem", 6,
    "passo_codigo", 6,
    "passo_zero", 7,
    "passo_zero_nuvem", 6,
    "passo_colar", 8,
    "passo_enviar", 9,
    "passo_renomear", 10,
    "passo_fixar", 11,
    "passo_guardar_link", 12,
    "passo_conferir_nome", 13,
    "passo_conferir_janela", 13,
    "passo_voz", 14)
