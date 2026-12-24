"""Read how the game's view turned, from the film (record.py) and the test's log (moveReal "CAPTURE" lines).

  python -I Tools/viewturn/analyze.py <film.mkv> <log.txt>

The film's frame i is at i / 50 s. The test's white flashes (CAPTURE flash N gt=...) are found in the film (the whole frame
goes bright) and give film time = game time + offset. The view's turn is the sideways shift of the background between
two frames (phase correlation on a band of sky and buildings, away from the character and the HUD). The yardstick is the
test's own turn of the view (MoveViewLeft at a logged speed over logged times), so pixels become degrees.
"""
import re
import subprocess
import sys

import numpy as np

FPS = 50
W = 960


def frames(film, vf, w, h):
    cmd = ["ffmpeg", "-hide_banner", "-loglevel", "error", "-i", film, "-vf", vf, "-f", "rawvideo", "-pix_fmt", "gray", "-"]
    p = subprocess.Popen(cmd, stdout=subprocess.PIPE)
    size = w * h
    while True:
        buf = p.stdout.read(size)
        if len(buf) < size:
            break
        yield np.frombuffer(buf, dtype=np.uint8).reshape(h, w)
    p.wait()


def probe_size(film):
    out = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries", "stream=width,height", "-of", "csv=p=0", film],
                         capture_output=True, text=True).stdout.strip().split(",")
    return int(out[0]), int(out[1])


def read_log(path):
    flashes, trials = [], []
    for line in open(path, encoding="utf-8", errors="replace"):
        m = re.search(r"CAPTURE flash (\d+) gt=([\d.]+)\s*(.*)", line)
        if m:
            flashes.append((int(m.group(1)), float(m.group(2)), m.group(3).strip()))
        m = re.search(r"CAPTURE trial (.*)", line)
        if m:
            d = {}
            for kv in re.findall(r"(\w+)=(.+?)(?=\s\w+=|$)", m.group(1).strip()):
                d[kv[0]] = kv[1]
            for k in ("turn0", "turn1", "move", "on", "off", "stop", "rate", "speed", "angle", "style"):
                v = d.get(k)
                d[k] = None if v in (None, "nil") else float(v) if re.match(r"^-?[\d.]+$", v) else v
            trials.append(d)
    return flashes, trials


def flash_onsets(film, w, h):
    means = []
    for f in frames(film, "scale=48:-2", 48, 30):
        means.append(float(f.mean()))
    means = np.array(means)
    on = means > 200  # our flash is full white (255); a bright spell or a lit scene reached only about 75
    onsets = [i for i in range(len(on)) if on[i] and (i == 0 or not on[i - 1])]
    return means, onsets


