// The program's windows and its place on the taskbar, redrawn in HTML from app/janela-*.ahk. Positions are the pixels of Windows
// at 100% that the code gives. When a window of the program changes, change it here; "npm run conferir" says which texts no
// longer exist in the program.
const $ = id => document.getElementById(id);

const spot = (x, y, w, h) => `left:${x}px;top:${y}px` + (w ? `;width:${w}px` : '') + (h ? `;height:${h}px` : '');
const named = id => id ? ` id="${id}"` : '';
const text = (x, y, words, kind = '') => `<p class="${kind}" style="${spot(x, y)}">${words}</p>`;
const button = (x, y, w, words, {main = false, focus = false, id = ''} = {}) =>
  `<span class="botao${main ? ' principal' : ''}${focus ? ' com-foco' : ''}"${named(id)} style="${spot(x, y, w)}">${words}</span>`;
const field = (x, y, w, h, words = '', {kind = '', extra = '', id = ''} = {}) =>
  `<div class="campo ${kind}"${named(id)} style="${spot(x, y, w, h)}">${words}${extra}</div>`;
const box = (x, y) => `<i class="marcar" style="${spot(x, y)}"></i>`;
const panel = (x, y, h, title) => `<div class="painel" style="${spot(x, y, 360, h)}"></div>` + text(x + 14, y + 6, title, 'grupo');
const ARROW = '<svg class="seta" viewBox="0 0 12 8"><path d="M1 1.5l5 5 5-5" fill="none" stroke="var(--texto)" stroke-width="1.6"/></svg>';

// An option in its frame: a round one, a square one or a colour
const MARKS = {
  round: on => `<svg viewBox="0 0 14 14"><circle cx="7" cy="7" r="6.5" fill="${on ? 'var(--destaque)' : '#fff'}" stroke="var(--${on ? 'destaque' : 'campo'})"/>${on ? '<circle cx="7" cy="7" r="2.4" fill="#fff"/>' : ''}</svg>`,
  square: on => `<svg viewBox="0 0 14 14"><rect x=".5" y=".5" width="13" height="13" rx="3.6" fill="${on ? 'var(--destaque)' : '#fff'}" stroke="var(--${on ? 'destaque' : 'campo'})"/>${on ? '<path d="M3.9 7.2l2.3 2.3 3.9-4.6" fill="none" stroke="#fff" stroke-width="1.8"/>' : ''}</svg>`,
};
const swatch = (color, tick) => `<svg viewBox="0 0 16 16"><circle cx="8" cy="8" r="7.5" fill="${color}" stroke="var(--campo)"/>${tick ? `<path d="M4.6 8.2l2.4 2.4 4.4-4.8" fill="none" stroke="${tick}" stroke-width="1.8"/>` : ''}</svg>`;
const option = (x, y, w, words, on = false, {mark = 'round', id = '', off = false} = {}) =>
  `<span class="opcao${on ? ' marcada' : ''}${off ? ' apagada' : ''}"${named(id)} style="${spot(x, y, w - 4)}">${MARKS[mark](on)}${words}</span>`;
const color = (x, y, value, words, tick = '', id = '') =>
  `<span class="opcao cor${tick ? ' marcada' : ''}"${named(id)} style="${spot(x, y, 108)}">${swatch(value, tick)}${words}</span>`;
function chooseOption(e, on) {
  if (e.classList.contains('marcada') === on) return;
  e.classList.toggle('marcada', on); e.querySelector('svg').outerHTML = MARKS.round(on);
}

// margin: of the window's edge to the icon, across and down
function addWindow(scene, id, w, h, title, body, [left, top] = [26, 22]) {
  $(scene).insertAdjacentHTML('beforeend', `<div class="janela" id="${id}" style="width:${w}px;height:${h}px">
    <img src="../imagens/icone.png" alt="" style="${spot(left, top, 32)}"><p class="titulo" style="${spot(left + 46, top + 2)}">${title}</p>${body}</div>`);
}

const COLORS = [['#2fe0b0', 'Verde claro'], ['#ff8426', 'Laranja'], ['#ffd93a', 'Amarelo'], ['#ffb02e', 'Âmbar'], ['#ff6f61', 'Coral'],
  ['#22d3e0', 'Turquesa'], ['#7a4be8', 'Violeta'], ['var(--destaque)', 'Azul', '#fff', 'hologram-azul']];
const GROUNDS = [['#fff', 'Branco', '#1e1919', 'ground-branco'], ['#fbf5e8', 'Creme'], ['#26282b', 'Grafite']];

// The tab "Central": janela-configuracao.ahk, AddCentralPage
const centralTab = own => text(20, 102, 'Seu nome') + field(20, 123, 360, 34, VIDEO.nomeDeExemplo, {id: own('nome')})
  + text(20, 166, 'Como quer ser chamado(a)? Em branco, uso o seu nome') + field(20, 187, 360, 34, '', {id: own('tratamento')})
  + text(20, 230, 'Em que idioma ela deve responder?') + field(20, 251, 360, 34, 'português do Brasil', {extra: ARROW})
  + text(20, 294, 'Jeito de falar (escolha ou escreva o seu)') + field(20, 315, 360, 34, 'natural, sem personagem', {extra: ARROW, id: own('persona')})
  + box(22, 362) + text(50, 362, 'Ligar a voz ao abrir a Central') + box(22, 390) + text(50, 390, 'Iniciar com o Windows')
  + text(394, 102, 'Regras extras (opcional), uma por linha') + field(394, 123, 360, 84, 'Responda em frases curtas.<br>Avise quando uma tarefa terminar.', {kind: 'varias'})
  + panel(394, 217, 223, 'Ambiente de nuvem da Central') + option(408, 247, 336, 'O que o app já usa (recomendado)', true) + option(408, 275, 336, 'Outro, que eu digo pelo nome')
  + text(408, 307, 'Nome do ambiente, igual ao do app') + field(408, 328, 332, 34, '', {kind: 'desligado'})
  + text(408, 371, 'Código do ambiente (pode ficar em branco)') + field(408, 392, 332, 34, '', {kind: 'desligado'});

