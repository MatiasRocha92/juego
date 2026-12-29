cd /c/Users/matyc/Desktop/juego; n=$1; S=$SECONDS; timeout 300 ./Godot_v4.7.2-stable_win64.exe --headless --fixed-fps 60 --path . --script res://tests/run_tests.gd -- --suite $2 > logs/jug311/tests/$n.txt 2>&1; echo "$n $((SECONDS-S)) s: $(grep -a RESULTADO logs/jug311/tests/$n.txt)
$(grep -aE "FAIL|SCRIPT ERROR|Parse" logs/jug311/tests/$n.txt | cut -c1-520 | sort | uniq -c | head -8)"
