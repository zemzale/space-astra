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
    drum(-1.5,1.16,3,white,n=32,finish=.Ceramic)
    for sign in ([2]f32{-1,1}) {
        drum(sign*1.29,1.22,.16,gold)
        box({sign*2.7,0,0},{3.6,.15,.15},steel)
        for k in -1..=1 {
            box({sign*3.1,f32(k)*1.12,0},{3.45,1.08,.085},{.025,.06,.24},.Cell)
        }
        box({sign*.76,0,sign*.91},{.16,1.92,.17},cyan)
    }
    ay,az=az,-ay
    drum(1,.83,.26,steel)
    drum(1.26,.66,.05,black)
    drum(1.31,.53,.04,cyan)
    drum(1.35,.48,.06,steel)
    cable(dock+V{1,1,0},dock+V{2.6,.75,.3},{0,.8,.42},gold,.042)
    for part in parts {
        age:=t-part.born
        if part.kind==0 || age>30 {continue}
        model(part.p+part.v*age,age*.57,age*.32)
        if part.kind==1 {box({},{.86,.075,.79},white)}
        if part.kind==2 {core_mesh(false)}
        if part.kind==3 {box({},{1.19,1.55,.032},{.021,.067,.19},.Cell)}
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
    box({},{2,2,2},white)
    for side in ([2]f32{-1,1}) {box({side*4,0,0},{6,2,.1},{.04,.09,.24},.Cell)}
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
            hip:=pos+down*.62+right*(side*.158)
            knee:=hip+down*.47+front*(.18+.04*math.sin(t*1.4+side))
            foot:=knee+down*.47-front*.13
            rod(hip,knee,.236,white,.Suit)
            rod(knee,foot,.204,white,.Suit)
            rod(knee-down*.08,knee+down*.08,.246,steel)
            rod(foot-front*.09,foot+front*.24,.215,black)
            rod(foot-down*.13,foot-down*.085,.222,boots ? cyan : gold)
            if kit[5] {rod(hip+front*.13,hip+front*.13+down*.15,.105,gold)}
        }
    }
    k:=smooth(service.reach)
    home:=pos+world_dir(V{-.39,-.215+.009*math.sin(t*1.3),.8}+glove_lag())
    target:=home
    if service.gripping || service.retracting {
        f:=tool_frame(&service)
        target=work_point(f,tool_point(&service,service.selected),.97)-right*.32-up*.14
    } else if service.stage>0 && service.coupled {
        k=smooth(min(1,service.progress*3))
        target=module_target(&service)-right*.086
        if service.stage==5 {home=pos+forward*.68-right*.15-up*.11}
    }
    palm:=home+(target-home)*k
    elbow:=pos-right*.48-up*.62+forward*.36
    wrist=palm-up*.106-forward*.042
    rod(elbow,wrist,.153,white,.Suit)
    held=false
    origin=palm
    ax,ay,az=right,up,forward
    box({},{.137,.135,.078},white,.Suit)
    for j in 0..<4 {
        x:=f32(j)*.032-.05
        box({x,.078,0},{.029,.056,.046},white,.Suit)
        box({x,.116-k*.012,.019+k*.016},{.028,.04,.043},steel,.Polymer)
    }
    box({.075,.012,.02},{.045,.078,.054},white,.Suit)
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
    box({},{.202,.106,.133},steel)
    box({0,0,-.071},{.175,.083,.012},black)
    for j in 0..<7 {
        box({-.066+.022*f32(j),-.022,-.079},{.015,.009,.006},f32(j)<linalg.length(vel)*.9 ? orange : cyan)
    }
}

