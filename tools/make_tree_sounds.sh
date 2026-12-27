#!/bin/sh
# JUG-280: arma los sonidos provisorios de árboles (assets/sound/nature) con cuatro grabaciones CC0 (ver origen.cfg de cada ficha).
#   sh tools/make_tree_sounds.sh <ffmpeg> <carpeta con gum.mp3 saw.flac 367826.mp3 683793.mp3>
F=$1; S=$2; O=assets/sound/nature
mkdir -p $O/tree_branch/main $O/tree_trunk/main $O/tree_fall/main $O/tree_crush/main
# cortar <origen> <desde> <largo> <filtros> <destino>: mono, 44,1 kHz, pico a -1 dB, bordes suaves.
cut() {
	T=$O/tmp.wav
	$F -y -loglevel error -ss $2 -t $3 -i "$S/$1" -af "aformat=channel_layouts=mono,aresample=44100,$4,afade=t=in:d=0.004,afade=t=out:st=$(awk "BEGIN{print $3*$6*0.6}"):d=$(awk "BEGIN{print $3*$6*0.4}")" $T
	P=$($F -hide_banner -i $T -af volumedetect -f null - 2>&1 | sed -n 's/.*max_volume: \(.*\) dB/\1/p')
	$F -y -loglevel error -i $T -af "volume=$(awk "BEGIN{print -1-($P)}")dB" -c:a pcm_s16le "$5"
}
# Rama: chasquidos secos (sin el viento de abajo).
cut 683793.mp3 0.66 0.75 "highpass=f=120,volume=30dB,alimiter=limit=0.5:level=0:release=30" $O/tree_branch/main/main_01.wav 1
cut 367826.mp3 5.95 0.95 "highpass=f=350,highpass=f=350" $O/tree_branch/main/main_02.wav 1
cut 367826.mp3 10.22 0.65 "highpass=f=350,highpass=f=350" $O/tree_branch/main/main_03.wav 1
cut 367826.mp3 12.15 0.45 "highpass=f=350,highpass=f=350" $O/tree_branch/main/main_04.wav 1
cut 367826.mp3 17.28 0.70 "highpass=f=350,highpass=f=350" $O/tree_branch/main/main_05.wav 1
# Aplastado: ramas y hojas que crujen bajo el peso.
cut gum.mp3 21.55 1.6 "highpass=f=90" $O/tree_crush/main/main_01.wav 1
cut gum.mp3 23.65 1.1 "highpass=f=90" $O/tree_crush/main/main_02.wav 1
cut saw.flac 18.55 1.3 "highpass=f=200" $O/tree_crush/main/main_03.wav 1
# Caída: el golpe contra el suelo con su cola de ramas.
cut gum.mp3 24.88 3.2 "highpass=f=35" $O/tree_fall/main/main_01.wav 1
cut gum.mp3 24.88 3.2 "highpass=f=35,asetrate=39000,aresample=44100" $O/tree_fall/main/main_02.wav 1.13
cut gum.mp3 24.88 2.6 "highpass=f=35,asetrate=49000,aresample=44100" $O/tree_fall/main/main_03.wav 0.9
# Tronco: el chasquido de una rama a media velocidad (más grave y largo) sobre los crujidos del árbol.
trunk() {
	$F -y -loglevel error -ss $2 -t $3 -i "$S/$1" -ss $4 -t 1.9 -i "$S/gum.mp3" -filter_complex "[0]aformat=channel_layouts=mono,aresample=44100,highpass=f=$6,asetrate=$5,aresample=44100,volume=5,acompressor=threshold=0.2:ratio=3:attack=2:release=80,bass=g=7:f=160[a];[1]aformat=channel_layouts=mono,aresample=44100,highpass=f=80,agate=threshold=0.01:ratio=3:release=120,volume=3.2,adelay=60[b];[a][b]amix=inputs=2:duration=longest:normalize=0,alimiter=limit=0.9" -c:a pcm_f32le $O/mix.wav
	mv $O/mix.wav "$S/mix.wav"
	cut mix.wav 0 1.9 "anull" $7 1
}
trunk 683793.mp3 0.90 0.60 21.5 24000 70 $O/tree_trunk/main/main_01.wav
trunk 367826.mp3 5.95 0.80 19.2 25500 350 $O/tree_trunk/main/main_02.wav
trunk 367826.mp3 10.22 0.65 21.0 23000 350 $O/tree_trunk/main/main_03.wav
rm -f $O/tmp.wav
