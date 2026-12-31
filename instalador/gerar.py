#!/usr/bin/env python3
"""Gera os pacotes do programa. O nome vem do produto.ini, na raiz do repositório.

  python gerar.py --versao 1.0.0 [--ahk2 AutoHotkey64.exe]
                  [--ahk1 AutoHotkeyU64.exe --ahk2exe Ahk2Exe.ahk] [--iscc ISCC.exe --ahk-fonte v2.0.0.zip]
  python gerar.py --textos       refaz os três README e a LICENSE com o nome do produto.ini
  python gerar.py --conferir     falha se um README ou a LICENSE estiverem com outro nome, ou se o CHANGELOG.md sair do formato
  python gerar.py --mudancas PASTA   só escreve o que mudou em cada versão, em PASTA/<versão>.md, para a página dela

Sem opções extras sai só o zip portátil (.ahk, precisa do AutoHotkey v2 instalado).
  --ahk2                 também o zip completo, com o AutoHotkey oficial sem modificação
  --ahk1 e --ahk2exe     também os dois .exe compilados (o Ahk2Exe é um script de AutoHotkey v1)
  --iscc                 também o instalador; precisa do --ahk-fonte
  --com-mudancas         falha se o CHANGELOG.md não tiver a seção desta versão (o workflow exige numa tag);
                         tendo, o que mudou em cada versão sai em mudancas/<versão>.md, para a página dela
  --teste N              instalador de teste, para experimentar antes de publicar: só ele sai, e nunca é publicado. Os .exe levam o
                         número anterior com N no fim (0.1.8.900 é teste da 0.1.9), e é por ele que o programa sabe que é teste;
                         N de 900 a 65535. Ver app/versao-de-teste.ahk
  --ahk-fonte            o zip oficial do código-fonte da mesma versão do AutoHotkey, para publicar junto dos .exe
Os arquivos do repositório não são alterados, fora o --textos. Fora do Windows, os .exe rodam pelo Wine (variável WINE64).
"""
import argparse, datetime, hashlib, os, pathlib, re, shutil, subprocess, sys, zipfile

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent
APP = ROOT / "app"
AHK_SOURCE = "https://github.com/AutoHotkey/AutoHotkey/tree/v"
AHK_SOURCE_ZIP = "AutoHotkey-{}-codigo-fonte.zip"
SCRIPTS = ["principal.ahk", "auxiliar.ahk", "produto.ahk", "configuracao.ahk", "janela-configuracao.ahk", "janela-sobre.ahk", "diagnostico.ahk",
           "holograma.ahk", "barra.ahk", "medidor.ahk", "atalho.ahk", "botoes.ahk", "acessibilidade.ahk", "lista.ahk", "janela-pergunta.ahk", "janela-visual.ahk", "janela-menu.ahk", "cores.ahk", "passos.ahk", "atualizacao.ahk",
           "atualizar.ahk", "baixar.ahk", "idioma.ahk", "nomes-do-app.ahk", "versao-de-teste.ahk"]
DATA = ["holograma.html", "holograma.ico", "WebView2Loader.dll", "WebView2Loader-LICENCA.txt", "prompt-modelo.txt", "prompt-modelo-0.1.8.txt",
        "prompt-modelo.en.txt", "prompt-modelo.es.txt", "idiomas/pt.txt", "idiomas/en.txt", "idiomas/es.txt", "ocr.ps1", "imagens/voz.png", "imagens/menu.png", "imagens/barra.png"]


def product(path):
    """The three values of produto.ini, checked for every place they are used in."""
    values = dict(re.findall(r"^\s*(\w+)\s*=\s*(.*?)\s*$", path.read_text("utf-8-sig"), re.M))
    name, exe, data = (values.get(k, "") for k in ("Nome", "Exe", "PastaDados"))
    if not re.fullmatch(r"[^\W_](?:[\w .-]*[^\W_])?", name):
        sys.exit("produto.ini: Nome só pode ter letras, números, espaço, ponto e hífen")
    for key, value in (("Exe", exe), ("PastaDados", data)):
        if not re.fullmatch(r"[A-Za-z0-9]+", value):
            sys.exit(f"produto.ini: {key} só pode ter letras sem acento e números")
    return name, exe, data


def texts():
    """The three READMEs and LICENSE with the current name."""
    return {ROOT / out: fill(HERE / "textos" / model) for out, model in (("README.md", "README.modelo.md"), ("README.en.md", "README.en.modelo.md"),
                                                                            ("README.es.md", "README.es.modelo.md"), ("LICENSE", "LICENSE.modelo"))}


