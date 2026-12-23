package astra


import "vendor:wgpu"
import "core:math"

// Camera-relative data shared by the BRDF and the lens pass.
Reflector :: struct {
    center, wing, normal: [4]f32,
}
Lighting :: struct {
    sun_screen: [4]f32,
    objects: [6]Reflector,
    orbit: Orbit,
    beam:[4]f32,
    camera_x,camera_y:[4]f32,
    tool,glove,fingers: Eva_Pose,
    instances: [192]Eva_Pose,
    shake: [4]f32,
}
lighting: Lighting
light_buffer: wgpu.Buffer
shadow_views: [2]wgpu.TextureView
shadow_pipes: [2]wgpu.RenderPipeline
shadow_groups: [2]wgpu.BindGroup
shadow_end: int
hdr: wgpu.TextureView
bloom: [4]wgpu.TextureView
post_pipes: [3]wgpu.RenderPipeline
post_groups: [5]wgpu.BindGroup
post_sampler: wgpu.Sampler

update_lighting :: proc(){
    batch_instances()
    lighting.beam={forward.x,forward.y,forward.z,light_on ? 1 : 0}
    dir:=view(lighting.orbit.sun.xyz)
    scale:=.825/max(.01,dir.z)
    // A brief flash only as the sun rises. The lens pass checks occlusion.
    sun:=lighting.orbit.sun
    flash:f32=0
    if sun.z>0 {flash=smooth((sun.w+.006)/.012)*(1-smooth(sun.w/.045))}
    lighting.sun_screen={.5+dir.x*scale/aspect,.5-dir.y*scale,dir.z,flash}
    lighting.shake={}
    if shake_enabled && !paused {
        force:=.011*math.pow(impact/.46,2)+.004*math.pow(ratchet_kick/.16,2)
        lighting.shake={force*math.sin(95*t)/aspect,force*math.cos(78*t),0,0}
    }
    wgpu.QueueWriteBuffer(state.queue,light_buffer,0,&lighting,size_of(lighting))
}

target_view :: proc(w,h:u32,format:wgpu.TextureFormat,samples:u32=1)->wgpu.TextureView {
    usage:wgpu.TextureUsageFlags={.RenderAttachment}
    if samples==1 {usage+={.TextureBinding}}
    tex:=wgpu.DeviceCreateTexture(state.device,&{usage=usage,dimension=._2D,
        size={w,h,1},format=format,mipLevelCount=1,sampleCount=samples})
    defer wgpu.TextureRelease(tex)
    return wgpu.TextureCreateView(tex,nil)
}

