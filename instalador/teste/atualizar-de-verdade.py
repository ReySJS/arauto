#!/usr/bin/env python3
"""Atualiza o programa instalado, de ponta a ponta, com os pacotes de verdade: nenhum gancho dentro deles.

Faz de GitHub neste computador, na porta 443. Antes, quem chama precisa: apontar no arquivo hosts os endereços de HOSTS para
127.0.0.1 e confiar no certificado de teste. O workflow faz isso só durante este passo.

  python atualizar-de-verdade.py --ahk AutoHotkey64.exe --cert c.pem --chave c.key --exe Arauto --dados <pasta de dados>
      [--teste <instalador de teste> --oficial <instalador da versão que ele testa>]
      --app <pasta do programa> --agora <instalador desta versão> --nova <instalador de outra, mais nova> --antiga <instalador da última publicada>
"""
import argparse, hashlib, http.server, json, os, pathlib, re, ssl, subprocess, sys, threading, time

HERE = pathlib.Path(__file__).resolve().parent
HOSTS = ["api.github.com", "github.com", "raw.githubusercontent.com", "release-assets.githubusercontent.com"]
MINE = ["config.ini", "prompt.txt", "regras.txt", "link.txt", "holograma.ini", "idioma.ini"]
REPO = "/ReySJS/arauto"
wrong_sum, asked = False, []


def native(path):
    path = str(path)
    if os.name == "nt":
        return path
    return "C:" + path.split("/drive_c", 1)[1].replace("/", "\\") if "/drive_c" in path else "Z:" + path.replace("/", "\\")


def start(program, *args, **more):
    before = [] if os.name == "nt" else [os.environ.get("WINE64", "wine")]
    return subprocess.Popen([*before, str(program), *args], **more)


