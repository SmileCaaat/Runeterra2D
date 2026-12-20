"""Small regional landmarks drawn in the same painted mesh as the settlements.
Each town is a visual anchor. None of its decorative stairs or walls change the
baked travel grid. Lengths are local to each site's base radius.
"""


def windmill(x,y,z,s):
    shaft(x,y,z,.31*s,1.05*s,cream,.21*s,8)
    shaft(x,y+.95*s,z,.37*s,.43*s,'9f3929',.03*s,8)
    for i in range(4):
        a=i*.5*pi+.529
        def point(u,v):
            return x+s*(cos(a)*u-sin(a)*v),y+s*(.969+sin(a)*u+cos(a)*v),z+.34*s
        beams(*point(.021,0),*point(.852,0),.032*s,timber)
        face([point(.238,0),point(.858,0),point(.859,.197),point(.251,.082)],'fff1ba')
        face([point(.693,0),point(.738,0),point(.738,.175),point(.693,.162)],coral)
    gem(x,y+.968*s,z+.36*s,.11*s,.112*s,.11*s,gold)


def opening(x,y,z,r,paint,arc=pi,span=1.):
    for i in range(14):
        a,b=arc*i/14,arc*(i+1)/14
        beams(x+r*cos(a),y+span*r*sin(a),z,x+r*cos(b),y+span*r*sin(b),z,r*.156,paint)


def palm(x,y,z,s):
    shaft(x,y,z,.066*s,.87*s,'915831',.036*s,5,tilt=(.158*s,0.))
    for j in range(9):
        a=tau*j/9
        reach=R(.41,.639)*s
        def point(t,v,w):
            return x+s*.158+reach*t*cos(a)-v*s*sin(a),y+s*(.8+w),z+reach*t*sin(a)+v*s*cos(a)
        leaf=pick(['447f3c','31704c','739d3a','4d9145'])
        for side in [-1,1]:
            edge=point(.51,.145*side,.097)
            tip=point(1,0,.165 if j%2 else -.159)
            face([point(0,0,0),edge,point(.48,0,.223)],leaf)
            face([point(.48,0,.223),edge,tip],col(leaf,.87))


def market(x,y,z,s,c):
    for d in [-1,1]:
        box(x+s*.41*d,y+.258*s,z,s*.045,.616*s,s*.044,timber)
    box(x,y+.159*s,z+.14*s,.951*s,.276*s,.295*s,'77442c')
    for i in range(5):
        u=x+(i-2)*s*.194
        box(u,y+.562*s,z,s*.198,s*.089,s*.667,c if i%2==0 else cream)
        face([(u-.096*s,y+.561*s,z+.335*s),(u,y+.382*s,z+.336*s),(u+.096*s,y+.561*s,z+.335*s)],c if i%2==0 else cream)
        gem(u,y+.305*s,z+.104*s,.12*s,.135*s,.126*s,pick(amber))


def alpine(x,y,z,s):
    box(x,y+.237*s,z,.69*s,.47*s,.792*s,'7b4934')
    for side in [-1,1]:
        def key(k,t):
            return x+side*.479*k*s,y+(.987-.714*k)*s,z+.527*t*s
        face([key(1,1),key(1,-1),key(0,-1),key(0,1)],'437493')
        def snowy(k,t):
            a,b,c=key(k,t)
            return a,b+.034*s,c
        face([snowy(.81,1),snowy(.89,-1),snowy(0,-1),snowy(0,1)],'e6f7ff')
        beams(*key(1.,1.),*key(-.19,1.),.042*s,'965127')
        box(x+side*.291*s,y+.28*s,z+.4*s,.082*s,.57*s,.119*s,gold)
    face([(x-.35*s,y+.43*s,z+.397*s),(x+.35*s,y+.43*s,z+.397*s),(x,y+.99*s,z+.397*s)],'975635')
    box(x,y+.227*s,z+.41*s,.218*s,.454*s,.033*s,ink)
    gem(x,y+.536*s,z+.429*s,.091*s,.104*s,.06*s,'ffbe4c')


def ice(x,y,z,s):
    shaft(x,y-.061*s,z,.207*s,s,'77b6d7',.099*s,5,tilt=(.131*s,0.))
    shaft(x+.131*s,y+.927*s,z,.154*s,.386*s,'c3f1ff',0,5,tilt=(.067*s,0.))


