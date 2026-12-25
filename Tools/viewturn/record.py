"""Film the World of Warcraft window while an in-game test runs (Follow while moving, moveReal).

  python -I Tools/viewturn/record.py [max_seconds] [fps]     (run it in the background, BEFORE the test; fps 50, motion.py takes 60)
  python -I Tools/viewturn/record.py stop              (ends the film cleanly)

Writes Tools/viewturn/last.mkv: the game window at 960 wide, a steady 50 frames per second (frame i = i / 50 s),
Windows Graphics Capture through ffmpeg's gfxcapture. Matroska so a killed recorder still leaves a playable file.
The film is lined up with the test's log by the white flashes the test shows (analyze.py does that).
"""
import pathlib
import subprocess
import sys
import time

HERE = pathlib.Path(__file__).resolve().parent
OUT = HERE / "last.mkv"
FLAG = HERE / "stop.flag"
FPS = 50


def main():
    if len(sys.argv) > 1 and sys.argv[1] == "stop":
        FLAG.write_text("stop")
        print("stop asked")
        return
    cap = sys.argv[1] if len(sys.argv) > 1 else "1500"
    fps = int(sys.argv[2]) if len(sys.argv) > 2 else FPS
    FLAG.unlink(missing_ok=True)
    cmd = [
        "ffmpeg", "-hide_banner", "-loglevel", "error", "-y",
        "-f", "lavfi", "-i", "gfxcapture=window_title='World of Warcraft':max_framerate=60:capture_cursor=0,hwdownload,format=bgra",
        "-vf", "fps=%d,scale=960:-2" % fps, "-t", cap,
        "-c:v", "libx264", "-preset", "ultrafast", "-crf", "26", "-pix_fmt", "yuv420p", str(OUT),
    ]
    p = subprocess.Popen(cmd, stdin=subprocess.PIPE)
    print("filming to", OUT, "(max", cap, "s); stop with: python -I Tools/viewturn/record.py stop", flush=True)
    t0 = time.time()
    while p.poll() is None:
        if FLAG.exists():
            try:
                p.stdin.write(b"q")
                p.stdin.flush()
            except OSError:
                pass
            FLAG.unlink(missing_ok=True)
            break
        time.sleep(0.2)
    p.wait(timeout=30)
    print("filmed %.0f s, ffmpeg exit %s" % (time.time() - t0, p.returncode))


if __name__ == "__main__":
    main()
