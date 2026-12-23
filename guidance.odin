package astra

import "core:math"
import "core:math/linalg"
import "core:fmt"

// Predict travel along the approach axis with one pulse of reaction time.
// Each subsequent brake impulse reduces speed by a fixed amount.
stopping_distance :: proc(speed,closing:f32,upgraded:bool)->f32 {
    if speed<=0 || closing<=0 {return 0}
    dv:f32=upgraded ? 1.5 : .98
    n:=math.ceil(speed/dv)
    return PULSE_INTERVAL*closing*(n-dv*n*(n-1)/(2*speed))
}

approach_gauge :: proc(cx,d,closing:f32){
    if closing<.1 {return}
    stop:=stopping_distance(linalg.length(vel),closing,boost)
    room:=max(.01,d-2.2)
    fraction:=clamp(stop/room,0,1)
    color:=fraction>.65 ? orange : cyan
    arc({cx,360},22,2,math.PI*.25,math.PI*.5,MUTED,24)
    arc({cx,360},22,3,math.PI*.25,math.PI*.5*fraction,color,24)
    if stop>=room {
        centered(402,fmt.tprintf("%s  /  BRAKE NOW",key_name('X')),orange)
    } else if fraction>.4 {
        centered(402,fmt.tprintf("BRAKE IN %d M",int(math.ceil(room-stop))),color)
    }
}

// Ring follows the selected socket, rather than the centre of the screen.
highlight_part :: proc(point:V,radius:f32){
    v:=view(point-pos)
    if v.z<.08 {return}
    center:=UV{360*aspect,360}+UV{v.x,-v.y}*(594/v.z)
    r:=clamp(594*radius/v.z,14,92)
    for i in 0..<4 {
        arc(center,r,2.4,f32(i)*math.PI*.5-.31,.62,cyan,12)
    }
}

// A paint layer on the sliding cover. Local Y points out of the optical port.
cover_marks :: proc(i:int){
    color:=i%2==0 ? white : orange
    box({0,.833,.519},{.38,.009,.096},black,.Polymer)
    msg:=fmt.tprintf("AS-%02d",i+1)
    for ch,j in msg {
        for letter,n in alphabet {
            if ch!=letter {continue}
            for k:=offsets[n];k<offsets[n+1];k+=2 {
                x:=(5.65*f32(j)-14.125+2.4+(f32(glyph_mesh[k])-128)/25)*.011
                z:=.553-(f32(glyph_mesh[k+1])-20)/25*.011
                surface(origin+ay*.84+ax*x+az*z,ay,color,{x,z},.Ceramic)
            }
        }
    }
    box({0,.833,-.52},{.31,.009,.096},black,.Polymer)
    for j in -2..=2 {
        x:=f32(j)*.047
        for uv in ([6]UV{{0,0},{1,0},{0,1},{0,1},{1,0},{1,1}}) {
            v:=V{x+.024*uv.x+.032*uv.y,.839,-.559+.076*uv.y}
            surface(origin+ax*v.x+ay*v.y+az*v.z,ay,orange,uv,.Ceramic)
        }
    }
}

// Keep the next step visible without giving away the wiring solution.
objective :: proc(s:^Service) {
    if s.solved {return}
    text:string
    if !s.coupled {
        text=feed_site(s.job)==2 ? "RESTORE AFT POWER" : "RESTORE HULL POWER"
    } else if s.stage>0 {
        text=tasks[s.stage]
    } else if s.job%2!=0 {
        text=fmt.tprintf("FREE CLAMP %d OF 3",min(3,s.clamps+1))
    } else if !s.live[3] {
        text="POWER THE IN RELAY"
    } else if s.live[5] {
        text="TURN EXIT TOWARD OUT"
    } else {
        text="ROUTE CYAN TO OUT"
    }
    label(41,104,fmt.tprintf("AS-%02d  /  %s",s.job+1,text),cyan,1.52)
}
