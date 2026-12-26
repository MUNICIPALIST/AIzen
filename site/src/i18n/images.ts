// Картинки по имени файла: worlds/snow.webp → pics('worlds').snow
import type { ImageMetadata } from 'astro';
const all = import.meta.glob<{ default: ImageMetadata }>('../assets/**/*.webp', { eager: true });
export const pics = (folder: string): Record<string, ImageMetadata> =>
  Object.fromEntries(Object.entries(all).filter(([p]) => p.includes(`/${folder}/`))
    .map(([p, m]) => [p.split('/').pop()!.replace('.webp', ''), m.default]));
export const fill = (text: string, data: Record<string, string | number>) =>
  text.replace(/\{(\w+)\}/g, (_, k) => String(data[k] ?? ''));
