<!-- Gerado de instalador/textos/README.modelo.md por instalador/gerar.py --textos. Edite o modelo, não este arquivo. -->
# {NOME}

**Português** · [English](README.en.md) · [Español](README.es.md)

**Uma sessão do Claude Code que cuida das outras, e com quem você conversa por voz.** O {NOME} cria essa sessão, a sua Central, no app do Claude para Windows, e a chama com um atalho.

![Demonstração, com app, sessões e conversa simulados: a Central conta como estão três sessões, traz a pergunta de uma delas e espera o sim antes de publicar](docs/central.png)

**[Baixar o instalador](../../releases/latest)** · Windows 10 ou 11 de 64 bits · em português, inglês e espanhol · gratuito, licença MIT

Projeto da comunidade, não oficial e sem vínculo com a Anthropic.

## O que a Central faz

Você fala com uma sessão só, e ela cuida das outras:

- **Andamento:** diz como está cada sessão e o que ela espera de você.
- **Recados:** manda mensagens às sessões e traz a resposta.
- **Sessões novas:** propõe o título e o pedido e, com o seu "sim", abre a sessão, já orientada a avisar a Central quando terminar ou precisar de uma decisão.
- **Perguntas:** traz as das outras sessões uma por vez e devolve a sua resposta.
- **Prévias:** quando uma sessão avisa que tem uma imagem, um vídeo ou uma página para você ver, mostra na própria conversa a imagem ou o vídeo principal, com o link e a pergunta.
- **O seu "sim":** pede confirmação antes de publicar, apagar ou arquivar.

Isso vem das instruções que o {NOME} escreve para a Central. São orientações a uma sessão do Claude, não uma trava: ela pode errar, e as permissões do Claude Code continuam sendo a sua proteção.

## O atalho e o holograma

**Win+Alt+C** traz a Central para a frente, ou a cria se ela não existir. Na barra de tarefas, ou onde você quiser na tela, uma esfera de partículas acompanha a conversa: repouso, ouvindo, pensando e falando. Enquanto a Central abre, ela gira depressa, e o texto ao lado diz em que passo está.

![O holograma solto na tela e na barra de tarefas, passando por abrindo, ouvindo, pensando, falando e repouso](docs/animacao.gif)

## Do seu jeito

Você escolhe como a Central chama você, o idioma em que ela responde, o jeito de falar e regras extras. O holograma fica na barra de tarefas, do lado direito ou do esquerdo, em um dos quatro cantos ou solto onde você quiser. Ele vem sem fundo e sem borda, e você decide o que aparece: o texto, o som da voz, o fundo, a borda e a transparência da esfera. São oito cores, para as janelas e para o holograma, juntas ou separadas, e três fundos de janela: branco, creme e grafite. A troca aparece na hora, em Configurar, na aba Visual.

O programa fala português, inglês e espanhol. Ele abre no idioma do seu Windows, ou em inglês se for outro, e você troca no alto de Configurar; quem já usava uma versão anterior continua em português até trocar. São três idiomas separados, e qualquer combinação serve: o do programa, o das respostas da Central e o do app do Claude, que o {NOME} descobre sozinho.

![Os cinco estados, solto na tela e na barra de tarefas escura e clara: repouso, ouvindo, pensando, falando e abrindo](docs/estados.png)

![As oito cores: verde claro, laranja, amarelo, âmbar, coral, turquesa, violeta e azul](docs/cores.png)

## Instalar

1. Na [página de versões](../../releases/latest), baixe o arquivo que termina em `-instalador.exe`, abra e escolha o idioma. Ele ainda não tem assinatura digital, então o Windows pode avisar.
2. Responda às perguntas: seu nome, o idioma em que a Central responde e o jeito de falar. Só o nome é obrigatório.
3. Aperte **Win+Alt+C** e converse. Na primeira vez a Central é criada: não mexa no mouse nem no teclado até aparecer o aviso. Essa criação automática ainda é nova, e mais ainda com o app do Claude em inglês ou espanhol, porque os nomes dos botões nesses idiomas vieram dos arquivos do app e ainda não foram conferidos no uso. Se ela parar, o aviso mostra como terminar pelo próprio app.

