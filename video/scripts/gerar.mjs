// The whole video with one command: checks, picture, narration, captions and final file.
//   npm run gerar                                  uses the takes in narracao/
//   npm run gerar -- --som-de video-aprovado.mp4   keeps the sound of a finished video, when only the picture changes
//   npm run gerar -- --voz gravacao.wav           the narration recorded while playing the video, with a voice effect
//   npm run gerar -- --mudo                        picture only, to try the scenes
import { existsSync, rmSync, statSync, readdirSync } from 'node:fs';
import path from 'node:path';
import { OUT, VIDEO, clock, ffmpeg, options, run, stop } from './comum.mjs';
import { checkTimes } from './conferir.mjs';
import { placeRecording } from './gravacao.mjs';
import { missingTakes, mixNarration, writeCaptions } from './som.mjs';
import { renderVideo } from './imagem.mjs';

const { 'som-de': soundFrom, voz: recording, mudo: silent, nome: name = 'arauto' } = options({ 'som-de': 1, voz: 1, mudo: 0, nome: 1 });
const missing = missingTakes();
for (const f of [soundFrom, recording]) if (f && !existsSync(f)) stop(`Não achei ${f}`);
if (!silent && !soundFrom && missing.length) stop(`Falta em narracao/: ${missing.join(', ')}. Veja "Narração" no LEIA-ME.md, ou use --som-de ou --mudo.`);
const problems = checkTimes();
if (problems.length) stop('Acerte antes de gerar:\n- ' + problems.join('\n- '));

const picture = path.join(OUT, 'sem-som.mp4'), sound = path.join(OUT, 'narracao.wav'), voice = recording ? path.join(OUT, 'narracao-gravada.wav') : sound, final = path.join(OUT, `${name}.mp4`), begin = Date.now();
console.log('Desenhando as cenas...');
await Promise.all([renderVideo(picture), silent || soundFrom ? null : mixNarration(sound).then(() => recording && placeRecording(sound, recording, voice, VIDEO.duracao))]);
const audio = silent ? [] : ['-i', soundFrom ?? voice], codec = silent ? [] : ['-map', '1:a', ...(soundFrom ? ['-c:a', 'copy'] : ['-c:a', 'aac', '-b:a', '192k'])];
await ffmpeg('-v', 'error', '-i', picture, ...audio, '-map', '0:v', '-c:v', 'copy', ...codec, '-movflags', '+faststart', '-map_metadata', '-1', '-fflags', '+bitexact', final);
writeCaptions(path.join(OUT, `${name}.srt`));
for (const f of readdirSync(OUT)) if (/^(parte-\d+\.mp4|partes\.txt|sem-som\.mp4|narracao-crua\.wav)$/.test(f)) rmSync(path.join(OUT, f));

const frames = +(await run('ffprobe', ['-v', 'error', '-select_streams', 'v', '-count_packets', '-show_entries', 'stream=nb_read_packets', '-of', 'csv=p=0', final])).stdout;
if (frames !== Math.round(VIDEO.duracao * VIDEO.quadrosPorSegundo)) stop(`O vídeo saiu com ${frames} quadros`);
console.log(`Pronto em ${Math.round((Date.now() - begin) / 1000)} s: ${final} (${clock(VIDEO.duracao)}, ${frames} quadros, ${(statSync(final).size / 1e6).toFixed(1)} MB)`);
if (!silent) {
  const { stderr } = await ffmpeg('-i', final, '-map', '0:a', '-af', 'ebur128=peak=true', '-f', 'null', '-'), end = stderr.slice(stderr.lastIndexOf('Summary'));
  console.log(`Som: ${end.match(/I:\s+(\S+) LUFS/)[1]} LUFS (alvo -16), pico ${end.match(/Peak:\s+(\S+) dBFS/)[1]} dBFS`);
}
