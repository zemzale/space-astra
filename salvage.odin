package astra
import "core:fmt"
import "core:math"
import "core:math/linalg"

// Snap & Yeet. Each freed panel floats up beside the player. Catch it, aim
// at the collector drone and let go. Throws push the suit back.
Loose_State :: enum {None,Adrift,Carried,Thrown}
Loose :: struct {
    state:Loose_State,
    p,v,goal,x,y,axis:V,
    age:f32,
}
HOLD_RANGE :: 3.9
ADRIFT_SECONDS :: 20

next_clamp :: proc(s:^Service,seed:u32,assist:bool){
    rng:=seed~(u32(s.clamps+1)*7919)
    if rng==0 {rng=1}
    dice(&rng,2)
    s.base=.76+.13*f32(dice(&rng,6))
    s.goal=s.base
    s.window=(assist ? .28 : .20)-.012*f32(s.clamps+level())
    s.strain=0
    s.sway=0
}
on_target :: proc(s:Service)->bool {
    return abs(s.angle-s.goal)<=s.window
}
// The arc wanders while the spring is loaded. Returns true if it snaps.
strain_step :: proc(s:^Service,dt:f32)->bool {
    if s.angle<.08 {return false}
    d:=f32(level())
    s.sway+=dt*(1.5+.25*d)
    s.goal=s.base+(.05+.055*d)*math.sin(s.sway)
    s.pull=max(0,s.pull-dt*(.05+.05*d)*s.pull)
    rate:=(s.angle>s.goal+s.window ? f32(2.2) : 1)/(9-d*1.1)
    s.strain+=dt*rate*(power ? .7 : 1)
    return s.strain>=1
}

drone_place :: proc(s:^Service,i:int){
    f:=mount(i)
    s.drone=f.p-f.x*9+f.z*5.5
    s.drone_axis=f.y
    s.last_roll=roll(i)
}
drone_pos :: proc(s:^Service)->V {
    d:=f32(level())
    return s.drone+s.drone_axis*((.7+.55*d)*math.sin(s.clock*(.55+.08*d)))
}
net_radius :: proc()->f32 {return 1.35-.1*f32(level())}

free_panel :: proc(s:^Service){
    f:=mount(s.job)
    // Rise clear of the wing and settle within arm's reach.
    s.loose[s.clamps]={
        state=.Adrift,p=f.p-f.x*(4.3-1.23*f32(s.clamps)),x=-f.x,y=-f.y,
        axis=linalg.normalize(f.x*.6+f.y+f.z*.3),goal=pos-f.x*2.1+f.z*.7,
    }
}
// Pausing clears every key. Let go gently instead of throwing.
set_down :: proc(s:^Service){
    if !s.carrying {return}
    part:=&s.loose[s.carry]
    part.state=.Adrift
    part.goal=part.p+forward*.6
    part.axis=up
    s.carrying=false
}
grab_hint :: proc()->string {return fmt.tprintf("HOLD LMB OR %s TO GRAB THE PANEL",key_name('R'))}
loose_count :: proc(s:^Service)->(n:int){
    for part in s.loose {if part.state!=.None {n+=1}}
    return
}
aim_panel :: proc(s:^Service)->int {
    best:= -1
    near:f32=HOLD_RANGE
    for part,i in s.loose {
        if part.state!=.Adrift {continue}
        d:=part.p-pos
        r:=linalg.length(d)
        if r<near && linalg.dot(d,forward)>0 && linalg.length(linalg.cross(d,forward))<.8 {best=i;near=r}
    }
    return best
}
drop_panels :: proc(s:^Service){
    for &part in s.loose {
        if part.state!=.None {eject(part.p,part.v+V{.1,.2,.1},3)}
        part={}
    }
}

