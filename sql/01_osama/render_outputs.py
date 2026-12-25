"""Render the captured SQL*Plus text outputs of Step 1 into readable PNG figures.

Usage (from the repo root):
    python sql/01_osama/render_outputs.py

Reads every outputs/01_osama/*.txt (the real SPOOL files produced by
01_environment.sql / test_schema.sql / the capture commands) and writes the
matching .png next to it. The PNG content is exactly the text of the .txt file,
drawn in a monospace font on a light background with a title bar.
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = ROOT / "outputs" / "01_osama"

FONT_CANDIDATES = [
    r"C:\Windows\Fonts\consola.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf",
    "/Library/Fonts/Consolas.ttf",
]

FONT_SIZE = 15
LINE_HEIGHT = 22
PAD_X = 26
PAD_Y = 22
TITLE_H = 38
BG = (255, 255, 255)
BAR = (31, 41, 55)
BAR_TEXT = (255, 255, 255)
TEXT = (17, 24, 39)
BORDER = (203, 213, 225)


def load_font(size: int) -> ImageFont.FreeTypeFont:
    for candidate in FONT_CANDIDATES:
        if Path(candidate).exists():
            return ImageFont.truetype(candidate, size)
    return ImageFont.load_default()


def render(txt_path: Path) -> Path:
    text = txt_path.read_text(encoding="utf-8", errors="replace")
    text = text.replace("\r\n", "\n").replace("\r", "\n").replace("\t", "    ")
    lines = text.rstrip("\n").split("\n")

    body_font = load_font(FONT_SIZE)
    title_font = load_font(15)

    probe = ImageDraw.Draw(Image.new("RGB", (10, 10)))
    text_width = max(int(probe.textlength(line, font=body_font)) for line in lines)
    width = max(760, text_width + 2 * PAD_X + 4)
    height = TITLE_H + PAD_Y + LINE_HEIGHT * len(lines) + PAD_Y

    img = Image.new("RGB", (width, height), BG)
    draw = ImageDraw.Draw(img)

    draw.rectangle([0, 0, width, TITLE_H], fill=BAR)
    title = f"outputs/01_osama/{txt_path.name}  -  Oracle Database 23ai Free, SQL*Plus output"
    draw.text((PAD_X, 10), title, font=title_font, fill=BAR_TEXT)

    y = TITLE_H + PAD_Y
    for line in lines:
        draw.text((PAD_X, y), line, font=body_font, fill=TEXT)
        y += LINE_HEIGHT

    draw.rectangle([0, 0, width - 1, height - 1], outline=BORDER, width=1)

    png_path = txt_path.with_suffix(".png")
    img.save(png_path, "PNG", optimize=True)
    return png_path


def main() -> None:
    files = sorted(OUT_DIR.glob("*.txt"))
    if not files:
        raise SystemExit(f"No .txt outputs found in {OUT_DIR}")
    for txt in files:
        png = render(txt)
        print(f"rendered {png.relative_to(ROOT)} ({png.stat().st_size // 1024} KB)")


if __name__ == "__main__":
    main()
