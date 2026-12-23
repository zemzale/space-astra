package astra

import "core:fmt"

WRENCH_COST :: 2
JET_COST :: 3
upgrade_timer:f32
upgrade_text:string
upgrade_ok:bool

upgrade_step :: proc(dt:f32){
    upgrade_timer-=dt
    for installed,i in kit {
        if !taps['3'+i] {continue}
        upgrade_timer=2
        upgrade_ok=false
        if installed {upgrade_text="ALREADY INSTALLED"}
        else if service.open {upgrade_text="EXIT INSPECTION TO INSTALL"}
        else if credits<prices[i] {upgrade_text="INSUFFICIENT CREDITS"}
        else {
            credits-=prices[i]
            kit[i]=true
            upgrade_ok=true
            upgrade_text=names[i]
            if i==2 {light_on=true}
            if i==4 {stabilize=true}
            play_cue(.Link)
        }
        return
    }
    if !taps['1'] && !taps['2'] {return}
    tool:=taps['1']
    owned:=tool ? power : boost
    cost:=tool ? WRENCH_COST : JET_COST
    upgrade_timer=2
    upgrade_ok=false
    if owned {
        upgrade_text=tool ? "POWER WRENCH ALREADY INSTALLED" : "THRUSTERS ALREADY INSTALLED"
    } else if credits<cost {
        upgrade_text="EARN MORE CREDITS  /  REPAIR OR SALVAGE"
    } else if service.open {
        upgrade_text="INSTALL IN FLIGHT AFTER THE JOB"
    } else {
        credits-=cost
        if tool {power=true} else {boost=true}
        upgrade_ok=true
        upgrade_text=tool ? "POWER WRENCH INSTALLED  /  DOUBLE TORQUE" : "THRUSTERS INSTALLED  /  15 M/S"
        play_cue(.Link)
    }
}

upgrade_feedback :: proc(){
    if upgrade_timer>0 {centered(158,upgrade_text,upgrade_ok ? cyan : orange)}
}

upgrade_row :: proc(y:f32,key,name,benefit:string,price:int,installed:bool){
    ready:=!installed && credits>=price
    accent:=installed ? cyan : (ready ? orange : MUTED)
    rect(39,y+1,29,29,accent)
    label(48,y+8,key,black,2.1)
    label(80,y,name,white,1.98)
    label(80,y+23,benefit,MUTED,1.48)
    if installed {
        label(269,y+1,"ONLINE",accent,1.7)
    } else {
        cost:=fmt.tprintf("%d CR",price)
        if ready {label(233,y+1,"BUY",accent,1.7)}
        label(288,y+1,cost,accent,1.7)
    }
    length:=246/f32(price)
    for i in 0..<price {
        rect(80+length*f32(i),y+41,length-3,3,installed || i<credits ? accent : V{.14,.22,.29})
    }
}

