#Requires AutoHotkey v2.0 64-bit

; passos: o que a pílula escreve enquanto a Central abre ou é criada. O auxiliar só manda o número da frase (CentralSetStep);
; quem escreve é o principal. Textos fixos, sem nada da pessoa nem do ambiente. Cada frase cabe em duas linhas da pílula.

global StepPhrases := ["Preparando…", "Procurando a Central…", "Reabrindo a Central…", "Abrindo uma sessão nova…", "Escolhendo o ambiente…",
    "Conferindo o ambiente…", "Deixando sem repositório…", "Colando as instruções…", "Enviando as instruções…", "Dando o nome Central…",
    "Fixando na barra lateral…", "Guardando o link…", "Quase pronto…", "Ligando a voz…"]
global WaitingPhrase := "Esperando você"

; Cada passo do atalho.ahk e a sua frase. Um passo que pergunta algo não tem frase: ali vale a WaitingPhrase.
global StepPhraseOf := Map(
    "0 · ler a configuração", 1,
    "0 · conferir os arquivos", 1,
    "1 · procurar a Central", 2,
    "1 · procurar a Central na barra lateral", 2,
    "1 · procurar a Central na barra lateral (abrindo a barra)", 2,
    "1 · reabrir a Central pelo link salvo", 3,
    "1 · há uma sessão criada sem o nome", 0,
    "1 · há uma conversa por voz em andamento", 0,
    "2 · abrir uma sessão nova na nuvem", 4,
    "2 · conferir o ambiente", 5,
    "2 · escolher o ambiente pelo nome", 5,
    "2 · confirmar que é na nuvem", 6,
    "2 · escolher sem repositório, com o código do ambiente", 7,
    "2 · escolher `"Começar do zero`"", 7,
    "2 · confirmar `"Começar do zero`" e o ambiente", 6,
    "3 · colar o prompt", 8,
    "3 · enviar o prompt", 9,
    "4 · renomear para `"Central`"", 10,
    "4 · fixar a Central", 11,
    "4 · guardar o link da Central", 12,
    "4 · conferir o nome", 13,
    "5 · conferir a janela e o botão de voz", 13,
    "6 · ligar a voz", 14)