def shifts(film, w, h):
    """Sideways shift in px of each frame against the one before (NaN where it can't be read)."""
    x0, x1 = int(w * 0.06), int(w * 0.84)
    y0, y1 = int(h * 0.08), int(h * 0.36)
    cw, ch = (x1 - x0) // 2 * 2, (y1 - y0) // 2 * 2  # even sizes: ffmpeg pads an odd crop and the rows slip
    vf = "crop=%d:%d:%d:%d" % (cw, ch, x0, y0)
    win = np.outer(np.hanning(ch), np.hanning(cw))
    out = [np.nan]
    prev = None
    for f in frames(film, vf, cw, ch):
        a = (f.astype(np.float64) - f.mean()) * win
        fa = np.fft.rfft2(a)
        if prev is not None:
            r = prev * np.conj(fa)
            r /= np.abs(r) + 1e-9
            c = np.fft.irfft2(r, s=a.shape)
            iy, ix = np.unravel_index(np.argmax(c), c.shape)
            row = c[iy]
            l, ce, rr = row[(ix - 1) % cw], row[ix], row[(ix + 1) % cw]
            d = l - 2 * ce + rr
            sx = ix + (0.0 if d == 0 else 0.5 * (l - rr) / d)
            if sx > cw / 2:
                sx -= cw
            out.append(sx)
        prev = fa
    return np.array(out)


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        sys.exit(1)
    film, logp = sys.argv[1], sys.argv[2]
    w, h = probe_size(film)
    flashes, trials = read_log(logp)
    means, onsets = flash_onsets(film, w, h)
    print("film %dx%d, %d frames (%.1f s); %d flashes seen in the film, %d in the log" % (w, h, len(means), len(means) / FPS, len(onsets), len(flashes)))
    if len(onsets) < len(flashes):
        print("FAIL: fewer flashes in the film than in the log; cannot line them up")
        sys.exit(2)
    # the film may hold flashes from before the test (none expected); align the LAST len(flashes) onsets
    use = onsets[-len(flashes):]
    offs = [use[i] / FPS - flashes[i][1] for i in range(len(flashes))]
    off = float(np.median(offs))
    print("clock offset film = game + %.3f s (flash residuals max %.0f ms)" % (off, 1000 * max(abs(o - off) for o in offs)))
    cache = film + ".shifts.npy"
    try:
        sh = np.load(cache)
    except OSError:
        sh = shifts(film, w, h)
        np.save(cache, sh)
    # frames inside a flash are white: not readable
    bad = np.zeros(len(sh), dtype=bool)
    for i in use:
        bad[max(0, i - 2):min(len(bad), i + int(0.4 * FPS))] = True
    sh = np.where(bad, np.nan, sh)

    def fr(gt):
        return int(round((gt + off) * FPS))

    # the yardstick: px per degree from the turns we made ourselves (rate in deg/s, over turn0..turn1)
    ks = []
    for t in trials:
        if t.get("turn0") and t.get("turn1") and t.get("rate"):
            a, b = fr(t["turn0"]) + 3, fr(t["turn1"]) - 1
            seg = sh[a:b]
            seg = seg[~np.isnan(seg)]
            if len(seg) >= 4:
                ks.append(float(np.median(seg)) * FPS / t["rate"])
    if not ks:
        print("FAIL: no calibration turn could be read")
        sys.exit(3)
    k = float(np.median(ks))
    print("calibration: px per degree (film scale) %s -> %.2f  (spread %.0f%%)" % (", ".join("%.2f" % x for x in ks), k, 100 * (max(ks) - min(ks)) / abs(k)))
    deg = sh * FPS / k / FPS  # degrees moved in that frame, + = the way OUR turn went (the view moving away from behind)

    def series(t0, t1):
        return deg[fr(t0):fr(t1)]

    for t in trials:
        move, stop = t.get("move"), t.get("stop")
        fl = [f for f in flashes if f[2] == t["id"]]
        print("\n== %s  (style %s, swing speed %s, turn %s deg, %s)" % (t["id"], int(t["style"]), int(t["speed"]), t.get("angle"), t["mode"]))
        if not move or not fl:
            print("  no walk or no flash for it")
            continue
        start = fl[0][1] + 0.4
        # the view's offset from behind (deg, + = turned our way): from the start of the trial to now
        total = np.nan_to_num(series(start, stop + 3.6))
        cum = np.cumsum(total)
        base_i = fr(start)

        def off_at(gt):
            i = fr(gt) - base_i
            return float(cum[min(max(i, 0), len(cum) - 1)])
        at_move = off_at(move)
        print("  view turned %+.0f deg from behind when you started to walk (asked %s)" % (at_move, t.get("angle")))
        # restoring rate = -(the shift): the view coming back toward behind
        step = 0.25
        row, tt = [], move - 0.25
        while tt < stop + 3.0:
            seg = series(tt, tt + step)
            seg = seg[~np.isnan(seg)]
            row.append("%+.1fs %+4.0f" % (tt - move, -float(np.mean(seg)) * FPS) if len(seg) else "%+.1fs   ?" % (tt - move))
            tt += step
        print("  restoring rate, deg/s, per 0.25 s from the first step:")
        for i in range(0, len(row), 8):
            print("   " + " | ".join(row[i:i + 8]))
        # numbers
        rate = -np.nan_to_num(series(move - 0.2, stop + 3.2)) * FPS
        thr = 15
        first = next((j for j in range(len(rate) - 1) if rate[j] > thr and rate[j + 1] > thr), None)
        delay = None if first is None else first / FPS - 0.2
        print("  first sustained turn back (>%d deg/s): %s s after you started" % (thr, "%.2f" % delay if delay is not None else "never"))
        print("  peak %.0f deg/s; undone by the stop %.0f of %.0f deg; at stop+3 s the view is %+.0f deg from behind" % (
            float(np.nanmax(rate)) if len(rate) else 0, at_move - off_at(stop), at_move, off_at(stop + 3.0)))
        if t.get("on"):
            print("  game's follow seen on %.2f s after you started%s" % (t["on"] - move, ", off %.2f s after you stopped" % (t["off"] - stop) if t.get("off") else ""))
        if t.get("off"):
            tail = [float(np.nanmean(-series(t["off"] + a, t["off"] + b))) * FPS for a, b in ((0, 0.5), (0.5, 1), (1, 2), (2, 3))]
            print("  after the style went back: turn back %s deg/s (0-0.5, 0.5-1, 1-2, 2-3 s)" % ", ".join("%+.0f" % x for x in tail))


if __name__ == "__main__":
    main()
