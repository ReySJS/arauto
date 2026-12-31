// Draws the top of the project page from README.md, in the look of the approved video:  npm run pagina
import { chromium } from 'playwright';
import { marked } from 'marked';
import { readFileSync, writeFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';
import path from 'node:path';
import { BROWSER, HERE, OUT, inside, options } from './comum.mjs';

const { saida: file = inside('imagens', 'pagina.png') } = options({ saida: 1 }), root = path.dirname(HERE), fonts = pathToFileURL(inside('fontes'));
const html = `<!DOCTYPE html><meta charset="utf-8"><base href="${pathToFileURL(root)}/"><style>
@font-face{font-family:Noto;font-weight:400;src:url(${fonts}/noto-sans-latin-400-normal.woff2)}@font-face{font-family:Noto;font-weight:700;src:url(${fonts}/noto-sans-latin-700-normal.woff2)}
*{box-sizing:border-box}body{margin:0;width:1260px;font:400 23px/35px Noto;color:#1f2328;background:#fff}
header{height:78px;padding:0 44px;font-size:24px;line-height:78px;background:#f6f8fa;border-bottom:1px solid #d1d9e0}a{color:#0969da;text-decoration:none}header b,strong{font-weight:700}
main{padding:66px 44px}h1{font:700 44px/56px Noto;margin:0 0 31px;padding-bottom:16px;border-bottom:1px solid #d1d9e0}h2{font:700 33px/1.25 Noto;margin:33px 0 22px;padding-bottom:10px;border-bottom:1px solid #d1d9e0}
p,ul,ol{margin:0 0 23px}img{max-width:100%}code{font-size:85%;background:#eff1f3;border-radius:6px;padding:.2em .4em}</style>
<header>ReySJS / <a><b>arauto</b></a></header><main>${marked.parse(readFileSync(path.join(root, 'README.md'), 'utf8'))}</main>`;
const page = path.join(OUT, 'pagina.html'), browser = await chromium.launch(BROWSER);
writeFileSync(page, html);
try {
  const tab = await browser.newPage({ viewport: { width: 1260, height: 900 } });
  await tab.goto(pathToFileURL(page).href);
  await tab.evaluate(() => Promise.all([...document.fonts].map(f => f.load())));
  await tab.screenshot({ path: file });
} finally { await browser.close(); }
console.log('Página:', file);
