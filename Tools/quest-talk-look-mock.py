"""Quest Vision's Dialogue, Parchment look: today beside a proposed one, at the game's pixel size (UI scale 0.64 on a
1440 high screen: 1.2 px a unit), in the game's own art. Sizes are Visions/QuestTalk.lua's. The letters are a stand-in
(Marcellus for Friz Quadrata, Constantia for Morpheus: the game's fonts aren't in its art export).
python -I Tools/quest-talk-look-mock.py -> Tools/style-lab/out/quest-talk-look-mock.png (git-ignored: game art)"""
import pathlib, struct
from PIL import Image, ImageChops, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "Tools/style-lab/out/quest-talk-look-mock.png"
GAME = pathlib.Path("C:/Program Files (x86)/World of Warcraft/_forever_")
ART = GAME / "BlizzardInterfaceArt/Interface"
S = 1.2
WORDS, PAD_X, PAD_Y, FACE = 360, 16, 12, 54
WIDE = WORDS + FACE // 2 + 6 + PAD_X


def u(v):
    return int(round(v * S))


def blp(name):
    path = ART / name
    d = path.read_bytes()
    if d[8] == 3:  # (plain BGRA: Pillow can't read these)
        w, h = struct.unpack("<II", d[12:20])
        at = struct.unpack("<I", d[20:24])[0]
        return Image.frombytes("RGBA", (w, h), d[at:at + w * h * 4], "raw", "BGRA")
    return Image.open(path).convert("RGBA")


def font(kind, size):
    path = {"friz": ROOT / "Fonts/Marcellus-Regular.ttf", "head": "C:/Windows/Fonts/constanb.ttf",
            "red": ROOT / "Fonts/Marcellus-Regular.ttf"}[kind]
    return ImageFont.truetype(str(path), u(size))


def tint(im, rgb):
    r, g, b, a = im.split()
    return Image.merge("RGBA", [c.point(lambda v, k=k: int(v * k)) for c, k in zip((r, g, b), rgb)] + [a])


def put(to, im, x, y, w=None, h=None):
    if w:
        im = im.resize((max(1, u(w)), max(1, u(h))), Image.LANCZOS)
    to.alpha_composite(im, (u(x), u(y)))


def wrap(words, f, wide):
    lines, line = [], ""
    for word in words.split():
        trial = (line + " " + word).strip()
        if f.getlength(trial) > u(wide):
            lines.append(line)
            line = word
        else:
            line = trial
    return lines + [line]


def text(to, x, y, words, kind="friz", size=13, color=(0, 0, 0), alpha=1.0, shadow=None, wide=None, anchor="la", gap=1.18):
    """Returns the height it took, in units."""
    f = font(kind, size)
    lines = wrap(words, f, wide) if wide else [words]
    layer = Image.new("RGBA", to.size)
    d = ImageDraw.Draw(layer)
    for i, line in enumerate(lines):
        at = (u(x), u(y + i * size * gap))
        if shadow:
            d.text((at[0] + 1, at[1] + 1), line, font=f, fill=shadow + (255,), anchor=anchor)
        d.text(at, line, font=f, fill=tuple(color) + (255,), anchor=anchor)
    if alpha < 1:
        layer.putalpha(layer.getchannel("A").point(lambda v: int(v * alpha)))
    to.alpha_composite(layer)
    return len(lines) * size * gap


EDGE8 = blp("Tooltips/UI-Tooltip-Border.blp")


def border(to, x, y, w, h, rgb, size=14):
    """A backdrop's edge: the strip's eight pieces (left, right, top, bottom turned, four corners)."""
    n = EDGE8.height
    piece = [tint(EDGE8.crop((i * n, 0, i * n + n, n)), rgb) for i in range(8)]
    put(to, piece[0], x, y + size, size, h - 2 * size)
    put(to, piece[1], x + w - size, y + size, size, h - 2 * size)
    put(to, piece[2].rotate(-90), x + size, y, w - 2 * size, size)
    put(to, piece[3].rotate(-90), x + size, y + h - size, w - 2 * size, size)
    for i, (cx, cy) in enumerate(((x, y), (x + w - size, y), (x, y + h - size), (x + w - size, y + h - size))):
        put(to, piece[4 + i], cx, cy, size, size)


PAGE = blp("QuestFrame/QuestBG.blp").crop((0, 10, 300, 335))
QUEST = blp("QuestFrame/QuestBG.blp")
MASK = blp("CHARACTERFRAME/TempPortraitAlphaMask.blp")
NPC = blp("CHARACTERFRAME/TemporaryPortrait-Male-Human.blp")
RING = blp("COMMON/portrait-ring-withbg.blp")


