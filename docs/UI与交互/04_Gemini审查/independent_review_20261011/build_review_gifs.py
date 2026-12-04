from pathlib import Path
from PIL import Image

output = Path(__file__).resolve().parent

sequences = {
    "anim_slash.gif": ["fx_slash_f%02d.png" % i for i in range(8)],
    "anim_fire.gif": ["fx_fire_f%02d.png" % i for i in range(8)],
    "anim_thunder.gif": ["fx_thunder_f%02d.png" % i for i in range(8)],
    "anim_ward.gif": ["fx_ward_f%02d.png" % i for i in range(8)],
    "anim_heal.gif": ["fx_heal_f%02d.png" % i for i in range(8)],
    "anim_damage_feedback.gif": ["fx_damage_feedback_f%02d.png" % i for i in range(8)],
    "anim_heal_feedback.gif": ["fx_heal_feedback_f%02d.png" % i for i in range(8)],
}

for gif_name, frame_files in sequences.items():
    frames = []
    for f in frame_files:
        p = output / f
        if p.exists():
            frames.append(Image.open(p).convert("RGBA"))
    if frames:
        frames[0].save(
            output / gif_name,
            save_all=True,
            append_images=frames[1:],
            duration=90,
            loop=0,
            disposal=2
        )
        print(f"Generated {gif_name} with {len(frames)} frames")
