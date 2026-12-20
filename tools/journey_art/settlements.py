"""Site models for the free-roaming campaign, placed on the shared height bake."""
import json
geo=json.loads((Path(art_args[0])/'sites.json').read_text(encoding='utf-8'))
random.seed(63259)
group("Settlements")
roofs=['304660','483c36','572626','477071','ae7036','536177','26634e','91362c','634034','293438','7e4027']
walls=['ded3bc','98998e','766e66','b29362','dfb474','a19999','9b9a6c','eed6b5','9b7050','596267','bf9b72']
flags=['24548a','adc6ca','ad3424','e7b14a','ffca52','a38dca','438c45','eb737f','11989e','4f9985','b5b14a']
def roof(x,y,z,w,h,d,c):
    a=w*.532;b=d*.562
    base=[(x-a,y,z-b),(x-a,y,z+b),(x+a,y,z+b),(x+a,y,z-b)]
    l=(x-a*.707,y+h,z);r=(x+a*.707,y+h,z)
    for pts,k in [([base[0],base[1],l],.71),([base[1],base[2],r,l],1.0),([base[2],base[3],r],.81),([base[3],base[0],l,r],.77)]:
        face(pts,col(c,k))
def hut(x,y,z,s,r):
    height=s*R(.51,.84)
    box(x,y+.38*height,z,s,1.24*height,.734*s,col(walls[r],R(.82,1.09)))
    if r in [4,6]:box(x,y+height,z,1.054*s,.085*s,.809*s,'b07c42')
    else:roof(x,y+height,z,s,.55*s,.77*s,pick([roofs[r],roofs[r],'663729','754e33']))
    if R(0,1)<.38:
        box(x+.264*s,y+height*1.174,z-.11*s,.14*s,.72*s,.14*s,slate)
    for sign in [-1,1]:
        box(x+sign*s*.23,y+.529*height,z+.378*s,.123*s,.188*s,.038*s,pick([ink,ink,goldhi]))
def spire(x,y,z,r,h,k,conical=True):
    c=walls[k]
    n=8 if k not in [2,4,6,10] else 4
    shaft(x,y-.08,z,r,h+.08,c,r*.892,n,pi/n)
    for off,m,d,paint in [(.0,1.111,.31,slate),(.77,1.018,.184,bronze),(.855,1.105,.394,c),(1.,1.145,.119,gold)]:
        shaft(x,y+h*off,z,r*m,d*r,paint,n=n,angle=pi/n)
    for s in [-1,1]:
        box(x+.215*r*s,y+.611*h,z+r*(.868 if n==8 else .666),r*.149,.244*h,.081*r,ink)
    if conical:
        shaft(x,y+h+.049*r,z,r*1.218,r*1.746,roofs[k],.376*r,n,pi/n)
        shaft(x,y+h+1.785*r,z,.481*r,r*.945,col(roofs[k],1.25),0,n,pi/n)
        shaft(x,y+h+2.32*r,z,.071*r,.61*r,gold,0,6)
    else:
        for i in range(n):
            box(x+cos(i*tau/n)*r*.836,y+h+.24*r,z+sin(i*tau/n)*r*.836,.374*r,.49*r,.377*r,c)
def rampart(x,y,z,r,h,k):
    n=12
    for i in range(n):
        a=i*tau/n;b=(i+1)*tau/n
        def post(t,w,u):
            return (x+(r+w)*cos(t),y+u*h,z+(r+w)*sin(t))
        for m,d,p,c in [(-.19,.108,.0,walls[k]),(0,.094,.821,slate),(.014,.116,.933,walls[k])]:
            v=p+.096 if p>0 else .821
            face([post(a,m,.975),post(a,d,.975),post(b,d,.975),post(b,m,.975)],c)
            face([post(a,d,p),post(a,d,v),post(b,d,v),post(b,d,p)],c)
        u,_,v=post(a,0,0)
        spire(u,y,v,.129*r,h*1.32,k,i%3==0 and k not in [4,6,2])
        for j in range(4):
            a1=a+(b-a)*(j+.49)*.25
            u,_,v=post(a1,.067,0)
            box(u,y+h*1.053,v,.057*r,.163*h,.057*r,walls[k])
# Keep site decorations deterministic. Changing one town must not restyle
# a distant region's trees or alter the river crossing models.
landmarks=Path(__file__).with_name('landmarks.py')
exec(compile(landmarks.read_text(encoding='utf-8'),str(landmarks),'exec'))


