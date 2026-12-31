// Shared by the scripts: folders, settings and calls to ffmpeg.
import { spawn } from 'node:child_process';
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath, pathToFileURL } from 'node:url';
import path from 'node:path';

export const HERE = path.dirname(path.dirname(fileURLToPath(import.meta.url)));
export const OUT = path.join(HERE, 'saida');
for (const folder of [OUT, path.join(HERE, 'narracao')]) mkdirSync(folder, { recursive: true });
export const inside = (...parts) => path.join(HERE, ...parts);
export const readJson = name => JSON.parse(readFileSync(inside(name), 'utf8'));
export const VIDEO = readJson('video.json');
export const SCRIPT = readJson('roteiro.json');
export const BROWSER = process.env.CHROMIUM ? { executablePath: process.env.CHROMIUM } : {};

export function stop(message) { console.error(message); process.exit(1); }

/** Runs a program without a shell and gives back what it wrote. */
export function run(program, args, { input } = {}) {
  return new Promise((ok, fail) => {
    const p = spawn(program, args, { stdio: [input ? 'pipe' : 'ignore', 'pipe', 'pipe'] }), out = [], err = [];
    p.stdout.on('data', d => out.push(d)); p.stderr.on('data', d => err.push(d));
    p.on('error', e => fail(e.code === 'ENOENT' ? new Error(`Falta o programa ${program}`) : e));
    p.on('close', code => { const stderr = Buffer.concat(err).toString(); code ? fail(new Error(`${program} falhou:\n${stderr.slice(-2000)}`)) : ok({ stdout: Buffer.concat(out), stderr }); });
    if (input) p.stdin.end(input);
  });
}
export const ffmpeg = (...args) => run('ffmpeg', ['-hide_banner', '-nostdin', '-y', ...args.map(String)]);

/** "--nome valor" and "--marca" from the command line. */
export function options(names) {
  const found = {}, args = process.argv.slice(2);
  while (args.length) {
    const name = args.shift().replace(/^--/, '');
    if (!(name in names)) stop(`Opção desconhecida: --${name}. Opções: ${Object.keys(names).map(n => '--' + n).join(', ')}`);
    found[name] = names[name] ? args.shift() ?? stop(`Falta o valor de --${name}`) : true;
  }
  return found;
}

/** The page of the scenes, with the settings and the program's own hologram inside. */
export function buildPage() {
  const source = path.resolve(HERE, VIDEO.holograma);
  if (!existsSync(source)) stop(`Não achei o holograma do programa em ${source}`);
  const drawing = readFileSync(source, 'utf8').match(/<script>([\s\S]*)<\/script>/)?.[1].split('const holo = createCapsule')[0];
  if (!drawing?.includes('function createCapsule')) stop('O holograma do programa mudou de estrutura: ajuste buildPage em scripts/comum.mjs');
  const colors = Object.entries(VIDEO.cores).map(([name, value]) => `--${name}:${value}`).join(';');
  const page = readFileSync(inside('cena', 'cena.html'), 'utf8')
    .replace('<meta charset="utf-8">', () => `<meta charset="utf-8"><base href="${pathToFileURL(inside('cena'))}/">`)
    .replace('<!--CORES-->', () => `<style>:root{${colors}}</style><script>const VIDEO=${JSON.stringify(VIDEO)}</script>`)
    .replace('<!--HOLOGRAMA-->', () => `<script>${drawing}</script>`);
  const file = path.join(OUT, 'cena-montada.html');
  writeFileSync(file, page);
  return pathToFileURL(file).href;
}

/** Opens the scenes stopped at the start, with every font ready. */
export async function openScenes(browser, address) {
  const page = await browser.newPage({ viewport: { width: 1920, height: 1080 } }), problems = [];
  page.on('pageerror', e => problems.push(e.message));
  page.on('requestfailed', r => problems.push('Não abriu: ' + r.url()));
  await page.addInitScript({ path: inside('cena', 'relogio.js') });
  await page.goto(address);
  // The canvas does not wait for a font, so all of them are loaded before the first frame
  await page.evaluate(() => Promise.all([...document.fonts].map(f => f.load())));
  if (problems.length) throw new Error(problems.join('\n'));
  return page;
}

export const clock = s => `${Math.floor(s / 60)}:${(s % 60).toFixed(1).padStart(4, '0')}`;
