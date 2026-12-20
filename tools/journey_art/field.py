"""Roadside diorama, executed by build.py. All geometry is in Godot metres.
The playable 64x28 plane stays free of obstacles. Tall objects go beyond
its rear fence. Edge plants are low enough for the focused actor to pass.
"""
random.seed(81427)
wood, bark, straw, canvas, trim = "83502e", "3c2926", "e1b064", "d46939", "207579"
foliage = ["336e46", "547e40", "619337", "2c7051", "899e42"]


def lantern(x, y, z, r):
    group("Caravan")
    shaft(x, y, z, .20*r, .07*r, bark)
    shaft(x, y+.44*r, z, .26*r, .17*r, bronze, .03*r)
    for j in range(4):
        a = j*pi/2
        shaft(x+.14*r*cos(a), y, z+.14*r*sin(a), .021*r, .46*r, bark, n=4)
    group("Lanterns", lamp)
    shaft(x, y+.05*r, z, .159*r, .39*r, "ffda73")
    gem(x, y+.66*r, z, .055*r, .09*r, .055*r, "fff1ae")
    group("Caravan")


def crate(x, z, s):
    box(x, s*.44, z, s, s*.88, s, wood)
    for d in [-1, 1]:
        box(x, s*(.44+d*.38), z, s*1.06, .09*s, s*1.06, straw)
        box(x+d*.39*s, s*.45, z, s*.086, .85*s, 1.04*s, bronze)
    beams(x-.36*s, .08*s, z+.52*s, x+.36*s, .79*s, z+.52*s, .05*s, straw)


def pavilion(x, z, s, dye):
    # Suspended cloth: bowed roof, sewn valance, turned-back entrance.
    for dx in [-1, 1]:
        for dz in [-1, 1]:
            shaft(x+1.8*dx*s, -.11, z+1.45*dz*s, .074*s, 2.5*s, bark)
            beams(x+1.8*dx*s, 2.12*s, z+1.45*dz*s, x+2.6*dx*s, .03, z+1.9*dz*s, .026*s, straw)
        face([(x+dx*u*s, y*s, z+t*s) for u,y,t in
              [(1.83,0,-1.56),(1.79,2.08,-1.48),(1.79,2.08,1.48),(1.93,0,1.53)]], col(dye,.63))
        face([(x+dx*u*s, y*s, z+1.47*s) for u,y in
              [(1.95,-.03),(1.8,2.04),(0,2.1),(.91,.14)]], dye, [.57,.87,.98,.72])
        beams(x+dx*.88*s, .10*s, z+1.51*s, x, 2.12*s, z+1.51*s, .047*s, goldhi)
        shaft(x, 3.15*s, z+1.52*dx*s, .05*s, .61*s, bark)
        gem(x, 3.88*s, z+1.52*dx*s, .14*s, .28*s, .13*s, gold)
        for row in range(8):
            paint = (dye if row%2 else ivory)
            def pt(k, u):
                return x+dx*u*2.06*s, (3.54-2.42*u+.95*u*u+.04*cos(k*2))*s, z+(k*.45-1.8)*s
            for a in [0, .25, .5, .75]:
                face([pt(row,a),pt(row+1,a),pt(row+1,a+.25),pt(row,a+.25)],paint)
            left, right = pt(row,1), pt(row+1,1)
            face([left,right,(left[0],1.79*s,left[2]+.21*s)],col(paint,.78))
    face([(x+u*s, y*s, z+1.69*s) for u,y in [(-2,2.05),(0,3.54),(2,2.05)]],col(dye,.8))
    crest(x,2.56*s,z+1.71*s,.66*s)
    box(x,1.02*s,z-1.46*s,3.7*s,2.2*s,.06,"39343d")
    lantern(x-1.92*s,1.27*s,z+1.54*s,s)
    crate(x+2.04*s,z+1.95*s,.77*s)
    crate(x+2.89*s,z+2.01*s,.54*s)


def cart(x, z):
    for j in range(5):
        box(x, .72, z-.61+j*.305, 3.34, .15, .302, col(wood,R(.82,1.12)))
    for d in [-1, 1]:
        for j in range(3):
            box(x, .89+.19*j, z+d*.735, 3.28, .16, .108, col(wood,R(.8,1.18)))
        for u in [-1,1]:
            box(x+1.17*u,1,z+d*.785,.156,.96,.148,straw)
            cx, cz = x+u*1.06, z+d*.887
            def rim(k):
                return cx+.59*cos(k*tau/12), .60+.59*sin(k*tau/12), cz
            for k in range(12):
                beams(*rim(k),*rim(k+1),.084,bark)
                if k%2==0:
                    beams(cx,.6,cz,*rim(k),.04,straw)
            beams(cx,.6,cz-.12,cx,.6,cz+.12,.16,bronze)
        beams(x-1.36,.68,z+d*.59,x-3.56,.11,z+d*.64,.075,wood)
    for j in range(9):
        clump(x+R(-1.2,1.2),R(1.21,1.57),z+R(-.43,.43),.57,.53,.41,pick([straw,trim,"c88756"]))


