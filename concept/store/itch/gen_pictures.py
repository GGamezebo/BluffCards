"""Pictures of the itch.io page -> build/itch/*.png. Run from the project root after
ui_layout_preview.gd and tournament_halls_review.gd (they make the screenshots)."""
import subprocess,os,pathlib
R=pathlib.Path('.').resolve(); U=R.as_uri()+'/'; O=R/'build/itch'; (O/'src').mkdir(parents=True,exist_ok=True)
css='''*{margin:0;box-sizing:border-box}body{background:#05080a;overflow:hidden;font-family:Nunito,sans-serif;color:#f8eed6}
@font-face{font-family:Nunito;src:url(%sassets/fonts/Nunito-Bold.ttf)}
.t{font-family:Georgia,serif;font-weight:700;background:linear-gradient(180deg,#fff3cf,#e9c376 55%%,#b17d3c);-webkit-background-clip:text;color:transparent;filter:drop-shadow(0 3px 10px #000)}
.f{position:absolute;inset:14px;border:2px solid #d9b366;outline:1px solid #d9b36660;outline-offset:5px}
.l{display:flex;align-items:center;justify-content:center;gap:14px}.l:before,.l:after{content:"";height:2px;width:90px;background:linear-gradient(90deg,transparent,#d9b366)}.l:after{transform:scaleX(-1)}'''%U
hero=U+'assets/art/noir/hero.webp'
P={}
P['cover']=(630,500,f'''<div style="position:absolute;inset:0 0 120px;background:url({hero}) 50% 0/auto 400px"></div>
<div style="position:absolute;inset:0;background:linear-gradient(180deg,transparent 48%,#05080ae0 66%,#05080a 75%)"></div><div class=f></div>
<div style="position:absolute;left:0;right:0;bottom:34px;text-align:center"><div class=t style="font-size:92px;line-height:1.05">BluffCards</div>
<div class=l style="font-size:31px;color:#f8eed6">One card. True or bluff?</div></div>''')
P['banner']=(960,340,f'''<div style="position:absolute;inset:0;background:url({hero}) 50% 50%/cover"></div>
<div style="position:absolute;inset:0;background:linear-gradient(180deg,transparent 40%,#05080ad0 72%,#05080a)"></div>
<div style="position:absolute;left:0;right:0;bottom:14px;text-align:center"><div class=t style="font-size:84px;line-height:1.05">BluffCards</div>
<div class=l style="font-size:24px">The private club. One card decides it all</div></div>''')
P['background']=(1920,1080,'''<div style="position:absolute;inset:0;background:radial-gradient(ellipse 70% 75% at 50% 35%,#124044,#0a1c20 55%,#05080a)"></div>
<div style="position:absolute;inset:0;background:repeating-linear-gradient(60deg,#d9b3660a 0 1px,transparent 1px 64px),repeating-linear-gradient(-60deg,#d9b3660a 0 1px,transparent 1px 64px)"></div>''')
ph=lambda n,y:f'<div style="width:452px;height:960px;margin-top:{y}px;border-radius:44px;border:3px solid #d9b366;overflow:hidden;box-shadow:0 20px 70px #000"><img src="{U}build/ui-layout/{n}-390x844.png" style="width:100%;height:100%;object-fit:cover"></div>'
P['shot-5-phones']=(1920,1080,f'''<div style="position:absolute;inset:0;background:radial-gradient(ellipse 60% 70% at 50% 45%,#15494d,#05080a)"></div>
<div style="position:absolute;inset:0;display:flex;justify-content:center;gap:90px;padding-top:60px">{ph('lobby',0)}{ph('table',0)}{ph('result',0)}</div>''')
for n,(w,h,b) in P.items():
    f=O/'src'/(n+'.html'); f.write_text(f'<meta charset=utf-8><style>{css}</style>{b}',encoding='utf-8')
    s=1 if w==1920 else 2
    subprocess.run([r'C:\Program Files\Google\Chrome\Application\chrome.exe','--headless=new','--allow-file-access-from-files','--hide-scrollbars',f'--force-device-scale-factor={s}',f'--window-size={w},{h}','--virtual-time-budget=3000',f'--user-data-dir={os.environ["TEMP"]}\\itchshot',f'--screenshot={O/(n+".png")}',f.as_uri()],capture_output=True,timeout=60)
from PIL import Image
for a,b in [('ui-layout/lobby','shot-1-lobby'),('ui-layout/table','shot-2-table'),('tournament-halls/10000','shot-3-tournament'),('ui-layout/result','shot-4-result'),('ui-layout/lobby-leaders','shot-6-leaders')]:
    Image.open(R/f'build/{a}-1920x1080.png').convert('RGB').save(O/(b+'.png'),optimize=True)
for p in O.glob('*.png'): print(p.name,Image.open(p).size,p.stat().st_size//1024)
s=Image.new('RGB',(1600,1100)); 
for n,x,y,w in [('cover',0,0,630),('banner',640,0,960),('shot-5-phones',0,510,1000),('background',1010,510,590)]:
    i=Image.open(O/(n+'.png')).convert('RGB'); s.paste(i.resize((w,i.height*w//i.width)),(x,y))
s.save(O/'src/check.png')
