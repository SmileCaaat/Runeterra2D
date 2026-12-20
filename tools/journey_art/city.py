"""Sunspire square. The four removable groups match city.tscn occluders."""
from math import hypot, sqrt

random.seed(3449)
group('Quay')
def tile(x,z,w,h,c):
    r=R(.021,.088)
    a=x-w*.5;b=x+w*.5;u=z-h*.5;v=z+h*.5
    p=[(a+r,u),(b-r,u),(b,u+r),(b,v-r),(b-r,v),(a+r,v),(a,v-r),(a,u+r)]
    face([(i,0,j) for i,j in reversed(p)],c)
    for k in [2,3,4,5,6]:
        l,t=p[k-1]; m,o=p[k]
        face([(l,0,t),(m,0,o),(m,-.032,o+.011),(l,-.032,t+.011)],col(c,.68))
def medallion(x,z,r):
    disc(x,.006,z,r,r,'71685c',72)
    disc(x,.007,z,r*.976,r*.976,'d3b17b',72)
    disc(x,.008,z,r*.943,r*.943,'afb1a1',72)
    wreath(x,.01,z,r*.818,r*.818,.063,slate,72)
    for i in range(32):
        a=i*tau/32
        def pt(u,v,y):return (x+r*(u*cos(a)-v*sin(a)),y,z+r*(v*cos(a)+u*sin(a)))
        face([pt(.838,0,.012),pt(.884,.034,.012),pt(.933,0,.012),pt(.884,-.034,.012)],slate if i%2 else 'edcd82')
        if i%2:continue
        w=.812 if i%4==0 else .607
        for s,c in [(-1,'536574'),(1,'7c8d91')]:
            face([pt(.081,0,.014),pt(.29,.143*s,.014),pt(w,0,.014)],c)
            face([pt(.179,0,.015),pt(.31,.076*s,.015),pt(w*.87,0,.015)],'dfa851' if s<0 else 'ffe09c')
    for k,c in enumerate([deep,gold,'688a91','9fd7c5']):
        s=r*(.265-k*.048)
        disc(x,.016+.001*k,z,s,s,c,16)
    for s in [-1,1]:
        face([(x,.022,z-.3),(x+.184*s,.022,z),(x,.022,z+.3)],goldhi)
box(0,-.289,0,35,.529,19,'74695c')
for i in range(28):
    z=i*.632-8.9
    x=-17.1+R(-.4,.11)
    while x<16.5:
        w=R(.788,1.36)
        m=hypot(x-3.8,z-1.18)
        c=pick(['acaca0','adb2aa','b9b4a2','a7aba0','b0afa1','a9b0aa'])
        if z>5.98 or z< -5.8:c=pick(['9e9989','898a83','949389','8b938d'])
        if m<4.8 or abs(z-1.8)<1.8:c=pick(['c7c0a8','c7c1af','c1c1b7','b9b7a9','b9bbb1'])
        tile(x+w*.5,z,w-.016,.617,col(c,R(.94,1.06)))
        x+=w
for z in [-6.682,5.96,6.19]:
    box(0,.005,z,31.65,.008,.108,'8b7965')
    box(0,.012,z,31.65,.01,.033,'d5ab62')
for x in range(-15,16):
    for d,c in [(.176,bronze),(.119,gold)]:
        face([(x+d*cos(i*pi*.5),.019-d*.01,6.07+d*sin(i*pi*.5)) for i in range(4)],c)
medallion(3.8,1.16,3.42)
medallion(-12.61,4.48,1.36)
for i in range(30):
    x=i*1.12-16
    box(x,.092,8.58,1.091,.292,.59,ivory)
    box(x,-.363,8.88,1.094,.746,.126,slate)
    if i%3==0:
        box(x,.305,8.57,.712,.954,.721,sand)
        box(x,.756,8.57,.794,.15,.804,ivory)
        box(x,.852,8.57,.632,.105,.64,gold)
    for j in range(4):
        disc(x+R(-.5,.5),.011,8.019+R(-.375,.09),R(.21,.57),R(.24,.5),pick(['768150','8c9858','7b8f56']),9,.22)
