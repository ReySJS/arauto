// Draws one instant of the video from tempos.js. The rendering script calls step(t) for each frame.
const END = VIDEO.duracao, COLOR = VIDEO.cores;
const ease = x => { x = Math.max(0, Math.min(1, x)); return x * x * (3 - 2 * x); };
const fade = (t, a, b) => Math.min(ease((t - a) / .3), ease((b - t) / .25));
const current = (list, t) => list.reduce((found, x) => t >= x[0] ? x : found, list[0]);
const place = (e, x, y, scale) => { e.style.left = x + 'px'; e.style.top = y + 'px'; if (scale) e.style.transform = `scale(${scale})`; };

// A made-up voice level, in syllables, to move the hologram. It does not follow the narration.
let until = 0, syllable = null, left = 0;
function speech(t) {
  if (t > until) {
    if (left-- > 0) {
      const d = .11 + Math.random() * .15;
      syllable = {at: t, d, a: .4 + Math.random() * .6}; until = t + d + Math.random() * .05;
    } else { syllable = null; left = 6 + Math.floor(Math.random() * 12); until = t + .2 + Math.random() * .25; }
  }
  return syllable ? syllable.a * Math.sin(Math.min(1, (t - syllable.at) / syllable.d) * Math.PI) ** .7 : 0;
}
const level = (state, v) => state === 'listening' ? v * .75 : state === 'thinking' || state === 'idle' ? 0 : v;

// createCapsule comes from the program's own hologram page
const PAD = 12;   // room for the soft halo of the letters
const holo = Object.fromEntries(Object.entries(HOLOGRAMS).map(([name, [scene, x, y, unit, shown]]) => {
  const canvas = document.createElement('canvas');
  $(scene).append(canvas);
  const capsule = createCapsule(canvas, {color: VIDEO.corDoHolograma});
  capsule.fit({...shown, unit, width: Math.round(shown.width * unit), height: Math.round(shown.height * unit), pad: PAD});
  place(canvas, x - PAD, y - PAD);
  return [name, Object.assign(capsule, {canvas})];
}));

// --- sessions around the Central ---
const CX = 960, CY = 350, RADIUS = 150;
const cards = SESSIONS.map(({name, at: [x, y]}) => {
  const card = document.createElement('div');
  card.className = 'cartao'; card.innerHTML = `${name}<div class="estado"><i></i><span></span></div>`; $('cartoes').append(card);
  const line = document.createElementNS('http://www.w3.org/2000/svg', 'path'); $('rede').append(line);
  const x1 = x < 900 ? x + 362 : x - 2, y1 = y + 70, a = Math.atan2(y1 - CY, x1 - CX), x0 = CX + Math.cos(a) * RADIUS, y0 = CY + Math.sin(a) * RADIUS;
  line.setAttribute('d', `M${x0} ${y0}L${x1} ${y1}`);
  const length = Math.hypot(x1 - x0, y1 - y0); line.style.strokeDasharray = length;
  return {card, line, length, x0, y0, x1, y1};
});
const bubbles = BUBBLES.map(([who, row, words, a, b]) => {
  const e = document.createElement('div');
  e.className = 'balao ' + who; e.style.top = 600 + row * 90 + 'px'; e.textContent = words; $('baloes').append(e);
  return {e, a, b};
});
const envelopes = MESSAGES.map(() => { const e = $('recado').cloneNode(true); e.removeAttribute('id'); $('sessoes').append(e); return e; });
$('recado').remove();

function drawSessions(t, v) {
  const together = ease((t - GATHER) / 1.2), shown = ease((t - CENTRAL) / .8);
  SESSIONS.forEach(({at: [x, y], from: [fx, fy], born, line: ownLine, states}, i) => {
    const {card, line, length} = cards[i], o = ease((t - born) / .45), drift = (1 - together) * Math.sin(t * .9 + i * 1.7) * 7;
    card.style.opacity = o;
    place(card, fx + (x - fx) * together, fy + (y - fy) * together + drift, .8 + .2 * o);
    const [since, words, tone] = current(states, t), calls = tone === 'atencao', flash = t > LIVE ? Math.max(0, 1 - (t - since) / .7) * (t >= since ? 1 : 0) : 0;
    const [dot, label] = card.querySelectorAll('.estado i, .estado span');
    label.textContent = words; dot.style.background = COLOR[tone];
    dot.style.opacity = words === 'Trabalhando' ? .45 + .55 * Math.abs(Math.sin(t * 2.6 + i)) : 1;
    card.style.borderColor = calls ? COLOR.atencao : flash > .05 ? COLOR[tone] : COLOR.borda;
    card.style.boxShadow = `0 0 ${flash * 44 + (calls ? 14 : 0)}px ${COLOR[tone]}`;
    const drawn = ease((t - (ownLine ?? LINES + i * .2)) / .6);
    line.style.strokeDashoffset = length * (1 - drawn); line.style.opacity = drawn > 0 ? 1 : 0;
    line.style.stroke = calls && t > LIVE ? COLOR.atencao : COLOR.linha;
  });
  const {canvas} = holo.central;
  canvas.style.opacity = shown; canvas.style.transform = `scale(${.7 + .3 * shown})`;
  $('nome-central').style.opacity = ease((t - CENTRAL_NAME) / .5);
  bubbles.forEach(({e, a, b}) => { e.style.opacity = fade(t, a, b); e.style.transform = `translateY(${(1 - ease((t - a) / .3)) * 18}px)`; });
  MESSAGES.forEach(([i, a, b, toCentral], k) => {
    const {x0, y0, x1, y1} = cards[i], way = ease((t - a) / (b - a)), q = toCentral ? 1 - way : way;
    place(envelopes[k], x0 + (x1 - x0) * q, y0 + (y1 - y0) * q);
    envelopes[k].style.opacity = Math.min(ease((t - a) / .12), ease((b + .1 - t) / .12));
  });
  const caption = CAPTIONS.find(([a, b]) => t >= a && t < b), foot = $('legenda-sessoes');
  foot.textContent = caption ? caption[2] : ''; foot.style.opacity = caption ? fade(t, caption[0], caption[1]) : 0;
  const state = current(CENTRAL_STATES, t)[1];
  holo.central.set(state, level(state, v));
}

