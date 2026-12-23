package astra
import "core:math"
import "core:math/linalg"
V :: [3]f32
Vertex :: struct {p,c,normal_u,eye_v:[4]f32}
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
Material :: enum { Unlit=1, Alloy, Foil, Cell, Chrome, Polymer, Ceramic, Lens, Suit }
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
    for s in ([2]f32{-1,1}){
        box({s*1,0,0},{.85,.095,.095},steel)
        if scrap && s>0 {continue}
        for j in 0..<3 {
            // Released sections drift independently in draw_orbit_props.
            if servicing && scrap && j>=3-service.clamps {continue}
            x:=s*(1.84+1.23*f32(j))
            box({x,0,0},{1.19,1.55,.032},{.021,.067,.19},.Cell)
            for k in 0..<3 {
                box({x-s*.613,-.63+.63*f32(k),0},{.09,.135,.066},steel)
            }
            for edge in ([2]f32{-1,1}){
                box({x,.78*edge,0},{1.2,.022,.048},steel)
                box({x+.59*edge,0,0},{.022,1.56,.048},steel)
            }
        }
    }
    for s in ([2]f32{-1,1}){
        box({s*.83,0,0},{.21,.36,.33},black,.Polymer)
        box({s*.92,0,0},{.054,.39,.35},white,.Ceramic)
        box({s*1.08,0,0},{.19,.155,.16},gold,.Foil)
    }
    drum(.7,.117,.226,steel)
    drum(.85,.13,.048,black)
    drum(.86,.018,.69,steel)
    for k in 0..<3 {
        angle:=f32(k)*2.094395
        x,z:=math.cos(angle),math.sin(angle)
        loft({{1.119,.496*x,.496*z,.009,.009},{1.486,.047*x,.047*z,.009,.009}},steel,8)
    }
    drum(1.48,.074,.11,indicator)
    // Parabolic high gain antenna, feed and mast
    loft({{.85,0,0,0,0},{.95,0,0,.32,.32},{1.12,0,0,.54,.54},{1.145,0,0,.54,.54},{.983,0,0,.31,.31},{.88,0,0,0,0}},white)
    ay,az=-az,ay
    drum(-1.16,.43,.33,black)
    drum(-.92,.74,.15,white)
    loft({{-.77,0,0,.67,.67},{-.68,0,0,.8,.8},{.58,0,0,.8,.8},{.7,0,0,.68,.68}},gold,16,true)
    for k in 0..<5 {drum(-.68+f32(k)*.31,.81,.032,steel,0,0,16)}
    // Longitudinal stiffeners and the aft radiator.
    for j in 0..<8 {
        angle:=f32(j)*.785398
        drum(-.72,.016,1.38,steel,.8*math.cos(angle),.8*math.sin(angle),8)
    }
    // Insulated leads running along either side of the bus.
    for side in ([2]f32{-1,1}) {
        for j in 0..<3 {
            x:=side*(.682+f32(j)*.027)
            z:=.454-f32(j)*.028
            loft({{-.67,x*.948,z,.011,.011},{-.49,x,z,.012,.012},
                  {.17,x*1.05,z+.026,.012,.012},{.39,x,z,.012,.012},
                  {.62,x*.94,z,.011,.011}},j==1 ? white : black,8)
        }
    }
    drum(-1.22,.37,.09,steel)
    drum(-1.235,.31,.025,black)
    for k in 0..<9 {
        box({0,-1.24,.05*f32(k)-.2},{.44,.02,.014},steel)
    }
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
    // Double lip around the optical port, with inset mounting screws.
    drum(.65,.756,.064,steel,n=48)
    drum(.705,.741,.066,white,n=48)
    drum(.765,.606,.026,steel,n=48)
    drum(.787,.59,.043,black,n=48)
    drum(.83,.43,.12,steel,n=48)
    drum(.853,.442,.014,black,n=48)
    drum(.898,.435,.009,black,n=48)
    drum(.947,.386,.011,black,n=48)
    drum(.951,.36,.016,steel,n=48)
    drum(.963,.33,.052,black,n=48)
    drum(1.011,.287,.012,steel,n=48)
    drum(1.019,.266,.017,black,n=48)
    drum(1.031,.235,.014,{.036,.15,.37},n=48,finish=.Lens)
    drum(.8,.47,.05,white)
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
    for j in 0..<8 {
        angle:=f32(j)*.785398
        x,z:=.655*math.cos(angle),.655*math.sin(angle)
        drum(.77,.045,.04,steel,x,z,12)
        drum(.81,.021,.005,black,x,z,6)
    }
    if !scrap && !fixed && linalg.length(camera)<10 {feed_coupler(i,servicing)}
}
wrench_rest :: proc(){
    a:=.43+.023*math.sin(t*1.4)

    model(V{min(.51,aspect*.32),-.435+.008*math.cos(t*2),.91}+glove_lag(),a,.28+.08*math.sin(t*.8),true)
}
wrench :: proc(power:bool){
    wrench_rest()
    wrench_mesh(power)
}
wrench_mesh :: proc(power:bool){
    forged_wrench()
    loft({{.014,0,-.015,.022,.007},{.18,0,-.012,.02,.006},{.218,0,-.012,.016,.005},{.227,0,-.012,0,0}},black)
    if power {
        // Motor sleeve and illuminated charge strips sit below the jaws.
        loft({{.026,0,0,.033,.024},{.043,0,0,.048,.037},{.15,0,0,.047,.036},
              {.165,0,0,.04,.031},{.18,0,0,.031,.023}},steel,24,false,.Chrome)
        drum(.048,.049,.097,black)
        drum(.039,.049,.008,cyan)
        drum(.144,.049,.009,cyan)
        for side in ([2]f32{-1,1}) {
            for j in 0..<5 {
                box({0,.063+f32(j)*.016,side*.049},{.038,.007,.004},cyan)
            }
        }
    } else {
        for j in 0..<6 {box({0,.057+f32(j)*.011,-.022},{.024,.004,.001},steel)}
    }
    drum(-.19,.05,.22,black)
    drum(.002,.051,.022,power ? cyan : gold)
    for j in 0..<6 {drum(-.058+.009*f32(j),.051,.004,steel)}
    // Pressurized glove, articulated finger pads and cuff
    loft({{-.306,.061,0,.103,.101},{-.23,.06,0,.105,.093},{-.12,.06,0,.096,.088},{-.045,.069,0,.061,.061},{-.036,.072,0,0,0}},white,24,false,.Suit)
    drum(-.265,.129,.072,steel,.056)
    drum(-.253,.132,.026,gold,.056)
    for j in 0..<4 {
        y:=-.185+.041*f32(j)
        loft({{y,-.002,-.053,0,0},{y+.009,-.002,-.053,.066,.029},{y+.021,-.002,-.053,.074,.034},{y+.035,-.002,-.053,.065,.028},{y+.042,-.002,-.053,0,0}},white,24,false,.Suit)
    }
    loft({{-.154,.083,-.065,0,0},{-.11,.07,-.076,.034,.032},{-.043,.03,-.084,.033,.029},{-.025,.018,-.081,.026,.025},{-.016,.015,-.08,0,0}},steel)
}