for x,z in [(-.72,-3.37),(-11.72,.06),(-7.6,-3.25),(12.26,-4.7),(-14.02,6.7),(14.1,7.15),(8.07,7.1)]:
    for k in range(40):
        a=R(0,tau);r=sqrt(R(0,1))*2.7;u=x+r*cos(a);v=z+r*sin(a)
        disc(u,.017+R(0,.003),v,R(.082,.391),R(.06,.207),pick(['7f8c4a','909755','8fa568','89a55b','adb07a']),9,.29)
        if R(0,1)<.43:
            blossom(u,.029,v,R(.055,.132),pick(amber+['ffffcb','fcce7a']))

def pot(x,y,z,r,c):
    shaft(x,y,z,r*.69,r*1.4,c,r,10)
    shaft(x,y+r*1.17,z,r*1.04,.17*r,cream,n=10)
    shaft(x,y+r*1.39,z,r*.836,.018,'473836',n=10)
    for k in range(9):
        a=k*2.399
        shaft(x+r*.49*cos(a),y+r*1.41,z+r*.49*sin(a),r*.29,R(.52,1.61)*r,pick(verdant),0,4,tilt=(r*.53*cos(a),r*.53*sin(a)))
    for k in range(8):
        a=k*2.399
        blossom(x+r*.64*cos(a),y+r*R(1.9,2.64),z+r*.64*sin(a),.37*r,pick([coral,'f3ab27','fff19e','f65f44']))
def crates(x,y,z,s):
    box(x,y+.49*s,z,s,s,.96*s,'a15830')
    for i in range(5):
        box(x+s*(i*.19-.38),y+.5*s,z+.491*s,s*.178,s*.85,s*.041,col('b67946',R(.86,1.24)))
    for t in [.073,.93]:
        box(x,y+s*t,z,s*1.05,s*.119,s*1.084,'70442e')
    beams(x-s*.417,y+.137*s,z+s*.553,x+.417*s,y+.86*s,z+s*.553,s*.064,'ca9054')
def barrel(x,y,z,s):
    shaft(x,y,z,.384*s,.477*s,'9b5b36',.433*s,12)
    shaft(x,y+.477*s,z,.433*s,.49*s,'a36137',.384*s,12)
    for i in [.119,.475,.83]:
        shaft(x,y+i*s,z,(.42 if i!=.475 else .443)*s,.069*s,deep,n=12)
    shaft(x,y+s*.954,z,.364*s,.022*s,'bc844d',n=12)
def window(x,y,z,w,h):
    box(x,y,z,w,h,.125,deep)
    box(x,y,z+.063,w*.768,h*.78,.07,'ed9845')
    for s in [-1,1]:
        box(x+s*w*.55,y,z+.12,.146,h*1.09,.127,'915035')
        box(x,y+s*h*.55,z+.12,w*1.25,.124,.19,bronze)
    box(x,y,z+.153,.064,h,.053,timber)
    box(x,y+.12*h,z+.153,w,.068,.063,timber)
    box(x,y-h*.62,z+.116,w*1.4,.11,.35,cream)
def canopy(x,y,z,w,d,c):
    def cloth(u,v):
        return (x+(u-.5)*w,y-.44*v*d+.08*sin(v*pi),z+v*d)
    for j in range(9):
        l,r=j/9,(j+1)/9
        tone=c if j%2==0 else cream
        for i in range(5):
            a,b=i/5,(i+1)/5
            face([cloth(l,a),cloth(l,b),cloth(r,b),cloth(r,a)],col(tone,1-.047*i))
        for i in range(7):
            def hem(u):
                return (x+w*((j+u)/9-.5),y-.44*d-.087-.15*sin(u*pi),z+d+.042)
            a,b=i/7,(i+1)/7
            face([hem(a),hem(b),cloth((j+b)/9,1),cloth((j+a)/9,1)],tone)
    for s in [-1,1]:
        u=x+s*(w*.5-.057)
        shaft(u,0,z+d-.09,.069,y-.44*d+.18,timber,n=7)
        gem(u,y-.44*d+.16,z+d-.09,.082,.22,.097,gold)
        beams(u,y-.14,z,u,y-.44*d-.083,z+d,.061,timber)
