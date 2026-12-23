package astra
import "core:math"
import "core:fmt"
import "core:math/linalg"

rect :: proc(x,y,w,h:f32,c:V){
    for q in ([6]int{0,1,2,2,1,3}){
        emit({(x+w*f32(q&1))/(360*aspect)-1,1-(y+h*f32(q>>1))/360,0,1},c)
    }
}
alphabet :: "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-+/"
// Rajdhani SemiBold outlines, stored as two bytes per triangle vertex.
glyph_mesh := #load("hud.mesh",string)
offsets := [?]int{0,114,240,468,534,738,906,1170,1374,1434,1578,1752,1848,2058,2214,2286,2364,2478,2592,2946,3078,3222,3330,3534,3726,3858,4014,4086,4188,4434,4776,4878,5166,5262,5364,5538,5634,5694,5850,5922}
label :: proc(x,y:f32,msg:string,c:V,s:f32=2){
    for ch,i in msg {
        for letter,j in alphabet {
            if ch!=letter {continue}
            for k:=offsets[j]; k<offsets[j+1]; k+=2 {
                px:=x+s*(5.65*f32(i)+2.4+(f32(glyph_mesh[k])-128)/25)
                py:=y+s*(f32(glyph_mesh[k+1])-20)/21
                emit({px/(360*aspect)-1,1-py/360,0,1},c)
            }
        }
    }
}
centered :: proc(y:f32,msg:string,c:V){
    x:=360*aspect-f32(len(msg))*5.65
    rect(x-12,y-9,f32(len(msg))*11.3+24,32,black)
    label(x,y,msg,c)
}
layout_jobs :: [6]V{{0,0,13},{-16,3,24},{19,-3,28},{-24,-8,-14},{9,7,-23},{32,5,4}}
jobs:=layout_jobs
done:[6]bool
credits,completed,sector:int
power,boost:bool
notice:f32
message:string
burst:V
release:[6]f32
update :: proc(dt:f32){
    defer {taps={}}
    t+=dt
    for &openness,i in hatch {
        exposed:=service.open && service.coupled && service.job==i
        // Leave the restored circuit visible through retraction, then seal
        // the optics before the repaired satellite departs.
        if service.solved && i%2==0 && service.finish<=.84 {exposed=false}
        openness=clamp(openness+(exposed ? 1 : -1)*dt*1.32,0,1)
    }
    tucked+=((hauling() ? 1 : 0)-tucked)*(1-math.exp(-dt*7))
    notice-=dt
    aspect=f32(state.config.width)/f32(state.config.height)
    roll_suit(dt)
    eva_step(dt)
    for &a,i in previous_roll {a=roll(i)}
    if !boots && !matching && !docked {fly(dt)}
    upgrade_step(dt)
    // F is a toggle. A press that closes a job must not reopen it in this frame.
    inspect:=taps['F'] && !service.open
    if service.open {service_step(dt)}
    lighting.objects={}
    shadow_end=3
    eva_visible=false
    instance_counts={}
    count=0
    for v in ([3][2]f32{{-1,-1},{3,-1},{-1,3}}){
        emit({v.x,v.y,1,1},forward+(right*v.x*aspect+up*v.y)/1.65,-1-t)
    }
    cx:=360*aspect
    best,near:=-1,f32(1e8)
    for p,i in jobs {
        if done[i] {
            age:=t-release[i]
            if i%2==0 && age<12 {
                satellite(p+V{.3,1,.25}*(age*age*1.6),i,false,true)
            }
            continue
        }
        d:=linalg.length(pos-p)
        satellite(p,i,i%2==1)
        if d<near {near=d;best=i}
    }
    draw_orbit_props()
    if notice>0 {
        for i in 0..<38 {
            a:=f32(i)*2.4
            r:=(1.6-notice)*(.6+f32(i%7)*.4)
            model(burst+V{math.cos(a),math.sin(a),math.sin(a*7)}*r,a,t)
            box({},V{.018,.002,.002}*notice,i%2==0 ? V{1.22,.84,.54} : orange)
        }
    }
    if best<0 {
        sector+=1
        done={}
        jobs=layout_jobs
        for &p in jobs {p=pos+right*p.x+up*p.y+forward*p.z}
        reset_dispatch()
        return
    }
    ready:=near<=5
    if ready && !shop && !docked && inspect {start_service(best)}
    if service.gripping || service.retracting {work_wrench(&service)}
    else if service.stage==1 && service.progress>0 {
        driver:=service
        driver.selected=4
        driver.reach=smooth(service.progress*4)
        driver.angle=service.progress*TAU
        work_wrench(&driver,module_target(&service))
    } else {
        wrench_rest()
        pose_tool()
    }
    draw_suit()
    shadow_end=count
    visor(best,near)
    if service.open {draw_service();upgrade_feedback();return}
    for p,i in jobs {
        if done[i]{continue}
        v:=view(p-pos)
        x:=cx+594*v.x/max(.1,v.z)
        y:=360-594*v.y/max(.1,v.z)
        if v.z<=0 || x<45 || x>2*cx-45 || y<90 || y>590 {
            if i!=best {continue}
            if v.z<=0 {
                x=v.x<0 ? 52 : 2*cx-52
                y=360
            } else {
                x=clamp(x,52,2*cx-52)
                y=clamp(y,120,565)
            }
            for n in 0..<5 {
                sign:f32=1
                if x<cx {sign = -1}
                if y==120 || y==565 {
                    rect(x-2+f32(n)*sign*4,y+(y==120 ? -25 : 43)+abs(f32(n)-2)*(y==120 ? 4 : -4),4,4,white)
                } else {
                    rect(x+(48-abs(f32(n)-2)*4)*sign,y-4+f32(n)*4,4,4,white)
                }
            }
        } else {y=clamp(y-1160/v.z,92,590)}
        color:=i%2==0 ? cyan : orange
        if best==i {
            if radio_time>0 && y<145 && abs(x-cx)<245 {y=145}
            rect(x-39,y-8,78,27,black)
            label(x-29,y,fmt.tprintf("%dM",int(linalg.length(p-pos)+.5)),color)
        }
        rect(x-4,y+22,8,8,color)
    }
    rect(cx-2,358,4,4,white)
    rect(26,28,5,43,cyan)
    label(45,28,"ASTRA",white,3)
    label(45,59,fmt.tprintf("LOW EARTH ORBIT  /  %02d",sector+1),cyan,1.5)
    phase:="DAY"
    if lighting.orbit.sun.w< -.09 {phase="NIGHT"}
    else if lighting.orbit.sun.w<.09 {
        phase=lighting.orbit.sun.z>0 ? "DAWN" : "DUSK"
    }
    label(45,80,fmt.tprintf("420 KM  /  %s  /  %s %dX",phase,key_name('O'),rates[rate_index]),white,1.45)
    rect(cx*2-232,22,208,60,black)
    label(cx*2-216,32,fmt.tprintf("%d CR   %d DONE",credits,completed),white)
    motion_hud(cx*2-220,58)
    if shop || docked {draw_shop();return}
    if streak>=2 {label(38,142,fmt.tprintf("CLEAN STREAK  %d",streak),streak>=STREAK ? orange : cyan,1.55)}
    label(38,120,fmt.tprintf("%s EQUIP   %s HELP   P PAUSE",key_name('U'),key_name('H')),MUTED,1.55)
    if notice>0 && !ready {centered(488,message,cyan)}
    else if ready {
        centered(488,fmt.tprintf("%s  /  INSPECT %s %02d",key_name('F'),best%2==0 ? "HULL" : "WRECK",best+1),white)
    } else {
        centered(550,fmt.tprintf("AS-%02d  /  %s  /  %d M",best+1,best%2==0 ? "REPAIR" : "SALVAGE",int(near+.5)),best%2==0 ? cyan : orange)
    }
    upgrade_feedback()
    fade:=help ? f32(1) : 1-smooth((t-26)/6)
    if fade<=0 || (!help && completed>0) {return}
    if bubble>=0 {
        centered(cx>=480 ? 637 : 588,fmt.tprintf("%s/%s IN/OUT  %s/%s AROUND  %s/%s OVER",key_name('W'),key_name('S'),key_name('A'),key_name('D'),key_name(' '),key_name('C')),white*fade)
        if cx>=480 {centered(670,fmt.tprintf("RELEASE TO HOLD   %s/%s ROLL   %s INSPECT",key_name('Q'),key_name('E'),key_name('F')),cyan*fade)}
    } else if cx>=480 {
        centered(637,fmt.tprintf("%s%s%s%s THRUST   %s UP   %s DOWN   %s BRAKE",key_name('W'),key_name('A'),key_name('S'),key_name('D'),key_name(' '),key_name('C'),key_name('X')),white*fade)
        centered(670,fmt.tprintf("MOUSE LOOK   %s/%s ROLL   %s INSPECT",key_name('Q'),key_name('E'),key_name('F')),cyan*fade)
    } else {
        centered(588,fmt.tprintf("%s UP  %s DOWN  %s BRAKE",key_name(' '),key_name('C'),key_name('X')),white*fade)
    }
}
