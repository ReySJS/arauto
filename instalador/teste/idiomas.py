#!/usr/bin/env python3
"""Confere os textos do programa nos três idiomas. Só lê os arquivos do repositório: roda em qualquer sistema, sem o AutoHotkey.

  python instalador/teste/idiomas.py

Falha se, em app/idiomas, faltar ou sobrar uma chave num idioma, se ela se repetir, estiver vazia, ou se as partes {1}, {2} não forem
as mesmas nos três; se o código pedir uma chave que não existe, ou se nenhum código usar uma que existe; e se sobrar no código um texto
que a pessoa veria e que não veio de lá. Confere também os textos próprios do instalador e os modelos das instruções da Central.
"""
import pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
APP = ROOT / "app"
LANGUAGES = ("pt", "en", "es")
problems = []


def wrong(text):
    problems.append(text)


def texts(language):
    found = {}
    for number, line in enumerate((APP / "idiomas" / f"{language}.txt").read_text("utf-8-sig").splitlines(), 1):
        if not line.strip() or line.lstrip().startswith(";"):
            continue
        pair = re.fullmatch(r"\s*(\w+)\s*=\s*(.*?)\s*", line)
        if not pair:
            wrong(f"{language}.txt, linha {number}: não é chave = valor")
        elif pair[1] in found:
            wrong(f"{language}.txt, linha {number}: {pair[1]} se repete")
        else:
            found[pair[1]] = pair[2]
            if not pair[2]:
                wrong(f"{language}.txt, linha {number}: {pair[1]} está vazia")
    return found


def split_code(line):
    """A line of AutoHotkey without its comment, and the texts between quotes in it: (code with the texts emptied, [texts])."""
    code, found, i, quote, start = "", [], 0, "", 0
    while i < len(line):
        c = line[i]
        if quote:
            if c == "`":
                i += 1
            elif c == quote:
                found.append(line[start:i])
                quote, code = "", code + c
        elif c in "\"'":
            quote, start, code = c, i + 1, code + c
        elif c == ";" and (i == 0 or line[i - 1] in " \t"):
            break
        else:
            code += c
        i += 1
    return code, found


def check_keys(known):
    first = known["pt"]
    for language in LANGUAGES[1:]:
        for key in first.keys() - known[language].keys():
            wrong(f"{language}.txt: falta {key}")
        for key in known[language].keys() - first.keys():
            wrong(f"{language}.txt: {key} não existe em português")
    for key, text in first.items():
        parts = {language: sorted(set(re.findall(r"\{(\d)\}", known[language].get(key, text)))) for language in LANGUAGES}
        if len(set(map(tuple, parts.values()))) > 1:
            wrong(f"{key}: as partes não são as mesmas: {parts}")


# Calls whose first text is a key. TextIn and AnswerIn take the language first
KEYED = r"\b(?:T|Trouble|UpdateFail|Fail|Stop|CentralStep|CentralNote|CentralTrail|SetOutline)\(\s*(?:true, |false, )?\"(\w+)\""
# A group of keys that the code builds: what comes before the variable part
BUILT = r"\"([a-z_]+_)\"(?:\s+\w|\s*,\s*\")"


def check_code(known):
    """Every key the code asks for exists, and every key has some code that names it."""
    source = {path.name: path.read_text("utf-8-sig") for path in sorted(APP.glob("*.ahk"))}
    named, groups = set(), set()
    for name, text in source.items():
        for number, line in enumerate(text.splitlines(), 1):
            code = split_code(line)
            for key in re.findall(KEYED, line):
                if key not in known["pt"] and not key.endswith("_"):
                    wrong(f"{name}, linha {number}: pede {key}, que não existe")
            named.update(code[1])
            groups.update(one for one in code[1] if re.fullmatch(r"[a-z]+(?:_[a-z]+)*_", one))
    for key in known["pt"]:
        if key not in named and not any(key.startswith(group) for group in groups):
            wrong(f"{key}: nenhum código a usa")


# A text with a letter outside English, or with two words of Portuguese, is for a person to read
PORTUGUESE = re.compile(r"[à-öø-ÿÀ-ÖØ-ß]|\b(?:não|nao|para|com|uma?|dos?|das?|que|em|por|seu|sua|está|abrir|fechar|clique|janela|nome)\b", re.I)
SHOWN = re.compile(r"\b(?:AskPerson|TellTrouble|MsgBox|Notify|AddText|AddButton|AddCheckbox|AddRadio|Heading|Label|Title|Mark|Button|TrayTip|InputBox|ToolTip)\(|\bthrow Error\(|\.Text := ")
# Where a text in Portuguese is not something the program says: the records, and what it recognizes on the app's screen
QUIET = re.compile(r"\b(?:Log|CentralLog)\(|\bTextIn\(\"pt\"|line := \"|\bthis\.(?:Note|One)\(|sem-idioma")
TABLES = {"nomes-do-app.ahk", "idioma.ahk"}
# Values the code compares, words of interfaces it knows, and errors that only reach a record or an exit code
INNER = {"não", "começo", "contém", "já havia uma chamada", "o botão não aceita a ação", "Versão inválida", "Não sei baixar isso"}


