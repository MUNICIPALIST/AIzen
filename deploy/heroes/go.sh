# go.sh МАСШТАБ бойцы... — лепка параллельно и снимки
BP="/c/Program Files/Blender Foundation/Blender 5.3/5.3/python/bin/python.exe"; B="/c/Program Files/Blender Foundation/Blender 5.3/blender.exe"; W=$(pwd -W); export OPENBLAS_NUM_THREADS=1 PYTHONUTF8=1
k=$1; shift
for n in "$@"; do "$BP" fighters.py $n $k > out/$n.log 2>&1 & done; wait; tail -qn 2 out/*.log
r(){ "$B" -b --factory-startup -P prev.py -- "$@" 2>&1 | grep -E 'Error|line'; }
r body warden,hammer,shade $W/a.jpg 25 & r body spark,blade,ranger $W/b.jpg 25 & r head warden,hammer,shade,spark,blade,ranger $W/h.jpg 28 & wait
