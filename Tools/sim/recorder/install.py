"""Puts the recorder in the game: a folder link (a junction, as CinematicDev's)
from <client>/Interface/AddOns/CinematicRecorder to this folder, so the game
loads Tools/sim/recorder as the addon CinematicRecorder, always the repo's
copy. Restart the game after (a new addon isn't seen on /reload).

From the repo root:

    python -I Tools/sim/recorder/install.py              (Forever)
    python -I Tools/sim/recorder/install.py retail       (forever, retail, classic_era)
    python -I Tools/sim/recorder/install.py --remove [client]
    python -I Tools/sim/recorder/install.py --addon calibration [client]

--addon calibration links Tools/sim/calibstore as CinematicCalibration
instead: the calibration minutes' own saved file, loaded on demand by the
dev copy (leave it ticked; the dev copy runs with it).

Record with no other addons: at the character screen, AddOns, untick all but
CinematicRecorder (the recording's header lists what was loaded, and the
converter refuses one with others loaded).
"""
import os
import subprocess
import sys

HERE = os.path.abspath(os.path.dirname(__file__))
ADDONS = {"recorder": ("CinematicRecorder", HERE),
          "calibration": ("CinematicCalibration", os.path.join(os.path.dirname(HERE), "calibstore"))}
WOW = r"C:\Program Files (x86)\World of Warcraft"
FOLDERS = {"forever": "_forever_", "retail": "_retail_", "classic_era": "_classic_era_"}


def main():
    args = sys.argv[1:]
    remove = "--remove" in args
    args = [a for a in args if a != "--remove"]
    which = "recorder"
    if "--addon" in args:
        i = args.index("--addon")
        which = args[i + 1] if i + 1 < len(args) else ""
        del args[i:i + 2]
    if which not in ADDONS:
        sys.exit("--addon: one of " + ", ".join(ADDONS))
    name, folder = ADDONS[which]
    client = args[0] if args else "forever"
    if client not in FOLDERS:
        sys.exit("client: one of " + ", ".join(FOLDERS))
    addons = os.path.join(WOW, FOLDERS[client], "Interface", "AddOns")
    if not os.path.isdir(addons):
        sys.exit("no AddOns folder at " + addons)
    link = os.path.join(addons, name)
    if remove:
        if os.path.isdir(link):
            os.rmdir(link)  # (a junction: removes the link, not this folder)
            print("removed " + link)
        else:
            print("not there: " + link)
        return
    if os.path.exists(link):
        target = os.path.realpath(link)
        if os.path.normcase(target) == os.path.normcase(folder):
            print("already linked: %s -> %s" % (link, folder))
            return
        sys.exit("%s is there and isn't this folder's link (%s): left alone" % (link, target))
    subprocess.run(["cmd", "/c", "mklink", "/J", link, folder], check=True)
    if which == "recorder":
        print("linked %s -> %s. Restart the game, then at the character screen tick CinematicRecorder alone." % (
            link, folder))
    else:
        print("linked %s -> %s. Restart the game (a new addon isn't seen on /reload)." % (link, folder))


if __name__ == "__main__":
    main()
