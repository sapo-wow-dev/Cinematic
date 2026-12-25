"""Contact sheets of the lab's pictures, to look many over at once.
  python -I Tools/vitals-lab/sheet.py <out.jpg> <columns> <width of each> <picture[=label]>..."""
import pathlib, sys
from PIL import Image, ImageDraw, ImageFont

OUT = pathlib.Path(__file__).resolve().parent / "out"


def sheet(out, columns, width, items):
    font = ImageFont.truetype("arial.ttf", 15)
    cells = []
    for item in items:
        path, _, label = item.partition("=")
        im = Image.open(OUT / path).convert("RGB")
        im = im.resize((width, width * im.height // im.width), Image.LANCZOS)
        cells.append((im, label or pathlib.Path(path).stem))
    high = max(im.height for im, _ in cells) + 22
    rows = -(-len(cells) // columns)
    page = Image.new("RGB", (columns * (width + 6), rows * high), (20, 20, 22))
    draw = ImageDraw.Draw(page)
    for i, (im, label) in enumerate(cells):
        x, y = i % columns * (width + 6), i // columns * high
        draw.text((x + 3, y + 2), label, fill=(235, 235, 235), font=font)
        page.paste(im, (x, y + 20))
    page.save(OUT / out, quality=88)


if __name__ == "__main__":
    sheet(sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), sys.argv[4:])
