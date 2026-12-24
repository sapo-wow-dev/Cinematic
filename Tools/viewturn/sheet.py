"""Contact sheets of a filmed Follow while moving run: each walk's frames round its first step and its stop, to read by eye
(is the character seen from the side or from behind?). This worked where analyze.py's shift estimate did not (run qab26).

python -I Tools/viewturn/sheet.py <film.mkv> <log.txt> <out.png>

Needs the log's CAPTURE lines and the white flashes (as many in the film as in the log).
"""
import io
import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import analyze  # noqa: E402

FROM_MOVE = [-0.2, 0.0, 0.2, 0.4, 0.6, 0.8, 1.0, 1.2, 1.4, 1.6, 1.8, 2.0, 2.2, 2.5, 3.0, 4.0]
FROM_STOP = [-0.2, 0.0, 0.2, 0.4, 0.6, 0.8, 1.2, 1.6, 2.0, 2.4, 2.6, 2.8, 3.0, 3.4, 4.0, 4.8]
COLS = 8
TW, TH = 240, 152


def main():
    film, log, out = sys.argv[1:4]
    flashes, trials = analyze.read_log(log)
    w, h = analyze.probe_size(film)
    _, onsets = analyze.flash_onsets(film, w, h)
    if len(onsets) != len(flashes):
        sys.exit("flashes: %d in the film, %d in the log: can't line them up" % (len(onsets), len(flashes)))
    offs = [i / analyze.FPS - f[1] for i, f in zip(onsets, flashes)]
    off = float(np.median(offs))
    print("film = game %+.3f s, worst flash %.0f ms" % (off, 1000 * max(abs(o - off) for o in offs)))
    crop = "crop=%d:%d:%d:%d,scale=%d:%d" % (w * 0.62, h * 0.63, w * 0.19, h * 0.26, TW, TH)
    walks = [t for t in trials if t.get("move") and t.get("stop")]

    def grab(at):
        return subprocess.run(["ffmpeg", "-v", "error", "-threads", "1", "-ss", "%.3f" % (at + off), "-i", film, "-frames:v", "1",
                               "-vf", crop, "-f", "image2pipe", "-c:v", "png", "-"], capture_output=True).stdout

    marks = [("move", dt) for dt in FROM_MOVE] + [("stop", dt) for dt in FROM_STOP]
    stem, ext = os.path.splitext(out)
    for n, t in enumerate(walks):  # one picture a walk, big enough to read
        im = Image.new("RGB", (TW * COLS, (TH + 2) * (len(marks) // COLS)))
        d = ImageDraw.Draw(im)
        with ThreadPoolExecutor(4) as pool:
            pngs = list(pool.map(grab, [t[what] + dt for what, dt in marks]))
        for i, ((what, dt), png) in enumerate(zip(marks, pngs)):
            if not png:
                continue
            at = t[what] + dt
            x, y = i % COLS * TW, i // COLS * (TH + 2)
            im.paste(Image.open(io.BytesIO(png)).convert("RGB"), (x, y))
            on = t.get("on") and t.get("off") and t["on"] <= at <= t["off"]
            d.rectangle((x, y, x + TW, y + 12), fill=(0, 0, 0))
            d.text((x + 2, y), "%s %s%+.1f%s" % (t.get("id"), what, dt, " FOLLOW ON" if on else ""), fill=(255, 255, 0))
        im.save("%s-%d%s" % (stem, n + 1, ext))
        print("%s: %s-%d%s" % (t.get("id"), stem, n + 1, ext))


if __name__ == "__main__":
    main()
