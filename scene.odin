package astra
import "geometry"
import "core:math"
import "core:math/linalg"
V :: [3]f32
Vertex :: geometry.Vertex
vertices:[510000]Vertex
count:int
right:=V{1,0,0}
up:=V{0,1,0}
forward:=V{0,0,1}
pos,vel:V
aspect,t:f32
keys:[128]bool

view :: proc(p:V)->V {
    return {linalg.dot(p,right),linalg.dot(p,up),linalg.dot(p,forward)}
}
emit :: proc(p:[4]f32,c:V,kind:f32=1){
    vertices[count]={p=p,c={c.x,c.y,c.z,kind}}
    count+=1
}
origin,ax,ay,az:V
held:bool
model :: proc(p:V,a,b:f32,hand:=false){
    held=hand
    origin=p
    ax={math.cos(a)*math.cos(b),math.sin(a),math.cos(a)*math.sin(b)}
    ay={-math.sin(a)*math.cos(b),math.cos(a),-math.sin(a)*math.sin(b)}
    az={-math.sin(b),0,math.cos(b)}
}
UV :: [2]f32
Material :: geometry.Material
world_dir :: proc(v:V)->V {
    return right*v.x+up*v.y+forward*v.z
}
surface :: proc(v,n,c:V,uv:UV,material:Material){
    p:=v
    normal,ray:=n,v-pos
    if held {
        normal=world_dir(n)
        ray=world_dir(v)
    } else {
        p=view(ray)
    }
    z:=p.z-.08
    if held {z=(p.z-.1)*.22}
    vertices[count]={
        {p.x*1.65/aspect,p.y*1.65,z,p.z},
        {c.x,c.y,c.z,f32(material)},
        {normal.x,normal.y,normal.z,uv.x},
        {ray.x,ray.y,ray.z,uv.y},
    }
    count+=1
}
box :: proc(p,size,c:V,material:Material=.Alloy){
    center:=origin+ax*p.x+ay*p.y+az*p.z
    axes:=[3]V{ax,ay,az}
    mat:=material
    if max(c.x,c.y,c.z)>1 {mat=.Unlit}
    for i in 0..<3 {
        j,k:=(i+1)%3,(i+2)%3
        for sign in ([2]f32{-1,1}){
            n:=axes[i]*sign
            for q in ([6]int{0,1,2,2,1,3}){
                uv:=UV{f32(q&1),f32(q>>1)}
                v:=center+n*size[i]*.5+axes[j]*size[j]*(uv.x-.5)+axes[k]*size[k]*(uv.y-.5)

                surface(v,n,c,uv,mat)
            }
        }
    }
}
white :: V{.91,.96,1}
cyan :: V{.25,1.12,.91}
orange :: V{1.15,.59,.22}
black :: V{.018,.034,.064}
gold :: V{.99,.53,.105}
steel :: V{.54,.63,.74}
// Mesh rings in local space. The last two values control the cross section.
Ring :: struct { y,x,z,rx,rz:f32 }
point :: proc(r:Ring,u,w:f32)->V {
    return origin+ax*(r.x+r.rx*u)+ay*r.y+az*(r.z+r.rz*w)
}
loft :: proc(rs:[]Ring,c:V,steps:int=24,flat:=false,finish:Material=.Alloy){
    mat:=finish
    if c==gold {mat=.Foil}
    if c==white {mat=held || finish==.Suit ? .Suit : .Ceramic}
    if c==black {mat=.Polymer}
    if max(c.x,c.y,c.z)>1 {mat=.Unlit}
    for j in 0..<steps {
        a:=f32(j)*6.2831853/f32(steps)
        b:=f32(j+1)*6.2831853/f32(steps)
        u,w:=math.cos(a),math.sin(a)
        u2,w2:=math.cos(b),math.sin(b)
        for i in 1..<len(rs){
            l,r:=rs[i-1],rs[i]
            p:=[4]V{point(l,u,w),point(l,u2,w2),point(r,u,w),point(r,u2,w2)}
            rx,rz:=l.rx+r.rx,l.rz+r.rz
            n0:=linalg.normalize(linalg.cross(p[2]-p[0],az*(u*rz)-ax*w*rx))
            n1:=linalg.normalize(linalg.cross(p[3]-p[1],az*u2*rz-ax*w2*rx))
            if flat {n0=linalg.normalize(n0+n1);n1=n0}
            for q in ([6]int{0,1,2,2,1,3}){
                local:=p[q]-origin
                uv:=UV{f32(j+q%2)/f32(steps),linalg.dot(local,ay)}
                if l.y==r.y {
                    uv=UV{linalg.dot(local,ax),linalg.dot(local,az)}
                }
                surface(p[q],q%2==0 ? n0 : n1,c,uv,mat)
            }
        }
    }
}
drum :: proc(y,r,h:f32,c:V,x:f32=0,z:f32=0,n:int=24,finish:Material=.Alloy){
    b:=min(h*.15,r*.1)
    loft({{y, x,z,0,0},{y,x,z,r-b,r-b},{y+b,x,z,r,r},{y+h-b,x,z,r,r},{y+h,x,z,r-b,r-b},{y+h,x,z,0,0}},c,n,false,finish)
}
satellite :: proc(p:V,i:int,scrap:bool,fixed:=false){
    // Cull the complete assembly only when its bounding sphere is off screen.
    camera:=view(p-pos)
    radius:f32=5.1
    halfWidth:=aspect/1.65
    if linalg.length(camera)>50 && (camera.z < -radius || abs(camera.x)>camera.z*halfWidth+radius*math.sqrt(1+halfWidth*halfWidth) ||
       abs(camera.y)>camera.z/1.65+radius*1.17) {return}
    a:=roll(i)
    model(p,a,.48+f32(i)*.78)
    servicing:=service.open && service.job==i
    indicator:=scrap ? orange : cyan
    if servicing && service.flash>0 {
        indicator=service.hit ? V{.3,1.3,.35} : V{1.3,.23,.09}
    }
    if fixed || (servicing && service.solved) {indicator=V{.3,1.3,.35}}
    center:=p-pos
    lighting.objects[i]={
        {center.x,center.y,center.z,scrap ? -1 : 1},
        {ax.x,ax.y,ax.z,0},{az.x,az.y,az.z,0},
    }
    place_here(.Bus)
    for side in ([2]f32{-1,1}) {
        if scrap && side>0 {continue}
        for j in 0..<3 {
            if servicing && scrap && j>=3-service.clamps {continue}
            // The hinge of each panel points toward the bus.
            place(.Array,p+ax*side*(1.84+1.23*f32(j)),ax*side,ay*side,az)
        }
    }
    drum(1.48,.074,.11,indicator)
    ay,az=-az,ay
    // Lift the optical cover off the front rim, then slide it along twin rails.
    opening:=hatch[i]
    if opening>0 {
        shift:=smooth((opening-.27)/.73)
        lift:=cover_lift(i)
        if servicing && service.coupled {work_face(i)}
        model(p,a,-mount_yaw(i))
        ay,az=-az,ay
        for sign in ([2]f32{-1,1}) {
            box({-.72,.7,.5*sign},{1.4,.046,.042},steel)
        }
        origin+=ay*lift-ax*(shift*1.52)
    }
    place_here(.Hatch)
    if linalg.length(camera)<18 {cover_marks(i)}
    for j in 0..<12 {
        angle:=f32(j)*.5235988
        x,z:=.525*math.cos(angle),.525*math.sin(angle)
        status:=steel
        if servicing && !scrap {
            index:=min(j,8)
            if j<9 && service.live[index] {status=cyan}
            if service.solved {status=indicator}
        }
        drum(.82,.025,.032,status,x,z,6)
    }
    drum(1.046,.029,.006,indicator)
    if !scrap && !fixed && linalg.length(camera)<10 {feed_coupler(i,servicing)}
}
// Both hands sink out of the way during core and cable work.
tucked:f32
wrench_rest :: proc(){
    a:=.43+.023*math.sin(t*1.4)

    model(V{min(.51,aspect*.32),-.435-.34*tucked+.008*math.cos(t*2),.91}+glove_lag(),a,.28+.08*math.sin(t*.8),true)
}
