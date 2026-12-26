"""Builds Tools/style-lab/out/top-right-mock.html (git-ignored): the pages' top right, today and cleaned up, over the
Menu Lab's own drawing of each page (build.py --menu forever first).
python -I Tools/top-right-mock-build.py"""
import base64, json, pathlib
TOOLS = pathlib.Path(__file__).resolve().parent
OUT = TOOLS / "style-lab/out"
PAGES = {"cine": "CineMode", "atmo": "Effects", "units": "HUD:units", "names": None}
lab = (OUT / "menu-lab-forever.html").read_text(encoding="utf-8")
data = json.JSONDecoder().raw_decode(lab[lab.index("const DATA = ") + 13:])[0]
pages, used = {}, set()
for name, key in PAGES.items():
    page = next(p for p in data["pages"] if (p["key"] == key if key else p["label"] == "Nameplates & Names"))
    shot = page["states"][0]["window"]
    # (The top right left out: the mock draws its own.)
    shot["items"] = [i for i in shot["items"] if not (84 < i["y"] < 112 and i["x"] > 600 and i["w"] < 200 and i["h"] < 24)]
    pages[name] = shot
    used |= {i[k] for i in shot["items"] for k in ("file", "atlas", "mask", "bg", "edge") if isinstance(i.get(k), str)}
assets = {k: v for k, v in data["assets"].items() if k in used or "Searchbox-Icon" in k}
painter = (TOOLS / "style-lab/lab_template.html").read_text(encoding="utf-8")
painter = painter.split("const DATA = /*DATA*/null;", 1)[1].split("\nconst state = ", 1)[0]
face = base64.b64encode((TOOLS.parent / "Fonts/Marcellus-Regular.ttf").read_bytes()).decode()
src = (TOOLS / "top-right-mock.src.html").read_text(encoding="utf-8")
blob = json.dumps({"pages": pages, "assets": assets}, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")
for mark, text in (("/*FACE*/", face), ("/*PAINT*/", painter), ("/*DATA*/null", blob)):
    assert src.count(mark) == 1, mark
    src = src.replace(mark, text)
out = OUT / "top-right-mock.html"
out.write_text(src, encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
