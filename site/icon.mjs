// Собирает icon.png и icon.ico игры и значки сайта из одной большой картинки:
// node icon.mjs путь/к/картинке.png
import sharp from 'sharp';
import { writeFileSync } from 'node:fs';
const src = process.argv[2];
const big = await sharp(src).png().toBuffer();
await sharp(big).resize(512).png().toFile('../icon.png');
await sharp(big).resize(180).flatten({ background: '#8a3f0c' }).png().toFile('public/apple-touch-icon.png');
await sharp(big).resize(64).png().toFile('public/favicon.png');
// В мелких значках видно только шлем: так он читается.
const helmet = await sharp(big).extract({ left: 130, top: 100, width: 760, height: 760 }).toBuffer();
const mask = (s) => Buffer.from(`<svg width="${s}" height="${s}"><rect width="${s}" height="${s}" rx="${s * 0.18}"/></svg>`);
const sizes = [16, 24, 32, 48, 64, 128, 256];
const pics = await Promise.all(sizes.map((s) => s > 48 ? sharp(big).resize(s).png().toBuffer()
  : sharp(helmet).resize(s).composite([{ input: mask(s), blend: 'dest-in' }]).png().toBuffer()));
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
