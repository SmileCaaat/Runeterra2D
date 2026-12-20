"""Rebuild adventure scenery and party models with Blender 4.5 in background mode.
Arguments after -- are the scene, output .blend and output .glb. Geometry uses
Godot axes throughout; face() converts to Blender coordinates at export.
"""
import bpy, os, sys, random, math
from math import pi,sin,cos,tau
from pathlib import Path
scene, blend_path, glb_path, *art_args = sys.argv[sys.argv.index('--')+1:]
random.seed(575)
R=random.uniform
pick=random.choice
bpy.ops.wm.read_factory_settings(use_empty=True)
def linear(h):
    return tuple((int(h[i:i+2],16)/255)**2.2 for i in range(0,6,2))
def col(c,a=1):
    return tuple(min(1.,max(.001,v*a)) for v in (linear(c) if isinstance(c,str) else c))
def mix(a,b,u):
    return tuple(x*(1-u)+y*u for x,y in zip(col(a),col(b)))
def mat(name,glow=0):
    m=bpy.data.materials.new(name);m.use_nodes=True
    m.use_backface_culling=False
    nt=m.node_tree; bs=nt.nodes['Principled BSDF']
    att=nt.nodes.new('ShaderNodeVertexColor');att.layer_name='Pigment'
    nt.links.new(att.outputs['Color'],bs.inputs['Base Color'])
    bs.inputs['Roughness'].default_value=.92
    if glow:
        nt.links.new(att.outputs['Color'],bs.inputs['Emission Color'])
        bs.inputs['Emission Strength'].default_value=glow
    return m
stone=mat('Painted stone and timber')
lamp=mat('Sun crystals',1.4)
groups={}
def group(name,material=stone):
    global verts,faces,colors
    if name not in groups: groups[name]=([],[],[],material)
    verts,faces,colors,_=groups[name]
def face(v,c,shade=None,*,silk=False):
    start=len(verts)
    verts.extend((x,-z,y) for x,y,z in v)
    faces.append(tuple(range(start,start+len(v))))
    # A private fourth component is split into the cloth mask UV before export.
    colors.extend((*col(c,k),.4 if silk else 1.) for k in (shade if shade is not None else [1]*len(v)))
def box(x,y,z,w,h,d,c):
    l=x-w/2;r=x+w/2;b=y-h/2;t=y+h/2;m=z-d/2;p=z+d/2
    vs=[(l,b,m),(r,b,m),(r,b,p),(l,b,p),(l,t,m),(r,t,m),(r,t,p),(l,t,p)]
    for idx,k in [([0,1,2,3],.6),([4,7,6,5],1.05),([3,2,6,7],1),([1,0,4,5],.88),([0,3,7,4],.95),([2,1,5,6],.96)]:
        face([vs[i] for i in idx],col(c,k),[.78,.78,1,1] if k in [1,.88,.95,.96] else None)
def shaft(x,y,z,r,h,c,top=None,n=8,angle=pi/8,tilt=(0.,0.),gradient=.78):
    tr=r if top is None else top
    rings=[[(x+a*radius+f*tilt[0],y+h*f,z+b*radius+f*tilt[1]) for a,b in [(cos(angle+tau*i/n),sin(angle+tau*i/n)) for i in range(n)]] for radius,f in [(r,0),(tr,1)]]
    lo,hi=rings
    if r>0: face(lo,col(c,.64))
    if tr>0: face(hi[::-1],col(c,1.1))
    for i in range(n):
        j=(i+1)%n
        vv=([lo[i],hi[i],hi[j],lo[j]] if tr>0 else [lo[i],hi[i],lo[j]])
        face(vv,col(c,R(.925,1.05)),[gradient,1,1,gradient] if tr>0 else [gradient,1,gradient])
def gem(x,y,z,w,h,d,c):
    ring=[(x-w,y,z),(x,y,z+d),(x+w,y,z),(x,y,z-d)]
    for i in range(4):
        face([ring[i-1],ring[i],(x,y+h,z)],c)
        face([ring[i],ring[i-1],(x,y-h,z)],col(c,.73))
