#+build !js
package astra
import "core:testing"
import "core:math"
import "core:math/linalg"

// Search all simple paths, independent of the generator's chosen route.
solve :: proc(board:[9]int,cell,entry,visited,budget:int,answer:^[9]int)->bool{
    if visited&(1<<uint(cell))!=0 {return false}
    mask:=board[cell]
    for turns in 0..<4 {
        if turns>budget {break}
        if mask&entry!=0 {
            answer[cell]=turns
            exit:=mask&~entry
            if exit==EAST && cell==5 {return true}
            next:=cell
            if exit==EAST && cell%3!=2 {next+=1}
            if exit==WEST && cell%3!=0 {next-=1}
            if exit==NORTH && cell>=3 {next-=3}
            if exit==SOUTH && cell<6 {next+=3}
            if next!=cell && solve(board,next,port(cell-next),visited|(1<<uint(cell)),budget-turns,answer) {
                return true
            }
            answer[cell]=0
        }
        mask=turn_tile(mask)
    }
    return false
}

@(test)
boards :: proc(test:^testing.T){
    for seed in 0..<72 {
        for assist in ([2]bool{false,true}){
            s:Service
            wiring(&s,seed,assist)
            testing.expect(test,!energize(&s))
            moves:[9]int
            testing.expect(test,solve(s.tiles,3,WEST,0,s.par,&moves))
            for n,i in moves {for _ in 0..<n {s.tiles[i]=turn_tile(s.tiles[i])}}
            testing.expect(test,energize(&s))
        }
    }
}

tick :: proc(key:i32=0){
    if key!=0 {input_key(key,true);input_key(key,false)}
    update(.05)
    free_all(context.temp_allocator)
}

// Rotate the same look ray used by the game. No tile selection shortcut.
aim_at :: proc(target:V){
    d:=view(target-pos)
    move_pointer(math.atan2(d.x,d.z)/LOOK_GAIN,-math.atan2(d.y,linalg.length(d.xz))/LOOK_GAIN)
    tick()
}
pull :: proc(test:^testing.T,i:int,dx:f32){
    f:=tool_frame(&service)
    aim_at(work_point(f,tool_point(&service,i),BOLT_Z))
    testing.expect(test,service.selected==i)
    input_key(MOUSE,true)
    tick()
    move_pointer(dx,0)
    input_key(MOUSE,false)
    for _ in 0..<18 {
        tick()
        if !service.gripping && !service.retracting {break}
    }
    testing.expect(test,!service.gripping && !service.retracting)
}

// Exercise the shared visor frame in the same test as the game loop.
check_attitude :: proc(test:^testing.T) {
    initial_right,initial_up,initial_forward:=right,up,forward
    defer {
        right,up,forward=initial_right,initial_up,initial_forward
        pos,vel,pack,roll_rate={},{},{},0
    }
    move_pointer(0,-math.PI/LOOK_GAIN)
    testing.expect(test,forward.z< -.9999 && up.y< -.9999)
    move_pointer(0,-math.PI/LOOK_GAIN)
    testing.expect(test,forward.z>.9999 && up.y>.9999)
    drift:=V{0,0,.4}
    vel=drift
    input_key('E',true)
    for _ in 0..<15 {tick()}
    input_key('E',false)
    for _ in 0..<20 {roll_suit(.05)}
    testing.expect(test,vel==drift && up.x>.999 && right.y< -.999 && forward.z>.999)
    tick(' ')
    testing.expect(test,vel.x>.53 && abs(vel.z-.4)<.001)
    input_key('Q',true)
    for _ in 0..<15 {tick()}
    input_key('Q',false)
    for _ in 0..<20 {roll_suit(.05)}
    testing.expect(test,up.y>.999 && right.x>.999)
    for _ in 0..<10000 {rotate_suit(.013,-.009,.017)}
    testing.expect(test,abs(linalg.length(forward)-1)<.00001)
    testing.expect(test,linalg.length(linalg.cross(right,up)-forward)<.00001)
    testing.expect(test,linalg.length(world_dir(view(vel))-vel)<.00001)
}

hull_view :: proc(i:int,v:V)->V {
    f:=mount(i)
    return {linalg.dot(v,f.x),linalg.dot(v,f.y),linalg.dot(v,f.z)}
}

