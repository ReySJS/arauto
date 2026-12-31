# Como contribuir

[Summary in English](#in-english)

Projeto da comunidade, não oficial e sem vínculo com a Anthropic. Toda ajuda é bem-vinda, inclusive a de quem não programa.

## Relatar um problema ou sugerir algo

Abra uma [issue](../../issues), em português, inglês ou espanhol. Antes, veja se já existe uma igual.

- **Problema:** diga o que você fez, o que esperava e o que aconteceu. Cole o texto de "Copiar diagnóstico", que fica em "Sobre…". Ele sai sem o seu nome, as suas regras, o ambiente, links ou títulos de sessões.
- **Sugestão:** conte o que você quer resolver, não só a solução.

As issues são públicas. Leia o que vai colar e cubra dados pessoais nas imagens.

## Enviar uma mudança

1. Para algo grande, abra uma issue antes, para combinar o caminho.
2. Faça um fork do repositório e, nele, crie uma branch a partir da `main`, com um nome que diga o assunto.
3. Mude, monte e teste no Windows, como está abaixo.
4. Envie a branch ao seu fork e abra o pull request para a `main` deste repositório. Diga o que mudou e como você testou.
5. No pull request, o GitHub monta o programa e roda os testes no Windows. Na sua primeira contribuição, isso pode esperar a liberação do dono do projeto.

Só o dono do projeto junta os pull requests e publica versões. Não crie tags nem mude o número da versão.

## Montar e testar no Windows

Você precisa do Windows 10 ou 11 de 64 bits, do [AutoHotkey v2](https://www.autohotkey.com/) de 64 bits e do Python 3. Para testar a Central, também do app do Claude em português.

- **Abrir sem montar:** feche o programa instalado e abra `app/principal.ahk` com o AutoHotkey. Ele usa a mesma configuração do programa instalado, em `%LOCALAPPDATA%\Arauto`. Guarde uma cópia dessa pasta antes.
- **Montar o zip portátil:** `python instalador/gerar.py --versao 0.0.1`. O resultado sai em `saida/0.0.1`. O começo do `gerar.py` explica como montar também os `.exe` e o instalador; o pull request já faz isso por você.
- **Conferir os textos:** `python instalador/gerar.py --conferir`.
- **Testar à mão:** abra e feche o programa, use o atalho, o menu e "Configurar", e passe pelo que você mudou. Os testes automáticos ficam em `instalador/teste` e rodam no pull request.

## Mudar os READMEs

O README existe em português, inglês e espanhol. **Mudança em um pede a mesma mudança nos outros dois**, no mesmo pull request. Se você não escreve em um dos idiomas, diga no pull request.

Os três são gerados. Edite os modelos, em `instalador/textos`, e depois rode `python instalador/gerar.py --textos`:

| Página | Modelo |
|---|---|
| `README.md` | `README.modelo.md` |
| `README.en.md` | `README.en.modelo.md` |
| `README.es.md` | `README.es.modelo.md` |

## Cuidados

- Nenhum dado pessoal, senha ou nome de sessão no código, nos textos ou nas imagens.
- O projeto não é oficial: use "Claude" só para descrever com o que o programa funciona, sem dar a entender que há vínculo com a Anthropic.
- Não prometa nos textos o que o programa ainda não faz.
- Ao contribuir, você aceita que a sua mudança siga a [licença MIT](LICENSE) do projeto.

## In English

This is a community project. It is not official and has no affiliation with Anthropic. The program is only in Portuguese for now, but issues and pull requests in English are welcome.

- **Report a problem or suggest something:** open an [issue](../../issues). For problems, say what you did, what you expected and what happened, and paste the text from "Copiar diagnóstico" (Copy diagnostics), in "Sobre…" (About). It leaves out your name, rules, environment, links and session titles. Issues are public, so check what you paste.
- **Send a change:** fork the repository, create a branch from `main`, make the change, test it on Windows and open a pull request to `main` saying what changed and how you tested it. For anything big, open an issue first. GitHub then builds the program and runs the tests; on your first contribution, this may wait for the owner's approval.
- **Build and test on Windows:** you need 64-bit Windows 10 or 11, 64-bit [AutoHotkey v2](https://www.autohotkey.com/) and Python 3, plus the Claude app in Portuguese to test the Central. Close the installed program and open `app/principal.ahk` with AutoHotkey; it uses the same settings folder, `%LOCALAPPDATA%\Arauto`, so back it up first. `python instalador/gerar.py --versao 0.0.1` builds the portable zip in `saida/0.0.1`.
- **READMEs:** a change in one needs the same change in the other two. Edit the templates in `instalador/textos` and run `python instalador/gerar.py --textos`.
- **Merging and releases:** only the project owner merges pull requests and publishes versions.
- Don't include personal data, and don't promise anything the program doesn't do yet. Contributions are under the project's [MIT license](LICENSE).