def fill(path, **more):
    text = path.read_text("utf-8")
    for key, value in {"NOME": NAME, "EXE": EXE, "PASTA": FOLDER, **more}.items():
        text = text.replace("{" + key + "}", value)
    return text


def changes():
    """{version: points} of CHANGELOG.md, the only source of what changed. The program reads the same lines (atualizar.ahk, NewsBetween)."""
    found, last = {}, None
    for number, line in enumerate((ROOT / "CHANGELOG.md").read_text("utf-8").split("\n"), 1):
        wrong = lambda why: sys.exit(f"CHANGELOG.md, linha {number}: {why}")
        if line.startswith("##"):
            title = re.fullmatch(r"## ((?:0|[1-9]\d{0,4})(?:\.(?:0|[1-9]\d{0,4})){2})(?: - (\d{4}-\d\d-\d\d))?", line)
            if not title:
                wrong("o título é ## 1.2.3 - 2026-12-31, ou sem a data")
            if title[2]:
                try:
                    datetime.date.fromisoformat(title[2])
                except ValueError:
                    wrong("essa data não existe")
            if last and tuple(map(int, title[1].split("."))) >= tuple(map(int, last.split("."))):
                wrong("a versão mais nova vem primeiro, e cada uma só uma vez")
            last, found[title[1]] = title[1], []
        elif last and line.startswith("- "):
            if len(line) > 302:
                wrong("o ponto passa de 300 letras, e o programa o cortaria")
            found[last].append(line[2:])
        elif last and line.strip():
            wrong("depois do primeiro título, só títulos e linhas que começam com '- '")
    empty = [version for version, points in found.items() if not points]
    if empty or not found:
        sys.exit(f"CHANGELOG.md: sem pontos em {', '.join(empty) or 'nenhuma versão'}")
    return found


def write_changes(folder):
    folder.mkdir(parents=True, exist_ok=True)
    for version, points in changes().items():
        (folder / f"{version}.md").write_text("".join(f"- {point}\n" for point in points), "utf-8", newline="\n")


def stage_script(source, target, title, exe, version):
    """Copy of a script with the compiler's instructions: icon, names and version of the .exe."""
    text = source.read_text("utf-8-sig")
    target.write_text(f""";@Ahk2Exe-SetMainIcon holograma.ico
;@Ahk2Exe-SetName {NAME}
;@Ahk2Exe-SetDescription {title}
;@Ahk2Exe-SetVersion {version}
;@Ahk2Exe-SetOrigFilename {exe}
;@Ahk2Exe-SetCopyright Veja LICENCAS.txt
{text}""", "utf-8-sig", newline="\n")


def run(command, **kw):
    if os.name != "nt":
        command = [os.environ.get("WINE64", "wine")] + [str(c) for c in command]
    print(">", *command, flush=True)
    return subprocess.run([str(c) for c in command], **kw)


def native(path):
    """Path as the Windows program sees it."""
    path = str(pathlib.Path(path).resolve())
    return path if os.name == "nt" else "Z:" + path.replace("/", "\\")


def file_version(exe, parts=3):
    data = pathlib.Path(exe).read_bytes()
    at = data.find(b"\xbd\x04\xef\xfe")     # VS_FIXEDFILEINFO
    high, low = (int.from_bytes(data[at + i:at + i + 4], "little") for i in (8, 12))
    return ".".join(str(n) for n in (high >> 16, high & 0xFFFF, low >> 16, low & 0xFFFF)[:parts])


# Of each language of the program: the readme, the third-party notices and what gerar.py itself writes in them
PAPERS = {
    "pt": ("LEIA-ME.txt", "LICENCAS.txt", "versão {}", "não incluído neste pacote",
           "Código-fonte dessa versão: arquivo {}, na mesma\n  página de onde veio o instalador, e em\n  {}", "Código-fonte: {}",
           {"portatil": "Instale o AutoHotkey v2 de 64 bits (autohotkey.com) e abra o principal.ahk.",
            "completo": "Abra o AutoHotkey64.exe desta pasta. É o AutoHotkey oficial, sem modificação; ele abre o {}.", "app": "Abra o {} pelo Menu Iniciar."}),
    "en": ("README.txt", "LICENSES.txt", "version {}", "not included in this package",
           "Source code of that version: the file {}, on the same\n  page the installer came from, and at\n  {}", "Source code: {}",
           {"portatil": "Install 64-bit AutoHotkey v2 (autohotkey.com) and open principal.ahk.",
            "completo": "Open AutoHotkey64.exe in this folder. It is the official AutoHotkey, unmodified; it opens {}.", "app": "Open {} from the Start menu."}),
    "es": ("LEEME.txt", "LICENCIAS.txt", "versión {}", "no incluido en este paquete",
           "Código fuente de esa versión: archivo {}, en la misma\n  página de donde vino el instalador, y en\n  {}", "Código fuente: {}",
           {"portatil": "Instala AutoHotkey v2 de 64 bits (autohotkey.com) y abre principal.ahk.",
            "completo": "Abre AutoHotkey64.exe en esta carpeta. Es el AutoHotkey oficial, sin modificación; abre {}.", "app": "Abre {} desde el menú Inicio."}),
}


