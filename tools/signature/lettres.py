# Écriture de la signature : Caveat (graisse 700) tracé lettre par lettre. Produit signature_lettres.png (R : forme en champ de
# distance, V : moment du geste) et signature_lettres.json (place de chaque lettre, avance, chemin de la plume).
# Usage : python3 tools/signature/lettres.py
import json, os, sys, unicodedata
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd
from fontTools.ttLib import TTFont
R=os.path.abspath(os.path.join(os.path.dirname(__file__),'../..'))
POLICE=R+'/native/godot/ui/immersive08/fonts/Caveat.ttf'; SORTIE=R+'/native/godot/ui/immersive08/'
CORPS=256; CASE=80; PORTEE=7.0   # dessin en grand, case de l'atlas, portée du champ (pixels de la case)
cmap=TTFont(POLICE).getBestCmap(); asc=TTFont(POLICE)['hhea'].ascent/TTFont(POLICE)['head'].unitsPerEm
f=ImageFont.truetype(POLICE,CORPS); f.set_variation_by_axes([700])
LETTRES=[chr(c) for c in list(range(0x41,0x5b))+list(range(0x61,0x7b))+list(range(0xc0,0x180)) if c not in (0xd7,0xf7)]+list("0123456789,!?-.'’ȘșȚț")
LETTRES=[c for c in LETTRES if ord(c) in cmap]

def squelette(b):
    b=b.astype(np.uint8).copy()
    while True:
        n=0
        for pas in (0,1):
            p=np.pad(b,1); P=[p[:-2,1:-1],p[:-2,2:],p[1:-1,2:],p[2:,2:],p[2:,1:-1],p[2:,:-2],p[1:-1,:-2],p[:-2,:-2]]
            B=sum(x.astype(int) for x in P); A=sum(((P[i]==0)&(P[(i+1)%8]==1)).astype(int) for i in range(8))
            if pas==0: c=(P[0]*P[2]*P[4]==0)&(P[2]*P[4]*P[6]==0)
            else: c=(P[0]*P[2]*P[6]==0)&(P[0]*P[4]*P[6]==0)
            m=(b==1)&(B>=2)&(B<=6)&(A==1)&c; n+=m.sum(); b[m]=0
        if not n: return b.astype(bool)

