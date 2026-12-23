"""Prepare public build assets without replacing existing local files."""

import io
from pathlib import Path
from urllib.request import urlopen
import wave

from PIL import Image

root = Path(__file__).resolve().parent
base = "https://www.solarsystemscope.com/textures/download/"
for source, target, mode in [
    ("daymap", "land", "RGB"),
    ("clouds", "clouds", "L"),
    ("nightmap", "night", "L"),
]:
    path = root / "textures" / f"global_{target}.jpg"
    if path.exists():
        continue
    with urlopen(f"{base}8k_earth_{source}.jpg", timeout=60) as response:
        with Image.open(io.BytesIO(response.read())) as image:
            if image.size != (8192, 4096):
                raise ValueError(f"Unexpected size for {source}: {image.size}")
            image.convert(mode).save(path, quality=90)

# The game embeds eight 16-bit mono PCM clips at compile time.
(root / "radio").mkdir(exist_ok=True)
for index in range(8):
    clip = root / "radio" / f"control{index}.wav"
    if not clip.exists():
        with wave.open(str(clip), "wb") as out:
            out.setparams((1, 2, 22050, 0, "NONE", "NONE"))
            out.writeframes(bytes(4410))
