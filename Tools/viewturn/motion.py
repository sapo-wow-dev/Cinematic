"""How the picture turned, film frame by film frame, round moments the test's log names (Follow Turns' probe, 2026-12-24).

  python -I Tools/viewturn/motion.py <film.mkv> <log.txt> [name part]

Log lines it reads:
  CAPTURE flash N gt=...              white flashes: they line the film up with the game's clock
  CAPTURE yard id=<name> from=... to=... deg=...   a turn of the view of known size: pixels to degrees
  CAPTURE look id=<name> from=... to=...  a stretch to print: degrees moved in each film frame, + = the yardstick's way

The camera goes round your character, so what's behind them slides one way and what's in front the other: only a strip
of background is read. Small patches of it are looked for in the next frame, both ways and a little up and down; ones
that didn't change (game windows, sky) don't vote, and the biggest group that agrees wins. A film frame that repeats
the last one (the game drew no new picture) prints as "." and is left out.
"""
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

import numpy as np
from scipy.signal import fftconvolve

W, H = 480, 300
Y0, Y1 = 28, 140  # the background strip
P, R, V = 24, 150, 5  # patch size, furthest move sideways and up or down (px a frame)


def ffprobe_fps(film):
    out = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries", "stream=r_frame_rate",
                          "-of", "csv=p=0", film], capture_output=True, text=True).stdout.strip()
    a, b = out.split("/")
    return float(a) / float(b)


def flash_onsets(film):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", film, "-vf", "scale=48:30,format=gray", "-f", "rawvideo", "-"],
                         stdout=subprocess.PIPE).stdout
    m = np.frombuffer(raw[:len(raw) // 1440 * 1440], np.uint8).reshape(-1, 1440).mean(axis=1)
    on = m > 200
    return [i for i in range(len(on)) if on[i] and (i == 0 or not on[i - 1])]


def grab(film, start, secs):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-threads", "2", "-ss", "%.4f" % max(0, start), "-i", film, "-t", "%.3f" % secs,
                          "-vf", "scale=%d:%d,format=gray" % (W, H), "-f", "rawvideo", "-"], stdout=subprocess.PIPE).stdout
    n = len(raw) // (W * H)
    return np.frombuffer(raw[:n * W * H], np.uint8).reshape(n, H, W).astype(np.float64)


def find(p, area):
    """Where patch p sits best in area (normalized match): (row, column, score), the column to a part of a pixel."""
    q = p - p.mean()
    num = fftconvolve(area, q[::-1, ::-1], mode="valid")
    ones = np.ones_like(p)
    s1 = fftconvolve(area, ones, mode="valid")
    s2 = fftconvolve(area * area, ones, mode="valid")
    den = np.sqrt(np.maximum(s2 - s1 * s1 / p.size, 1.0) * (q * q).sum())
    c = num / den
    y, x = np.unravel_index(int(c.argmax()), c.shape)
    best = float(c[y, x])
    part = 0.0
    if 0 < x < c.shape[1] - 1:
        a, b, d = c[y, x - 1], c[y, x], c[y, x + 1]
        k = a - 2 * b + d
        part = 0.5 * (a - d) / k if k < 0 else 0.0
    return y, x + part, best


SPOTS = [(y, x) for y in range(Y0, Y1 - P, P) for x in range(8, W - P - 8, 20)]


def windows(film, start, end):
    """The spots a game window covers: most of the film shows the same picture there, wherever the view points. (Run qed1d:
    their few changed pixels voted "didn't move" and won over a fast turn.)"""
    with ThreadPoolExecutor(6) as pool:
        got = list(pool.map(lambda t: grab(film, t, 0.05)[:1], np.linspace(start + 1, end, 40)))
    f = np.concatenate([g for g in got if len(g)])
    mid = np.median(f, axis=0)
    off = np.median(np.abs(f - mid), axis=0)
    return {(y, x) for y, x in SPOTS if (off[y:y + P, x:x + P] < 3).mean() > 0.3}


def step(a, b, skip=()):
    """Sideways px from picture a to b. "." : the same picture; None: can't be read."""
    if np.abs(a - b).mean() < 0.12:
        return "."
    votes = []
    for y, x in SPOTS:
        if (y, x) in skip:
            continue
        p = a[y:y + P, x:x + P]
        if p.std() < 7:
            continue
        if np.abs(p - b[y:y + P, x:x + P]).mean() < 0.8:
            votes.append(0.0)  # (scenery that stayed: outvotes a player running past)
            continue
        x0, x1, y0 = max(0, x - R), min(W, x + P + R), y - V
        fy, fx, score = find(p, b[y0:y + P + V, x0:x1])
        if score > 0.75:
            votes.append(x0 + fx - x)
    if len(votes) < 4:
        return None
    v = np.sort(np.array(votes))
    best = max(((v[(v >= m - 2 - abs(m) * 0.12) & (v <= m + 2 + abs(m) * 0.12)]) for m in v), key=len)
    return float(np.median(best)) if len(best) >= max(4, 0.25 * len(v)) else None


