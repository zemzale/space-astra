package astra

import "core:math"
import "core:math/linalg"

// Model the work face in the same frame used by the orbital bus. The
// cylinder generator extrudes along its local Y axis, toward the player.
fixture :: proc(f:Frame,p:UV,angle:f32){
    origin=work_point(f,p,0)
    ax=f.x*math.cos(angle)+f.y*math.sin(angle)
    ay=f.z
    az=f.y*math.cos(angle)-f.x*math.sin(angle)
    held=false
}

jaw_start :: proc(i:int)->f32{
    if service.job%2==1 {return 0}
    if i==FEED {return math.PI/3}
    detent:=service.detents[i]
    if service.retracting && i==service.rotated && service.hit {detent-=1}
    return detent%2==0 ? math.PI/3 : math.PI/6
}
bolt :: proc(f:Frame,p:UV,angle:f32,selected:bool,lift:f32){
    fixture(f,p,angle+math.PI/6)
    drum(.87+lift,.041,.067,black,n=16)
    drum(.929+lift,.055,.070,white,n=6)
    drum(.999+lift,.035,.003,steel,n=6)
    drum(1.002+lift,.017,.002,black,n=6)
    if selected {drum(1.004+lift,.01,.002,orange,n=12)}
}
paint_tick :: proc(f:Frame,p:UV,angle,radius,len,width,z:f32,c:V){
    fixture(f,p,angle)
    box({radius,z,0},{len,.009,width},c)
}
rotor :: proc(f:Frame,i:int){
    s:=&service
    p:=socket(true,i)
    active:=i==s.selected && !s.solved
    moving:=i==s.selected && (s.gripping || s.retracting)
    turn:f32=0
    if moving {
        turn= -s.angle
        if s.retracting && s.hit {turn+=math.PI*.5}
    }
    fixture(f,p,0)
    drum(.814,.131,.023,steel,n=32)
    drum(.835,.125,.014,active ? orange : black,n=32)
    drum(.846,.115,.032,V{.19,.25,.32},n=32)
    drum(.876,.071,.008,steel,n=24)
    color:=s.live[i] ? cyan : white
    for j in 0..<4 {
        if s.tiles[i]&(1<<uint(j))==0 {continue}
        a:=turn+math.PI*.5*f32(1-j)
        paint_tick(f,p,a,.096,.081,.043,.883,black)
        paint_tick(f,p,a,.096,.081,.027,.889,color)
    }
    light:=s.live[i] ? cyan : black
    fixture(f,p,0)
    drum(.887,.065,.012,light,n=24)
    drum(.898,.055,.012,black,n=20)
    a:=jaw_start(i)
    if moving {a-=s.angle}
    bolt(f,p,a,active,0)
}
clamp_socket :: proc(f:Frame,i:int){
    p:=socket(false,i)
    s:=&service
    released:=i<s.clamps
    active:=i==s.clamps
    moving:=i==s.selected && (s.gripping || s.retracting)
    turn:=moving ? s.angle : 0
    fixture(f,p,0)
    drum(.812,.201,.026,steel,n=40)
    drum(.835,.193,.025,black,n=40)
    drum(.858,.136,.021,V{.29,.34,.39},n=32)
    drum(.877,.103,.015,black,n=32)
    if released {
        drum(.891,.076,.01,cyan,n=24)
        drum(.899,.059,.013,black,n=24)
        if moving {bolt(f,p,turn,true,(1-s.reach)*.36)}
        return
    }
    if active {
        for j in 0..<23 {
            a:=math.PI*.5+.09*f32(j)
            paint_tick(f,p,a,.162,.03,.005,.864,steel)
        }
        for j in 0..<22 {
            a:=math.PI*.5+s.goal+(f32(j)/10.5-1)*s.window
            paint_tick(f,p,a,.16,.058,.006,.875,on_target(s^) ? cyan : orange)
        }
        paint_tick(f,p,math.PI*.5+turn,.105,.127,.013,.906,white)
        paint_tick(f,p,math.PI*.5+turn,.147,.053,.019,.914,on_target(s^) ? cyan : white)
    }
    fixture(f,p,0)
    drum(.892,.084,.013,active ? orange : steel,n=24)
    drum(.903,.066,.015,black,n=24)
    bolt(f,p,turn,active,turn*.012)
}

work_face :: proc(i:int){
    f:=mount(i)
    fixture(f,{},0)
    drum(.675,.721,.107,steel,n=48)
    drum(.779,.68,.039,V{.105,.154,.197},n=48)
    for k in 0..<16 {
        a:=f32(k)*TAU/16
        paint_tick(f,{},a,.644,.043,.015,.82,k%4==0 ? orange : steel)
    }
    if service.stage>0 {module_mesh(&service);return}
    if i%2==0 {
        for sign in ([2]f32{-1,1}){
            fixture(f,{},0)
            c:=sign<0 || service.solved ? cyan : white
            box({.458*sign,.883,0},{.114,.024,.032},c)
            drum(.817,.057,.085,steel,.525*sign,0,20)
            drum(.899,.046,.014,black,.525*sign,0,20)
            drum(.912,.03,.008,c,.525*sign,0,20)
            for a in ([2]f32{-.66,.66}) {
                paint_tick(f,{.46*sign+.012,0},a,-.015,.031,.009,.906,black)
            }
        }
        for j in 0..<9 {rotor(f,j)}
    } else {
        for j in 0..<3 {
            p:=socket(false,j)
            paint_tick(f,{},math.atan2(p.y,p.x),.285,.49,.079,.823,steel)
            clamp_socket(f,j)
        }
        fixture(f,{},0)
        drum(.816,.127,.044,black)
        drum(.857,.101,.01,orange)
        drum(.865,.085,.015,steel)
        for j in 0..<3 {
            box({f32(j-1)*.039,.882,0},{.023,.01,.077},j<service.clamps ? cyan : black)
        }
    }
}

