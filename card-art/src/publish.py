"""publish.py [names...] : the finished card pictures for the game (600x540) and where their subject stands (keeps the foil off it) -> card-art/for-game/
They stay here, out of the folders tools/pack_art.py reads, until Wayne says they go in."""
import cv2,numpy as np,sys,os
D='/mnt/project-files/mobile-game/card-art/'; W,H=840,756
# name: (x, y, width) of the cut from the square picture as parts of its width; light, colour; the subject as polygons in the same parts, then what gets only a little foil
AT={'the-drowned-king':((0,.06,1.),1.24,1.55,None,[([(0,.71),(1,.71),(1,1),(0,1)],190),([(.12,.86),(.15,.83),(.19,.73),(.27,.82),(.25,.88),(.14,.915)],250)]),
'the-second-sun':((0,.08,1.),1.14,1.30,None,[([(0,.62),(1,.62),(1,1),(0,1)],215)]),
'the-world-root':((0,0,1.),1.12,1.22,None,None),
'the-warwolf':((0,.07,1.),1.22,1.35,None,None),
'grand-muster':((0,.09,1.),1.16,1.45,None,[([(0,.62),(.5,.58),(1,.5),(1,1),(0,1)],225),([(0,0),(1,0),(1,1),(0,1)],90)]),
'abyssal-harpoon':((0,.10,1.),1.28,1.30,None,[([(0,.74),(.24,.76),(.24,1),(0,1)],235),([(0,0),(1,0),(1,1),(0,1)],70)]),
'moonwheel':((0,.08,1.),1.20,1.40,None,[([(0,.68),(1,.68),(1,1),(0,1)],215),([(.19,.14),(.33,.14),(.33,.28),(.19,.28)],235),([(.33,.2),(.8,.2),(.8,.75),(.33,.75)],170),([(0,0),(1,0),(1,1),(0,1)],110)]),
'caldera':((0,.03,1.),1.06,1.15,None,None),
'linchpin':((0,.08,1.),1.22,1.25,None,None),
'the-old-barrow':((0,.09,1.),1.20,1.30,None,None),
'mother-oak':((0,.06,1.),1.16,1.30,None,[([(0,.72),(.62,.72),(.62,1),(0,1)],225)]),
'monsoon':((0,.10,1.),1.22,1.35,[[(.58,.95),(.60,.86),(.645,.79),(.645,.745),(.705,.74),(.71,.70),(.72,.66),(.76,.66),(.765,.70),(.79,.71),(.83,.72),(.875,.72),(.875,.77),(.97,.80),(1,.85),(1,1),(.58,1)]],[[(0,.05),(1,.05),(1,1),(0,1)]]),
'glass-obelisk':((0,.05,1.),1.20,1.28,[[(.262,.075),(.325,.18),(.335,.45),(.355,.62),(.36,.70),(.39,.745),(.14,.745),(.165,.67),(.185,.45),(.198,.18)]],[]),
'crown-gear':((0,.04,1.),1.22,1.25,None,[([(0,0),(1,0),(1,1),(0,1)],150)]),
'the-great-fountain':((0,.02,1.),1.14,1.30,'cut',[([(0,.75),(1,.75),(1,1),(0,1)],215)]),
'drowned-bastion':((0,.06,1.),1.28,1.30,'cut',[([(0,.30),(.15,.32),(.15,.29),(.31,.30),(.31,.41),(.34,.30),(.34,.21),(.46,.22),(.46,.27),(.55,.25),(.55,.1),(.66,.08),(.79,.14),(.78,.25),(.74,.42),(.77,.41),(.77,.39),(.86,.4),(.85,.6),(.93,.6),(.92,.8),(1,.82),(1,1),(0,1)],235)]),
'sun-colossus':((0,.04,1.),1.10,1.28,'cut',[([(0,.74),(1,.74),(1,1),(0,1)],190),([(.34,.06),(.5,.06),(.5,.24),(.34,.24)],235)]),
'inferno':((0,.07,1.),1.16,1.15,[[(0,.69),(1,.69),(1,1),(0,1)]],[[(0,.08),(.85,.08),(.85,1),(0,1)]]),
'sun-altar':((0,.03,1.),1.12,1.18,'cut',[([(0,.55),(1,.55),(1,1),(0,1)],170),([(.24,.25),(.36,.09),(.62,0),(.72,.2),(.74,.4),(.24,.42)],200)]),
'rootwork-mortar':((0,.07,1.),1.20,1.28,'cut',[([(0,.70),(1,.70),(1,1),(0,1)],210),([(.45,.27),(.72,.15),(.78,.35),(.66,.48),(.5,.5)],215)]),
'motherlode':((0,.07,1.),1.24,1.25,'cut',[([(0,.76),(1,.76),(1,1),(0,1)],170),([(0,0),(.3,0),(.28,.8),(0,.8)],150)]),
'white-silence':((0,.04,1.),1.12,1.30,'cut',[([(0,.78),(1,.78),(1,1),(0,1)],190),([(.55,.35),(1,.25),(1,.85),(.65,.8)],150)]),
'open-shaft':((0,.06,1.),1.14,1.28,[[(.13,.45),(.22,.30),(.36,.21),(.5,.17),(.65,.20),(.80,.29),(.88,.42),(.88,.62),(.82,.76),(.66,.86),(.5,.89),(.34,.85),(.18,.74),(.12,.6)]],[[(0,0),(1,0),(1,1),(0,1)]]),
'strongroom':((0,.04,1.),1.22,1.28,'cut',[([(.54,.12),(.74,.10),(.92,.3),(.92,.65),(.75,.83),(.54,.83)],225),([(0,.72),(1,.72),(1,1),(0,1)],170)]),
'still-water':((0,.06,1.),1.34,1.35,[[(.34,.08),(.40,.25),(.52,.42),(.545,.55),(.52,.65),(.43,.72),(.34,.73),(.24,.71),(.15,.63),(.13,.53),(.17,.42),(.29,.25)]],[]),
'first-spark':((0,.09,1.),1.18,1.20,'cut',[([(0,.76),(1,.76),(1,1),(0,1)],210)]),
'first-green':((0,.08,1.),1.22,1.35,'cut',[([(0,.70),(1,.70),(1,1),(0,1)],200)]),
'coalheart':((0,.09,1.),1.24,1.25,'cut',[([(0,.62),(1,.62),(1,1),(0,1)],170)]),
'heartwood':((0,.04,1.),1.18,1.25,'cut',[([(0,.62),(1,.55),(1,1),(0,1)],190)])}  # no polygons: the cutout of layers.py is the subject
def vivid(i,light,col):
    l=cv2.cvtColor(i.astype('f4')/255,cv2.COLOR_BGR2Lab); L=np.clip((l[...,0]/100-.02)/.98,0,1)**(1/light); c=np.hypot(l[...,1],l[...,2])+1e-3
    h=np.degrees(np.arctan2(l[...,2],l[...,1])); sk=np.exp(-((h-50)/18)**2)*np.clip((L-.3)/.2,0,1)*np.clip((40-c)/15,0,1); k=1+(col-1)*(1-.55*sk); t=c*k; t=np.where(t>50,50+(t-50)*.5,t); t=np.maximum(t,np.minimum(c,t+c*.0+c))
    l[...,0]=L*100; l[...,1:]*=(t/c)[...,None]; return (cv2.cvtColor(l,cv2.COLOR_Lab2BGR)*255).clip(0,255).astype('u1')
