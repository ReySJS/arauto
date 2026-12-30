"""O que os testes com um GitHub de mentira têm em comum: rodar os scripts em paralelo e juntar o resultado."""
import http.server, os, pathlib, shutil, subprocess, tempfile, threading, time

HERE = pathlib.Path(__file__).resolve().parent


def native(path):
    return str(path) if os.name == "nt" else "Z:" + str(path).replace("/", "\\")


def serve(answer):
    """A server on this computer; answer(handler) deals with each question. Returns the port."""
    class Handler(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            answer(self)

        def log_message(self, *a):
            pass

    made = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    made.daemon_threads = True
    threading.Thread(target=made.serve_forever, daemon=True).start()
    return made.server_port


def run(ahk, folder, scripts, parts, seconds):
    """parts: {name: port}. Runs scripts[0] in a copy of the folder, once for each part, all at the same time. Yields (part, what went wrong or "")."""
    work = pathlib.Path(tempfile.mkdtemp(prefix="teste-arauto-"))
    app = work / "programa"
    shutil.copytree(folder, app)
    for name in scripts:
        shutil.copy(HERE / name, app)
    running = []
    for part, port in parts.items():
        out = open(work / f"{part}.txt", "w+b")
        command = [str(ahk.resolve()), "/ErrorStdOut=UTF-8", native(app / scripts[0]), str(port), part]
        if os.name != "nt":
            command.insert(0, os.environ.get("WINE64", "wine"))
        running.append((part, out, subprocess.Popen(command, stdout=out, stderr=subprocess.STDOUT)))
    end = time.time() + seconds
    for part, out, process in running:
        try:
            code = process.wait(max(1, end - time.time()))
        except subprocess.TimeoutExpired:
            process.kill()
            code = "não terminou"
        out.seek(0)
        text = out.read().decode("utf-8", "replace")
        print(f"== {part}\n{text}", flush=True)
        yield part, f"{part}: código {code}" if code or "FALHOU" in text or "ok:" not in text else ""
        out.close()
    shutil.rmtree(work, ignore_errors=True)
