"""Original expedition pieces. Local +Z is forward, +Y points up."""
group("Miniature")
def part(x,y,z,w,h,d,c):
    clump(x,y,z,w,h,d,c,.046)
def mount(x,z,s,coat,knight,accent):
    def p(a,b,c):return (x+a*s,b*s,z+c*s)
    def ell(a,b,c,u,v,w,color):part(*p(a,b,c),u*s,v*s,w*s,color)
    def bone(a,b,r,color):beams(*p(*a),*p(*b),s*r,color)
    ell(0,.784,0,.249,.284,.569,coat)
    ell(0,.772,-.337,.275,.296,.288,coat)
    bone((0,.782,.317),(0,1.245,.592),.142,coat)
    ell(0,1.217,.607,.151,.165,.214,coat)
    ell(0,1.12,.774,.111,.115,.168,col(coat,.592))
    for side in [-1,1]:
        # Fore/hind stockings, cannon bones and dark hooves.
        for k in [-1,1]:
            shift=side*k*.095
            hip=(side*.167,.789,.337*k)
            knee=(side*.185,.402,.335*k+.096*k+shift)
            hoof=(side*.187,.098,.361*k+shift)
            bone(hip,knee,.082,coat)
            bone(knee,hoof,.049,'43352e')
            ell(*hoof,.066,.086,.108,'241e1c')
        shaft(*p(side*.078,1.318,.553),.061*s,.168*s,coat,0,5)
        ell(side*.131,1.224,.658,.027,.023,.028,ink)
        bone((side*.113,1.185,.698),(side*.147,1.211,.118),.019,bronze)
    bone((0,.883,-.511),(0,.345,-.762),.077,'342220')
    bone((0,1.265,.43),(0,1.017,.213),.072,'32251e')
    if not knight:return
    box(*p(0,.899,-.04),.632*s,.202*s,.599*s,accent)
    for d in [-1,1]:
        bone((0,1.032,-.07),(d*.308,.83,.124),.084,slate)
        bone((d*.308,.834,.124),(d*.297,.543,.017),.062,deep)
        bone((d*.163,1.356,-.086),(d*.22,1.158,.25),.059,slate)
        ell(d*.168,1.34,-.1,.105,.105,.132,ivory)
    ell(0,1.24,-.096,.202,.288,.16,deep)
    shaft(*p(0,1.393,-.092),.142*s,.25*s,slate,.128*s,8)
    shaft(*p(0,1.562,-.092),.169*s,.143*s,ivory,.046*s,8)
    box(*p(0,1.531,.033),.187*s,.058*s,.041*s,ink)
    ell(0,1.205,-.268,.247,.312,.168,accent)
    face([p(-.192,1.391,-.267),p(.192,1.391,-.267),p(.335,.936,-.89),p(-.337,.943,-.84)],accent,silk=scene=='company')
    ell(0,1.748,-.103,.061,.079,.144,accent)
    if scene=="company":
        bone((.247,.773,.162),(.247,2.544,.162),.019,bronze)
        gem(*p(.247,2.544,.162),s*.052,s*.158,s*.052,gold)
        face([p(.247,2.471,.164),p(.245,2.117,.16),p(.163,2.058,-.761),p(.121,2.316,-.582),p(.113,2.502,-.937)],'e53b20',silk=True)
        face([p(.249,2.349,.164),p(.258,2.267,.161),p(.183,2.236,-.689)],goldhi)
    else:
        bone((.241,.737,.119),(.283,2.221,.646),.022,bronze)
        gem(*p(.285,2.269,.675),s*.049,s*.148,s*.062,ivory)
