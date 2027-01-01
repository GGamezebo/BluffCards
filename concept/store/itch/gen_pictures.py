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
# Behind "Run game" of the 540x960 frame: the button sits in the middle, so it is kept calm there.
P['embed']=(540,960,f'''<div style="position:absolute;inset:0;background:radial-gradient(ellipse 75% 45% at 50% 62%,#124044,#05080a)"></div>
<div style="position:absolute;inset:0 0 auto;height:432px;background:url({U}assets/art/noir/menu/source/tournaments_door.webp) 0 0/540px;-webkit-mask-image:linear-gradient(#000 62%,transparent)"></div><div class=f></div>
<div style="position:absolute;left:0;right:0;top:580px;text-align:center"><div class=t style="font-size:86px;line-height:1.05">BluffCards</div>
<div class=l style="font-size:27px;margin-top:6px">One card. True or bluff?</div></div>
<div style="position:absolute;left:0;right:0;bottom:56px;text-align:center;font-size:20px;color:#dfc79a"><b style="color:#ffe6ad;border:2px solid #d9b366;padding:5px 18px;letter-spacing:3px">ALPHA VERSION</b><br><span style="display:block;margin-top:18px">Free. In your browser. No sign-up</span></div>''')
P['background']=(1920,1080,'''<div style="position:absolute;inset:0;background:radial-gradient(ellipse 70% 75% at 50% 35%,#124044,#0a1c20 55%,#05080a)"></div>
<div style="position:absolute;inset:0;background:repeating-linear-gradient(60deg,#d9b3660a 0 1px,transparent 1px 64px),repeating-linear-gradient(-60deg,#d9b3660a 0 1px,transparent 1px 64px)"></div>''')
ph=lambda n,y:f'<div style="width:452px;height:960px;margin-top:{y}px;border-radius:44px;border:3px solid #d9b366;overflow:hidden;box-shadow:0 20px 70px #000"><img src="{U}build/ui-layout/{n}-390x844.png" style="width:100%;height:100%;object-fit:cover"></div>'
P['shot-5-phones']=(1920,1080,f'''<div style="position:absolute;inset:0;background:radial-gradient(ellipse 60% 70% at 50% 45%,#15494d,#05080a)"></div>
<div style="position:absolute;inset:0;display:flex;justify-content:center;gap:90px;padding-top:60px">{ph('lobby',0)}{ph('table',0)}{ph('result',0)}</div>''')
# Pictures inside the description (960 wide, on the colour of the page's panel).
N=U+'assets/art/noir/'
img=lambda f,l,t,w,x='':f'<img src="{N}{f}" style="position:absolute;left:{l}px;top:{t}px;width:{w}px;{x}">'
def head(title,sub,top=26):
    return f'<div style="position:absolute;left:0;right:0;top:{top}px;text-align:center;z-index:5"><div class=t style="font-size:50px;line-height:1.15">{title}</div><div class=l style="font-size:21px;color:#dfc79a;margin-top:6px">{sub}</div></div>'
glow=lambda x,y,r,c='#1d6668':f'<div style="position:absolute;left:{x-r}px;top:{y-r}px;width:{2*r}px;height:{2*r}px;background:radial-gradient(closest-side,{c},transparent)"></div>'
card=lambda l,t,a,r,suit,c:f'<div style="position:absolute;left:{l}px;top:{t}px;width:104px;height:146px;border-radius:9px;background:url({N}ivory_card.webp) 0/100% 100%;transform:rotate({a}deg);box-shadow:0 8px 20px #000c;color:{c};font-family:Georgia,serif;font-weight:700"><span style="position:absolute;left:10px;top:4px;font-size:34px">{r}</span><span style="position:absolute;left:0;right:0;top:46px;text-align:center;font-size:66px;line-height:1">{suit}</span></div>'
back=lambda l,t,a,f='art_deco':img(f'backs/{f}.png',l,t,104,f'transform:rotate({a}deg);filter:drop-shadow(0 8px 12px #000)')
say=lambda l,t,x,c='#d9b366':f'<div style="position:absolute;left:{l}px;top:{t}px;padding:7px 18px;border:2px solid {c};border-radius:22px;background:#0a2326;font:700 italic 24px Georgia,serif;color:#ffe6ad;white-space:nowrap;z-index:4">{x}</div>'
def step(i,n,title,text):
    return f'<div style="position:absolute;left:{28+i*308}px;top:132px;width:288px;height:378px;border:2px solid #d9b366;outline:1px solid #d9b36655;outline-offset:-9px;background:linear-gradient(180deg,#0e3236,#071214)"></div><div style="position:absolute;left:{28+i*308}px;top:372px;width:288px;text-align:center;z-index:3"><div class=t style="font-size:28px">{n}. {title}</div><div style="font-size:19px;line-height:1.3;padding:6px 22px;color:#f8eed6">{text}</div></div>'