def pavilion(x,y,z,s,layers,paint):
    # Corner lift and a low, concave eave replace the western conical roof.
    for level in range(layers):
        k=s*(1-.178*level)
        box(x,y+.17*k,z,.676*k,.392*k,.617*k,cream)
        box(x,y+.198*k,z+.317*k,.217*k,.351*k,.024*k,timber)
        for d in [-1,1]:
            box(x+d*.311*k,y+.217*k,z+.339*k,.057*k,.447*k,.062*k,'a23524')
            gem(x+d*.414*k,y+.31*k,z+.28*k,.061*k,.088*k,.061*k,'ea3b20')
        for side in range(4):
            def node(i,step):
                a=side*pi*.5
                u,w=i*.25,step/3
                half=(.591-.47*w)*k
                rise=.382+.254*w*w+(.02+.106*(u**4))*(1-w)
                return x+half*(cos(a)*u-sin(a)),y+k*rise,z+half*(cos(a)+sin(a)*u)
            for i in range(-4,4):
                for step in range(3):
                    face([node(i,step),node(i+1,step),node(i+1,step+1),node(i,step+1)],col(paint,R(.85,1.17)))
                beams(*node(i,0),*node(i+1,0),.014*k,gold)
        y+=.593*k
    shaft(x,y,z,.095*s,.274*s,goldhi,0,6)


def flowering(x,y,z,s,pink):
    beams(x,y,z,x-.112*s,y+.668*s,z,.079*s,'623b36')
    for i in range(5):
        t=tau*i/5.
        a=x+s*(.335*cos(t)-.086)
        b=z+s*.32*sin(t)
        h=y+s*R(.742,.949)
        beams(x-.111*s,y+.573*s,z,a,h,b,.045*s,'623b36')
        clump(a,h,b,.367*s,.221*s,.296*s,col(pink,R(.79,1.2)))
    clump(x-.1*s,y+1.054*s,z,.491*s,.27*s,.435*s,'ffccc2')


def mast(x,y,z,s,c):
    shaft(x,y,z,.042*s,1.463*s,timber,.023*s,6)
    for bottom,top,width in [(.39,.973,.454),(1.02,1.327,.29)]:
        beams(x-s*width,y+s*top,z,x+s*width,y+s*top,z,s*.026,timber)
        for i in range(4):
            def sail(j,d):
                t=j/4
                return x+d*s*width*(1-.142*t),y+s*(bottom+(top-bottom)*t),z+.196*s*sin(t*pi)
            face([sail(i,-1),sail(i,1),sail(i+1,1),sail(i+1,-1)],c if i!=1 else cream)
    flag(x,y+1.27*s,z,.347*s,coral)


def jade_pyramid(x,y,z,s):
    for i in range(5):
        w=(1.18-.172*i)*s
        yy=y+(.071+.151*i)*s
        box(x,yy,z,w,.158*s,w,'b59663')
        box(x,yy+.069*s,z,w*1.041,.042*s,w*1.041,'177360')
        box(x,yy,z+w*.5,.243*s,.16*s,.124*s,'e7bf68')
    for d in [-1,1]:
        box(x+.187*s*d,y+.918*s,z,.083*s,.42*s,.29*s,'21625b')
    box(x,y+1.137*s,z,.562*s,.102*s,.366*s,'d5b05d')
    gem(x,y+.957*s,z+.137*s,.124*s,.209*s,.073*s,'39e4ad')
    for i in range(4):
        palm(x+cos(i*1.7)*s*.69,y,z+sin(i*1.7)*s*.739,.654*s)


