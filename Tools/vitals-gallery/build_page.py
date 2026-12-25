"""Builds vitals-themes.html (the Vitals Vision theme gallery) from
out/vitals_data.json, made by vitals_gallery.py. Published as a private
claude.ai artifact: https://claude.ai/artifact/4YWb3DgV9LGRGRV17WaVDu
Usage: python build_page.py (after vitals_gallery.py)"""
import html, json, os, sys

here = os.path.dirname(os.path.abspath(__file__))
data = json.load(open(os.path.join(here, "out", "vitals_data.json")))
COLORS = {"WARRIOR": "#C69B6D", "PALADIN": "#F48CBA", "HUNTER": "#AAD372", "ROGUE": "#FFF468",
          "PRIEST": "#FFFFFF", "SHAMAN": "#0070DD", "MAGE": "#3FC7EB", "WARLOCK": "#8788EE",
          "DRUID": "#FF7C0A", "DEATHKNIGHT": "#C41E3A", "MONK": "#00FF98", "DEMONHUNTER": "#A330C9",
          "EVOKER": "#33937F", "MORE": "#9F8CFF"}
e = html.escape
EDGE = {"Shroud": "Smoke", "Halo": "Glow", "Seep": "Soak", "Hoar": "Rime", "Pelt": "Fur"}  # (the page's names)
edges = sorted({EDGE.get(t["edge"], t["edge"]) for t in data["themes"].values()})

PICS = []  # (each card's four: Forever now, before; retail now, before)
sections = []
shown = set()
for c in data["classes"]:
    cards = []
    for s in c["specs"]:
        t = data["themes"][s["key"]]
        again = s["key"] in shown
        shown.add(s["key"])
        fx = ", ".join({"Mote": "motes", "Star": "stars", "Bolt2": "lightning", "Bolt": "lightning", "Gas": "haze"}.get(f, f)
                       for f in t["fx"]) or "none"
        tag = '<span class="tag">retail</span>' if s["retail"] else ""
        i = len(PICS)
        pics = t["pics"] if not s["retail"] else {"forever": t["pics"]["retail"], "retail": t["pics"]["retail"]}
        PICS.append([pics["forever"]["now"], pics["forever"]["before"], pics["retail"]["now"], pics["retail"]["before"]])
        cards.append(f'''<figure class="card" data-edge="{e(EDGE.get(t["edge"], t["edge"]))}" id="{e(s["key"])}{'-2' if again else ''}" data-i="{i}">
  <button type="button" class="shot" aria-label="Enlarge {e(t["name"])}"><img src="{pics["forever"]["now"]}" alt="{e(t["name"])} at low health" width="800" height="450"></button>
  <figcaption><div class="row"><b>{e(t["name"])}</b>{tag}</div>
  <div class="spec">{e(s["spec"])}</div>
  <dl><dt>Edge</dt><dd>{e(EDGE.get(t["edge"], t["edge"]))}</dd><dt>Moving</dt><dd>{e(fx)}</dd></dl></figcaption>
</figure>''')
    sections.append(f'''<section class="cls" style="--cls:{COLORS[c["token"]]}">
  <h2><i></i>{e(c["name"])}</h2>
  <div class="grid">{"".join(cards)}</div>
</section>''')

chips = "".join(f'<button type="button" class="chip" data-edge="{e(x)}" aria-pressed="false">{e(x)}</button>' for x in edges)

