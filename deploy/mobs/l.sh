# l.sh имена(через запятую) углы [скрыть]: лепка и снимок
BP="/c/Program Files/Blender Foundation/Blender 5.3/5.3/python/bin/python.exe"; B="/c/Program Files/Blender Foundation/Blender 5.3/blender.exe"; W=$(pwd -W); export OPENBLAS_NUM_THREADS=1 PYTHONUTF8=1
for n in ${1//,/ }; do ( [ -z "$NOS" ] && "$BP" sculpt.py $n > out/$n.log 2>&1; grep -E "Error|line |ЛЕПКА" out/$n.log; "$B" -b --factory-startup -P look.py -- $n $W/v $2 $3 2>&1 | grep -E "Error|line" ) & done; wait
