#!/bin/bash
# Builds a sound-effects track from an "<effect> <seconds>" list (written by the demo renderer).
# Every sound is synthesized with ffmpeg: no downloaded samples, no licensing questions.
# Usage: sfx.sh sfx.txt out.wav [duration]
set -euo pipefail
LIST="$1"; OUT="$2"; DUR="${3:-15.6}"
R=48000

src() {
  case "$1" in
    click)  echo "anoisesrc=d=0.035:c=white:a=0.55:r=$R,highpass=f=1800,lowpass=f=7000,afade=t=out:st=0:d=0.035" ;;
    pop)    echo "aevalsrc=exprs=0.7*sin(2*PI*(500+900*t)*t)*exp(-22*t):d=0.18:s=$R" ;;
    whoosh) echo "anoisesrc=d=0.55:c=pink:a=0.55:r=$R,bandpass=f=1100:width_type=o:w=2,afade=t=in:st=0:d=0.32,afade=t=out:st=0.32:d=0.23" ;;
    boom)   echo "aevalsrc=exprs=0.95*sin(2*PI*(95-70*t)*t)*exp(-5.5*t)+0.25*(random(0)-0.5)*exp(-40*t):d=0.8:s=$R" ;;
    tick)   echo "aevalsrc=exprs=0.28*sin(2*PI*2200*t)*exp(-90*mod(t\,0.06)):d=0.5:s=$R" ;;
    tick1)  echo "aevalsrc=exprs=0.35*sin(2*PI*2400*t)*exp(-70*t):d=0.07:s=$R" ;;
    ding)   echo "aevalsrc=exprs=0.32*(sin(2*PI*1318.5*t)+0.5*sin(2*PI*1975.5*t))*exp(-3.5*t):d=1.4:s=$R" ;;
  esac
}

inputs=(); filters=""; n=0
while read -r name at; do
  [ -z "$name" ] && continue
  inputs+=(-f lavfi -i "$(src "$name")")
  ms=$(awk "BEGIN{printf \"%d\", $at*1000}")
  filters+="[$n:a]aformat=channel_layouts=mono,adelay=${ms}|${ms}[s$n];"
  n=$((n+1))
done < "$LIST"
mix=""; for i in $(seq 0 $((n-1))); do mix+="[s$i]"; done
ffmpeg -loglevel error -y "${inputs[@]}" \
  -filter_complex "${filters}${mix}amix=inputs=$n:normalize=0,alimiter=limit=0.9,apad=whole_dur=$DUR,atrim=0:$DUR" \
  -ac 2 -ar $R "$OUT"