def village(name,x,y,z,k):
    s=1.09
    shaft(x,y-.195,z,1.174,.255,'7d6844',1.132,16)
    if k==0:
        if name=='wheat':
            for i in range(3):
                for j in range(5):
                    box(x-.77+j*.094,y+.097,z+.18+i*.19,.071,.156,.135,pick(['d0992b','f2c34f','bf742f']))
            hut(x+.517,y,z+.345,.717,k)
            hut(x+.832,y,z-.22,.42,k)
            hut(x-.805,y,z-.29,.47,k)
            windmill(x-.14,y,z-.219,1.32)
        else:
            for i in range(6):
                a=i*2.399
                hut(x+.82*cos(a),y,z+.726*sin(a),R(.48,.77),k)
            if name=='sentinel':
                shaft(x,y,z,.338,.419,ivory,n=10)
                disc(x,y+.42,z,.23,.23,'214557')
                for d in [-1,1]:
                    box(x+.254*d,y+.526,z,.061,1.016,.073,timber)
                roof(x,y+1.,z,.671,.302,.441,'225f91')
            elif name=='ferry':
                for a in range(3):
                    shaft(x+.28*cos(a*2),y,z+.25*sin(a*2),.22,.672,'deaa4a',.068,8)
                flag(x-.37,y+.312,z-.572,1.1,flags[k])
            else:
                pine(x,y,z,1.78,'19584a')
                pine(x+.343,y,z-.29,1.119,'468033')
        return
    if k==1:
        alpine(x,y,z-.18,1.45)
        alpine(x-.713,y,z+.35,.79)
        alpine(x+.738,y,z+.29,.72)
        for d in [-1,1]:
            pine(x+d*.732,y,z-.478,1.192,'285a67')
        if name=='deer':
            opening(x+.193,y+.364,z+.69,.412,'a5622b',tau)
            for i in range(4):
                dx,dy=.39*cos(i*pi/4),.39*sin(i*pi/4)
                beams(x+.193-dx,y+.364-dy,z+.694,x+.193+dx,y+.364+dy,z+.694,.038,'88421e')
        else:
            flag(x-.552,y+.264,z+.5,1.086,'64afd8')
        return
    if k==4:
        for i in range(6):
            a=i*2.39
            hut(x+.807*cos(a),y,z+.763*sin(a),R(.438,.71),k)
        shaft(x,y,z-.23,.412,.78,'e9ba71',.35)
        shaft(x,y+.78,z-.23,.431,.152,'248a8f',.342)
        shaft(x,y+.906,z-.23,.355,.24,'36aea1',.089)
        gem(x,y+1.21,z-.23,.057,.148,.057,gold)
        market(x-.12,y,z+.558,.82,'b33120')
        palm(x+.779,y,z+.18,1.47)
        if name=='hill':
            opening(x,y+.106,z+.725,.796,'ffdfa8',pi,1.629)
        elif name=='ash':
            box(x-.83,y+.518,z+.55,.4,1.05,.386,'b88343')
            box(x-.83,y+1.05,z+.55,.47,.14,.446,'e9c381')
        else:
            palm(x-.854,y,z-.54,1.21)
        return
    if k==5:
        for i in range(7):
            a=pi*i/6.
            clump(x+.865*cos(a),y+.419,z-.583*sin(a),.541,.58+.463*sin(a),.427,'84859c')
        for i in [-1,0,1]:
            u=x+.712*i
            box(u,y+.325,z+.07,.389,.611,.184,'212538')
            opening(u,y+.363,z+.171,.235,'c8b493')
        for i in range(5):
            box(x,y+.034+i*.073,z+1.-.17*i,.52,.12,.18,'cec0a6')
        return
    if k==6:
        for a in range(5):
            u,v=x+.766*cos(a*1.42),z+.684*sin(a*1.42)
            shaft(u,y,v,.274,.479,'9f693b',n=7)
            shaft(u,y+.454,v,.414,.438,pick(['3c9965','ddb051','b07835']),.044,7)
        palm(x-.39,y,z-.23,1.671)
        palm(x+.767,y,z+.1,1.134)
        if name=='fall':
            for side in [-1,1]:
                beams(x+.148*side,y+.027,z+1.236,x+.148*side,y+.429,z+.184,.032,'edd27b')
            for j in range(6):
                box(x,y+.073+j*.072,z+1.186-j*.199,.383,.054,.071,'9f6838')
        return
    if k==7:
        flowering(x-.38,y,z-.221,1.371,'e85883')
        for i in range(5):
            z0=z+sin(i*1.74)*.529
            box(x+.672*cos(i*1.74),y+.232,z0,.211,R(.25,.729),.213,slate)
        return
    for i in range(6):
        a=i*2.39
        hut(x+.748*cos(a),y,z+.718*sin(a),R(.44,.741),k)
    if k==2:
        spire(x,y,z,.364,1.182,k,False)
        flag(x,y+1.096,z,.898,'d42920')
        for d in [-1,1]:
            box(x+d*.419,y+.401,z+.522,.145,.807,.104,'b42c21')
    else:
        market(x,y,z+.17,.996,flags[k])
        flag(x-.104,y+.601,z-.19,1.064,flags[k])
        if name=='ford':
            for j in range(3):
                box(x+.2*(j%2)-.1,y+1.+j*.171,z-.122,.629,.121,.061,timber)