def lantern(x,y,z,s):
    for v,r,h,c in [(0,.42,.128,bronze),(.134,.364,.642,'ffc466'),(.79,.42,.09,bronze)]:
        shaft(x,y+v*s,z,s*r,h*s,c,n=6)
    shaft(x,y+.9*s,z,.447*s,.335*s,slate,.088*s,6)
    gem(x,y+1.25*s,z,.117*s,.185*s,.109*s,gold)
    for i in range(6):
        a=i*tau/6+pi/8
        shaft(x+.36*s*cos(a),y+.06*s,z+.36*s*sin(a),.036*s,.84*s,timber,n=5)

group('Inn')
# A two-storey timber bakery with a tiled roof, a clock and a hanging sign.
x=-6.68; z=-3.4
box(x,1.81,z,4.07,3.62,3.16,'ebcd96')
box(x,.22,z,4.29,.46,3.38,'847666')
for y,w,h,d,c in [(.57,4.24,.13,3.27,ivory),(2.25,4.32,.212,3.4,timber),(2.39,4.34,.069,3.42,bronze),(3.49,4.42,.239,3.45,timber)]:
    box(x,y,z,w,h,d,c)
for side in [-1,1]:
    for j in range(3):
        box(x+side*1.999,1.969,z-1.56+j*1.56,.196,3.245,.18,'804833')
    for j in range(2):
        box(x+side*.562,1.236,z+1.62,.145,2.18,.18,timber)
    window(x+side*1.27,1.28,z+1.673,.764,1.05)
    window(x+side*1.27,2.975,z+1.678,.618,.745)
    beams(x+side*.51,2.41,z+1.62,x+side*.904,3.49,z+1.62,.085,timber)
box(x,1.013,z+1.62,.944,1.94,.138,timber)
for j in range(5):
    box(x-.366+.182*j,.965,z+1.73,.162,1.796,.105,'985033')
for y in [.35,1.58]:
    box(x,y,z+1.813,.9,.09,.078,deep)
gem(x+.21,.878,z+1.89,.101,.101,.073,gold)
for i in range(2):
    box(x,.063+i*.082,z+2.125-i*.22,1.405,.131,.384,ivory)
hip(x,3.52,z,4.91,1.702,4.01,'a63b29',.686)
for s in [-1,1]:
    hip(x+s*1.19,3.95,z+.954,1.02,.69,1.376,roof_blue,.46)
    window(x+s*1.19,3.9,z+1.5,.524,.532)
box(x+1.566,4.94,z-.415,.547,1.981,.53,sand)
box(x+1.566,5.87,z-.415,.699,.211,.675,coral)
canopy(x,2.328,z+1.934,3.65,1.048,coral)
# Hanging jewel on a carved bracket.
box(x+2.663,2.96,z+.86,1.26,.103,.11,timber)
beams(x+2,2.28,z+.86,x+2.6,2.96,z+.86,.051,bronze)
for s in [-1,1]:
    shaft(x+2.884+s*.147,2.51,z+.86,.024,.465,bronze,n=5)
gem(x+2.884,2.19,z+.86,.478,.591,.162,deep)
crest(x+2.884,2.19,z+1.05,.467)
for s in [-1,1]:
    pot(x+s*1.23,0,z+2.51,.297,'be5a35')
lantern(x,2.48,z+1.96,.61)

