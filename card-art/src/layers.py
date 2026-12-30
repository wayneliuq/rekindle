"""layers.py names... : splits a finished picture into front (rgba) and filled back -> card-art/layers/ (the whole square), and for the game
card-art/for-game/deep/<name>-front.webp, -back.webp, already placed for the card (game/play/depth.gd has the room around the window: ROOM there, FRONT and BACK here).
Cutouts come from cut.py (ai/<name>-mask.png); soft subjects (leaves, lava, sun) are cut by colour and by hand here."""
import cv2,numpy as np,sys,os; sys.path.insert(0,'/mnt/project-files/mobile-game/card-art/src'); from publish import AT,vivid,D
Z=924
# name: top of the card's window in the square, how much larger the front is, the height where it stands (it grows from there), may it rise over the frame
LAY={'the-world-root':(0,1.03,.9,0),'the-warwolf':(.07,1.04,.95,1),'grand-muster':(.09,1.05,.88,1),'abyssal-harpoon':(.10,1.04,.5,1),'moonwheel':(.08,1.04,.86,1),'caldera':(.03,1.03,.75,0),
     'the-second-sun':(.08,1.04,.9,1),'the-drowned-king':(.06,1.06,.84,1),
     'linchpin':(.08,1.04,.86,1),'the-old-barrow':(.09,1.03,.72,1),'mother-oak':(.06,1.04,.86,1),'crown-gear':(.04,1.03,.80,0)}
