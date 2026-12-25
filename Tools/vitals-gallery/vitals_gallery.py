"""The Vitals Vision gallery's data (out/vitals_data.json): every theme's still on both clients, as the vitals lab
draws them (Tools/vitals-lab/lab.py: all of LowHealth.lua's layers, each theme's own look, the game's art), and the
stills from before the redraw of 2026-12-24 (the lab's out/before) for the page's Show before.
Usage: python -I Tools/vitals-lab/lab.py stills, then python -I Tools/vitals-gallery/vitals_gallery.py, then
build_page.py. (A renderer of its own till 2026-12-24: it left out each theme's reach and most of the game's art.)"""
import base64, io, json, pathlib, sys
from PIL import Image

HERE = pathlib.Path(__file__).resolve().parent
LAB = HERE.parent / "vitals-lab"
sys.path.insert(0, str(LAB))
import lab  # noqa: E402


def picture(path):
    if not path.exists():
        return None
    im, buf = Image.open(path).convert("RGB").resize((800, 450), Image.LANCZOS), io.BytesIO()
    im.save(buf, "WEBP", quality=80, method=5)
    return "data:image/webp;base64," + base64.b64encode(buf.getvalue()).decode()


if __name__ == "__main__":
    data = lab.load("retail")
    out = {"classes": [], "themes": {}}
    for e in data["menu"]:
        if not out["classes"] or out["classes"][-1]["name"] != e["class"]:
            out["classes"].append({"token": e["token"], "name": e["class"], "specs": []})
        out["classes"][-1]["specs"].append({"spec": e["spec"], "key": e["key"], "retail": e["retail"]})
    out["classes"].append({"token": "MORE", "name": "More themes", "specs": [
        {"spec": "", "key": k, "retail": not k in lab.load("forever")["more"]} for k in data["more"]]})
    for key, theme in data["themes"].items():
        pics = {}
        for client in ("forever", "retail"):
            old = "claws" if key == "prowl" else key  # (Feral wore Beast Mastery's Claws)
            pics[client] = {"now": picture(LAB / "out" / "now" / f"{key}-{client}-day.jpg"),
                            "before": picture(LAB / "out" / "before" / f"{old}-{client}-day.jpg")}
        out["themes"][key] = {"name": theme["name"], "edge": theme.get("edge") or "none", "pics": pics,
                              "fx": sorted({f["tex"] for f in theme.get("sparks") or []})}
    (HERE / "out").mkdir(exist_ok=True)
    (HERE / "out" / "vitals_data.json").write_text(json.dumps(out), encoding="utf-8")
    print("done", len(out["themes"]), "themes")
