"""Makes the class looks' textures small enough to ship. Run it last, after the make_*.py that draw them and make_class_sd.py:

    python Media/pack_textures.py Shaman Druid ...   (files Textures/<Name>[A-Z]*.tga)

1. A picture with a ...Small beside it is taken out: it was only drawn over 512 pixels wide on screen (the user, 2026-12-29).
   (make_class_sd.py reads it: to make SD pictures again, draw the class again first.)
2. Colors and see-through go in steps of 4 of 256, 2 off at most; clear and solid stay so. A third less to download.
3. Run-length TGA, the way most of our shipped textures are. Each file is read back before it replaces the old one."""
import glob
import io
import os
import re
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'Textures')
STEP = 4


def rounded(a):
    old = a.astype(int)
    new = np.minimum(255, (old + STEP // 2) // STEP * STEP)
    new[old == 255] = 255
    alpha = new[..., 3]
    alpha[(old[..., 3] > 0) & (alpha == 0)] = 1
    return new.astype(np.uint8)


def pack(path):
    with open(path, 'rb') as f:
        old = f.read()
    im = Image.open(io.BytesIO(old))
    if im.mode != 'RGBA':
        return len(old), len(old), 'not 32 bits a pixel'
    was = np.asarray(im)
    now = rounded(was)
    out = io.BytesIO()
    Image.fromarray(now, 'RGBA').save(out, 'TGA', compression='tga_rle', orientation=1 if old[17] & 32 else -1)
    new = out.getvalue()
    back = np.asarray(Image.open(io.BytesIO(new)))
    if new[2] != 10 or new[12:18] != old[12:18] or not np.array_equal(back, now) or np.abs(back.astype(int) - was).max() > STEP // 2:
        return len(old), len(old), 'not the same after packing'
    if new != old:
        with open(path + '.tmp', 'wb') as f:
            f.write(new)
        os.replace(path + '.tmp', path)
    return len(old), len(new), None


if __name__ == '__main__':
    names = sys.argv[1:]
    if not names:
        sys.exit(__doc__)
    files = sorted(f for f in glob.glob(os.path.join(ROOT, '*.tga')) if any(re.match(re.escape(n) + '[A-Z]', os.path.basename(f)) for n in names))
    before = sum(map(os.path.getsize, files))
    large = [f for f in files if os.path.exists(f[:-4] + 'Small.tga')]
    for path in large:
        os.remove(path)
    files = [f for f in files if f not in large]
    with ProcessPoolExecutor(6) as pool:
        done = list(pool.map(pack, files, chunksize=8))
    for path, (_, _, wrong) in zip(files, done):
        if wrong:
            print('LEFT ALONE', os.path.basename(path), wrong)
    print('%d files, %d large ones out: %.1f MB -> %.1f MB' % (len(files), len(large), before / 1e6, sum(d[1] for d in done) / 1e6))
    sys.exit(any(d[2] for d in done))
