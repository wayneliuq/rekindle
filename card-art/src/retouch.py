"""retouch.py : small repairs on finished pictures: <name>-untouched.jpg -> <name>.jpg in card-art/ai/"""
import cv2,numpy as np
D='/mnt/project-files/mobile-game/card-art/ai/'
def soft(i,m,r): f=cv2.GaussianBlur(m,(0,0),r)[...,None]/255.; return f
i=cv2.imread(D+'first-green-untouched.jpg'); m=np.zeros(i.shape[:2],'u1'); cv2.line(m,(611,200),(684,173),255,17)
cv2.imwrite(D+'first-green.jpg',cv2.inpaint(i,m,7,cv2.INPAINT_TELEA),[1,95])
i=cv2.imread(D+'open-shaft-untouched.jpg'); m=np.zeros(i.shape[:2],'u1'); cv2.rectangle(m,(1955,635),(2022,682),255,-1); i=cv2.inpaint(i,m,7,cv2.INPAINT_TELEA)
for a,b,w in (((1300,300),(1890,0),62),((1600,455),(2048,132),66)):  # the tyre treads become smooth ruts: blurred along the track only
    t=np.float32([b[0]-a[0],b[1]-a[1]]); t/=np.hypot(*t); k=np.zeros((141,141),'f4'); c=70; cv2.line(k,(round(c-t[0]*62),round(c-t[1]*62)),(round(c+t[0]*62),round(c+t[1]*62)),1,3); k/=k.sum()
    g=cv2.filter2D(i.astype('f4'),-1,k); n=cv2.GaussianBlur(np.random.default_rng(2).normal(0,1,i.shape[:2]).astype('f4'),(0,0),2)[...,None]*14
    m=np.zeros(i.shape[:2],'u1'); cv2.line(m,a,b,255,w); f=soft(i,m,9); i=(g+n)*f+i*(1-f)
    i=i.clip(0,255).astype('u1')
cv2.imwrite(D+'open-shaft.jpg',i,[1,95])
