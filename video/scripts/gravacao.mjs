// A narration that somebody recorded while playing the finished video, with a voice effect of their own: finds how late the
// recording is, sentence by sentence, and puts each one back in its place. Only the volume changes: no effect is added.
import { SCRIPT, run, stop } from './comum.mjs';

const RATE = 48000, STEP = 240;               // loudness curve: one value every 5 ms
const REACH = 3, NEAR = .15, AGREE = .03;     // seconds: how late it may be, how far a sentence may be from the rest, and how much they may differ

const decode = async (file, channels) => {
  const { stdout } = await run('ffmpeg', ['-v', 'error', '-i', file, '-vn', '-ar', RATE, '-ac', channels, '-f', 's16le', '-'].map(String));
  return new Int16Array(stdout.buffer.slice(stdout.byteOffset, stdout.byteOffset + stdout.length));
};
const curve = samples => Float64Array.from({ length: Math.floor(samples.length / STEP) }, (_, i) => {
  let sum = 0; for (let k = i * STEP; k < (i + 1) * STEP; k++) sum += (samples[k] / 32768) ** 2;
  return Math.log10(sum / STEP + 1e-6);
});

/** How late "b" is in relation to a stretch of "a", in seconds, and how much they look alike (0 to 1). */
function lateness(a, b, from, to, lowest, highest) {
  const steps = s => Math.round(s * RATE / STEP), likeness = shift => {
    let n = 0, x = 0, y = 0, xx = 0, yy = 0, xy = 0;
    for (let i = steps(from); i < steps(to); i++) { const p = a[i] ?? -6, q = b[i + shift] ?? -6; n++; x += p; y += q; xx += p * p; yy += q * q; xy += p * q; }
    return (n * xy - x * y) / Math.sqrt((n * xx - x * x) * (n * yy - y * y) || 1);
  };
  let best = [0, -1];
  for (let shift = steps(lowest); shift <= steps(highest); shift++) { const l = likeness(shift); if (l > best[1]) best = [shift, l]; }
  const [p, q, r] = [-1, 0, 1].map(d => likeness(best[0] + d)), part = p - 2 * q + r ? (p - r) / (p - 2 * q + r) / 2 : 0;
  return { late: (best[0] + part) * STEP / RATE, alike: best[1] };
}

/** reference: the narration as it is in the video that was playing. */
export async function placeRecording(reference, recording, file, duration) {
  const a = curve(await decode(reference, 1)), b = curve(await decode(recording, 1)), sound = await decode(recording, 2);
  const lines = SCRIPT.falas.map(f => ({ at: f.em, end: f.em + f.ate - f.de })), all = lateness(a, b, 0, duration, -REACH, REACH);
  if (all.alike < .5) stop(`A gravação não parece ser deste vídeo (semelhança ${all.alike.toFixed(2)})`);
  const mixed = new Float64Array(Math.round(duration * RATE) * 2), late = lines.map(l => lateness(a, b, l.at, l.end, all.late - NEAR, all.late + NEAR));
  const middle = late.map(l => l.late).sort((x, y) => x - y)[late.length >> 1];
  console.log(`Gravação: atraso de ${middle.toFixed(3)} s\n` + late.map((l, i) => `  fala ${i + 1}: ${l.late.toFixed(3)} s, semelhança ${l.alike.toFixed(2)}`).join('\n'));
  lines.forEach(({ at, end }, i) => {
    if (Math.abs(late[i].late - middle) > AGREE) stop(`A fala ${i + 1} está fora do lugar na gravação: escute esse trecho`);
    // The room of the effect goes on a little after the words
    const start = Math.max(0, at - .06), until = Math.min(end + .6, (lines[i + 1]?.at ?? duration) - .1), size = Math.round((until - start) * RATE), rise = .03 * RATE, fall = .25 * RATE;
    const source = Math.round((start + late[i].late) * RATE), target = Math.round(start * RATE);
    for (let k = 0; k < size; k++) for (const c of [0, 1]) mixed[(target + k) * 2 + c] += (sound[(source + k) * 2 + c] ?? 0) / 32768 * Math.min(1, k / rise, (size - k) / fall);
  });
  const raw = Buffer.from(Float32Array.from(mixed).buffer), input = ['-f', 'f32le', '-ar', RATE, '-ac', 2, '-i', '-'];
  const measured = await run('ffmpeg', ['-hide_banner', ...input, '-af', 'ebur128', '-f', 'null', '-'].map(String), { input: raw });
  const gain = -16 - +measured.stderr.slice(measured.stderr.lastIndexOf('Summary')).match(/I:\s+(\S+) LUFS/)[1];
  await run('ffmpeg', ['-v', 'error', '-y', ...input, '-af', `volume=${gain}dB,alimiter=limit=0.83:level=false:attack=2:release=50`, '-map_metadata', '-1', '-fflags', '+bitexact', file].map(String), { input: raw });
}