def half(w, h, part):  # (SetArtFitted: the page's top or bottom half, cropped to the shape)
    pw, ph = PAGE.size
    keep = min(ph / 2, pw * h / w)
    return PAGE.crop((0, 0, pw, int(keep))) if part == "top" else PAGE.crop((0, int(ph - keep), pw, ph))


def old_panel(to, x, y, w, h, part):
    put(to, half(w, h, part), x + 3, y + 3, w - 6, h - 6)
    border(to, x, y, w, h, (0.45, 0.33, 0.16))


def new_panel(to, x, y, w, h):
    """The quest page's own bottom right corner, mirrored into the other three: torn on all four sides, no fold, no
    seam (both sides of the middle are the same pixels). 4 textures, SetTexCoord only."""
    px, py = 298, 335  # (the page's torn corner in QuestBG)
    part = QUEST.crop((int(px - w / 2), int(py - h / 2), px, py)).resize((u(w / 2), u(h / 2)), Image.LANCZOS)
    flip, turn = Image.FLIP_LEFT_RIGHT, Image.FLIP_TOP_BOTTOM
    x0, y0 = u(x), u(y)
    to.alpha_composite(part, (x0 + part.width, y0 + part.height))
    to.alpha_composite(part.transpose(flip), (x0, y0 + part.height))
    to.alpha_composite(part.transpose(turn), (x0 + part.width, y0))
    to.alpha_composite(part.transpose(flip).transpose(turn), (x0, y0))


def face(to, cx, cy, size, ring):
    inner = size - 6
    im = NPC.resize((u(inner), u(inner)), Image.LANCZOS)
    im.putalpha(ImageChops.multiply(im.getchannel("A"), MASK.resize(im.size, Image.LANCZOS).getchannel("A")))
    if ring == "flat":
        put(to, tint(MASK, (0.45, 0.33, 0.16)), cx - size / 2, cy - size / 2, size, size)
        put(to, im, cx - inner / 2, cy - inner / 2)
    else:
        put(to, im, cx - inner / 2, cy - inner / 2)
        n = u(size + 6)
        big = Image.new("L", (n * 4, n * 4))
        d = ImageDraw.Draw(big)
        ring_im = Image.new("RGBA", (n * 4, n * 4))
        rd = ImageDraw.Draw(ring_im)
        for i, c in enumerate(((38, 24, 10), (120, 82, 38), (196, 148, 78), (134, 92, 44), (40, 26, 12))):
            k = i * 4 * 1.2
            rd.ellipse((k, k, n * 4 - 1 - k, n * 4 - 1 - k), outline=c + (255,), width=8)
        put(to, ring_im.resize((n, n), Image.LANCZOS), cx - (size + 6) / 2, cy - (size + 6) / 2)


def button(to, x, y, w, words):
    for cut, bx, bw in (((0, 0, 12, 22), x, 12), ((12, 0, 68, 22), x + 12, w - 24), ((68, 0, 80, 22), x + w - 12, 12)):
        put(to, BUTTON.crop(cut), bx, y, bw, 22)
    text(to, x + w / 2, y + 11, words, size=12, color=(255, 209, 0), shadow=(0, 0, 0), anchor="mm")


BUTTON = blp("BUTTONS/UI-Panel-Button-Up.blp")
BANG, ASK = blp("GossipFrame/AvailableQuestIcon.blp"), blp("GossipFrame/ActiveQuestIcon.blp")
INK, DIM, NAME = (0, 0, 0), (115, 102, 84), (102, 69, 26)
TALK = ("Something has been taking the turnips at night, and nobody here is brave enough to keep watch. Would you? "
        "You would have to sit out by the scarecrow, mind, and it gets cold.")
ROWS = ((BANG, "The Turnip Thief"), (ASK, "Fence Mending"), (None, "Goodbye"))


