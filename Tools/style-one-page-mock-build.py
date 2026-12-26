"""Builds Tools/style-lab/out/style-one-page-mock.html (git-ignored: it holds game art): the one Style page.
The frames are the Style Lab's own (out/style-lab.html, made by Tools/style-lab/build.py first), drawn in headless Edge.
python -I -X utf8 Tools/style-one-page-mock-build.py, from the repo root. --page: only the page, with the art made before."""
import re,subprocess,json,base64,sys,os,io
from PIL import Image
HERE='Tools/style-lab/out/style-one-page'; os.makedirs(HERE,exist_ok=True); S=os.path.abspath(HERE).replace(os.sep,'/'); ART='C:/Program Files (x86)/World of Warcraft/_forever_/BlizzardInterfaceArt/Interface/ICONS/'
files={f.lower():f for f in os.listdir(ART)}
def icon(n,px=64):
    f=files.get(n.lower()+'.blp') or files.get(n.lower()+'.png') or files.get(n.lower()+'.tga')
    if not f: print('no icon',n); return None
    im=Image.open(ART+f).convert('RGB'); w=im.width; k=int(w*.07); im=im.crop((k,k,w-k,w-k)).resize((px,px))
    b=io.BytesIO(); im.save(b,'WEBP',quality=88); return 'data:image/webp;base64,'+base64.b64encode(b.getvalue()).decode()