// Called from service_loop, because the test runner is threaded and the
// flight state is global.
check_bubble :: proc(test:^testing.T) {
    initial_right,initial_up,initial_forward:=right,up,forward
    home:=jobs
    defer {
        right,up,forward=initial_right,initial_up,initial_forward
        jobs=home
        pos,vel,pack,bubble={},{},{},-1
        boost=false
        dispatch=0
    }
    // Hands off, even the fastest arrival stops well clear of the arrays.
    boost=true
    pos=jobs[0]-forward*20
    vel=forward*15
    for _ in 0..<100 {tick()}
    range:=linalg.length(pos-jobs[0])
    testing.expect(test,bubble==0 && vel==(V{}) && range>7 && range<BUBBLE_RADIUS)
    boost=false
    // Circle well outside the arrays, with the hull centred and the range kept.
    for key in ([4]i32{'A','D',' ','C'}) {
        start:=linalg.normalize(pos-jobs[0])
        input_key(key,true)
        for _ in 0..<60 {tick()}
        input_key(key,false)
        away:=pos-jobs[0]
        testing.expect(test,abs(linalg.length(away)-range)<.01)
        testing.expect(test,linalg.dot(linalg.normalize(away),start)<.6)
        testing.expect(test,linalg.dot(forward,linalg.normalize(away))< -.999)
        for _ in 0..<40 {tick()}
        testing.expect(test,vel==(V{}))
    }
    // The same key press covers the same ground at any frame rate.
    travel:[2]f32
    for fps,i in ([2]int{20,120}) {
        pos=jobs[0]-forward*9
        vel,pack={},{}
        input_key('W',true)
        for _ in 0..<fps {fly(1/f32(fps));taps={}}
        input_key('W',false)
        travel[i]=9-linalg.length(pos-jobs[0])
    }
    testing.expect(test,travel[0]>1 && abs(travel[0]-travel[1])<.1)
    // Holding forward ends against the hull, never inside it.
    input_key('W',true)
    for _ in 0..<200 {tick()}
    input_key('W',false)
    testing.expect(test,linalg.length(pos-jobs[0])>1.9)
    // Ride along with a drifting hull.
    pos=jobs[2]+V{0,0,9}
    vel={}
    tick()
    testing.expect(test,bubble==2)
    for _ in 0..<25 {tick()}
    dispatch,dispatch_time=4,100
    old,before:=jobs[2],hull_view(2,pos-jobs[2])
    for _ in 0..<60 {tick()}
    testing.expect(test,linalg.length(jobs[2]-old)>.5)
    testing.expect(test,linalg.length(hull_view(2,pos-jobs[2])-before)<.01)
    // A runaway array still spins until the player matches it.
    dispatch=2
    pos=jobs[3]+mount(3).z*9
    for _ in 0..<20 {tick()}
    still:=forward
    for _ in 0..<20 {tick()}
    testing.expect(test,bubble==3 && forward==still)
    dispatch=0
    // Turn away and fly out. The bubble lets go and drift returns.
    away:=linalg.normalize(pos-jobs[3])
    pos=jobs[3]+away*11
    vel={}
    for _ in 0..<2 {aim_at(pos+away*10)}
    input_key('W',true)
    for _ in 0..<40 {tick()}
    input_key('W',false)
    testing.expect(test,bubble<0)
    tick()
    drift:=vel
    tick()
    testing.expect(test,linalg.length(vel)>.5 && vel==drift)
}