P['info-1-how-to-play']=(960,540,head('How to play','Learn it in a minute')
 +step(0,1,'Lay and claim','Cards go face down. Name any rank, true or not.')+back(70,214,-12)+back(120,200,0)+back(170,214,12)+say(92,154,'Three kings!')
 +step(1,2,'Trust or doubt','Add your own “kings” or call the bluff.')+img('busts/6.webp',405,148,150)+say(482,152,'Hmm…')+'<div style="position:absolute;left:336px;top:330px;width:284px;margin-left:2px;height:44px;background:linear-gradient(transparent,#081619)"></div>'
 +step(2,3,'Flip one card','Just one. Liar or doubter, someone takes the pile.')+back(690,214,-12)+back(794,214,12)+card(738,202,0,'7','♦','#b3261e')+say(736,154,'Caught!','#c8433a'))
ids=[(22,2,210),(128,18,220),(246,62,230),(366,25,245),(500,67,246),(636,13,240),(762,39,226),(836,21,0)]
P['info-2-players']=(960,500,glow(480,330,320)+f'<div style="position:absolute;left:0;right:0;bottom:60px;height:330px;background:url({N}halls/city.webp) 50% 100%/960px;opacity:.55;-webkit-mask-image:linear-gradient(transparent,#000 60%)"></div>'
 +''.join(img(f'busts/{b}.webp',l,478-int(w*1.5),w,f'filter:drop-shadow(0 0 16px #000a);z-index:{3 if b==67 else 2 if b in(25,13) else 1}') for l,b,w in ids if w)
 +'<div style="position:absolute;inset:330px 0 0;background:linear-gradient(transparent,#05080a 88%);z-index:4"></div>'
 +head('Who is lying to you?','4 or 6 players. 72 characters. No honest faces'))
P['info-3-tournaments']=(960,470,glow(480,300,295)+head('Tournaments','Six in the qualifier. Four in the final. One winner')
 +''.join(img(f'halls/award{k}.webp',l+52,t,w,f'filter:drop-shadow(0 14px 18px #000);z-index:{z}') for k,l,t,w,z in [(0,50,262,170,1),(1,166,236,200,2),(2,256,206,230,3),(5,345,138,270,5),(3,486,206,230,4),(4,614,236,200,2)])+f'<div style="position:absolute;left:0;right:0;bottom:0;height:70px;background:linear-gradient(transparent,#05080a)"></div>')
P['info-4-rewards']=(960,470,glow(480,290,285,'#1a5a4a')+head('Come back for more','Daily contracts, levels, titles and reactions')
 +img('contracts/chest_open.webp',330,150,300,'filter:drop-shadow(0 16px 22px #000);z-index:3')
 +img('rewards/title_virtuoso.webp',176,170,170,'transform:rotate(-8deg);filter:drop-shadow(0 10px 14px #000)')
 +img('rewards/title_sharper.webp',28,276,190,'transform:rotate(-6deg);filter:drop-shadow(0 10px 14px #000)')
 +img('rewards/wink_medal.webp',630,160,140,'transform:rotate(8deg);filter:drop-shadow(0 10px 14px #000)')
 +img('rewards/cake.webp',752,270,190,'transform:rotate(6deg);filter:drop-shadow(0 10px 14px #000)')
 +img('chip_stacks.webp',320,330,320,'z-index:4;filter:drop-shadow(0 10px 14px #000)'))
for n,(w,h,b) in P.items():
    f=O/'src'/(n+'.html'); f.write_text(f'<meta charset=utf-8><style>{css}</style>{b}',encoding='utf-8')
    s=1 if w==1920 or n=='embed' else 2  # itch shows "Embed BG" at its own size
    subprocess.run([r'C:\Program Files\Google\Chrome\Application\chrome.exe','--headless=new','--allow-file-access-from-files','--hide-scrollbars',f'--force-device-scale-factor={s}',f'--window-size={w},{h}','--virtual-time-budget=3000',f'--user-data-dir={os.environ["TEMP"]}\\itchshot',f'--screenshot={O/(n+".png")}',f.as_uri()],capture_output=True,timeout=60)
from PIL import Image
for a,b in [('ui-layout/lobby','shot-1-lobby'),('ui-layout/table','shot-2-table'),('tournament-halls/10000','shot-3-tournament'),('ui-layout/result','shot-4-result'),('ui-layout/lobby-leaders','shot-6-leaders')]:
    Image.open(R/f'build/{a}-1920x1080.png').convert('RGB').save(O/(b+'.png'),optimize=True)
for p in O.glob('info-*.png'): Image.open(p).convert('RGB').save(p.with_suffix('.jpg'),quality=92); p.unlink()
for p in [*O.glob('*.png'),*O.glob('*.jpg')]: print(p.name,Image.open(p).size,p.stat().st_size//1024)
s=Image.new('RGB',(1600,1100)); 
for n,x,y,w in [('cover',0,0,630),('banner',640,0,960),('shot-5-phones',0,510,1000),('background',1010,510,590)]:
    i=Image.open(O/(n+'.png')).convert('RGB'); s.paste(i.resize((w,i.height*w//i.width)),(x,y))
s.save(O/'src/check.png')