// Returns true while a panel occupies both hands.
salvage_step :: proc(s:^Service,dt:f32)->bool {
    s.net_flash=max(0,s.net_flash-dt)
    // The suit rides along with the tumbling wreck, so the drone and the
    // loose panels turn with it too.
    f:=mount(s.job)
    a:=s.last_roll-roll(s.job)
    drone_place(s,s.job)
    for &part in s.loose {
        if part.state==.None {continue}
        part.p=f.p+rotate_axis(part.p-f.p,f.z,a)
        if part.state!=.Thrown {part.goal=f.p+rotate_axis(part.goal-f.p,f.z,a)}
        else {part.goal=rotate_axis(part.goal,f.z,a)}
        part.v=rotate_axis(part.v,f.z,a)
        part.x=rotate_axis(part.x,f.z,a)
        part.y=rotate_axis(part.y,f.z,a)
        part.axis=rotate_axis(part.axis,f.z,a)
    }
    if !s.carrying && !s.gripping && !s.retracting && s.stage==0 && grip_pressed() && aim_socket(s)<0 {
        if i:=aim_panel(s); i>=0 {
            s.carrying=true
            s.carry=i
            s.throw=0
            s.loose[i].state=.Carried
            play_cue(.Contact)
        }
    }
    for &part in s.loose {
        part.age+=dt
        switch part.state {
        case .None:
        case .Adrift:
            before:=part.p
            part.p+=(part.goal-part.p)*(1-math.exp(-dt*1.2))
            if dt>0 {part.v=(part.p-before)/dt}
            part.x=rotate_axis(part.x,part.axis,dt*.5)
            part.y=rotate_axis(part.y,part.axis,dt*.5)
            if part.age>ADRIFT_SECONDS {eject(part.p,part.axis*.6,3);part={}}
        case .Carried:
            part.age=0
            // Carry it flat and low, so the player sees over the top.
            target:=pos+forward*1.45-up*.74
            part.p+=(target-part.p)*(1-math.exp(-dt*11))
            part.x=right
            part.y=forward
            s.throw=min(1,s.throw+dt*1.5)
            if !keys[MOUSE] && !keys['R'] {
                part.state=.Thrown
                part.axis=up
                // Leave from the eye line so the reticle is honest.
                part.goal=pos-part.p
                part.v=forward*(4+6*s.throw)+vel
                if !boots && !matching {vel-=forward*(.12+.3*s.throw)}
                s.carrying=false
                play_cue(.Contact)
            }
        case .Thrown:
            // Blend out the low release height, then coast in a straight line.
            settle_in:=part.goal*(1-math.exp(-dt*5))
            part.goal-=settle_in
            part.p+=part.v*dt+settle_in
            part.x=rotate_axis(part.x,part.axis,dt*7)
            part.y=rotate_axis(part.y,part.axis,dt*7)
            d:=drone_pos(s)-part.p
            r:=linalg.length(d)
            // The drone reaches for anything that gets close.
            if r<2.6 && r>.01 {part.v+=d/r*dt*(18-2.5*f32(level()))}
            if r<net_radius() {
                s.caught+=1
                s.net_flash=1.1
                part={}
                play_cue(.Link)
            } else if part.age>5 || (part.age>.6 && linalg.dot(d,part.v)<0 && r>4) {
                eject(part.p,part.v,3)
                part={}
                play_cue(.Back)
            }
        }
    }
    return s.carrying
}

draw_salvage :: proc(s:^Service){
    for part in s.loose {
        if part.state!=.None {place(.Array,part.p,part.x,part.y,linalg.cross(part.x,part.y))}
    }
    // Face the net toward the wreck.
    p:=drone_pos(s)
    n:=linalg.normalize(jobs[s.job]-p)
    x:=linalg.normalize(linalg.cross(s.drone_axis,n))
    y:=linalg.cross(n,x)
    glow:=s.net_flash>0 ? V{.3,1.6,.4} : cyan
    r:=net_radius()
    aim:=proc(p,x,y:V,a,r:f32)->V {return p+(x*math.cos(a)+y*math.sin(a))*r}
    for i in 0..<20 {
        a,b:=TAU*f32(i)/20,TAU*f32(i+1)/20
        rod(aim(p,x,y,a,r),aim(p,x,y,b,r),.05,i%5==0 ? orange : glow)
    }
    body:=p-n*1.1
    for i in 0..<8 {
        a:=TAU*f32(i)/8
        rod(aim(p,x,y,a,r),aim(p-n*.6,x,y,a+.39,r*.5),.014,steel)
        rod(aim(p-n*.6,x,y,a+.39,r*.5),aim(p,x,y,a+TAU/8,r),.014,steel)
        rod(aim(p-n*.6,x,y,a+.39,r*.5),body,.014,steel)
    }
    origin,ax,ay,az=body-n*.2,x,y,n
    box({},{.62,.42,.42},white,.Ceramic)
    box({0,.22,0},{.36,.03,.3},gold,.Foil)
    for side in ([2]f32{-1,1}) {
        box({side*.5,0,0},{.36,.05,.3},black)
        box({side*.7,0,0},{.05,.1,.1},math.sin(t*6)*side>0 ? orange : steel)
    }
}

salvage_hud :: proc(s:^Service){
    cx:=360*aspect
    for i in 0..<3 {rect(41+f32(i)*24,88,19,5,i<s.caught ? cyan : V{.14,.22,.29})}
    label(119,85,"NETTED",MUTED,1.5)
    flying:=false
    for part in s.loose {
        if part.state==.Adrift {marker(part.p,"PANEL",orange)}
        if part.state==.Thrown {flying=true}
    }
    if s.carrying || flying || s.net_flash>0 {marker(drone_pos(s),s.net_flash>0 ? "CAUGHT" : "",cyan)}
    if s.carrying {
        arc({cx,360},3,3,0,TAU,white,12)
        arc({cx,360},24,5,-math.PI*.5,TAU*s.throw,s.throw>=1 ? cyan : orange)
        centered(625,"AIM AT THE NET",orange)
        centered(667,s.throw>=1 ? "RELEASE TO THROW" : "WINDING UP",s.throw>=1 ? cyan : white)
    }
}