def sanctuary(name,x,y,z,k,s):
    if k==7:
        shaft(x,y-.182*s,z,1.068*s,.249*s,'927655',s,12)
        for i in range(3):
            box(x,y+i*.086*s,z+(.795-.149*i)*s,.652*s,.147*s,.219*s,'e0d1ae')
        if name=='pearl':
            for d in [-1,1]:
                pavilion(x+d*.634*s,y,z+.163*s,.481*s,2,'328079')
                flowering(x+d*.764*s,y,z-.381*s,.684*s,'e0748b')
        else:
            flowering(x-.796*s,y,z-.287*s,.835*s,'e06b91')
            flowering(x+.793*s,y,z+.022*s,.663*s,'f5a69d')
        pavilion(x,y+.116*s,z-.13*s,.89*s,3 if name in ('pearl','temple') else 2,'317382' if name!='soft' else '853226')
        if name=='soft':
            for j in [-1,1]:
                for i in range(4):
                    shaft(x+j*R(.572,.91),y,z+R(.2,.629),.031,R(.84,1.36),'519248',n=5)
        if name in ('reed','cove'):
            mast(x+.673*s,y,z+.31*s,.842*s,'e98553')
    elif k==1:
        for i in range(9):
            a=i*pi/8.
            shaft(x+.899*cos(a),y,z-.61*sin(a),.133,R(.56,1.09),'657082',.108,5)
        shaft(x,y,z,.31,1.73,'37495b',.238,6)
        gem(x,y+1.166,z+.274,.13,.252,.089,'61e6fb')
        for i in [-1,1]:
            ice(x+.469*i,y,z+.379,R(.63,.963))
    elif k==5:
        for i in range(4):
            box(x,y+.073+i*.117,z,2.048-.217*i,.153,1.756-.148*i,ivory)
        for i in [-1,1]:
            for j in [-1,1]:
                shaft(x+.513*i,y+.44,z+.274*j,.1,.976,'dfb566',.082,7)
        hip(x,y+1.412,z,1.449,.644,1.002,blue,.4)
        opening(x,y+1.493,z+.528,.379,goldhi,tau)
        gem(x,y+1.508,z+.532,.175,.274,.133,gold)


def docks(name,x,y,z,s):
    for i in range(8):
        box(x+s*(i-3.5)*.216,y+s*.033,z,.213*s,.133*s,1.31*s,pick(['80523e','a3633a','7d5538']))
    for i in range(7):
        a=i*pi/6
        hut(x+.691*s*cos(a),y+.058,z-.487*s*sin(a),s*R(.25,.51),8)
    if name=='rook':
        for d in [-1,1]:
            spire(x+.627*s*d,y,z+.39*s,.181*s,.877*s,8,False)
        for i in range(11):
            u=(i/5.-1.)
            high=y+(.293+.258*u*u)*s
            box(x+u*.599*s,high,z+.441*s,.119*s,.099*s,.374*s,timber)
            box(x+u*.599*s,high+.14*s,z+.622*s,.13*s,.057*s,.042*s,'cf9861')
    else:
        mast(x-.143*s,y,z-.157*s,1.008*s,'196b78')
        mast(x+.51*s,y,z+.032*s,.638*s,'aa3032')
        for j in [-1,1]:
            for d in [-1,1]:
                shaft(x+j*.782*s,y,z+d*.589*s,.066*s,.482*s,timber,n=6)
        for i in range(4):
            shaft(x+s*(.659-.39*i),y+.093*s,z+.492*s,.13*s,.246*s,'b97434',n=8)
        if name=='wreck':
            for j in range(4):
                opening(x,y+.259*s,z+j*.142*s,.296*s,cream,pi,1.663)


def old_ruin(name,x,y,z,s):
    for i in range(11):
        a=i*tau/11
        if abs(a-pi*.5)<.44:
            continue
        h=R(.22,.67)*s
        u=x+.816*s*cos(a)
        v=z+.768*s*sin(a)
        shaft(u,y,v,.158*s,h,'474653',.117*s,5,tilt=(.063*s,0))
        shaft(u+.063*s,y+h,v,.125*s,.043*s,'8abeb2',.113*s,5)
    for side in [-1,1]:
        u=x+side*.334*s
        h=(.97+.145*side)*s
        shaft(u,y,z-.103*s,.25*s,h,'343947',.185*s,5)
        shaft(u,y+h,z-.103*s,.21*s,.463*s,'385963',0,5)
    opening(x,y+.451*s,z,.393*s,'67b8a7',pi,1.257)
    gem(x,y+.553*s,z,.135*s,.315*s,.14*s,'67ffce')
    for i in range(5):
        box(x,y+.042*s*(5-i),z+(.1+i*.142)*s,.532*s,.09*s,.143*s,'677975')
    if name=='mist':
        mast(x+.437*s,y,z+.29*s,.763*s,'244553')
    if name=='veil':
        shaft(x,y,z-.441*s,.322*s,1.235*s,'263846',.145*s,6)
        gem(x,y+1.453*s,z-.441*s,.14*s,.249*s,.14*s,'45cfbe')


