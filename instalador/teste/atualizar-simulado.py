#!/usr/bin/env python3
"""Testa o "Atualizar agora" e o que mudou, com um GitHub e um instalador de mentira neste computador.

  python atualizar-simulado.py --ahk AutoHotkey64.exe --pasta <pasta portátil montada> --falso where.exe

--falso: um programa qualquer que termina logo e com erro, no lugar do instalador.
Fora do Windows, a variável WINE64 diz qual Wine usar.
"""
import argparse, hashlib, json, pathlib, sys, time
from comum import run, serve

NAME = "Arauto-0.1.6-instalador.exe"
CHANGES = """# Mudanças

## 0.1.6 - 2026-12-31
- Ponto da 0.1.6.
- Outro ponto.

## 0.1.5
- Ponto da 0.1.5.

## 0.1.4 - 2026-12-30
- Ponto velho.
"""
PARTS = ["Textos", "Novidades", "SemNovidades", "NaoSalvo", "Ocupada", "Trava", "Retomar", "Cancelar", "Montando", "SomaErrada", "Cortado", "Queda", "Grande", "Recusado", "SemSoma", "OutroArquivo", "Rascunho",
         "SemDetalhes", "SemDisco", "InstaladorFalha", "Devagar", "NaoAbre"]


def answers(part, fake, asked):
    big = bytes(range(256)) * 8192     # 2 MB
    file = fake if part in ("Ocupada", "InstaladorFalha", "Devagar") else big
    digest = "sha256:" + hashlib.sha256(file if part not in ("SomaErrada", "NaoSalvo", "SemNovidades") else b"outro").hexdigest()

    def answer(h):
        asked.append((h.path, dict(h.headers)))

        def send(body, status=200, size=None, slow=False, late=0):
            h.send_response(status)
            h.send_header("Content-Length", str(len(body) if size is None else size))
            h.end_headers()
            if late:     # the start of the answer comes well before the rest
                h.wfile.write(body[:20])
                h.wfile.flush()
                time.sleep(late)
                body = body[20:]
            for at in range(0, len(body), 20000 if slow else 1 << 20):
                h.wfile.write(body[at:at + (20000 if slow else 1 << 20)])
                if slow:
                    time.sleep(0.2)
            if size is not None:
                h.close_connection = True

        try:
            if h.path == "/detalhes/v0.1.6":
                asset = {"name": NAME, "size": len(file), "digest": None if part == "SemSoma" else digest, "browser_download_url": "https://exemplo.invalid/outro.exe"}
                if part == "OutroArquivo":
                    asset["name"] = "Outro-0.1.6-instalador.exe"
                release = {"tag_name": "v0.1.6", "draft": part == "Rascunho", "prerelease": False, "body": CHANGES + '"digest": "sha256:0"', "assets": [asset]}
                send(json.dumps(release, indent=1).encode(), 404 if part == "SemDetalhes" else 200, late=2 if part == "Devagar" else 0)
            elif h.path == "/instalador/v0.1.6/" + NAME:
                if part == "Cortado":
                    send(file[:-1000])
                elif part == "Queda":
                    send(file[:len(file) // 2], size=len(file))
                elif part == "Grande":
                    send(file + b"x")
                elif part == "Recusado":
                    send(b"nada", 404)
                else:
                    send(file, slow=part == "Cancelar")
            elif h.path == "/texto/v0.1.6/CHANGELOG.md" and part != "SemNovidades":
                send(CHANGES.encode())
            else:
                send(b"nada", 404)
        except OSError:
            pass
    return answer


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    for name in ("ahk", "pasta", "falso"):
        p.add_argument("--" + name, required=True, type=pathlib.Path)
    p.add_argument("--partes", nargs="*", default=PARTS)
    a = p.parse_args()
    fake, asked = a.falso.read_bytes(), {part: [] for part in a.partes}
    ports = {part: serve(answers(part, fake, asked[part])) for part in a.partes}
    bad = [wrong for _, wrong in run(a.ahk, a.pasta, ["atualizar-simulado.ahk", "comum.ahk", "baixador.ahk"], ports, 150) if wrong]
    for part, seen in asked.items():
        installers = sum("/instalador/" in path for path, _ in seen)
        if part in ("SemSoma", "OutroArquivo", "Rascunho", "SemDetalhes", "Textos", "Novidades", "Trava", "Retomar") and installers:
            bad.append(f"{part}: baixou o instalador sem poder")
        bad += [f"{part}: a pergunta de {path} levou {headers}" for path, headers in seen
                if {k.lower() for k in headers} - {"connection", "accept", "user-agent", "host"} or headers.get("User-Agent") != "Arauto"]
    if bad:
        sys.exit("\n".join(bad))
    print("ok: a atualização falha sem estragar nada, e as perguntas não levam nada da pessoa")


if __name__ == "__main__":
    main()