def clump(x,y,z,w,h,d,c,rough=.17):
    n=7; a=R(0,tau); rings=[]
    for r,v in [(.66,-.61),(1.,.02),(.74,.59)]:
        rings.append([(x+cos(a+i*tau/n)*w*r*R(1-rough,1+rough),y+h*(v+R(-.14,.14)),z+sin(a+i*tau/n)*d*r*R(1-rough,1+rough)) for i in range(n)])
        a+=.32
    for i in range(n):
        j=(i+1)%n
        for k in (0,1):
            b,t=rings[k:k+2]
            for vv in [[b[i],t[i],t[j]],[b[i],t[j],b[j]]]:
                face(vv,col(c,R(.8,1.16)*(.61 if k==0 else 1)))
        face([rings[2][i],(x+.1*w,y+h,z),rings[2][j]],col(c,R(1.04,1.29)))
        face([rings[0][j],(x,y-h,z),rings[0][i]],col(c,.56))
ivory='d7d0b9'; sand='aba999'; slate='687582'; deep='344359'; ink='243048'
gold='e0a453'; goldhi='ffdb86'; bronze='996031'; blue='244c88'; azure='3583ac'
def pine(x,y,z,h,c):
    shaft(x,y,z,.047*h,.42*h,'554346',.026*h,6)
    a=R(0,2);dx=R(-.05,.05)*h
    for i in range(4):
        u=i/4
        shaft(x+dx*u,y+(.12+.17*i)*h,z,(.22-.028*i)*h,.38*h,col(c,.76+.14*i),0,8,a+i*.44,(dx*.48,0),.46)
def leafy(x,y,z,h,c):
    shaft(x,y,z,.063*h,.75*h,'493e42',.024*h,6)
    for j in range(6):
        a=j*2.51
        r=.21 if j<5 else .03
        clump(x+cos(a)*r*h,y+(.58+j*.051)*h,z+sin(a)*r*h,.27*h,.27*h,.25*h,col(c,R(.76,1.17)))
def tower(x,y,z,r,h,roof=True):
    shaft(x,y,z,r,h,ivory,.91*r,10,pi/10)
    for off,rad,ht,c in [(0,1.2,.34,slate),(.17,1.07,.14,sand),(.6,.99,.08,slate),(.63,.99,.045,ivory),(.87,1.03,.22,slate),(.9,1.11,.15,ivory),(.98,1.15,.12,gold)]:
        shaft(x,y+off*h,z,rad*r,ht*r,c,n=10,angle=pi/10)
    for i in range(5):
        a=(i+.5)*tau/10+pi/10
        for t in [.48,.76]:
            shaft(x+.903*r*cos(a),y+h*t,z+.903*r*sin(a),.116*r,.52*r,deep,.095*r,5)
    if roof:
        base=y+h
        for i in range(3):
            shaft(x,base+i*.76*r,z,r*(1.25-.38*i),.94*r,col(blue,.89+i*.18),max(.024*r,r*(.75-.38*i)),10,pi/10)
        shaft(x,base+2.32*r,z,.088*r,.67*r,goldhi,0,6)
        gem(x,base+2.5*r,z,.134*r,.18*r,.134*r,gold)
    else:
        for i in range(10):
            box(x+cos(i*tau/10)*r,y+h+.15*r,z+sin(i*tau/10)*r,.37*r,.4*r,.37*r,ivory)
def arch(x,y,z,w,h,d,material):
    r=w*.5
    for i in range(14):
        a=pi*i/14;b=pi*(i+1)/14
        xl=x+r*cos(b);xr=x+r*cos(a);yl=y+h*sin(b);yr=y+h*sin(a)
        t=y+h+.53;p=z+d/2;m=z-d/2
        face([(xl,yl,p),(xr,yr,p),(xr,t,p),(xl,t,p)],material,[.63,.63,.93,.93])
        face([(xl,yl,m),(xr,yr,m),(xr,yr,p),(xl,yl,p)],slate)
        for c,rad,depth in [(sand,.27,.03),(ivory,.11,.052)]:
            def pt(q,u):return (x+(r+u)*cos(q),y+(h+u)*sin(q),p+depth)
            face([pt(b,0),pt(a,0),pt(a,rad),pt(b,rad)],c)
