// Says where two videos differ, frame by frame, and if the sound is the same:  npm run comparar -- --este a.mp4 --com b.mp4
import path from 'node:path';
import { readFileSync } from 'node:fs';
import { OUT, VIDEO, clock, ffmpeg, options, run, stop } from './comum.mjs';

const { este: one, com: other, nota = 40 } = options({ este: 1, com: 1, nota: 1 });
if (!one || !other) stop('Diga os dois vídeos: --este a.mp4 --com b.mp4');
const log = path.join(OUT, 'diferenca.txt');
await ffmpeg('-v', 'error', '-i', one, '-i', other, '-filter_complex', `[0:v][1:v]psnr=stats_file=${log.replace(/[\\:]/g, '\\$&')}`, '-an', '-f', 'null', '-');
// PSNR: above 40 dB two frames look the same; below 30 the difference is easy to see
const notes = readFileSync(log, 'utf8').trim().split('\n').map(l => { const v = l.match(/psnr_avg:(\S+)/)[1]; return v === 'inf' ? 99 : +v; });
const spans = [];
notes.forEach((v, i) => { if (v >= +nota) return; const last = spans.at(-1); if (last && i - last.to <= 6) { last.to = i; last.worst = Math.min(last.worst, v); } else spans.push({ from: i, to: i, worst: v }); });
const at = i => clock(i / VIDEO.quadrosPorSegundo), sorted = [...notes].sort((a, b) => a - b);
console.log(`Imagem: ${notes.length} quadros, pior ${sorted[0].toFixed(1)} dB, mediana ${sorted[sorted.length >> 1].toFixed(1)} dB`);
console.log(spans.length ? spans.map(s => `  difere de ${at(s.from)} a ${at(s.to)} (pior ${s.worst.toFixed(1)} dB)`).join('\n') : `  nenhum quadro abaixo de ${nota} dB`);
// Sound: how far below the voice the difference is, second by second
const sound = file => run('ffmpeg', ['-v', 'error', '-i', file, '-map', '0:a:0', '-ac', '1', '-ar', '48000', '-f', 's16le', '-'])
  .then(({ stdout: b }) => new Int16Array(b.buffer.slice(b.byteOffset, b.byteOffset + b.length)), () => null);
const [a, b] = await Promise.all([sound(one), sound(other)]);
if (!a || !b) console.log(a || b ? 'Som: só um dos vídeos tem' : 'Som: nenhum dos vídeos tem');
else {
  const far = [];
  for (let s = 0; s * 48000 < Math.max(a.length, b.length); s++) {
    let sum = 0;
    for (let i = s * 48000; i < (s + 1) * 48000; i++) sum += ((a[i] ?? 0) - (b[i] ?? 0)) ** 2;
    // -50 dBFS: well under what is heard next to a voice at -16 LUFS
    if (Math.sqrt(sum / 48000) / 32768 > 10 ** (-50 / 20)) far.push(clock(s));
  }
  console.log(far.length ? `Som: difere em ${far.join(', ')}` : 'Som: nenhuma diferença que se ouça');
}
