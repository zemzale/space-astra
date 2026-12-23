package astra

import "core:math"
import "core:math/linalg"
import "core:fmt"

LOOK_GAIN :: .0021
roll_rate:f32

// Rotate the suit's local frame. There is no global up axis or pitch
// limit. Rebuild mutually perpendicular unit vectors after each input.
rotate_suit :: proc(yaw,pitch,bank:f32){
    heading:=forward*math.cos(yaw)+right*math.sin(yaw)
    side:=right*math.cos(yaw)-forward*math.sin(yaw)
    forward=linalg.normalize(heading*math.cos(pitch)+up*math.sin(pitch))
    vertical:=linalg.cross(forward,side)
    right=linalg.normalize(side*math.cos(bank)-vertical*math.sin(bank))
    up=linalg.normalize(linalg.cross(forward,right))
    right=linalg.cross(up,forward)
}
look :: proc(x,y:f32){
    gain:=f32(sensitivity)*.01*LOOK_GAIN
    neck=clamp(neck+y*gain,-.45,1.42)
    rotate_suit(x*gain,-y*gain,0)
}

roll_suit :: proc(dt:f32){
    if service.gripping || service.holding {roll_rate=0;return}
    // Integrate a damped roll rate. Releasing the key arrests spin
    // without levelling the suit or altering the velocity vector.
    target:=axis_input('E','Q')*(service.open ? 1.36 : 2.1)
    if target==0 && abs(roll_rate)<.0001 {roll_rate=0;return}
    response :: 11.0
    change:=(target-roll_rate)*(1-math.exp(-response*dt))
    roll_rate+=change
    rotate_suit(0,0,target*dt-change/response)
}

BRAKE :: 'X'
ASCEND :: ' '
DESCEND :: 'C'
CTRL :: 17 // Native Control keys map to the browser key code.
descending :: proc()->bool {return pressed(DESCEND) || pressed(CTRL)}
PULSE_INTERVAL :: .18
GRIP_SPEED :: .55
Pack :: struct {
    cooldown, age:f32,
    impulse:V,
    braking:bool,
    reserved:[4]bool,
}
pack:Pack

// Impulses are changes in velocity in the local orbital frame. Turning
// the visor changes the next firing direction, never the existing drift.
jet_impulse :: proc(v,command:V,braking,upgraded:bool)->V {
    speed:=linalg.length(v)
    if braking {
        // Match the remaining speed on the last pulse, without reversing.
        dv:f32=upgraded ? 1.5 : .98
        if speed<=dv {return -v}
        return -v*(dv/speed)
    }
    if command==(V{}) {return {}}
    dv:f32=upgraded ? .88 : .54
    limit:f32=upgraded ? 15 : 8
    next:=v+linalg.normalize(command)*dv
    // Limit powered acceleration only. Thrusting cannot shed speed.
    ceiling:=max(speed,limit)
    if linalg.length(next)>ceiling {next=linalg.normalize(next)*ceiling}
    return next-v
}

clear_hulls :: proc(){
    for p,i in jobs {
        if !done[i] && linalg.length(pos-p)<5.5 {avoid_satellite(i)}
    }
}
coast :: proc(dt:f32){
    // Short substeps keep a boosted suit from tunneling through a panel.
    steps:=1+int(linalg.length(vel)*dt/.19)
    for _ in 0..<steps {
        pos+=vel*(dt/f32(steps))
        clear_hulls()
    }
}

pressed :: proc(key:int)->bool {return keys[key] || taps[key]}
axis_input :: proc(positive,negative:int)->f32 {
    return f32(int(pressed(positive))-int(pressed(negative)))
}