def pennant(x,y,z,w,h):
    # Folded cloth with woven stripe, contrasting spear head and glints.
    shaft(x,y,z,.042, h+.62,bronze,n=8)
    shaft(x,y+h+.56,z,.11,.4,goldhi,0,6)
    box(x,y+h+.33,z,w+.24,.064,.068,gold)
    for sign in [-1,1]: gem(x+sign*(w*.5+.15),y+h+.33,z,.091,.085,.088,goldhi)
    def uv(u,v):
        return (x+u*w*.5+.13*v*v,y+h+.3-v*h+.28*v*abs(u),z+.068+.052*sin(6*u+v*2)+v*.15)
    for i in range(24):
        u=i/12-1;s=(i+1)/12-1
        for v,t,c in [(0,.043,gold),(.043,.079,deep),(.079,.895,blue),(.895,.924,goldhi),(.924,.96,blue),(.96,1,gold)]:
            if i in [1,22] and c==blue:c=gold
            if i in [0,23]:c=deep
            shade=1.03+.29*sin(u*6)
            face([uv(u,t),uv(s,t),uv(s,v),uv(u,v)],col(c,shade))
    def emblem(pts,c):
        v=[]
        for u,t in pts:
            a,b,l=uv(u,t);v.append((a,b,z+.24+t*.15))
        face(v,c)
    emblem([(0,.16),(.245,.45),(0,.72),(-.245,.45)],goldhi)
    emblem([(0,.28),(.12,.45),(0,.61),(-.12,.45)],azure)
    for j in [-1,1]:
        emblem([(j*.22,.56),(j*.62,.3),(j*.49,.51),(j*.03,.76)],gold)


# Shared palette, using linear space for painterly shading and sRGB for swatches.
roof_blue = '126990'
cream = 'f4dfb6'
timber = '66393a'
coral = 'c84e31'
verdant = ['38876a','559658','77a747','407e59','559838']
conifers = ['216052','236256','296a5a','357c5e','19585a','23796d']
amber = ['ed9126','d76023','f6b132','d74428']

def disc(x,y,z,rx,rz,c,n=17,k=.0):
    vs=[]
    for i in reversed(range(n)):
        a=(i+R(-k,k))*tau/n
        r=R(1-k*.4,1+k*.4)
        vs.append((x+rx*r*cos(a),y,z+rz*r*sin(a)))
    face(vs,c)

def wreath(x,y,z,rx,rz,w,c,n=48):
    for i in range(n):
        def p(j,t):
            a=j*tau/n
            return x+(rx-t)*cos(a),y,z+(rz-t)*sin(a)
        face([p(i+1,0),p(i,0),p(i,w),p(i+1,w)],c)

def beams(x,y,z,u,v,w,r,c):
    # A round beam with arbitrary endpoints.
    from mathutils import Vector
    a,b=Vector((x,y,z)),Vector((u,v,w))
    d=(b-a).normalized()
    t=d.orthogonal().normalized()*r
    s=d.cross(t)
    marks=[t*cos(i*tau/6)+s*sin(i*tau/6) for i in range(6)]
    for i in range(6):
        lo,hi=marks[i-1],marks[i]
        face([tuple(a+lo),tuple(a+hi),tuple(b+hi),tuple(b+lo)],c)
    face([tuple(a+m) for m in reversed(marks)],c)
    face([tuple(b+m) for m in marks],c)

def hip(x,y,z,w,h,d,c,ratio=.35,gable=False):
    # Tiled roof with slim stepped eaves.
    def ring(t,p):
        u=w*.5*(1-(1-ratio)*t)+p
        v=d*.5*(1-.97*t)+p
        return [(x-u,y+t*h,z-v),(x+u,y+t*h,z-v),(x+u,y+t*h,z+v),(x-u,y+t*h,z+v)]
    box(x,y-.02*h,z,w,h*.09,d,timber)
    box(x,y+.01*h,z,w*1.018,h*.043,d*1.018,gold)
    for j in range(5):
        bottom=ring(j/5,.016*h)
        top=ring((j+1)/5,0)
        for i in range(4):
            paint=ivory if gable and i%2==0 else col(c,R(.89,1.08))
            face([bottom[i-1],top[i-1],top[i],bottom[i]],paint,[.72,1,1,.72])
    box(x,y+h,z,w*ratio+.05*h,.105*h,.13*h,gold)
    for s in [-1,1]:
        gem(x+s*w*.5*ratio,y+h,z,.065*h,.135*h,.065*h,goldhi)

