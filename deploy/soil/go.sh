D=$(cd out; pwd -W); r(){ for n in $@; do "/c/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup -P soil.py -- $n 2048 "$D" > out/$n.log 2>&1 </dev/null; done; }
r mud clay forest & r basalt alien & wait; grep -hE "готово|Error" out/*.log
