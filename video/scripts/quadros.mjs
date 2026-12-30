// Frames of chosen instants, to look at a scene without rendering the video:  npm run quadros -- --em 20.5,67,72
import { mkdirSync } from 'node:fs';
import { inside, OUT, options, stop } from './comum.mjs';
import { renderFrames } from './imagem.mjs';
import path from 'node:path';

const { em: at, pasta: folder = path.join(OUT, 'quadros') } = options({ em: 1, pasta: 1 });
if (!at) stop('Diga os instantes em segundos: npm run quadros -- --em 20.5,67');
mkdirSync(folder, { recursive: true });
(await renderFrames(at.split(',').map(Number), folder)).forEach(f => console.log(path.relative(inside(), f)));
