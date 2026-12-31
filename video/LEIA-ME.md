# Vídeo de divulgação do Arauto

Tudo o que é preciso para fazer uma nova versão do vídeo quando o programa mudar, no mesmo padrão da aprovada (0.1.8, 1 min 20 s). A folha `referencia/aprovado-0.1.8.jpg` mostra como ela ficou.

Esta pasta não faz parte do programa: não entra no instalador, e uma mudança só aqui não dispara a montagem do Windows.

## Gerar

Precisa de Node 22 ou mais novo e do ffmpeg (com ffprobe). Na primeira vez, dentro de `video/`:

```
npm ci
npx playwright install chromium
```

Depois, um comando faz tudo:

```
npm run gerar
```

O resultado sai em `saida/arauto.mp4` e `saida/arauto.srt`. As tomadas da narração não estão no repositório (veja [Narração](#narração)). Sem elas, use uma destas formas:

```
npm run gerar -- --som-de video-aprovado.mp4   # aproveita o som de um vídeo pronto; serve quando só a imagem muda
npm run gerar -- --voz gravacao.wav            # voz gerada, com efeito aplicado por fora (veja Narração)
npm run gerar -- --mudo                        # só a imagem, para testar
```

Outros comandos:

| Comando | Para quê |
|---|---|
| `npm run conferir` | Acusa tempos que não encaixam, textos das cenas que o programa não tem mais e o que mudou no programa desde a versão do vídeo |
| `npm run quadros -- --em 20.5,67` | Salva em `saida/quadros/` a imagem desses segundos, sem gerar o vídeo |
| `npm run pagina` | Refaz `imagens/pagina.png` a partir do README atual |
| `npm run narrar -- --tomada tomada-5` | Grava uma tomada nova da narração |
| `npm run comparar -- --este a.mp4 --com b.mp4` | Diz em que segundos dois vídeos diferem |

Se o Chromium já estiver em outro lugar, informe o caminho na variável `CHROMIUM`.

## O que é cada peça

| Peça | O que guarda |
|---|---|
| `video.json` | Cores, cor do holograma, nome de exemplo, duração e a versão do programa retratada |
| `roteiro.json` | Texto da narração, legendas, voz, e o tempo de cada fala |
| `cena/tempos.js` | Tudo o que depende do tempo: ordem das cenas, sessões, balões, recados, janelas, teclas, frases do holograma |
| `cena/cena.html` | As cenas e os textos fixos: avisos, atalho, tela final |
| `cena/janelas.js` | As janelas do programa, redesenhadas em HTML |
| `cena/estilo.css` | Fontes, tamanhos e formas |
| `cena/animacao.js`, `cena/relogio.js` | O movimento e o relógio que deixa cada quadro igual em qualquer computador |
| `imagens/` | Ícone e topo da página do projeto |
| `fontes/` | Letras usadas, com as licenças |
| `scripts/` | Os comandos acima |

O holograma não é cópia: vem de `../app/holograma.html`. Se ele mudar no programa, muda no vídeo.

## Fazer uma versão nova

1. Rode `npm run conferir`. Ele lista o que mudou no programa desde a versão em `video.json`.
2. Olhe as janelas reais em `../docs/` e no programa, e acerte o que mudou:
   - **Texto, botão ou opção de uma janela:** `cena/janelas.js`. As posições são os pixels do Windows a 100%.
   - **Texto de cena ou aviso:** `cena/cena.html`. Balões, sessões e legendas grandes: `cena/tempos.js`.
   - **Cor:** `video.json`. Nenhum outro arquivo precisa mudar.
   - **Página do projeto:** `npm run pagina`.
   - **Outra imagem:** ponha em `imagens/` e troque o nome em `cena/cena.html`.
   - **Cena nova, ou trocar a ordem:** a `<div class="cena">` em `cena.html` e a linha em `SCENES`, no `tempos.js`. As cenas não podem ter buraco entre si. Se a duração mudar, acerte `duracao` no `video.json`.
3. Mudou o que é dito? Siga [Narração](#narração).
4. Veja os quadros das cenas mexidas com `npm run quadros` e só então rode `npm run gerar`.
5. Compare com a versão anterior: `npm run comparar` deve apontar só os trechos que você mudou.
6. Troque `retrata` no `video.json` pela versão nova e assista ao vídeo inteiro, com som, antes de publicar.

`conferir` procura os textos no código do programa, mas não vê posição, cor nem opção nova. Isso é no olho.

## Narração

| | |
|---|---|
| Serviço | Gemini API, texto em fala. Chave na variável `GEMINI_API_KEY` |
| Modelo e voz | `gemini-3.8-flash-tts`, voz pronta **Algieba** |
| Jeito de falar | O campo `estilo` do `roteiro.json`. Não mexa: é ele que dá o tom |
| Efeito | "C leve": uma segunda camada, baixa, somada à voz sem mudar o tom. Está em `scripts/som.mjs` |
| Volume | -16 LUFS, pico até -1,5 dBTP |

**As gravações ficam fora do repositório.** Os [termos do Gemini](https://aistudio.google.com/docs/terms) deixam usar a narração em público e não a tratam como do Google, mas os [termos gerais das APIs](https://developers.google.com/terms) limitam redistribuir conteúdo vindo delas e não dizem que isso não vale para o que é gerado. O `.gitignore` já impede que entrem por engano. Para obter:

- **Só a imagem mudou:** use `--som-de` com o vídeo publicado. Nada precisa ser gravado.
- **O texto mudou:**
  1. Edite `texto` e `legendas` no `roteiro.json`.
  2. Rode `npm run narrar -- --tomada tomada-5`. Grave o roteiro inteiro numa tomada só: o tom fica igual do começo ao fim. O comando mostra os trechos com voz e uma transcrição.
  3. Em cada fala do `roteiro.json`, ponha o nome da `tomada` e o trecho dela: `de` e `ate`, em segundos. Nas `legendas`, `de` e `ate` também são tempos da tomada.
  4. `em` é o segundo do vídeo em que a fala entra. Se mudar, ajuste a cena correspondente em `cena/tempos.js`.

Cada tomada sai um pouco diferente, mesmo com o mesmo texto. Escute antes de aceitar. Para refazer uma fala só, use `--fala 13`: ela é gravada junto com as vizinhas, para o tom combinar com uma tomada que você ainda tenha.

### Voz gerada, com efeito de outro programa

O efeito também pode vir de um programa de voz ao vivo. **É o caso da versão aprovada:** a gravação foi feita com o vídeo tocando, então o "C leve" está por baixo do efeito do outro programa. Depois da gravação nada é aplicado, só o volume muda.

1. Gere o vídeo com as tomadas (`npm run gerar`) e toque o `saida/arauto.mp4` do começo ao fim, com o som passando pelo efeito.
2. Grave o resultado em WAV, 48 kHz, do começo ao fim e sem pausar. Desligue os avisos do Windows. Começar com até 3 segundos de diferença não atrapalha.
3. Rode `npm run gerar -- --voz gravacao.wav`, com as mesmas tomadas em `narracao/`. Ele mede o atraso de cada fala, põe cada uma no seu tempo, silencia o que sobra entre elas e acerta só o volume.
4. Se alguma fala estiver fora do lugar, ele para e diz qual. Escute esse trecho e grave de novo.

A gravação também fica fora do repositório. Antes de publicar, confira nos termos do programa de efeito se o uso é permitido.

## O que manter igual

- **Ritmo:** cerca de 80 segundos. Cenas de 3 a 10 segundos, uma ideia por cena, e a imagem muda junto com a frase que a descreve. Entre as falas, de meio a um segundo de silêncio.
- **Transições:** só esmaecer, por volta de 0,3 s. Sem corte seco, giro ou zoom.
- **Voz:** Algieba, mesmo `estilo`, e a gravação com o mesmo efeito por fora. Se só a imagem mudar, `--som-de` com o vídeo aprovado mantém a voz igual. Sem música e sem efeitos sonoros.
- **Texto:** frases curtas, faladas, com um pouco de humor seco. Sem tom de propaganda e sem prometer o que o programa não faz.
- **Cores:** fundo quase branco `#f7f5f2`, um único destaque azul `#0061ff`, holograma azul. Âmbar só para "precisa de você", verde só para "terminou".
- **Letras:** Inter Display nos títulos, Inter no resto, Selawik dentro das janelas.
- **Avisos:** a etiqueta amarela fica visível em toda cena que simula o app ou o programa. O fim diz "Projeto da comunidade, não oficial e sem vínculo com a Anthropic".
- **Dados:** projetos fictícios e nenhum dado pessoal além do nome de exemplo.
- **Formato:** 1920x1080, 30 quadros por segundo, H.264 e AAC, com a legenda em arquivo à parte.

## Versões usadas na aprovada

Node 22.24.0, Playwright 1.63.0 (com o Chromium dele), ffmpeg 6.1.1, marked 18.4.5. Outra versão do Chromium ou do ffmpeg pode mudar pixels, sem mudar o desenho.

## Licenças

- **Cenas, textos e scripts:** a mesma do projeto (MIT).
- **Inter 4.0, Selawik e Noto Sans:** SIL Open Font License 1.1, que permite redistribuir. Textos em `fontes/`. Os arquivos da Inter e da Noto Sans têm só os caracteres latinos.
- **Efeito da voz:** o "C leve" usa só filtros do ffmpeg. O efeito aplicado por fora segue os termos do programa usado. Não há música.
- **Narração:** veja acima.

O vídeo pronto tem cerca de 10 MB e também não fica no repositório: o git guardaria cada versão para sempre.
