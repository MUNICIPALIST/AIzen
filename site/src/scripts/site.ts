const all = <T extends HTMLElement>(q: string, from: ParentNode = document) => [...from.querySelectorAll<T>(q)];
const root = document.documentElement;

/** Группа кнопок, из которых нажата одна. */
function choose(attr: string, act: (id: string) => void) {
  const buttons = all(`[${attr}]`);
  buttons.forEach((b) => b.addEventListener('click', () => {
    buttons.forEach((x) => x.setAttribute('aria-pressed', String(x === b)));
    act(b.getAttribute(attr)!);
  }));
}

// Мир меняет картинку и цвета всей страницы.
choose('data-world-pick', (id) => {
  root.dataset.world = id;
  all('[data-view]').forEach((v) => v.classList.toggle('on', v.dataset.view === id));
});
choose('data-role-pick', (id) => { document.querySelector<HTMLElement>('.screen')!.dataset.role = id; });
choose('data-fighter-pick', (id) => {
  document.querySelector<HTMLElement>('.fighters')!.dataset.fighter = id;
  all('[data-who]').forEach((v) => v.classList.toggle('on', v.dataset.who === id));
});
// Остальные миры и бойцы догружаются, когда страница уже готова.
addEventListener('load', () => setTimeout(() => {
  all<HTMLImageElement>('.views img, .figure img').forEach((i) => { i.loading = 'eager'; });
}, 600));

all('[data-lang]').forEach((a) => a.addEventListener('click', () => {
  try { localStorage.setItem('lang', a.dataset.lang!); } catch { /* приватный режим */ }
}));

const burger = document.querySelector<HTMLElement>('.burger')!;
const setMenu = (open: boolean) => { burger.setAttribute('aria-expanded', String(open)); document.body.classList.toggle('menu', open); };
burger.addEventListener('click', () => setMenu(burger.getAttribute('aria-expanded') !== 'true'));
all('#nav a').forEach((a) => a.addEventListener('click', () => setMenu(false)));
addEventListener('keydown', (e) => { if (e.key === 'Escape') setMenu(false); });

// Просмотр скриншотов.
const viewer = document.querySelector<HTMLDialogElement>('.viewer')!;
const shots = all<HTMLAnchorElement>('[data-shot]');
let now = 0;
function show(i: number) {
  now = (i + shots.length) % shots.length;
  viewer.querySelector('img')!.src = shots[now].href;
  viewer.querySelector('p')!.textContent = shots[now].textContent!.trim();
}
shots.forEach((a, i) => a.addEventListener('click', (e) => {
  if (e.ctrlKey || e.metaKey || e.shiftKey) return;
  e.preventDefault(); show(i); viewer.showModal();
}));
all('[data-step]', viewer).forEach((b) => b.addEventListener('click', () => show(now + Number(b.dataset.step))));
viewer.querySelector('[data-close]')!.addEventListener('click', () => viewer.close());
viewer.addEventListener('click', (e) => { if (e.target === viewer) viewer.close(); });
viewer.addEventListener('keydown', (e) => {
  if (e.key === 'ArrowRight') show(now + 1);
  if (e.key === 'ArrowLeft') show(now - 1);
});
let from = 0;
viewer.addEventListener('touchstart', (e) => { from = e.touches[0].clientX; }, { passive: true });
viewer.addEventListener('touchend', (e) => {
  const d = e.changedTouches[0].clientX - from;
  if (Math.abs(d) > 50) show(now + (d < 0 ? 1 : -1));
});

// Свежая версия и размер: после выпуска новой версии страницу пересобирать не нужно.
(async () => {
  try {
    const [info, zip] = await Promise.all([fetch('/latest.json'), fetch('/GrimSpire.zip', { method: 'HEAD' })]);
    if (!info.ok || !zip.ok) return;
    const v = String(JSON.parse((await info.json()).info).version);
    const s = String(Math.round(Number(zip.headers.get('content-length')) / 1e6));
    if (!/^[\d.]+$/.test(v) || s === '0') return;
    all('[data-meta]').forEach((e) => { e.textContent = e.dataset.meta!.replace('{v}', v).replace('{s}', s); });
    all('[data-get]').forEach((e) => { e.textContent = e.dataset.get!.replace('{v}', v); });
  } catch { /* останутся числа из страницы */ }
})();
