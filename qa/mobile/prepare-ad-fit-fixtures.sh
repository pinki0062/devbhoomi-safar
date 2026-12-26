#!/usr/bin/env bash
# Locally generated synthetic visual/diagnostic-tone fixtures only. Never upload.
set -euo pipefail
[[ $# == 1 ]] || { echo "usage: $0 OUTPUT_DIR" >&2; exit 2; }
mkdir -p "$1"
python3 - "$1" <<'PY'
import sys
from pathlib import Path
from PIL import Image,ImageDraw
p=Path(sys.argv[1])
def poster(w,h,name,variant=0):
 im=Image.new("RGB",(w,h),(40,110,145)); d=ImageDraw.Draw(im); unit=max(2,min(w,h)//10)
 d.rectangle((0,0,w-1,h-1),outline="white",width=max(1,unit//4))
 for (x,y),color in [((0,0),"red"),((w-unit,0),"yellow"),((0,h-unit),"lime"),((w-unit,h-unit),"magenta")]:
  d.rectangle((x,y,x+unit-1,y+unit-1),fill=color)
 d.rectangle((w//3,h//3,2*w//3,2*h//3),fill="orange" if variant==0 else "navy")
 d.text((unit,h//2),name,fill="white")
 return im
for w,h,name in [(81,45,"small"),(810,450,"exact"),(3240,1800,"large"),(450,810,"portrait"),(600,600,"square"),(1600,300,"ultrawide")]:
 poster(w,h,name).save(p/("qa-fit-"+name+".png"))
frames=[poster(360,360,"GIF",i) for i in range(2)]
frames[0].save(p/"qa-fit-square.gif",save_all=True,append_images=frames[1:],duration=500,loop=0)
PY
for media in portrait exact; do
 ffmpeg -hide_banner -loglevel error -n -loop 1 -i "$1/qa-fit-$media.png" -f lavfi -i 'sine=frequency=440:sample_rate=44100' -t 3 -c:v libx264 -pix_fmt yuv420p -c:a aac -af volume=0.12 -movflags +faststart "$1/qa-fit-$media.mp4"
done
echo "Synthetic files ready; use preview only."
