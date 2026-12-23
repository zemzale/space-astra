package astra
import "core:math"
import "core:fmt"
import "core:math/linalg"

// Steady Hands. The core and the cable plug have mass. The glove drags them
// on a spring, and an open hand leaves them drifting inside the slot.
tasks := [7]string{"","UNSCREW ACCESS PANEL","GUIDE THE DAMAGED CORE OUT","GUIDE THE NEW CORE IN","GRAB THE LOOSE CABLE","EASE THE PLUG INTO THE SOCKET","RECOVER FLIGHT RECORDER"}
Float_Part :: struct {p,v:V, born:f32, kind:int}
parts:[16]Float_Part
part_index:int
eject :: proc(p,v:V,kind:int){
    parts[part_index]={p,v,t,kind}
    part_index=(part_index+1)%len(parts)
}

CORE_RADIUS :: .05
Slot :: struct {p:[6]UV, n:int}
// Seat first, exit last. Parallel legs stay at least .24 m apart.
slots := [6]Slot{
    {{{-.27,-.17},{.12,-.17},{.12,.27},{},{},{}},3},
    {{{-.28,-.04},{0,-.04},{.28,.22},{},{},{}},3},
    {{{-.28,-.2},{0,-.2},{0,.14},{.3,.14},{},{}},4},
    {{{-.26,.2},{-.26,-.14},{.08,-.14},{.3,.2},{},{}},4},
    {{{-.3,.2},{-.3,-.2},{0,-.2},{0,.2},{.3,.2},{}},5},
    {{{-.28,-.25},{.27,-.25},{.27,.01},{-.22,.01},{-.22,.27},{.3,.27}},6},
}
make_slot :: proc(s:^Service,seed:u32){
    rng:=seed
    tier:=min(level(),2)
    s.slot=slots[tier*2+dice(&rng,2)]
    flip:=UV{dice(&rng,2)==0 ? 1 : -1,dice(&rng,2)==0 ? 1 : -1}
    for &p in s.slot.p {p*=flip}
    // Every seat is on the left before flipping. Keep the cable clear of it.
    s.socket={-.02,.14}*flip
    s.home={.33,-.2}*flip
    s.anchor={.42,-.32}*flip
    s.gates=max(0,min(level()-1,2))
}
slot_half :: proc()->f32 {return .105-.006*f32(level())}
scrape_limit :: proc()->int {return 3-min(level(),2)}

slot_nearest :: proc(slot:^Slot,p:UV)->(best:UV){
    near:f32=1e6
    for i in 1..<slot.n {
        a,b:=slot.p[i-1],slot.p[i]
        d:=b-a
        q:=a+d*clamp(linalg.dot(p-a,d)/linalg.dot(d,d),0,1)
        if linalg.length(p-q)<near {near=linalg.length(p-q);best=q}
    }
    return
}
// Live wires cross the middle of the bends. They hum before they arc.
gate :: proc(s:^Service,k:int)->(a,b:UV,phase:f32) {
    i:=1+k*2
    a,b=s.slot.p[i],s.slot.p[i+1]
    phase=s.clock*.42+.5*f32(k)
    phase-=math.floor(phase)
    return
}
GATE_LIVE :: .42

module_point :: proc(s:^Service)->UV {
    switch s.stage {
    case 1:return {0,.16}
    case 2..=5:return s.body
    }
    return {}
}
hauling :: proc()->bool {return service.open && service.coupled && service.stage>=2 && service.stage<=5}
module_target :: proc(s:^Service)->V {
    return work_point(mount(s.job),module_point(s),1.09)
}
module_ready :: proc(s:^Service)->bool {
    d:=module_target(s)-pos
    return hatch[s.job]>=.99 && linalg.length(d)<REACH && linalg.length(vel)<=GRIP_SPEED &&
           linalg.dot(forward,mount(s.job).z)< -.46 && linalg.dot(d,forward)>0 &&
           linalg.length(linalg.cross(d,forward))<.135
}
enter_stage :: proc(s:^Service,stage:int){
    s.stage=stage
    s.progress=0
    s.holding=false
    s.drift={}
    s.hand={}
    switch stage {
    case 2:s.body=s.slot.p[0]
    case 3:s.body=s.slot.p[s.slot.n-1]
    case 4:s.body=s.home
    }
    if stage!=2 {play_cue(.Link)}
}
scrape :: proc(s:^Service){
    if s.numb>0 {return}
    s.numb=.7
    s.scrapes+=1
    s.flash=.4
    s.hit=false
    impact=.18
    play_cue(.Contact)
}

