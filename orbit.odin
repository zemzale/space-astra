package astra

import "core:math"
import "core:math/linalg"

// The EVA scene coasts in a local vertical / local horizontal frame.
// Distances here are km and time is seconds. Flight controls stay in m/s.
EARTH_KM :: 6371.0
ALTITUDE_KM :: 420.0
RADIUS_KM :: EARTH_KM+ALTITUDE_KM
EARTH_MU :: 398600.4418
SPIN_PERIOD :: 86164.09
INCLINATION :: 51.6*math.PI/180
BETA :: 32.0*math.PI/180
DAWN_U :: 2.27
// Start near the horizon so the opening sunrise plays at natural speed.
DAWN_SECONDS :: 45.0
rates := [4]int{1,5,20,60}
rate_index: int
orbit_seconds: f64

Orbit :: struct {
    sun, equator_x, equator_y, pole: [4]f32,
}

mean_motion :: proc()->f64 {
    return math.sqrt(f64(EARTH_MU/(RADIUS_KM*RADIUS_KM*RADIUS_KM)))
}

orbit_at :: proc(seconds:f64)->Orbit {
    u:=f32(math.mod(DAWN_U+(seconds-DAWN_SECONDS)*mean_motion(),2*math.PI))
    // Equatorial X points down the line of nodes. Y and Z include the
    // orbit inclination. Earth spin is applied separately in geographic().
    radial:=linalg.normalize(V{-.16,1,-.27})
    tangent:=linalg.normalize(V{0,0,1}-radial*radial.z)
    normal:=linalg.cross(tangent,radial)
    x:=radial*math.cos(u)-tangent*math.sin(u)
    along:=radial*math.sin(u)+tangent*math.cos(u)
    ci,si:=math.cos(f32(INCLINATION)),math.sin(f32(INCLINATION))
    y:=along*ci-normal*si
    z:=along*si+normal*ci
    ratio:=f32(EARTH_KM/RADIUS_KM)
    horizon:=math.sqrt(1-ratio*ratio)
    beta:=f32(BETA)
    // Set inertial solar longitude so first light crosses the forward limb
    // at DAWN_U. The Sun stays fixed in the inertial frame during the orbit.
    delta:=DAWN_U+math.acos(-horizon/math.cos(beta))-u
    solar:=(radial*math.cos(delta)+tangent*math.sin(delta))*math.cos(beta)+normal*math.sin(beta)
    node:=f32(-116*math.PI/180-math.mod(seconds*2*math.PI/SPIN_PERIOD,2*math.PI))
    drift:=f32(math.mod(seconds/1600000.0,1.0))
    return {{solar.x,solar.y,solar.z,horizon+linalg.dot(radial,solar)},
            {x.x,x.y,x.z,node},{y.x,y.y,y.z,horizon},{z.x,z.y,z.z,drift}}
}

advance_orbit :: proc(dt:f32){
    if taps['O'] {rate_index=(rate_index+1)%len(rates)}
    orbit_seconds+=f64(dt)*f64(rates[rate_index])
    lighting.orbit=orbit_at(orbit_seconds)
}