fly :: proc(dt:f32){
    pack.age+=dt
    pack.cooldown-=dt
    // A held wrench stroke must not turn into a strafe after the click.
    // Reserve strafe keys on the same frame the grip is pressed.
    gripping:=service.gripping || service.holding || (service.open && !service.retracting &&
              (service.selected>=0 || (service.stage>0 && service.ready)) && grip_pressed())
    move:[4]f32
    for key,i in ([4]int{'W','S','A','D'}) {
        pack.reserved[i]=keys[key] && (gripping || pack.reserved[i])
        move[i]=pressed(key) && !pack.reserved[i] ? 1 : 0
    }
    brake:=pressed(BRAKE)
    vertical:=f32(int(pressed(ASCEND))-int(descending()))
    ahead:=move[0]-move[1]
    strafe:=move[3]-move[2]
    command:=forward*ahead+right*strafe+up*vertical
    // An idle tether reels the suit in, so leave its velocity alone.
    reeling:=tethered && !brake && command==(V{})
    if bubble>=0 && !gripping && !reeling {
        bubble_fly(ahead,strafe,vertical,brake,dt)
        return
    }
    if gripping || (!brake && command==(V{})) {
        pack.cooldown=0
        coast(dt)
        return
    }
    // Sound follows the controls, not the pulses, so held thrust is steady.
    if !brake || vel!=(V{}) {sound_jet()}
    // A fresh tap fires immediately, even between frames. A held key
    // repeats on the pulse clock, independent of the render frame rate.
    fresh:=taps[BRAKE] || (!brake && (taps['W'] || taps['S'] || taps['A'] ||
                                    taps['D'] || taps[ASCEND] || taps[DESCEND] || taps[CTRL]))
    if fresh {pack.cooldown= -dt}
    if !fresh && pack.cooldown>=0 {coast(dt);return}
    remaining:=min(dt,-pack.cooldown)
    if remaining<dt {coast(dt-remaining)}
    pack.cooldown+=PULSE_INTERVAL
    impulse:=jet_impulse(vel,command,brake,boost)
    if linalg.length(impulse)>.00001 {
        vel+=impulse
        pack.impulse=impulse
        pack.age=remaining
        pack.braking=brake
    } else if brake {vel={}}
    coast(remaining)
}

// The glove lags the accelerating suit, then settles as it coasts.
glove_lag :: proc()->V {
    shake:=V{math.sin(95*t),math.cos(78*t),0}*(impact*.034)
    if !shake_enabled {shake={}}
    if pack.age>.55 {return shake}
    spring:=math.sin(20*pack.age)*math.exp(-10*pack.age)
    return shake-view(pack.impulse)*V{.026,.026,.057}*spring
}

motion_hud :: proc(x,y:f32){
    speed:=linalg.length(vel)
    cm:=int(speed*100+.5)
    firing:=pack.age<PULSE_INTERVAL && pack.impulse!=(V{})
    mode:=cm==0 ? "STILL" : "DRIFT"
    if bubble>=0 {mode=cm==0 ? "HOLD" : (orbiting ? "ORBIT" : "MOVE")}
    else if firing {mode=pack.braking ? "BRAKE" : "THRUST"}
    color:=firing && pack.braking ? orange : cyan
    if service.gripping || service.holding || service.carrying {mode="GRIP"}
    label(x,y,mode,color,1.66)
    // The cockpit font has no decimal point.
    whole:=fmt.tprintf("%d",cm/100)
    label(x+70,y,whole,white,1.66)
    point:=x+70+f32(len(whole))*9.38
    rect(point,y+9,2,2,white)
    label(point+4,y,fmt.tprintf("%02d M/S",cm%100),white,1.66)

    // The pip shows lateral drift relative to the visor. A hollow pip
    // means the velocity vector points behind the player.
    center:=UV{x+176,y+5}
    arc(center,13,1,0,TAU,MUTED,32)
    if cm>0 {
        d:=view(vel)/speed
        pip:=center+UV{d.x,-d.y}*9
        arc(pip,3.3,d.z<0 ? 1.3 : 3.3,0,TAU,color,16)
    }
    if firing {
        arc(center,16,2,-math.PI*.5,TAU*(1-pack.age/PULSE_INTERVAL),color,32)
    }
}