group('Oak')
def oak(x,z,h):
    # Twisted low branches and a broad, faceted amber crown.
    shaft(x,0,z,.094*h,.69*h,'5b3930',.043*h,8,tilt=(h*-.077,0))
    for j in range(9):
        a=j*2.399
        dx=h*.239*cos(a); dz=h*.22*sin(a)
        shaft(x-.059*h,h*(.32+.034*j),z,.038*h,h*(.22+.044*(j%3)),'764236',.017*h,7,tilt=(dx,dz))
        shaft(x,0,z,.051*h,.069*h,'5f402c',.012*h,6,tilt=(dx*.546,dz*.56))
    for i in range(33):
        a=i*2.399
        d=sqrt((i+1)/33)
        u=x+cos(a)*d*h*.337-.03*h
        v=z+sin(a)*d*h*.269
        y=h*(.938-.261*d*d+R(-.083,.075))
        clump(u,y,v,h*.201,h*.161,h*.193,pick(amber+['ea9817','ffb636','f69a29']))
        if i%2:clump(u+h*.081,y+h*.094,v+.248,h*.086,h*.079,h*.097,'ffd04a')
x=-.89;z=-3.52
for y,r,h,c in [(.01,1.51,.16,slate),(.164,1.37,.26,'aca690'),(.431,1.43,.101,cream),(.535,1.12,.016,'598243')]:
    shaft(x,y,z,r,h,c,n=14)
oak(x,z,5.34)
for i in range(25):
    a=i*2.399
    clump(x+1.076*cos(a),.677,z+1.05*sin(a),.268,.234,.319,pick(verdant))
    blossom(x+1.21*cos(a),.907,z+1.17*sin(a),.097,pick(['fff6a3','ec6e2c','f06348']))

group('Fountain')
x=-11.94;z=-.52
for y,r,h,c in [(0,1.515,.189,slate),(.19,1.394,.354,'c9baa3'),(.55,1.449,.134,ivory),(.69,1.318,.014,'37b4b4'),(.70,.537,.096,slate),(.78,.389,.537,ivory),(1.29,.448,.12,gold),(1.42,.932,.111,'e3ceb1'),(1.533,.807,.059,'4bc7ce'),(1.58,.231,.442,bronze)]:
    shaft(x,y,z,r,h,c,n=16)
shaft(x,1.022,z,.33,.399,slate,.846,12)
gem(x,2.37,z,.298,.528,.299,'4fe4ef')
for i in range(8):
    a=tau*i/8
    for k in range(6):
        def spot(u):
            r=.586+.616*u
            return x+cos(a)*r,1.58+.224*sin(u*pi)-.89*u*u,z+sin(a)*r
        beams(*spot(k/6),*spot((k+1)/6),.028+.03*k/5,'aaf1e8')
    wreath(x+cos(a)*1.191,.724,z+sin(a)*1.191,.184,.14,.013,'d8fff0',12)

group('Market')
x=9.85; z=4.35
box(x,.427,z,3.15,.833,1.35,'925533')
for j in range(9):
    box(x-1.407+j*.352,.467,z+.709,.318,.798,.053,col('bc7541',R(.81,1.11)))
for y in [.132,.886]:
    box(x,y,z,3.271,.128,1.56,timber)
for s in [-1,1]:
    shaft(x+s*1.349,0,z-.694,.083,2.81,timber)
box(x,2.655,z-.696,3.433,.138,.146,bronze)
canopy(x,2.73,z-.726,3.65,1.78,'14798c')
for j in range(4):
    u=x-1.17+.772*j
    box(u,.94,z,.722,.144,1.22,bronze)
    for i in range(13):
        a=i*2.399;d=sqrt(i/13)
        clump(u+cos(a)*.29*d,1.16-.089*d,z+sin(a)*.45*d,.121,.117,.111,pick([['ffb631','eb8f1b'],['d54f24','ee5235'],['87ab2f','b8c949'],['73509f','934789']][j]))
barrel(11.88,0,z,.941)
crates(7.517,0,z-.1,.87)
pot(7.611,.886,z-.13,.221,'c87a42')
lantern(8.461,1.37,z+1.11,.423)