def handler(latest):
    """latest: {"new": installer, "version": its number}, changed between the cases."""
    class GitHub(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            host = self.headers.get("Host", "")
            new, version = latest["new"], latest["version"]
            data = new.read_bytes()
            asked.append(host + self.path)
            if host == "api.github.com" and self.path in (f"/repos{REPO}/releases/latest", f"/repos{REPO}/releases/tags/v{version}"):
                digest = hashlib.sha256(b"outro" if wrong_sum else data).hexdigest()
                self.send(json.dumps({"tag_name": f"v{version}", "draft": False, "prerelease": False,
                                      "assets": [{"name": new.name, "size": len(data), "digest": f"sha256:{digest}"}]}).encode())
            elif host == "github.com" and self.path == f"{REPO}/releases/download/v{version}/{new.name}":
                self.send_response(302)   # as the real one does
                self.send_header("Location", "https://release-assets.githubusercontent.com/arquivo?nome=x")
                self.send_header("Content-Length", "0")
                self.end_headers()
            elif host == "release-assets.githubusercontent.com":
                self.send(data)
            elif host == "raw.githubusercontent.com" and self.path == f"{REPO}/refs/tags/v{version}/CHANGELOG.md":
                self.send(f"## {version}\n- Ponto de teste.\n".encode())
            else:
                self.send(b"nada", 404)

        def send(self, body, status=200):
            self.send_response(status)
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def log_message(self, *a):
            pass
    return GitHub


def main():
    global wrong_sum
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    for name in ("ahk", "cert", "chave", "dados", "app", "agora", "nova", "antiga"):
        p.add_argument("--" + name, required=True, type=pathlib.Path)
    p.add_argument("--exe", required=True)
    p.add_argument("--teste", type=pathlib.Path)
    p.add_argument("--oficial", type=pathlib.Path)
    a = p.parse_args()
    number = lambda setup: re.search(r"-(\d+\.\d+\.\d+)(?:-teste-\d+)?-instalador", setup.name)[1]
    now, new, old = number(a.agora), number(a.nova), number(a.antiga)
    program, log = a.app / f"{a.exe}.exe", a.dados / "registro.log"

    latest = {"new": a.nova, "version": new}
    server = http.server.ThreadingHTTPServer(("127.0.0.1", 443), handler(latest))
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.load_cert_chain(a.cert, a.chave)
    server.socket = context.wrap_socket(server.socket, server_side=True)
    threading.Thread(target=server.serve_forever, daemon=True).start()

    def window(*action):
        out = start(a.ahk.resolve(), "/ErrorStdOut=UTF-8", native(HERE / "janela-do-programa.ahk"), native(program), *action, stdout=subprocess.PIPE).communicate(timeout=60)[0]
        pid, _, version = out.decode("utf-8", "replace").strip().partition(" ")
        return int(pid), version

    def told():
        return log.read_text("utf-8-sig", "replace") if log.exists() else ""

    def check(ok, text):
        if not ok:
            print("registro:\n" + told() + "\nperguntas:\n" + "\n".join(asked))
            sys.exit(f"FALHOU: {text}")
        print("ok:", text, flush=True)

    def wait(ready, seconds):
        end = time.time() + seconds
        while not (ok := ready()) and time.time() < end:
            time.sleep(0.5)
        return ok

    def setup(file, *more):
        code = start(file.resolve(), "/VERYSILENT", "/SUPPRESSMSGBOXES", "/NORESTART", *more).wait(180)
        check(code == 0, f"instalador da {number(file)}, código {code}")

    def close():
        pid = window()[0]
        if pid:
            start("taskkill", "/F", "/PID", str(pid), stdout=subprocess.DEVNULL).wait(30)
            check(wait(lambda: not window()[0], 20), "programa fechado para o próximo caso")

    def configure(language=None):
        """language: what idioma.ini says; None is someone who comes from a version that did not have it."""
        a.dados.mkdir(parents=True, exist_ok=True)
        (a.dados / "config.ini").write_text("Nome = Pessoa de Teste\nTratamento = você\nEnvironmentName = Ambiente de Teste\nLigarVoz = 0\n", "utf-8")
        (a.dados / "prompt.txt").write_text("Instruções de teste, feitas à mão.", "utf-8")
        (a.dados / "regras.txt").write_text("Primeira regra.", "utf-8")
        (a.dados / "link.txt").write_text("https://claude.ai/code/session_teste", "utf-8")
        (a.dados / "holograma.ini").write_text("[Holograma]\nCapsula=porthole\nCor=amber\n", "utf-8")
        (a.dados / "idioma.ini").unlink(missing_ok=True)
        if language:
            (a.dados / "idioma.ini").write_text(f"Idioma = {language}\n", "utf-8")
        (a.dados / "atualizacao.ini").unlink(missing_ok=True)
        log.unlink(missing_ok=True)
        return sums()

    sums = lambda: [hashlib.sha256((a.dados / name).read_bytes()).hexdigest() if (a.dados / name).exists() else "" for name in MINE]
    left = lambda: sorted(x.name for x in (a.dados / "atualizacao").glob("*"))

    def open_and_click(now=now):
        """Opens the program, waits for it to find the new version and clicks the notice. Returns its process.
        Up to 0.1.6 the notice already updates; since then it opens the window that has the button."""
        start(program)
        check(wait(lambda: f"/repos{REPO}/releases/latest" in "".join(asked), 60), "perguntou qual é a última versão")
        time.sleep(3)
        pid, version = window("aviso")
        check(pid and version.startswith(now), f"a {now} está aberta, e o aviso foi clicado")
        if tuple(map(int, now.split("."))) > (0, 1, 6) or now.startswith("0.0."):   # 0.0.N: this one, built from a branch
            check(window("atualizar")[0] == pid, "e o botão da janela Sobre também")
        return pid

    def language_of_setup():
        """The language the last installation ran in, which the next one and the uninstaller also use."""
        if os.name != "nt":
            return ""
        import winreg
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r"Software\Microsoft\Windows\CurrentVersion\Uninstall\{4B6A687D-227C-40AF-8F10-A85E0ACD6A69}_is1") as key:
            return winreg.QueryValueEx(key, "Inno Setup: Language")[0]

    def test_build():
        """The installer someone tries before the release: over the published version, back to it, and on to the official one."""
        tested, count = number(a.teste), re.search(r"-teste-(\d+)-", a.teste.name)[1]
        mark, helper = f"Versão de teste da {tested}", a.app / f"{a.exe}-auxiliar.exe"

        def helper_says():
            (a.dados / "auxiliar.log").unlink(missing_ok=True)
            check(start(helper, "conferir").wait(60) == 0, "o auxiliar aceita a configuração")
            return (a.dados / "auxiliar.log").read_text("utf-8-sig", "replace")

        def opened():
            check(wait(lambda: "Configuração conferida" in told() and "Desenho aberto" in told(), 60), "abriu, com a configuração aceita")

        def shortcut_opens():
            """Presses Win+Alt+C with no Claude app here: this computer keeps the first claude:// link the program asks Windows to open."""
            import winreg
            opened_link, keep = a.dados.parent / "link-aberto.txt", a.dados.parent / "guarda-link.py"
            opened_link.unlink(missing_ok=True)
            keep.write_text("import sys\nopen(sys.argv[1], 'a').write(sys.argv[2] + '\\n')\n", "utf-8")
            with winreg.CreateKey(winreg.HKEY_CURRENT_USER, r"Software\Classes\claude") as key:
                winreg.SetValueEx(key, "URL Protocol", 0, winreg.REG_SZ, "")
            with winreg.CreateKey(winreg.HKEY_CURRENT_USER, r"Software\Classes\claude\shell\open\command") as key:
                winreg.SetValueEx(key, None, 0, winreg.REG_SZ, f'"{sys.executable}" "{keep}" "{opened_link}" "%1"')
            window("atalho")
            check(wait(lambda: "Auxiliar aberto" in told(), 20), "Win+Alt+C abriu o auxiliar")
            wait(lambda: opened_link.exists() and opened_link.read_text().strip(), 60)
            start("taskkill", "/F", "/IM", helper.name, stdout=subprocess.DEVNULL).wait(30)
            return opened_link.read_text().split("\n")[0] if opened_link.exists() else ""

        print(f"== da {old} para o teste da {tested}, com a {old} como última publicada")
        latest.update(new=a.antiga, version=old)
        setup(a.antiga)
        before = configure()
        setup(a.teste)
        check(sums() == before, "configuração, link e regras iguais")
        asked[:] = []
        start(program)
        opened()
        check(window()[1] == f"{old}.{count}" and mark in told() and "Programa em português" in told(), f"é a {window()[1]}, de teste, em português")
        check(mark in helper_says(), "o auxiliar também é de teste")
        check(wait(lambda: f"a última é a {old}" in told(), 60), f"perguntou, e a última é a {old}")
        window("aviso")
        time.sleep(3)
        check(not any("/download/" in x for x in asked) and "Versao" in (a.dados / "atualizacao.ini").read_text("utf-8-sig")
              and "Avisada" not in (a.dados / "atualizacao.ini").read_text("utf-8-sig"), f"a {old} não foi oferecida")
        if os.name == "nt":
            link = shortcut_opens()
            check(link.startswith("claude://code/new"), f"no teste, Win+Alt+C não abre a Central de sempre: {link}")
        close()

        print(f"== do teste de volta para a {old}")
        setup(a.antiga)
        log.unlink(missing_ok=True)
        start(program)
        opened()
        check(window()[1].startswith(f"{old}.0") or window()[1] == old, f"é a {old}")
        check(sums() == before and "teste da" not in told(), "com a mesma configuração")
        close()

        print(f"== do teste para a {tested} oficial, pelo aviso")
        latest.update(new=a.oficial, version=tested)
        setup(a.teste)
        before, asked[:] = configure(), []
        # What trying it leaves behind: the official one must not take it for the Central
        (a.dados / "link-teste-pt.txt").write_text("https://claude.ai/code/session_soteste", "utf-8")
        start(program)
        check(wait(lambda: f"a última é a {tested}" in told(), 60), f"perguntou, e a última é a {tested}")
        time.sleep(3)
        pid = window("aviso")[0]
        check(mark in window("sobre")[1], "o aviso foi clicado, e a janela Sobre diz que é teste")
        check(window("atualizar")[0] == pid, "o botão de atualizar foi clicado")
        check(wait(lambda: f"Atualização: pronta, {tested}" in told(), 180), "atualizou e abriu de novo")
        again, version = window()
        check(again and again != pid and version in (tested, f"{tested}.0") and sums() == before, f"é a {tested} oficial, com a mesma configuração")
        check("teste da" not in helper_says(), "e o auxiliar é o oficial")
        if os.name == "nt":
            log.unlink(missing_ok=True)
            link = shortcut_opens()
            check(link.rstrip("/") == "claude://claude.ai/code/session_teste", f"na oficial, Win+Alt+C abre a Central de sempre: {link}")
        (a.dados / "link-teste-pt.txt").unlink()
        close()
        # Only a newer one makes the notice that opens About
        latest.update(new=a.nova, version=new)
        (a.dados / "atualizacao.ini").unlink(missing_ok=True)
        log.unlink(missing_ok=True)
        asked[:] = []
        start(program)
        check(wait(lambda: f"a última é a {new}" in told(), 60), f"perguntou, e a última é a {new}")
        time.sleep(3)
        window("aviso")
        about = window("sobre")[1]
        check(f"Versão {tested}|" in about + "|" and mark not in about, f"a janela Sobre diz só {tested}")
        check(mark not in told(), "e o registro também")
        close()

    print(f"== da {now} para a {new}, pelo aviso, com o programa em inglês")
    close()
    setup(a.agora, "/LANG=es")
    before = configure("en")
    pid = open_and_click()
    check(wait(lambda: f"Atualização: pronta, {new}" in told(), 180), "atualizou e abriu de novo")
    again, version = window()
    check(again and again != pid and version.startswith(new), f"o que está aberto é a {new}")
    check(sums() == before and "Programa em inglês" in told(), "a configuração ficou igual, e o programa em inglês")
    check(language_of_setup() in ("", "en"), "o instalador rodou no idioma do programa")
    check(wait(lambda: not left(), 60), "não sobrou nada baixado")
    check([x for x in asked if "/download/" in x] == [f"github.com{REPO}/releases/download/v{new}/{a.nova.name}"], "baixou uma vez, do endereço certo")
    close()

    print(f"== da {old}, já publicada, para a {new}, pelo aviso")
    setup(a.antiga)
    before, asked[:] = configure(), []
    pid = open_and_click(old)
    wait(lambda: f"Atualização: pronta, {new}" in told() or "não deu" in told(), 180)
    if "Não consegui gravar o arquivo" in told():   # up to 0.1.5, reading the news could delete the folder of the download
        print("a primeira tentativa parou, como a 0.1.5 pode fazer; clicando de novo", flush=True)
        window("aviso")
    check(wait(lambda: f"Atualização: pronta, {new}" in told(), 180), "atualizou e abriu de novo")
    again, version = window()
    check(again and again != pid and version.startswith(new) and sums() == before, f"o que está aberto é a {new}, com a mesma configuração")
    check("Programa em português" in told(), "e em português")
    close()

    print("== soma errada")
    wrong_sum = True
    setup(a.agora)
    before, asked[:] = configure(), []
    pid = open_and_click()
    check(wait(lambda: "não é igual ao da página" in told(), 120), "não aceitou o arquivo")
    again, version = window()
    check(again == pid and version.startswith(now) and "instalador aberto" not in told(), "o programa nem fechou, e o instalador não foi aberto")
    check(sums() == before and not [x for x in left() if x.endswith((".exe", ".parte"))], "tudo como estava, sem restos")
    close()
    wrong_sum = False

    print("== o instalador não consegue trocar um arquivo")
    before, asked[:] = configure(), []
    files = lambda: {str(x.relative_to(a.app)): hashlib.sha256(x.read_bytes()).hexdigest() for x in a.app.rglob("*") if x.is_file() and not x.name.startswith("unins")}
    was = files()
    holder = start(a.ahk.resolve(), native(HERE / "janela-do-programa.ahk"), native(program), "prender", native(a.app / f"{a.exe}-auxiliar.exe"))
    pid = open_and_click()
    wait(lambda: f"A instalação da versão {new} não terminou" in told() or f"pronta, {new}" in told(), 240)
    check(holder.poll() is None, "o arquivo ficou preso o tempo todo")
    check(f"A instalação da versão {new} não terminou" in told(), "contou que não terminou, ao abrir de novo")
    again, version = window()
    check(again and again != pid and version.startswith(now), f"a {now} voltou a abrir")
    check(files() == was, "com todos os arquivos dela")
    check(sums() == before, "e a configuração igual")
    close()
    holder.kill()
    holder.wait(30)

    print(f"== da {old}, com os mesmos parâmetros")
    if os.name != "nt":
        start("taskkill", "/F", "/IM", a.ahk.name, stdout=subprocess.DEVNULL).wait(30)
    setup(a.antiga)
    before = configure()
    start(program)
    check(wait(lambda: window()[0], 60) and window()[1].startswith(old), f"a {old} está aberta")
    # Up to 0.1.7, closing while the drawing opens leaves an error message in the way
    check(wait(lambda: "Desenho aberto" in told(), 60), "com o desenho aberto")
    pid, setup_file = window()[0], a.agora
    code = start(setup_file.resolve(), "/SILENT", "/SUPPRESSMSGBOXES", "/NORESTART", "/REABRIR=1").wait(180)
    check(code == 0 and wait(lambda: window()[0] not in (0, pid), 60), "instalou e abriu de novo")
    check(window()[1].startswith(now) and sums() == before, f"é a {now}, com a mesma configuração")
    check("teste da" not in told(), "sem nada da versão de teste ligado")
    close()
    if a.teste:
        test_build()


if __name__ == "__main__":
    main()
