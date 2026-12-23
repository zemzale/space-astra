package astra
import "core:math"
import "core:fmt"
import "core:math/linalg"

tasks := [7]string{"","UNSCREW ACCESS PANEL","EXTRACT DAMAGED CORE","INSERT NEW CORE","PICK UP CABLE","CONNECT CABLE","RECOVER FLIGHT RECORDER"}
points := [7]UV{{},{0,.16},{},{},{-.35,-.24},{.35,-.24},{}}
Float_Part :: struct {p,v:V, born:f32, kind:int}
parts:[16]Float_Part
part_index:int
eject :: proc(p,v:V,kind:int){
    parts[part_index]={p,v,t,kind}
    part_index=(part_index+1)%len(parts)
}
module_target :: proc(s:^Service)->V {
    return work_point(mount(s.job),points[s.stage],1.09)
}
module_ready :: proc(s:^Service)->bool {
    d:=module_target(s)-pos
    return hatch[s.job]>=.99 && linalg.length(d)<REACH && linalg.length(vel)<=GRIP_SPEED &&
           linalg.dot(forward,mount(s.job).z)< -.46 && linalg.dot(d,forward)>0 &&
           linalg.length(linalg.cross(d,forward))<.135
}
module_step :: proc(s:^Service,dt:f32){
    s.selected= -1
    if !module_ready(s) || !pressed('R') {
        s.progress=max(0,s.progress-dt*2)
        return
    }
    vel={}
    old:=s.progress
    s.progress+=dt*(kit[5] ? 2.4 : 1.2)
    if s.stage==1 && int(old*4)!=int(s.progress*4) {play_cue(.Ratchet)}
    if s.progress<1 {return}
    f:=mount(s.job)
    if s.stage<=2 {
        eject(f.p+f.z*1.35,(s.stage==1 ? f.x : -f.x)*.58+f.y*.35+f.z*.22,s.stage)
    }
    s.progress=0
    if s.stage==6 {s.stage=0;recorder=true} else {s.stage=(s.stage+1)%6}
    play_cue(.Link)
}
core_mesh :: proc(good:bool){
    box({},{.32,.14,.24},steel)
    for k in -2..=2 {box({f32(k)*.053,.075,0},{.027,.023,.19},good ? cyan : orange)}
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
    box({0,.91,0},{.88,.17,.81},black,.Polymer)
    box({0,.999,0},{.4,.02,.31},steel)
    p:=smooth(s.progress)
    if s.stage==1 {
        box({0,1.04,0},{.86,.075,.79},white,.Ceramic)
        box({0,1.083,0},{.6,.01,.04},gold)
        fixture(f,points[1],-p*TAU)
        drum(1.075,.064,.045+.06*p,orange,n=6)
        return
    }
    if s.stage<=3 {
        progress:=s.stage==2 ? p : 1-p
        origin+=ay*(1.07+.39*progress)+ax*(s.stage==3 ? .28*progress : 0)
        core_mesh(s.stage==3)
    }
    for k in 4..=5 {
        fixture(f,points[k],0)
        drum(.997,.064,.081,k==5 ? orange : steel,n=12)
    }
    end:=work_point(f,points[4],1.1)
    if s.stage==5 {end=pos+forward*.68-right*.15-up*.11
        end+=(module_target(s)-end)*p}
    cable(work_point(f,{-.4,.26},1.06),end,-f.y*.12+f.z*.12,gold,.024)
}
module_hud :: proc(s:^Service){
    cx:=360*aspect
    arc({cx,360},8,2,0,TAU,white)
    if hatch[s.job]<.99 {centered(628,"BAY OPENING",cyan);return}
    marker(module_target(s),"",orange)
    centered(625,tasks[s.stage],orange)
    if module_ready(s) {
        highlight_part(module_target(s),.10)
        centered(667,fmt.tprintf("HOLD %s  /  %s",key_name('R'),kit[5] ? "BELT TOOL" : "SERVICE"),cyan)
        arc({cx,360},22,4,-1.57,TAU*s.progress,cyan)
    } else {centered(667,"FACE FRONT BAY  /  AIM AT RING  /  HOLD STILL",white)}
}
