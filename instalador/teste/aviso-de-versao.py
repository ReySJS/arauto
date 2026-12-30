#!/usr/bin/env python3
"""Testa o aviso de versão nova com um GitHub de mentira neste computador.

  python aviso-de-versao.py --ahk AutoHotkey64.exe --pasta <pasta portátil montada>

Roda o aviso-de-versao.ahk numa cópia da pasta, todas as partes ao mesmo tempo. Confere também o que chegou ao servidor: quais perguntas, e que elas não levam nada da pessoa.
Fora do Windows, a variável WINE64 diz qual Wine usar.
"""
import argparse, http.server, json, os, pathlib, shutil, subprocess, sys, tempfile, threading, time

HERE = pathlib.Path(__file__).resolve().parent
# What each part must ask, no more: a missing or an extra question fails the test
ASKED = {"Numeros": [], "Botao": ["igual", "antiga", "404", "403", "500", "lixo", "vazia", "rascunho", "previa", "estranha", "engano", "corta", "nova"],
         "Sozinha": ["nova", "nova", "maisnova", "404-sozinha", "corta", "maisnova"], "Desligada": ["igual", "nova"], "Lenta": ["lenta"]}
HEADERS = {"connection", "accept", "user-agent", "host"}


def release(tag, **more):
    return {"html_url": "https://exemplo.invalid/outra-pagina", "tag_name": tag, "draft": False, "prerelease": False, "body": "Notas", **more}


ANSWERS = {"nova": release("v0.1.10"), "maisnova": release("v0.2.0"), "igual": release("v0.1.9"), "antiga": release("v0.1.8"),
           "rascunho": release("v0.3.0", draft=True), "previa": release("v0.3.0", prerelease=True), "estranha": release("v0.3.0 & calc.exe"), "vazia": {},
           # the notes try to pass for another version
           "engano": {"body": '"tag_name": "v9.9.9", "draft": false', **release("v0.1.9", name='"tag_name":"v9.9.9"')}}


def server(seen):
    class Handler(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            name = self.path[1:]
            seen.append((name, dict(self.headers)))
            if name == "lenta":
                time.sleep(15)
            if name in ("lenta", "corta"):
                self.close_connection = True
                return
            body = b"<html>entre na rede</html>" if name == "lixo" else json.dumps(ANSWERS.get(name, release("v0.9.0"))).encode()
            self.send_response(int(name[:3]) if name[:3].isdigit() else 200)
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def log_message(self, *a):
            pass

    made = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    made.daemon_threads = True
    threading.Thread(target=made.serve_forever, daemon=True).start()
    return made.server_port


def native(path):
    return str(path) if os.name == "nt" else "Z:" + str(path).replace("/", "\\")


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--ahk", required=True, type=pathlib.Path)
    p.add_argument("--pasta", required=True, type=pathlib.Path)
    a = p.parse_args()
    work = pathlib.Path(tempfile.mkdtemp(prefix="aviso-de-versao-"))
    app = work / "programa"
    shutil.copytree(a.pasta, app)
    for name in ("comum.ahk", "aviso-de-versao.ahk"):
        shutil.copy(HERE / name, app)
    running = []
    for part in ASKED:
        seen, out = [], open(work / f"{part}.txt", "w+b")
        command = [str(a.ahk.resolve()), "/ErrorStdOut=UTF-8", native(app / "aviso-de-versao.ahk"), str(server(seen)), part]
        if os.name != "nt":
            command.insert(0, os.environ.get("WINE64", "wine"))
        running.append((part, seen, out, subprocess.Popen(command, stdout=out, stderr=subprocess.STDOUT)))
    bad, end = [], time.time() + 90
    for part, seen, out, process in running:
        try:
            code = process.wait(max(1, end - time.time()))
        except subprocess.TimeoutExpired:
            process.kill()
            code = "não terminou"
        out.seek(0)
        text = out.read().decode("utf-8", "replace")
        print(f"== {part}\n{text}", flush=True)
        if code or "FALHOU" in text or "ok:" not in text:
            bad.append(f"{part}: código {code}")
        asked = [name for i, (name, _) in enumerate(seen) if name != "corta" or not i or seen[i - 1][0] != name]   # Windows may insist by itself
        if asked != ASKED[part]:
            bad.append(f"{part}: perguntou {asked}, esperava {ASKED[part]}")
        bad += [f"{part}: a pergunta levou {headers}" for _, headers in seen
                if {h.lower() for h in headers} - HEADERS or headers.get("User-Agent") != "Arauto"]
        out.close()
    shutil.rmtree(work, ignore_errors=True)
    if bad:
        sys.exit("\n".join(bad))
    print("ok: as perguntas foram só as esperadas, sem nada da pessoa")


if __name__ == "__main__":
    main()
