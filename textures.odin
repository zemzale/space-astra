package astra

import "core:image/jpeg"
import "core:fmt"
import "vendor:wgpu"

materials: wgpu.BindGroup

// Decode one embedded source at a time. Generate the mip chain in-place
// before releasing the CPU copy. All sources are multiples of 256.
upload_map :: proc(data: []byte, mono:=false) -> wgpu.TextureView {
    options:jpeg.Options={.alpha_add_if_missing}
    if mono {options={.do_not_expand_grayscale}}
    img, err := jpeg.load_from_bytes(data,options)
    if err != nil {fmt.panicf("Texture decode failed %v", err)}
    defer jpeg.destroy(img)
    assert(img.channels == (mono ? 1 : 4) && img.depth == 8)
    channels:=img.channels
    w, h := img.width, img.height
    levels :: 9
    tex := wgpu.DeviceCreateTexture(state.device, &{
        usage = {.TextureBinding, .CopyDst}, dimension = ._2D,
        size = {u32(w), u32(h), 1}, format = mono ? .R8Unorm : .RGBA8Unorm,
        mipLevelCount = levels, sampleCount = 1,
    })
    defer wgpu.TextureRelease(tex)
    pixels := img.pixels[:]
    for level in 0..<levels {
        wgpu.QueueWriteTexture(state.queue, &{texture=tex, mipLevel=u32(level)},
            raw_data(pixels), uint(w*h*channels), &{bytesPerRow=u32(channels*w), rowsPerImage=u32(h)},
            &{u32(w),u32(h),1})
        if level+1 == levels {break}
        for y in 0..<h/2 {
            for x in 0..<w/2 {
                for k in 0..<channels {
                    src := (y*w+x)*2*channels+k
                    row := src+channels*w
                    sum := int(pixels[src])+int(pixels[src+channels])+int(pixels[row])+int(pixels[row+channels])
                    pixels[(y*w/2+x)*channels+k] = u8((sum+2)/4)
                }
            }
        }
        w /= 2
        h /= 2
    }
    return wgpu.TextureCreateView(tex,nil)
}

make_materials :: proc() {
    entries: [10]wgpu.BindGroupLayoutEntry
    entries[0] = {binding=0, visibility={.Fragment}, sampler={type=.Filtering}}
    for i in 1..<5 {
        entries[i] = {binding=u32(i), visibility={.Fragment}, texture={sampleType=.Float, viewDimension=._2D}}
    }
    for i in 5..<7 {
        entries[i]={binding=u32(i),visibility={.Fragment},texture={sampleType=.Depth,viewDimension=._2D}}
    }
    entries[7]={binding=7,visibility={.Fragment},sampler={type=.Comparison}}
    entries[8]={binding=8,visibility={.Vertex,.Fragment},buffer={type=.Uniform,minBindingSize=size_of(Lighting)}}
    entries[9]=entries[1]
    entries[9].binding=9
    layout := wgpu.DeviceCreateBindGroupLayout(state.device,&{entryCount=len(entries),entries=&entries[0]})
    defer wgpu.BindGroupLayoutRelease(layout)
    state.pipeline_layout = wgpu.DeviceCreatePipelineLayout(state.device,&{bindGroupLayoutCount=1,bindGroupLayouts=&layout})
    filter := wgpu.DeviceCreateSampler(state.device, &{
        addressModeU=.Repeat, addressModeV=.Repeat, addressModeW=.Repeat,
        magFilter=.Linear, minFilter=.Linear, mipmapFilter=.Linear,
        lodMaxClamp=8, maxAnisotropy=1,
    })
    defer wgpu.SamplerRelease(filter)
    maps := [4][]byte{
        #load("textures/global_land.jpg"), #load("textures/global_clouds.jpg"),
        #load("textures/nor_gl.jpg"), #load("textures/rough.jpg"),
    }
    binds: [10]wgpu.BindGroupEntry
    binds[0] = {binding=0,sampler=filter}
    for data,i in maps {
        binds[i+1] = {binding=u32(i+1),textureView=upload_map(data,i==1)}
    }
    compare:=wgpu.DeviceCreateSampler(state.device,&{
        addressModeU=.ClampToEdge,addressModeV=.ClampToEdge,addressModeW=.ClampToEdge,
        magFilter=.Linear,minFilter=.Linear,mipmapFilter=.Nearest,compare=.LessEqual,maxAnisotropy=1,
    })
    defer wgpu.SamplerRelease(compare)
    binds[5]={binding=5,textureView=shadow_views[0]}
    binds[6]={binding=6,textureView=shadow_views[1]}
    binds[7]={binding=7,sampler=compare}
    binds[8]={binding=8,buffer=light_buffer,size=size_of(Lighting)}
    binds[9]={binding=9,textureView=upload_map(#load("textures/global_night.jpg"),true)}
    defer wgpu.TextureViewRelease(binds[9].textureView)
    materials=wgpu.DeviceCreateBindGroup(state.device,&{layout=layout,entryCount=len(binds),entries=&binds[0]})
    for i in 1..<5 {wgpu.TextureViewRelease(binds[i].textureView)}
}