def little_house(x,z,s,paint):
    y=.04
    box(x,y+.33*s,z,.97*s,.66*s,.72*s,pick([cream,ivory,'eac491']))
    box(x,y+.086*s,z,1.02*s,.18*s,.78*s,slate)
    box(x,y+.25*s,z+.38*s,.22*s,.44*s,.08*s,timber)
    for d in [-1,1]:
        box(x+.31*d*s,y+.4*s,z+.365*s,.13*s,.17*s,.03*s,deep)
        box(x+.31*d*s,y+.40*s,z+.39*s,.079*s,.11*s,.03*s,goldhi)
    box(x+.31*s,y+.91*s,z-.12*s,.13*s,.71*s,.15*s,ivory)
    hip(x,y+.67*s,z,1.19*s,.55*s,.96*s,paint,.73)

def flag(x,y,z,r,c=coral,*,silk=False):
    shaft(x,y,z,.022*r,1.15*r,gold,n=6)
    gem(x,y+1.13*r,z,.056*r,.115*r,.056*r,goldhi)
    for i in range(7):
        def pt(j,t):
            u=j/7
            return (x+r*u,y+r*(.99-.34*(1-u)*t+.036*sin(5*u)),z+r*.11*sin(6*u))
        face([pt(i,1),pt(i+1,1),pt(i+1,0),pt(i,0)],col(c,.93+.22*sin(i)),silk=silk)
    face([(x,y+.99*r,z+.005),(x+.23*r,y+.82*r,z+.12*r),(x,y+.65*r,z+.005)],goldhi)

def crest(x,y,z,s):
    gem(x,y,z,.31*s,.55*s,.09*s,gold)
    gem(x,y+.03*s,z+.036*s,.20*s,.34*s,.08*s,'58e5ed')
    for side in [-1,1]:
        for j in range(3):
            face([(x+u*s*side,y+t*s,z) for u,t in [(.22,.12-j*.15),(.96-j*.11,.51-j*.25),(.76-j*.13,.18-j*.205),(.24,-.005-j*.15)]],goldhi if j==0 else gold)

def blossom(x,y,z,r,c):
    for i in range(3):
        t=i*tau/3
        dx,dz=r*cos(t),r*sin(t)
        face([(x,y,z),(x+dx-dz*.57,y+r*.75,z+dz+dx*.57),(x+dx+dz*.57,y+r*.75,z+dz-dx*.57)],c)

if scene not in ("city", "field", "settlements", "company", "caravan", "ship", "riders", "supply", "camp"):
    raise ValueError("Unknown scene")
script_name = "units" if scene in ("company", "caravan", "ship", "riders", "supply", "camp") else scene
script = Path(__file__).with_name(script_name + ".py")
exec(compile(script.read_text(encoding="utf-8"), str(script), "exec"))

custom_silk=scene in ("company", "camp", "ship", "supply")
for name,(v,f,c,material) in groups.items():
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(v,[],f);mesh.update()
    att=mesh.color_attributes.new(name='Pigment',type='BYTE_COLOR',domain='POINT')
    if custom_silk:
        cloth=mesh.uv_layers.new(name="Silk")
        for loop in mesh.loops:
            cloth.data[loop.index].uv=(float(c[loop.vertex_index][3] < .7),.5)
        c=[(*rgba[:3],1.) for rgba in c]
    att.data.foreach_set('color',[a for rgba in c for a in rgba])
    mesh.color_attributes.active_color=att
    mesh.materials.append(material)
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    print(name,len(v),'vertices')
bpy.ops.wm.save_as_mainfile(filepath=blend_path)
bpy.ops.export_scene.gltf(filepath=glb_path,export_format='GLB',export_vertex_color='MATERIAL',export_normals=True,export_texcoords=custom_silk,export_cameras=False,export_lights=False)