group('Ramparts')
# Retaining walls, a grand staircase and crest frame the central square.
for s in [-1,1]:
    x=3.8+12.756*s
    box(x,2.069,-11.87,20.65,5.61,3.588,'c7c0ac')
    for y,h,d,c in [(1.09,.68,3.877,'9fa29a'),(1.47,.19,3.99,slate),(1.594,.108,4.108,ivory),(4.562,.356,4.152,slate),(4.86,.167,4.22,ivory),(5.01,.132,4.28,gold)]:
        box(x,y,-11.87,20.62,h,d,c)
    for j in range(15):
        box(x-9.78+j*1.398,5.32,-10.11,.756,.601,.85,ivory)
    for j in range(5):
        u=3.8+s*(3.53+j*4.56)
        box(u,2.638,-9.8,.723,4.732,.804,'998d7a')
        for y,w,h,c in [(.696,1.051,1.573,slate),(1.562,1.184,.186,ivory),(4.296,.993,.356,ivory),(4.665,1.092,.277,gold)]:
            box(u,y,-9.8,w,h,w,c)
        pennant(u,1.485,-9.236,1.163,2.55)
        box(u+2.22*s,2.756,-10.016,1.62,2.24,.229,slate)
        for a in [-.48,0,.48]:
            box(u+2.22*s+a,2.683,-9.848,.19,2.451,.125,sand)
    for j in range(6):
        tower(3.8+s*(4.84+j*3.74),2.934,R(-17.69,-13.16),R(1.235,1.984),R(3.878,7.119))
    tower(3.8+s*3.16,.72,-11.24,1.333,6.11)
    tower(3.8+s*1.9,1.216,-9.97,.626,4.451)
    pennant(3.8+s*2.973,2.46,-9.486,1.28,3.447)
    for k in range(3):
        box(3.8+s*(2.709+k*.327),.833,-9.196,.381,1.459,.694,sand)
    box(3.8+s*3.021,1.585,-9.126,1.202,.216,.869,ivory)
    lantern(3.8+s*3.017,1.712,-9.146,.852)
box(3.8,3.45,-11.9,5.566,4.537,1.77,'635b58')
box(3.8,2.9,-10.946,3.786,4.269,.332,'3d3040')
for i in range(18):
    box(3.8+(i-8.5)*.188,3.04,-10.718,.167,4.23,.118,col('634036',R(.73,1.13)))
for y in [1.38,2.182,3.183,4.207]:
    for s in [-1,1]:
        box(3.8+s*.835,y,-10.575,1.564,.131,.166,bronze)
        gem(3.8+s*.341,y,-10.465,.077,.113,.072,gold)
arch(3.8,3.326,-10.6,3.352,1.686,1.066,ivory)
box(3.8,5.64,-10.652,4.182,.273,1.58,slate)
hip(3.8,5.791,-10.71,4.873,2.144,2.537,blue,.542)
crest(3.8,4.793,-9.746,1.101)
for k in range(8):
    box(3.8,.061+.144*k,-7.389-.376*k,5.286,.194,.391,pick(['cbc6ad','d2c5a9','cec4ad']))
for s in [-1,1]:
    for j in range(8):
        x=3.8+s*(3.736+j*1.364)
        box(x,.36,-8.911,1.353,.721,1.664,slate)
        box(x,.731,-8.91,1.413,.17,1.8,ivory)
        for i in range(5):
            clump(x+R(-.788,.77),.993,-8.928+R(-.425,.445),.59,R(.39,.879),.562,pick(verdant))
            blossom(x+R(-.74,.73),1.39,-8.295,.096,pick(['ffeea0','ff9820','e53f28']))
    for j in range(6):
        leafy(3.8+s*(6.463+j*3.664),0,-9.433,R(3.58,5.6),pick(verdant+amber))

