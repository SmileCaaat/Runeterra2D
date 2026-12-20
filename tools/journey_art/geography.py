"""Bake one continuous 3D continent and the navigation costs for the simulation.
Python 3, NumPy and SciPy. No third-party maps, imagery or downloaded data.
Run from the repository root, with a scratch directory as the only argument.
"""
import sys, math, json, hashlib
from pathlib import Path
import numpy as np
from scipy import ndimage as nd
from scipy.spatial import Delaunay
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import dijkstra
from scipy.interpolate import CubicSpline

dest = Path(sys.argv[1])
dest.mkdir(parents=True, exist_ok=True)
source = Path('data/adventure/marches.json').read_bytes()
data = json.loads(source.decode('utf-8'))
W,H = data['extent']
S=2
nx,nz = W*S+1,H*S+1
z,x = np.mgrid[-H/2:H/2:complex(nz), -W/2:W/2:complex(nx)]
rng = np.random.default_rng(772918)
def clamp(t):
    return np.clip(t,0.,1.)
def smooth(a,b,t):
    u=clamp((t-a)/(b-a))
    return u*u*(3-2*u)
def gauss(u,sigma):
    return nd.gaussian_filter(u,sigma*S)
def fbm(length,n=5,g=.5):
    out=np.zeros_like(x)
    for i in range(n):
        step=length/(2**i)
        low=rng.normal(0,.67,(max(2,math.ceil(H/step)), max(2,math.ceil(W/step))))
        out+=g**i*nd.zoom(low,np.array(x.shape)/low.shape,order=3)
    return out
def poly_in(poly,a,b):
    inside=np.zeros(x.shape,dtype=bool)
    for (u,v),(m,t) in zip(poly,poly[1:]+[poly[0]]):
        inside ^= ((v>b)!=(t>b)) & (a < (m-u)*(b-v)/((t-v)+1e-12)+u)
    return inside
def disk(u,v,r):
    return np.hypot(x-u,z-v)<r
def sample(layer,u,v):
    return nd.map_coordinates(layer,[np.asarray(v)*S+H,np.asarray(u)*S+W],order=1, mode='nearest')
def elev(u,v):
    return float(sample(y,[u],[v])[0])
def distance(mask):
    return nd.distance_transform_edt(~mask)/S
def field(u,v):
    return np.minimum(np.hypot(x-u,z-v),180)
large=fbm(48,6,.57)
roll=fbm(23,5,.53)
soil=fbm(9,5,.49)
grain=fbm(3,3,.6)
frost=fbm(14,6,.63)
warp_a,warp_b=fbm(23,5,.55),fbm(19,5,.56)
mainland=poly_in(data['coast'],x+warp_a*4,z+warp_b*4)
for outline in data["islands"]:
    mainland |= poly_in(outline, x+warp_a*3.6,z+warp_b*4)
for u,v,r in [(94,-94,5),(168,-125,6),(109,-15,7),(94,-23,3),(118,-122,4),(189,-23,7),(156,-5,4),(72,-11,4),(86,8,6),(107,13,3),(160,44,7),(177,16,4),(185,31,3),(116,76,6),(137,108,7),(113,119,6),(185,131,5),(-143,13,3),(-60,12,3),(-191,88,5)]:
    a,b = x-u+.55*warp_a, z-v+.71*warp_b
    mainland |= np.hypot(a+.37*b,b*.81)+soil*1.58+.72*grain < r
for u,v,r in [(-54,-75,6),(-107,-53,3.5),(-111,-93,4.6),(-38,62,4.2),(58,89,4.5),(157,-94,4.6)]:
    mainland &= np.hypot(x-u,z-v)+soil*1.4 > r
shore=gauss(distance(~mainland)-distance(mainland),.36)
mount=np.zeros_like(x)
for u,v,rx,rz,angle,h in data['mountains']:
    a,b=x-u+warp_a*2.3,z-v+warp_b*2.3
    dist=((a*np.cos(angle)+b*np.sin(angle))/rx)**2+((b*np.cos(angle)-a*np.sin(angle))/rz)**2
    mount=np.maximum(mount,h*np.exp(-dist*1.34))
