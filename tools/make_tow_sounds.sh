#!/bin/sh
# JUG-286: salida provisoria del TOW, sintetizada con ffmpeg (sin grabaciones ajenas): golpe seco, encendido y soplido que se aleja.
#   sh tools/make_tow_sounds.sh   (desde la raíz del proyecto)
O=assets/sound/weapons/tow_bgm71e/main
mkdir -p $O
n=1
for seed in 11 47 83; do
	ffmpeg -y -loglevel error \
		-f lavfi -i "anoisesrc=d=2.6:c=brown:r=44100:a=1:s=$seed" \
		-f lavfi -i "anoisesrc=d=2.6:c=pink:r=44100:a=1:s=$((seed + 1))" \
		-f lavfi -i "aevalsrc='sin(2*PI*(38*t+9*(1-exp(-t*14))))*exp(-t*9)':d=2.6:s=44100" \
		-filter_complex "[0]volume='4*exp(-t*13)':eval=frame,lowpass=f=1400[a];[1]highpass=f=180,lowpass=f=5200,volume='2.2*(1-exp(-max(t-0.13,0)*28))*exp(-max(t-0.2,0)*1.9)':eval=frame,flanger=delay=2:depth=3:speed=0.4[b];[2]volume=0.9[c];[a][b][c]amix=inputs=3:normalize=0,acompressor=threshold=0.25:ratio=3:attack=2:release=90,alimiter=limit=0.89:level=1,afade=t=in:d=0.002,afade=t=out:st=1.9:d=0.7" \
		-ac 1 -c:a pcm_s16le $O/main_0$n.wav
	n=$((n + 1))
done
