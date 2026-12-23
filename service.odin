package astra

import "core:fmt"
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
    progress,clock:f32,
    // Live Wire
    tiles,detents,depth,answer:[9]int,
    live,burnt:[9]bool,
    outs:[2]int,
    out_count,far,faults:int,
    charge,trip:f32,
    complete:bool,
    jaw_offset:f32,
    // Steady Hands
    slot:Slot,
    body,drift,hand,nudge,socket,home,anchor:UV,
    holding,ready:bool,
    scrapes,gates:int,
    numb:f32,
    // Snap & Yeet
    base,sway,strain,throw,net_flash:f32,
    loose:[3]Loose,
    carrying:bool,
    carry,caught:int,
    drone,drone_axis:V,
    last_roll:f32,
}
service:Service
hatch:[6]f32

grip_pressed :: proc()->bool {
    return taps[MOUSE] || taps['R']
}

move_pointer :: proc(x,y:f32) {
    s:=&service
    if s.retracting && (keys[MOUSE] || keys['R']) {return}
    // A held core or plug takes the motion before the visor does.
    if s.holding || (hauling() && s.ready && grip_pressed()) {
        s.nudge+={x,y}
        return
    }
    // Reserve motion for the ratchet only while the jaws are on a bolt.
    if s.open && (s.gripping || (s.selected>=0 && grip_pressed() && !s.retracting)) {
        s.drag+=x
    } else {look(x,y)}
}

start_service :: proc(i:int){
    service={open=true,job=i,selected=-1,rotated=-1,coupled=i%2==1}
    s:=&service
    seed:=job_seed(i)
    if dispatch==1 && i==5 && !recorder {s.stage=6}
    if i==2 || i==4 {
        s.stage=1
        make_slot(s,seed)
    }
    notice=0
    if i%2==0 {wiring(s,seed,level(),power)}
    else {
        next_clamp(s,seed,power)
        drone_place(s,i)
    }
    play_cue(.Connect)
}
bonus :: proc(s:Service)->bool {
    if s.job%2==1 {return s.misses==0}
    return s.turns<=s.par && s.faults==0 && s.scrapes<=scrape_limit()
}
// Jobs in a row that kept their bonus. The third and later pay extra.
streak:int
STREAK :: 3
message_text:[64]u8
finish_service :: proc(){
    s:=&service
    i:=s.job
    clean:=bonus(s^)
    streak=clean ? streak+1 : 0
    payout:=1+int(clean)+int(streak>=STREAK)+max(0,s.caught-1)
    credits+=payout
    completed+=1
    done[i]=true
    release[i]=t
    burst=jobs[i]
    notice=1.6
    title:=i%2==0 ? "LINK RESTORED" : "DEBRIS RECOVERED"
    if clean {title=i%2==0 ? "CLEAN REPAIR" : "PERFECT SALVAGE"}
    if streak>=STREAK {title="CLEAN STREAK"}
    if completed%6==0 {title="SECTOR CLEAR"}
    message=fmt.bprintf(message_text[:],"%s  +%d CR",title,payout)
    drop_panels(s)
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
    if s.stage>0 || s.complete {return -1}
    repair:=s.job%2==0
    for i in 0..<(repair ? 9 : 3) {
        if !repair && i!=s.clamps {continue}
        if repair && s.burnt[i] {continue}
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
        dir:=s.angle>0 ? 1 : -1
        s.detents[s.rotated]+=dir
        s.tiles[s.rotated]=turn_tile(s.tiles[s.rotated],dir)
        s.turns+=1
        s.complete=energize(s)
        s.hit=true
    } else {
        s.hit=on_target(s^)
        if s.hit {
            free_panel(s)
            s.clamps+=1
            s.solved=s.clamps==3
            if !s.solved {next_clamp(s,job_seed(s.job),power)}
        } else {s.misses+=1}
    }
    settle(s)
    if s.solved {
        s.finish=.85
        play_cue(.Done)
    } else if !s.hit {play_cue(.Miss)}
    else {play_cue(!repair || s.live[s.rotated] ? .Link : .Turn)}
}

service_step :: proc(dt:f32){
    s:=&service
    repair:=s.job%2==0
    s.clock+=dt
    s.flash=max(0,s.flash-dt)
    s.trip=max(0,s.trip-dt)
    if taps['F'] && !s.solved {
        // Walking away from a botched attempt still ends the streak.
        if !bonus(s^) {streak=0}
        drop_panels(s)
        service={}
        play_cue(.Back)
        return
    }
    carrying:=!repair && salvage_step(s,dt)
    if s.solved {
        // Leave time to throw the last panels. F skips them.
        if loose_count(s)>0 {
            if taps['F'] {finish_service();return}
        } else if s.net_flash<=0 {s.finish-=dt}
        if s.finish<=0 {finish_service();return}
    }
    if repair && s.coupled && s.stage==0 && !s.solved && hatch[s.job]>=.99 {surge_step(s,dt)}
    if s.retracting {
        s.reach=max(0,s.reach-dt*5)
        if !s.hit {s.angle-=clamp(s.angle,-dt*11,dt*11)}
        if s.reach<=0 {
            s.retracting=false
            s.angle=0
            s.selected=aim_socket(s)
        }
        return
    }
    if s.solved {return}
    if carrying {s.selected= -1;s.drag=0;return}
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
    // Left turns a relay clockwise and right turns it back. Clamps pull right.
    input:=s.drag*.009+dt*1.35*(f32(int(keys['D']))-f32(int(keys['A'])))
    relay:=repair && s.selected!=FEED
    if relay {input*=1.8}
    if repair && power {input*=2}
    s.drag=0
    s.pull=clamp(s.pull+input*(repair ? -1 : 1),relay ? -math.PI*.5 : 0,repair ? math.PI*.5 : 1.94)
    // Buffer a fast flick until contact. Limit angular travel so each action
    // remains visible even when the mouse is released between frames.
    if s.reach<1 {return}
    before:=s.angle
    s.angle+=clamp(s.pull-s.angle,-dt*8,dt*8)
    if contact || int(abs(before)/.49)<int(abs(s.angle)/.49) {play_cue(.Ratchet)}
    if !repair && holding && strain_step(s,dt) {
        s.misses+=1
        s.hit=false
        impact=.46
        settle(s)
        play_cue(.Miss)
        return
    }
    if repair && abs(s.angle)>=math.PI*.5-.005 {
        s.angle=s.angle>0 ? math.PI*.5 : -math.PI*.5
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
