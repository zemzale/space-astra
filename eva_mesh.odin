package astra

import "core:math"
import "core:math/linalg"
import "core:mem"
import "vendor:wgpu"
import "geometry"

eva_vertex_buffer, eva_index_buffer: wgpu.Buffer
eva_header: geometry.Header
eva_visible: bool

read_eva :: proc() -> (header: geometry.Header, verts, indices: []byte) {
    bytes := #load("eva.mesh")
    copy(mem.byte_slice(&header, size_of(header)), bytes[:size_of(header)])
    if header.magic != geometry.MAGIC || len(bytes) != size_of(header)+int(header.vertex_bytes+header.index_bytes) {
        panic("Rebuild eva.mesh with odin run tools/pack_eva")
    }
    split := size_of(header)+int(header.vertex_bytes)
    return header, bytes[size_of(header):split], bytes[split:]
}

make_eva :: proc() {
    header, verts, indices := read_eva()
    eva_header = header
    eva_vertex_buffer = wgpu.DeviceCreateBuffer(state.device, &{size=u64(len(verts)), usage={.Vertex,.CopyDst}})
    eva_index_buffer = wgpu.DeviceCreateBuffer(state.device, &{size=u64(len(indices)), usage={.Index,.CopyDst}})
    wgpu.QueueWriteBuffer(state.queue, eva_vertex_buffer, 0, raw_data(verts), uint(len(verts)))
    wgpu.QueueWriteBuffer(state.queue, eva_index_buffer, 0, raw_data(indices), uint(len(indices)))
}

// Column-major rigid transforms from GLB coordinates to camera-relative world space.
Eva_Pose :: struct {x,y,z,offset: [4]f32}
eva_pose :: proc(x,y,z,p: V) -> Eva_Pose {
    return {{x.x,x.y,x.z,0}, {y.x,y.y,y.z,0}, {z.x,z.y,z.z,0}, {p.x,p.y,p.z,1}}
}

pose_tool :: proc() {
    if held {
        lighting.tool = eva_pose(world_dir(ax),world_dir(ay),world_dir(az),world_dir(origin))
    } else {
        lighting.tool = eva_pose(ax,ay,az,origin-pos)
    }
    lighting.camera_x = {right.x,right.y,right.z,1.65/aspect}
    lighting.camera_y = {up.x,up.y,up.z,held ? 1 : 0}
    eva_visible = true
}

pose_glove :: proc(k: f32) {
    lighting.glove = eva_pose(right,up,forward,origin-pos)
    s,c := math.sin(k*.5), math.cos(k*.5)
    y,z := up*c+forward*s, forward*c-up*s
    pivot := origin-pos + (up-y)*.092 + (forward-z)*.006
    lighting.fingers = eva_pose(right,y,z,pivot)
}

// Only transforms change each frame. Group identical meshes into a single
// indexed draw in each pass. Up to 36 attached and 16 detached solar sections.
instance_poses: [geometry.Part][64]Eva_Pose
instance_counts: [geometry.Part]int
instance_first: [geometry.Part]u32

place :: proc(part: geometry.Part, p: V, x,y,z: V) {
    instance_poses[part][instance_counts[part]] = eva_pose(x,y,z,p-pos)
    instance_counts[part] += 1
}

place_here :: proc(part: geometry.Part) {
    place(part,origin,ax,ay,az)
}

suit_span :: proc(part: geometry.Part, a,b: V, radius_scale: f32=1) {
    span := b-a
    if linalg.length(span)<.001 {return}
    ref := right
    if abs(linalg.dot(linalg.normalize(span),right))>.95 {ref=up}
    z := linalg.normalize(linalg.cross(ref,span))
    x := linalg.normalize(linalg.cross(span,z))
    place(part,(a+b)*.5,x*radius_scale,span,z*radius_scale)
}

batch_instances :: proc() {
    cursor := 0
    for n, part in instance_counts {
        if n==0 {continue}
        // 0 is procedural geometry, 1..3 are the tool and hand poses.
        instance_first[part] = u32(cursor+4)
        copy(lighting.instances[cursor:cursor+n],instance_poses[part][:n])
        cursor += n
    }
}

draw_eva :: proc(pass: wgpu.RenderPassEncoder) {
    if !eva_visible {return}
    wgpu.RenderPassEncoderSetVertexBuffer(pass,0,eva_vertex_buffer,0,u64(eva_header.vertex_bytes))
    wgpu.RenderPassEncoderSetIndexBuffer(pass,eva_index_buffer,.Uint32,0,u64(eva_header.index_bytes))
    for span, part in eva_header.ranges {
        if part >= .Bus {
            n := instance_counts[part]
            if n>0 {
                wgpu.RenderPassEncoderDrawIndexed(pass,span.count,u32(n),span.first,0,instance_first[part])
            }
            continue
        }
        if part == .Power && !power {continue}
        // Instance zero is the existing projected scene stream.
        pose: u32 = part == .Glove ? 2 : part == .Fingers ? 3 : 1
        wgpu.RenderPassEncoderDrawIndexed(pass,span.count,1,span.first,0,pose)
    }
}
