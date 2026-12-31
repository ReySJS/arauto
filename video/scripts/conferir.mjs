// What could go unnoticed: times that do not fit and texts that are no longer in the program.   npm run conferir
import { readFileSync, readdirSync } from 'node:fs';
import { pathToFileURL } from 'node:url';
import path from 'node:path';
import vm from 'node:vm';
import { HERE, SCRIPT, VIDEO, inside, run } from './comum.mjs';
import { captionTimes } from './som.mjs';

const ROOT = path.dirname(HERE);
const times = vm.runInNewContext(readFileSync(inside('cena', 'tempos.js'), 'utf8') + ';({SCENES, SESSIONS, BUBBLES, CAPTIONS, PHRASES})');

export function checkTimes() {
  const bad = [], { SCENES, SESSIONS, CAPTIONS } = times;
  if (SCENES[0][1] !== 0 || SCENES.at(-1)[2] !== VIDEO.duracao) bad.push(`As cenas vão de ${SCENES[0][1]} a ${SCENES.at(-1)[2]} s, e o vídeo dura ${VIDEO.duracao} s (video.json)`);
  SCENES.forEach(([id, a, b], i) => { if (b <= a || i && a !== SCENES[i - 1][2]) bad.push(`Cena ${id}: começa em ${a} s e deveria começar onde a anterior termina`); });
  CAPTIONS.forEach(([a, b, words], i) => { if (b <= a || i && a < CAPTIONS[i - 1][1]) bad.push(`Legenda na tela "${words}" entra antes de a anterior sair`); });
  for (const s of SESSIONS) if (s.states.some(([, , tone]) => !VIDEO.cores[tone])) bad.push(`Sessão ${s.name}: cor que não existe em video.json`);
  SCRIPT.falas.forEach((f, i) => {
    const end = f.em + f.ate - f.de, next = SCRIPT.falas[i + 1]?.em ?? VIDEO.duracao;
    if (f.ate <= f.de || end + .15 > next) bad.push(`A fala "${f.texto.slice(0, 40)}..." termina em ${end.toFixed(2)} s, e a próxima começa em ${next} s`);
    const words = s => s.replace(/\s+/g, ' ').trim();
    if (words(f.legendas.map(c => c.texto).join(' ')) !== words(f.texto)) bad.push(`A legenda não diz o mesmo que a fala "${f.texto.slice(0, 40)}..."`);
  });
  captionTimes().forEach(({ from, to, text }) => { if (to - from < .5) bad.push(`Legenda curta demais (${(to - from).toFixed(2)} s): ${text}`); });
  return bad;
}

/** Words shown as if they were the program's, that its source code no longer has. */
export function textsNotInProgram() {
  const code = readdirSync(path.join(ROOT, 'app')).filter(f => f.endsWith('.ahk')).map(f => readFileSync(path.join(ROOT, 'app', f), 'utf8')).join('\n');
  const flat = code.replaceAll('`"', '\u0001').replaceAll('`n', ' ').replace(/"\s*\.?\s*ProductName\s*\.?\s*"/g, 'Arauto').replace(/"\s*\.?\s*ProductName\b/g, 'Arauto"')
    .replace(/"\s*\.\s*"/g, '').replaceAll('\u0001', '"').replace(/\s+/g, ' ');
  const source = readFileSync(inside('cena', 'janelas.js'), 'utf8'), shown = [];
  for (const [, words] of source.matchAll(/'((?:[^'\\]|\\.)*[a-zçãéí]{3}(?:[^'\\]|\\.)*)'/g)) if (/^[A-ZÂÉ]/.test(words)) shown.push(words.replaceAll('<br>', ' '));
  const invented = new Set(['Responda em frases curtas. Avise quando uma tarefa terminar.']);   // what the person would type
  return [...new Set([...shown, ...times.PHRASES.map(p => p[1])])].filter(w => w && !invented.has(w) && !flat.includes(w));
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  const bad = checkTimes(), gone = textsNotInProgram(), { retrata: version, olhar: files } = VIDEO.programa;
  console.log(bad.length ? 'Tempos:\n- ' + bad.join('\n- ') : 'Tempos: ok');
  console.log(gone.length ? 'Textos do vídeo que o programa não tem mais:\n- ' + gone.join('\n- ') : 'Textos do vídeo: todos existem no programa');
  const changed = await run('git', ['-C', ROOT, 'diff', '--stat', version, '--', ...files]).then(r => r.stdout.toString().trim(), () => null);
  console.log(changed === null ? `Não achei a versão ${version} no git (rode "git fetch --tags") para dizer o que mudou no programa`
    : changed ? `Mudou no programa desde a ${version}, que é a do vídeo; veja se aparece nas cenas:\n${changed}` : `Nada mudou no programa desde a ${version}`);
  process.exitCode = bad.length ? 1 : 0;
}
