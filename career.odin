package astra
import "core:fmt"
import "core:math"
import "core:math/linalg"

kit:[6]bool
names := [6]string{"MAG BOOTS","SCANNER","FLOODLIGHT","TETHER","STABILIZER","TOOL BELT"}
prices := [6]int{2,2,2,3,3,4}
benefits := [6]string{"B  /  LOCK TO HULL","V  /  LOCATE FAULT","L  /  LIGHT WORK AREA","T  /  REEL TO TARGET","G  /  AUTO BRAKE","CUTTER + CORE DRIVER"}
shop,help,docked,boots,light_on,stabilize,scan:bool
anchor,rope:int
tethered:bool
dock:=V{-10,-1,4}
impact,spin,radio_time,breath,cooldown:f32
radio_text:string
recorder:bool
dispatch: int
dispatch_time:f32
dispatch_paid:int
dispatch_job := [5]int{0,5,3,4,2}
calls := [5]string{"","SOS  /  RECOVER FLIGHT RECORDER","ARRAY RUNAWAY  /  MATCH ROLL","POWER LOSS  /  BEAT ECLIPSE","DRIFT ALERT  /  INTERCEPT"}
transmit :: proc(msg:string){
    radio_time=5
    radio_text=msg
    switch msg {
    case "CONTROL  /  APPROACH THE CYAN TARGET":voice(0)
    case "CONTROL  /  BONUS READY AT WORKSHOP":voice(5)
    case "CONTROL  /  NEXT SECTOR ONLINE":voice(6)
    case "CONTROL  /  PRIORITY ENDED  /  JOB STILL OPEN":voice(7)
    case:
        if dispatch>0 && msg==calls[dispatch] {voice(dispatch)}
        else {play_cue(.Radio)}
    }
}
reset_dispatch :: proc(){
    dispatch=0
    dock=pos-right*11+forward*5
    spin=0
    recorder=false
    boots=false
    tethered=false
    // Spread later work sites around the new departure heading.
    for &p,i in jobs {
        a:=f32(sector*7+i*13)
        p+=up*(4*math.sin(a))+right*(5*math.cos(a))
    }
}
award_dispatch :: proc(i:int){
    if dispatch!=0 && i==dispatch_job[dispatch] {
        dispatch_paid+=1
        transmit("CONTROL  /  BONUS READY AT WORKSHOP")
        dispatch=0
    } else if completed%6==1 {
        for j in 0..<4 {
            n:=1+(sector+j)%4
            if !done[dispatch_job[n]] {
                dispatch=n
                dispatch_time=210
                transmit(calls[n])
                break
            }
        }
    } else if completed%6==0 {transmit("CONTROL  /  NEXT SECTOR ONLINE")}
}
nearest :: proc()->(best:int,d:f32){
    best= -1
    d=1e6
    for p,i in jobs {
        r:=linalg.length(p-pos)
        if !done[i] && r<d {d=r;best=i}
    }
    return
}
eva_step :: proc(dt:f32){
    impact=max(0,impact-dt)
    radio_time-=dt
    breath-=dt
    cooldown-=dt
    if breath<=0 {
        breath=4.8
        if t<1 {transmit("CONTROL  /  APPROACH THE CYAN TARGET")}
        else if pack.age>.6 && !service.gripping && radio_time<0 {play_cue(.Breath)}
    }
    if cooldown<=0 && abs(roll_rate)>.8 && pack.age>.4 {play_cue(.Creak);cooldown=3}
    if dispatch>0 {
        dispatch_time-=dt
        j:=dispatch_job[dispatch]
        if dispatch==3 && lighting.orbit.sun.w< -.09 && lighting.orbit.sun.z<0 {dispatch_time=0}
        if dispatch==2 {spin+=dt*.32}
        if dispatch==4 && !(service.open && service.job==j) && !(boots && anchor==j) {
            jobs[j]+=V{.18,.06,.09}*dt
        }
        if dispatch_time<=0 {
            dispatch=0
            transmit("CONTROL  /  PRIORITY ENDED  /  JOB STILL OPEN")
        }
    }
    if taps['H'] {help= !help}
    if taps['U'] && !service.open && !docked {shop= !shop}
    if taps['L'] && kit[2] {light_on= !light_on}
    if taps['G'] && kit[4] {stabilize= !stabilize}
    if taps['V'] && kit[1] {scan= !scan}
    if taps['J'] && !service.open && linalg.length(pos-dock)<4 {
        docked= !docked
        shop=false
        boots=false
        tethered=false
        vel={}
        if docked && dispatch_paid>0 {
            credits+=3*dispatch_paid
            dispatch_paid=0
            transmit("CONTROL  /  PRIORITY BONUS PAID")
        }
    }
    if docked {return}
    suit_clearance(dock,2.1)
    best,d:=nearest()
    if service.open {best=service.job;d=linalg.length(pos-jobs[best]);shop=false}
    matching=false
    if best<0 {boots=false;tethered=false;return}
    if boots && done[anchor] {boots=false}
    if tethered && done[rope] {tethered=false}
    if taps['B'] && kit[0] {
        if boots {boots=false;play_cue(.Back)}
        else if d<2.6 {
            pos=jobs[best]+linalg.normalize(pos-jobs[best])*2.06
            avoid_satellite(best)
            anchor=best
            boots=true
            tethered=false
            vel={}
            play_cue(.Contact)
        } else {transmit("BOOTS  /  APPROACH WITHIN 2 M")}
    }
    if taps['T'] && kit[3] && !boots {
        if tethered {tethered=false}
        else if d<=35 {rope=best;tethered=true;play_cue(.Connect)}
        else {transmit("TETHER  /  OUT OF RANGE")}
    }
    matching=service.open && service.job==3 && dispatch==2 && pressed('M') && d<3
    if boots || matching {
        j:=boots ? anchor : best
        f:=mount(j)
        // Follow the same angular displacement as the bus, including the visor.
        a:=roll(j)-previous_roll[j]
        if matching {vel={}}
        offset:=pos-f.p
        pos=f.p+rotate_axis(offset,f.z,-a)
        forward=linalg.normalize(rotate_axis(forward,f.z,-a))
        up=linalg.normalize(linalg.cross(forward,rotate_axis(right,f.z,-a)))
        right=linalg.cross(up,forward)
        return
    }
    idle:= !pressed('W') && !pressed('S') && !pressed('A') && !pressed('D') && !pressed('E') && !pressed('Q')
    if tethered {
        delta:=jobs[rope]-pos
        r:=linalg.length(delta)
        if r>40 {tethered=false}
        else if !service.gripping && !pressed(BRAKE) {
            radial:=delta/max(.01,r)
            if idle {vel+=(radial*clamp((r-2.27)*1.6,0,4)-vel)*min(1,dt*6)}
            else if r>5 {vel+=radial*dt*2}
        }
    } else if stabilize && idle {vel*=math.exp(-dt*3.5);if linalg.length(vel)<.01 {vel={}}}
}
matching:bool
previous_roll:[6]f32
rotate_axis :: proc(v,n:V,a:f32)->V {
    return v*math.cos(a)+linalg.cross(n,v)*math.sin(a)+n*linalg.dot(v,n)*(1-math.cos(a))
}

draw_shop :: proc(){
    rect(24,104,332,555,black)
    rect(24,104,332,38,PANEL)
    label(40,115,docked ? "WORKSHOP  /  J UNDOCK" : "EQUIPMENT  /  U CLOSE",cyan,1.8)
    label(285,115,fmt.tprintf("%d CR",credits),white,1.55)
    upgrade_row(164,"1","POWER WRENCH","2X TORQUE  /  WIDER ARC",WRENCH_COST,power)
    upgrade_row(225,"2","THRUSTERS","15 M/S  /  STRONGER BRAKES",JET_COST,boost)
    for installed,i in kit {
        upgrade_row(286+61*f32(i),fmt.tprintf("%d",3+i),names[i],benefits[i],prices[i],installed)
    }
    upgrade_feedback()
}