def check_left():
    for path in sorted(APP.glob("*.ahk")):
        if path.name in TABLES:
            continue
        for number, line in enumerate(path.read_text("utf-8-sig").splitlines(), 1):
            code, found = split_code(line)
            if QUIET.search(line):
                continue
            for text in found:
                if text in INNER or re.fullmatch(r"\|(?:\w+\|)+", text):
                    continue
                plain = re.sub(r"`.", " ", text)
                if PORTUGUESE.search(plain) and re.search(r"\w\s+\w|[à-ÿ]", plain):
                    wrong(f"{path.name}, linha {number}: texto fixo: {text}")
                elif SHOWN.search(line) and re.search(r"[A-Za-z]{3,} [A-Za-z]{2,}", plain) and not re.search(r"\b[xywh][mps+\d]|Background|Hidden|Segoe|ahk_", plain):
                    wrong(f"{path.name}, linha {number}: texto fixo numa janela: {text}")


def check_installer():
    text = (ROOT / "instalador/instalador.iss").read_text("utf-8-sig")
    names = {"pt": "ptbr", "en": "en", "es": "es"}
    listed = re.findall(r'^Name: "(\w+)"; MessagesFile', text, re.M)
    if sorted(listed) != sorted(names.values()):
        wrong(f"instalador.iss: os idiomas são {listed}")
    own = {name: set(re.findall(rf"^{name}\.(\w+)=.+$", text, re.M)) for name in names.values()}
    if len(set(map(frozenset, own.values()))) > 1 or not own["en"]:
        wrong(f"instalador.iss: os textos não são os mesmos nos três: {own}")
    for key in set(re.findall(r"CustomMessage\('(\w+)'\)", text)) | set(re.findall(r"\{cm:(\w+)\}", text)):
        if key not in own["en"]:
            wrong(f"instalador.iss: pede {key}, que não existe")
    code = text.split("[Code]")[1]
    for line in code.splitlines():
        if re.search(r"MsgBox\('|Result := '[^']", line) and "'1'" not in line:
            wrong(f"instalador.iss: texto fixo: {line.strip()}")


# What the Central does with links, images and videos is fixed in the base text, whatever the language or persona: each piece, by language
PREVIEWS = {
    "pt": ("uma frase do que mudou", "o que olhar nele", "até 3 caminhos de arquivo", "Nada de imagem ou vídeo feito só para mostrar", "mande aqui o link do artefato", "Havendo artefato, o link basta", "Nunca peça a uma sessão que produza imagem ou vídeo", "não há artefato, ou quando eu pedir",
           "e também imagem, vídeo e link", "vai clicável", "nunca em bloco de código", "\nPrévias:\n",
           "Faça isso sozinha, sempre, sem perguntar se eu quero ver", "sem abrir o conteúdo", "Abra a imagem só para conferir", "mande só o link"),
    "en": ("one sentence on what changed", "what to look at in it", "up to 3 file paths", "No image or video made just to be shown", "send the artifact link here", "When there is an artifact, the link is enough", "Never ask a session to produce an image or a video", "there is no artifact, or when I ask for it",
           "and also images, videos and links", "goes clickable", "never in a code block", "\nPreviews:\n",
           "Do it on your own, always, without asking whether I want to see it", "without opening its content", "Open the image only to check", "send only the link"),
    "es": ("una frase de qué cambió", "qué mirar en él", "hasta 3 rutas de archivo", "Nada de imagen o video hecho solo para mostrar", "envía aquí el enlace del artefacto", "Si hay artefacto, el enlace basta", "Nunca pidas a una sesión que produzca una imagen o un video", "no hay artefacto, o cuando yo lo pida",
           "y también imagen, video y enlace", "va clicable", "nunca en un bloque de código", "\nVistas previas:\n",
           "Hazlo por tu cuenta, siempre, sin preguntar si quiero verla", "sin abrir el contenido", "Abre la imagen solo para comprobar", "envía solo el enlace"),
}
PREVIEW_TOOLS = ("SendUserFile", 'display "render"', "read_file", "claude-artifacts", ".gz.part1", ".gz.partN", "MP4 H.264", "4 MB", "4 MiB")


def check_models():
    marks = {}
    for language in LANGUAGES:
        path = APP / ("prompt-modelo.txt" if language == "pt" else f"prompt-modelo.{language}.txt")
        text = path.read_text("utf-8")
        if left := set(re.findall(r"\{\w*\}", text)) - {"{NOME}", "{TRATAMENTO}", "{IDIOMA}", "{PERSONA}", "{AMBIENTES}"}:
            wrong(f"{path.name}: campo que o programa não preenche: {left}")
        tools = sorted(re.findall(r"\b[a-z]+_[a-z]+\b|SendUserFile|claude-artifacts|\"render\"|\[\"a/[^\]]+\]|\.gz\.part\w+|MP4 H\.264|\d+ Mi?B", text))
        for piece in PREVIEWS[language] + PREVIEW_TOOLS:
            if piece not in text:
                wrong(f"{path.name}: falta o trecho dos links e das prévias: {piece.strip()}")
        marks[language] = (tools, sorted(re.findall(r"\{[A-Z]+\}", text)), len(re.findall(r"^- |^\d\. ", text, re.M)))
    if len({str(value) for value in marks.values()}) > 1:
        wrong(f"modelos das instruções: marcas e pontos diferentes: {marks}")


known = {language: texts(language) for language in LANGUAGES}
check_keys(known), check_code(known), check_left(), check_installer(), check_models()
print("\n".join(problems) or f"ok: {len(known['pt'])} textos em três idiomas")
sys.exit(1 if problems else 0)
