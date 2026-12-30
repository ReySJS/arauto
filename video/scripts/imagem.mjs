// Draws the video without sound: pieces rendered at the same time and joined without encoding again.
import { chromium } from 'playwright';
import { spawn } from 'node:child_process';
import { availableParallelism } from 'node:os';
import { writeFileSync } from 'node:fs';
import path from 'node:path';
import { BROWSER, OUT, VIDEO, buildPage, ffmpeg, openScenes } from './comum.mjs';

const FPS = VIDEO.quadrosPorSegundo;

async function renderPiece(browser, address, file, from, to) {
  const page = await openScenes(browser, address);
  const encoder = spawn('ffmpeg', ['-v', 'error', '-y', '-f', 'image2pipe', '-framerate', String(FPS), '-c:v', 'mjpeg', '-i', '-',
    '-c:v', 'libx264', '-preset', 'slow', '-crf', '19', '-pix_fmt', 'yuv420p', '-map_metadata', '-1', '-fflags', '+bitexact', file], { stdio: ['pipe', 'inherit', 'inherit'] });
  const done = new Promise((ok, fail) => { encoder.on('error', fail); encoder.on('close', code => code ? fail(new Error('O ffmpeg parou')) : ok()); });
  // Frames before the piece only move the clock, so every piece sees the same story
  await page.evaluate(([n, fps]) => { for (let i = 0; i < n; i++) step(i / fps); }, [from, FPS]);
  for (let i = from; i < to; i++) {
    await page.evaluate(t => step(t), i / FPS);
    const frame = await page.screenshot({ type: 'jpeg', quality: 97 });
    if (!encoder.stdin.write(frame)) await new Promise(ok => encoder.stdin.once('drain', ok));
  }
  encoder.stdin.end();
  await done;
  await page.close();
}

export async function renderVideo(file) {
  const total = Math.round(VIDEO.duracao * FPS), pieces = Math.max(1, Math.min(8, availableParallelism())), address = buildPage(), browser = await chromium.launch(BROWSER);
  try {
    const cuts = Array.from({ length: pieces + 1 }, (_, i) => Math.round(total * i / pieces));
    const names = cuts.slice(1).map((_, i) => path.join(OUT, `parte-${i}.mp4`));
    await Promise.all(names.map((name, i) => renderPiece(browser, address, name, cuts[i], cuts[i + 1])));
    const list = path.join(OUT, 'partes.txt');
    writeFileSync(list, names.map(n => `file '${path.basename(n)}'\n`).join(''));
    await ffmpeg('-v', 'error', '-f', 'concat', '-i', list, '-c', 'copy', '-map_metadata', '-1', '-fflags', '+bitexact', file);
  } finally { await browser.close(); }
}

/** Single frames, as PNG, to look at while a scene is being changed. */
export async function renderFrames(times, folder) {
  const address = buildPage(), browser = await chromium.launch(BROWSER), files = [];
  try {
    const page = await openScenes(browser, address), wanted = times.map(t => Math.min(Math.round(t * FPS), Math.round(VIDEO.duracao * FPS) - 1)).sort((a, b) => a - b);
    let next = 0;
    for (const frame of wanted) {
      await page.evaluate(([a, b, fps]) => { for (let i = a; i <= b; i++) step(i / fps); }, [next, frame, FPS]);
      next = frame + 1;
      const file = path.join(folder, `quadro-${(frame / FPS).toFixed(2).padStart(5, '0')}.png`);
      await page.screenshot({ path: file });
      files.push(file);
    }
  } finally { await browser.close(); }
  return files;
}