// Mount the actual wrench and glove mesh in world space. Pivot the jaws
// around the spindle and tilt the handle away from neighboring fasteners.
work_wrench :: proc(s:^Service,override:V={}){
    f:=tool_frame(s)
    repair:=s.job%2==0
    k:=smooth(s.reach)
    i:=s.selected
    angle:=jaw_start(i)+s.jaw_offset+s.angle*(repair ? -1 : 1)
    lift:=!repair ? s.angle*.012 : 0
    target:=work_point(f,tool_point(s,i),BOLT_Z+lift)
    if override!=(V{}) {target=override}
    // Interpolate from the same camera-space pose as the idle wrench.
    wrench_rest()
    idle_y,idle_z:=world_dir(ay),world_dir(az)
    rest:=pos+world_dir(origin)+idle_y*.376
    pivot:=rest+(target-rest)*k+f.z*(.14*math.sin(k*math.PI))
    tilt:f32=.24
    vertical:=f.y*math.cos(angle)-f.x*math.sin(angle)
    y:=vertical*math.cos(tilt)-f.z*math.sin(tilt)
    z:= -f.z*math.cos(tilt)-vertical*math.sin(tilt)
    ay=linalg.normalize(idle_y+(y-idle_y)*k)
    ax=linalg.normalize(linalg.cross(ay,idle_z+(z-idle_z)*k))
    az=linalg.cross(ax,ay)
    held=false
    origin=pivot-ay*.376
    wrench_mesh(power)
    // A pressure sleeve joins the moving cuff to an elbow below the visor.
    wrist:=origin-ay*.285+ax*.059
    elbow:=pos+right*.54-up*.65+forward*.255
    origin=wrist
    ay=linalg.normalize(elbow-wrist)
    ax=linalg.normalize(linalg.cross(ay,forward))
    az=linalg.cross(ax,ay)
    length:=linalg.length(elbow-wrist)
    loft({{-.066,0,0,.088,.088},{0,0,0,.126,.126},
          {.12,0,0,.136,.136},{length,0,0,.145,.145}},V{.74,.79,.81},24,false,.Suit)
    for k in 0..<5 {
        h:=.055+f32(k)*.051
        r:=.135+.002*f32(k)
        loft({{h,0,0,r-.012,r-.012},{h+.01,0,0,r+.008,r+.008},
              {h+.035,0,0,r,r},{h+.046,0,0,r-.006,r-.006}},V{.65,.69,.78},24,false,.Suit)
    }
}

// A ceramic feed-through bolted to a rib, with a split amber fault ring.
// Sparks are in hull space, so the body and solar wings occlude them.
feed_coupler :: proc(i:int,servicing:bool){
    f:=feed_frame(i)
    s:=&service
    live:=servicing && s.coupled
    active:=servicing && s.selected==FEED
    moving:=active && (s.gripping || s.retracting)
    fixture(f,{},0)
    box({0,.787,0},{.35,.094,.44},steel)
    box({0,.836,0},{.311,.018,.405},black)
    for sign in ([2]f32{-1,1}) {
        for end in ([2]f32{-1,1}) {
            drum(.842,.019,.016,steel,sign*.134,end*.174,6)
        }
    }
    drum(.842,.149,.032,white,n=32)
    drum(.873,.127,.019,black,n=32)
    drum(.89,.082,.021,steel)
    pulse:=.5+.5*math.sin(t*9)
    lamp:=live ? cyan : V{1.25+pulse*2,.24+pulse*.41,.048}
    for j in 0..<32 {
        if j%8==0 {continue}
        paint_tick(f,{},f32(j)*TAU/32,.111,.022,.023,.898,lamp)
    }
    turn:f32=moving ? s.angle : (live ? math.PI*.5 : 0)
    paint_tick(f,{},math.PI*.5-turn,.083,.033,.016,.918,white)
    bolt(f,{},math.PI/3-turn,active,0)
    if live || moving {return}
    for j in 0..<15 {
        n:=f32(j)
        age:=t*1.35+n*.016-math.floor(t*1.35+n*.016)
        if age>.48 {continue}
        a:=n*2.4+math.floor(t*1.35+n*.016)*1.71
        fixture(f,{},a)
        r:=.127+age*(.28+.055*f32(j%7))
        box({r,.913+age*(.41+.13*f32(j%5)),0},{.056*(1-age),.006,.005},
            j%3==0 ? V{2.1,1.7,.98} : V{3.1,.69,.1})
    }
}