group('Harbor')
# Foreground parapets and off-stage silhouettes.
for s in [-1,1]:
    for i in range(13):
        x=s*R(16.271,25.9);z=R(-11,11)
        box(x,.761,z,3.195,2.537,2.724,'d5bf9f')
        hip(x,2.055,z,3.709,2.259,3.016,pick([blue,coral,roof_blue]),.4)
        pine(x-s*1.442,0,z+.832,R(2.403,6.243),pick(conifers))
    for z in range(-8,9):
        x=s*15.659
        box(x,.152,z,1.12,.694,.991,'91a098')
        box(x,.546,z,1.219,.131,1.032,cream)
        for k in range(3):
            clump(x+R(-.52,.463),.947,z+R(-.55,.58),.58,.81,.49,pick(verdant))
    for z in [-5.053,1.35,6.84]:
        shaft(s*14.853,0,z,.19,3.41,deep,.119,8)
        shaft(s*14.853,0,z,.397,.687,slate,.259,8)
        lantern(s*14.853,3.413,z,.942)
    oak(s*14.69,-6.88,5.6)
    for i in range(16):
        x=R(1.36,18.4)*s
        clump(x,.207,9.271,.813,.723,.872,pick(verdant))
        if i%3==0:
            leafy(x,-1.516,11.89,R(2.683,3.616),pick(verdant+amber))
    for z in [-6.71,6.436]:
        crates(13.574*s,0,z,1.064)
        barrel(12.476*s,0,z,.945)
        crates(13.645*s,1.079,z,.67)
    for i in range(45):
        x=R(.5,17.5)*s
        blossom(x,.794,R(8.737,9.398),.138,pick(['fde829','ffce17','f46231','d77a28']))
for x in [-11.373,-5.39,2.375,12.642]:
    for j in range(9):
        box(x+j*.288,-.034,10.926,.28,.268,3.746,pick(['8e5731','9d663b','b07b4d']))
    for u in [0,2.34]:
        for v in [9.324,12.44]:
            shaft(x+u,-.598,v,.115,1.122,timber,n=8)
            shaft(x+u,.297,v,.142,.134,bronze,n=8)
pennant(-13.948,0,3.7,1.07,2.514)
pennant(-13.948,0,5.813,1.07,2.514)
pennant(10.402,0,-3.33,1.195,3.403)
pot(11.03,0,-3.216,.443,'bd7041')
crates(11.824,0,-3.531,.952)
barrel(11.943,0,-2.516,.831)
barrel(12.97,0,-3.215,1.258)
pot(7.266,0,-4.291,.367,'bb5835')
group('Treasure')
# The closed coffer and open lid use different mesh groups. The origin is at
# the hinge of the lid for a real, reversible rotation in the exploration scene.
def marks():
    for s in [-1,1]:
        box(.57*s,.012,0,.105,.676,.86,gold)
        box(.77*s,.012,0,.069,.711,.877,bronze)
box(0,0,0,1.576,.662,.842,timber)
for j in range(3):
    box(0,-.234+.222*j,0,1.58,.184,.861,'974e23')
marks()
box(0,.321,0,1.681,.086,.926,gold)
box(0,-.316,0,1.681,.086,.926,bronze)
box(0,.398,0,1.402,.052,.729,'f6cd52')
for j in range(19):
    gem(R(-.602,.593),.423,R(-.239,.23),.114,R(.087,.2),.097,pick([goldhi,gold,'61dddf']))
group('Lid')
for j in range(8):
    a=j*pi/8;b=(j+1)*pi/8
    y=.4*cos(a); t=.4*cos(b)
    def p(x,angle,rad):return (x,.003+sin(angle)*rad,.442+cos(angle)*rad)
    face([p(-.814,a,.444),p(.814,a,.444),p(.814,b,.444),p(-.814,b,.444)],'bd6b2c')
    for side in [-1,1]:
        u=side*.813
        face([(u,.003,.442),p(u,a,.449),p(u,b,.449)],'85422a')
        for d in [.577,.794]:
            face([p(d*side-.053,a,.47),p(d*side+.053,a,.47),p(d*side+.053,b,.47),p(d*side-.053,b,.47)],gold)
box(0,.039,.892,1.692,.123,.094,gold)
box(0,-.072,.945,.315,.321,.096,goldhi)
gem(0,-.029,1.018,.093,.117,.048,ink)
