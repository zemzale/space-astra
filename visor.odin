package astra
import "core:fmt"
import "core:math"
import "core:math/linalg"

marker :: proc(p:V,msg:string,c:V){
    v:=view(p-pos)
    cx:=360*aspect
    xy:=UV{v.x,-v.y}*594/max(.1,v.z)
    if v.z<=0 {xy.x=v.x<0 ? -2*cx : 2*cx}
    scale:=max(1,max(abs(xy.x)/max(10,cx-82),abs(xy.y)/213))
    center:=UV{cx,360}+xy/scale
    arc(center,15,2,0,TAU,c,24)
    if scale>1 {arc(center,6,6,0,TAU,c,12)}
    if len(msg)>0 {
        x:=center.x-f32(len(msg))*4
        rect(x-5,center.y+18,f32(len(msg))*8+10,20,black)
        label(x,center.y+22,msg,c,1.42)
    }
}
visor :: proc(best:int,d:f32){
    cx:=360*aspect
    if impact>0 || (service.open && !service.coupled && math.sin(t*7)>.91) {
        for side in ([2]f32{-1,1}) {
            for j in 0..<4 {
                rect(cx+side*(cx-44+f32(j)*4),310+f32(j)*28+impact*16,15,2,impact>0 ? FAULT : orange)
            }
        }
    }
    if radio_time>0 {centered(109,radio_text,cyan)}
    if dispatch>0 {
        j:=dispatch_job[dispatch]
        if !service.open || service.job!=j {marker(jobs[j],fmt.tprintf("SOS %d S",int(dispatch_time)),orange)}
        else {centered(193,fmt.tprintf("%s  /  %d S",calls[dispatch],int(dispatch_time)),orange)}
    }
    if boots {centered(511,"B  /  RELEASE MAG BOOTS",cyan)}
    else if tethered {centered(518,"T  /  RELEASE TETHER",orange)}
    if service.open && dispatch==2 && service.job==3 && !boots {
        centered(556,matching ? "MATCHED  /  KEEP HOLDING M" : "WITHIN 3 M  /  HOLD M TO MATCH ROLL",cyan)
    }
    if service.open {best_job:=service.job
        if scan && !service.solved {
            f:=tool_frame(&service)
            point:=f.p+f.z*BOLT_Z
            if best_job%2==1 {point=work_point(f,socket(false,service.clamps),BOLT_Z)}
            if service.stage==0 || !service.coupled {marker(point,"SCAN",cyan)}
        }
        if completed>0 && !help && !service.gripping {label(40,126,"H  /  HELP",MUTED,1.5)}
    } else if !shop && !docked {
        r:=linalg.length(pos-dock)
        if r<4 {centered(441,"J  /  DOCK AT WORKSHOP",cyan)}
        else {marker(dock,fmt.tprintf("BASE %d M",int(r)),dispatch_paid>0 ? orange : MUTED)}
        if best>=0 && d<40 {
            closing:=linalg.dot(vel,(jobs[best]-pos)/max(d,.001))
            stop:=linalg.length(vel)*PULSE_INTERVAL*(1+linalg.length(vel)/(2*(boost ? 1.5 : .98)))
            warn:=closing>.55 && d-2.2<stop
            label(cx*2-231,98,fmt.tprintf("CLOSING %d CM/S",int(closing*100)),warn ? orange : white,1.68)
            if warn {centered(402,"SHIFT  /  BRAKE NOW",orange)}
        }
        if help {centered(210,"B BOOTS / V SCAN / L LIGHT / T TETHER / G STABILIZE",cyan)}
    }
    if service.reach<.01 && service.stage==0 {
        v:=view(wrist-pos)-V{0,0,.079}
        if v.z>.2 {
            x,y:=cx+594*v.x/v.z,360-594*v.y/v.z
            label(x-46,y-16,fmt.tprintf("%d CR / %d",credits,completed),cyan,1.85)
        }
    }
    flags:=[5]bool{boots,scan,light_on,tethered,stabilize}
    modes:=[5]string{"MAG","SCAN","LAMP","LINE","AUTO"}
    for active,i in flags {if active {label(cx*2-103,138+20*f32(i),modes[i],cyan,1.55)}}
}