def place(name,x,y,z,kind,k):
    capital=kind=='city'
    size=2.64 if capital else (1.55 if kind in ('fort','port') else 1.17)
    if kind=='village':
        village(name,x,y,z,k)
        return
    if k==7 or (kind=='abbey' and k in (1,5)):
        sanctuary(name,x,y,z,k,size)
        return
    if k==8:
        docks(name,x,y,z,size)
        return
    if k==9:
        old_ruin(name,x,y,z,size)
        return
    if kind=='wood' and k==6:
        for j in range(8):
            a=2.39*j
            palm(x+.821*cos(a),y,z+.78*sin(a),R(.932,1.76))
        leafy(x,y,z,1.73,'348a5e')
        return
    if kind=='wood':
        for j in range(13):
            a=R(0,tau);d=R(.43,1.33)
            pine(x+cos(a)*d,y,z+d*sin(a),R(.99,1.76),pick(['214636','3e5931','36533c']))
        hut(x,y,z,.673,k)
        return
    if kind=='mine':
        for j in range(13):
            a=j/12*pi
            clump(x+cos(a)*1.16,y+.301,z-.63*sin(a),.64,.561+.672*sin(a),.72,pick(['534b45','5c5755','79786b']))
        for d in [-1,1]:
            gem(x+d*.73,y+.818,z+.113,.18,.557,.14,'b6c8ff')
        box(x,y+.436,z+.256,1.177,.9,.222,'201b1c')
        box(x,y+.891,z+.471,1.373,.164,.203,timber)
        for s in [-1,1]:
            box(x+s*.576,y+.424,z+.468,.123,.924,.207,'904729')
            box(x+s*.3,y+.052,z+1.033,.061,.042,1.504,ink)
        return
    shaft(x,y-.27,z,size*1.138,.31,'776846',size*1.05,16)
    rampart(x,y,z,size*.851,size*.284,k)
    for i in range(19 if capital else 10):
        a=i*2.399
        u=x+cos(a)*size*(.63 if i%3==0 else 1.029)
        v=z+sin(a)*size*(.583 if i%3==0 else 1.007)
        if abs(u-x)<.424 and v>z:continue
        hut(u,y+.041,v,size*R(.128,.261),k)
    for s in [-1,1]:
        spire(x+s*.225*size,y,z+.821*size,.139*size,.507*size,k,k in [0,1,7,8])
    box(x,y+.22*size,z+.867*size,.385*size,.409*size,.23*size,walls[k])
    box(x,y+.133*size,z+.99*size,.222*size,.292*size,.039*size,'302834')
    box(x,y+.411*size,z+.854*size,.425*size,.059*size,.296*size,roofs[k])
    if k==6:
        jade_pyramid(x,y,z,size)
    elif k==4:
        if name=='reeds':
            for d in [-1,1]:
                shaft(x+d*.415*size,y,z,.24*size,1.028*size,'c37841',.194*size,8)
                shaft(x+d*.415*size,y+.989*size,z,.227*size,.19*size,deep,.147*size,8)
            opening(x,y+.482*size,z,.393*size,cream,pi,1.37)
            palm(x,y,z-.522*size,1.441*size)
        else:
            solar(name,x,y,z,size)
    elif k==3:
        promenade(name,x,y,z,size)
    elif k==2:
        martial(name,x,y,z,size)
    elif k==1:
        for j in range(7):
            a=j*pi/6
            ice(x+cos(a)*size*.616,y,z-sin(a)*size*.514,R(.517,1.05)*size)
        alpine(x,y,z+.152*size,.779*size)
        flag(x-.247*size,y+.681*size,z+.223*size,.667*size,'2694be')
    elif k==5:
        for j in range(6):
            u=x+cos(j*pi/5)*size*.648
            v=z-.447*sin(j*pi/5)*size
            clump(u,y+.322*size,v,.289*size,(.489+.512*sin(j*pi/5))*size,.264*size,'6e657b')
        opening(x,y,z+.132*size,.487*size,'ebc87d',pi,1.73)
        gem(x,y+.833*size,z+.168*size,.121*size,.289*size,.125*size,'ffe3a9')
    elif k==10:
        for i in range(5):
            a=i*2.51
            u=x+.546*size*cos(a)
            v=z+.436*size*sin(a)
            shaft(u,y,v,.211*size,.307*size,ivory,n=7)
            shaft(u,y+.283*size,v,.263*size,.328*size,'7e3f2e',0,7)
        leafy(x,y,z-.26*size,1.196*size,'58943b')
        flag(x,y+size*.012,z+.487*size,1.09*size,flags[k])
    else:
        for d in [-1,1]:
            spire(x+d*size*.385,y,z+size*.005,.177*size,R(.57,.88)*size,k)
        spire(x,y,z-.241*size,.289*size,1.026*size,k)
        box(x,y+.36*size,z+.119*size,.533*size,.654*size,.562*size,walls[k])
        roof(x,y+.675*size,z+.119*size,.567*size,.438*size,.59*size,roofs[k])
        if name=='sunspire':
            crest(x,y+.672*size,z+.481*size,.414*size)
        flag(x,y+size*1.548,z-.236*size,.488*size,flags[k])
    if kind=='port' and k not in (3,2):
        mast(x+.62*size,y,z+.52*size,.76*size,'b44535')


for name,(x,y,z,kind,k) in geo["towns"].items():
    random.seed('site:'+name)
    place(name,x,y,z,kind,k)

random.seed(63259)
group("Bridges")
for l,r,z,h0,h1 in geo['bridges']:
    n=max(10,round((r-l)/.296))
    for i in range(n):
        x=l+(i+.5)*(r-l)/n
        t=(i+.5)/n
        y=h0*(1-t)+h1*t+sin(t*pi)*.49
        box(x,y-.103,z,(r-l)/n+.009,.237,1.16,pick(['ad926e','a59375','ad9778']))
        for sign in [-1,1]:
            box(x,y+.079,z+sign*.59,(r-l)/n+.002,.357,.118,'807568')
            if i%4==0:
                box(x,(y-.15)/2,z+sign*.59,.247,y+.841,.276,'756f62')
                box(x,y+.365,z+sign*.59,.329,.125,.354,'b5a993')
