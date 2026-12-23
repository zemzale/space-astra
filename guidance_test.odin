#+build !js
package astra

import "core:testing"
import "core:math"

@(test)
brake_prediction :: proc(test:^testing.T){
    for upgraded in ([2]bool{false,true}) {
        for speed in ([6]f32{.12,.98,1.5,3.8,8,15}) {
            v:=V{0,0,speed}
            distance:f32
            for _ in 0..<24 {
                distance+=v.z*PULSE_INTERVAL
                v+=jet_impulse(v,{},true,false,upgraded)
            }
            testing.expect(test,math.abs(stopping_distance(speed,speed,upgraded)-distance)<.0001)
            testing.expect(test,stopping_distance(speed,-speed,upgraded)==0)
            testing.expect(test,math.abs(stopping_distance(speed,speed*.5,upgraded)-distance*.5)<.0001)
        }
    }
}

@(test)
profile_validation :: proc(test:^testing.T){
    p:=Profile{version=1,sector=3,credits=4,mask=37,equipment=78,bonus=2,priority=1,seconds=110,sensitivity=100}
    for &b,i in p.mapping {b=i32(actions[i])}
    testing.expect(test,valid_profile(p))
    p.mapping[0],p.mapping[1]=p.mapping[1],p.mapping[0]
    testing.expect(test,valid_profile(p))
    bad:=p
    bad.mapping[0]=bad.mapping[1]
    testing.expect(test,!valid_profile(bad))
    bad=p
    bad.mapping[2]=999
    testing.expect(test,!valid_profile(bad))
    bad=p
    bad.mask=63
    testing.expect(test,!valid_profile(bad))
    bad=p
    bad.priority=5
    testing.expect(test,!valid_profile(bad))
    bad=p
    bad.sensitivity=0
    testing.expect(test,!valid_profile(bad))
}
