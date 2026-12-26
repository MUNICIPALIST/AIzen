# Как сделаны бойцы

Модели лепятся скриптом из простых форм, чужих материалов нет. Движения и скелет — от прежнего героя (tps-demo).

1. `fighters.py` — шесть бойцов: шлемы, грудь, плечи. `body.py` — тело и веса костей, `kit.py` — плиты и краски, `sdf.py` — превращает формы в сетку.
2. Скопируй папку в пустую рабочую папку `hero` рядом с копией проекта, создай в ней `out`. `bash go.sh 1 warden` — быстрый просмотр.
3. `bash fin.sh 2048 34000 warden hammer shade spark blade ranger` — готовые модели и текстуры (около 4 минут). `SKIP=1` — только запечь заново.
4. `mkskin.gd` положи рядом с `hero` и запусти: `godot_console --headless --path КОПИЯ --script ../mkskin.gd -- warden`. Он пишет в `assets/models/hero/skins/` модель, руки от первого лица и две текстуры.
5. Импорт текстур: сжатие VRAM (`compress/mode=2`), mipmaps, у `_normal` — `normal_map=1`.
6. Новый боец — строка в `scenes/player/hero_skins.gd`.
