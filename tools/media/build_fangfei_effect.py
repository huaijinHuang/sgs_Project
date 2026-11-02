"""Build the silent fullscreen scene: python script.py FFMPEG SOURCE_MP4."""
from pathlib import Path
import subprocess
import sys

root = Path(__file__).resolve().parents[2]
output = root / "assets/effects/fangfei/play.ogv"
output.parent.mkdir(parents=True, exist_ok=True)
filters = (
    "[0:v]trim=duration=6,setpts=(PTS-STARTPTS)/1.5,crop=552:720:364:0,split=2[fg][bg];"
    "[bg]scale=1280:-2,crop=1280:720,gblur=sigma=40:steps=3,"
    "eq=brightness=-0.035:saturation=0.85[ambient];"
    "[fg]format=yuva444p,geq=lum='lum(X,Y)':cb='cb(X,Y)':cr='cr(X,Y)':"
    "a='255*clip(min(X/80,(W-1-X)/80),0,1)'[portrait];"
    "[ambient][portrait]overlay=(W-w)/2:(H-h)/2,fps=24,format=yuv420p[out]"
)
subprocess.run(
    [sys.argv[1], "-v", "error", "-i", sys.argv[2], "-filter_complex", filters,
     "-map", "[out]", "-an", "-c:v", "libtheora", "-q:v", "7", "-y", str(output)],
    check=True,
)
subprocess.run(
    [sys.argv[1], "-v", "error", "-i", sys.argv[2], "-vf",
     "crop=552:720:364:0,scale=368:480,fps=24", "-an", "-c:v", "libtheora",
     "-q:v", "7", "-y", str(output.with_name("portrait.ogv"))],
    check=True,
)
