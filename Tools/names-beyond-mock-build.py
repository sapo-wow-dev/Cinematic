"""Builds Tools/style-lab/out/names-beyond-mock.html: Name Style > Size and distance, its preview with the players who
have no nameplate (2026-12-29). The window is names-size-mock's, its own script in place of that one's.
python -I Tools/names-beyond-mock-build.py"""
import pathlib, runpy
TOOLS = pathlib.Path(__file__).resolve().parent
runpy.run_path(str(TOOLS / "names-size-mock-build.py"))
page = (TOOLS / "style-lab/out/names-size-mock.html").read_text(encoding="utf-8")
own = (TOOLS / "names-beyond-mock.src.html").read_text(encoding="utf-8")
cut = page.rindex("<style>\n.walk{")
out = TOOLS / "style-lab/out/names-beyond-mock.html"
out.write_text(page[:cut].replace("<title>Names, size and distance</title>", "<title>Names without a nameplate</title>") + own,
	encoding="utf-8", newline="\n")
print(out)
