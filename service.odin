package astra

import "core:math"
import "core:math/linalg"

// Capture taps even if a key is released between two rendered frames.
taps: [128]bool
input_key :: proc(k:i32,down:bool){
    if k<0 || k>=128 {return}
    if down && !keys[k] {taps[k]=true}
    keys[k]=down
}
MOUSE :: 1
TAU :: 2*math.PI
PITCH :: .268
BOLT_Z :: .965
Service :: struct {
    open, solved, gripping, coupled, hit, retracting:bool,
    job, selected, rotated, turns, par, clamps, misses:int,
    flash, finish, reach, angle, goal, window, drag, pull:f32,
    stage:int,
    progress:f32,
    tiles:[9]int,
    live:[9]bool,
    detents:[9]int,
    jaw_offset:f32,
}
service:Service
hatch:[6]f32

grip_pressed :: proc()->bool {
    return taps[MOUSE] || taps['R']
}

move_pointer :: proc(x,y:f32) {
    s:=&service
    if s.retracting && (keys[MOUSE] || keys['R']) {return}
    // Reserve motion for the ratchet only while the jaws are on a bolt.
    if s.open && (s.gripping || (s.selected>=0 && grip_pressed() && !s.retracting)) {
        s.drag+=x
    } else {look(x,y)}
}

// Four connector bits run clockwise from north. Every board starts from
// a verified route, so the shuffle cannot strand the player.
NORTH :: 1
EAST :: 2
SOUTH :: 4
WEST :: 8
turn_tile :: proc(mask:int)->int {return ((mask<<1)&15)|(mask>>3)}
port :: proc(delta:int)->int {
    switch delta {
    case -3:return NORTH
    case 1:return EAST
    case 3:return SOUTH
    case -1:return WEST
    }
    return 0
}

energize :: proc(s:^Service)->bool {
    s.live={}
    s.live[3]=s.tiles[3]&WEST!=0
    for _ in 0..<9 {
        changed:=false
        for mask,i in s.tiles {
            if !s.live[i] {continue}
            for step in ([4]int{-3,1,3,-1}) {
                j:=i+step
                if j<0 || j>=9 || s.live[j] {continue}
                if abs(step)==1 && i/3!=j/3 {continue}
                if mask&port(step)!=0 && s.tiles[j]&port(-step)!=0 {
                    s.live[j]=true
                    changed=true
                }
            }
        }
        if !changed {break}
    }
    return s.live[5] && s.tiles[5]&EAST!=0
}

wiring :: proc(s:^Service,seed:int,assist:bool){
    paths:=[6][7]int{
        {3,4,1,2,5,-1,-1},{3,6,7,4,5,-1,-1},
        {3,0,1,4,7,8,5},{3,4,7,8,5,-1,-1},
        {3,0,1,2,5,-1,-1},{3,6,7,4,1,2,5},
    }
    path:=paths[seed%len(paths)]
    size:=path[5]<0 ? 5 : 7
    s.tiles={6,10,9,3,5,12,3,10,9}
    for &mask,i in s.tiles {
        for _ in 0..<(seed*(i+3))%4 {mask=turn_tile(mask)}
    }
    for k in 0..<size {
        i:=path[k]
        a:=k==0 ? WEST : port(path[k-1]-i)
        b:=k==size-1 ? EAST : port(path[k+1]-i)
        correct:=a|b
        steps:=0
        if k>0 && k<size-1 {
            straight:=correct==10 || correct==5
            steps=straight ? 1 : 1+((seed+k*2)%3)
            if seed==0 {steps=k==2 ? 2 : 1}
            if assist && k==2 {s.par+=steps;steps=0}
        }
        s.tiles[i]=correct
        for _ in 0..<(4-steps)%4 {s.tiles[i]=turn_tile(s.tiles[i])}
        s.par+=steps
    }
    s.par+=2
    energize(s)
}

// The pointer engraved on the clamp turns with the spindle. Stop within
// the luminous arc and let go to unload the spring.
next_clamp :: proc(s:^Service,seed:int,assist:bool){
    s.goal=.76+.13*f32((seed*5+s.clamps*3)%6)
    s.window=(assist ? .28 : .18)-.015*f32(s.clamps)
}
on_target :: proc(s:Service)->bool {
    return abs(s.angle-s.goal)<=s.window
}
start_service :: proc(i:int){
    service={open=true,job=i,selected=-1,rotated=-1,coupled=i%2==1}
    if dispatch==1 && i==5 && !recorder {service.stage=6}
    if i==2 || i==4 {service.stage=1}
    notice=0
    if i%2==0 {wiring(&service,sector*3+i/2,power)}
    else {next_clamp(&service,i+sector*6,power)}
    play_cue(.Connect)
}
bonus :: proc(s:Service)->bool {
    return s.job%2==0 ? s.turns<=s.par : s.misses==0
}
finish_service :: proc(){
    i:=service.job
    payout:=bonus(service) ? 2 : 1
    credits+=payout
    completed+=1
    done[i]=true
    release[i]=t
    burst=jobs[i]
    notice=1.6
    message=i%2==0 ? "LINK RESTORED  +1 CR" : "DEBRIS RECOVERED  +1 CR"
    if payout==2 {message=i%2==0 ? "CLEAN REPAIR  +2 CR" : "PERFECT SALVAGE  +2 CR"}
    if completed%6==0 {message=payout==2 ? "SECTOR CLEAR  +2 CR" : "SECTOR CLEAR  +1 CR"}
    award_dispatch(i)
    service={}
}