def art():
    s=open('Tools/style-lab/out/style-lab.html',encoding='utf8').read()
    i=s.find('DATA = ')+7; D,e=json.JSONDecoder().raw_decode(s,i)
    keep=['unit','raid','prd','action','plate']
    D['shots']={t:{f:D['shots'][t][f] for f in keep} for t in D['shots']}
    D['frames']=[f for f in D['frames'] if f['id'] in keep]
    blob=json.dumps(D['shots']).lower()
    D['assets']={k:v for k,v in D['assets'].items() if json.dumps(k)[1:-1].lower() in blob}
    for f in set(re.findall(r'"file": "(Interface\\\\Icons\\\\[^"]+)"',json.dumps(D['shots']),re.I)):
        k=f.replace('\\\\','\\'); d=icon(k.split('\\')[-1])
        d=d or icon('Spell_Shadow_ShadowBolt')
        D['assets'][k]=d
    mock=open('Tools/style-lab/out/unit-frames-one-page-mock.html',encoding='utf8').read()
    M,_=json.JSONDecoder().raw_decode(mock,mock.find('const DATA=')+11)
    MI={k:M['img'][k] for k in ('artPlayer','facePLAYER','circle','health','healthGrey','mana','bargilt')}
    hook='const MI='+json.dumps(MI)+''';
    const Z=3;
    const pic=src=>new Promise(r=>{const i=new Image;i.onload=()=>r(i);i.onerror=()=>r(null);i.src=src});
    Promise.all([loadAssets(), ...families.map(f => document.fonts.load(f).catch(() => {}))]).then(async() => {
    const m={};for(const k in MI)m[k]=await pic(MI[k]);
    const o={};for(const k in images)if(k.endsWith('Achievement_Leader_Thrall'))images[k]=m.facePLAYER;for(const k in images)if(/portrait_player|^player$/i.test(k))images[k]=m.facePLAYER;window.KEYS=Object.keys(images).filter(k=>/portrait/i.test(k)&&!/Textures/.test(k));
    const trim=(c)=>{const g=c.getContext("2d"),d=g.getImageData(0,0,c.width,c.height).data;let a=1e9,b=1e9,x2=0,y2=0;for(let y=0;y<c.height;y++)for(let x=0;x<c.width;x++)if(d[(y*c.width+x)*4+3]>24){a=Math.min(a,x);x2=Math.max(x2,x);b=Math.min(b,y);y2=Math.max(y2,y)}
     if(x2<a)return null;const n=document.createElement("canvas");n.width=x2-a+1;n.height=y2-b+1;n.getContext("2d").drawImage(c,-a,-b);return{w:n.width/Z,h:n.height/Z,src:n.toDataURL("image/webp",.86)}};
    const pass={unit:t=>t.y+t.h/2<(t.h>30&&t.w>60?40:46)&&t.x+t.w/2<238,raid:t=>t.x>150&&t.x+t.w/2<344,prd:()=>1,action:t=>!/ActionBar-IconFrame/.test(t.atlas||''),plate:()=>1};
    for(const t of DATA.themes)for(const f of Object.keys(pass)){
     if(f==="unit"&&(t.key==="game"||t.key==="codex")){
      const c=document.createElement("canvas");c.width=198*Z;c.height=74*Z;const g=c.getContext("2d");g.scale(Z,Z);const gold=t.key==="codex";
      g.drawImage(m.artPlayer,0,0,198,71);
      g.save();g.beginPath();g.arc(36.7,35,28.5,0,7);g.clip();g.drawImage(m.facePLAYER,6.7,5,60,60);g.restore();
      g.fillStyle="#000a";g.fillRect(70,29,124,28);
      if(gold){const q=tintedImg(m.bargilt,[.2,.58,.32],107,20);g.drawImage(q,70,29,107,20)}else g.drawImage(m.health,0,0,m.health.width*.86,m.health.height,70,29,107,20);
      g.drawImage(m.mana,0,0,m.mana.width*.4,m.mana.height,70,48,50,9);
      g.font='12px Marcellus';g.fillStyle="#000";g.fillText("Thrall",76,26);g.fillStyle="#ffd100";g.fillText("Thrall",75,25);
      o[t.key+"_unit"]=trim(c);continue}
     const h=DATA.shots[t.key][f],c=document.createElement("canvas");c.width=h.w*Z;c.height=h.h*Z;const g=c.getContext("2d");g.scale(Z,Z);
     paintItems(g,h.items.filter(q=>!(q.w>=h.w-1&&q.h>=h.h-1)&&q.text!=="Preview"&&pass[f](q)),Z,h);
     o[t.key+"_"+f]=trim(c)}
    const p=document.createElement("pre");p.id="OUT";p.textContent=JSON.stringify(o);document.body.textContent="";document.body.append(p)}).catch(e=>{const p=document.createElement('h6');p.textContent='ERR '+e.stack;document.body.append(p)});
    function tintedImg(im,v,w,h){const c=document.createElement("canvas");c.width=w*3;c.height=h*3;const g=c.getContext("2d");g.drawImage(im,0,0,c.width,c.height);g.globalCompositeOperation="multiply";g.fillStyle=css([...v,1]);g.fillRect(0,0,c.width,c.height);return c}
    </script>'''
    s=s[:i]+json.dumps(D).replace('</','<\\/')+s[e:]
    j=s.rfind('Promise.all([loadAssets()'); s=s[:j]+hook+s[s.index('</script>',j)+9:]
    open(S+'/export2.html','w',encoding='utf8').write('<!DOCTYPE html><meta charset="utf-8">'+s); print('page',len(s))
    r=subprocess.run([r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe','--headless=new','--disable-gpu','--user-data-dir='+S+'/edge2','--virtual-time-budget=15000','--dump-dom','file:///'+S+'/export2.html'],capture_output=True,timeout=55)
    m=re.search(rb'<pre id="OUT">([^<]+)<',r.stdout)
    if not m: print('no output',len(r.stdout),re.findall(rb'<h6>[^<]+',r.stdout)); sys.exit(1)
    o=json.loads(m[1]); print('portraits',[k for k in D['assets'] if 'ortrait' in k][:12]);print('missing',[k for k,v in o.items() if not v])
    IC={'Unit Frames':'INV_Misc_Head_Human_01','Unit Frame Cast Bars':'Spell_Nature_Lightning','Raid Frames':'INV_Misc_GroupNeedMore','Action Bars':'Ability_DualWield','Cooldown Manager':'Spell_Nature_TimeStop','Combat Text':'Ability_Warrior_Riposte','Text on You':'Spell_Holy_PowerWordShield','Nameplates':'Ability_Marksmanship','Names':'INV_Scroll_03','Chat Bubbles':'Ability_Warrior_BattleShout','Tooltips':'INV_Misc_Book_09','Minimap':'INV_Misc_Map_01','All Visions':'INV_Misc_Book_11','Damage Vision':'Ability_Warrior_Rampage','Vitals Vision':'Spell_Shadow_LifeDrain02','Range Vision':'INV_Misc_Spyglass_03','Quest Vision':'INV_Misc_Head_Dragon_01','Roll Vision':'INV_Misc_Dice_01','Emote Vision':'Spell_Holy_PrayerOfFortitude','Card Vision':'INV_Misc_Book_09'}
    inn_=Image.open('C:/Program Files (x86)/World of Warcraft/_forever_/BlizzardInterfaceArt/Interface/Minimap/Tracking/Innkeeper.blp').convert('RGBA'); b_=io.BytesIO(); inn_.save(b_,'PNG'); inn='data:image/png;base64,'+base64.b64encode(b_.getvalue()).decode()
    ics={k:icon(v,48) for k,v in IC.items()}
    b_=io.BytesIO(); Image.open('Textures/PersonalResources.tga').convert('RGB').resize((48,48)).save(b_,'WEBP',quality=88); ics['Personal Resources']='data:image/webp;base64,'+base64.b64encode(b_.getvalue()).decode()
    json.dump({'pics':o,'inn':inn,'icons':ics,'themes':[{k:t.get(k) for k in('key','name','tip')} for t in D['themes']]},open(S+'/art.json','w'))
    W=Image.new('RGB',(17*105,5*110),(30,38,42)); ks=[t['key'] for t in D['themes']]
    for r_,f in enumerate(pass_:=['unit','raid','prd','action','plate']):
      for c,k in enumerate(ks):
        v=o.get(k+'_'+f)
        if v:
          p=Image.open(io.BytesIO(base64.b64decode(v['src'].split(',')[1]))).convert('RGBA'); p.thumbnail((100,105)); W.paste(p,(c*105,r_*110),p)
    W.save(S+'/two.png'); print({k:(round(v['w']),round(v['h'])) for k,v in o.items() if v and k.split('_')[0] in('game','forge','slate')},os.path.getsize(S+'/art.json'))
if '--page' not in sys.argv: art()

f=re.search(r'@font-face\{font-family:MarcellusHere;src:url\([^)]*\)\}',open('Tools/style-lab/out/action-bars-one-page-mock.html',encoding='utf8').read())[0]
o='Tools/style-lab/out/style-one-page-mock.html'
h=open('Tools/style-one-page-mock.src.html',encoding='utf8').read().replace('/*FONT*/',f).replace('/*DATA*/',json.dumps(json.load(open(S+'/art.json'))).replace('</','<\\/'))
open(o,'w',encoding='utf8').write(h); print(len(h))
