#+build !js
package astra

import "core:testing"
import "core:math/linalg"

@(test)
eva_asset :: proc(t: ^testing.T) {
    header, vb, ib := read_eva()
    verts := ([^]Vertex)(raw_data(vb))[:len(vb)/size_of(Vertex)]
    indices := ([^]u32)(raw_data(ib))[:len(ib)/size_of(u32)]
    total: u32
    for span in header.ranges {
        testing.expect(t, span.first == total && span.count > 0 && span.count%3 == 0)
        total += span.count
    }
    testing.expect_value(t, int(total), len(indices))
    for index in indices {
        if int(index) >= len(verts) {
            testing.expect(t, false, "EVA index out of bounds")
            return
        }
    }
    for vertex in verts {
        if !(abs(linalg.length(vertex.normal_u.xyz)-1) < .01) {
            testing.expect(t, false, "Expected unit-length exported normals")
            return
        }
    }
}

@(test)
orbital_pivots :: proc(t: ^testing.T) {
    header, vb, ib := read_eva()
    verts := ([^]Vertex)(raw_data(vb))[:len(vb)/size_of(Vertex)]
    indices := ([^]u32)(raw_data(ib))[:len(ib)/size_of(u32)]
    // Catch workshop offsets leaking into the game and misplaced service hardware.
    for span, part in header.ranges {
        lo, hi := V{100,100,100}, V{-100,-100,-100}
        for index in indices[span.first:span.first+span.count] {
            p := verts[index].p.xyz
            for j in 0..<3 {
                lo[j] = min(lo[j],p[j])
                hi[j] = max(hi[j],p[j])
            }
        }
        #partial switch part {
        case .Array:
            testing.expect(t, abs(hi.y+lo.y)<.01 && abs(hi.y-.785)<.01)
            testing.expect(t, abs(hi.x-.60)<.01 && lo.x<-.61 && lo.x>-.67)
        case .Sleeve, .Leg:
            testing.expect(t, abs(lo.y+.5)<.02 && abs(hi.y-.5)<.02)
        case .Bolt:
            testing.expect(t, lo.y<BOLT_Z && hi.y>BOLT_Z && abs(hi.x+lo.x)<.001)
        case .Board, .Socket, .Clamp:
            testing.expect(t, lo.y>.65 && hi.y<BOLT_Z)
        case .Station:
            testing.expect(t, abs(lo.x+hi.x)<.01 && hi.z>1.4 && hi.z<1.5)
        }
    }
}