smooth :: proc(f:f32)->f32{
    x:=clamp(f,0,1)
    return x*x*(3-2*x)
}
mount_yaw :: proc(i:int)->f32 {return -.48-f32(i)*.78}
roll :: proc(i:int)->f32 {
    a:=.16*math.cos(t*.17+f32(i)*2)
    if i%2==1 {a+=t*.08+.6}
    if i==3 {a+=spin}
    return a
}

// Use a shared physical coordinate frame for the meshes and the aim ray.
Frame :: struct {p,x,y,z:V}
mount :: proc(i:int)->Frame {
    b,a:=mount_yaw(i),roll(i)
    h:=V{math.cos(b),0,-math.sin(b)}
    return {jobs[i],h*math.cos(a)+V{0,math.sin(a),0},
        -h*math.sin(a)+V{0,math.cos(a),0},V{-math.sin(b),0,-math.cos(b)}}
}
socket :: proc(repair:bool,i:int)->UV {
    if repair {return {f32(i%3-1)*PITCH,f32(1-i/3)*PITCH}}
    a:=math.PI*.5+TAU*f32(i)/3
    return UV{math.cos(a),math.sin(a)}*.397
}
work_point :: proc(f:Frame,xy:UV,z:f32)->V {
    return f.p+f.x*xy.x+f.y*xy.y+f.z*z
}
// The damaged feed is either on a lower quarter of the bus or on the
// aft radiator. The bracket is deeper on the radiator to clear its fins.
FEED :: 9
REACH :: 1.65
feed_site :: proc(i:int)->int {return (sector+i/2)%3}
feed_frame :: proc(i:int)->Frame {
    f:=mount(i)
    site:=feed_site(i)
    if site==2 {return {f.p-f.z*.47,-f.x,f.y,-f.z}}
    c:f32=site==0 ? -.70710678 : .70710678
    n:=f.x*c-f.y*.70710678
    return {f.p,f.x*.70710678+f.y*c,f.z,n}
}
tool_frame :: proc(s:^Service)->Frame {
    if !s.coupled || ((s.gripping || s.retracting) && s.selected==FEED) {return feed_frame(s.job)}
    return mount(s.job)
}
tool_point :: proc(s:^Service,i:int)->UV {
    if i==FEED {return {}}
    return socket(s.job%2==0,i)
}
aim_socket :: proc(s:^Service)->int{
    if dispatch==2 && s.job==3 && !boots && !matching {return -1}
    if linalg.length(vel)>GRIP_SPEED {return -1}
    f:=tool_frame(s)
    incidence:= -linalg.dot(forward,f.z)
    if incidence<.46 {return -1}
    distance:=linalg.dot(pos-f.p,f.z)-BOLT_Z
    if distance<=0 || distance>REACH*incidence {return -1}
    hit:=pos+forward*(distance/incidence)-f.p
    local:=UV{linalg.dot(hit,f.x),linalg.dot(hit,f.y)}
    if !s.coupled {
        return linalg.length(local)<.14 && linalg.length(f.p+f.z*BOLT_Z-pos)<=REACH ? FEED : -1
    }
    if hatch[s.job]<.99 {return -1}
    if s.stage>0 {return -1}
    repair:=s.job%2==0
    for i in 0..<(repair ? 9 : 3) {
        if !repair && i!=s.clamps {continue}
        point:=socket(repair,i)
        if linalg.length(local-point)<(repair ? .116 : .163) &&
           linalg.length(work_point(f,point,BOLT_Z)-pos)<=REACH {return i}
    }
    return -1
}