V8=[(-1,0),(0,-1),(0,1),(1,0),(-1,-1),(-1,1),(1,-1),(1,1)]
def tracer(sk,ep):
    """Traits dans l'ordre du geste : le squelette est coupé aux croisements, les bouts qui se prolongent sont recousus,
    puis chaque trait part du haut (ou de la gauche) ; la hampe d'abord, les panses et barres ensuite."""
    pts=set(map(tuple,np.argwhere(sk)))
    def vois(p):
        v=[(p[0]+a,p[1]+b) for a,b in V8[:4] if (p[0]+a,p[1]+b) in pts]
        # Une diagonale ne compte que si aucun voisin droit n'y mène déjà.
        for a,b in V8[4:]:
            q=(p[0]+a,p[1]+b)
            if q in pts and (p[0]+a,p[1]) not in pts and (p[0],p[1]+b) not in pts: v.append(q)
        return v
    def segments():
        noeuds={p for p in pts if len(vois(p))!=2}
        segs=[];vus=set()
        for p in sorted(noeuds):
            for q in vois(p):
                if (p,q) in vus: continue
                t=[p,q];vus.add((p,q))
                while t[-1] not in noeuds:
                    n=[x for x in vois(t[-1]) if x!=t[-2]]
                    if not n: break
                    t.append(n[0])
                vus.add((t[-1],t[-2]));segs.append(t)
        libres=pts-noeuds-{p for t in segs for p in t}
        while libres:
            p=min(libres,key=lambda p:(p[0]-p[1]*.6));t=[p];libres.discard(p)
            while True:
                n=[x for x in vois(t[-1]) if x in libres]
                if not n: break
                n.sort(key=lambda x:x[1]);t.append(n[0]);libres.discard(n[0])
            t.append(p);segs.append(t)
        return segs,noeuds
    # Petites épines du squelette retirées.
    for _ in range(3):
        segs,noeuds=segments();n=0
        for t in segs:
            d0,d1=len(vois(t[0])),len(vois(t[-1]))
            if len(segs)>1 and len(t)<ep*1.15 and (d0==1)!=(d1==1):
                for p in (t[:-1] if d0==1 else t[1:]): pts.discard(p)
                n+=1
        if not n: break
    segs,noeuds=segments()
    if not segs: return [[p,p] for p in list(pts)[:1]]
    def sens(t,bout):
        u=t if bout==0 else t[::-1]; k=min(len(u)-1,max(3,int(ep*.9))); d=np.array(u[k],float)-np.array(u[0]); return d/(np.linalg.norm(d)+1e-6)
    bouts={}
    for i,t in enumerate(segs):
        if t[0]==t[-1] and t[0] not in noeuds: continue
        for b in (0,1): bouts.setdefault(t[0] if b==0 else t[-1],[]).append((i,b))
    # Croisements voisins réunis (un croisement large donne deux nœuds tout proches).
    cles=list(bouts); chef={c:c for c in cles}
    def tete(c):
        while chef[c]!=c: c=chef[c]
        return c
    for i,t in enumerate(segs):
        if len(t)<ep*.7 and t[0] in chef and t[-1] in chef and len(bouts[t[0]])>1 and len(bouts[t[-1]])>1: chef[tete(t[0])]=tete(t[-1])
    groupes={}
    for c in cles: groupes.setdefault(tete(c),[]).extend(bouts[c])
    lien={}
    for g in groupes.values():
        paires=sorted(((float(np.dot(sens(segs[a[0]],a[1]),sens(segs[b[0]],b[1]))),a,b) for k,a in enumerate(g) for b in g[k+1:] if a[0]!=b[0]),key=lambda x:x[0])
        pris=set()
        for v,a,b in paires:
            if v>-.35 or a in pris or b in pris: continue
            lien[a]=b;lien[b]=a;pris|={a,b}
    traits=[];fait=set()
    def suivre(i,b):
        t=[];
        while True:
            fait.add(i);u=segs[i] if b==0 else segs[i][::-1];t+=u if not t else u
            s=lien.get((i,1-b))
            if s is None or s[0] in fait: return t
            i,b=s
    for i in range(len(segs)):
        for b in (0,1):
            if i not in fait and (i,b) not in lien: traits.append(suivre(i,b))
    for i in range(len(segs)):
        if i not in fait: traits.append(suivre(i,0))
    traits=[t for t in traits if len(t)>=ep*.8] or [max(traits,key=len)]
    sortie=[]
    for t in traits:
        a,z=np.array(t[0],float),np.array(t[-1],float)
        if abs(a[0]-z[0])>.30*abs(a[1]-z[1])+ep*.5: inverse=a[0]>z[0]
        else: inverse=a[1]>z[1]
        sortie.append(t[::-1] if inverse else t)
    larg=max(p[1] for p in pts)-min(p[1] for p in pts)+1
    long_=max(map(len,sortie))
    sortie.sort(key=lambda t:min(p[1] for p in t)+(t[0][0])*.25-(ep*3 if len(t)>.5*long_ and min(p[1] for p in t)<min(p[1] for p in pts)+larg*.25 else 0))
    return sortie

def lisser(t):
    a=np.array(t,float)
    if len(a)>7: a=np.stack([nd.gaussian_filter1d(a[:,i],2.5,mode='nearest') for i in (0,1)],1)
    return a

