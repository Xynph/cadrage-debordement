# Abri de touche du match 3D : modèle original du projet, validé par Léo le 27/12/2026 (rendu Blender).
# Lancement (cloud, sans Blender installé) : python3 -m venv /tmp/bv && /tmp/bv/bin/pip install bpy==5.3.1
#   /tmp/bv/bin/python tools/blender/abri_touche.py <dossier de sortie>
# Écrit bord-terrain.glb (à copier dans native/godot/art/bord_terrain/bord_terrain.glb) et quatre images avant/après.
# Terrain vers -Y dans Blender (+Z dans le glb). Pièces du glb, une surface chacune, matières posées par
# native/godot/match_bord_terrain.gd : Abri, Bande et Hampe (couleurs neutres par sommet, valeurs sRGB), Vitre,
# Siege (un baquet, posé en instances), Protection (mousse de poteau) et Toile (drapeau).
# « --sans-images » : le glb seul. Aucun objet téléchargé, aucune marque.
import os
import bpy, bmesh, math, sys
from mathutils import Vector
IMAGES='--sans-images' not in sys.argv; ARGS=[a for a in sys.argv[1:] if not a.startswith('--')]
SORTIE=os.path.abspath(ARGS[0] if ARGS else '.'); os.makedirs(SORTIE,exist_ok=True)
L,P,H=11.5,2.2,2.2          # dimensions de l'abri actuel du jeu
bpy.ops.wm.read_factory_settings(use_empty=True)
S=bpy.context.scene
def mat(n,c,r=.6,m=0.,a=1.,tr=0.):
    M=bpy.data.materials.new(n); M.use_nodes=True; b=M.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value=(*c,1); b.inputs["Roughness"].default_value=r; b.inputs["Metallic"].default_value=m
    b.inputs["Alpha"].default_value=a
    if a<1:
        try: M.surface_render_method='BLENDED'
        except Exception: pass
    return M
steel=mat("Acier",(.50,.53,.56),.35,.8); anth=mat("Anthracite",(.035,.042,.05),.7)
ivory=mat("Ivoire",(.78,.75,.66),.7); siege=mat("Siege_club",(.02,.16,.09),.45)
vitre=mat("Vitre",(.62,.74,.78),.08,0,.26); sol=mat("Dalle",(.30,.30,.29),.9)
def add(o,m,col,bev=0,smooth=False):
    o.data.materials.append(m)
    for c in list(o.users_collection): c.objects.unlink(o)
    col.objects.link(o)
    if bev:
        b=o.modifiers.new("b","BEVEL"); b.width=bev; b.segments=2; b.limit_method='ANGLE'
    if smooth:
        for p in o.data.polygons: p.use_smooth=True
    return o
def box(s,p,m,col,bev=0):
    bpy.ops.mesh.primitive_cube_add(size=1,location=p); o=bpy.context.object; o.scale=s
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True); return add(o,m,col,bev)
def mesh(n,v,f,m,col,smooth=True):
    d=bpy.data.meshes.new(n); d.from_pydata(v,[],f); d.update(); o=bpy.data.objects.new(n,d); S.collection.objects.link(o)
    return add(o,m,col,0,smooth)
def tube(pts,r,m,col,k=6):
    v=[];f=[]
    for i,p in enumerate(pts):
        p=Vector(p); a=Vector(pts[max(i-1,0)]); b=Vector(pts[min(i+1,len(pts)-1)]); t=(b-a).normalized()
        u=t.cross(Vector((1,0,0)));  u=u.normalized() if u.length>1e-3 else Vector((0,1,0)); w=t.cross(u)
        for j in range(k):
            q=2*math.pi*j/k; v.append(p+u*math.cos(q)*r+w*math.sin(q)*r)
    for i in range(len(pts)-1):
        for j in range(k): f.append((i*k+j,i*k+(j+1)%k,(i+1)*k+(j+1)%k,(i+1)*k+j))
    f+= [tuple(range(k))[::-1],tuple(range((len(pts)-1)*k,len(pts)*k))]
    return mesh("Tube",v,f,m,col)
# avant : les boites du jeu (y negatif = terrain)
A=bpy.data.collections.new("avant"); S.collection.children.link(A)
box((L,P,.14),(0,0,2.2),ivory,A); box((L,.18,2.2),(0,1.0,1.1),anth,A)
for x in(-5.6,5.6): box((.12,P,2.2),(x,0,1.1),steel,A)
box((10.5,.48,.16),(0,.4,.52),mat("Banc",(.02,.06,.11)),A); box((10.5,.11,.38),(0,.4,.27),A.objects[-1].active_material,A)
# apres
B=bpy.data.collections.new("apres"); S.collection.children.link(B)
box((L,P,.10),(0,0,.05),sol,B,.02)
def prof(n=8,d=0.):
    r=[(1.0-d,.10),(1.0-d,1.25)]
    for i in range(1,n+1):
        q=math.pi/2*i/n; r.append((1.0-d-(.95)*(1-math.cos(q)),1.25+(.93-d)*math.sin(q)))
    r.append((-1.02,2.18-d)); return r