ratchet_kick:f32
settle :: proc(s:^Service){
    if s.hit {ratchet_kick=.16}
    s.gripping=false
    s.retracting=true
    s.drag=0
    s.pull=0
    s.flash=.38
}
commit_turn :: proc(s:^Service){
    repair:=s.job%2==0
    s.rotated=s.selected
    if s.selected==FEED {
        s.coupled=true
        s.hit=true
        settle(s)
        play_cue(.Link)
        return
    }
    if repair {
        s.detents[s.rotated]+=1
        s.tiles[s.rotated]=turn_tile(s.tiles[s.rotated])
        s.turns+=1
        s.solved=energize(s)
        s.hit=true
    } else {
        s.hit=on_target(s^)
        if s.hit {
            f:=mount(s.job)
            eject(f.p-f.x*(4.3-1.23*f32(s.clamps)), -f.x*.75+f.z*.34,3)
            s.clamps+=1
            s.solved=s.clamps==3
            if !s.solved {next_clamp(s,s.job+sector*6,power)}
        } else {s.misses+=1}
    }
    settle(s)
    if s.solved {
        s.finish=repair ? 1.35 : .85
        play_cue(.Done)
    } else if !s.hit {play_cue(.Miss)}
    else {play_cue(!repair || s.live[s.rotated] ? .Link : .Turn)}
}

service_step :: proc(dt:f32){
    s:=&service
    s.flash=max(0,s.flash-dt)
    if taps['F'] && !s.solved {service={};play_cue(.Back);return}
    if s.solved {
        s.finish-=dt
        if s.finish<=0 {finish_service();return}
    }
    repair:=s.job%2==0
    if s.retracting {
        s.reach=max(0,s.reach-dt*5)
        if !s.hit {s.angle=max(0,s.angle-dt*11)}
        if s.reach<=0 {
            s.retracting=false
            s.angle=0
            s.selected=aim_socket(s)
        }
        return
    }
    if s.solved {return}
    if s.stage>0 && s.coupled {module_step(s,dt);return}
    holding:=keys[MOUSE] || keys['R']
    if !s.gripping {
        s.selected=aim_socket(s)
        if s.selected>=0 && grip_pressed() {
            // Choose the equivalent hex flat that keeps the grip below the visor.
            f:=tool_frame(s)
            upright:=math.atan2(-linalg.dot(up,f.x),linalg.dot(up,f.y))
            desired:=upright+(repair ? .91 : -.36)
            s.jaw_offset=math.round((desired-jaw_start(s.selected))/(math.PI/3))*(math.PI/3)
            vel={}
            s.gripping=true
            s.angle=0
            s.flash=0
            play_cue(.Turn)
        } else {s.drag=0;return}
    }
    contact:=s.reach<1
    s.reach=min(1,s.reach+dt*6.5)
    // Leftward pull tightens a relay clockwise, rightward backs off a clamp.
    input:=s.drag*.009+dt*1.35*(f32(int(keys['D']))-f32(int(keys['A'])))
    if repair && power {input*=2}
    s.drag=0
    s.pull=clamp(s.pull+input*(repair ? -1 : 1),0,repair ? math.PI*.5 : 1.94)
    // Buffer a fast flick until contact. Limit angular travel so each action
    // remains visible even when the mouse is released between frames.
    if s.reach<1 {return}
    before:=s.angle
    s.angle+=clamp(s.pull-s.angle,-dt*8,dt*8)
    if contact || int(before/.49)<int(s.angle/.49) {play_cue(.Ratchet)}
    if repair && s.angle>=math.PI*.5-.005 {
        s.angle=math.PI*.5
        commit_turn(s)
    } else if !holding && abs(s.pull-s.angle)<.001 {
        if !repair && s.angle>.08 {commit_turn(s)}
        else {s.hit=false;settle(s);play_cue(.Back)}
    }
}

// Remove only inward velocity. Continuous thrust slides along the bus
// and along the edges of the arrays instead of pinning the suit in place.
suit_clearance :: proc(center:V,radius:f32){
    d:=linalg.length(pos-center)
    if d>=radius || d<.00001 {return}
    n:=(pos-center)/d
    pos+=n*(radius-d)
    if linalg.dot(vel,n)< -.65 && impact<=0 {impact=.46;play_cue(.Contact)}
    vel-=n*min(0,linalg.dot(vel,n))
}
avoid_satellite :: proc(i:int){
    f:=mount(i)
    suit_clearance(f.p,1.93)
    delta:=pos-f.p
    x,y:=linalg.dot(delta,f.x),linalg.dot(delta,f.y)
    scrap:=i%2==1
    extent:f32=4.94
    if scrap && service.open && service.job==i {extent-=1.23*f32(service.clamps)}
    edge:=clamp(x,-extent,scrap ? 1.24 : extent)
    suit_clearance(f.p+f.x*edge+f.y*clamp(y,-.79,.79),.31)
    if hatch[i]>0 {
        center:=f.p-f.x*(1.52*smooth((hatch[i]-.27)/.73))+f.z*(.85+cover_lift(i))
        offset:=pos-center
        radial:=offset-f.z*linalg.dot(offset,f.z)
        suit_clearance(center+radial*min(1,.75/max(.001,linalg.length(radial))),.47)
    }
}
cover_lift :: proc(i:int)->f32 {
    return .39*smooth(hatch[i]/.27)-.39*smooth((hatch[i]-.8)/.2)
}
