// Собирает из векторного логотипа (assets/brand) всё остальное: icon.png и icon.ico игры,
// заставку Godot, значки сайта и картинку для ссылок. Запуск из папки site: node icon.mjs
import sharp from 'sharp';
import { readFileSync, writeFileSync } from 'node:fs';
const brand = '../assets/brand/';
const icon = readFileSync(brand + 'icon.svg');
const word = readFileSync(brand + 'wordmark.svg');
const mark = readFileSync(brand + 'mark.svg');
// В мелких значках одна широкая рана вместо трёх и острее углы: так буква читается.
const small = readFileSync(brand + 'icon_small.svg');
const square = Buffer.from(icon.toString().replace('rx="112"', 'rx="0"'));
const draw = (svg, size) => sharp(svg, { density: Math.max(72, size / 512 * 72 * 2) }).resize(size).png().toBuffer();
writeFileSync('../icon.png', await draw(icon, 512));
writeFileSync('public/favicon.png', await draw(small, 64));
writeFileSync('public/apple-touch-icon.png', await draw(square, 180));
writeFileSync('src/assets/wordmark.svg', word);
writeFileSync('src/assets/mark.svg', mark);
const logo = await sharp(word, { density: 144 }).resize(760).png().toBuffer();
const sign = await sharp(mark, { density: 300 }).resize({ height: 380 }).png().toBuffer();
await sharp({ create: { width: 1920, height: 1080, channels: 3, background: '#0a0a0b' } })
  .composite([{ input: sign, left: 812, top: 280 }, { input: logo, left: 580, top: 720 }]).png().toFile(brand + 'splash.png');
// Знак для флагов и нашивок: белый на прозрачном, с полями, чтобы края не цеплялись.
await sharp(mark, { density: 300 }).resize({ height: 288 }).extend({ top: 16, bottom: 16, left: 14, right: 14, background: '#ffffff00' })
  .resize(256, 320, { fit: 'contain', background: '#ffffff00' }).png().toFile(brand + 'emblem.png');
// Картинка, которую показывают мессенджеры под ссылкой на сайт.
const shade = Buffer.from('<svg xmlns="http://www.w3.org/2000/svg" width="1200" height="630"><linearGradient id="g"><stop offset="0" stop-opacity=".8"/><stop offset=".75" stop-opacity="0"/></linearGradient><rect width="1200" height="630" fill="url(#g)"/></svg>');
await sharp('src/assets/worlds/desert.webp').resize(1200, 630, { fit: 'cover' }).composite([
  { input: shade },
  { input: await sharp(mark, { density: 300 }).resize({ height: 230 }).png().toBuffer(), left: 80, top: 150 },
  { input: await sharp(word, { density: 144 }).resize(540).png().toBuffer(), left: 80, top: 415 },
]).jpeg({ quality: 86 }).toFile('public/share.jpg');
const sizes = [16, 24, 32, 48, 64, 128, 256];
const pics = await Promise.all(sizes.map((s) => draw(s > 48 ? icon : small, s)));
const head = Buffer.alloc(6 + 16 * sizes.length);
head.writeUInt16LE(1, 2); head.writeUInt16LE(sizes.length, 4);
let at = head.length;
pics.forEach((p, i) => {
  const o = 6 + 16 * i;
  head.writeUInt8(sizes[i] % 256, o); head.writeUInt8(sizes[i] % 256, o + 1);
  head.writeUInt16LE(1, o + 4); head.writeUInt16LE(32, o + 6);
  head.writeUInt32LE(p.length, o + 8); head.writeUInt32LE(at, o + 12); at += p.length;
});
writeFileSync('../icon.ico', Buffer.concat([head, ...pics]));