module_step :: proc(s:^Service,dt:f32){
    s.selected= -1
    s.numb=max(0,s.numb-dt)
    s.ready=module_ready(s)
    if hauling() {haul_step(s,dt);return}
    if !s.ready || !(pressed('R') || pressed(MOUSE)) {
        s.progress=max(0,s.progress-dt*2)
        return
    }
    vel={}
    old:=s.progress
    s.progress+=dt*(kit[5] ? 2.4 : 1.2)
    if s.stage==1 && int(old*4)!=int(s.progress*4) {play_cue(.Ratchet)}
    if s.progress<1 {return}
    if s.stage==6 {recorder=true;enter_stage(s,0);return}
    f:=mount(s.job)
    eject(f.p+f.z*1.35,f.x*.58+f.y*.35+f.z*.22,1)
    play_cue(.Link)
    enter_stage(s,2)
}

haul_step :: proc(s:^Service,dt:f32){
    if hatch[s.job]<.99 {return}
    if !s.holding && s.ready && grip_pressed() {
        s.holding=true
        s.hand=s.body
        vel={}
        if s.stage==4 {s.stage=5}
        play_cue(.Turn)
    } else if s.holding && !keys[MOUSE] && !keys['R'] {s.holding=false}
    s.progress=clamp(s.progress+(s.holding ? dt : -dt)*2,0,.34)
    f:=mount(s.job)
    if s.holding {
        // Ease the visor onto the board so both ends stay in sight.
        look_at:=view(work_point(f,{},1)-pos)
        turn:=1-math.exp(-dt*5)
        rotate_suit(math.atan2(look_at.x,look_at.z)*turn,math.atan2(look_at.y,linalg.length(look_at.xz))*turn,0)
        // Move across the visor, whatever way up the player floats.
        keyed:=UV{f32(int(keys['D']))-f32(int(keys['A'])),f32(int(keys['W']))-f32(int(keys['S']))}*(.34*dt)
        gain:=f32(sensitivity)*.000015
        w:=right*(s.nudge.x*gain+keyed.x)+up*(keyed.y-s.nudge.y*gain)
        s.hand+={linalg.dot(w,f.x),linalg.dot(w,f.y)}
        lead:=s.hand-s.body
        if linalg.length(lead)>.15 {s.hand=s.body+linalg.normalize(lead)*.15}
    }
    s.nudge={}
    d:=f32(level())
    // The belt tool damps the wobble.
    damping:f32=kit[5] ? 17 : 8.5
    clear:=slot_half()-CORE_RADIUS
    steps:=max(1,int(math.ceil(dt/.004)))
    h:=dt/f32(steps)
    for _ in 0..<steps {
        accel:= -s.drift*.6
        if s.holding {accel=(s.hand-s.body)*90-s.drift*damping}
        if s.stage>=4 {
            sway:=UV{math.sin(s.clock*1.9),math.cos(s.clock*2.7)}
            if s.holding {
                // A stiff cable tugs home and shivers.
                accel+=(s.anchor-s.body)*(5+d)+sway*(.7+.35*d)
            } else {accel+=(s.home+sway*.035-s.body)*7-s.drift*2}
        }
        s.drift+=accel*h
        s.body+=s.drift*h
        if s.stage<=3 {
            q:=slot_nearest(&s.slot,s.body)
            off:=s.body-q
            r:=linalg.length(off)
            if r>clear {
                n:=off/r
                hit:=linalg.dot(s.drift,n)
                s.body=q+n*clear
                if hit>0 {s.drift-=n*hit*1.4}
                if hit>.34-.04*d {scrape(s)}
            }
            for k in 0..<s.gates {
                a,b,phase:=gate(s,k)
                axis:=linalg.normalize(b-a)
                along:=linalg.dot(s.body-(a+b)*.5,axis)
                across:=linalg.length(s.body-(a+b)*.5-axis*along)
                if phase<GATE_LIVE && abs(along)<CORE_RADIUS+.012 && across<.1 {
                    side:f32=along<0 ? -1 : 1
                    s.body+=axis*side*(CORE_RADIUS+.013-abs(along))
                    s.drift=axis*side*.45
                    s.hand=s.body
                    scrape(s)
                }
            }
        }
        speed:=linalg.length(s.drift)
        switch s.stage {
        case 2:
            if linalg.length(s.body-s.slot.p[s.slot.n-1])<.035 {
                eject(work_point(f,s.body,1.2),f.x*s.drift.x+f.y*s.drift.y+f.z*.4,2)
                enter_stage(s,3)
                return
            }
        case 3:
            if linalg.length(s.body-s.slot.p[0])<.03 && speed<.6 {enter_stage(s,4);return}
        case 5:
            off:=s.body-s.socket
            r:=linalg.length(off)
            if r<.04 {
                if speed<.5-.04*d {enter_stage(s,0);return}
                // Too fast. The plug skips off the rim.
                n:=r>.001 ? off/r : UV{0,1}
                s.body=s.socket+n*.045
                s.drift=n*.35
                s.hand=s.body
                scrape(s)
            }
        }
    }
}

