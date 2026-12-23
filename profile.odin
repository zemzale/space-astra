package astra

// Versioned fixed-width checkpoint. Never persist pointers, active tool strokes
// or velocity. Resume the remaining jobs from a safe sector entry point.
Profile :: struct {
    version,sector,credits,mask,equipment,bonus,priority,seconds:i32,
    sensitivity,shake:i32,
    mapping:[len(ACTIONS)]i32,
}

checkpoint :: proc()->Profile {
    p:=Profile{version=1,sector=i32(sector),credits=i32(credits),bonus=i32(dispatch_paid),
        priority=i32(dispatch),seconds=dispatch==0 ? 0 : max(1,i32(dispatch_time)),sensitivity=i32(sensitivity),shake=i32(shake_enabled)}
    for b,i in bindings {p.mapping[i]=i32(b)}
    for b,i in done {if b {p.mask|=1<<uint(i)}}
    for b,i in kit {if b {p.equipment|=1<<uint(i)}}
    if power {p.equipment|=64}
    if boost {p.equipment|=128}
    return p
}

valid_profile :: proc(p:Profile)->bool {
    if p.version!=1 || p.sector<0 || p.sector>1_000_000 || p.credits<0 || p.credits>20_000_000 ||
       p.mask<0 || p.mask>=63 || p.equipment<0 || p.equipment>255 ||
       p.bonus<0 || p.bonus>p.sector+1 || p.priority<0 || p.priority>4 ||
       p.seconds<0 || p.seconds>210 || p.sensitivity<25 || p.sensitivity>250 || p.shake<0 || p.shake>1 {return false}
    seen:[128]bool
    for k in p.mapping {
        if k!=' ' && (k<'A' || k>'Z' || k=='P') {return false}
        if seen[k] {return false}
        seen[k]=true
    }
    return true
}

restore_profile :: proc(){
    defaults()
    p:=read_profile()
    if !valid_profile(p) {return}
    sector,credits,dispatch_paid=int(p.sector),int(p.credits),int(p.bonus)
    completed=sector*6
    if sector>0 {reset_dispatch()}
    for &b,i in done {
        b=p.mask&(1<<uint(i))!=0
        if b {completed+=1;release[i]= -20}
    }
    for &b,i in kit {b=p.equipment&(1<<uint(i))!=0}
    power,boost=p.equipment&64!=0,p.equipment&128!=0
    stabilize,light_on=kit[4],kit[2]
    if p.seconds>0 {dispatch,dispatch_time=int(p.priority),f32(p.seconds)}
    sensitivity,shake_enabled=int(p.sensitivity),p.shake==1
    for &b,i in bindings {b=u8(p.mapping[i])}
    saved=p
}

save_changes :: proc(){
    if sliding {return}
    p:=checkpoint()
    if p==saved {return}
    storage_failed= !write_profile(p)
    saved=p
}
