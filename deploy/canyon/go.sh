# лепит скалы, пакует столкновения и собирает уровень: bash go.sh папка_проекта
cd "$(dirname "$0")"; B="/c/Program Files/Blender Foundation/Blender 5.3"; export PYTHONUTF8=1; G=$1; mkdir -p out
"$B/blender.exe" -b --factory-startup -P rock.py -- .6 170000 2>&1 </dev/null | grep -E "Error|line |готово"
"$B/5.3/python/bin/python.exe" pack.py $G; cp out/canyon_*.glb $G/assets/models/canyon/; "$B/5.3/python/bin/python.exe" level.py $G
timeout 200 godot_console --headless --path $G --import </dev/null 2>&1 | grep -E "ERROR" | sort | uniq -c | head -5
timeout 60 godot_console --headless --path $G --script $(cd $(dirname "$0"); pwd -W)/mkshape.gd -- "$(pwd -W)/out" </dev/null 2>&1 | grep "ФОРМА"
