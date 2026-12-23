package astra

import "core:math"
import "core:math/linalg"
import "core:fmt"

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
    } else {
        reached:=0
        for out in s.outs[:s.out_count] {reached+=int(s.live[out])}
        text=s.out_count==2 ? "ROUTE CYAN TO BOTH OUTPUTS" : "ROUTE CYAN TO OUT"
        if reached==s.out_count {text=s.complete ? "CIRCUIT COMPLETE" : "TURN EXIT TOWARD OUT"}
    }
    label(41,104,fmt.tprintf("AS-%02d  /  %s",s.job+1,text),cyan,1.52)
}
