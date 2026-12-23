package astra

// Live Wire. A surge creeps in from IN once the board is exposed. Keep the
// connected route longer than the charge, or the breaker trips.

// Later sectors tighten every service task, then level off.
level :: proc()->int {return min(sector,4)}
dice :: proc(seed:^u32,n:int)->int {
    seed^~=seed^<<13
    seed^~=seed^>>17
    seed^~=seed^<<5
    return int(seed^%u32(n))
}
// The time a job is opened depends on the player, so no two runs match.
job_seed :: proc(i:int)->u32 {
    return (transmute(u32)t~(u32(sector*6+i+1)*2654435761))|1
}

// Four connector bits run clockwise from north.
NORTH :: 1
EAST :: 2
SOUTH :: 4
WEST :: 8
turn_tile :: proc(mask:int,dir:int=1)->int {
    return dir>0 ? ((mask<<1)&15)|(mask>>3) : (mask>>1)|((mask&1)<<3)
}
port :: proc(delta:int)->int {
    switch delta {
    case -3:return NORTH
    case 1:return EAST
    case 3:return SOUTH
    case -1:return WEST
    }
    return 0
}
adjacent :: proc(i,step:int)->(j:int,ok:bool) {
    j=i+step
    return j,j>=0 && j<9 && (abs(step)==3 || i/3==j/3)
}

// Breadth first, so each depth is the charge's travel distance from IN.
energize :: proc(s:^Service)->bool {
    s.live={}
    s.depth={}
    s.far= -1
    if s.tiles[3]&WEST!=0 {s.live[3]=true;s.far=0}
    for d in 0..<9 {
        for mask,i in s.tiles {
            if !s.live[i] || s.depth[i]!=d {continue}
            for step in ([4]int{-3,1,3,-1}) {
                j,ok:=adjacent(i,step)
                if !ok || s.live[j] || mask&port(step)==0 || s.tiles[j]&port(-step)==0 {continue}
                s.live[j]=true
                s.depth[j]=d+1
                s.far=d+1
            }
        }
    }
    for out in s.outs[:s.out_count] {
        if !s.live[out] || s.tiles[out]&EAST==0 {return false}
    }
    return true
}

// Random self-avoiding walk. Zero means every attempt hit a dead end.
walk :: proc(seed:^u32,start,goal,blocked:int,path:^[9]int)->int {
    for _ in 0..<40 {
        cell,used,n:=start,blocked|(1<<uint(start)),1
        path[0]=start
        for cell!=goal {
            options:[4]int
            size:=0
            for step in ([4]int{-3,1,3,-1}) {
                j,ok:=adjacent(cell,step)
                if ok && used&(1<<uint(j))==0 {options[size]=j;size+=1}
            }
            if size==0 {break}
            cell=options[dice(seed,size)]
            used|=1<<uint(cell)
            path[n]=cell
            n+=1
        }
        if cell==goal {return n}
    }
    return 0
}

// Build a finished circuit first, then scramble it. The recorded answer
// proves that every board can be solved within its turn budget.
wiring :: proc(s:^Service,seed:u32,difficulty:int,assist:bool){
    rng:=seed|1
    for {
        s.tiles,s.answer,s.burnt={},{},{}
        s.par=0
        s.outs={5,0}
        s.out_count=1
        if difficulty>=3 || (difficulty==2 && dice(&rng,2)==0) {
            s.outs={2,8}
            s.out_count=2
        }
        path,branch:[9]int
        n:=walk(&rng,3,s.outs[0],s.out_count==2 ? 1<<8 : 0,&path)
        if n<(s.out_count==2 ? 4 : 5) {continue}
        route:=0
        for k in 0..<n {
            route|=1<<uint(path[k])
            if k>0 {join(s,path[k-1],path[k])}
        }
        if s.out_count==2 {
            m:=walk(&rng,path[dice(&rng,n-1)],8,route,&branch)
            if m==0 {continue}
            for k in 1..<m {
                route|=1<<uint(branch[k])
                join(s,branch[k-1],branch[k])
            }
        }
        s.tiles[3]|=WEST
        for out in s.outs[:s.out_count] {s.tiles[out]|=EAST}

        order:[9]int
        size,burns:=0,(difficulty+1)/2
        for i in 0..<9 {
            if route&(1<<uint(i))!=0 {
                order[size]=i
                size+=1
            } else if burns>0 {
                burns-=1
                s.burnt[i]=true
            } else {
                s.tiles[i]=dice(&rng,3)==0 ? 5 : 3
                for _ in 0..<dice(&rng,4) {s.tiles[i]=turn_tile(s.tiles[i])}
            }
        }
        for k in 0..<size {
            j:=k+dice(&rng,size-k)
            order[k],order[j]=order[j],order[k]
        }
        for i in order[:min(size,3+difficulty-int(assist))] {
            straight:=s.tiles[i]==5 || s.tiles[i]==10
            turns:=straight ? 1 : 1+dice(&rng,3)
            for _ in 0..<turns {s.tiles[i]=turn_tile(s.tiles[i])}
            s.answer[i]=turns==3 ? 1 : -turns
            s.par+=abs(s.answer[i])
        }
        s.par+=3-min(difficulty,2)
        if !energize(s) {break}
    }
    s.charge= -surge_head(difficulty)
}
join :: proc(s:^Service,a,b:int){
    s.tiles[a]|=port(b-a)
    s.tiles[b]|=port(a-b)
}

// Head start and speed are measured in relays.
surge_head :: proc(difficulty:int)->f32 {return 6.5-.6*f32(difficulty)}
surge_rate :: proc()->f32 {return .25+.02*f32(level())}
surge_seconds :: proc(s:^Service)->f32 {return (f32(s.far+1)-s.charge)/surge_rate()}
surge_step :: proc(s:^Service,dt:f32){
    if s.complete {
        // Nothing left in the way. Let the charge race to the far side.
        s.charge=max(0,s.charge)+dt*9
        if s.charge>=f32(s.far+1) {
            s.solved=true
            s.finish=1.35
            play_cue(.Done)
        }
        return
    }
    s.charge+=dt*surge_rate()
    if s.charge<=f32(s.far+1) {return}
    s.faults+=1
    s.charge= -.7*surge_head(level())
    s.trip=1.6
    s.flash=.5
    s.hit=false
    impact=.3
    play_cue(.Miss)
}