def papers(folder, version, ahk_version, package):
    """Readme and third-party notices in the three languages, and our licence."""
    made = {"LICENCA.txt": fill(HERE / "textos/LICENSE.modelo")}
    for readme, notices, has, without, where, only, how in PAPERS.values():
        source = where.format(AHK_SOURCE_ZIP.format(ahk_version), AHK_SOURCE + ahk_version) if ahk_version else only.format(AHK_SOURCE.removesuffix("/tree/v"))
        made[notices] = fill(HERE / "textos" / notices, AHK=has.format(ahk_version) if ahk_version else without, FONTE=source)
        made[readme] = fill(HERE / "textos" / readme, VERSAO=version, COMO=how[package].format(NAME))
    for name, text in made.items():
        (folder / name).write_text(text, "utf-8-sig", newline="\r\n")
    if ahk_version:
        for name in ("AutoHotkey-LICENCA.txt", "PCRE-LICENCA.txt"):
            shutil.copy(HERE / "textos" / name, folder)


def source_version(path):
    """Version of the source code in GitHub's zip of an AutoHotkey tag, by its only top folder."""
    with zipfile.ZipFile(path) as z:
        names = z.namelist()
    top = {n.split("/")[0] for n in names}
    found = re.fullmatch(r"AutoHotkey-([\d.]+)", top.pop()) if len(top) == 1 else None
    if not found or not any("/source/" in n for n in names):
        sys.exit(f"{path} não parece o código-fonte do AutoHotkey")
    return found[1]


def zip_folder(folder, target):
    with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as z:
        for f in sorted(p for p in folder.rglob("*") if p.is_file()):
            z.write(f, f"{EXE}/{f.relative_to(folder).as_posix()}")


