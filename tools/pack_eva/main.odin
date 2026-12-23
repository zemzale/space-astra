package main

import "core:fmt"
import "core:math"
import "core:mem"
import "core:os"
import "core:strings"
import "vendor:cgltf"
import "../../geometry"

Eva_Mesh :: struct {
    verts: [dynamic]geometry.Vertex,
    indices: [dynamic]u32,
    ranges: [geometry.Part]geometry.Range,
}

eva_part :: proc(name: string) -> geometry.Part {
    rest := name
    prefix, _ := strings.split_iterator(&rest, "_")
    switch prefix {
    case "Wrench", "Grip": return .Tool
    case "Power": return .Power
    case "Bus": return .Bus
    case "Array": return .Array
    case "Station": return .Station
    case "Board": return .Board
    case "Bolt": return .Bolt
    case "Clamp": return .Clamp
    case "Socket": return .Socket
    case "Sleeve": return .Sleeve
    case "Watch": return .Watch
    case "Leg": return .Leg
    case "Boot": return .Boot
    case "Hatch": return .Hatch
    case "Left": return .Glove
    case "Fingers": return .Fingers
    }
    fmt.panicf("Unknown EVA node %q", name)
}

eva_material :: proc(name: string) -> geometry.Material {
    rest := name
    base, _ := strings.split_iterator(&rest, ".")
    switch base {
    case "Alloy": return .Alloy
    case "Cell": return .Cell
    case "Foil": return .Foil
    case "Lens": return .Lens
    case "Chrome": return .Chrome
    case "Suit": return .Suit
    case "Polymer": return .Polymer
    case "Ceramic": return .Ceramic
    case "Unlit": return .Unlit
    }
    fmt.panicf("Unknown EVA material %q", name)
}

append_primitive :: proc(mesh: ^Eva_Mesh, prim: ^cgltf.primitive) {
    if prim.type != .triangles || prim.indices == nil || prim.material == nil {
        panic("EVA requires indexed triangles with named materials")
    }
    positions := cgltf.find_accessor(prim, .position, 0)
    normals := cgltf.find_accessor(prim, .normal, 0)
    uvs := cgltf.find_accessor(prim, .texcoord, 0)
    if positions == nil || normals == nil || uvs == nil {
        panic("EVA requires POSITION, NORMAL and TEXCOORD_0")
    }
    mat := eva_material(string(prim.material.name))
    color := prim.material.pbr_metallic_roughness.base_color_factor
    // orbit.wgsl squares encoded colors to recover linear reflectance.
    tint := [4]f32{math.sqrt(color.x), math.sqrt(color.y), math.sqrt(color.z), f32(mat)}
    base := u32(len(mesh.verts))
    for i in 0..<positions.count {
        p,n: [3]f32
        uv: [2]f32
        if !cgltf.accessor_read_float(positions, i, &p[0], 3) ||
           !cgltf.accessor_read_float(normals, i, &n[0], 3) ||
           !cgltf.accessor_read_float(uvs, i, &uv[0], 2) {
            panic("Invalid EVA vertex")
        }
        append(&mesh.verts, geometry.Vertex{{p.x,p.y,p.z,1}, tint, {n.x,n.y,n.z,uv.x}, {0,0,0,uv.y}})
    }
    for i in 0..<prim.indices.count {
        append(&mesh.indices, base + u32(cgltf.accessor_read_index(prim.indices, i)))
    }
}

decode :: proc(mesh: ^Eva_Mesh, bytes: []byte, orbital: bool) {
    options := cgltf.options{type=.glb}
    data, result := cgltf.parse(options, raw_data(bytes), uint(len(bytes)))
    if result != .success {fmt.panicf("Cannot parse GLB: %v", result)}
    defer cgltf.free(data)
    if len(data.buffers) != 1 || data.buffers[0].uri != nil ||
       cgltf.load_buffers(options, data, nil) != .success || cgltf.validate(data) != .success {
        panic("Expected one self-contained, valid EVA GLB")
    }
    for &span, part in mesh.ranges {
        if (part >= .Bus) != orbital {continue}
        span.first = u32(len(mesh.indices))
        for &node in data.nodes {
            if node.mesh == nil || eva_part(string(node.name)) != part {continue}
            // Model-space transforms are baked in Blender before export.
            transform: [16]f32
            cgltf.node_transform_world(&node, &transform[0])
            for v, i in transform {
                if abs(v - (i%5==0 ? 1 : 0)) > 1e-5 {
                    fmt.panicf("Apply transforms before exporting %s", node.name)
                }
            }
            for &prim in node.mesh.primitives {append_primitive(mesh, &prim)}
        }
        span.count = u32(len(mesh.indices)) - span.first
        if span.count == 0 {fmt.panicf("Missing EVA part %v", part)}
    }
    return
}

main :: proc() {
    mesh: Eva_Mesh
    decode(&mesh, #load("../../models/eva.glb"), false)
    decode(&mesh, #load("../../models/orbital.glb"), true)
    defer delete(mesh.verts)
    defer delete(mesh.indices)
    header := geometry.Header{
        magic=geometry.MAGIC,
        vertex_bytes=u32(len(mesh.verts)*size_of(geometry.Vertex)),
        index_bytes=u32(len(mesh.indices)*size_of(u32)),
        ranges=mesh.ranges,
    }
    out := make([dynamic]byte, 0, size_of(header)+int(header.vertex_bytes+header.index_bytes))
    defer delete(out)
    append(&out, ..mem.byte_slice(&header, size_of(header)))
    append(&out, ..mem.byte_slice(raw_data(mesh.verts), header.vertex_bytes))
    append(&out, ..mem.byte_slice(raw_data(mesh.indices), header.index_bytes))
    if err := os.write_entire_file("eva.mesh", out[:]); err != nil {
        fmt.panicf("Cannot write eva.mesh: %v", err)
    }
    fmt.printf("Packed EVA: %d vertices, %d triangles\n", len(mesh.verts), len(mesh.indices)/3)
}