def old(to, x, y, offer):
    lx, high = x + FACE // 2 + 6, 7 * 13 * 1.18 + 12 + 18 + PAD_Y * 2 + (21 if offer else 0)
    old_panel(to, x, y, WIDE, high, "top")
    at = y + PAD_Y
    text(to, lx, at, "Farmer Brennick", size=10, color=NAME, shadow=(0, 0, 0))
    at += 15
    if offer:
        text(to, lx, at, "The Turnip Thief", "head", 18, shadow=(125, 89, 13))
        at += 21
    text(to, lx, at + 1, TALK, wide=WORDS)
    text(to, x + WIDE / 2, y + high - 9, "1 / 2", size=10, color=NAME, shadow=(0, 0, 0), alpha=.5, anchor="ms")
    text(to, x + WIDE - 12, y + high - 9, ">>", size=10, color=(128, 128, 128), shadow=(0, 0, 0), anchor="rs")
    face(to, x + 4, y + 4, FACE, "flat")
    y += high + 6
    if not offer:
        old_panel(to, x, y, WIDE, 84, "bottom")
        for i, (icon, words) in enumerate(ROWS):
            row = y + 12 + i * 20
            text(to, x + 10, row + 10, str(i + 1), color=DIM, alpha=.5, anchor="lm")
            if icon:
                put(to, icon, x + 30, row + 2, 16, 16)
            text(to, x + 52, row + 10, words, anchor="lm")
        return
    old_panel(to, x, y, WIDE, 122, "bottom")
    text(to, x + 14, y + 18, "Quest Objectives", "head", 18, shadow=(125, 89, 13))
    text(to, x + 14, y + 44, "Catch the thief in Farmer Brennick's turnip field.", wide=WIDE - 28)
    button(to, x + 88, y + 76, 110, "Accept")
    button(to, x + 212, y + 76, 110, "Decline")
    text(to, x + WIDE - 10, y + 112, "Show the game's window", size=10, color=(128, 128, 128), shadow=(0, 0, 0), anchor="rs")


def rule(to, x, y, w):  # (one white texture with a gradient each side, in brown)
    for i in range(u(w)):
        k = i / u(w)
        to.alpha_composite(Image.new("RGBA", (1, max(1, u(1))), (92, 58, 22, int(150 * min(1, 5 * min(k, 1 - k))))), (u(x) + i, u(y)))


def new(to, x, y, offer):
    """One sheet: their name as the heading beside a bigger face, the words, a line, the answers."""
    left, size = 24, 64
    lx, wide = x + left, WIDE - left * 2
    lines = len(wrap(TALK, font("friz", 13), wide))
    words = lines * 13 * 1.25
    top = 56 if offer else 50
    high = top + words + 12 + (3 * 24 + 22 if not offer else 74)
    new_panel(to, x, y, WIDE, high)
    text(to, x + 56, y + 14, "The Turnip Thief" if offer else "Farmer Brennick", "head", 18, color=(56, 28, 6))
    if offer:
        text(to, x + 56, y + 33, "Farmer Brennick", size=11, color=(74, 44, 14))
    text(to, x + WIDE - left, y + 27, "1 / 2  >", size=11, color=(74, 44, 14), anchor="rm")
    text(to, lx, y + top, TALK, wide=wide, gap=1.25)
    at = y + top + words + 8
    rule(to, lx, at, wide)
    at += 8
    face(to, x + 16, y + 16, size, "bronze")
    if not offer:
        glow = Image.new("RGBA", (u(wide + 12), u(24)), (110, 62, 12, 46))
        put(to, glow, lx - 6, at)
        for i, (icon, line) in enumerate(ROWS):
            row = at + i * 24
            if icon:
                put(to, icon, lx, row + 4, 16, 16)
            text(to, lx + 24, row + 12, line, size=14, anchor="lm")
            text(to, x + WIDE - left, row + 12, str(i + 1), size=11, color=(74, 44, 14), anchor="rm")
        return
    text(to, lx, at + 3, "Catch the thief in Farmer Brennick's turnip field.", wide=wide)
    button(to, x + WIDE / 2 - 116, at + 28, 110, "Accept")
    button(to, x + WIDE / 2 + 6, at + 28, 110, "Decline")


if __name__ == "__main__":
    field = Image.open(GAME / "Screenshots/WoWScrnShot_121026_181654.png").convert("RGBA")
    cw, ch = 560, 440
    sheet = Image.new("RGBA", (cw * 2 + 12, ch * 2 + 12 + 34), (18, 18, 20, 255))
    label = ImageFont.truetype(str(ROOT / "Fonts/Marcellus-Regular.ttf"), 20)
    for col, (name, draw) in enumerate((("Today", old), ("Proposed", new))):
        ImageDraw.Draw(sheet).text((col * (cw + 12) + 14, 6), name, font=label, fill=(255, 209, 0))
        for line, offer in enumerate((False, True)):
            cell = field.crop((1610, 300, 1610 + cw, 300 + ch))
            draw(cell, 30, 24, offer)
            sheet.paste(cell, (col * (cw + 12), 34 + line * (ch + 12)))
    sheet.convert("RGB").save(OUT)
    print(OUT, sheet.size)
