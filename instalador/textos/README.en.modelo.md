<!-- Gerado de instalador/textos/README.en.modelo.md por instalador/gerar.py --textos. Edite o modelo, não este arquivo. -->
# {NOME}

[Português](README.md) · **English** · [Español](README.es.md)

**One Claude Code session that looks after all the others, and that you talk to out loud.** {NOME} creates that session, your Central, in the Claude app for Windows, and brings it up with a keyboard shortcut.

> [!IMPORTANT]
> **{NOME} is only available in Portuguese for now.** Its windows, menus and messages are in Portuguese, and it can only create the Central by itself when the Claude app is also set to Portuguese. With the app in another language, it shows you how to create the Central by hand. See [Install](#install).

![Demo with a simulated app, sessions and conversation, in Portuguese: the Central says how three sessions are doing, passes on a question from one of them and waits for a yes before publishing](docs/central.png)

*A simulated demo, in Portuguese. You ask, "How are the sessions doing?" The Central answers: one is working, one has finished and one is waiting for a decision from you. It reads you the question, delivers your answer and asks before publishing.*

**[Download the installer](../../releases/latest)** · 64-bit Windows 10 or 11 · Claude app in Portuguese · free, MIT license

A community project. It is not official and has no affiliation with Anthropic.

## What the Central does

You talk to a single session, and it looks after the rest:

- **Progress:** it tells you how each session is doing and what it needs from you.
- **Messages:** it sends messages to the sessions and brings back the reply.
- **New sessions:** it suggests a title and a request and, once you say yes, opens the session, already told to let the Central know when it finishes or needs a decision.
- **Questions:** it brings you the other sessions' questions one at a time and takes your answer back.
- **Your yes:** it asks for confirmation before publishing, deleting or archiving anything.

All of this comes from the instructions {NOME} writes for the Central. They guide a Claude session; they don't lock anything. It can get things wrong, and Claude Code's own permissions are still what protects you.

## The shortcut and the hologram

**Win+Alt+C** brings the Central to the front, or creates it if it doesn't exist yet. On the taskbar, or anywhere you like on the screen, a sphere of particles follows the conversation: idle, listening, thinking and speaking. While the Central is opening, the sphere spins fast and the text beside it says which step it is on.

![The hologram floating on the screen and on the taskbar, going through opening, listening, thinking, speaking and idle, with the labels in Portuguese](docs/animacao.gif)

## Make it yours

You choose what the Central calls you, the language it replies in, the way it talks and any extra rules. The hologram can sit on the right or left side of the taskbar, in one of the four corners, or floating wherever you want. It comes with no background and no border, and you decide what shows: the text, the sound of the voice, the background, the border and how see-through the sphere is. There are eight colors, for the windows and the hologram, together or separately, and three window backgrounds: white, cream and graphite. Changes show up right away, in Configurar (Settings), on the Visual tab.

![The five states, floating on the screen and on a dark and a light taskbar: idle, listening, thinking, speaking and opening, with the labels in Portuguese](docs/estados.png)

*From left to right: Repouso (idle), Ouvindo (listening), Pensando (thinking), Falando (speaking) and Abrindo (opening).*

![The eight colors, with their names in Portuguese: light green, orange, yellow, amber, coral, turquoise, violet and blue](docs/cores.png)

*Top row: light green, orange, yellow and amber. Bottom row: coral, turquoise, violet and blue.*

## Install

**Before you start:** the installer and the program are in Portuguese, and automatic creation of the Central needs the Claude app in Portuguese. With the app in another language, {NOME} tells you so and shows how to create the Central in the app; from then on, Win+Alt+C finds it in any language. The Central itself can talk to you in English: that is one of the questions in step 2.

1. On the [releases page](../../releases/latest), download the file ending in `-instalador.exe` and open it. It isn't digitally signed yet, so Windows may show a warning.
2. Answer the questions: your name, the language and the way of talking. Only the name is required. For English, choose **inglês** under **Em que idioma ela deve responder?** (What language should it reply in?).
3. Press **Win+Alt+C** and start talking. The first time, the Central is created: don't touch the mouse or keyboard until the notice appears. This automatic creation is still new: if it stops, the notice shows how to finish in the app itself.

<img src="docs/configurar.png" width="900" alt="The two tabs of the settings window, in Portuguese. Central: name, form of address, language, way of talking, extra rules and environment. Visual: location, position, background, size and colors of the hologram and the windows">

*The settings window, in Portuguese, with sample data. On the left, the Central tab: your name, what to call you, the language, the way of talking, extra rules and the cloud environment. On the right, the Visual tab: where the hologram sits, what it shows, its background, size and colors. The picture was made outside Windows, so the font and borders look slightly different.*

You need 64-bit Windows 10 or 11 and the Claude app installed, with your account and Claude Code on the web. The program tells you when there is a new version and, with one click on "Atualizar agora" (Update now), downloads it, checks it, installs it over the old one and opens again; your settings stay. You can also install over the old version by hand. The `AutoHotkey-…-codigo-fonte.zip` file on that page is the source code of AutoHotkey, which is included in the program and whose license requires it; you don't need it. What changed in each version is in the [CHANGELOG](CHANGELOG.md), in Portuguese.

## Using it

Right-click the hologram, or the icon near the clock, to open the menu: open the Central, settings (Configurar), show the hologram (Mostrar o holograma) and **Sobre…** (About), with the version, updates and diagnostics. A left click goes through the hologram to whatever is behind it. To put the hologram wherever you want, choose **Fora da barra de tarefas** (Off the taskbar) and **Livre** (Free) in Configurar, on the Visual tab; from then on, just drag it whenever you like. On the taskbar, it uses an empty space on the side you chose, or on the other one; if there is no room on either, it goes back to its previous position and tells you. Two options are off by default: **Ligar a voz ao abrir a Central** (turn on voice when opening the Central), which only clicks if there is no call in progress, and **Iniciar com o Windows** (start with Windows).

In Configurar, **Regras extras** (Extra rules) takes anything else your Central should know or follow, one rule per line. Changing your answers applies to the next Central you create; the existing one keeps the instructions it was given.

The Central is created in the cloud environment the Claude app already uses. To choose another one, select **Outro, que eu digo pelo nome** (Another one, which I'll name) in Configurar and type its name, or its code as well, which starts with `env_`. The name must match the one in the app's "Ambientes" (Environments) list. Before creating anything, the program checks on the screen that the environment is a cloud one; when the screen doesn't show it, it asks you once; without your confirmation, it creates nothing.

## Privacy

Your settings stay on your computer only, in `%LOCALAPPDATA%\{PASTA}`, and never in this repository. When the Central is created, your answers go into the instructions that the Claude app sends to it. Updating and reinstalling don't delete your settings; uninstalling asks first. The program reads Windows' volume meters, without opening the microphone or recording audio.

The only thing it does on the internet without being asked is check with GitHub what the latest version is: once a day, when it opens or while it is open, and only after it has been set up. If there is no reply, it tries again later, silently. The request is the same for everyone and doesn't include your name, your settings or the version you use. As with any internet access, GitHub sees your IP address. When there is a new version, it tells you once and shows it in the menu, as a dot on the hologram and on the icon, and in "Sobre…", along with what changed, which is read from this repository when you open that window; the installer is only downloaded if you click "Atualizar agora". Before installing, it checks that the file has the size and SHA-256 hash GitHub reports. That ensures the file from the release page arrived intact, but it doesn't replace a digital signature, which the program doesn't have yet. To turn the notice off, clear **Avisar quando houver versão nova** (Tell me when there is a new version) in "Sobre…"; after that, it only checks when you click "Procurar atualização agora" (Check for updates now).

The hologram shows up in screenshots, recordings and shared screens. It disappears from them only for an instant, when the program itself needs to read the screen, so that it doesn't cover a button. To hide it, clear **Mostrar o holograma** (Show the hologram) in the menu.

## Troubleshooting

- **It stopped halfway:** the notice says how to finish in the app itself. "Copiar diagnóstico" (Copy diagnostics), in the notice and in "Sobre…", gathers what helps to understand the problem, without your name, your rules, the environment, links or session titles.
- **The Claude app is in another language:** for now, the program only knows the buttons in Portuguese. It tells you and shows how to create the Central in the app; after that, Win+Alt+C finds it in any language.
- **The hologram doesn't react to the conversation:** see "Medidores de som" (Sound meters) in "Sobre…".
- **Windows blocked it:** the program isn't digitally signed yet. Don't turn your protection off.

## Contributing

Found a problem or have an idea? Open an [issue](../../issues), in English if you prefer. To send a change, see the [contributing guide](CONTRIBUTING.md#in-english), which has a summary in English.

## Under the hood

There are two processes. The main one (`app/principal.ahk`) has the icon, the hologram, the settings, the keyboard shortcut, the new version notice (`app/atualizacao.ahk`) and the update (`app/atualizar.ahk`). The helper (`app/auxiliar.ahk`) opens only to operate the Claude app, or to download a new version (`app/baixar.ahk`), and closes right after: if it fails, the main one keeps going. The app's buttons are found and pressed by name, through UI Automation (`app/acessibilidade.ahk`). When one can't be found that way, the program falls back to its image, its color or text recognition (`app/botoes.ahk`, which also handles the send button). Menus and pickers are opened and read by `app/lista.ahk`, which checks what changed on the screen before each action. The table of button names by language is at the top of `acessibilidade.ahk`; today it only has Portuguese, checked in the app. To help with another language, use "Copiar diagnóstico": it includes the names of the buttons, without session titles. Whatever hasn't been checked in the real app yet is marked in the code with `A-CONFIRMAR-NO-APP`.

The product name lives only in `produto.ini`. To change it, edit that file and run `python instalador/gerar.py --textos`.

`instalador/gerar.py` builds the packages: the installer and two zips for people working on the code, which are only on the run's page in Actions. The workflow in `.github/workflows/` does this on Windows, tests the installation, the new version notice and the update, including the ones that go wrong, and, when it receives a tag such as `v1.2.3`, publishes the release with the installer and AutoHotkey's source code. The release description is just that version's section in `CHANGELOG.md`, which is required; if the file changes on `main`, the pages already published are corrected.

### Ideas for later

None of this exists yet. Waking it up by voice would be a third process, separate and off by default, because it would need to keep the microphone open; on hearing the agreed word, it would ask the main process for the same `OpenCentral()`, with the option of turning voice on.

## License

[MIT](LICENSE). Third-party components have their own licenses: see `instalador/textos/LICENCAS.txt`.