core_mesh :: proc(good:bool){
    drum(-.04,CORE_RADIUS,.085,steel,n=16)
    for k in 0..<3 {drum(-.022+.024*f32(k),CORE_RADIUS+.004,.01,good ? cyan : orange,n=16)}
    drum(.045,.022,.02,black,n=10)
}
strip :: proc(f:Frame,a,b:UV,width,z,height:f32,c:V){
    d:=b-a
    fixture(f,(a+b)*.5,math.atan2(d.y,d.x))
    box({0,z,0},{linalg.length(d),height,width},c)
}
slot_mesh :: proc(s:^Service,f:Frame){
    hurt:=s.flash>0 && !s.hit
    // Draw every rim below every floor, so the bends join cleanly.
    for layer in 0..<2 {
        w:=slot_half()+(layer==0 ? f32(.014) : 0)
        z:f32=layer==0 ? 1.001 : 1.008
        c:=layer==0 ? (hurt ? FAULT*1.8 : steel) : V{.03,.05,.08}
        for i in 0..<s.slot.n {
            if i>0 {strip(f,s.slot.p[i-1],s.slot.p[i],w*2,z,.006,c)}
            fixture(f,s.slot.p[i],0)
            drum(z-.003,w,.006,c,n=24)
        }
    }
    finish:=s.stage==2 ? s.slot.p[s.slot.n-1] : s.slot.p[0]
    fixture(f,finish,0)
    for j in 0..<12 {
        if (j+int(t*8))%3!=0 {paint_tick(f,finish,TAU*f32(j)/12,CORE_RADIUS+.018,.012,.016,1.014,cyan)}
    }
    for k in 0..<s.gates {
        a,b,phase:=gate(s,k)
        axis:=linalg.normalize(b-a)
        side:=UV{-axis.y,axis.x}*(slot_half()+.014)
        mid:=(a+b)*.5
        live:=phase<GATE_LIVE
        warm:=phase>.8 && math.sin(t*40)>0
        for sign in ([2]f32{-1,1}) {
            fixture(f,mid+side*sign,0)
            drum(1.0,.02,.06,live || warm ? V{2.4,.9,.3} : steel,n=10)
        }
        if !live {continue}
        prev:=mid-side
        for j in 1..=7 {
            next:=mid+side*(f32(j)/3.5-1)
            if j<7 {next+=axis*(.017*math.sin(t*61+f32(j)*4.1))}
            rod(work_point(f,prev,1.045),work_point(f,next,1.045),.007,V{2.6,1.5,.6})
            prev=next
        }
    }
}
module_mesh :: proc(s:^Service){
    f:=mount(s.job)
    fixture(f,{},0)
    if s.stage==6 {
        box({0,.92,0},{.58,.16,.44},black)
        origin+=ay*(1.04+smooth(s.progress)*.32)
        box({},{.41,.13,.26},gold)
        box({0,.07,0},{.34,.016,.045},orange)
        for side in ([2]f32{-1,1}) {box({side*.15,.073,0},{.042,.016,.26},white)}
        return
    }
    box({0,.91,0},{.94,.17,.86},black,.Polymer)
    if s.stage==1 {
        p:=smooth(s.progress)
        box({0,1.04,0},{.86,.075,.79},white,.Ceramic)
        box({0,1.083,0},{.6,.01,.04},gold)
        fixture(f,{0,.16},-p*TAU)
        drum(1.075,.064,.045+.06*p,orange,n=6)
        return
    }
    lift:f32=s.holding ? 1.075 : 1.06
    if s.stage<=3 {
        slot_mesh(s,f)
        fixture(f,s.body,s.clock*.3)
        origin+=ay*lift
        core_mesh(s.stage==3)
    } else {
        fixture(f,s.slot.p[0],0)
        origin+=ay*1.05
        core_mesh(true)
        fixture(f,s.socket,0)
        drum(.997,.064,.05,orange,n=16)
        drum(1.043,.045,.008,black,n=16)
        fixture(f,s.anchor,0)
        drum(.997,.04,.07,steel,n=12)
        plug:=work_point(f,s.body,lift+.03)
        cable(work_point(f,s.anchor,1.06),plug,f.z*.16-f.y*.05,V{1.01,.4,.09},.02)
        fixture(f,s.body,0)
        origin+=ay*lift
        drum(-.02,.036,.075,white,n=14)
        drum(-.045,.024,.03,cyan,n=12)
    }
    if s.flash>0 && !s.hit {
        age:=.4-s.flash
        for j in 0..<12 {
            a:=f32(j)*2.4
            fixture(f,s.body,a)
            box({.05+age*(.5+.1*f32(j%4)),1.06+age*(.3+.12*f32(j%5)),0},{.05*(1-age*2),.006,.005},V{3.1,1.1,.2})
        }
    }
}
module_hud :: proc(s:^Service){
    cx:=360*aspect
    if s.stage<6 {
        limit:=scrape_limit()
        for i in 0..<limit {rect(41+f32(i)*24,88,19,5,i<s.scrapes ? FAULT : cyan)}
        label(47+f32(limit)*24,85,s.scrapes>limit ? "BONUS LOST" : "SCRAPES LEFT",s.scrapes>limit ? FAULT : MUTED,1.5)
    }
    if hatch[s.job]<.99 {centered(628,"BAY OPENING",cyan);return}
    if s.holding {
        switch s.stage {
        case 2,3:centered(644,s.gates>0 ? "MOVE SLOWLY  /  WAIT FOR THE SPARKS TO STOP" : "MOVE SLOWLY  /  STAY OFF THE WALLS",orange)
        case 5:
            slow:=linalg.length(s.drift)<.5-.04*f32(level())
            centered(644,slow ? "EASE IT IN" : "TOO FAST",slow ? cyan : FAULT)
        }
        return
    }
    arc({cx,360},8,2,0,TAU,s.ready ? orange : white)
    marker(module_target(s),"",orange)
    centered(625,tasks[s.stage],orange)
    if module_ready(s) {
        highlight_part(module_target(s),.10)
        hold:=fmt.tprintf("HOLD LMB OR %s",key_name('R'))
        centered(667,hauling() ? fmt.tprintf("%s  /  THEN MOVE THE MOUSE",hold) : hold,cyan)
        if !hauling() {arc({cx,360},22,4,-1.57,TAU*s.progress,cyan)}
    } else {centered(667,"FACE FRONT BAY  /  AIM AT RING  /  HOLD STILL",white)}
}