<img src="docs/configurar.png" width="900" alt="As duas abas de Configurar, com a escolha do idioma do programa no alto. Central: nome, tratamento, idioma, jeito de falar, regras extras e ambiente. Visual: local, posicionamento, fundo, tamanho e cores do holograma e das janelas">

*A janela de configuração, com dados de exemplo. A imagem foi feita fora do Windows: fonte e bordas mudam um pouco.*

Precisa do Windows 10 ou 11 de 64 bits e do app do Claude instalado, em português, inglês ou espanhol, com a sua conta e o Claude Code na nuvem. O programa avisa quando há versão nova e, com um clique em "Atualizar agora", baixa, confere, instala por cima e abre de novo; a configuração fica. Também dá para instalar por cima à mão. O `AutoHotkey-…-codigo-fonte.zip` da página é o código-fonte do AutoHotkey, que vai dentro do programa e cuja licença pede isso; você não precisa dele. O que mudou em cada versão está no [CHANGELOG](CHANGELOG.md).

## Usar

O menu abre com o botão direito no holograma ou no ícone perto do relógio: abrir a Central, configurar, mostrar o holograma e **Sobre…**, com a versão, as atualizações e o diagnóstico. O clique esquerdo passa pelo holograma e vai para o que está atrás. Para pôr o holograma onde quiser, escolha **Fora da barra de tarefas** e **Livre** em "Configurar", na aba Visual; a partir daí, é só arrastar quando quiser. Na barra de tarefas, ele usa um espaço vazio do lado escolhido, ou do outro; sem espaço em nenhum, volta para a posição anterior e avisa. Duas opções vêm desligadas: **ligar a voz ao abrir a Central**, que só clica se não houver chamada em andamento, e **iniciar com o Windows**.

Em "Configurar", **Regras extras** aceita o que mais a sua Central deve saber ou seguir, uma regra por linha. Mudar as respostas vale para a próxima Central criada; a que já existe continua com as instruções que recebeu.

A Central nasce no ambiente de nuvem que o app do Claude já usa. Para escolher outro, marque **Outro, que eu digo pelo nome** em "Configurar" e escreva o nome dele, ou também o código, que começa com `env_`. O nome tem de ser igual ao da lista "Ambientes" do app. Antes de criar, o programa confere na tela que o ambiente é de nuvem; quando a tela não mostra isso, pergunta a você uma vez; sem a sua confirmação, não cria nada.

## Privacidade

A sua configuração fica só no seu computador, em `%LOCALAPPDATA%\{PASTA}`, e nunca neste repositório. Ao criar a Central, as respostas entram nas instruções que o app do Claude envia para ela. Atualizar e reinstalar não a apagam; a desinstalação pergunta antes. O programa lê os medidores de volume do Windows, sem abrir o microfone nem gravar áudio.

A única coisa que ele faz na internet sem você pedir é perguntar ao GitHub qual é a última versão: uma vez por dia, ao abrir ou enquanto estiver aberto, e só depois de configurado. Sem resposta, tenta de novo mais tarde, sem avisar. A pergunta é a mesma para todo mundo e não leva o seu nome, a sua configuração nem a versão que você usa. Como em qualquer acesso à internet, o GitHub vê o seu endereço de internet (IP). Havendo versão nova, ele avisa uma vez e a mostra no menu, em um ponto no holograma e no ícone, e em "Sobre…", com o que mudou, que é lido deste repositório quando você abre essa janela; o instalador só é baixado se você clicar em "Atualizar agora". Antes de instalar, ele confere se o arquivo tem o tamanho e a soma SHA-256 que o GitHub informa. Isso garante que chegou inteiro o arquivo da página da versão, mas não substitui a assinatura digital, que o programa ainda não tem. Para desligar o aviso, desmarque **Avisar quando houver versão nova** em "Sobre…": aí ele só pergunta quando você clicar em "Procurar atualização agora".

