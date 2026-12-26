// Все тексты сайта. Порядок и ключи в en и ru одинаковые.
export type Lang = 'en' | 'ru';

/** Версия и размер на случай, если latest.json не ответит. Свежие числа страница берёт сама. */
export const RELEASE = { version: '0.27.0', size: 570 };
export const DOWNLOAD = '/GrimSpire.zip';
export const REPO = 'https://github.com/MUNICIPALIST/AIzen';

const en = {
  title: 'GrimSpire: a shooter and tower defence in one',
  description: 'Fight in third or first person, build towers from orbit, hold the base alone or with three friends. Free for Windows.',
  nav: { game: 'The game', fighters: 'Fighters', shots: 'Screenshots', updates: 'Updates', start: 'How to play' },
  menu: 'Menu',
  download: 'Download for Windows',
  downloadShort: 'Download',
  meta: 'Version {v}, {s} MB. Free.',
  hero: {
    head: 'Hold the base. On\u00a0foot and from\u00a0orbit.',
    text: 'GrimSpire is a sci-fi shooter mixed with tower defence. Take a blaster and meet the wave yourself, then rise above the map and build the towers that hold the rest. Alone or with up to three friends online.',
    worlds: 'Same spot, six worlds. Pick one, or let it change mid-battle.',
  },
  worlds: { snow: 'Snow base', base: 'Military base', desert: 'Red desert', forest: 'Forest', volcano: 'Volcano', alien: 'Alien planet' },
  roles: {
    head: 'Two roles, one key',
    text: 'Press {key} in the middle of a fight and the camera goes up to orbit. Press it again and you are back on the ground. The battle does not wait.',
    fight: { tab: 'Fighter', text: 'Shoot, slide, climb walls, fly a jetpack. Get into a tank, a helicopter or a jet. Headshots kill ordinary enemies outright.' },
    command: { tab: 'Commander', text: 'Place towers on any flat ground, upgrade them, call an orbital strike, develop the base. Any tower can also be controlled by hand.' },
  },
  modes: {
    head: 'Four ways to fight',
    list: {
      defense: ['Base defence', 'The base is in the centre and enemies come from portals on all sides. Waves, raids, missions inside buildings and three bosses. For 1–4 players together.'],
      bases: ['Two bases', 'Destroy the enemy base and keep yours. Hire troops, give orders and lead the attack in person. Against the computer or each other.'],
      four: ['Four bases', 'Four teams on a large map, each with its own base and army. Capture points for credits and be the last one standing. The computer fills empty seats.'],
      arena: ['Arena', 'A night spaceport and four waves of robots. No building, no shopping, only shooting.'],
    },
  },
  fighters: {
    head: 'Choose who goes out there',
    text: 'Seven fighters with ten armour paints, seven light colours and four patterns. The choice changes only the look, so take the one you like.',
    list: {
      warden: ['Warden', 'Nanosuit', 'Artificial muscle fibres under flexible plates. A wide visor and a filter mask.'],
      hammer: ['Hammer', 'Heavy armour', 'A walking fortress: thick pauldrons, a steel collar and a narrow vision slit.'],
      shade: ['Shade', 'Stealth suit', 'Light dark plates, a hood, clawed gauntlets and spiked shoulders.'],
      spark: ['Spark', 'Scout', 'A lightweight scout suit. The face is behind a single sheet of glass, with a tablet on the arm.'],
      blade: ['Blade', 'Assault', 'Samurai-style armour: a horned helmet, a steel mask and rows of plates.'],
      ranger: ['Ranger', 'Special forces', 'A plate carrier with pouches, a radio and four-lens night vision goggles.'],
      veteran: ['Veteran', 'First-series robot', 'The original hero: white armour, a big torso and a camera instead of a face.'],
    },
  },
  shots: {
    head: 'Screenshots',
    text: 'All of these were taken in the game itself.',
    open: 'Open screenshot', close: 'Close', prev: 'Previous', next: 'Next',
    list: {
      'titan-fight': 'Titan, phase one', 'forest-fight': 'Holding the road in the forest', helicopter: 'Helicopter over the volcano',
      command: 'Commander view', 'alien-eyes': 'First person on the alien planet', titan: 'Titan arrives', tank: 'Tank on the military base',
      menu: 'Choosing a fighter', 'desert-fight': 'Close combat in the desert', 'alien-base': 'The base from above', cover: 'Behind cover',
    },
  },
  inside: {
    head: 'What is inside',
    list: [
      ['Weapons', 'Blaster, shotgun, rapid-fire gun, sniper rifle, burst rifle, rocket launcher, grenade launcher and more: ten in all. Each has its own recoil pattern, plus sights and attachments. And one nuclear charge.'],
      ['Towers', 'Machine gun, railgun, mortar, cryo, laser, tesla and rockets. Five levels each, with a choice of path on the third.'],
      ['Growth', '13 abilities and 29 skills: energy dome, black hole, chain lightning, grappling hook. Levels, daily tasks and records stay with you between battles.'],
      ['Vehicles', 'Armoured car, hoverbike, tank, helicopter and strike jet.'],
      ['Enemies', 'Spiders, drones, snipers, invisible phantoms, enemy tanks. Squads of soldiers remember where they saw you and come around the side. Bosses: Titan, Arachna, Dreadnought.'],
      ['The world', 'Walls break and leave real holes you can shoot through. Rain, thunder, blizzards and eclipses. Buildings with rooms you can enter.'],
      ['Comfort', 'Russian and English. Solo defence is saved before every wave. Five difficulty levels. Movable screen elements.'],
    ],
  },
  updates: {
    head: 'Updates',
    text: 'The game updates itself: download it once, and the next versions arrive when you launch it.',
    current: 'Latest',
    get: 'Download {v}',
    older: 'Earlier versions',
    list: [
      ['0.27.0', '26 Dec 2026', 'New look', ['New logo, icon and an opening film shot in the game', 'Menus and the battle screen redrawn in strict black and white', 'The loading screen stays until the world is fully built', 'Explosion smoke no longer blocks the view', 'Sound and music volume change in 1% steps', 'Updates arrive over a secure connection']],
      ['0.26.0', '26 Dec 2026', 'Fighters', ['Six new fighters, a selection carousel and suit paints', 'Bullets fly through windows and holes in walls', 'New cliffs, and collisions that follow the models exactly', 'You can go inside the base and shoot from there']],
      ['0.25.0', '26 Dec 2026', 'Saves and gunplay', ['Save a solo battle and continue it later', 'Heavier shooting: new recoil, faster reload with rounds left', 'Army orders: attack, defend, follow me']],
      ['0.24.0', '26 Dec 2026', 'Vehicles', ['Tank, helicopter, strike jet and hoverbike', 'Enemy vehicles and an enemy encyclopedia', 'The defence map is 2.5 times larger']],
      ['0.23.0', '26 Dec 2026', 'Four bases', ['A new mode for four teams with capture points', 'Forest, volcano and alien planet', 'Server list and connection details']],
      ['0.22.0', '26 Dec 2026', 'Command bridge', ['Control the base from inside', 'Shoot from platforms on upgraded towers', 'Rocket launcher, grenade launcher and nuclear charge', 'Rain and thunderstorms']],
      ['0.21.0', '25 Dec 2026', 'More fighting', ['Raids between waves and finishing moves', 'Armoured car', 'A choice of path for towers', 'Much faster with crowds of enemies']],
      ['0.20.0', '25 Dec 2026', 'Fortress and war', ['Base upgrades and research', 'Buildings can be destroyed', 'Laser, tesla and rocket towers', 'Jetpack, soldier squads, two new bosses']],
      ['0.19.0', '25 Dec 2026', 'Missions', ['Tasks and ambushes inside buildings', 'English language']],
      ['0.18.0', '25 Dec 2026', 'Large map', ['Buildings with rooms', 'New explosions and sights', '“Toaster” mode for computers without a graphics card']],
    ],
  },
  start: {
    head: 'How to play',
    steps: [
      ['Download and unpack', 'It is a normal ZIP archive. Put the folder anywhere, no installation needed.'],
      ['Run GrimSpire.exe', 'Windows may say the publisher is unknown, because the game has no paid signature. Click “More info”, then “Run anyway”.'],
      ['Pick a mode', '“Play solo” starts at once. To play with friends, open “Servers” and join the same one.'],
    ],
    keys: 'Main keys',
    keyList: [['WASD', 'move'], ['Shift', 'run'], ['LMB / RMB', 'shoot / aim'], ['Tab', 'commander view'], ['B', 'shop'], ['T', 'skills'], ['V', 'first person'], ['E', 'enter, use']],
    needs: 'You need Windows 10 or 11, 64-bit. It was made and tested on a GTX 1070. If the game is slow, lower the quality in the settings: the lowest one, “Toaster”, can run even without a graphics card.',
    phone: 'The game runs on Windows computers. On a phone, save this page and open it on your PC.',
  },
  footer: {
    made: 'GrimSpire is a free game in development, made with Godot.',
    code: 'Source code on GitHub',
    credits: 'Credits',
    creditText: 'Robot, original hero, part of the scenery and sounds: © 2018 Juan Linietsky, Fernando Miguel Calabró, {tps}, {cc}, modified. Some enemy models: Quaternius. Rocks and materials: Poly Haven. Music: “Hunter-class Lifeform” by Vitalezzz. Font: Sofia Sans, OFL.',
    all: 'Full list',
  },
};