def moves(film, start, secs, skip=()):
    f = grab(film, start, secs)
    out, last = [], f[0] if len(f) else None
    for i in range(1, len(f)):
        s = step(last, f[i], skip)
        if s != ".":
            last = f[i]
        out.append(s)
    return out


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    film, log = sys.argv[1], sys.argv[2]
    part = sys.argv[3] if len(sys.argv) > 3 else ""
    fps = ffprobe_fps(film)
    flashes, yards, looks = [], [], []
    for line in open(log, encoding="utf-8", errors="replace"):
        m = re.search(r"CAPTURE flash \d+ gt=([\d.]+)", line)
        if m:
            flashes.append(float(m.group(1)))
        m = re.search(r"CAPTURE yard id=(.+?) from=([\d.]+) to=([\d.]+) deg=(-?[\d.]+)", line)
        if m:
            yards.append((m.group(1), float(m.group(2)), float(m.group(3)), float(m.group(4))))
        m = re.search(r"CAPTURE look id=(.+?) from=([\d.]+) to=([\d.]+)", line)
        if m and part in m.group(1):
            looks.append((m.group(1), float(m.group(2)), float(m.group(3))))
    onsets = flash_onsets(film)
    if len(onsets) < len(flashes) or not flashes:
        sys.exit("FAIL: %d flashes in the film, %d in the log: can't line them up" % (len(onsets), len(flashes)))
    offs = [i / fps - g for i, g in zip(onsets[-len(flashes):], flashes)]
    off = float(np.median(offs))
    print("film %.0f fps = game %+.3f s, worst flash %.0f ms off" % (fps, off, 1000 * max(abs(o - off) for o in offs)))
    skip = windows(film, min(flashes) + off, max([x[2] for x in looks + yards]) + off)
    print("%d of %d spots are game windows, left out" % (len(skip), len(SPOTS)))
    with ThreadPoolExecutor(6) as pool:
        # (Your own turn has no still moment round it: exactly its stretch.)
        pad = [(0, 0) if y[0] == "your turn" else (0.15, 0.4) for y in yards]
        yd = list(pool.map(lambda y: moves(film, y[0][1] + off - y[1][0], y[0][2] - y[0][1] + y[1][1], skip), zip(yards, pad)))
        ld = list(pool.map(lambda x: moves(film, x[1] + off, x[2] - x[1], skip), looks))
    ks = []
    for (name, _, _, deg), px in zip(yards, yd):
        got = [v for v in px if v not in (None, ".")]
        ks.append(sum(got) / deg)
        print("known turn %s: %.0f px for %g deg = %.2f px a degree, %d frames unread" % (name, sum(got), deg, ks[-1], px.count(None)))
    if not ks:
        sys.exit("FAIL: no turn of known size in the log")
    k = float(np.median(ks))
    for (name, a, b), px in zip(looks, ld):
        deg = [v if v in (None, ".") else v / k for v in px]
        v, gap = [], 1
        for d in deg:
            if d == ".":
                gap += 1
                continue
            if d is not None:
                v.append(d * fps / gap)
            gap = 1
        jump = max([abs(v[i] - v[i - 1]) for i in range(1, len(v))] or [0])
        flips, sign = 0, 0
        for x in v:
            s = 0 if abs(x) < 6 else 1 if x > 0 else -1
            if s:
                flips += sign != 0 and s != sign
                sign = s
        print("\n== %s (%.2f s): net %+.1f deg, fastest %.0f deg/s, biggest speed change %.0f, direction changes %d, %d pictures, %d unread" % (
            name, b - a, sum(d for d in deg if d not in (None, ".")), max([abs(x) for x in v] or [0]), jump, flips,
            len(deg) - deg.count("."), deg.count(None)))
        for i in range(0, len(deg), 15):
            print("  %+.3f  %s" % (i / fps, " ".join("   .  " if d == "." else "   ?  " if d is None else "%+6.2f" % d for d in deg[i:i + 15])))


if __name__ == "__main__":
    main()
