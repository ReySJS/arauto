#!/usr/bin/env python3
"""Testa o aviso de versão nova com um GitHub de mentira neste computador.

  python aviso-de-versao.py --ahk AutoHotkey64.exe --pasta <pasta portátil montada>

Roda o aviso-de-versao.ahk numa cópia da pasta, todas as partes ao mesmo tempo. Confere também o que chegou ao servidor: quais perguntas, e que elas não levam nada da pessoa.
Fora do Windows, a variável WINE64 diz qual Wine usar.
"""
import argparse, json, pathlib, sys, time
from comum import run, serve

# What each part must ask, no more: a missing or an extra question fails the test
ASKED = {"Numeros": [], "Botao": ["igual", "antiga", "404", "403", "500", "lixo", "vazia", "rascunho", "previa", "estranha", "engano", "corta", "nova", "404"],
         "Sozinha": ["nova", "nova", "maisnova", "404-sozinha", "corta", "maisnova"], "Desligada": ["igual", "nova", "maisnova"], "Lenta": ["lenta"]}
HEADERS = {"connection", "accept", "user-agent", "host"}


def release(tag, **more):
    return {"html_url": "https://exemplo.invalid/outra-pagina", "tag_name": tag, "draft": False, "prerelease": False, "body": "Notas", **more}


ANSWERS = {"nova": release("v0.1.10"), "maisnova": release("v0.2.0"), "igual": release("v0.1.9"), "antiga": release("v0.1.8"),
           "rascunho": release("v0.3.0", draft=True), "previa": release("v0.3.0", prerelease=True), "estranha": release("v0.3.0 & calc.exe"), "vazia": {},
           # the notes try to pass for another version
           "engano": {"body": '"tag_name": "v9.9.9", "draft": false', **release("v0.1.9", name='"tag_name":"v9.9.9"')}}


def answers(seen):
    def answer(h):
        name = h.path[1:]
        seen.append((name, dict(h.headers)))
        if name == "lenta":
            time.sleep(15)
        if name in ("lenta", "corta"):
            h.close_connection = True
            return
        body = b"<html>entre na rede</html>" if name == "lixo" else json.dumps(ANSWERS.get(name, release("v0.9.0"))).encode()
        h.send_response(int(name[:3]) if name[:3].isdigit() else 200)
        h.send_header("Content-Length", str(len(body)))
        h.end_headers()
        h.wfile.write(body)
    return answer


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--ahk", required=True, type=pathlib.Path)
    p.add_argument("--pasta", required=True, type=pathlib.Path)
    a = p.parse_args()
    log = {part: [] for part in ASKED}
    ports = {part: serve(answers(seen)) for part, seen in log.items()}
    bad = []
    for part, wrong in run(a.ahk, a.pasta, ["aviso-de-versao.ahk", "comum.ahk", "baixador.ahk"], ports, 90):
        seen = log[part]
        if wrong:
            bad.append(wrong)
        asked = [name for i, (name, _) in enumerate(seen) if name != "corta" or not i or seen[i - 1][0] != name]   # Windows may insist by itself
        if asked != ASKED[part]:
            bad.append(f"{part}: perguntou {asked}, esperava {ASKED[part]}")
        bad += [f"{part}: a pergunta levou {headers}" for _, headers in seen
                if {h.lower() for h in headers} - HEADERS or headers.get("User-Agent") != "Arauto"]
    if bad:
        sys.exit("\n".join(bad))
    print("ok: as perguntas foram só as esperadas, sem nada da pessoa")


if __name__ == "__main__":
    main()
