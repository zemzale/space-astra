package astra

import "core:fmt"
import "core:math"
import "core:math/linalg"

PANEL :: V{.027,.058,.094}
MUTED :: V{.55,.67,.73}
FAULT :: V{1,.32,.23}

hud_point :: proc(p:UV,c:V) {
    emit({p.x/(360*aspect)-1,1-p.y/360,0,1},c)
}
direction :: proc(a:f32)->UV {return {math.cos(a),math.sin(a)}}
arc :: proc(center:UV,r,w,start,span:f32,color:V,steps:int=64){
    a:=direction(start)
    for i in 1..=steps {
        b:=direction(start+span*f32(i)/f32(steps))
        pts:=[4]UV{center+a*r,center+a*(r-w),center+b*r,center+b*(r-w)}
        for q in ([6]int{0,1,2,2,1,3}) {hud_point(pts[q],color)}
        a=b
    }
}
draw_service :: proc(){
    s:=&service
    cx:=360*aspect
    repair:=s.job%2==0
    title:=repair ? "POWER RELAYS" : "ARRAY CLAMPS"
    count:=repair ? fmt.tprintf("TURNS  %d / %d",s.turns,s.par) : fmt.tprintf("RELEASED  %d / 3",s.clamps)
    if !s.coupled {
        title="POWER FAULT"
        count=feed_site(s.job)==2 ? "AFT RADIATOR" : "LOWER HULL"
    }
    if s.stage>0 && s.coupled {title="CORE SERVICE";count=fmt.tprintf("STEP %d / 5",s.stage)}
    if s.stage==6 {title="RESCUE BEACON";count="FLIGHT RECORDER"}
    rect(24,22,224,70,PANEL)
    if s.stage>0 && s.coupled {title="CORE SERVICE";count=fmt.tprintf("STEP %d / 5",s.stage)}
    if s.stage==6 {title="RESCUE BEACON";count="FLIGHT RECORDER"}
    rect(24,22,4,70,cyan)
    label(41,36,title,white,2.28)
    label(41,66,count,bonus(s^) ? cyan : MUTED,1.78)
    rect(2*cx-232,22,208,70,PANEL)
    label(2*cx-220,34,"EVA",cyan,1.8)
    label(2*cx-104,34,"X EXIT",white,1.8)
    motion_hud(2*cx-220,65)
    if s.stage>0 && s.coupled && !s.retracting {module_hud(s);return}
    if s.solved {
        centered(628,bonus(s^) ? "PERFECT  /  +2 CR" : "COMPLETE  /  +1 CR",cyan)
        return
    }
    if !s.gripping && !s.retracting {
        target:=s.selected>=0
        arc(UV{cx,360},8,2,0,TAU,target ? orange : white,24)
        arc(UV{cx,360},2,2,0,TAU,white,10)
    }
    f:=tool_frame(s)
    normal:=linalg.dot(pos-f.p,f.z)-BOLT_Z
    if repair && s.coupled && hatch[s.job]>=.99 && normal>.55 {
        for sign in ([2]f32{-1,1}){
            p:=view(work_point(mount(s.job),{sign*.525,0},.92)-pos)
            if p.z<.45 || p.z>2.6 {continue}
            x,y:=cx+594*p.x/p.z,360-594*p.y/p.z
            if x<30 || x>2*cx-30 || y<140 || y>620 {continue}
            rect(x-24,y-49,48,23,PANEL)
            label(x-15,y-44,sign<0 ? "IN" : "OUT",sign<0 ? cyan : white,1.8)
        }
    }
    if s.gripping {
        if repair {centered(644,"PULL LEFT  /  A  UNTIL IT CLICKS",orange)}
        else if on_target(s^) {centered(644,"RELEASE NOW",cyan)}
        else if s.angle>s.goal {centered(644,"EASE BACK LEFT  /  A",orange)}
        else {centered(644,"PULL RIGHT  /  D  INTO THE ARC",orange)}
    } else if s.retracting {
        if !s.hit {centered(644,"RESEAT WRENCH",FAULT)}
        else if s.selected==FEED {centered(644,"POWER RESTORED  /  BAY OPENING",cyan)}
    } else {
        hint:="FIND THE SPARKING COUPLER"
        color:=orange
        if s.coupled {
            hint=repair ? "FIND THE OPEN RELAY BAY" : "FIND THE AMBER CLAMP"
            if hatch[s.job]<.99 {hint="BAY OPENING"}
        }
        if s.selected>=0 {
            color=cyan
            hint=repair ? "CONNECT IN TO OUT" : "RELEASE IN THE LIT ARC"
            if !s.coupled {hint="TIGHTEN THE COUPLER"}
            centered(667,"HOLD LMB OR SPACE TO GRIP",white)
        } else {
            delta:=f.p+f.z*BOLT_Z-pos
            if !repair {delta=work_point(f,socket(false,s.clamps),BOLT_Z)-pos}
            d:=linalg.length(delta)
            hull:=view(jobs[s.job]-pos)
            // Point back to the bus if lost, without revealing the fault.
            if hull.z<=0 || abs(hull.x)*594>cx*hull.z || abs(hull.y)*594>360*hull.z {
                dir:=UV{hull.x,-hull.y}
                if linalg.length(dir)<.01 {dir={1,0}}
                dir=linalg.normalize(dir)
                tip:=UV{cx,360}+dir*min(217,cx-30)
                for side in ([2]f32{-1,1}) {
                    hud_point(tip,cyan)
                    hud_point(tip-dir*9,cyan)
                    hud_point(tip-dir*15+UV{-dir.y,dir.x}*side*9,cyan)
                }
                hint="LOOK BACK TOWARD THE SATELLITE"
            } else if normal>.12 && linalg.dot(forward,delta)>.85*d {
                if normal<.46*d {hint="MOVE AROUND TO FACE THE BOLT"}
                else if d>REACH {hint="MOVE CLOSER TO THE HARDWARE"}
                else if s.coupled && hatch[s.job]>=.99 {hint=repair ? "AIM AT A RELAY TO CONNECT IN TO OUT" : "AIM AT THE AMBER CLAMP"}
                else if !s.coupled {hint="AIM AT THE FLASHING COUPLER"}
            }
            if linalg.length(vel)>GRIP_SPEED && linalg.length(hull)<3.5 {
                hint="SLOW DOWN TO GRIP THE BOLT"
            }
            if help || completed==0 {centered(667,"WASD FLY   Q/E DOWN/UP   Z/C ROLL   SHIFT BRAKE",white)}
        }
        centered(625,hint,color)
    }
}
