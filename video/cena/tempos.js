// Everything that depends on time, in seconds from the start of the video. The narration rules: move a sentence in
// roteiro.json and bring here the scene that goes with it. Colour names are the ones of video.json.

// Scenes, in order and without gaps: each one fades in and out by itself
const SCENES = [['sessoes', 0, 14.4], ['atalho', 14.4, 18.7], ['primeira-vez', 18.7, 28], ['sessoes', 28, 58.3], ['holograma', 58.3, 64.2],
  ['do-seu-jeito', 64.2, 70.4], ['projeto', 70.4, 73.1], ['fim', 73.1, 79.7]];

// The sessions: final place (x, y), place while they are still scattered, when they appear and their states
const SESSIONS = [
  {name: 'Loja de plantas', at: [80, 165], from: [330, 250], born: .5,
    states: [[0, 'Trabalhando', 'destaque'], [5, '?', 'neutro'], [30, 'Trabalhando', 'destaque']]},
  {name: 'App de receitas', at: [80, 370], from: [900, 180], born: 2.8,
    states: [[0, 'Trabalhando', 'destaque'], [5, '?', 'neutro'], [30.1, 'Trabalhando', 'destaque'], [45.4, 'Precisa de resposta', 'atencao'], [49.4, 'Trabalhando', 'destaque']]},
  {name: 'Blog de viagem', at: [80, 575], from: [560, 440], born: 3.7,
    states: [[0, 'Trabalhando', 'destaque'], [5, '?', 'neutro'], [30.2, 'Esperando você', 'atencao'], [34.6, 'Trabalhando', 'destaque']]},
  {name: 'Site da padaria', at: [1480, 165], from: [1180, 390], born: 4,
    states: [[0, 'Trabalhando', 'destaque'], [5, '?', 'neutro'], [30.1, 'Terminou', 'pronto'], [52.3, 'Pronto para publicar', 'atencao'], [57.1, 'Espera o seu sim', 'atencao']]},
  {name: 'Agenda do coral', at: [1480, 370], from: [820, 630], born: 4.4,
    states: [[0, 'Trabalhando', 'destaque'], [5, '?', 'neutro'], [30.2, 'Trabalhando', 'destaque'], [45.6, 'Precisa de resposta', 'atencao'], [51.3, 'Trabalhando', 'destaque']]},
  {name: 'Página de eventos', at: [1480, 575], from: [1480, 575], born: 39, line: 39.3,
    states: [[0, 'Trabalhando', 'destaque'], [42.2, 'Terminou', 'pronto']]},
];
const GATHER = 8.8;        // the scattered sessions go to their places
const CENTRAL = 9.7;       // the Central appears
const CENTRAL_NAME = 10.2;
const LINES = 11;          // the lines are drawn, one every 0.2 s; a session with "line" has its own time
const LIVE = 28;           // from here on, a change of state flashes

// Bubbles: who speaks, row, words, in, out
const BUBBLES = [
  ['pessoa', 0, 'O que está em andamento?', 28.6, 32], ['central', 1, 'Três em andamento, uma pronta e uma esperando você.', 30.5, 32],
  ['pessoa', 0, 'Diga ao blog que pode usar a foto nova.', 32.4, 35.8], ['central', 1, 'Enviado.', 34.7, 35.8],
  ['pessoa', 0, 'Preciso de uma página de eventos.', 36.1, 40.7], ['central', 1, 'Proponho a sessão “Página de eventos”. Crio?', 37.4, 40.7], ['pessoa', 2, 'Sim.', 38.4, 40.7],
  ['central', 0, 'A sessão “Página de eventos” terminou.', 43.6, 45.7],
  ['pessoa', 0, 'Alguém precisa de mim?', 46, 49.4], ['central', 1, 'Duas. App de receitas: posso trocar a cor do botão?', 46.9, 49.4], ['pessoa', 2, 'Pode.', 48.2, 49.4],
  ['central', 0, 'Agenda do coral: qual é o horário do ensaio?', 49.7, 51.9], ['pessoa', 1, 'Às sete.', 50.5, 51.9],
  ['central', 0, 'Site da padaria: posso publicar?', 54.9, 58.3], ['pessoa', 1, 'Ainda não.', 56.5, 58.3],
];