pr=prof()
for i in range(6):
    x=-L/2+.06+i*(L-.12)/5; tube([(x,y,z) for y,z in pr],.045,steel,B)
for y,z in((1.0,1.25),(-1.02,2.18),(.05,2.18)): tube([(-L/2+.06,y,z),(L/2-.06,y,z)],.035,steel,B)
pv=prof(8,.02)[1:]; v=[];f=[]
for y,z in pv: v+=[(-L/2+.08,y,z),(L/2-.08,y,z)]
for i in range(len(pv)-1): f.append((2*i,2*i+1,2*i+3,2*i+2))
mesh("Toit",v,f,vitre,B); box((L-.16,.05,1.12),(0,.98,.68),anth,B,.01)
for s in(-1,1):
    x=s*(L/2-.06); c=[(y,z) for y,z in pr]+[(-.45,1.75),(-.45,.10)]
    mesh("Flanc",[(x,y,z) for y,z in c],[tuple(range(len(c)))],vitre,B,False)
box((L-.1,.05,.17),(0,-1.05,2.13),anth,B,.012); box((L-.1,.012,.03),(0,-1.082,2.075),ivory,B)
# sieges baquets : 12 places
def siege_mesh():
    c=[(-.23,.44),(-.10,.41),(.08,.40),(.19,.44),(.25,.56),(.29,.76),(.32,.97),(.33,1.06)]
    w=[.21,.235,.24,.24,.24,.235,.215,.16]; n=4; v=[];f=[]
    for (y,z),h in zip(c,w):
        for j in range(n+1):
            t=-1+2*j/n; up=.055*abs(t)**2.4
            v.append((t*h,y-(up if z>.5 else 0),z+(up if z<=.5 else 0)))
    for i in range(len(c)-1):
        for j in range(n): a=i*(n+1)+j; f.append((a,a+1,a+n+2,a+n+1))
    return v,f
sv,sf=siege_mesh(); n=12; pas=(L-1.0)/n
for i in range(n):
    x=-L/2+.5+pas*(i+.5); o=mesh("Siege",[(x+a,b+.42,c) for a,b,c in sv],sf,siege,B)
    q=o.modifiers.new("e","SOLIDIFY"); q.thickness=.03
    box((.07,.10,.32),(x,.45,.25),steel,B)
box((L-.9,.09,.07),(0,.45,.40),steel,B)
def tris(C):
    dg=bpy.context.evaluated_depsgraph_get(); t=0
    for o in C.objects:
        m=o.evaluated_get(dg).to_mesh(); m.calc_loop_triangles(); t+=len(m.loop_triangles)
    return t
print("TRIANGLES avant",tris(A),"apres",tris(B))
# protection de poteau : mousse carrée à angles ronds, 0,42 m de côté et 1,60 m de haut, volume déjà connu des caméras du jeu (règle 1.7 : 0,50 m au plus du
# poteau au bord extérieur) ; drapeau de touche : hampe de 1,50 m (règle 1.8 : 1,20 m au moins), toile de 0,40 × 0,28 m.
C=bpy.data.collections.new("pieces"); S.collection.children.link(C)
def carre(z0,z1,d,m,ch=.03,r=.07,k=3):
    tour=lambda e:[(sx*(d-e-r)+r*math.cos(q),sy*(d-e-r)+r*math.sin(q)) for (sx,sy),q0 in zip(((1,1),(-1,1),(-1,-1),(1,-1)),(0,90,180,270)) for q in [math.radians(q0+90*i/k) for i in range(k+1)]]
    et=[(z0,0),(z1-ch,0),(z1,ch)]; t=len(tour(0)); v=[(x,y,z) for z,e in et for x,y in tour(e)]
    f=[(i*t+j,i*t+(j+1)%t,(i+1)*t+(j+1)%t,(i+1)*t+j) for i in range(len(et)-1) for j in range(t)]+[tuple(range((len(et)-1)*t,len(et)*t))]
    return mesh("Mousse",v,f,m,C,False)
