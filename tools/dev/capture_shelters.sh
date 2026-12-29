cd /c/Users/matyc/Desktop/juego; O="$(pwd -W)/logs/jug320/$1"; mkdir -p "$O"
timeout 110 ./Godot_v4.7.2-stable_win64.exe --resolution 1280x720 --path . --script res://tools/capture_shelters.gd -- "$O" $2 $3 > "$O/log.txt" 2>&1; grep -aE "SCRIPT|ERROR.*hader|Parse|at: .*gd" "$O/log.txt" | sort | uniq -c | head -20
grep -aE "^plan|^acept|adentro|^cortina|^hundido" "$O/log.txt"
cd "$O"; for t in mano maquina; do ffmpeg -v error -y -i ${t}_frente.png -i ${t}_juego.png -i ${t}_pared.png -i dentro.png -filter_complex "[0][1]hstack[e];[2][3]hstack[f];[e][f]vstack,scale=1900:-1" todo_$t.png; done
ffmpeg -v error -y -i cortina_antes.png -i cortina_0.png -i cortina_1.png -i cortina_3.png -filter_complex "[0][1]hstack[e];[2][3]hstack[f];[e][f]vstack,scale=1900:-1" todo_cortina.png; ls
