"""Builds Tools/style-lab/out/blizzard-names-mock.html (git-ignored: it holds the game's art): Nameplates & Names with + More
open, "Blizzard's names in CineMode" as a list in the game options box instead of the one Hide Blizzard's player names switch.
The page is the built plates-names-clearer mock's (plates-names-clearer-mock-build.py first).
python -I Tools/blizzard-names-mock-build.py"""
import pathlib
OUT = pathlib.Path(__file__).resolve().parent / "style-lab/out"
page = (OUT / "plates-names-clearer-mock.html").read_text(encoding="utf-8")


def swap(old, new):
    global page
    assert page.count(old) == 1, (page.count(old), old)
    page = page.replace(old, new)


swap("<title>Nameplates and names</title>", "<title>Blizzard's names in CineMode</title>")
swap("<h1>Nameplates &amp; Names, clearer</h1>", "<h1>Blizzard's names in CineMode</h1>")
swap("</style>", """button#more{display:block}.game{background:#1a1608;border-color:#6b591f}
.game .p,.game .hr{padding-right:12px}.game .hr .c{color:var(--gold)}
.gb{flex:0 0 196px;margin-left:4px;height:23px;padding:0 8px;border-radius:7px;background:#1a1608;border:1px solid #6b591f;display:flex;align-items:center;justify-content:space-between;font-size:12.5px;color:#40e040}
.gb i{font-style:normal;color:var(--gold)}.gb.no{color:#8d8d92}.gb{cursor:default}
.bn .sw{margin-left:auto}.bn.k1 .who{padding-left:18px}.bn.k2 .who{padding-left:36px;font-size:14px}.bn.idle{opacity:.45}
.fold .sum{margin-left:auto;font-size:13px;color:#d5d5d8}.fold .go{margin-left:10px;color:var(--gold)}
</style>""")
swap("open=null;sect=\"\";view=\"\";", "open=null;sect=\"\";view=\"\";bn={npc:1,friends:1,fmin:1,enemies:1,emin:1};bnOpen=true;moreOpen=true;")
swap("let st,open,sect,view,now,tgt,hov,far;", """let st,open,sect,view,now,tgt,hov,far,bn,bnOpen,moreOpen;
// the game's own words and order: Interface > Names
const BN=[["npc","NPC Names",1],["friends","Friendly Players",1],["fmin","Minions",2,"friends"],["enemies","Enemy Players",1],["emin","Minions",2,"enemies"]];
const TIPS={npc:"In CineMode, NPCs without a nameplate show no name when this is off.",friends:"In CineMode, friendly players without a nameplate show no name when this is off.",fmin:"In CineMode, friendly players' minions without a nameplate show no name when this is off.",enemies:"In CineMode, enemy players without a nameplate show no name when this is off. Ones who aren't flagged for PvP never have a nameplate.",emin:"In CineMode, enemy players' minions without a nameplate show no name when this is off."};
function moreCard(){
 if(!moreOpen)return"";
 const off=BN.filter(b=>!bn[b[0]]),sum=!off.length?"On":off.length===BN.length?"Off":"Mixed";
 const gb=(t,no)=>`<span class="gb ${no?"no":""}">${t}<i>&gt;</i></span>`;
 return`<div class="box" style="margin-top:6px"><div class="ln still"><span class="nm">Guild names</span><span class="sum" style="margin-left:auto">Always</span><span class="go">&gt;</span></div><div class="ln still"><span class="nm">Raid marker</span><span class="sum" style="margin-left:auto">Always</span><span class="go">&gt;</span></div><div class="ln still"><span class="nm">Allow offscreen nameplates in CineMode</span><span class="sum" style="margin-left:auto">Never</span><span class="go">v</span></div></div>
 <div class="box game"><div class="hr"><span>Your game options</span><span class="c">Nameplate</span><span class="c">Name only</span></div>
 ${["Enemy","Friendly","Friendly NPCs"].map(t=>`<div class="p"><span class="who">${t}</span>${gb("Not respected",1)}${gb("Not respected",1)}</div>`).join("")}
 <div class="p"><span class="who">Show offscreen nameplates</span><i class="sw"></i></div>
 <button class="p fold" data-bnfold style="width:100%"><span class="who" style="flex:none">Blizzard's names in CineMode</span><span class="sum">${sum}</span><span class="go">${bnOpen?"v":"&gt;"}</span></button>
 ${bnOpen?BN.map(([k,t,d])=>`<div class="p bn k${d}" data-tip="${TIPS[k]}"><span class="who">${t}</span><button class="sw ${bn[k]?"on":""}" data-bn="${k}" role="switch" aria-checked="${!!bn[k]}" aria-label="${t}"></button></div>`).join(""):""}</div>`}""")
swap("""</div><div id="more">+ More</div>`""", """</div><button id="more">${moreOpen?"- More":"+ More"}</button>`+moreCard()""")
swap(""" else if("sw"in d){""", """ else if("bn"in d)bn[d.bn]=bn[d.bn]?0:1;
 else if("bnfold"in d)bnOpen=!bnOpen;
 else if(b.id==="more")moreOpen=!moreOpen;
 else if("sw"in d){""")
swap("""if(b.id==="again"){fresh();$("under").scrollTop=0}""", """if(b.id==="again"){fresh();draw();$("under").scrollTop=9999;return}""")
page = page.rstrip()
at = page.rindex("</script>")
tail = page[:at].rstrip()
assert tail.endswith("}")
page = tail[:-1] + "\n$(\"under\").scrollTop=9999;\n}\n" + page[at:]
out = OUT / "blizzard-names-mock.html"
out.write_text(page, encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
