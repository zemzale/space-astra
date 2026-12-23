#+build !js
package astra

import "core:sync"
import ma "vendor:miniaudio"

@(private="file") device:ma.device
@(private="file") opened,ready:bool
@(private="file") pending:^Wave // Handed to the audio thread, which takes it.
@(private="file") jet_hold:i32 // Samples left before the thruster fades out.

@(private="file")
open_audio :: proc()->bool {
    if opened {return ready}
    opened=true
    config:=ma.device_config_init(.playback)
    config.playback.format=.s16
    config.playback.channels=1
    config.sampleRate=RATE
    config.dataCallback=fill
    if ma.device_init(nil,&config,&device)!=.SUCCESS {return false} // No sound card, play on silently.
    ready=ma.device_start(&device)==.SUCCESS
    if !ready {ma.device_uninit(&device)}
    return ready
}

// A new cue replaces the one still playing. The thruster mixes underneath.
play_wave :: proc(wave:^Wave){
    if open_audio() {sync.atomic_store_explicit(&pending,wave,.Release)}
}

hold_jet :: proc(){
    if open_audio() {sync.atomic_store_explicit(&jet_hold,RATE*12/100,.Release)}
}

// Miniaudio clears the output first, so unwritten samples are silent.
@(private="file")
fill :: proc "c" (_:^ma.device,output,_:rawptr,frames:u32){
    @(static) wave:^Wave
    @(static) cursor:int
    @(static) gas:Gas
    @(static) gain:f32
    out:=([^]i16)(output)[:frames]
    if next:=sync.atomic_exchange_explicit(&pending,nil,.Acquire);next!=nil {wave,cursor=next,0}
    if wave!=nil {cursor+=copy(out,wave.samples[cursor:])}

    hold:=int(sync.atomic_load_explicit(&jet_hold,.Acquire))
    if hold<=0 && gain<.0005 {gain=0;return}
    sync.atomic_sub(&jet_hold,i32(min(hold,len(out))))
    for &sample,i in out {
        // Swell over about 70 ms and fade over about 90 ms.
        if i<hold {gain+=(1-gain)/(RATE*.07)}
        else {gain-=gain/(RATE*.09)}
        sample+=i16(gas_sample(&gas)*gain)
    }
}

@(private="file",fini)
close_audio :: proc "contextless" (){
    if ready {ma.device_uninit(&device)}
}