def wagon(x,y,z,company=False):
    for a in [-1,1]:
        for b in [-1,1]:
            for i in range(10):
                def pt(j):return x+a*.441,y+.296+.281*cos(j*tau/10),z+b*.462+.281*sin(j*tau/10)
                beams(*pt(i),*pt(i+1),.043,timber)
                beams(*pt(i),x+a*.441,y+.296,z+b*.462,.015,bronze)
    box(x,y+.574,z,.897,.448,1.372,'89522f')
    box(x,y+.381,z,.946,.147,1.445,timber)
    for i in range(9):
        def canopy(j,d):return x+.464*cos(pi*j/9),y+.754+.442*sin(pi*j/9),z+d
        face([canopy(i,-.693),canopy(i+1,-.693),canopy(i+1,.693),canopy(i,.693)],cream)
        if company:
            for band in [-.422,.422]:
                def trimmed(j,d):
                    u,v,w=canopy(j,d)
                    return x+(u-x)*1.021,v+.009,w
                face([trimmed(i,band-.112),trimmed(i+1,band-.112),trimmed(i+1,band+.112),trimmed(i,band+.112)],'139fa1',silk=True)
        for k in [-1,1]:
            beams(*canopy(i,k*.693),*canopy(i+1,k*.693),.033,bronze)
            face([canopy(i,k*.687),canopy(i+1,k*.687),(x,y+.754,z+k*.687)],'9e744e')
    for i in [-1,1]:beams(x+i*.273,y+.463,z+.7,x+i*.273,y+.664,z+1.643,.042,bronze)
    if company:
        box(x,y+.654,z-.818,.691,.526,.386,'8e4522')
        for dx in [-.177,.177]:
            box(x+dx,y+.658,z-.811,.064,.55,.404,gold)
        flag(x+.33,y+.892,z-.645,1.103,'ed3c16',silk=True)
        for side in [-1,1]:
            for mark in [-.232,.21]:
                box(x+side*.472,y+.653,z+mark,.193,.248,.317,'7a4024')
                box(x+side*.569,y+.695,z+mark,.041,.092,.071,gold)
        gem(x-.535,y+.816,z+.651,.127,.204,.127,'ffe863')

def camp():
    # Dyeable canvas, two entry flaps, ropes and a low signal fire.
    for side in [-1,1]:
        for j in range(6):
            t=j/6
            def roofpoint(w,r):
                return (side*(.076+w**1.47)*1.079,(1.-w)*1.471+.065,r)
            face([roofpoint(t,-.812),roofpoint(t,.785),roofpoint(t+1/6,.785),roofpoint(t+1/6,-.812)],col('12918d',1.1-t*.339),silk=True)
            beams(*roofpoint(t,.788),*roofpoint(t+1/6,.788),.034,goldhi)
        face([(side*.35,.063,.8),(0,1.55,.79),(side*1.161,.063,.8)],'076174')
        beams(0,1.51,.774,side*1.437,0,1.05,.015,bronze)
        beams(side*1.437,0,1.05,side*1.53,.273,1.08,.046,timber)
    face([(-1.07,0,.716),(0,1.41,.716),(1.07,0,.716)],ink)
    shaft(0,0,-.71,.046,2.165,timber,n=6)
    flag(0,1.71,-.71,1.16,'dc3e1f',silk=True)
    box(-1.205,.244,-.018,.489,.508,.549,'a55224')
    for j in range(8):
        a=tau*j/8
        part(.894+.399*sin(a),.082,1.318+.345*cos(a),.165,.131,.14,'786453')
        if j%2==0:
            gem(.894+.101*sin(a),.336,1.31+.142*cos(a),.201,.365,.215,'f77115')
    gem(.894,.483,1.315,.156,.426,.164,'ffdf69')
def vessel():
    for j in range(10):
        def loc(k,r,y):return (cos(tau*k/10)*r,y,sin(tau*k/10)*r*2.64)
        face([loc(j,.317,-.12),loc(j,.491,.431),loc(j+1,.491,.431),loc(j+1,.317,-.12)],'683d24')
        face([loc(j,.491,.428),loc(j+1,.491,.428),(0,.411,0)],bronze)
        beams(*loc(j,.491,.439),*loc(j+1,.491,.439),.048,gold)
    shaft(0,.39,0,.055,2.24,timber,n=7)
    for a,b,w in [(.669,1.735,.742),(1.792,2.411,.464)]:
        beams(-w-.094,b,0,w+.094,b,0,.041,timber)
        for j in range(6):
            def p(u,i):
                t=i/6
                return (u*w*(1-t*.2),a+(b-a)*t,.33*sin(t*pi))
            face([p(-1,j),p(1,j),p(1,j+1),p(-1,j+1)],cream if j!=1 else '943126',silk=j==1)
    flag(0,2.48,0,.548,coral,silk=True)
if scene=='company':
    mount(0,0,1.125,'9e532b',True,'138089')
elif scene=='supply':
    mount(0,.749,.947,'a8552e',False,'bd7b34')
    wagon(0,0,-.736,True)
elif scene=='camp':
    camp()
elif scene=='caravan':
    mount(0,.676,.855,'805431',False,'c98223')
    wagon(0,0,-.831)
elif scene=='riders':
    mount(-.427,-.23,.878,'4e302b',True,'8d2721')
    mount(.402,.22,.928,'a3957d',True,blue)
else:
    vessel()
