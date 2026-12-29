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
#Include "atalho.ahk"
CentralLog(text) => 0
CentralBanner(on) => 0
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
; A segunda rede: mesmo o que entrou por engano é riscado
WritePairs(CentralNamesFile, Map("tela", names, "engano", "Girassol Azul, zuzu, env_segredo9 e https://claude.ai/code/session_Abc123, Nunca marque nada na sexta."))
WritePairs(DiagnosticFile, Map("Passo", "2 · conferir o ambiente", "Caminho", "claude://claude.ai/code/cshk_Abc"))
text := DiagnosticText(), problems := ""
for private in ["Zuleica", "Prado", "Zuzu", "pirata", "Girassol", "Horta", "segredo", "env_", "session_", "cshk_", "https:", "claude://", "sexta", "Quintal", "Orçamento", "reforma", "exemplo.com", A_UserName]
    if InStr(text, private)
        problems .= "vazou: " private "`n"
for expected in ["Falar com o Claude", "Voice mode", "Mais opções para (título)", "Ambiente: (nome)", "Ambiente: Nuvem", "2 · conferir o ambiente", "Windows ", "escala"]
    if !InStr(text, expected)
        problems .= "faltou: " expected "`n"
DirDelete(EnvGet("LOCALAPPDATA"), true)
FileAppend(problems = "" ? "ok: o diagnóstico não leva dados da pessoa`n" : problems "`n" text, "*", "UTF-8")
ExitApp(problems = "" ? 0 : 1)