O holograma aparece em prints, gravações e tela compartilhada. Ele some deles só por um instante, quando o próprio programa precisa ler a tela, para não cobrir um botão. Para escondê-lo, desmarque **Mostrar o holograma** no menu.

## Problemas

- **Parou no meio:** o aviso diz como terminar pelo próprio app. "Copiar diagnóstico", no aviso e em "Sobre…", junta o que ajuda a entender o problema, sem o seu nome, as suas regras, o ambiente, links ou títulos de sessões.
- **O app do Claude não está em português, inglês nem espanhol:** o programa ainda não conhece os botões em outros idiomas. Ele avisa e mostra como criar a Central à mão pelo app; depois disso, Win+Alt+C a encontra em qualquer idioma.
- **O holograma não reage à conversa:** veja "Medidores de som" em "Sobre…".
- **O Windows bloqueou:** o programa ainda não tem assinatura digital. Não desligue a proteção.

## Contribuir

Achou um problema ou tem uma ideia? Abra uma [issue](../../issues). Para enviar uma mudança, veja o [guia de contribuição](CONTRIBUTING.md), em inglês.

## Por dentro

São dois processos. O principal (`app/principal.ahk`) tem o ícone, o holograma, a configuração, o atalho de teclado, o aviso de versão nova (`app/atualizacao.ahk`) e a atualização (`app/atualizar.ahk`). O auxiliar (`app/auxiliar.ahk`) abre só para mexer no app do Claude, ou para baixar uma versão nova (`app/baixar.ahk`), e fecha em seguida: se ele falhar, o principal continua. Os botões do app são achados e acionados pelo nome, com a UI Automation (`app/acessibilidade.ahk`). Quando um não aparece por aí, vale a imagem, a cor ou a leitura de texto (`app/botoes.ahk`), que também cuida do botão de enviar. Menus e seletores são abertos e lidos pelo `app/lista.ahk`, que confere o que mudou na tela antes de cada ação. Os nomes deles em cada idioma estão em `app/nomes-do-app.ahk`: os em português foram conferidos no app; os em inglês e espanhol foram lidos nos arquivos de tradução dele e falta conferi-los no uso. Se um não bater, use "Copiar diagnóstico": ele traz os nomes dos botões, sem títulos de sessões. O que ainda não foi conferido no app real está marcado no código com `A-CONFIRMAR-NO-APP`.

Os textos do programa estão em `app/idiomas`, um arquivo por idioma (`pt.txt`, `en.txt` e `es.txt`), lidos pelo `app/idioma.ahk`. Para acrescentar um idioma, veja o [guia de contribuição](CONTRIBUTING.md#add-a-language).

O nome do produto está só em `produto.ini`. Para trocá-lo, edite esse arquivo e rode `python instalador/gerar.py --textos`.

`instalador/gerar.py` monta os pacotes: o instalador e dois zips para quem mexe no código, que ficam só na página da execução no Actions. O workflow em `.github/workflows/` faz isso no Windows, testa a instalação, o aviso de versão nova e a atualização, inclusive as que dão errado, e, ao receber uma tag `v1.2.3`, publica a versão com o instalador e o código-fonte do AutoHotkey. A descrição dela é só a seção da versão no `CHANGELOG.md`, que é obrigatória; se o arquivo mudar na `main`, as páginas já publicadas são corrigidas.

### Ideias para depois

Nada disto existe ainda. Despertar por voz seria um terceiro processo, separado e desligado por padrão, porque precisaria manter o microfone aberto; ao ouvir a palavra combinada, ele pediria ao principal o mesmo `OpenCentral()`, com a opção de ligar a voz.

## Licença

[MIT](LICENSE). Os componentes de terceiros têm as próprias licenças: veja `instalador/textos/LICENCAS.txt`.