FRONT,BACK=(-50,-140,852,866),(-40,-40,832,756)  # x, y, width, height in card units (the window is 752x676 at 0, 0)
S=1.15  # pixels to a unit
def ramp(v,a,b): t=np.clip((v-a)/(b-a),0,1); return t*t*(3-2*t)
def alpha(n,raw):
    m=cv2.imread(D+f'ai/{n}-mask.png',0); a=ramp(cv2.resize(m,(Z,Z),interpolation=cv2.INTER_AREA).astype('f4')/255,.12,.88); B,G,R=[raw[...,k].astype('f4') for k in range(3)]; Y,X=np.mgrid[:Z,:Z]/Z
    if n=='the-world-root':
        L=cv2.GaussianBlur(R*.3+G*.59+B*.11,(0,0),.7); leaf=np.maximum(1-ramp(L,92,122),ramp(G-B,22,44)*(1-ramp(L,150,175))); leaf*=(1-ramp(Y,.35,.38))*(1-(((X<.15)|(X>.85))&(Y>.315)))*(1-((X<.10)&(Y<.2)))
        a=np.maximum(a,leaf); mid=ramp(X,.44,.52)*(1-ramp(X,.80,.84)); a=np.maximum(a,ramp(Y,.70,.78)*(1-mid)+ramp(Y,.84,.90)*mid)
    if n=='caldera':
        w=ramp(cv2.GaussianBlur(R-B,(0,0),.8),2,34); a=np.maximum(w*(Y<.62),ramp(Y,.555,.60)); a=np.maximum(a,cv2.fillPoly(np.zeros((Z,Z),'u1'),[np.int32([(p*Z,q*Z) for p,q in [(.0,.57),(.09,.53),(.14,.45),(.2,.47),(.25,.52),(.33,.51),(.38,.6),(.6,.6),(.65,.5),(.69,.42),(.74,.47),(.8,.53),(.88,.58)]])],1).astype('f4')); 
        s=cv2.resize(m,(Z,Z)); a=np.maximum(a,((X>.82)&(X<.95)&(Y>.375)&(Y<.6)&(cv2.GaussianBlur(R+G+B,(0,0),1)<300)&(R>B-12)).astype('f4'))
    if n=='the-second-sun':
        r=np.hypot((X-.657)/.222,(Y-.330)/.232); fire=ramp(R*.6+G*.6-B*.3,95,150)*(1-ramp(r,1.25,1.5)); a=np.maximum(np.maximum(a,1-ramp(r,.985,1.01)),fire*(r>.9))
        c=np.zeros((Z,Z),'u1')
        for g in [(.11,.60),(.17,.565),(.24,.50),(.31,.46),(.37,.415),(.44,.36),(.49,.31)],[(.45,.585),(.50,.52),(.55,.45),(.585,.39)],[(.735,.33),(.765,.42),(.79,.52),(.82,.62),(.845,.74)],[(.86,.42),(.90,.50),(.95,.58),(1,.66)],[(.555,.54),(.535,.60),(.51,.66)],[(.73,.55),(.74,.61),(.765,.69)]:
            cv2.polylines(c,[np.int32([(p*Z,q*Z) for p,q in g])],False,255,int(.034*Z))
        a=np.maximum(a,cv2.GaussianBlur(c,(0,0),4)/255.); g=ramp(Y,.665,.70); a=np.maximum(a,g); post=cv2.fillPoly(np.zeros((Z,Z),'u1'),[np.int32([(p*Z,q*Z) for p,q in P]) for P in ([(.03,.545),(.12,.545),(.125,.7),(.02,.7)],[(.48,.625),(.525,.625),(.535,.7),(.47,.7)],[(.755,.66),(.80,.66),(.80,.74),(.74,.74)],[(.865,.68),(.98,.68),(.98,.8),(.85,.8)])],255); a=np.maximum(a,cv2.GaussianBlur(post,(0,0),2)/255.)
    if n=='linchpin':
        p=np.zeros((Z,Z),'u1'); [cv2.fillPoly(p,[np.int32([(x/1932*Z,y/1932*Z) for x,y in g])],255) for g in ([(603,1555),(640,1740),(800,1832),(1030,1842),(1230,1822),(1500,1742),(1700,1602),(1892,1500),(1892,1350),(1800,1290),(1500,1268),(1200,1290),(900,1395),(770,1475)],[(662,1400),(676,1340),(697,1332),(720,1340),(738,1385),(752,1410),(762,1530),(662,1540)],[(745,1450),(780,1385),(940,1225),(975,1245),(840,1400),(775,1465)])]
        a=np.maximum(np.maximum(a,cv2.GaussianBlur(p,(0,0),1.5)/255.),ramp(Y,.80,.87))
    if n=='the-old-barrow':
        L=(R*.3+G*.59+B*.11); sky=cv2.medianBlur(L.clip(0,255).astype('u1'),71).astype('f4'); sky=np.maximum(sky,cv2.GaussianBlur(sky,(0,0),20)); line=np.interp(np.arange(Z)/Z*1932,[0,150,400,600,800,950,1050,1170,1350,1500,1640,1780,1850,1932],[545,500,450,452,515,610,650,715,775,845,940,1050,1085,1095])/1932
        g=ramp(cv2.GaussianBlur(G-B,(0,0),1),-22,-8)*ramp(Y-line,-.022,-.012); a=np.maximum(np.maximum(ramp(Y-line,.0,.012),g),ramp(sky-L,9,24)*ramp(Y,.10,.12)*ramp(line+.02-Y,0,.01)*(1-ramp(line-Y,.19,.20))*(X<.888))
    if n=='mother-oak':
        L=cv2.GaussianBlur(R*.3+G*.59+B*.11,(0,0),.7); leaf=np.maximum(ramp(R-B,22,40)*(1-ramp(L,112,140)),1-ramp(L,62,85))*(1-ramp(Y,.735,.765))*ramp(X,.055,.075)*(1-(X<.33)*(Y<.2))*(1-(X<.17)*(Y<.52))*(1-(X>.555)*(Y>.655))*(1-(X<.10)*(Y>.70))*np.maximum(1-ramp(Y,.655,.67),ramp(R-B,58,75))
        a=np.maximum(a,leaf); gl=np.interp(X[0],[0,.25,.40,.47,.56,.70,.86,1],[.95,.93,.89,.855,.85,.84,.80,.79]); a=np.maximum(a,ramp(Y-gl,0,.04))
    if n=='crown-gear':  # the whole machine in front of the dark hall: its wheels must stay in the crown's teeth
        p=np.zeros((Z,Z),'u1'); k=Z/1932; [cv2.fillPoly(p,[np.int32([(x*k,y*k) for x,y in g])],255) for g in ([(1328,0),(1492,0),(1800,378),(1932,328),(1932,425),(1800,482),(1690,440),(1560,290)],[(400,0),(580,0),(232,262),(292,352),(215,440),(20,700),(0,730),(0,590),(112,440),(92,350),(0,205),(0,130),(182,250)],[(400,190),(478,128),(860,262),(860,470),(780,425)],[(1075,255),(1290,212),(1290,140),(1390,140),(1395,190),(1932,55),(1932,150),(1530,300),(1155,425),(1075,440)])]
        for c,r in (((100,1700),(548,625)),((1830,1730),(565,610)),((1950,1000),(345,495))): cv2.ellipse(p,(int(c[0]*k),int(c[1]*k)),(int(r[0]*k),int(r[1]*k)),0,0,360,255,-1)
        a=np.maximum(np.maximum(a,cv2.GaussianBlur(p,(0,0),1.5)/255.),ramp(Y,.72,.78))
    if n=='the-drowned-king': a=a*(1-ramp(Y,.80,.89))*(1-((X<.28)&(Y>.70)))
    if n=='grand-muster': a=a*(1-((X>.66)&(Y>.6)))
    return a