def main():
    global NAME, EXE, FOLDER
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--versao")
    p.add_argument("--textos", action="store_true")
    p.add_argument("--conferir", action="store_true")
    p.add_argument("--com-mudancas", action="store_true")
    p.add_argument("--mudancas", type=pathlib.Path)
    p.add_argument("--teste", type=int)
    p.add_argument("--saida", type=pathlib.Path, default=ROOT / "saida")
    p.add_argument("--produto", type=pathlib.Path, default=ROOT / "produto.ini", help="outro arquivo de definição, para testar um nome")
    for tool in ("ahk2", "ahk1", "ahk2exe", "iscc", "ahk-fonte"):
        p.add_argument("--" + tool, type=pathlib.Path)
    a = p.parse_args()
    NAME, EXE, FOLDER = product(a.produto)

    if a.textos:
        for path, text in texts().items():
            path.write_text(text, "utf-8", newline="\n")
    if a.conferir:
        old = [path.name for path, text in texts().items() if not path.is_file() or path.read_text("utf-8") != text]
        if old:
            sys.exit(f"Desatualizado: {', '.join(old)}. Rode: python instalador/gerar.py --textos")
        changes()
    if a.mudancas:
        write_changes(a.mudancas)
    if not a.versao:
        if a.textos or a.conferir or a.mudancas:
            return
        sys.exit("Falta --versao")

    if not re.fullmatch(r"\d{1,5}(\.\d{1,5}){2}", a.versao):
        sys.exit("A versão precisa ser no formato 1.2.3")
    if a.iscc and not a.ahk2exe or a.ahk2exe and not (a.ahk1 and a.ahk2):
        sys.exit("O instalador precisa do --ahk2exe, que precisa de --ahk1 e --ahk2")
    if a.iscc and not a.ahk_fonte or a.ahk_fonte and not a.ahk2:
        sys.exit("O instalador precisa do --ahk-fonte, que precisa do --ahk2")
    for tool in (a.ahk2, a.ahk1, a.ahk2exe, a.iscc, a.ahk_fonte):
        if tool and not tool.is_file():
            sys.exit(f"Não achei {tool}")
    label, marked = a.versao, f"{a.versao}.0"
    if a.teste is not None:
        *start, last = map(int, a.versao.split("."))
        if not 900 <= a.teste <= 65535 or not last or not a.iscc:
            sys.exit("O --teste vai de 900 a 65535, precisa do --iscc e de uma versão que não termine em .0")
        label, marked = f"{a.versao}-teste-{a.teste}", ".".join(map(str, (*start, last - 1, a.teste)))
    missing = [f for f in SCRIPTS + DATA if not (APP / f).is_file()]
    if missing:
        sys.exit("Faltam em app: " + ", ".join(missing))

    points = changes().get(a.versao)
    if a.com_mudancas and not points:
        sys.exit(f"CHANGELOG.md: falta a seção ## {a.versao}")

    out = a.saida.resolve() / label
    shutil.rmtree(out, ignore_errors=True)
    work = out / "_montagem"
    work.mkdir(parents=True)
    made = []

    def folder(name, scripts=()):
        f = work / name
        for item in [*DATA, *scripts]:
            (f / item).parent.mkdir(parents=True, exist_ok=True)
            shutil.copy(APP / item, f / item)
        shutil.copy(a.produto, f / "produto.ini")
        return f

    portable = folder("portatil", SCRIPTS)
    papers(portable, a.versao, None, "portatil")
    made.append(f"{EXE}-{a.versao}-portatil.zip")
    zip_folder(portable, out / made[-1])

    if a.ahk2:
        ahk_version = file_version(a.ahk2)
        if a.ahk_fonte:
            if source_version(a.ahk_fonte) != ahk_version:
                sys.exit(f"O código-fonte é da versão {source_version(a.ahk_fonte)}, e o AutoHotkey é {ahk_version}")
            made.append(AHK_SOURCE_ZIP.format(ahk_version))
            shutil.copy(a.ahk_fonte, out / made[-1])
        full = folder("completo", SCRIPTS)
        # AutoHotkey opens the script that has its own name, in its own folder.
        shutil.copy(a.ahk2, full / "AutoHotkey64.exe")
        (full / "AutoHotkey64.ahk").write_text('#Requires AutoHotkey v2.0 64-bit\nRun(\'"\' A_AhkPath \'" "\' A_ScriptDir \'\\principal.ahk"\')\n', "utf-8-sig")
        papers(full, a.versao, ahk_version, "completo")
        made.append(f"{EXE}-{a.versao}-completo.zip")
        zip_folder(full, out / made[-1])

    if a.ahk2exe:
        app = folder("app")
        stage = folder("compilar", SCRIPTS)
        for script, exe, title in (("principal", f"{EXE}.exe", NAME), ("auxiliar", f"{EXE}-auxiliar.exe", f"{NAME} (auxiliar do atalho)")):
            stage_script(APP / f"{script}.ahk", stage / f"{script}.ahk", title, exe, marked)
            # Ahk2Exe only accepts a base with one of AutoHotkey's own file names; otherwise it waits on a dialog.
            r = run([a.ahk1, "/ErrorStdOut", native(a.ahk2exe), "/in", native(stage / f"{script}.ahk"), "/out", native(app / exe),
                     "/base", native(full / "AutoHotkey64.exe"), "/compress", "0", "/silent", "verbose"], timeout=180)
            if r.returncode or not (app / exe).is_file():
                sys.exit(f"O Ahk2Exe falhou em {script} (código {r.returncode})")
            if file_version(app / exe, 4) != marked:
                sys.exit(f"Versão gravada em {exe}: {file_version(app / exe, 4)}")
        papers(app, a.versao, ahk_version, "app")
        if a.iscc:
            r = run([a.iscc, "/Qp", f"/DAppVersion={label}", f"/DFileVersion={marked}", f"/DAppFiles={native(app)}", f"/DNome={NAME}", f"/DExe={EXE}", f"/DPasta={FOLDER}",
                     f"/O{native(out)}", native(HERE / "instalador.iss")])
            made.append(f"{EXE}-{label}-instalador.exe")
            if r.returncode or not (out / made[-1]).is_file():
                sys.exit("O Inno Setup falhou")

    if a.teste is not None:   # only the installer
        for name in made[:-1]:
            (out / name).unlink()
        made = made[-1:]
    elif points:
        write_changes(out / "mudancas")
    lines = [f"{hashlib.sha256((out / f).read_bytes()).hexdigest()}  {f}\n" for f in made]
    (out / "SHA256SUMS.txt").write_text("".join(lines), "ascii", newline="\n")
    print("".join(lines), end="")


if __name__ == "__main__":
    main()
