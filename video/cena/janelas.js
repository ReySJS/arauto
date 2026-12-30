// The program's windows, redrawn in HTML from images of the real ones. Positions are pixels of Windows at 100%.
// When a window of the program changes, change it here; "npm run conferir" says which texts no longer exist in the program.
const $ = id => document.getElementById(id);

const text = (x, y, words) => `<p style="left:${x}px;top:${y}px">${words}</p>`;
const button = (x, y, w, words, {main = false, focus = false, id = ''} = {}) =>
  `<span class="botao${main ? ' principal' : ''}${focus ? ' com-foco' : ''}"${id && ` id="${id}"`} style="left:${x}px;top:${y}px;width:${w}px">${words}</span>`;
const box = (x, y) => `<i class="marcar" style="left:${x}px;top:${y}px"></i>`;
const field = (y, h, words = '', {kind = '', extra = '', id = ''} = {}) =>
  `<div class="campo ${kind}"${id && ` id="${id}"`} style="top:${y}px;height:${h}px">${words}${extra}</div>`;
const swatch = (x, y, color, name, tick = '') => `<i class="cor${tick && ' escolhida'}" style="left:${x - 8}px;top:${y - 8}px;background:${color}">${
  tick && `<svg viewBox="0 0 16 16"><path d="M4 8.4l2.8 2.8L12 5.4" fill="none" stroke="${tick}" stroke-width="2"/></svg>`}</i>${text(x + 16, y - 9, name)}`;
const ARROW = '<svg class="seta" viewBox="0 0 12 8"><path d="M1 1.5l5 5 5-5" fill="none" stroke="var(--texto)" stroke-width="1.8"/></svg>';
const SCROLL = '<b class="rolagem"><svg viewBox="0 0 17 84"><path d="M.5 .5h16v17h-16zM.5 67.5h16v16h-16z" fill="#fff" stroke="#dcdcdc"/><path d="M5 11l3.5-3.5L12 11M5 74l3.5 3.5L12 74" fill="none" stroke="var(--texto)"/></svg></b>';

function addWindow(scene, id, w, h, title, body) {
  $(scene).insertAdjacentHTML('beforeend', `<div class="janela" id="${id}" style="width:${w}px;height:${h}px">
    <img src="../imagens/icone.png" alt="" style="left:30px;top:26px;width:33px"><p class="titulo">${title}</p>${body}</div>`);
}

const COLORS = [['#2ee0b0', 'Verde claro'], ['#ff8a24', 'Laranja'], ['#ffd83a', 'Amarelo'], ['#ffb02e', 'Âmbar'], ['#ff6b61', 'Coral'],
  ['#1fd3e0', 'Turquesa'], ['#7a4be8', 'Violeta'], ['var(--destaque)', 'Azul', '#fff']];
const GROUNDS = [['var(--janela)', 'Branco', 'var(--texto)'], ['#fbf3e6', 'Creme'], ['#24262b', 'Grafite']];
const colorPanel = () => '<div class="painel"></div>' + text(532, 39, 'Cor das janelas e do holograma')
  + COLORS.map(([c, name, tick], i) => swatch(547 + 106 * (i % 3), 79.5 + 32 * Math.floor(i / 3), c, name, tick)).join('')
  + text(532, 171, 'Fundo das janelas') + GROUNDS.map(([c, name, tick], i) => swatch(547 + 106 * i, 211.5, c, name, tick)).join('')
  + box(534, 243) + text(562, 244, 'Outra cor no holograma');

function addSettings(scene, id, withColors) {
  addWindow(scene, id, withColors ? 880 : 520, 627, 'Configurar o Arauto',
    text(30, 64, 'Estas respostas ficam só neste computador. Elas viram as instruções da<br>Central, a sessão do app do Claude com quem você conversa por voz.')
    + text(30, 105, 'Seu nome') + field(125, 33, VIDEO.nomeDeExemplo, {kind: 'foco', id: id + '-nome'})
    + text(30, 170, 'Como quer ser chamado(a)? Em branco, uso o seu nome') + field(190, 34)
    + text(30, 235, 'Em que idioma ela deve responder?') + field(255, 34, 'português do Brasil', {extra: ARROW})
    + text(30, 300, 'Jeito de falar (escolha ou escreva o seu)') + field(320, 34, 'natural, sem personagem', {extra: ARROW})
    + text(30, 365, 'Regras extras (opcional): o que mais ela deve saber ou seguir, uma por linha')
    + field(386, 97, 'Responda em frases curtas.<br>Avise quando uma tarefa terminar.', {kind: 'varias', extra: SCROLL})
    + box(32, 497) + text(60, 497, 'Ligar a voz ao abrir a Central') + box(32, 525) + text(60, 525, 'Iniciar com o Windows')
    + button(30, 564, 90, 'Salvar', {main: true, id: id + '-salvar'}) + button(130, 564, 100, 'Agora não')
    + button(240, 564, 80, 'Cores') + button(330, 564, 160, 'Opções avançadas') + (withColors ? colorPanel() : ''));
}

// Two blank windows, so that the hologram sits on something that looks like a desktop
function addDesktop(scene) {
  const blank = (x, y, w, h, bars) => `<div class="fundo-janela" style="left:${x}px;top:${y}px;width:${w}px;height:${h}px">${
    bars.map(([top, width]) => `<b style="top:${top}px;width:${width}px"></b>`).join('')}</div>`;
  $(scene).insertAdjacentHTML('afterbegin', blank(150, 140, 900, 600, [[36, 240], [110, 760], [160, 640], [210, 700], [300, 520], [350, 680]])
    + blank(760, 300, 760, 480, [[36, 180], [110, 600], [160, 540], [210, 640]]));
}

addDesktop('primeira-vez');
addDesktop('holograma');
addSettings('primeira-vez', 'configurar', false);
addWindow('primeira-vez', 'criar', 540, 211, 'Criar a sua Central?',
  text(30, 64, 'Vou criar a sua Central no app do Claude.')
  + text(30, 94, 'Se você já tem uma, clique em "Agora não", abra-a no app e aperte Win+Alt+C<br>de novo.')
  + button(30, 149, 127, 'Criar a Central', {main: true, focus: true, id: 'criar-sim'}) + button(167, 149, 110, 'Agora não'));
addWindow('primeira-vez', 'pronta', 540, 196, 'A sua Central está pronta',
  text(30, 64, 'Para falar com ela, clique no botão de voz, à direita do campo de mensagem.')
  + text(30, 94, 'Daqui em diante, Win+Alt+C abre essa mesma sessão.') + button(30, 134, 110, 'Entendi', {main: true, focus: true}));
addSettings('do-seu-jeito', 'configurar-cores', true);