# Sharpen positive ridges, leaving a smoother apron for the foothills.
ridged=clamp(1-np.abs(roll*.89+soil*.27+grain*.1))**1.75
high=mount*(.54+ridged*.73+soil*.16)+1.81+.72*large+.39*soil+.081*grain
high=np.maximum(.76,high)*smooth(-.77,3.8,shore)+clamp(shore*.37)*.39
high=np.where(shore<0,np.maximum(-4,shore*.98),high)
rivers=np.full_like(x,99.)
bridges=[]
for idx,(points,ford_list) in enumerate(zip(data['rivers'],data['crossings'])):
    xs,zs=np.array(points).T
    spline=CubicSpline(zs,xs,bc_type="natural")
    def river(t):
        return spline(t)+.97*np.sin(.234*t+idx*3.1)+.28*np.sin(.587*t)
    span=.704+.534*smooth(-42,91,z)+.21*soil
    d=np.abs(x-river(z))/np.hypot(1,spline(z,1))-span
    d=np.maximum(d,zs[0]-z)
    d=np.maximum(d,z-zs[-1])
    rivers=np.minimum(rivers,d)
    for v in ford_list:
        u=round(float(river(v)))
        bridges.append([u,v])
river_mask=smooth(-.16,1.47,rivers)
y=np.minimum(high,(.84+np.maximum(rivers,0)*.275)*(1-smooth(0,11,rivers))+high*smooth(0,11,rivers))
y=np.minimum(high,y*river_mask-.69*(1-river_mask))
y=gauss(y,.31)
# Three passes cut across major divides, keeping peaks impassable elsewhere.
for a,b in [((-97,-99),(-69,-87)),((-69,-87),(-61,-63)),((-152,90),(-111,96)),((59,102),(47,94)),((47,94),(50,75))]:
    d=np.subtract(b,a)
    t=clamp(((x-a[0])*d[0]+(z-a[1])*d[1])/np.dot(d,d))
    delta=np.hypot(x-a[0]-d[0]*t,z-a[1]-d[1]*t)
    cut=smooth(6.2,2.6,delta)*smooth(-.05,1.84,rivers)
    y=y*(1-cut)+np.minimum(y,3.23+np.sin(t*np.pi)*1.38+.18*roll)*cut
sites=data['sites']
towns={}
for name,title,kind,realm,u,v in sites:
    radius=3.26 if kind=='city' else (2.02 if kind=='fort' else 1.46)
    base=max(1.04,min(5.3,elev(u,v)))
    if (elev(u,v)<.62):
        print('Check settlement coast',name,u,v)
    f=smooth(radius+2.62,radius-.11,field(u,v))
    y=y*(1.-f)+base*f
    towns[name]=[u,base,v,kind,realm]
# Stone crossings. Only their actual deck is passable across a river.
bridge_floor=np.zeros_like(x)
approaches=[]
for u,v in bridges:
    l,r=u-2,u+2
    while l>u-6 and elev(l,v)<.73:l-=1
    while r<u+6 and elev(r,v)<.73:r+=1
    l-=.5;r+=.5
    y_l,y_r=elev(l,v),elev(r,v)
    t=clamp((x-l)/(r-l))
    deck=y_l*(1-t)+y_r*t+np.sin(t*np.pi)*.49
    on=(x>=l)&(x<=r)&(np.abs(z-v)<.71)
    bridge_floor=np.where(on,deck,bridge_floor)
    approaches.append([l,r,v,y_l,y_r])

def slope_of(a):
    t,u=np.gradient(a,1/S)
    return np.hypot(t,u)
