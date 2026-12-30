"""Temporário: o teste do clique curto como era, com registro do que chegou. Argumento: a pasta."""
import subprocess, sys, pathlib
OLD = "5c0d124"
full = subprocess.run(["git", "rev-parse", OLD], capture_output=True, text=True).stdout.strip()
folder = pathlib.Path(sys.argv[1])
def show(path):
    return subprocess.run(["git", "show", f"{full}:{path}"], capture_output=True, check=True).stdout.decode("utf-8-sig")
names = subprocess.run(["git", "ls-tree", "--name-only", f"{full}:app"], capture_output=True, text=True, check=True).stdout.split()
for name in names:
    if name.endswith((".ahk", ".html")):
        (folder / name).write_text(show("app/" + name), "utf-8-sig" if name.endswith(".ahk") else "utf-8", newline="")
code = (folder / "holograma.ahk").read_text("utf-8-sig")
code = code.replace('        SendEvent("{Click}")', '        Log("reenvio"), SendEvent("{Click}"), Log("reenviado")')
code = code.replace("    if moved\n        DropCapsule()", '    Log("fim do arrasto: moveu " moved " guiado " guided)\n    if moved\n        DropCapsule()')
(folder / "holograma.ahk").write_text(code, "utf-8-sig", newline="")
test = show("instalador/teste/holograma-e-menu.ahk")
def swap(a, b):
    global test
    assert test.count(a) == 1, a
    test = test.replace(a, b)
swap("WinMoveTop(Win), back := behind.Hwnd", "WinMoveTop(Win), back := behind.Hwnd, Receive(behind)")
swap('Expect("na livre, o clique curto atravessa"', 'Tell("1"), Expect("na livre, o clique curto atravessa"')
swap('Expect("e outro logo depois também"', 'Tell("2"), Expect("e outro logo depois também"')
swap("    CheckMenu()\n", "")
common = (pathlib.Path(__file__).parent / "programa-aberto.ahk").read_text("utf-8-sig")
start = common.index("; O que a janela recebe"); end = common.index("; O ponto mais escuro")
test += "\nglobal Received := []\n" + common[start:end] + '''
Tell(which) {
    s := Spot(), Sleep(1000)
    Note("antigo, clique " which ": chegou [" ReceivedText() "], Clicks " Clicks ", sob o ponto " WindowAt(s.cx, s.cy) ", na frente " WinExist("A"))
}
'''
test = test.replace("global Bad := 0, Clicks := 0", "global Bad := 0, Clicks := 0, Received := []").replace("\nglobal Received := []\n", "\n")
(folder / "holograma-e-menu.ahk").write_text(test, "utf-8-sig", newline="")