def split(n):
    _,li,co,*_r=AT[n]; raw=cv2.resize(cv2.imread(D+f'ai/{n}.jpg'),(Z,Z),interpolation=cv2.INTER_AREA); f=vivid(raw,li,co).astype('f4'); a=alpha(n,raw)
    hole=cv2.dilate((a>.03).astype('u1'),np.ones((7,7),'u1')); k=(1-hole).astype('f4')[...,None]; k=k*((f[...,0]>f[...,2]*1.15)&(f.max(2)<95))[...,None].astype('f4') if n=='crown-gear' else k; P=[(f*k,k)]  # colours pulled in from around the hole, coarse to fine
    while min(P[-1][0].shape[:2])>3: c,q=P[-1]; P.append((cv2.resize(c,None,fx=.5,fy=.5,interpolation=cv2.INTER_AREA),cv2.resize(q,None,fx=.5,fy=.5,interpolation=cv2.INTER_AREA)[...,None]))
    o=P[-1][0]/np.maximum(P[-1][1],1e-4)
    for c,q in P[-2::-1]: o=c+cv2.resize(o,c.shape[1::-1],interpolation=cv2.INTER_LINEAR)*(1-np.clip(q,0,1))
    g=cv2.GaussianBlur(np.random.default_rng(1).normal(0,1,(Z,Z)).astype('f4'),(0,0),1.2)[...,None]; e=cv2.GaussianBlur(hole.astype('f4'),(0,0),2)[...,None]; back=((o+g*5)*e+f*(1-e)).clip(0,255).astype('u1')
    b=(a>.95).astype('f4'); w=cv2.GaussianBlur(b,(0,0),3); G=cv2.GaussianBlur(f*b[...,None],(0,0),3)/np.maximum(w,1e-3)[...,None]; s=ramp(a,.6,.95)[...,None]; F=np.where(w[...,None]>.02,f*s+G*(1-s),f).clip(0,255)
    os.makedirs(D+'layers',exist_ok=True); fr=np.dstack([F,a*255]).astype('u1'); cv2.imwrite(D+f'layers/{n}-back.png',back); cv2.imwrite(D+f'layers/{n}-front.png',fr)
    y,k,base,pop=LAY[n]; u=Z/812; os.makedirs(D+'for-game/deep',exist_ok=True)  # the square is 812 units wide and starts 30 left of the window
    def put(im,r,k,b,edge):  # the picture on a canvas of its own: canvas pixel -> unit -> square
        x0,y0,w,h=r; f=lambda c,at,mid: ((c-at-mid)/k+mid)*u; ox,oy=-30,-27-y*812; M=np.float32([[u/k/S,0,f(x0,ox,406)],[0,u/k/S,f(y0,oy,b*812)]])
        return cv2.warpAffine(im,M,(round(w*S),round(h*S)),flags=cv2.INTER_AREA|cv2.WARP_INVERSE_MAP,borderMode=edge)
    q=[cv2.IMWRITE_WEBP_QUALITY,90]; cv2.imwrite(D+f'for-game/deep/{n}-back.webp',put(back,BACK,1.0,.5,cv2.BORDER_REPLICATE),q); cv2.imwrite(D+f'for-game/deep/{n}-front.webp',put(fr,FRONT,k,base,cv2.BORDER_CONSTANT),q)
    return np.hstack([back,(F*a[...,None]+np.array([60,220,60])*(1-a[...,None])).astype('u1')])
if __name__=='__main__':
    for n in sys.argv[1:]: cv2.imwrite(f'/tmp/L-{n}.jpg',cv2.resize(split(n),None,fx=.72,fy=.72,interpolation=cv2.INTER_AREA))