def promenade(name,x,y,z,s):
    # The river separates warm brass workshops and a deep-green industrial port.
    brass='e7a341'
    jade='42d594'
    if name=='gulls':
        for i,h in enumerate([.77,1.43,.94]):
            u=x+(i-1)*.472*s
            v=z+(.074 if i!=1 else -.195)*s
            shaft(u,y,v,.202*s,h*s,'405054',n=8)
            for level in [.202,.52,.847,.983]:
                shaft(u,y+level*h*s,v,.247*s,.063*s,brass if level==.983 else '588277',n=8)
            shaft(u,y+h*.578*s,v,.206*s,h*.12*s,jade,n=8)
            shaft(u,y+h*s,v,.184*s,.213*s,deep,.147*s,8)
            shaft(u,y+(h+.214)*s,v,.092*s,.018*s,jade,n=8)
        for side in [-1,1]:
            beams(x+side*.515*s,y+.102*s,z+.33*s,x+side*.515*s,y+.651*s,z+.33*s,.056*s,bronze)
            beams(x+side*.515*s,y+.651*s,z+.33*s,x,y+.847*s,z-.021*s,.055*s,brass)
        return
    for side in [-1,1]:
        u=x+side*.429*s
        high=1.08 if name=='salt' else .714
        shaft(u,y,z,.223*s,high*s,cream,n=8)
        for j in [.138,.558,.901]:
            shaft(u,y+s*j*high,z,.241*s,.065*s,brass,n=8)
        shaft(u,y+s*high,z,.231*s,.243*s,'247882',.061*s,8)
        gem(u,y+s*(high+.288),z,.062*s,.141*s,.066*s,goldhi)
    if name=='salt':
        box(x,y+.813*s,z,.85*s,.137*s,.243*s,brass)
        opening(x,y+.487*s,z,.344*s,bronze)
        return
    shaft(x,y,z-.18*s,.327*s,1.216*s,cream,n=8)
    shaft(x,y+1.018*s,z-.18*s,.372*s,.182*s,brass,n=8)
    shaft(x,y+1.183*s,z-.18*s,.342*s,.302*s,'1d7684',.086*s,8)
    shaft(x,y+1.474*s,z-.18*s,.077*s,.286*s,brass,0,7)
    box(x,y+.817*s,z+.146*s,.479*s,.51*s,.059*s,'264555')
    opening(x,y+.845*s,z+.19*s,.264*s,goldhi,tau)
    beams(x,y+.845*s,z+.203*s,x,y+1.044*s,z+.204*s,.025*s,goldhi)
    beams(x,y+.845*s,z+.203*s,x+.163*s,y+.77*s,z+.204*s,.027*s,cream)


def martial(name,x,y,z,s):
    for d in [-1,1,0]:
        high=s*(1.257 if d==0 else .898)
        u=x+.449*s*d
        v=z-(.153 if d==0 else .034)*s
        shaft(u,y,v,.386*s,high,'463c42',.307*s,4,pi/4)
        shaft(u,y+high*.71,v,.381*s,.061*s,'c54a31',n=4,angle=pi/4)
        shaft(u,y+high,v,.39*s,.183*s,'352d39',.348*s,4,pi/4)
        for j in [-1,1]:
            shaft(u+j*.182*s,y+high+.126*s,v,.102*s,.221*s,'342b30',0,4,tilt=(.063*j*s,0))
        box(u,y+high*.512,v+.265*s,.139*s,.645*s,.065*s,'b92527')
        gem(u,y+high*.538,v+.305*s,.057*s,.136*s,.046*s,'f7bd63')
    if name=='steel':
        mast(x+.636*s,y,z+.329*s,.756*s,'962f21')


def solar(name,x,y,z,s):
    for i in range(6):
        w=s*(1.17-i*.141)
        box(x,y+s*(i*.148+.12),z,w,.192*s,w,'d2af72')
    opening(x,y+1.21*s,z,.312*s,'eac054',tau)
    gem(x,y+s*1.21,z,s*.153,s*.152,s*.067,'f8d37b')
    for i in [-1,1]:
        palm(x+.659*i*s,y,z+.34*s,.746*s)
