"""Assemble production GPU frame captures into a small, shareable art preview."""
import argparse
from pathlib import Path
from PIL import Image

parser = argparse.ArgumentParser()
parser.add_argument("render_dir", type=Path)
parser.add_argument("output", type=Path)
args = parser.parse_args()
if args.output.exists():
    parser.error("Choose a new preview filename; existing evidence is preserved")
frames = []
for effect in ("sha", "huosha", "leisha", "tao"):
    for index in range(20):
        path = args.render_dir / "frames" / f"{effect}_{index:02d}.png"
        with Image.open(path) as source:
            frames.append(source.convert("RGB").resize((960, 600), Image.Resampling.LANCZOS))
args.output.parent.mkdir(parents=True, exist_ok=True)
frames[0].save(args.output, save_all=True, append_images=frames[1:], duration=70, loop=0, disposal=2, optimize=True)
with Image.open(args.output) as preview:
    # GIF encoders merge identical hold frames while preserving their duration.
    duration = sum((preview.seek(index) or preview.info.get("duration", 0)) for index in range(preview.n_frames))
    frame_count = preview.n_frames
    if not 2 <= frame_count <= 80 or preview.size != (960, 600) or duration != 5600:
        raise SystemExit("Unexpected GIF frame count or dimensions")
print(f"Created {args.output}: {frame_count} encoded frames from 80 captures, 960x600, 5.6 seconds, {args.output.stat().st_size} bytes")