if __name__=='__main__':
    for n in sys.argv[1:] or AT:
        (x,y,w),li,co,P,Q=AT[n]; i=cv2.imread(D+f'ai/{n}.jpg'); S=i.shape[1]; a,b,c=int(x*S),int(y*S),int(w*S); h=int(c*.9); assert b+h<=i.shape[0]
        o=vivid(cv2.resize(i[b:b+h,a:a+c],(W,H),interpolation=cv2.INTER_AREA),li,co); cv2.imwrite(D+f'for-game/cards/{n}.webp',cv2.resize(o,(600,540),interpolation=cv2.INTER_AREA),[cv2.IMWRITE_WEBP_QUALITY,90])
        if P is None or P=='cut':  # 'cut' = one layer, the cutout of cut.py is the subject
            m=cv2.imread(D+f'layers/{n}-front.png',-1)[...,3] if P is None else cv2.imread(D+f'ai/{n}-mask.png',0); m=cv2.resize(m,(W,W),interpolation=cv2.INTER_AREA); [cv2.fillPoly(q:=np.zeros((W,W),'u1'),[np.int32([(a*W,b*W) for a,b in g])],v) is None or np.maximum(m,cv2.GaussianBlur(q,(0,0),9),out=m) for g,v in Q or []]; m=m[int(y*W):int(y*W)+H]; cv2.imwrite(D+f'for-game/subjects/{n}.webp',cv2.GaussianBlur(m,(0,0),2),[cv2.IMWRITE_WEBP_QUALITY,90]); continue
        m=np.zeros((H,W),'u1'); [cv2.fillPoly(m,[np.int32([((p-x)/w*W,(q-y)/w*W) for p,q in g])],v) for G,v in((Q,130 if n=='monsoon' else 175),(P,255)) for g in G]; cv2.imwrite(D+f'for-game/subjects/{n}.webp',cv2.GaussianBlur(m,(0,0),5),[cv2.IMWRITE_WEBP_QUALITY,90])
