package astra
import "core:math"
import "core:math/linalg"

rod :: proc(a,b:V,width:f32,c:V,mat:Material=.Polymer){
    span:=b-a
    d:=linalg.length(span)
    if d<.0001 {return}
    held=false
    origin=(a+b)*.5
    ay=span/d
    axis:=abs(ay.y)<.9 ? V{0,1,0} : V{1,0,0}
    ax=linalg.normalize(linalg.cross(axis,ay))
    az=linalg.cross(ax,ay)
    box({},{width,d+.002,width},c,mat)
}
cable :: proc(a,b,bend,color:V,width:f32){
    prev:=a
    for i in 1..=16 {
        u:=f32(i)/16
        p:=a+(b-a)*u+bend*math.sin(math.PI*u)
        rod(prev,p,width,color)
        prev=p
    }
}
draw_orbit_props :: proc(){
    model(dock,0,0)
    place_here(.Station)
    cable(dock+V{1,1,0},dock+V{2.6,.75,.3},{0,.8,.42},gold,.042)
    for part in parts {
        age:=t-part.born
        if part.kind==0 || age>30 {continue}
        model(part.p+part.v*age,age*.57,age*.32)
        if part.kind==1 {box({},{.86,.075,.79},white)}
        if part.kind==2 {core_mesh(false)}
        if part.kind==3 {place_here(.Array)}
    }
    for i in 0..<24 {
        a:=f32(i)*2.399
        p:=dock+V{math.cos(a)*20,math.sin(a*3)*9,math.sin(a)*22}+V{.8,1,.4}*math.sin(t*.09+a)
        model(p,a+t*.16,a)
        box({},{.12,.025,.085},i%3==0 ? gold : steel,.Foil)
        if i%7==0 {cable(p,p+ax*.85,ay*.24,black,.023)}
    }
    // A distant crossing on a different orbital track.
    pass:=math.mod(t+17,115)
    model(dock+V{(pass-25)*4.5,13-pass*.13,82},.6,.42)
    place_here(.Bus)
    for side in ([2]f32{-1,1}) {
        for j in 0..<3 {
            place(.Array,origin+ax*side*(1.84+1.23*f32(j)),ax*side,ay*side,az)
        }
    }
    if service.open && service.job%2==1 {draw_salvage(&service)}
    if dispatch==1 && !recorder {
        model(jobs[5],0,0)
        box({0,1.65,0},{.21,.2,.21},math.sin(t*7)>0 ? orange : steel)
    }
    if tethered {
        start:=pos-right*.33-up*.4+forward*.32
        d:=pos-jobs[rope]
        end:=jobs[rope]+linalg.normalize(d)*.96
        cable(start,end,up*(-.23+.065*math.sin(t*2))+right*.14,gold,.021)
    }
}
neck:f32
wrist:V
draw_suit :: proc(){
    down:=forward*math.sin(neck)-up*math.cos(neck)
    front:=forward*math.cos(neck)+up*math.sin(neck)
    if neck>.55 {
        for side in ([2]f32{-1,1}) {
            // The visor sits forward of the waist. Keep the hip joint below its rim.
            hip:=pos+down*.62-front*.29+right*(side*.158)
            knee:=hip+down*.47+front*(.24+.04*math.sin(t*1.4+side))+right*(side*.093)
            foot:=knee+down*.47+front*.08+right*(side*.12)
            suit_span(.Leg,hip,knee,1.04)
            suit_span(.Leg,knee,foot,.94)
            place(.Boot,foot,right,-down,front)
            origin=foot
            ax,ay,az=right,-down,front
            box({0,-.061,.259},{.154,.017,.007},boots ? cyan : gold)
            if kit[5] {rod(hip+front*.13,hip+front*.13+down*.15,.105,gold)}
        }
    }
    k:=smooth(service.reach)
    home:=pos+world_dir(V{-.39,-.215-.3*tucked+.009*math.sin(t*1.3),.8}+glove_lag())
    target:=home
    if service.gripping || service.retracting {
        f:=tool_frame(&service)
        target=work_point(f,tool_point(&service,service.selected),.97)-right*.32-up*.14
    } else if service.stage>0 && service.coupled {
        k=smooth(min(1,service.progress*3))
        target=module_target(&service)-right*.086
        if hauling() {target=home+up*.1+forward*.06}
    }
    palm:=home+(target-home)*k
    elbow:=pos-right*.48-up*.62+forward*.36
    wrist=palm-up*.106-forward*.042
    // End the sleeve under the cuff so it stays clear of the display.
    suit_span(.Sleeve,elbow,wrist-up*.068+forward*.028,.89)
    held=false
    origin=palm
    ax,ay,az=right,up,forward
    pose_glove(k)
    if hauling() && service.holding {
        // A slim telescoping grabber keeps the hand clear of the slot.
        tip:=module_target(&service)
        base:=palm+up*.03+forward*.05
        elbow_joint:=base+(tip-base)*.45
        rod(base,elbow_joint,.026,steel,.Alloy)
        rod(elbow_joint,tip,.013,white,.Chrome)
    }
    if kit[5] && service.stage>0 && service.coupled {
        // The belt driver uses a telescoping head. Cable jobs use split jaws.
        origin=palm+right*.08
        box({},{.064,.09,.135},steel)
        if service.stage==4 || service.stage==5 {
            for side in ([2]f32{-1,1}) {
                box({side*(.033-k*.019),.025,.103},{.013,.028,.096},gold)
            }
        } else {
            box({0,.025,.089},{.024,.024,.094},black)
            box({0,.025,.141},{.029,.029,.022},cyan)
        }
    }
    origin=wrist
    place_here(.Watch)
    for j in 0..<7 {
        box({-.066+.022*f32(j),-.022,-.079},{.015,.009,.006},f32(j)<linalg.length(vel)*.9 ? orange : cyan)
    }
}

