# b.sh РАЗМЕР ТРЕУГ имена... по три сразу
B="/c/Program Files/Blender Foundation/Blender 5.3/blender.exe"; export PYTHONUTF8=1; S=$1; T=$2; shift 2; i=0; DST=$(cd ../g15/assets/models/monsters; pwd -W)
for n in "$@"; do "$B" -b --factory-startup -P mbake.py -- $n $S $T "$DST" 3 > out/bk_$n.log 2>&1 & i=$((i+1)); [ $((i%2)) = 0 ] && wait; done; wait; for n in "$@"; do grep -hE 'готов|Error|line |НЕТ' out/bk_$n.log; done
