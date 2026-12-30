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
            if os.name == "nt":
                try:
                    stuck(process.pid)
                except Exception as e:
                    print("sonda:", e)
            process.kill()
            code = "não terminou"
        out.seek(0)
        text = out.read().decode("utf-8", "replace")
        print(f"== {part}\n{text}", flush=True)
        yield part, f"{part}: código {code}" if code or "FALHOU" in text or "ok:" not in text else ""
        out.close()
    shutil.rmtree(work, ignore_errors=True)


def stuck(pid):
    import ctypes, glob, ctypes.wintypes as w
    u = ctypes.WinDLL("user32")
    print(f"SONDA {pid}", flush=True)
    found = []
    kind = ctypes.WINFUNCTYPE(w.BOOL, w.HWND, w.LPARAM)

    def each(h, _):
        owner = w.DWORD()
        u.GetWindowThreadProcessId(w.HWND(h), ctypes.byref(owner))
        if owner.value == pid:
            name, title = ctypes.create_unicode_buffer(200), ctypes.create_unicode_buffer(200)
            u.GetClassNameW(w.HWND(h), name, 200)
            u.InternalGetWindowText(w.HWND(h), title, 200)
            found.append((h, name.value, title.value, bool(u.IsWindowVisible(w.HWND(h)))))
        return True
    u.EnumWindows(kind(each), 0)
    print("janelas", found, "frente", u.GetForegroundWindow(), flush=True)
    class Gti(ctypes.Structure):
        _fields_ = [("size", w.DWORD), ("flags", w.DWORD)] + [(n, w.HWND) for n in ("active", "focus", "capture", "menu", "move", "caret")] + [("rc", w.RECT)]
    if found:
        info = Gti(size=ctypes.sizeof(Gti))
        u.GetGUIThreadInfo(u.GetWindowThreadProcessId(w.HWND(found[0][0]), None), ctypes.byref(info))
        spot = w.POINT()
        u.GetCursorPos(ctypes.byref(spot))
        print("estado", info.flags, [getattr(info, n) for n in ("active", "focus", "capture", "menu", "move", "caret")], "botao", u.GetAsyncKeyState(1), "mouse", spot.x, spot.y, flush=True)
    c = glob.glob(r"C:\Program Files*\Windows Kits\10\Debuggers\x64\cdb.exe")[0]
    look = ";".join(f"s -d @rsp L?0x1800 0x{h:x}" for h, *_ in found)
    r = subprocess.run([c, "-pv", "-p", str(pid), "-c", "~0s;.echo PILHA;" + look + ";k 14;qd"], capture_output=True, text=True, errors="replace", timeout=120)
    print(r.stdout[r.stdout.rfind("PILHA"):][:7000], flush=True)
    u.SendMessageTimeoutW.argtypes = [w.HWND, w.UINT, w.WPARAM, ctypes.c_void_p, w.UINT, w.UINT, ctypes.c_void_p]
    u.FindWindowExW.restype = w.HWND
    for h, name, title, _ in found:
        if name == "AutoHotkey":
            answer = ctypes.c_size_t()
            print("linhas", u.SendMessageTimeoutW(h, 0x111, 65406, None, 2, 5000, ctypes.byref(answer)))
            edit = u.FindWindowExW(w.HWND(h), None, "Edit", None)
            text = ctypes.create_unicode_buffer(60000)
            u.SendMessageTimeoutW(edit, 0x0D, 60000, ctypes.addressof(text), 2, 5000, ctypes.byref(answer))
            print(text.value[-5000:], flush=True)
