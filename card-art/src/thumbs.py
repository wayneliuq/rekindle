import json,re,subprocess
from pathlib import Path
from PIL import Image,ImageDraw
D=Path('/mnt/project-files/mobile-game/card-art/page')
c=json.loads(subprocess.check_output(['node','-e','eval(require("fs").readFileSync("%s/cards.js","utf8")+";globalThis.G=GROUPS");console.log(JSON.stringify(G.flatMap(g=>g.c)))'%D]))
fs={f.stem:f for f in Path('/home/user/rekindle/game/art').glob('realm*/cards/*.webp')}
F={'confluence':'confluence','the-crucible':'crucible','the-deep-thicket':'deepthicket','the-drowned-king':'drownedking','the-elder-grove':'eldergrove','high-tide-shrine':'hightide','the-second-sun':'secondsun','twinfire-tower':'twinfire','twin-oak':'twinoak','the-undertide':'undertide','the-undying-forge':'undyingforge','the-world-root':'worldroot'}
meta=json.load(open('/mnt/project-files/mobile-game/fusion/pieces/meta.json'))
out=[]
for x in c:
  s=re.sub(r'[^a-z0-9]+','-',x['n'].lower()).strip('-')
  if s in fs: im=Image.open(fs[s]).convert('RGB').resize((300,270),Image.LANCZOS)
  elif s in F:
    m=Image.open('/mnt/project-files/mobile-game/fusion/pieces/img/%s_a.webp'%F[s]).convert('RGBA'); w=m.width//8; h=m.height//3; m=m.crop((0,0,w,h)); m.crop(m.getbbox()); 
    k=min(290/w*1.25,262/h); m=m.resize((int(w*k),int(h*k)),Image.LANCZOS); im=Image.new('RGB',(300,270),'#4a3a60'); im.paste(m,((300-m.width)//2+int(w*k*.10),(270-m.height)//2),m)
  else: continue
  im.save(D/f'now-{s}.webp',quality=82); out.append(s)
print(len(out)); json.dump(out,open('/tmp/have.json','w'))