// The tab "Visual": janela-configuracao.ahk, AddVisualPage
const visualTab = own => panel(20, 102, 62, 'Local do holograma') + option(32, 130, 152, 'Na barra de tarefas', true) + option(184, 130, 184, 'Fora da barra de tarefas')
  + panel(20, 170, 90, 'Posicionamento') + option(32, 198, 152, 'Lado direito', true, {id: own('lado-direito')}) + option(32, 226, 152, 'Lado esquerdo', false, {id: own('lado-esquerdo')})
  + panel(20, 266, 62, 'Mostrar com a esfera') + option(32, 294, 188, 'Estado e passos escritos', true, {mark: 'square'}) + option(220, 294, 148, 'Acompanhar a voz', true, {mark: 'square'})
  + panel(20, 334, 90, 'Fundo do holograma') + option(32, 362, 112, 'Sem fundo', true) + option(144, 362, 112, 'Translúcido') + option(256, 362, 112, 'Cheio')
  + option(32, 390, 112, 'Borda', false, {mark: 'square'}) + option(144, 390, 148, 'Esfera translúcida', false, {mark: 'square'})
  + panel(20, 430, 62, 'Tamanho (na barra, a altura dela manda)') + option(32, 458, 112, 'Normal', true, {off: true}) + option(144, 458, 112, 'Grande', false, {off: true})
  + panel(394, 102, 118, 'Cor do holograma') + COLORS.map(([c, name, tick, id], i) => color(406 + 112 * (i % 3), 130 + 28 * Math.floor(i / 3), c, name, tick, id && own(id))).join('')
  + panel(394, 226, 62, 'Cor das janelas') + option(406, 254, 172, 'Igual à do holograma', true, {mark: 'square'})
  + panel(394, 294, 62, 'Fundo das janelas') + GROUNDS.map(([c, name, tick, id], i) => color(406 + 112 * i, 322, c, name, tick, id && own(id))).join('');

function addSettings(scene, id, visual, own) {
  const tab = (x, name, open) => `<span class="nome-aba${open ? ' aberta' : ''}"${named(own('aba-' + name.toLowerCase()))} style="left:${x}px">${name}</span>`;
  addWindow(scene, id, 774, 562, 'Configurar o Arauto', '<i class="risco"></i>' + tab(20, 'Central', !visual) + tab(100, 'Visual', visual)
    + (visual ? visualTab : centralTab)(own) + button(20, 508, 90, 'Salvar', {main: true, id: own('salvar')}) + button(120, 508, 110, 'Agora não')
    + (visual ? button(589, 508, 165, 'Voltar ao de fábrica') : ''), [20, 18]);
}

// Blank windows and a taskbar, so that the hologram sits on something that looks like a desktop. zoom: of the taskbar
function addDesktop(scene, zoom, icons, windows = []) {
  const blank = ([x, y, w, h, bars]) => `<div class="fundo-janela" style="${spot(x, y, w, h)}">${bars.map(([top, width]) => `<b style="top:${top}px;width:${width}px"></b>`).join('')}</div>`;
  $(scene).insertAdjacentHTML('afterbegin', windows.map(blank).join('')
    + `<div class="barra" style="--u:${zoom}">${icons.map(x => `<i style="left:${x}px"></i>`).join('')}<b>10:42</b></div>`);
}
const BLANKS = [[150, 140, 900, 600, [[36, 240], [110, 760], [160, 640], [210, 700], [300, 520], [350, 680]]], [760, 300, 760, 480, [[36, 180], [110, 600], [160, 540], [210, 640]]]];
const ICONS = [0, 1, 2, 3, 4, 5].map(i => 735 + 78 * i);

addDesktop('primeira-vez', 2.5, ICONS, BLANKS);
addDesktop('holograma', 4, [60, 190, 320, 450], [[150, 130, 900, 600, BLANKS[0][4]], [760, 250, 760, 480, BLANKS[1][4]]]);
addDesktop('do-seu-jeito', 2.5, ICONS);
addSettings('primeira-vez', 'configurar', false, name => 'configurar-' + name);
addWindow('primeira-vez', 'criar', 540, 211, 'Criar a sua Central?',
  text(26, 64, 'Vou criar a sua Central no app do Claude.')
  + text(26, 94, 'Se você já tem uma, clique em "Agora não", abra-a no app e aperte Win+Alt+C<br>de novo.')
  + button(26, 149, 127, 'Criar a Central', {main: true, focus: true, id: 'criar-sim'}) + button(163, 149, 110, 'Agora não'));
addWindow('primeira-vez', 'pronta', 540, 196, 'A sua Central está pronta',
  text(26, 64, 'Para falar com ela, clique no botão de voz, à direita do campo de mensagem.')
  + text(26, 94, 'Daqui em diante, Win+Alt+C abre essa mesma sessão.') + button(26, 134, 110, 'Entendi', {main: true, focus: true}));
// The things the mouse of tempos.js goes to are called "meu-..."; what the two windows have in common exists only once with that name
addSettings('do-seu-jeito', 'configurar-visual', true, name => 'meu-' + name);
addSettings('do-seu-jeito', 'configurar-central', false, name => (/^(aba|salvar)/.test(name) ? 'central-' : 'meu-') + name);
$('configurar-nome').classList.add('em-uso');