@(test)
service_loop :: proc(test: ^testing.T) {
    state.config.width=1280
    state.config.height=720
    check_attitude(test)
    for key in ([2]i32{'C',CTRL}) {
        tick(key)
        testing.expect(test,vel.y< -.53 && abs(vel.x)<.001 && abs(vel.z)<.001)
        tick('X')
        testing.expect(test,vel==V{})
    }
    pos={}
    tick('1')
    testing.expect(test,!power && credits==0 && !upgrade_ok && upgrade_timer>0)
    // A sub-frame tap should impart one pulse. Looking sideways and
    // entering inspection must leave the world-space drift untouched.
    tick('W')
    initial:=vel
    testing.expect(test,initial.z>.5 && initial.z<.6)
    move_pointer(750,0)
    for _ in 0..<4 {tick()}
    testing.expect(test,vel==initial && abs(pos.z-.25*initial.z)<.0001)
    tick('W')
    testing.expect(test,vel.x>.5 && abs(vel.z-initial.z)<.01)
    tick(BRAKE)
    testing.expect(test,vel==(V{}))
    pos={}
    move_pointer(-750,0)
    tick('F')
    testing.expect(test,!service.open)
    pos=jobs[0]-V{0,0,4}
    vel=initial
    tick('F')
    tick()
    testing.expect(test,service.open && bubble==0 && linalg.length(vel)<linalg.length(initial))
    for _ in 0..<40 {tick()}
    testing.expect(test,service.open && vel==(V{}))
    vel={}
    tick(' ')
    testing.expect(test,vel.y>.13 && !service.gripping)
    tick('F')
    pos,vel={},{}
    tick()
    testing.expect(test,bubble<0)
    check_bubble(test)
    // Compare 20 and 120 Hz under sustained thrust, then brake to rest.
    for fps in ([2]int{20,120}) {
        pack={}
        input_key('W',true)
        for _ in 0..<fps {
            fly(1/f32(fps))
            taps={}
        }
        input_key('W',false)
        testing.expect(test,abs(vel.z-3.24)<.001 && abs(pos.z-1.782)<.001)
        input_key(BRAKE,true)
        for _ in 0..<fps {
            fly(1/f32(fps))
            taps={}
        }
        input_key(BRAKE,false)
        testing.expect(test,vel==(V{}))
        pos={}
    }
    wing:=mount(0)
    pos=wing.p+wing.x*3+wing.z*.15
    vel=wing.x-wing.z
    avoid_satellite(0)
    testing.expect(test,linalg.dot(pos-wing.p,wing.z)>.30 && linalg.length(vel-wing.x)<.001)
    vel={}
    for i in 0..<6 {
        pos=jobs[i]-V{0,0,3}
        before:=pos
        rotate_suit(.84,.27,.68)
        heading,vertical:=forward,up
        tick('F')
        testing.expect(test,service.open && service.turns==0 && service.misses==0)
        if i==0 {
            tick('F')
            testing.expect(test,!service.open && !done[i] && credits==0)
            tick('F')
        }
        // Holding station means staying put in the hull's frame, not in space.
        testing.expect(test,linalg.dot(heading,forward)>.99 && linalg.dot(vertical,up)>.99)
        for _ in 0..<25 {tick()}
        held_pos,held_heading,held_up:=hull_view(i,pos-jobs[i]),hull_view(i,forward),hull_view(i,up)
        for _ in 0..<20 {tick()}
        testing.expect(test,linalg.length(hull_view(i,pos-jobs[i])-held_pos)<.001)
        testing.expect(test,linalg.length(hull_view(i,forward)-held_heading)<.001)
        testing.expect(test,linalg.length(hull_view(i,up)-held_up)<.001)
        if i==0 {
            input_key('D',true)
            move_pointer(120,-70)
            for _ in 0..<6 {tick()}
            input_key('D',false)
            testing.expect(test,linalg.length(pos-before)>.05 && linalg.dot(heading,forward)<.99)
            for _ in 0..<40 {tick()}
            testing.expect(test,vel==(V{}))
        }
        f:=tool_frame(&service)
        target:=work_point(f,{},BOLT_Z)
        pos=f.p-f.z*2.5
        aim_at(target)
        testing.expect(test,service.selected<0)
        pos=f.p+f.z*3.1
        aim_at(target)
        testing.expect(test,service.selected<0)
        pos=f.p+f.z*2.08
        aim_at(pos+f.z)
        testing.expect(test,service.selected<0)
        if i%2==0 {
            testing.expect(test,hatch[i]==0)
            aim_at(target)
            vel=right*.8
            tick(MOUSE)
            testing.expect(test,!service.gripping && service.selected<0)
            input_key(BRAKE,true)
            for _ in 0..<9 {tick()}
            input_key(BRAKE,false)
            testing.expect(test,vel==(V{}))
            if !power {
                pull(test,FEED,-94)
                testing.expect(test,!service.coupled)
            }
            pull(test,FEED,power ? -94 : -190)
            testing.expect(test,service.coupled && service.turns==0)
            for _ in 0..<18 {tick()}
            f=mount(i)
            pos=f.p+f.z*2.08
            for stage in 1..=5 {
                if i==0 {break}
                testing.expect(test,service.stage==stage)
                aim_at(module_target(&service))
                input_key('R',true)
                for _ in 0..<18 {tick()}
                input_key('R',false)
            }
            testing.expect(test,service.stage==0)
            if i==0 {
                pull(test,4,-35)
                testing.expect(test,service.turns==0)
                pull(test,4,200)
                testing.expect(test,service.turns==0)
                input_key('R',true)
                for _ in 0..<8 {tick()}
                testing.expect(test,service.gripping && service.angle==0)
                input_key('A',true)
                for _ in 0..<38 {tick()}
                testing.expect(test,vel==(V{}))
                input_key('A',false)
                input_key('R',false)
                testing.expect(test,service.turns==1)
            }
            moves:[9]int
            testing.expect(test,solve(service.tiles,3,WEST,0,service.par,&moves))
            for n,k in moves {
                for _ in 0..<n {pull(test,k,-190)}
            }
        } else {
            if i==5 {
                testing.expect(test,service.stage==6)
                aim_at(module_target(&service))
                input_key('R',true)
                for _ in 0..<18 {tick()}
                input_key('R',false)
                testing.expect(test,recorder && service.stage==0)
            }
            if i==1 {
                pull(test,0,32)
                testing.expect(test,service.misses==1 && service.clamps==0)
            }
            for clamp_index in 0..<3 {
                pull(test,clamp_index,service.goal/.009)
                testing.expect(test,service.clamps==clamp_index+1)
            }
        }
        testing.expect(test,service.solved && !done[i])
        for _ in 0..<28 {tick()}
        if i%2==0 {testing.expect(test,hatch[i]==0)}
        testing.expect(test,completed==i+1 && !service.open)
        if i==0 {
            testing.expect(test,credits==2)
            tick('1')
            testing.expect(test,power && credits==0 && upgrade_ok)
        }
        if i==1 {testing.expect(test,credits==1)}
        if i==2 {
            tick('1')
            testing.expect(test,credits==3 && !upgrade_ok)
            tick('2')
            testing.expect(test,boost && credits==0 && upgrade_ok)
        }
    }
    testing.expect(test,sector==1 && completed==6 && credits==6)
    testing.expect(test,dispatch_paid==1)
    pos=dock+V{0,0,3}
    tick('J')
    testing.expect(test,docked && credits==9 && dispatch_paid==0)
    tick('J')
    tick('J')
    testing.expect(test,credits==9)
    credits=16
    for i in 0..<6 {tick(i32(51+i));testing.expect(test,kit[i])}
    testing.expect(test,credits==0 && stabilize && light_on)
    tick('J')
    tick('V')
    tick('L')
    testing.expect(test,scan && !light_on)
    pos=jobs[1]+mount(1).z*2.15+mount(1).x*.23
    tick('B')
    testing.expect(test,boots)
    axis:=linalg.dot(pos-jobs[1],mount(1).x)
    for _ in 0..<10 {tick()}
    testing.expect(test,abs(linalg.dot(pos-jobs[1],mount(1).x)-axis)<.001)
    tick('B')
    pos=jobs[1]+mount(1).z*6
    tick('T')
    for _ in 0..<12 {tick()}
    testing.expect(test,tethered && linalg.length(pos-jobs[1])<5)
    tick('T')
    testing.expect(test,!tethered)
    dispatch=2
    dispatch_time=10
    pos=jobs[3]+mount(3).z*2.16
    vel={}
    tick('F')
    input_key('M',true)
    tick()
    testing.expect(test,matching)
    input_key('M',false)
    tick('F')
    dispatch_time=.01
    tick()
    testing.expect(test,!matching && dispatch==0 && !done[3])
    dispatch=4
    dispatch_time=10
    old:=jobs[2]
    tick()
    testing.expect(test,jobs[2]!=old)
    dispatch=3
    lighting.orbit.sun={0,0,-1,-.2}
    tick()
    testing.expect(test,dispatch==0 && !done[4])
}

@(test)
thruster_impulses :: proc(test:^testing.T){
    v:=V{1,2,-3}
    testing.expect(test,jet_impulse(v,{},false,false)==(V{}))
    dv:=jet_impulse(v,{1,0,0},false,false)
    testing.expect(test,dv.x>0 && dv.y==0 && dv.z==0)
    diagonal:=jet_impulse({},{1,1,1},false,false)
    testing.expect(test,abs(linalg.length(diagonal)-dv.x)<.0001)
    testing.expect(test,jet_impulse({},{1,0,0},false,true).x>dv.x)
    testing.expect(test,jet_impulse({0,0,8},{0,0,1},false,false)==(V{}))
    slow:=V{1,0,0}
    testing.expect(test,jet_impulse(slow,{},true,true)== -slow)
    for _ in 0..<6 {
        step:=jet_impulse(v,{},true,false)
        testing.expect(test,linalg.dot(v+step,v)>=0 && linalg.length(v+step)<=linalg.length(v))
        v+=step
    }
    testing.expect(test,v==(V{}))
}
