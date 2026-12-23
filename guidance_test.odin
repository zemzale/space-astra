#+build !js
package astra

import "core:testing"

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
