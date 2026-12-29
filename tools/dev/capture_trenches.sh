cd /c/Users/matyc/Desktop/juego; O="$(pwd -W)/logs/jug319/$1"; mkdir -p "$O"
timeout 100 ./Godot_v4.7.2-stable_win64.exe --resolution 1280x720 --path . --script res://tools/capture_trench_styles.gd -- "$O" $2 > "$O/log.txt" 2>&1; grep -aE "SCRIPT|ERROR.*hader|Parse|at: .*gd" "$O/log.txt" | sort | uniq -c | head -20
cd "$O"; for t in mano maquina; do ffmpeg -v error -y -i ${t}_cerca.png -i ${t}_dentro.png -i ${t}_juego.png -i ${t}_lejos.png -filter_complex "[0][1]hstack[e];[2][3]hstack[f];[e][f]vstack,scale=1900:-1" todo_$t.png; done
[ -z "$2" ] && ffmpeg -v error -y -i mano_bomba_cerca.png -i mano_bomba_juego.png -i maquina_bomba_cerca.png -i maquina_bomba_juego.png -filter_complex "[0][1]hstack[e];[2][3]hstack[f];[e][f]vstack,scale=1900:-1" todo_bomba.png; true
