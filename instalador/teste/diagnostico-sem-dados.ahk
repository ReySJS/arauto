#Requires AutoHotkey v2.0 64-bit

#Warn All, Off
; Prova que "Copiar diagnóstico" não leva nada da pessoa. O workflow o copia para a pasta portátil montada e o roda lá;
; usa uma pasta de dados temporária. Saída: 0 passou; 1 vazou ou faltou algo, com a lista em stdout.

; Argumento: o idioma do programa (pt se faltar). O app, com ele, no mesmo idioma.

global Tongue := A_Args.Length ? A_Args[1] : "pt"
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
UseLanguage(Tongue), UseApp(Tongue)
A(field) => AppWords(CentralApp.%field%)[1]   ; the label of the app

WritePairs(CentralConfigFile, Map("Nome", "Zuleica Prado", "Tratamento", "Zuzu", "Persona", "pirata alegre", "EnvironmentName", "Girassol Azul", "EnvironmentId", "env_segredo9"))
CentralWriteRules("Nunca marque nada na sexta.`nMeu projeto é o Quintal")

; O que a tela pode mostrar: nomes de interface e, misturados, títulos, ambientes e pessoas
screen := [A("voice"), A("more") "Orçamento da reforma", "Orçamento da reforma", A("environment") "Girassol Azul", A("environment") "Horta Nova",
    A("environment") A("cloud"), "Conta de Zuleica", "zuleica@exemplo.com", "Voice mode"]
names := ""
for name in screen
    if (kept := CentralInterfaceName(name, ["Orçamento da reforma"])) != ""
        names .= kept "; "
; O que uma lista aberta pode mostrar: ambientes, repositórios e a opção com algo a mais
listed := ""
for name in [CentralApp.known[CentralApp.known.Length], A("recents"), "✎ " A("zero"), A("zero") " Quintal", "Girassol Azul", "zuleica/orçamento", A("environment") "Horta Nova", A("cloud")]
    listed .= CentralDescribe({type: 50011, name: name, invoke: true, expand: false, select: false, toggle: false, chosen: false}) "; "
; Com o ambiente do rascunho conhecido, o nome dele some; em volta ficam as palavras do app, a pontuação e a contagem do resto
CentralHiddenName := "Horta Nova"
described := {pt: ["Onde executar: ", "Editar ", ", ambiente de nuvem com ", " Rede limitada do ", ", configurações"], en: ["Run on: ", "Edit ", ", cloud environment with ", " Limited network of ", ", settings"], es: ["Dónde ejecutar: ", "Editar ", ", entorno de nube con ", " Red limitado del ", ", configuración"]}.%Tongue%
for name in [described[1] "Horta Nova", "Horta Nova Quintal", described[2] "Horta Nova", "Horta Nova" described[3] "Girassol", "Horta Nova" described[4] "Quintal" described[5], "Zuleica (zuleica@exemplo.com): Horta Nova"]
    listed .= CentralListName(name) "; "
CentralHiddenName := ""
WritePairs(CentralNamesFile, Map("lista_teste", listed))
; A segunda rede: mesmo o que entrou por engano é riscado
WritePairs(CentralNamesFile, Map("tela", names, "engano", "Girassol Azul, zuzu, env_segredo9 e https://claude.ai/code/session_Abc123, Nunca marque nada na sexta."))
WritePairs(DiagnosticFile, Map("Passo", "2 · conferir o ambiente", "Caminho", "passo_voz > nota_app|lingua_es > claude://claude.ai/code/cshk_Abc"))
text := DiagnosticText(), problems := ""
for private in ["Zuleica", "Prado", "Zuzu", "pirata", "Girassol", "Horta", "segredo", "env_", "session_", "cshk_", "https:", "claude://", "sexta", "Quintal", "Orçamento", "reforma", "exemplo.com", A_UserName]
    if InStr(text, private)
        problems .= "vazou: " private "`n"
item := CentralTypeName(50011) " [Invoke] ", hidden := T("oculto_nome")
for expected in [A("voice"), "Voice mode", A("more") T("oculto_titulo"), A("environment") hidden, A("environment") A("cloud"), "2 · conferir o ambiente", T("passo_voz"), T("nota_app", T("lingua_es")), "Windows ", T("lingua_" Tongue), item A("zero") ";",
    A("zero") " [7]", item "[13];", A("environment") "[10]", "[17];", hidden " [7]", hidden described[4] "[7]" described[5], "[7] ([19]): " hidden, CentralApp.known[CentralApp.known.Length], described[1] hidden, described[2] hidden, hidden described[3] "[8]"]
    if !(Tongue = "pt" && expected = T("lingua_pt")) && !InStr(text, expected)
        problems .= "faltou: " expected "`n"
DirDelete(EnvGet("LOCALAPPDATA"), true)
FileAppend(problems = "" ? "ok: o diagnóstico não leva dados da pessoa`n" : problems "`n" text, "*", "UTF-8")
ExitApp(problems = "" ? 0 : 1)
