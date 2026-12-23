package astra

import "core:math"
import "core:math/linalg"

// Close to a satellite the suit flies in the satellite's own frame. It is
// carried along with drift and tumble, keys set a velocity relative to the
// hull, and releasing them holds position. Leave by flying back out.
BUBBLE_RADIUS :: 12.0
BUBBLE_EXIT :: 13.0
DOCK_CLEARANCE :: 4.5
bubble := -1
bubble_origin:V
// Ease into the tumble on entry instead of snapping the horizon into motion.
bubble_blend:f32
// Orbit thrust turns the visor with the suit, so the hull stays in view.
orbiting:bool

// A runaway array has to be matched by hand, that is the whole job.
runaway :: proc(j:int)->bool {return j==3 && dispatch==2}

turn_view :: proc(axis:V,a:f32){
    side:=rotate_axis(right,axis,a)
    forward=linalg.normalize(rotate_axis(forward,axis,a))
    up=linalg.normalize(linalg.cross(forward,side))
    right=linalg.cross(up,forward)
}
// Follow the same angular displacement as the bus, including the visor.
follow_roll :: proc(j:int,amount:f32){
    f:=mount(j)
    a:= -(roll(j)-previous_roll[j])*amount
    pos=f.p+rotate_axis(pos-f.p,f.z,a)
    vel=rotate_axis(vel,f.z,a)
    turn_view(f.z,a)
}

in_bubble :: proc(j:int,radius:f32)->bool {
    if j<0 || done[j] {return false}
    if service.open {return service.job==j}
    if tethered && rope!=j {return false}
    return linalg.length(pos-jobs[j])<radius && linalg.length(pos-dock)>DOCK_CLEARANCE
}
bubble_step :: proc(best:int,d,dt:f32){
    if !in_bubble(bubble,BUBBLE_EXIT) {bubble= -1}
    // Bubbles can overlap. Hand over once another hull is clearly closer.
    closer:=bubble>=0 && best!=bubble && d<linalg.length(pos-jobs[bubble])-2
    if (bubble<0 || closer) && in_bubble(best,BUBBLE_RADIUS) {
        bubble=best
        bubble_origin=jobs[best]
        bubble_blend=0
        orbiting=false
        if d>6 {
            play_cue(.Connect)
            if radio_time<=0 {transmit("LOCAL CONTROL  /  RELEASE KEYS TO HOLD")}
        }
    }
    if bubble<0 {return}
    pos+=jobs[bubble]-bubble_origin
    bubble_origin=jobs[bubble]
    bubble_blend=min(1,bubble_blend+dt)
    if !runaway(bubble) {follow_roll(bubble,smooth(bubble_blend))}
}

// Slow and precise beside the hull, quick at the edge of the bubble.
bubble_speed :: proc(r:f32)->f32 {
    return clamp((r-1)*.6,.5,5)*(boost ? 1.4 : 1)
}

// W and S follow the visor. The other axes circle the hull while it is
// ahead, and become plain strafes when the player looks away from it.
bubble_target :: proc(ahead,strafe,vertical:f32)->(target:V,orbit:bool) {
    offset:=pos-jobs[bubble]
    r:=max(.001,linalg.length(offset))
    n:=offset/r
    side:=right*strafe+up*vertical
    orbit=side!=(V{}) && linalg.dot(forward,n)< -.3
    if orbit {side=linalg.normalize(side-n*linalg.dot(side,n))}
    command:=forward*ahead+side
    if linalg.length(command)<.001 {return {},false}
    return linalg.normalize(command)*bubble_speed(r),orbit
}

bubble_fly :: proc(ahead,strafe,vertical:f32,brake:bool,dt:f32){
    idle:=brake || (ahead==0 && strafe==0 && vertical==0)
    response:f32=brake ? 12 : 5
    target,orbit:=bubble_target(ahead,strafe,vertical)
    if idle {target={}} else {orbiting=orbit}
    // Fire visible jets only while the suit is really changing speed.
    change:=target-vel
    size:=linalg.length(change)
    if !idle || size>.15 {sound_jet()}
    if size>.15 && pack.cooldown<=0 {
        pack.cooldown=PULSE_INTERVAL
        pack.impulse=change*min(1,.54/size)
        pack.age=0
        pack.braking=idle
    }
    steps:=1+int(max(dt/.02,linalg.length(vel)*dt/.19))
    h:=dt/f32(steps)
    fade:=math.exp(-response*h)
    for _ in 0..<steps {
        if !idle {target,_=bubble_target(ahead,strafe,vertical)}
        center:=jobs[bubble]
        before:=pos-center
        r:=linalg.length(before)
        excess:=vel-target
        move:=target*h+excess*((1-fade)/response)
        vel=target+excess*fade
        pos+=move
        if orbiting && r>.001 {
            // Bend the step onto the arc. Only radial motion changes range.
            range:=max(.001,r+linalg.dot(move,before/r))
            pos=center+linalg.normalize(pos-center)*range
        }
        clear_hulls()
        if orbiting {
            // Turn by the arc really flown, so a blocked suit stays level.
            after:=pos-center
            axis:=linalg.cross(before,after)
            size:=linalg.length(axis)
            if size>1e-7 {
                axis/=size
                a:=math.atan2(size,linalg.dot(before,after))
                vel=rotate_axis(vel,axis,a)
                turn_view(axis,a)
            }
        }
    }
    if idle && linalg.length(vel)<.01 {vel={}}
}