// Envelopes along the lines: session (0 is the first), out, in, and whether it goes to the Central
const MESSAGES = [[0, 29.2, 30], [1, 29.2, 30], [2, 29.2, 30], [3, 29.2, 30], [4, 29.2, 30], [2, 33.6, 34.6], [5, 42.6, 43.5, true], [1, 46.1, 46.8, true],
  [1, 48.7, 49.4], [4, 48.9, 49.6, true], [4, 50.8, 51.3], [3, 53.8, 54.7, true]];

// Words at the foot of the sessions scene
const CAPTIONS = [[.5, 8.7, 'Várias sessões ao mesmo tempo'], [28.2, 32, 'Tudo numa pergunta'], [32.2, 35.8, 'Recado entregue'],
  [36, 40.7, 'Sessão nova, só com o seu sim'], [40.9, 45.7, 'Ela avisa'], [45.9, 51.9, 'Uma pergunta por vez'], [52.1, 58.3, 'Você decide']];

// State of the hologram in the sessions scene and in its own scene
const CENTRAL_STATES = [[0, 'loading'], [11, 'idle'], [28.5, 'listening'], [29.3, 'thinking'], [30.5, 'speaking'], [32.3, 'listening'], [33.6, 'thinking'],
  [34.6, 'speaking'], [35.6, 'idle'], [36.1, 'listening'], [37.3, 'speaking'], [38.4, 'listening'], [38.8, 'thinking'], [40, 'idle'], [43.5, 'speaking'],
  [45.3, 'idle'], [45.9, 'listening'], [46.8, 'speaking'], [48.1, 'listening'], [48.7, 'thinking'], [49.6, 'speaking'], [50.4, 'listening'],
  [50.9, 'thinking'], [51.5, 'idle'], [54.8, 'speaking'], [56.2, 'listening'], [57.1, 'idle']];
const HOLOGRAM_STATES = [[0, 'idle'], [60.9, 'listening'], [61.8, 'thinking'], [62.5, 'speaking']];

// Shortcut: when each key goes down, and when all of them come back
const KEYS = [15, 15.3, 15.6], KEYS_UP = 18;

// First time. The phrases of the hologram are the program's own (app/passos.ahk), in the same order; some are left out to fit
const PHRASES = [[0, ''], [21.4, 'Procurando a Central…'], [21.9, 'Esperando você'], [23.3, 'Abrindo uma sessão nova…'], [23.85, 'Escolhendo o ambiente…'],
  [24.4, 'Colando as instruções…'], [24.95, 'Enviando as instruções…'], [25.5, 'Dando o nome Central…'], [26.05, 'Quase pronto…'], [26.5, '']];
const WAITING = 'Esperando você';
// Windows: id, in, out, x, y, scale
const WINDOWS = [['configurar', 18.9, 21.3, 190, 112, 1.42], ['criar', 21.8, 23.3, 250, 300, 1.75], ['pronta', 26.6, 29, 250, 300, 1.75]];
const TYPE_NAME = 19.5;    // the name is typed, one letter every 0.18 s
const CLICKS = [['configurar-salvar', 20.9], ['criar-sim', 23]];

// Your way: place and scale of Configurar, and the walk of the mouse. Each stop: when it gets there, over what, and what a
// click does: "marca" chooses an option, "aba" changes the tab, "campo" puts the cursor in a field
const SETTINGS = [70, 112, 1.42];
const MOUSE_FROM = [900, 1000];
const MOUSE = [[65, 'hologram-azul'], [65.6, 'ground-branco'], [66.3, 'lado-esquerdo', 'marca'], [66.95, 'aba-central', 'aba'],
  [67.5, 'tratamento', 'campo'], [68.6, 'persona', 'campo']];

// Project page: when it scrolls and how many pixels
const SCROLL_PAGE = [71, 120];

// Holograms: scene, x, y, how many times larger than on the screen, and how it is shown, with the words of the program's page.
// On the taskbar it has the 40 px of height, and beside the clock the 8 px of distance, that the program gives it
const SPHERE = {width: 56, height: 56, words: false, voice: false}, ON_BAR = {bar: true, width: 190, height: 40, light: true};
const HOLOGRAMS = {
  central: ['sessoes', 817, 207, 5.1, SPHERE],
  first: ['primeira-vez', 1245, 970, 2.5, ON_BAR],
  state: ['holograma', 840, 904, 4, ON_BAR],
  mine: ['do-seu-jeito', 1245, 970, 2.5, ON_BAR],
  end: ['fim', 580, 220, 4, ON_BAR],
};
const LEFT_SIDE = 20;      // where "mine" goes when the left side is chosen
