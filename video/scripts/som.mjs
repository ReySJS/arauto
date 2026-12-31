// Puts each sentence of the takes in its place, gives the voice its light electronic layer, evens the volume and writes the captions.
import { existsSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { OUT, SCRIPT, VIDEO, ffmpeg, inside, run } from './comum.mjs';

const RATE = 48000;
export const takeFile = name => ['flac', 'wav'].map(kind => inside('narracao', `${name}.${kind}`)).find(existsSync);
export const missingTakes = () => [...new Set(SCRIPT.falas.map(f => f.tomada))].filter(name => !takeFile(name));

// The voice: rumble out and gentle compression. Beside it, a quiet copy without lows and highs, with chorus and a very
// short echo. The pitch is never touched. This is what makes the voice "C leve"; keep it as it is.
const VOICE = '[0:a]highpass=f=75,acompressor=threshold=-20dB:ratio=2.5:attack=8:release=120:makeup=2,asplit=2[d][e];'
  + '[e]highpass=f=350,lowpass=f=6500,chorus=1:0.9:11|17:0.5|0.4:0.6|0.9:1.2|1.6,aecho=1:0.9:7|13:0.3|0.2,volume=0.28[w];'
  + '[d][w]amix=inputs=2:normalize=0,treble=g=1:f=6000,aformat=channel_layouts=stereo,';
const LOUDNESS = 'loudnorm=I=-16:TP=-1.5:LRA=11';

function wav(samples) {
  const head = Buffer.alloc(44), data = Buffer.from(samples.buffer);
  head.write('RIFF'); head.writeUInt32LE(36 + data.length, 4); head.write('WAVEfmt ', 8); head.writeUInt32LE(16, 16); head.writeUInt16LE(1, 20); head.writeUInt16LE(1, 22);
  head.writeUInt32LE(RATE, 24); head.writeUInt32LE(RATE * 2, 28); head.writeUInt16LE(2, 32); head.writeUInt16LE(16, 34); head.write('data', 36); head.writeUInt32LE(data.length, 40);
  return Buffer.concat([head, data]);
}

export async function mixNarration(file) {
  const takes = {}, mixed = new Float64Array(Math.round(VIDEO.duracao * RATE));
  for (const { tomada, de, ate, em } of SCRIPT.falas) {
    takes[tomada] ??= await run('ffmpeg', ['-v', 'error', '-i', takeFile(tomada), '-ar', String(RATE), '-ac', '1', '-f', 's16le', '-'])
      .then(({ stdout }) => new Int16Array(stdout.buffer.slice(stdout.byteOffset, stdout.byteOffset + stdout.length)));
    // 0.08 s before and 0.15 s after the words, with a short fade on each side
    const before = Math.min(.08, de), cut = Float64Array.from(takes[tomada].subarray(Math.round((de - before) * RATE), Math.round((ate + .15) * RATE)), x => x / 32768);
    const rise = Math.round(.03 * RATE), fall = Math.round(.08 * RATE), start = Math.round((em - before) * RATE);
    if (before) for (let i = 0; i < rise; i++) cut[i] *= i / (rise - 1);
    for (let i = 0; i < fall; i++) cut[cut.length - fall + i] *= 1 - i / (fall - 1);
    cut.forEach((x, i) => { if (start + i < mixed.length) mixed[start + i] += x; });
  }
  const raw = path.join(OUT, 'narracao-crua.wav');
  writeFileSync(raw, wav(Int16Array.from(mixed, x => Math.max(-1, Math.min(1, x)) * 32767)));
  // Two passes: the first one measures, the second one moves the whole narration by the same amount
  const { stderr } = await ffmpeg('-i', raw, '-filter_complex', `${VOICE}${LOUDNESS}:print_format=json`, '-f', 'null', '-');
  const m = JSON.parse(stderr.match(/\{[^{}]*\}/g).at(-1));
  await ffmpeg('-v', 'error', '-i', raw, '-filter_complex', `${VOICE}${LOUDNESS}:linear=true:measured_I=${m.input_i}:measured_TP=${m.input_tp}:measured_LRA=${m.input_lra}`
    + `:measured_thresh=${m.input_thresh}:offset=${m.target_offset},aresample=${RATE}`, '-t', VIDEO.duracao, '-map_metadata', '-1', '-fflags', '+bitexact', file);
}

/** Captions follow the sentences: they start with the words and stay a little after them. */
export function captionTimes() {
  const all = SCRIPT.falas.flatMap(f => f.legendas.map(c => ({ from: f.em + c.de - f.de, end: f.em + c.ate - f.de, text: c.texto })));
  return all.map(({ from, end, text }, i) => ({ from, text, to: Math.min(Math.max(end + .35, from + 1.2), i + 1 < all.length ? all[i + 1].from - .04 : VIDEO.duracao - .1) }));
}
export function writeCaptions(file) {
  const stamp = s => { const ms = Math.round(s * 1000), two = n => String(n).padStart(2, '0'); return `00:${two(Math.floor(ms / 60000))}:${two(Math.floor(ms / 1000) % 60)},${String(ms % 1000).padStart(3, '0')}`; };
  writeFileSync(file, captionTimes().map(({ from, to, text }, i) => `${i + 1}\n${stamp(from)} --> ${stamp(to)}\n${text}\n`).join('\n'));
}
