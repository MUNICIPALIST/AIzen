// Собирает из векторного логотипа (assets/brand) всё остальное: icon.png и icon.ico игры,
// заставку Godot и значки сайта. Запуск из папки site: node icon.mjs
import sharp from 'sharp';
import { readFileSync, writeFileSync } from 'node:fs';
const brand = '../assets/brand/';
const icon = readFileSync(brand + 'icon.svg');
const word = readFileSync(brand + 'wordmark.svg');
// В мелких значках буква крупнее, а углы острее: так она читается.
const mark = (rx, scale) => Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512"><rect width="512" height="512" rx="${rx}" fill="#fff"/><g fill="#0d0d0f" transform="translate(${256 - 109 * scale} ${256 - 100 * scale}) scale(${scale})"><path d="M0 200L84 0H134L50 200Z"/><path d="M141 16.7L218 200H166L115 78.6Z"/></g></svg>`);
const draw = (svg, size) => sharp(svg, { density: Math.max(72, size / 512 * 72 * 2) }).resize(size).png().toBuffer();
writeFileSync('../icon.png', await draw(icon, 512));
writeFileSync('public/favicon.png', await draw(mark(96, 1.75), 64));
writeFileSync('public/apple-touch-icon.png', await draw(mark(0, 1.42), 180));
writeFileSync('src/assets/wordmark.svg', word);
const logo = await sharp(word, { density: 144 }).resize(560).png().toBuffer();
await sharp({ create: { width: 1920, height: 1080, channels: 3, background: '#0a0a0b' } })
  .composite([{ input: logo }]).png().toFile(brand + 'splash.png');
const sizes = [16, 24, 32, 48, 64, 128, 256];
const pics = await Promise.all(sizes.map((s) => draw(s > 48 ? icon : mark(72, 1.95), s)));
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
