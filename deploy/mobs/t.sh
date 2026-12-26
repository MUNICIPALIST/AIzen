# t.sh ТРЕУГ имена: лепка, запекание, импорт, снимок в игре
cd "$(dirname "$0")"; T=$1; shift; L=$(echo $*|tr ' ' ,); [ -z "$NOL" ] && bash l.sh $L 30,150; bash b.sh ${SZ:-2048} $T $*