page = f'''<title>Vitals Vision Themes</title>
<meta name="claude:viewport-fit-sides" content="cover">
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Cinzel:wght@600&family=Source+Sans+3:wght@400;600&family=JetBrains+Mono&display=swap">
<style>
/* Layout: a reading-width header, then one band per class, its spec themes in a wrapping grid of 16:9 stills. */
:root {{ --bg:#eef0f3; --panel:#ffffff; --fg:#1b1e24; --muted:#5d6470; --line:#d5d9e0; --accent:#a3271c;
  --display:"Cinzel", Georgia, serif; --body:"Source Sans 3", system-ui, sans-serif; --mono:"JetBrains Mono", ui-monospace, monospace; }}
@media (prefers-color-scheme: dark) {{ :root:not([data-theme="light"]) {{ --bg:#111317; --panel:#1a1d23; --fg:#e8eaee; --muted:#9aa1ad; --line:#2c3039; --accent:#ff6b5a; color-scheme:dark }} }}
:root[data-theme="dark"] {{ --bg:#111317; --panel:#1a1d23; --fg:#e8eaee; --muted:#9aa1ad; --line:#2c3039; --accent:#ff6b5a; color-scheme:dark }}
body {{ background:var(--bg); color:var(--fg); font:16px/1.5 var(--body); }}
.wrap {{ max-width:1280px; margin:0 auto; padding-block:32px 64px; padding-left:max(16px, env(safe-area-inset-left, 0px)); padding-right:max(16px, env(safe-area-inset-right, 0px)); display:flex; flex-direction:column; gap:40px; }}
header {{ display:flex; flex-direction:column; gap:12px; max-width:68ch; }}
.eyebrow {{ font-size:12px; letter-spacing:.12em; text-transform:uppercase; color:var(--accent); font-weight:600; }}
h1 {{ font:600 clamp(28px,4vw,40px)/1.15 var(--display); margin:0; text-wrap:balance; }}
header p {{ margin:0; color:var(--muted); }}
.filter {{ display:flex; flex-wrap:wrap; gap:8px; align-items:center; }}
.filter span {{ font-size:13px; color:var(--muted); margin-right:4px; }}
.chip {{ font:13px var(--body); padding:4px 12px; border-radius:999px; border:1px solid var(--line); background:var(--panel); color:var(--fg); cursor:pointer; }}
.chip[aria-pressed="true"] {{ background:var(--fg); color:var(--bg); border-color:var(--fg); }}
.chip:focus-visible, .shot:focus-visible {{ outline:2px solid var(--accent); outline-offset:2px; }}
.cls {{ display:flex; flex-direction:column; gap:16px; }}
.cls h2 {{ font:600 22px var(--display); margin:0; display:flex; align-items:center; gap:10px; }}
.cls h2 i {{ width:14px; height:14px; border-radius:3px; background:var(--cls); box-shadow:0 0 0 1px var(--line); }}
.grid {{ display:grid; grid-template-columns:repeat(auto-fill, minmax(min(100%, 340px), 1fr)); gap:20px; }}
.card {{ margin:0; background:var(--panel); border:1px solid var(--line); border-radius:8px; overflow:hidden; display:flex; flex-direction:column; min-width:0; }}
.card[hidden] {{ display:none; }}
.shot {{ padding:0; border:0; background:#000; cursor:zoom-in; display:block; }}
.shot img {{ display:block; width:100%; height:auto; aspect-ratio:16/9; }}
figcaption {{ padding:12px 14px 14px; display:flex; flex-direction:column; gap:4px; }}
.row {{ display:flex; justify-content:space-between; align-items:baseline; gap:8px; }}
.row b {{ font-size:17px; }}
.tag {{ font-size:11px; letter-spacing:.08em; text-transform:uppercase; color:var(--muted); border:1px solid var(--line); border-radius:4px; padding:0 6px; }}
.spec {{ color:var(--muted); font-size:14px; }}
dl {{ display:grid; grid-template-columns:auto 1fr; gap:2px 12px; margin:6px 0 0; font-size:13px; }}
dt {{ color:var(--muted); }} dd {{ margin:0; min-width:0; }}
code {{ font:12px var(--mono); }}
dialog {{ padding:0; border:0; background:transparent; max-width:min(96vw, 1400px); }}
dialog::backdrop {{ background:rgba(0,0,0,.85); }}
dialog img {{ display:block; width:100%; height:auto; border-radius:6px; }}
dialog p {{ color:#fff; text-align:center; margin:8px 0 0; font:600 18px var(--display); }}
.empty {{ color:var(--muted); }}
@media (prefers-reduced-motion: no-preference) {{ .shot img {{ transition:transform .2s; }} .shot:hover img {{ transform:scale(1.02); }} }}
</style>
<div class="wrap">
<header>
  <div class="eyebrow">Cinematic · Visions</div>
  <h1>Vitals Vision themes</h1>
  <p>Every low-health theme at low health, drawn from the addon's own art and colors as the game layers them, between two heartbeats. In game the edges throb and a hit flashes them.</p>
  <div class="filter" role="group" aria-label="Game version and time"><button type="button" class="chip" data-client="0" aria-pressed="true">Forever</button><button type="button" class="chip" data-client="2" aria-pressed="false">Retail</button><button type="button" class="chip" id="old" aria-pressed="false">Show before</button></div>
  <div class="filter" role="group" aria-label="Filter by edge material"><span>Edge material</span>{chips}</div>
</header>
{"".join(sections)}
<p class="empty" id="empty" hidden>No theme uses that edge material.</p>
</div>
<dialog id="big"><img alt=""><p></p></dialog>
<script>
const big = document.getElementById("big");
document.querySelectorAll(".shot").forEach(b => b.addEventListener("click", () => {{
  const img = b.querySelector("img");
  big.querySelector("img").src = img.src;
  big.querySelector("img").alt = img.alt;
  big.querySelector("p").textContent = b.closest(".card").querySelector("b").textContent;
  big.showModal();
}}));
big.addEventListener("click", () => big.close());
const PICS = {json.dumps(PICS, separators=(",", ":"))};
let client = 0, old = 0;
function paint() {{
  document.querySelectorAll(".card").forEach(c => c.querySelector("img").src = PICS[c.dataset.i][client + old] || PICS[c.dataset.i][client]);
  document.querySelectorAll("[data-client]").forEach(x => x.setAttribute("aria-pressed", +x.dataset.client === client));
  document.getElementById("old").setAttribute("aria-pressed", !!old);
}}
document.querySelectorAll("[data-client]").forEach(x => x.addEventListener("click", () => {{ client = +x.dataset.client; paint(); }}));
document.getElementById("old").addEventListener("click", () => {{ old = old ? 0 : 1; paint(); }});
let picked = null;
document.querySelectorAll(".chip[data-edge]").forEach(c => c.addEventListener("click", () => {{
  picked = picked === c.dataset.edge ? null : c.dataset.edge;
  document.querySelectorAll(".chip[data-edge]").forEach(x => x.setAttribute("aria-pressed", x.dataset.edge === picked));
  document.querySelectorAll(".cls").forEach(sec => {{
    let any = false;
    sec.querySelectorAll(".card").forEach(card => {{ card.hidden = picked && card.dataset.edge !== picked; any ||= !card.hidden; }});
    sec.hidden = !any;
  }});
}}));
</script>
'''
open(os.path.join(here, "vitals-themes.html"), "w", encoding="utf-8").write(page)
print(len(page) // 1024, "KB")
