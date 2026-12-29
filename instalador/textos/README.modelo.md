<!-- Gerado de instalador/textos/README.modelo.md por instalador/gerar.py --textos. Edite o modelo, não este arquivo. -->
# {NOME}

Atalho e holograma para conversar por voz com o app do Claude no Windows. **Win+Alt+C** traz para a frente a sua Central, uma sessão fixa do Claude Code que conversa com você e alcança as suas outras sessões, ou a cria se ela não existir. No canto da tela, uma esfera de partículas acompanha a conversa: repouso, ouvindo, pensando e falando.

Projeto da comunidade, não oficial e sem vínculo com a Anthropic.

## Instalar

Baixe o instalador na página de versões e siga a janela da primeira abertura, que pergunta seu nome, idioma, jeito de falar e ambiente de nuvem. Também há um zip completo, que não instala nada, e um portátil, para quem já tem o AutoHotkey v2 de 64 bits.

Precisa do Windows 10 ou 11 de 64 bits, do app do Claude em português e, para criar a Central, da tela na escala 100%.

## Usar

Tudo fica no ícone perto do relógio: abrir a Central, configurar, a aparência do holograma e o diagnóstico. Duas opções vêm desligadas: **ligar a voz ao abrir a Central**, que só clica se não houver chamada em andamento, e **iniciar com o Windows**.

## Privacidade

A sua configuração fica só no seu computador, em `%LOCALAPPDATA%\{PASTA}`, e nunca neste repositório. Atualizar e reinstalar não a apagam; a desinstalação pergunta antes. O programa lê os medidores de volume do Windows, sem abrir o microfone nem gravar áudio, e não envia nada por conta própria.

Por padrão, a cápsula não aparece em prints nem em tela compartilhada. Para mudar, use `HideFromCapture` no topo do `app/holograma.ahk`.

## Problemas

- **Não acha os botões do app:** confira o idioma do app e a escala da tela. O passo em que parou fica em `auxiliar.log`, na pasta da configuração.
- **O holograma não reage à conversa:** veja "Diagnóstico" no menu do ícone.
- **Retângulo em volta da cápsula:** desmarque "Borda lisa" no mesmo menu.
- **O Windows bloqueou:** o programa ainda não tem assinatura digital. Não desligue a proteção.

## Por dentro

São dois processos. O principal (`app/principal.ahk`) tem o ícone, o holograma, a configuração e o atalho de teclado. O auxiliar (`app/auxiliar.ahk`) abre só para mexer no app do Claude e fecha em seguida: se ele falhar, o principal continua. Os botões do app são achados e acionados pelo nome, com a UI Automation (`app/acessibilidade.ahk`). Quando um não aparece por aí, vale a imagem, a cor ou a leitura de texto (`app/botoes.ahk`), que também cuidam dos itens de menu e do botão de enviar. A tabela de nomes por idioma está no topo do `acessibilidade.ahk`; hoje só tem português, conferido no app. Para ajudar com outro idioma, veja `nomes-da-interface.txt` na pasta da configuração: ele guarda só nomes de botões, sem títulos de sessões.

O nome do produto está só em `produto.ini`. Para trocá-lo, edite esse arquivo e rode `python instalador/gerar.py --textos`.

`instalador/gerar.py` monta os pacotes. O workflow em `.github/workflows/` faz isso no Windows, testa a instalação e, ao receber uma tag `v1.2.3`, publica a versão.

### Ideias para depois

Nada disto existe ainda. Abrir a sessão pelo holograma entraria em `app/holograma.ahk`: hoje a janela deixa o clique passar, então ela precisaria de um pequeno trecho clicável, que chamaria o mesmo `OpenCentral()` do atalho. Despertar por voz seria um terceiro processo, separado e desligado por padrão, porque precisaria manter o microfone aberto; ao ouvir a palavra combinada, ele pediria ao principal o mesmo `OpenCentral()`, com a opção de ligar a voz.

## Licença

[MIT](LICENSE). Os componentes de terceiros têm as próprias licenças: veja `instalador/textos/LICENCAS.txt`.
