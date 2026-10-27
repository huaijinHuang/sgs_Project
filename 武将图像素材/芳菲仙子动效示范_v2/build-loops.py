"""Assemble actual preview captures into fixed-palette looping GIF evidence."""
from pathlib import Path
from PIL import Image

root = Path(__file__).resolve().parent
for variant, duration in (("real", 2200), ("divine", 1600)):
    paths = sorted((root / "evidence" / f"{variant}-frames").glob("*.png"))
    assert len(paths) == 45
    with Image.open(paths[0]) as first:
        palette = first.convert("RGB").quantize(colors=256)
    frames = []
    for path in paths:
        with Image.open(path) as source:
            frames.append(source.convert("RGB").quantize(palette=palette))
    ticks = [round(i * duration / 44 / 10) * 10 for i in range(45)]
    times = [ticks[i + 1] - ticks[i] for i in range(44)] + [500]
    target = root / f"{variant}-loop.gif"
    frames[0].save(target, save_all=True, append_images=frames[1:], duration=times,
                   loop=0, disposal=1, optimize=True)
    with Image.open(target) as output:
        observed = sum((output.seek(i) or output.info["duration"]) for i in range(output.n_frames))
        assert output.size == (512, 768) and observed == duration + 500
    print(f"{variant}: {duration}ms action + 500ms rest; {target.stat().st_size} bytes")
