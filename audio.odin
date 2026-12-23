package astra

import "core:math"

Cue :: enum {Connect,Turn,Link,Miss,Done,Back,Ratchet,Breath,Contact,Creak}
RATE :: 22050
SAMPLES :: RATE/3
Wave :: struct {ready:bool, samples:[SAMPLES]i16}
sounds:[Cue]Wave

when ODIN_OS==.JS {
    foreign import fx "fx"
    foreign fx {
        play_samples :: proc "contextless" (src:rawptr,count,rate:i32) ---
        play_jet :: proc "contextless" () ---
    }
}

// Call every frame while thrusting. The players swell the sound in, and fade
// it out shortly after the calls stop.
sound_jet :: proc(){
    if state.device==nil {return}
    when ODIN_OS!=.JS {when SMOKE {return}}
    when ODIN_OS==.JS {play_jet()}
    else {hold_jet()}
}

Gas :: struct {seed:u32, rumble,low,body,high:f32}
// Endless rush of gas, generated live because a recorded loop is easy to hear.
// The Gas worklet in web/index.html is the browser version. Keep them matched.
gas_sample :: proc "contextless" (g:^Gas)->f32 {
    g.seed=g.seed*1664525+1013904223
    noise:=f32(g.seed>>16)/32768-1
    g.rumble+=(noise-g.rumble)*.06
    g.low+=(noise-g.low)*.24
    g.body+=(g.low-g.body)*.24
    g.high+=(noise-g.high)*.5
    return ((g.body-g.rumble)*2.8+(g.high-g.low)*.3)*1900
}

play_cue :: proc(c:Cue){
    if state.device==nil {return}
    when ODIN_OS!=.JS {when SMOKE {return}}
    wave:=&sounds[c]
    if !wave.ready {
        wave.ready=true
        notes:=[Cue][3]f32{
            .Connect={440,660,0},.Turn={196,0,0},.Link={660,880,0},
            .Miss={196,130,0},.Done={523,659,988},.Back={392,262,0},.Ratchet={},.Breath={},.Contact={},.Creak={},
        }
        seed:u32=1709
        low:f32
        for &sample,i in wave.samples {
            seconds:=f32(i)/RATE
            value:f32
            for hz,j in notes[c] {
                age:=seconds-f32(j)*.067
                if age<0 || hz==0 {continue}
                envelope:=min(1,age*750)*math.exp(-age*24)
                value+=envelope*(math.sin(TAU*hz*age)+.14*math.sin(TAU*hz*2.01*age))
            }
            if c==.Breath || c==.Contact || c==.Creak {
                seed=seed*1664525+1013904223
                low+=(f32(seed>>16)/32768-1-low)*.13
                e:=math.sin(seconds*math.PI*3)
                if c==.Breath {value=low*e*e*.28}
                if c==.Contact {value=(low*3+math.sin(395*seconds))*math.exp(-seconds*15)}
                if c==.Creak {value=e*.12*math.sin(710*seconds+3*math.sin(seconds*48))}
            }
            if c==.Ratchet || c==.Turn {
                // Short pawl impact with two differently damped steel resonances.
                chatter:=math.sin(2341*seconds+7*math.sin(14867*seconds))
                value+=1.36*chatter*math.exp(-seconds*395)+
                       (.78*math.sin(10980*seconds)+.41*math.sin(17126*seconds))*math.exp(-seconds*118)
            }
            sample=i16(value*3650)
        }
    }
    when ODIN_OS==.JS {play_samples(&wave.samples[0],SAMPLES,RATE)}
    else {play_wave(wave)}
}
