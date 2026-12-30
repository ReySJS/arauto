// A new take of the narration with the same voice. Costs one request to the Gemini API, plus one to listen to it.
//   npm run narrar -- --tomada tomada-3               all the sentences
//   npm run narrar -- --tomada tomada-3 --fala 13     one sentence (the first is 1), with its neighbours, to keep the tone
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { OUT, SCRIPT, ffmpeg, inside, options, stop } from './comum.mjs';

const { tomada: take, fala: only } = options({ tomada: 1, fala: 1 }), { voz: voice, falas: lines } = SCRIPT, key = process.env[voice.chave];
if (!take) stop('Dê um nome novo à tomada: npm run narrar -- --tomada tomada-3');
if (!key) stop(`Falta a variável de ambiente ${voice.chave}`);
const file = inside('narracao', take + '.flac');
if (existsSync(file)) stop(`${take} já existe. Use outro nome, para não perder a anterior.`);
const n = only ? +only : 0;
if (only && !lines[n - 1]) stop(`Não existe a fala ${only}: são ${lines.length}`);
const text = (only ? lines.slice(Math.max(0, n - 2), n + 1) : lines).map(l => l.texto).join('\n\n');

async function ask(address, body) {
  const r = await fetch('https://generativelanguage.googleapis.com/v1beta/' + address, { method: 'POST', headers: { 'Content-Type': 'application/json', 'x-goog-api-key': key }, body: JSON.stringify(body) });
  const answer = await r.json().catch(() => null);
  if (!r.ok) stop(`O Gemini respondeu ${r.status}: ${answer?.error?.message ?? 'sem explicação'}`);
  return answer;
}

const spoken = await ask('interactions', {
  model: voice.modelo, response_format: { type: 'audio' }, generation_config: { speech_config: [{ voice: voice.voz }] },
  input: [{ type: 'user_input', content: [{ type: 'text', text, annotations: [{ type: 'speech_metadata', style: voice.estilo }] }] }],
});
const sound = spoken.steps?.filter(s => s.type === 'model_output').flatMap(s => s.content ?? []).filter(c => c.type === 'audio' && c.data).at(-1);
if (!sound) stop('A resposta veio sem áudio');
const wav = path.join(OUT, take + '.wav');
writeFileSync(wav, Buffer.from(sound.data, 'base64'));
await ffmpeg('-v', 'error', '-i', wav, '-map_metadata', '-1', '-fflags', '+bitexact', '-flags:a', '+bitexact', '-compression_level', 12, file);

// Where there is voice: the starting point for "de" and "ate". A very short stretch before a sentence is a breath: leave it out
const { stderr } = await ffmpeg('-i', file, '-af', 'silencedetect=noise=-38dB:d=0.2', '-f', 'null', '-');
const marks = [...stderr.matchAll(/silence_(start|end): (-?[\d.]+)/g)].map(m => [m[1], Math.max(0, +m[2])]);
let from = 0; const stretches = [];
for (const [kind, at] of marks) if (kind === 'end') from = at; else if (at > from) stretches.push([from, at]);
if (marks.at(-1)?.[0] !== 'start') stretches.push([from, +stderr.match(/Duration: 00:(\d\d):([\d.]+)/).slice(1).reduce((m, s) => m * 60 + +s)]);
console.log(`${take}: trechos com voz, em segundos\n` + stretches.map(([a, b]) => `  ${a.toFixed(3)} a ${b.toFixed(3)}${b - a < .3 ? '   (respiração?)' : ''}`).join('\n'));

const heard = await ask(`models/${voice.ouvinte}:generateContent`, { generationConfig: { temperature: 0 }, contents: [{ role: 'user', parts: [
  { inline_data: { mime_type: 'audio/wav', data: readFileSync(wav).toString('base64') } },
  { text: 'Transcreva literalmente, uma frase por linha, com início e fim em segundos. Depois aponte palavra trocada, corte, clique ou entonação estranha. Curto.' }] }] });
console.log('\nO que se ouve:\n' + heard.candidates[0].content.parts.map(p => p.text ?? '').join(''));