const ru: typeof en = {
  title: 'GrimSpire: шутер и оборона башнями в одной игре',
  description: 'Сражайся от третьего или первого лица, строй башни с орбиты, держи базу один или с тремя друзьями. Бесплатно, для Windows.',
  nav: { game: 'Игра', fighters: 'Бойцы', shots: 'Скриншоты', updates: 'Обновления', start: 'Как играть' },
  menu: 'Меню',
  download: 'Скачать для Windows',
  downloadShort: 'Скачать',
  meta: 'Версия {v}, {s} МБ. Бесплатно.',
  hero: {
    head: 'Держи базу. С\u00a0земли и\u00a0с\u00a0орбиты.',
    text: 'GrimSpire — фантастический шутер с обороной башнями. Возьми бластер и встреть волну сам, а потом поднимись над картой и построй башни, которые удержат остальных. Один или с друзьями по сети, до четырёх игроков.',
    worlds: 'Одно место, шесть миров. Выбери свой или пусть меняется прямо в бою.',
  },
  worlds: { snow: 'Снежная база', base: 'Военная база', desert: 'Красная пустыня', forest: 'Лес', volcano: 'Вулкан', alien: 'Чужая планета' },
  roles: {
    head: 'Две роли, одна клавиша',
    text: 'Нажми {key} посреди боя, и камера уйдёт на орбиту. Нажми ещё раз, и ты снова на земле. Бой при этом не ждёт.',
    fight: { tab: 'Боец', text: 'Стреляй, катись в подкате, залезай на стены, летай на джетпаке. Садись в танк, вертолёт или штурмовик. Попадание в голову убивает обычного врага сразу.' },
    command: { tab: 'Командир', text: 'Ставь башни на любом ровном месте, улучшай их, вызывай удар с орбиты, развивай базу. Любой башней можно управлять самому.' },
  },
  modes: {
    head: 'Четыре режима',
    list: {
      defense: ['Оборона базы', 'База в центре, враги идут из порталов со всех сторон. Волны, налёты, задания в зданиях и три босса. Для 1–4 игроков вместе.'],
      bases: ['Две базы', 'Разрушь чужую базу и сохрани свою. Нанимай бойцов, отдавай приказы и веди их сам. С компьютером или друг против друга.'],
      four: ['Четыре базы', 'Четыре команды на большой карте, у каждой своя база и армия. Захватывай точки ради кредитов и останься последним. Пустые места займёт компьютер.'],
      arena: ['Арена', 'Ночной космопорт и четыре волны роботов. Без строительства и покупок, только стрельба.'],
    },
  },
  fighters: {
    head: 'Выбери, кто пойдёт в бой',
    text: 'Семь бойцов, десять красок брони, семь цветов огней и четыре узора. Выбор меняет только вид, так что бери того, кто нравится.',
    list: {
      warden: ['Страж', 'Нанокостюм', 'Мышцы из искусственных волокон под гибкими плитами. Широкое забрало и маска с фильтрами.'],
      hammer: ['Молот', 'Тяжёлая броня', 'Ходячая крепость: толстые наплечники, стальной ворот и узкая смотровая щель.'],
      shade: ['Тень', 'Скрытный костюм', 'Лёгкие тёмные плиты, капюшон, когти на перчатках и шипы на плечах.'],
      spark: ['Искра', 'Разведка', 'Облегчённый костюм разведчицы. Лицо закрыто цельным стеклом, на руке — планшет.'],
      blade: ['Клинок', 'Штурмовик', 'Доспех в духе самураев: рогатый шлем, стальная маска и ряды пластин.'],
      ranger: ['Рейнджер', 'Спецназ', 'Бронежилет с подсумками, рация и прибор ночного видения с четырьмя линзами.'],
      veteran: ['Ветеран', 'Робот первой серии', 'Прежний герой: белая броня, большой корпус и камера вместо лица.'],
    },
  },
  shots: {
    head: 'Скриншоты',
    text: 'Все кадры сняты в самой игре.',
    open: 'Открыть скриншот', close: 'Закрыть', prev: 'Назад', next: 'Дальше',
    list: {
      'titan-fight': 'Титан, первая фаза', 'forest-fight': 'Держим дорогу в лесу', helicopter: 'Вертолёт над вулканом',
      command: 'Вид командира', 'alien-eyes': 'От первого лица на чужой планете', titan: 'Появление Титана', tank: 'Танк на военной базе',
      menu: 'Выбор бойца', 'desert-fight': 'Ближний бой в пустыне', 'alien-base': 'База сверху', cover: 'За укрытием',
    },
  },
  inside: {
    head: 'Что внутри',
    list: [
      ['Оружие', 'Бластер, дробовик, скорострел, снайперка, винтовка с очередями, ракетница, гранатомёт и другое: всего десять. У каждого свой рисунок отдачи, есть прицелы и обвесы. И один ядерный заряд.'],
      ['Башни', 'Пулемёт, рельсотрон, мортира, крио, лазер, тесла и ракеты. По пять уровней, на третьем выбираешь путь развития.'],
      ['Развитие', '13 способностей и 29 навыков: энергокупол, чёрная дыра, цепная молния, крюк-кошка. Уровни, задания дня и рекорды остаются между боями.'],
      ['Техника', 'Броневик, ховербайк, танк, вертолёт и штурмовик.'],
      ['Враги', 'Пауки, дроны, снайперы, невидимые фантомы, вражеские танки. Отряды солдат помнят, где тебя видели, и заходят сбоку. Боссы: Титан, Арахна, Дредноут.'],
      ['Мир', 'Стены ломаются, и сквозь дыры можно стрелять. Дождь, гроза, метели и затмения. В здания можно зайти.'],
      ['Удобство', 'Русский и английский. Одиночная оборона сохраняется перед каждой волной. Пять уровней сложности. Части экрана можно передвинуть.'],
    ],
  },
  updates: {
    head: 'Обновления',
    text: 'Игра обновляется сама: скачай её один раз, а новые версии придут при запуске.',
    current: 'Последняя',
    get: 'Скачать {v}',
    older: 'Прошлые версии',
    list: [
      ['0.27.0', '26 декабря 2026', 'Новый облик', ['Новый логотип, иконка и заставка, снятая в самой игре', 'Меню и экран боя в строгом чёрно-белом стиле', 'Экран загрузки держится, пока мир не собран целиком', 'Дым после взрывов больше не закрывает обзор', 'Громкость звука и музыки меняется с шагом 1%', 'Обновления приходят по защищённому соединению']],
      ['0.26.0', '26 декабря 2026', 'Бойцы', ['Шесть новых бойцов, карусель выбора и краски костюма', 'Пули пролетают сквозь окна и дыры в стенах', 'Новые скалы и столкновения точно по моделям', 'В базу можно зайти и стрелять оттуда']],
      ['0.25.0', '26 декабря 2026', 'Сохранения и стрельба', ['Одиночный бой можно сохранить и продолжить позже', 'Стрельба тяжелее: новая отдача, быстрая перезарядка с неполным магазином', 'Приказы армии: в атаку, защищать, ко мне']],
      ['0.24.0', '26 декабря 2026', 'Техника', ['Танк, вертолёт, штурмовик и ховербайк', 'Вражеская техника и энциклопедия врагов', 'Карта обороны в 2,5 раза больше']],
      ['0.23.0', '26 декабря 2026', 'Четыре базы', ['Новый режим на четыре команды с точками захвата', 'Лес, вулкан и чужая планета', 'Список серверов и сведения о связи']],
      ['0.22.0', '26 декабря 2026', 'Командный мостик', ['Управляй базой изнутри', 'Стреляй с площадок на прокачанных башнях', 'Ракетница, гранатомёт и ядерный заряд', 'Дождь и гроза']],
      ['0.21.0', '25 декабря 2026', 'Больше боя', ['Налёты между волнами и добивания', 'Броневик', 'Выбор пути развития у башен', 'Намного быстрее с толпами врагов']],
      ['0.20.0', '25 декабря 2026', 'Крепость и война', ['Прокачка базы и исследования', 'Здания можно разрушить', 'Башни: лазер, тесла, ракеты', 'Джетпак, отряды солдат, два новых босса']],
      ['0.19.0', '25 декабря 2026', 'Задания', ['Задания и засады внутри зданий', 'Английский язык']],
      ['0.18.0', '25 декабря 2026', 'Большая карта', ['Здания с помещениями', 'Новые взрывы и прицелы', 'Режим «Тостер» для компьютера без видеокарты']],
    ],
  },
  start: {
    head: 'Как играть',
    steps: [
      ['Скачай и распакуй', 'Это обычный архив ZIP. Папку положи куда угодно, устанавливать ничего не нужно.'],
      ['Запусти GrimSpire.exe', 'Windows может сказать, что издатель неизвестен: у игры нет платной подписи. Нажми «Подробнее», затем «Выполнить в любом случае».'],
      ['Выбери режим', '«Играть одному» начинает сразу. Чтобы играть с друзьями, откройте «Серверы» и зайдите на один и тот же.'],
    ],
    keys: 'Главные клавиши',
    keyList: [['WASD', 'ходить'], ['Shift', 'бежать'], ['ЛКМ / ПКМ', 'стрелять / целиться'], ['Tab', 'режим командира'], ['B', 'магазин'], ['T', 'прокачка'], ['V', 'от первого лица'], ['E', 'сесть, использовать']],
    needs: 'Нужен компьютер с Windows 10 или 11, 64 бита. Игра сделана и проверена на GTX 1070. Если тормозит, снизь качество в настройках: самое низкое, «Тостер», запускается даже без видеокарты.',
    phone: 'Игра работает на компьютере с Windows. С телефона сохрани эту страницу и открой её на компьютере.',
  },
  footer: {
    made: 'GrimSpire — бесплатная игра в разработке, сделана на Godot.',
    code: 'Исходный код на GitHub',
    credits: 'Авторы',
    creditText: 'Робот, первый герой, часть окружения и звуков: © 2018 Juan Linietsky, Fernando Miguel Calabró, {tps}, {cc}, с изменениями. Часть врагов: Quaternius. Камни и материалы: Poly Haven. Музыка: «Hunter-class Lifeform», автор Vitalezzz. Шрифт: Sofia Sans, OFL.',
    all: 'Полный список',
  },
};

export const TEXT = { en, ru };