slope=slope_of(y)
forest_noise=fbm(18,6,.67)+.15*large+.13*soil+.26*np.sin(x*.071+z*.039)
forest=clamp((forest_noise-.038)*1.87)*smooth(.2,1.52,y)*smooth(10.2,4.6,y)*smooth(1.04,.49,slope)
forest=np.maximum(forest,smooth(6.,1.2,field(-148,-42)))
slope_cost=gauss(slope,.49)
nav=(y>.14)&(y<10.35)&(slope_cost<.825)
nav |= bridge_floor>.12
nav_cost=np.where(nav,1+.24*forest+.61*clamp(slope_cost)+.021*y,0.)
nav_cost[bridge_floor>.12]=1.
# Keep islands visible but out of the expedition grid.
grid=nav_cost[::S,::S].copy()
gx,gz=W+1,H+1
def cell_id(u,v):
    return int(v+H//2)*gx+int(u+W//2)
start=cell_id(*data['start'])
components,_=nd.label(grid>0)
land_id=components.ravel()[start]
assert land_id>0
connected_ids = np.where(np.bincount(components.ravel())>500)[0]
grid[~np.isin(components,connected_ids)]=0
print("Playable landmasses:", np.bincount(components.ravel())[connected_ids[1:]])
def graph(g):
    ids=np.arange(g.size).reshape(g.shape)
    u,v,w=[],[],[]
    for dv,du in [(1,0),(0,1),(1,1),(1,-1)]:
        b=np.roll(g,(-dv,-du),(0,1))
        select=(g>0)&(b>0)
        if dv:select[-dv:]=False
        if du>0:select[:,-du:]=False
        if du<0:select[:,:-du]=False
        if du and dv:
            select&=(np.roll(g,-dv,0)>0)&(np.roll(g,-du,1)>0)
        u.append(ids[select]);v.append(np.roll(ids,(-dv,-du),(0,1))[select])
        w.append((g[select]+b[select])*.5*math.hypot(dv,du))
    return coo_matrix((np.concatenate(w),(np.concatenate(u),np.concatenate(v))),shape=(g.size,g.size)).tocsr()
site_ids=[cell_id(u,v) for _,_,_,_,u,v in sites]
for i,ident in enumerate(site_ids):
    if not grid.ravel()[ident]:
        pos = np.array(divmod(ident,gx))
        available = np.array(np.where((grid>0)&(y[::S,::S]<4.51)&(rivers[::S,::S]>4))).T
        nearby=available[np.argsort(((available-pos)**2).sum(axis=1))[:3]]
        print("Unreachable",sites[i],nearby[:,::-1]-[W/2,H/2])
print('Grid',np.count_nonzero(grid))
assert np.all(grid.ravel()[site_ids]>0)
points=np.array([s[-2:] for s in sites])
names=[site[0] for site in sites]
triangles=Delaunay(points).simplices
edges=set()
for t in triangles:
    for a,b in zip(t,list(t[1:])+[t[0]]):
        if np.linalg.norm(points[a]-points[b])<54:
            edges.add(tuple(sorted((int(a),int(b)))))
roads=set(tuple(sorted([names.index(a),names.index(b)])) for a,b in data['links'])
for a,b in edges:
    delta=points[a]-points[b]
    others=((points-points[a])*(points-points[b])).sum(axis=1)
    if np.min(others)>-.068*np.dot(delta,delta):roads.add((a,b))
lengths,pred=dijkstra(graph(grid),directed=False,indices=site_ids,return_predecessors=True)
road_axis=(bridge_floor>.12)
route_ink=np.zeros_like(y)
for a,b in sorted(roads):
    if not np.isfinite(lengths[a,site_ids[b]]) or lengths[a,site_ids[b]]>2.45*np.linalg.norm(points[a]-points[b]):
        continue
    u=site_ids[b]
    route=[]
    while u!=site_ids[a]:
        route.append(divmod(int(u),gx))
        v=pred[a,u]
        assert v>=0
        row,col=divmod(int(u),gx);r,c=divmod(int(v),gx)
        road_axis[row*S,col*S]=True
        road_axis[row+r,col+c]=True
        u=v
    route.append(divmod(int(u),gx))
    path=np.array(route,dtype=float)
    curve=nd.gaussian_filter1d(path,.95,axis=0,mode='nearest')
    curve[0],curve[-1]=path[0],path[-1]
    dense=np.linspace(curve[:-1],curve[1:],6).reshape(-1,2)*S
    for dz in range(-2,3):
        for dx in range(-2,3):
            pt=np.rint(dense).astype(int)+[dz,dx]
            np.maximum.at(route_ink,tuple(pt.T),np.exp(-.755*((pt-dense)**2).sum(axis=1)))
road_distance=distance(road_axis)
road=np.maximum(route_ink,(bridge_floor>.12)*.94)
road[bridge_floor>.12]=0.
ground_cost=grid*(1-.37*road_axis[::S,::S])
ground_cost[(bridge_floor[::S,::S]>.12)&(grid>0)]=.61
forest*=smooth(.674,2.01,road_distance)
townfield=np.zeros_like(x)
for name,title,kind,realm,u,v in sites:
    if kind in ['mine','wood']:continue
    d=field(u,v)
    r=3.6 if kind=='city' else 1.75
    townfield=np.maximum(townfield,smooth(r+6,r+3,d)*smooth(r-.6,r+.5,d))
    forest*=smooth(r+.15,r+2,d)

# Sea traffic uses explicit channels. Ground clicks offshore cannot turn a land
# party into a boat at an arbitrary cliff. The solver can board on these lanes.
channel=np.zeros_like(grid,dtype=bool)
sea_paths=[]
# A steep shore is solid, even for a costly detour. The graph and its
# diagonal-neighbour cells must use the same eligibility as the lane bake.
sea_eligible=(grid<=0)&(y[::S,::S]<.31)
sea_weight=np.where(sea_eligible,1+1.1*smooth(-4.,0.,shore[::S,::S]),np.where(grid>0,15.,0.))
ocean=graph(sea_weight)
for first,last in data["sea_routes"]:
    u,v=site_ids[names.index(first)],site_ids[names.index(last)]
    dist,pre=dijkstra(ocean,indices=u,directed=False,return_predecessors=True)
    path=[]
    while u!=v:
        row,c=divmod(int(v),gx)
        n,k=divmod(int(pre[v]),gx)
        assert n>=0
        for j,i in [(row,c),(row,k),(n,c)]:
            if sea_eligible[j,i]:
                channel[j,i]=True
        if channel[row,c]:path.append([c-W//2,row-H//2])
        v=pre[v]
    assert path, f"Missing sea route between {first} and {last}"
    sea_paths.append(path)
ground_cost[channel]=1.04
conn,cc=nd.label(ground_cost>0)
if np.any(conn.ravel()[site_ids]!=conn.ravel()[start]):
    print("Isolated after sea lanes:",[s[0] for i,s in enumerate(sites) if conn.ravel()[site_ids[i]]!=conn.ravel()[start]])
    raise ValueError("Disconnected navigation")
ground_cost[conn!=conn.ravel()[start]]=0
# The stone road ends at the wharf. Only explicit lane cells are water.
sailing = channel & (ground_cost>0)
assert np.array_equal(sailing,channel), "Isolated shipping cells"
# Clear the view from the south at the lens's minimum pitch of 38 degrees.
# Sculpt only the foreground ridge after committing the pass graph. The site
# heights, gameplay costs and navigable passages remain identical to old saves.
# At the town centre, the envelope slopes less steeply than the lowest camera.
clearance=np.full_like(y,np.inf)
for name,title,kind,r,u,v in sites:
    radius=3.1 if kind=='city' else 1.91 if kind in ('port','fort') else 1.43
    local=(z>=v)&(z<v+37.)&(np.abs(x-u)<radius+5.5)
    dz=z[local]-v
    dx=np.maximum(np.abs(x[local]-u)-radius,0.)
    room=towns[name][1]+.52*np.maximum(dz-radius*.8,0.)+dx**2*.66
    clearance[local]=np.minimum(clearance[local],room)
    # Offshore travel sees the same height grid as before.
    if abs(elev(u,v)-towns[name][1])>.074:
        raise ValueError('Anchor moved before silhouette pass: '+name)
trim=np.maximum(0.,y-clearance)
y-=np.maximum(gauss(trim,.44)*.94,trim)
slope=slope_of(y)
for name,title,kind,r,u,v in sites:
    if abs(elev(u,v)-towns[name][1])>.008:
        raise ValueError('Silhouette pass moved '+name)
print('Cleared sight lines at',int((trim>.01).sum()),'samples')
# The nearest settlement owns surrounding land. A warped metric gives the
# borders foothills and bends without inheriting the mesh triangulation.
best=np.full_like(y,1e8)
realm=np.zeros_like(x,dtype=np.uint8)
for key,title,kind,r,u,v in sites:
    d=np.hypot(x-u+warp_a*3.7,z-v+warp_b*3.74)
    d-=3.6 if kind=="city" else 0.
    realm=np.where(d<best,r,realm)
    best=np.minimum(best,d)
# An island belongs to a single realm. Extend that dye into its beach margin
# so the political frontier never visibly slices a small outlying rock.
islands,count=nd.label(mainland)
u0,v0=data['start']
main=islands[H+S*v0,W+S*u0]
for i in range(1,count+1):
    if i==main:continue
    patch = islands==i
    u,v=x[patch].mean(),z[patch].mean()
    r=np.bincount(realm[patch]).argmax()
    if u>92:r=7 if v<-9 else 8 if v<57 else 9
    realm[nd.binary_dilation(patch,iterations=4)] = r
edge=(nd.maximum_filter(realm,3)!=nd.minimum_filter(realm,3))
edge_dist=gauss(distance(edge),.31)
palette=np.array([[int(r[1][k:k+2],16) for k in (1,3,5)] for r in data['realms']])/255
tint=palette[realm]
# Colour fields for a continuous, high relief map. The shader adds small scale
# soil detail and directional light, and turns this relief into a political chart.
def c(h):return np.array([int(h[k:k+2],16) for k in (0,2,4)])/255.
def mix(a,b,t):return a+(b-a)*clamp(t)[...,None]
arid=smooth(19,53,z+large*5+soil*2)*smooth(23,-11,x+roll*8)*smooth(-143,-89,x)
jungle=smooth(22,50,z)*smooth(-9,42,x)*smooth(117,85,x)
snowline=11.8-10.5*smooth(70,102,-z+large*4)+frost*2.3
snow=smooth(snowline-2,snowline+1.25,y)*smooth(2.9,1.24,slope)
woods=smooth(.037,.96,forest)
mist=(realm==9)*1.
base=mix(c('8d9053'),c('5f844e'),.53+.534*large+.22*soil)
base=mix(base,c('aba16a'),.39+.33*roll+.25*soil)
base=mix(base,c('5e754d'),smooth(2.9,6.,y)*.55)
base=mix(base,c('b6aa78'),.21*clamp(soil+.53))
base=mix(base,c('558b53'),jungle)
base=mix(base,c('6d9470'),(realm==7)*.59)
base=mix(base,c('76837c'),.84*smooth(66,96,-z))
base=mix(base,mix(c('a66e43'),c('deb677'),.65+.35*roll),arid)
dune_wave = (x*.44+z*1.35+.5*soil+1.37*warp_a+.68*warp_b)
strata = np.sin(dune_wave)*.05 + np.sin(dune_wave*.51+.38*roll)*.044
sand = arid*smooth(.74,.25,slope)*smooth(1.3,3.7,rivers)
base=mix(base,base*(1.+strata[...,None]),sand)
base=mix(base,c('3a5856'),mist)
# Parcel seams around farmsteads. Coordinates are rotated to the contours.
a=x*.48+z*.29+.13*warp_a
b=z*.42-x*.27+.12*warp_b
farms=clamp(townfield*(1-forest)*smooth(.45,.14,slope)*smooth(.5,1.47,y))
field_color=np.array([c(k) for k in ['c1a058','b4985b','a2a358','819055','b98544','9f9148','c6ad70','899757']])
field_id=((np.floor(a)*317+np.floor(b)*289+np.floor(b*.5)*7)%8).astype(int)
farms*=smooth(.0,.144,np.minimum(np.abs(a-np.rint(a)),np.abs(b-np.rint(b))))
base=mix(base,field_color[field_id],farms*.85*(1-arid*.78))
base=mix(base,c('335031'),woods*(1.-arid*.94)*.75)
rock=smooth(.42,1.02,slope+.144*soil+smooth(4,12,y)*.36)
base=mix(base,mix(c('655c54'),c('aaa08b'),.49+.41*roll),rock)
base=mix(base,mix(c('d2be8e'),c('b09f7a'),.48+.46*roll),smooth(.75,.17,y))
base=mix(base,c('daf0f4'),snow)
base=mix(base,c('55736d'),smooth(.28,-.51,y))
base=mix(base,c('233c4d'),smooth(-.34,-3.,y))
ao=clamp(.2*(gauss(y,2.6)-y)+.42*(gauss(y,.87)-y))
pigment=base*(.991+soil[...,None]*.046+grain[...,None]*.048-ao[...,None]*.32)
grad_z,grad_x=np.gradient(y,1/S)
normals=np.stack((-grad_x,np.ones_like(y),-grad_z),axis=2)
normals/=np.linalg.norm(normals,axis=2,keepdims=True)
outputs = {}
def output(name,array,dtype="<f4"):
    path=dest/(name+".bin")
    np.asarray(array,dtype=dtype).tofile(path)
    outputs[name]=hashlib.sha256(path.read_bytes()).hexdigest()
def dump(name,obj):
    (dest/(name+'.json')).write_text(json.dumps(obj,ensure_ascii=False),encoding='utf-8')
output("vertices",np.stack((x,y,z),axis=2))
output("normals",normals)
output("colors",np.dstack([clamp(pigment),clamp(road)]))
output("uv",np.stack((tint[:,:,2],np.minimum(edge_dist,6)),axis=2))
output("uv2",tint[:,:,:2])
idx=np.arange(nx*nz).reshape(nz,nx)[:-1,:-1]
output("triangles",np.dstack([idx,idx+1,idx+nx,idx+1,idx+nx+1,idx+nx]),"<i4")
output("heights",np.maximum(y,bridge_floor))
output("cost",ground_cost)
output("sea",sailing,"u1")
output("realms",realm[::S,::S],"u1")
# Natural forest scatter. Each type becomes one instanced draw, never thousands
# of SceneTree nodes. Source includes elevations for ground locking.
forest*=1.-arid*.97
forest*=smooth(1,2.82,road_distance)
clearing=np.zeros_like(y,dtype=bool)
for key,title,kind,r,u,v in sites:
    radius=3.78 if kind=='city' else 2.64 if kind in ('port','fort') else 1.99
    # Keep the area in front of the model free of randomly scattered crowns.
    clearing |= ((x-u)/(radius+.32))**2+((z-v-.89)/(radius+1.05))**2 < 1.
    forest*=smooth(1.18,1.66,field(u,v))
for key in ['pine','oak','rock']:
    N=475000
    u=rng.uniform(-W/2,W/2,N);v=rng.uniform(-H/2,H/2,N)
    f=sample(forest,u,v)
    h=sample(y,u,v)
    alpine=clamp(.19+(-v+11)*.0063+h*.045)
    if key=='pine':
        choose=rng.uniform(0,1,N)<(f*.65+.029)*alpine
    if key=='oak':
        choose=rng.uniform(0,1,N)<(f*.93+.032)*(1.-alpine)
    if key=='rock':
        choose=(rng.uniform(0,1,N)<.048)&((sample(slope,u,v)>.51)|(h<.84))&(h>-.14)
    else:
        choose&=(h>.48)&(h<9.)&(sample(slope,u,v)<1.14)&(sample(road_distance,u,v)>1.19)
    choose &= (sample(road_distance,u,v)>.82) & ~sample(clearing,u,v)
    if key!='rock':
        choose &= rng.random(N)>sample(sand,u,v)*.95
    u,v,h=u[choose],v[choose],h[choose]
    size=rng.uniform(.45,1.18,u.size)
    if key=='oak':size*=.84
    if key=='rock':size*=.53
    yaw=rng.uniform(0,math.tau,u.size)
    k=rng.uniform(.76,1.13,u.size)
    if key=='pine':
        paint=mix(c('233e31'),c('446343'),rng.random(u.size))
    elif key=='oak':
        paint=mix(c('36542a'),c('70833a'),rng.random(u.size))
        paint=mix(paint,c('c78638'),clamp(.54+sample(roll,u,v))*(rng.random(u.size)<.34))
        paint=mix(paint,c('d4969c'),(u>100)&(v<-15)&(rng.random(u.size)<.46))
    else:
        paint=mix(c('655746'),c('a39684'),rng.random(u.size))
    paint=mix(paint,c('c5d6d1'),sample(snow,u,v)*.87)
    paint=mix(paint,c('244747'),(u>121)&(v>62))
    ax=np.cos(yaw)*size;az=np.sin(yaw)*size
    zero=u*0
    buf=np.column_stack((ax,zero,-az,u,zero,size*k,zero,h-.08,az,zero,ax,v,paint,np.ones_like(u)))
    output(key,buf)
    print(key,len(u))
# Publish the index last so that the packer rejects an interrupted or stale bake
# before replacing any existing terrain, route or foliage resource.
dump('sites',{'towns':towns,'bridges':approaches,'lanes':sea_paths,
              'source':hashlib.sha256(source).hexdigest(),'files':outputs})
print("Surface",x.shape, "traversable",np.count_nonzero(ground_cost),"water",np.count_nonzero(channel))