carre(0,1.60,.21,siege).name="Protection"
carre(1.20,1.30,.214,ivory,.001).name="Bande"
hampe=tube([(0,0,0),(0,0,1.5)],.022,ivory,C); hampe.name="Hampe"
tv=[(.02+.40*i/5,0,1.19+.28*j/2) for j in range(3) for i in range(6)]
mesh("Toile",tv,[(j*6+i,j*6+i+1,(j+1)*6+i+1,(j+1)*6+i) for j in range(2) for i in range(5)],siege,C)
# export : une pièce = un objet, les teintes neutres passent par sommet
def srgb(c): return 12.92*c if c<=.0031308 else 1.055*c**(1/2.4)-.055
def piece(nom,objets,teinte=False,centre=None):
    dg=bpy.context.evaluated_depsgraph_get(); v=[];f=[];cols=[];lisse=[]
    for o in objets:
        m=o.evaluated_get(dg).to_mesh(); m.calc_loop_triangles(); d=len(v); c=o.material_slots[0].material.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value
        v+=[tuple(o.matrix_world@p.co-Vector(centre or (0,0,0))) for p in m.vertices]; cols+=[(srgb(c[0]),srgb(c[1]),srgb(c[2]),1)]*len(m.vertices)
        for t in m.loop_triangles: f.append(tuple(d+i for i in t.vertices)); lisse.append(m.polygons[t.polygon_index].use_smooth)
    d=bpy.data.meshes.new(nom); d.from_pydata(v,[],f); d.update()
    for p,l in zip(d.polygons,lisse): p.use_smooth=l
    b=bmesh.new(); b.from_mesh(d); bmesh.ops.recalc_face_normals(b,faces=b.faces); b.to_mesh(d); b.free()  # faces vers l'extérieur (Godot cache les autres)
    if teinte:
        a=d.color_attributes.new("Col","FLOAT_COLOR","POINT")
        for i,c in enumerate(cols): a.data[i].color=c
        d.color_attributes.active_color=a
    o=bpy.data.objects.new(nom,d); S.collection.objects.link(o); print("PIECE",nom,len(f),"triangles",[round(x,2) for x in o.dimensions]); return o
par=lambda m,col:[o for o in col.objects if o.material_slots[0].material==m]
sieges=par(siege,B); pieds=[o for o in B.objects if o not in sieges and o not in par(vitre,B)]
xs=-L/2+.5+pas*.5
anciens=[o for o in C.objects]
for o in anciens+list(B.objects): o.name="src_"+o.name
for d in list(bpy.data.meshes): d.name="src_"+d.name
g=lambda n:[o for o in anciens if o.name=="src_"+n]
sortie=[piece("Abri",pieds,True),piece("Vitre",par(vitre,B)),piece("Siege",sieges[:1],centre=(xs,0,0)),piece("Protection",g("Protection")),piece("Bande",g("Bande"),True),piece("Hampe",g("Hampe"),True),piece("Toile",g("Toile"))]
for o in bpy.data.objects: o.select_set(o in sortie)
bpy.context.view_layer.objects.active=sortie[0]
bpy.ops.export_scene.gltf(filepath=os.path.join(SORTIE,"bord-terrain.glb"),use_selection=True,export_format='GLB',export_yup=True,export_materials='NONE',export_vertex_color='ACTIVE',export_all_vertex_colors=False,export_texcoords=False)
for o in sortie: bpy.data.objects.remove(o)
C.hide_render=True
if not IMAGES: sys.exit(0)
# decor de rendu
D=bpy.data.collections.new("decor"); S.collection.children.link(D)
box((60,40,.02),(0,0,-.01),mat("Herbe",(.055,.17,.035),.95),D); box((60,.10,.012),(0,-2.6,.006),mat("Ligne",(.85,.85,.85)),D)
W=bpy.data.worlds.new("w"); S.world=W; W.use_nodes=True; W.node_tree.nodes["Background"].inputs[0].default_value=(.60,.72,.86,1); W.node_tree.nodes["Background"].inputs[1].default_value=.75
s=bpy.data.lights.new("s","SUN"); s.energy=3.2; s.angle=.03; so=bpy.data.objects.new("s",s); so.rotation_euler=(math.radians(48),0,math.radians(-32)); D.objects.link(so)
cam=bpy.data.cameras.new("c"); co=bpy.data.objects.new("c",cam); D.objects.link(co); S.camera=co
S.render.engine='CYCLES'; S.cycles.device='CPU'; S.cycles.samples=40; S.cycles.use_denoising=True; S.cycles.max_bounces=5; S.cycles.transparent_max_bounces=8
S.render.resolution_x,S.render.resolution_y=960,540; S.view_settings.view_transform='AgX'
def vue(p,c,lens):
    co.location=p; co.rotation_euler=(Vector(c)-Vector(p)).to_track_quat('-Z','Y').to_euler(); cam.lens=lens
for nom,p,c,l in(("large",(-9.5,-13,4.6),(0,0,.9),42),("pres",(-5.6,-4.6,1.9),(-2.2,.2,1.0),32)):
    vue(p,c,l)
    for C,k in((A,"avant"),(B,"apres")):
        A.hide_render=C is not A; B.hide_render=C is not B
        S.render.filepath=os.path.join(SORTIE,f"{nom}-{k}.png"); bpy.ops.render.render(write_still=True)
