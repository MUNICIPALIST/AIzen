# fin.sh РАЗМЕР ТРЕУГОЛЬНИКОВ бойцы... лепка и запечка (по две запечки сразу)
BP="/c/Program Files/Blender Foundation/Blender 5.3/5.3/python/bin/python.exe"; B="/c/Program Files/Blender Foundation/Blender 5.3/blender.exe"; W=$(pwd -W); export OPENBLAS_NUM_THREADS=1 PYTHONUTF8=1
S=$1; T=$2; shift 2
[ -z "$SKIP" ] && for n in "$@"; do "$BP" fighters.py $n 1 > out/$n.log 2>&1 & done; wait
i=0; for n in "$@"; do "$B" -b --factory-startup -P bake.py -- $n $S $T $W 3 > out/b_$n.log 2>&1 & i=$((i+1)); [ $((i%2)) = 0 ] && wait; done; wait; grep -hE 'готово|Error|line ' out/b_*.log
