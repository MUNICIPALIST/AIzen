import { defineConfig } from 'astro/config';

export default defineConfig({
  site: 'https://aizen.jeanark.dev',
  i18n: { locales: ['en', 'ru'], defaultLocale: 'en' },
  // Папки не должны спорить с файлами игры на том же адресе (GrimSpire.zip, latest.json).
  build: { assets: 'site-assets' },
});
