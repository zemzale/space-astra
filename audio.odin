package astra

import "core:math"

Cue :: enum {Connect,Turn,Link,Miss,Done,Back,Ratchet,Jet,Breath,Contact,Radio,Creak}
RATE :: 22050
SAMPLES :: RATE/3
// Static buffers keep Windows asynchronous playback valid until the next cue.
Wave :: struct #packed {
    riff:[4]u8, length:u32, wave_fmt:[8]u8, fmt_size:u32,
    encoding,channels:u16, rate,bytes_per_second:u32, alignment,bits:u16,
    data:[4]u8, bytes:u32, samples:[SAMPLES]i16,
}
sounds:[Cue]Wave

when ODIN_OS==.JS {
    foreign import fx "fx"
    foreign fx {
        play_samples :: proc "contextless" (src:rawptr,count,rate:i32) ---
    }
} else {
    foreign import winmm "system:winmm.lib"
    foreign winmm {
        PlaySoundA :: proc "system" (sound:rawptr,module:rawptr,flags:u32)->b32 ---
    }
}
play_cue :: proc(c:Cue){
    if state.device==nil {return}
    when ODIN_OS!=.JS {when SMOKE {return}}
    when ODIN_OS!=.JS {if voice_until>t {return}}
    wave:=&sounds[c]
    if wave.rate==0 {
        wave^={
            riff={'R','I','F','F'},length=size_of(Wave)-8,
            wave_fmt={'W','A','V','E','f','m','t',' '},fmt_size=16,
            encoding=1,channels=1,rate=RATE,bytes_per_second=RATE*2,
            alignment=2,bits=16,data={'d','a','t','a'},bytes=SAMPLES*2,
        }
        notes:=[Cue][3]f32{
            .Connect={440,660,0},.Turn={196,0,0},.Link={660,880,0},
            .Miss={196,130,0},.Done={523,659,988},.Back={392,262,0},.Ratchet={},.Jet={},.Breath={},.Contact={},.Radio={880,1175,0},.Creak={},
        }
        seed:u32=1709
        low,high:f32
        for &sample,i in wave.samples {
            seconds:=f32(i)/RATE
            value:f32
            for hz,j in notes[c] {
                age:=seconds-f32(j)*.067
                if age<0 || hz==0 {continue}
                envelope:=min(1,age*750)*math.exp(-age*24)
                value+=envelope*(math.sin(TAU*hz*age)+.14*math.sin(TAU*hz*2.01*age))
            }
            if c==.Breath || c==.Contact || c==.Radio || c==.Creak {
                seed=seed*1664525+1013904223
                low+=(f32(seed>>16)/32768-1-low)*.13
                e:=math.sin(seconds*math.PI*3)
                if c==.Breath {value=low*e*e*.28}
                if c==.Radio {value=value*.38+low*.5*e}
                if c==.Contact {value=(low*3+math.sin(395*seconds))*math.exp(-seconds*15)}
                if c==.Creak {value=e*.12*math.sin(710*seconds+3*math.sin(seconds*48))}
            }
            if c==.Jet {
                // Short, filtered gas hiss and the valve click conducted
                // through the suit. Fade before the next firing.
                seed=seed*1664525+1013904223
                noise:=f32(seed>>16)/32768-1
                low+=(noise-low)*.046
                high+=(noise-high)*.42
                envelope:=min(1,seconds*460)*math.exp(-seconds*22)*clamp((.15-seconds)*32,0,1)
                value=envelope*((high-low)*1.58+.33*math.sin(677*seconds))+
                       noise*.74*math.exp(-seconds*410)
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
    else {PlaySoundA(wave,nil,7)}
}
voice_until:f32
voice :: proc(index:int){
    if state.device==nil {return}
    when ODIN_OS!=.JS {when SMOKE {return}}
    clips:=[8]string{
        #load("radio/control0.wav",string),#load("radio/control1.wav",string),
        #load("radio/control2.wav",string),#load("radio/control3.wav",string),
        #load("radio/control4.wav",string),#load("radio/control5.wav",string),
        #load("radio/control6.wav",string),#load("radio/control7.wav",string),
    }
    clip:=clips[index]
    when ODIN_OS==.JS {
        play_samples(raw_data(clip[44:]),i32((len(clip)-44)/2),RATE)
    } else {
        voice_until=t+f32(len(clip)-44)/(RATE*2)
        PlaySoundA(raw_data(clip),nil,7)
    }
}