cases={}; images=[]
MARGE=40
for c in LETTRES:
    L=int(f.getlength(c))+2*MARGE+40; H=int(CORPS*1.5)
    im=Image.new('L',(L,H)); ImageDraw.Draw(im).text((MARGE+20,int(CORPS*1.05)),c,font=f,fill=255,anchor='ls')
    b=np.asarray(im)>127
    lab,n=nd.label(b,structure=np.ones((3,3)))
    dist=nd.distance_transform_edt(b); ep=np.percentile(dist[b],95)
    comps=[]
    for i in range(1,n+1):
        m=lab==i
        ys,xs=np.nonzero(m); comps.append((m.sum(),xs.min(),m))
    gros=max(x[0] for x in comps); comps.sort(key=lambda x:(0 if x[0]>gros*.35 else 1,x[1]))
    traits=[]
    for _,_,m in comps:
        for t in tracer(squelette(m),ep): traits.append(lisser(t))
    # moment de chaque point : longueur tracée, un souffle entre deux traits
    s=0; pts=[]
    for i,t in enumerate(traits):
        if i: s+=min(np.linalg.norm(t[0]-traits[i-1][-1])*.55,CORPS*.25)
        d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(t,axis=0),axis=1))]
        for q,x in zip(t,d): pts.append((q[0],q[1],s+x,i))
        s+=d[-1]
    s=max(s,ep*2)
    P=np.array(pts); yy,xx=np.nonzero(np.ones_like(b)); 
    from scipy.spatial import cKDTree
    # Chaque point d'encre prend le moment du bout de trait le plus proche.
    _,k=cKDTree(P[:,:2]).query(np.argwhere(np.ones_like(b))); temps=(P[k,2]/s).reshape(b.shape)
    ys,xs=np.nonzero(b); x0,x1,y0,y1=xs.min(),xs.max()+1,ys.min(),ys.max()+1
    ox=MARGE+20; oy=int(CORPS*1.05)
    ech=(CASE-2*PORTEE-2)/max(x1-x0,y1-y0); ech=min(ech,(CASE-16)/(CORPS*.80))
    sd=np.where(b,dist,-nd.distance_transform_edt(~b))*ech
    gx=(np.arange(CASE)+.5-CASE/2)/ech+(x0+x1)/2-.5; gy=(np.arange(CASE)+.5-CASE/2)/ech+(y0+y1)/2-.5
    Y,X=np.meshgrid(gy,gx,indexing='ij')
    sdc=nd.map_coordinates(nd.gaussian_filter(sd,.5/ech),[Y,X],order=1,mode='nearest')
    tc=nd.map_coordinates(temps,[Y,X],order=0,mode='nearest')
    img=np.zeros((CASE,CASE,3),np.uint8); img[...,0]=np.clip(128+sdc/PORTEE*127,0,255); img[...,1]=np.where(sdc>-3.5,np.round(np.clip(tc,0,1)*63)*4,0)
    images.append(img)
    chemin=[]
    for i,t in enumerate(traits):
        q=[p for p in pts if p[3]==i]; pas=max(1,len(q)//max(3,int(len(q)/14))); g=q[::pas]
        if g[-1]!=q[-1]: g.append(q[-1])
        for j,p in enumerate(g): chemin+= [round((p[1]-ox)/CORPS,3),round((p[0]-oy)/CORPS,3),round(p[2]/s,3)]
    cote=CASE/ech/CORPS
    cases[c]={"a":round(f.getlength(c)/CORPS,4),"x":round(((x0+x1)/2-ox)/CORPS-cote/2,4),"y":round(((y0+y1)/2-oy)/CORPS-cote/2,4),"c":round(cote,4),"l":round(s/CORPS,3),"p":chemin}
COLS=16; rows=-(-len(images)//COLS); A=np.zeros((rows*CASE,COLS*CASE,3),np.uint8)
for i,(c,img) in enumerate(zip(cases,images)):
    A[i//COLS*CASE:(i//COLS+1)*CASE,i%COLS*CASE:(i%COLS+1)*CASE]=img; cases[c]["n"]=i
Image.fromarray(A).save(SORTIE+'signature_lettres.png',optimize=True)
json.dump({"_doc":"Écriture de la signature (tools/signature/lettres.py) : a avance, x y c place de la case (en corps, pied des lettres à 0), l longueur du geste, n rang dans la planche, p chemin de la plume (x, y, moment).","colonnes":COLS,"rangs":rows,"lettres":cases},open(SORTIE+'signature_lettres.json','w'),ensure_ascii=False,separators=(',',':'))
print(len(cases),A.shape,os.path.getsize(SORTIE+'signature_lettres.png'),os.path.getsize(SORTIE+'signature_lettres.json'))
