#Requires AutoHotkey v2.0 64-bit

#Warn All, Off
; Prova que "Copiar diagnóstico" não leva nada da pessoa. O workflow o copia para a pasta portátil montada e o roda lá;
; usa uma pasta de dados temporária. Saída: 0 passou; 1 vazou ou faltou algo, com a lista em stdout.

EnvSet("LOCALAPPDATA", A_Temp "\teste-diagnostico-" A_TickCount)
DirCreate(EnvGet("LOCALAPPDATA"))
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
global CentralFinder := 0

WritePairs(CentralConfigFile, Map("Nome", "Zuleica Prado", "Tratamento", "Zuzu", "Persona", "pirata alegre", "EnvironmentName", "Girassol Azul", "EnvironmentId", "env_segredo9"))
CentralWriteRules("Nunca marque nada na sexta.`nMeu projeto é o Quintal")

; O que a tela pode mostrar: nomes de interface e, misturados, títulos, ambientes e pessoas
screen := ["Falar com o Claude", "Mais opções para Orçamento da reforma", "Orçamento da reforma", "Ambiente: Girassol Azul", "Ambiente: Horta Nova",
    "Ambiente: Nuvem", "Conta de Zuleica", "zuleica@exemplo.com", "Voice mode"]
names := ""
for name in screen
    if (kept := CentralInterfaceName(name, ["Orçamento da reforma"])) != ""
        names .= kept "; "
; O que uma lista aberta pode mostrar: ambientes, repositórios e a opção com algo a mais
listed := ""
for name in ["Pastas, repositórios, ambientes", "Recentes", "✎ Começar do zero", "Começar do zero em Quintal", "Girassol Azul", "zuleica/orçamento", "Ambiente: Horta Nova", "Nuvem"]
    listed .= CentralDescribe({type: 50011, name: name, invoke: true, expand: false, select: false, toggle: false, chosen: false}) "; "
; Com o ambiente do rascunho conhecido, o nome dele some; em volta ficam as palavras do app, a pontuação e a contagem do resto
CentralHiddenName := "Horta Nova"
for name in ["Onde executar: Horta Nova", "Horta Nova Quintal", "Editar Horta Nova", "Horta Nova, ambiente de nuvem com Girassol", "Horta Nova Rede limitada do Quintal, configurações", "Zuleica (zuleica@exemplo.com): Horta Nova"]
    listed .= CentralListName(name) "; "
CentralHiddenName := ""
WritePairs(CentralNamesFile, Map("lista_teste", listed))
; A segunda rede: mesmo o que entrou por engano é riscado
WritePairs(CentralNamesFile, Map("tela", names, "engano", "Girassol Azul, zuzu, env_segredo9 e https://claude.ai/code/session_Abc123, Nunca marque nada na sexta."))
WritePairs(DiagnosticFile, Map("Passo", "2 · conferir o ambiente", "Caminho", "claude://claude.ai/code/cshk_Abc"))
text := DiagnosticText(), problems := ""
for private in ["Zuleica", "Prado", "Zuzu", "pirata", "Girassol", "Horta", "segredo", "env_", "session_", "cshk_", "https:", "claude://", "sexta", "Quintal", "Orçamento", "reforma", "exemplo.com", A_UserName]
    if InStr(text, private)
        problems .= "vazou: " private "`n"
for expected in ["Falar com o Claude", "Voice mode", "Mais opções para (título)", "Ambiente: (nome)", "Ambiente: Nuvem", "2 · conferir o ambiente", "Windows ", "escala", "item de menu [Invoke] Começar do zero;",
    "Começar do zero em [7]", "item de menu [Invoke] [13];", "Ambiente: [10]", "[17];", "(nome) [7]", "(nome) Rede limitada do [7], configurações", "[7] ([19]): (nome)", "Pastas, repositórios, ambientes", "Onde executar: (nome)", "Editar (nome)", "(nome), ambiente de nuvem com [8]"]
    if !InStr(text, expected)
        problems .= "faltou: " expected "`n"
DirDelete(EnvGet("LOCALAPPDATA"), true)
FileAppend(problems = "" ? "ok: o diagnóstico não leva dados da pessoa`n" : problems "`n" text, "*", "UTF-8")
ExitApp(problems = "" ? 0 : 1)