// Cross sections of the forging. Each row is height, inner edge, outer
// edge and half-thickness. Two halves separate at the base of the jaws.
forged_wrench :: proc(){
    rows := [?][4]f32{
        {-.105,0,.039,.018},{.025,0,.034,.016},{.186,0,.030,.014},
        {.227,0,.031,.015},{.244,0,.035,.017},{.254,0,.043,.018},
        {.263,0,.057,.019},{.272,0,.073,.020},{.283,0,.086,.021},
        {.295,0,.096,.021},{.307,0,.102,.021},{.320,0,.106,.021},
        {.33,.030,.108,.021},{.339,.047,.109,.021},{.346,.050,.109,.021},
        {.38,.050,.104,.021},{.399,.050,.097,.021},{.417,.050,.085,.021},
        {.433,.050,.069,.021},{.436,.052,.064,.021},{.437,.055,.061,.019},
        {.4375,.057,.059,.002},
    }
    for side in ([2]f32{-1,1}){
        for j in 1..<len(rows){
            sections:[2][8]V
            for r in 0..<2 {
                row:=rows[j-1+r]
                y,lo,hi,z:=row.x,row.y,row.z,row.w
                bevel:=min(.006,(hi-lo)*.31)
                inner:=lo==0 ? 0 : bevel
                xs:=[8]f32{lo,lo,lo+inner,hi-bevel,hi,hi,hi-bevel,lo+inner}
                zs:=[8]f32{z-inner,-z+inner,-z,-z,-z+bevel,z-bevel,z,z}
                for k in 0..<8 {sections[r][k]={side*xs[k],y,zs[k]}}
            }
            for k in 0..<8 {
                if (k==0 || k==1 || k==7) && rows[j].y==0 {continue}
                m:=(k+1)%8
                a,b:=sections[0][k],sections[1][k]
                c,d:=sections[0][m],sections[1][m]
                dir:=c-a+d-b
                if linalg.length(dir)<.00001 {continue}
                normal:=linalg.normalize(linalg.cross(dir,b-a))*side
                for pt in ([6]V{a,b,c,c,b,d}){
                    n:=normal
                    if k==2 {
                        n=linalg.normalize(V{pt.x*1.25,clamp((pt.y-.297)*1.03,-.14,.16),-1})
                    }
                    uv:=UV{pt.x,pt.y}
                    if k==0 || k==4 {uv.x=pt.z+.19}
                    surface(origin+ax*pt.x+ay*pt.y+az*pt.z,ax*n.x+ay*n.y+az*n.z,
                        {.84,.85,.87},uv,.Chrome)
                }
            }
        }
    }
}
