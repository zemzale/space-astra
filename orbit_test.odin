#+build !js
package astra
import "core:testing"
import "core:math"
import "core:math/linalg"
@(test)
orbital_cycle :: proc(test: ^testing.T) {
    period:=2*math.PI/mean_motion()
    testing.expect(test,period>5500 && period<5600)
    testing.expect(test,rates[0]==1)
    dawn:=f64(DAWN_SECONDS)
    first:=orbit_at(dawn)
    next:=orbit_at(dawn+period)
    testing.expect(test,math.abs(first.sun.w)<.00001)
    testing.expect(test,orbit_at(dawn-60).sun.w<0 && orbit_at(dawn+60).sun.w>0)
    testing.expect(test,linalg.length(first.sun.xyz-next.sun.xyz)<.00001)
    testing.expect(test,math.abs(first.equator_x.w-next.equator_x.w)>.39)
    for i in 0..<72 {
        o:=orbit_at(period*f64(i)/72)
        testing.expect(test,math.abs(linalg.length(o.sun.xyz)-1)<.00001)
        testing.expect(test,math.abs(linalg.dot(o.equator_x.xyz,o.equator_y.xyz))<.00001)
        testing.expect(test,math.abs(linalg.dot(o.pole.xyz,o.sun.xyz)-linalg.dot(first.pole.xyz,first.sun.xyz))<.00001)
    }
}

