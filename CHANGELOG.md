# O que mudou em cada versão do Arauto

A versão mais nova vem primeiro. Os números seguem o [SemVer](https://semver.org/lang/pt-BR/): o primeiro muda quando algo deixa de funcionar como antes, o segundo quando entra uma novidade e o terceiro nos acertos. Antes da 1.0.0, uma novidade pode vir também no terceiro número. As datas são as da publicação, no horário de Brasília.

O programa mostra estes pontos em "Sobre…" quando há versão nova, e a página de cada versão também os traz. Formato: `## 1.2.3 - 2026-12-31` e uma linha `- ponto` para cada mudança; sem a data, a versão não foi publicada.

## 0.1.9 - 2026-12-31
- O programa agora fala português, inglês e espanhol. A escolha fica no alto do Configurar e na abertura do instalador. Quem já usa continua em português, com tudo como estava.
- A Central também é criada sozinha com o app do Claude em inglês ou espanhol. Em outro idioma, ou se um botão não aparecer como esperado, o programa para e mostra como fazer à mão.
- Quando uma sessão tem algo para você ver, uma Central nova traz o link clicável, diz o que olhar e faz a pergunta, em vez de mandar você à outra sessão. Se você escreveu as instruções à mão, elas ficam como estão.
- A leitura de texto da tela usa qualquer idioma instalado no Windows, e não só o português.

## 0.1.8 - 2026-12-30
- Na barra de tarefas, o holograma fica do lado direito, junto do relógio, e dá para escolher o esquerdo. Sem espaço em um lado, ele usa o outro.
- Em Configurar, na aba Visual, "Local do holograma" diz se ele fica na barra de tarefas ou fora dela, e "Posicionamento", em que lado ou canto. As opções têm moldura, e a escolhida aparece marcada.
- Fechar o programa logo depois de abrir não mostra mais um erro.

## 0.1.7 - 2026-12-30
- O holograma tem um desenho só, sem fundo e sem borda. O visual volta ao de fábrica nesta versão; a cor e o tamanho continuam os seus.
- Ele pode ficar na barra de tarefas, que é o lugar de fábrica, livre ou em um dos quatro cantos. Se não houver espaço na barra, volta para a posição anterior e avisa.
- Configurar tem duas abas. Em "Visual", você escolhe o lugar, o texto, a voz, o fundo, a borda, a transparência, o tamanho e as cores, e a mudança aparece na hora.
- O menu ficou só com o básico.
- A janela nova "Sobre…" reúne a versão, as atualizações, o que mudou, o diagnóstico, os medidores de som e as licenças.
- Havendo versão nova, ela aparece no alto do menu e em um ponto no holograma e no ícone. Quem desliga o aviso não vê nenhum deles.
- As janelas do programa não ficam mais presas ao abrir, à espera de um clique que se perdia.
- Na posição livre, o holograma pode ser arrastado a qualquer momento, sem voltar ao menu. O clique curto continua passando por ele.
- As sessões que a Central cria mandam avisos completos, com o que decidir e o passo a passo, e ela só fala com você quando tem o conteúdo.

## 0.1.6 - 2026-12-30
- O holograma aparece em prints e gravações de tela.
- Posição livre: arraste o holograma para onde quiser, em qualquer monitor, e ele lembra o lugar. Se a tela mudar, ele volta para a parte visível.
- Transparência do holograma, à escolha: nenhuma, só o fundo ou tudo.
- O botão direito no holograma abre o menu do programa. O clique esquerdo continua passando por ele.
- O menu tem o visual das outras janelas, com as suas cores, no holograma e no ícone perto do relógio.
- O holograma sempre acompanha a conversa: os estados fixos saíram do menu.
- "Atualizar agora" não para mais no começo com o aviso de que não conseguiu gravar o arquivo.

## 0.1.5 - 2026-12-30
- "Atualizar agora": um clique baixa, confere, instala por cima e abre o Arauto de novo. A sua configuração fica. Vale em Configurar, no menu do ícone e no aviso perto do relógio.
- O que mudou desde a sua versão aparece logo abaixo do aviso de versão nova.
- Dá para acompanhar e cancelar o download. Se algo falhar, a versão que você tinha continua funcionando.
- O que mudou em cada versão também fica na página dela.
- O Arauto reconhece o ambiente que já veio escolhido na sessão nova e lê os nomes compridos da lista "Ambientes", em que a 0.1.4 parava.
- Com internet lenta, a procura por versão nova espera a resposta inteira do GitHub.

## 0.1.4 - 2026-12-30
- O Arauto passa a procurar na lista "Ambientes" do app do Claude o ambiente que você escreveu em Configurar.
- As instruções só são enviadas quando a tela mostra o destino certo. Na dúvida, o Arauto pergunta ou para e explica.
- Aviso de versão nova, uma vez por versão, com "Procurar atualização agora" em Configurar. Dá para desligar.
- As opções de Configurar têm a mesma cor do fundo em que estão, sem retângulos brancos, e desenho liso.

## 0.1.3 - 2026-12-29
- Escolha a cor das janelas e do holograma, juntas ou separadas, e o fundo das janelas: branco, creme ou grafite.
- As janelas, as perguntas e os avisos têm um visual próprio, de cantos arredondados.
- A pílula do holograma mostra o passo em que a criação da Central está.
- A Central recebe o nome e é fixada logo depois do envio, sem esperas à toa.
- A cápsula "casulo" saiu: o holograma fica com a pílula e a escotilha.

## 0.1.2 - 2026-12-29
- O Arauto reconhece o ambiente depois de escolher "Começar do zero", quando o app do Claude troca o botão.
- Se houver uma conversa por voz aberta, ele pede o seu "sim" para encerrá-la antes de criar a Central.
- A Central diz o conteúdo em voz, sem mandar você olhar o chat.
- As sessões que a Central cria avisam quando terminam ou precisam de uma decisão, e ela conta a você.
- O código-fonte do AutoHotkey, que vai dentro do programa, passa a ser publicado junto do instalador.

## 0.1.1 - 2026-12-29
- As listas do app do Claude são abertas e lidas com conferência a cada passo.
- O holograma mostra que a Central está abrindo.
- O Arauto só diz que a sessão foi criada quando ela aparece na tela.

## 0.1.0 - 2026-12-29
- Primeira versão publicada.
- Dá para instalar e conversar sem saber o código do ambiente.
- Os avisos dizem o que fazer quando algo para no meio.
- "Copiar diagnóstico" junta o que ajuda a entender um problema, sem os seus dados.

## 0.0.1
- Versão de teste, que não foi publicada: o atalho Win+Alt+C, que abre ou cria a Central, o holograma e a janela Configurar.