function drawFirstTime(t, v) {
  for (const [id, a, b, x, y, scale] of WINDOWS) { $(id).style.opacity = fade(t, a, b); place($(id), x, y + (1 - ease((t - a) / .3)) * 24, scale); }
  $('configurar-nome').textContent = VIDEO.nomeDeExemplo.slice(0, Math.max(0, Math.floor((t - TYPE_NAME) / .18)));
  for (const [id, at] of CLICKS) $(id).style.filter = t > at ? 'brightness(.8)' : '';
  const phrase = current(PHRASES, t)[1], state = phrase && phrase !== WAITING ? 'loading' : 'idle';
  holo.first.set(state, level(state, v), phrase);
}

for (const id of ['configurar-visual', 'configurar-central']) place($(id), ...SETTINGS);
const keys = document.querySelectorAll('.tecla');

// Where the mouse stops, measured on the window itself: a little inside the thing it points to
const stops = MOUSE.map(([, id]) => {
  let x = 0, y = 0, e = $('meu-' + id);
  const inside = [Math.min(e.offsetWidth * .5, 90), e.offsetHeight * .55];
  for (; e.offsetParent && !e.classList.contains('janela'); e = e.offsetParent) { x += e.offsetLeft; y += e.offsetTop; }
  return [SETTINGS[0] + (x + inside[0]) * SETTINGS[2], SETTINGS[1] + (y + inside[1]) * SETTINGS[2]];
});

function drawMyWay(t, v) {
  let [x, y] = MOUSE_FROM;
  MOUSE.forEach(([at], i) => { const way = ease((t - at + .45) / .45); x += (stops[i][0] - x) * way; y += (stops[i][1] - y) * way; });
  $('mouse').style.transform = `translate(${x}px,${y}px)`;
  // What the clicks did so far
  const done = MOUSE.filter(([at, , click]) => click && t > at + .08), tab = done.some(([, , click]) => click === 'aba');
  const last = done.at(-1), left = done.some(([, id]) => id === 'lado-esquerdo');
  $('configurar-visual').style.visibility = tab ? 'hidden' : ''; $('configurar-central').style.visibility = tab ? '' : 'hidden';
  for (const e of document.querySelectorAll('#do-seu-jeito .em-uso')) e.classList.remove('em-uso');
  $(last ? 'meu-' + last[1] : 'meu-aba-visual').classList.add('em-uso');
  chooseOption($('meu-lado-direito'), !left); chooseOption($('meu-lado-esquerdo'), left);
  holo.mine.canvas.style.left = (left ? LEFT_SIDE : HOLOGRAMS.mine[1]) - PAD + 'px';
  holo.mine.set('speaking', v);
}

function draw(t) {
  const v = speech(t), visible = {};
  for (const [id, a, b] of SCENES) if (t >= a && t < b) visible[id] = Math.min(a ? ease((t - a) / .35) : 1, b < END ? ease((b - t) / .3) : 1);
  for (const [id] of SCENES) { $(id).style.visibility = id in visible ? 'visible' : 'hidden'; $(id).style.opacity = visible[id] ?? 0; }
  drawSessions(t, v);
  holo.end.set('speaking', v * .8);
  keys.forEach((key, i) => key.classList.toggle('apertada', t > KEYS[i] && t < KEYS_UP));
  drawFirstTime(t, v);
  const state = current(HOLOGRAM_STATES, t)[1];
  holo.state.set(state, level(state, v));
  drawMyWay(t, v);
  $('pagina').firstElementChild.style.transform = `translateY(${-SCROLL_PAGE[1] * ease((t - SCROLL_PAGE[0]) / 1.4)}px)`;
}
window.step = t => { __tick(t * 1000); draw(t); };
step(0);
