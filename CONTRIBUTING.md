# Contributing

*Issues e pull requests em português também são bem-vindos.*

This is a community project. It is not official and has no affiliation with Anthropic. All help is welcome, whether or not you write code. The program is only in Portuguese for now.

## Report a problem or suggest something

Open an [issue](../../issues), in English, Portuguese or Spanish. Check first whether there is already one like it.

- **Problem:** say what you did, what you expected and what happened. Paste the text from "Copiar diagnóstico" (Copy diagnostics), in the "Sobre…" (About) window. It leaves out your name, your rules, the environment, links and session titles.
- **Suggestion:** describe what you want to solve, not just the solution.

Issues are public. Read what you are about to paste, and cover any personal data in screenshots.

## Send a change

Every change goes in through a pull request.

1. For anything big, open an issue first so we can agree on the approach.
2. Fork the repository and, in your fork, create a branch from `main` with a name that says what it is about.
3. Make the change, then build and test it on Windows, as described below.
4. Push the branch to your fork and open a pull request to `main` in this repository. Say what changed and how you tested it.
5. On the pull request, GitHub builds the program and runs the tests on Windows. On your first contribution, this may wait for the project owner's approval.

Only the project owner merges pull requests and publishes versions. Don't create tags or change the version number.

## Build and test on Windows

You need 64-bit Windows 10 or 11, 64-bit [AutoHotkey v2](https://www.autohotkey.com/) and Python 3. To test the Central, you also need the Claude app in Portuguese.

- **Run without building:** close the installed program and open `app/principal.ahk` with AutoHotkey. It uses the same settings as the installed program, in `%LOCALAPPDATA%\Arauto`, so make a copy of that folder first.
- **Build the portable zip:** run `python instalador/gerar.py --versao 0.0.1`. The result goes to `saida/0.0.1`. The top of `gerar.py` explains, in Portuguese, how to build the `.exe` files and the installer too; the pull request already does that for you.
- **Check the texts:** run `python instalador/gerar.py --conferir`.
- **Test by hand:** open and close the program, use the shortcut, the menu and "Configurar" (Settings), and go through whatever you changed. The automated tests are in `instalador/teste` and run on the pull request.

## Change the READMEs

The README exists in Portuguese, English and Spanish. **A change in one needs the same change in the other two**, in the same pull request. If you don't write one of the languages, say so in the pull request.

All three are generated. Edit the templates in `instalador/textos`, then run `python instalador/gerar.py --textos`:

| Page | Template |
|---|---|
| `README.md` | `README.modelo.md` |
| `README.en.md` | `README.en.modelo.md` |
| `README.es.md` | `README.es.modelo.md` |

## Please keep in mind

- No personal data, passwords or session names in code, texts or images.
- The project is not official: use "Claude" only to describe what the program works with, without suggesting any affiliation with Anthropic.
- Don't promise anything in the texts that the program doesn't do yet.
- By contributing, you agree that your change is covered by the project's [MIT license](LICENSE).