group("Banks")
# The terrain meets the same flat combat slab on all four sides.
box(0,-.62,0,149,.98,106,"5b7744")
for i in range(92):
    x,z = R(-54,57),R(-34,-18)
    clump(x,-.92,z,R(3.6,8.3),R(2.4,5.9),R(2.9,5.4),pick(["487e54","597d45","405057","557568"]))
for i in range(53):
    x,z = R(-67,75),R(-57,-38)
    shaft(x,-3,z,R(6,13),R(9,22),pick(["708ba0","6984a2","546882"]),R(.3,2),7,R(0,2),(R(-4,4),0))
group("Timber")
for i in range(150):
    x,z = R(-56,56),R(-41,-21)
    pine(x,R(0,2.5),z,R(4,14),pick(["295454","30605b","387160","27515b"]))
for x in [-40,-30,-26,-23,-18,-15,-12,-8,-6,-5,1,3,5,12,16,18,22,25,29,35,39,44,46]:
    leafy(x,0,R(-20,-17),R(4.0,8.5),pick(foliage))
for x in [-35,35]:
    for i in range(13):
        pine(x+R(-1.4,1.4),0,R(-22,14),R(4,10),pick(foliage))
group("Caravan")
for x,z,s,c in [(-22,-16,1.3,trim),(-1.2,-16.7,1.31,canvas),(4.6,-18,1.05,trim),(24,-17,1.4,trim)]:
    pavilion(x,z,s,c)
for x in [-13, 10, 32]:
    cart(x,-15.33)
for x in [-11,2,13,24]:
    z=-14.8
    shaft(x,-.15,z,.106,3.8,wood,.081)
    flag(x,2.09,z,1.7,pick([canvas,"c75539",trim]))
    beams(x-.74,2.31,z,x+.3,2.34,z,.06,bark)
    lantern(x-.59,1.65,z,1.25)
    for j in range(3):
        crate(x+.63+.85*j,-14.55,R(.54,.86))
for x in range(-33,32,3):
    if abs(x)<2 or -12<x<-5:
        continue
    shaft(x,0,-14.25,.097,1.11,wood,.077)
    for height in [.41,.82]:
        beams(x,height,-14.25,x+2.95,height+.04,-14.25,.077,wood)
for x in [-19,-6,2,11,17,28]:
    for j in range(14):
        def rope(k):
            return x+.635*k, 3.65-1.12*sin(pi*k/14), -15.36+.17*sin(k*.51)
        a,b=rope(j),rope(j+1)
        beams(*a,*b,.022,bark)
        if j%3==1:
            face([a,b,(a[0]+.35,a[1]-.54,a[2]+.14)],pick([gold,canvas,azure,"d6e5be"]))
    shaft(x,-.18,-15.36,.069,3.87,bark)
    shaft(x+8.89,-.18,-15.36,.069,3.87,bark)

group("Verge")
for i in range(300):
    x=R(-34,34)
    z=R(-14.6,-12.9)
    h=R(.28,1.22)
    clump(x,.02,z,h*.91,h,h*.92,pick(foliage+["68584b","465461"]))
for i in range(420):
    x,z=R(-32,32),R(-12.85,13.5)
    if abs(z)<5.1:
        continue
    r=R(.055,.26)
    clump(x,-.012,z,r*1.55,r*.68,r,pick(["8c8c79","80877c","526060","958b75"]))
group("Wildflowers")
for i in range(2850):
    x,z=R(-32,32),R(-14,14)
    if abs(z+1.18*sin(x*.36))<R(3.6,7.3):
        continue
    r=R(.075,.285)
    c=pick(foliage+["829b41","bbc853"])
    for j in range(5):
        dx=x+R(-r,r)
        dz=z+R(-r,r)
        a=R(0,tau)
        u,v=r*cos(a),r*sin(a)
        face([(dx+u*.19,-.013,dz+v*.19),(dx-u*.19,-.013,dz-v*.19),
              (dx+v*.33,r*R(.55,1.44),dz-u*.36)],c,[.46,.58,1.31])
    if random.random()<.18:
        blossom(x,.74*r,z,r*.63,pick(["ffce59","ebeae3","ef8951","93caff"]))