make_lighting :: proc(layout:^wgpu.VertexBufferLayout){
    light_buffer=wgpu.DeviceCreateBuffer(state.device,&{size=size_of(Lighting),usage={.Uniform,.CopyDst}})
    for i in 0..<2 {
        side:u32=i==0 ? 3072 : 1024
        shadow_views[i]=target_view(side,side,.Depth32Float)
        shadow_pipes[i]=wgpu.DeviceCreateRenderPipeline(state.device,&{
            vertex={module=state.module,entryPoint=i==0 ? "shadow_far" : "shadow_near",bufferCount=1,buffers=layout},
            depthStencil=&{format=.Depth32Float,depthWriteEnabled=.True,depthCompare=.Less,
                           depthBias=2,depthBiasSlopeScale=1.1},
            primitive={topology=.TriangleList},multisample={count=1,mask=0xffffffff},
        })
        shadow_layout:=wgpu.RenderPipelineGetBindGroupLayout(shadow_pipes[i],0)
        shadow_groups[i]=wgpu.DeviceCreateBindGroup(state.device,&{
            layout=shadow_layout,entryCount=1,entries=&wgpu.BindGroupEntry{
                binding=8,buffer=light_buffer,size=size_of(Lighting),
            },
        })
        wgpu.BindGroupLayoutRelease(shadow_layout)
    }
    post_sampler=wgpu.DeviceCreateSampler(state.device,&{
        addressModeU=.ClampToEdge,addressModeV=.ClampToEdge,addressModeW=.ClampToEdge,
        magFilter=.Linear,minFilter=.Linear,mipmapFilter=.Nearest,maxAnisotropy=1,
    })
    shader:=wgpu.DeviceCreateShaderModule(state.device,&{
        nextInChain=&wgpu.ShaderSourceWGSL{sType=.ShaderSourceWGSL,code=#load("lens.wgsl",string)},
    })
    defer wgpu.ShaderModuleRelease(shader)
    names:=[3]string{"bright","downsample","composite"}
    for name,i in names {
        post_pipes[i]=wgpu.DeviceCreateRenderPipeline(state.device,&{
            vertex={module=shader,entryPoint=i==2 ? "lens_vertex" : "fullscreen"},
            fragment=&{module=shader,entryPoint=name,targetCount=1,
                targets=&wgpu.ColorTargetState{format=i==2 ? state.config.format : .RGBA16Float,
                                               writeMask=wgpu.ColorWriteMaskFlags_All}},
            primitive={topology=.TriangleList},multisample={count=1,mask=0xffffffff},
        })
    }
    make_targets()
}

drop_targets :: proc(){
    for group in post_groups {wgpu.BindGroupRelease(group)}
    for view in bloom {wgpu.TextureViewRelease(view)}
    wgpu.TextureViewRelease(msaa)
    wgpu.TextureViewRelease(depth)
    wgpu.TextureViewRelease(hdr)
}

make_targets :: proc(){
    if depth!=nil {drop_targets()}
    w,h:=state.config.width,state.config.height
    depth=target_view(w,h,.Depth24Plus,4)
    msaa=target_view(w,h,.RGBA16Float,4)
    hdr=target_view(w,h,.RGBA16Float)
    for &view in bloom {
        w,h=max(1,w/2),max(1,h/2)
        view=target_view(w,h,.RGBA16Float)
    }
    for i in 0..<len(post_groups) {
        final:=i==len(bloom)
        pipe:=post_pipes[final ? 2 : min(i,1)]
        layout:=wgpu.RenderPipelineGetBindGroupLayout(pipe,0)
        source:=hdr
        if !final && i>0 {source=bloom[i-1]}
        entries:=[7]wgpu.BindGroupEntry{
            {binding=0,sampler=post_sampler},{binding=1,textureView=source},
            {binding=2,textureView=bloom[0]},{binding=3,textureView=bloom[1]},
            {binding=4,textureView=bloom[2]},{binding=5,textureView=bloom[3]},
            {binding=6,buffer=light_buffer,size=size_of(Lighting)},
        }
        post_groups[i]=wgpu.DeviceCreateBindGroup(state.device,&{
            layout=layout,entryCount=final ? 7 : 2,entries=&entries[0],
        })
        wgpu.BindGroupLayoutRelease(layout)
    }
}

draw_shadows :: proc(encoder:wgpu.CommandEncoder){
    if shadow_end<=3 {return}
    for view,i in shadow_views {
        pass:=wgpu.CommandEncoderBeginRenderPass(encoder,&{
            depthStencilAttachment=&{view=view,depthLoadOp=.Clear,depthStoreOp=.Store,depthClearValue=1},
        })
        wgpu.RenderPassEncoderSetPipeline(pass,shadow_pipes[i])
        wgpu.RenderPassEncoderSetBindGroup(pass,0,shadow_groups[i])
        wgpu.RenderPassEncoderSetVertexBuffer(pass,0,buffer,0,size_of(vertices))
        wgpu.RenderPassEncoderDraw(pass,u32(shadow_end-3),1,3,0)
        draw_eva(pass)
        wgpu.RenderPassEncoderEnd(pass)
        wgpu.RenderPassEncoderRelease(pass)
    }
}

draw_lens :: proc(encoder:wgpu.CommandEncoder,frame:wgpu.TextureView){
    for group,i in post_groups {
        final:=i==len(bloom)
        target:=frame
        if !final {target=bloom[i]}
        pass:=wgpu.CommandEncoderBeginRenderPass(encoder,&{
            colorAttachmentCount=1,colorAttachments=&wgpu.RenderPassColorAttachment{
                view=target,loadOp=.Clear,storeOp=.Store,depthSlice=wgpu.DEPTH_SLICE_UNDEFINED,
            },
        })
        wgpu.RenderPassEncoderSetPipeline(pass,post_pipes[final ? 2 : min(i,1)])
        wgpu.RenderPassEncoderSetBindGroup(pass,0,group)
        wgpu.RenderPassEncoderDraw(pass,3,1,0,0)
        wgpu.RenderPassEncoderEnd(pass)
        wgpu.RenderPassEncoderRelease(pass)
    }
}

drop_lighting :: proc(){
    drop_targets()
    for view in shadow_views {wgpu.TextureViewRelease(view)}
    for group in shadow_groups {wgpu.BindGroupRelease(group)}
    for pipe in shadow_pipes {wgpu.RenderPipelineRelease(pipe)}
    for pipe in post_pipes {wgpu.RenderPipelineRelease(pipe)}
    wgpu.SamplerRelease(post_sampler)
    wgpu.BufferRelease(light_buffer)
}
