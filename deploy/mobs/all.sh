cd "$(dirname "$0")"; BP="/c/Program Files/Blender Foundation/Blender 5.3/5.3/python/bin/python.exe"; export OPENBLAS_NUM_THREADS=1 PYTHONUTF8=1; "$BP" sculpt.py dread
go(){ while read n t; do bash b.sh 2048 $t $n; done; }
go <<< "trooper 30000
spider 12000
titan 52000
sniper 22000
phantom 18000
reaper 22000
siege 26000
dread 36000" &
go <<< "drone 8000
strider 16000
ravager 26000
charger 26000
mender 24000
jammer 22000
oracle 20000
arachna 40000" &
wait; echo ВСЁ
