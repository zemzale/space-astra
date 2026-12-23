package astra

import "base:runtime"

import "core:fmt"

import "vendor:wgpu"

state: struct {
	ctx: runtime.Context,
	os:  OS,

	instance:        wgpu.Instance,
	surface:         wgpu.Surface,
	adapter:         wgpu.Adapter,
	device:          wgpu.Device,
	config:          wgpu.SurfaceConfiguration,
	queue:           wgpu.Queue,
	module:          wgpu.ShaderModule,
	pipeline_layout: wgpu.PipelineLayout,
	pipeline:        wgpu.RenderPipeline,
}

main :: proc() {
	state.ctx = context

	os_init()
    restore_profile()

	state.instance = wgpu.CreateInstance(nil)
	if state.instance == nil {
		panic("WebGPU is not supported")
	}
	state.surface = os_get_surface(state.instance)

	wgpu.InstanceRequestAdapter(state.instance, &{ compatibleSurface = state.surface }, { callback = on_adapter })

	on_adapter :: proc "c" (status: wgpu.RequestAdapterStatus, adapter: wgpu.Adapter, message: string, userdata1: rawptr, userdata2: rawptr) {
		context = state.ctx
		if status != .Success || adapter == nil {
			fmt.panicf("request adapter failure: [%v] %s", status, message)
		}
		state.adapter = adapter
		wgpu.AdapterRequestDevice(adapter, nil, { callback = on_device })
	}

	on_device :: proc "c" (status: wgpu.RequestDeviceStatus, device: wgpu.Device, message: string, userdata1: rawptr, userdata2: rawptr) {
		context = state.ctx
		if status != .Success || device == nil {
			fmt.panicf("request device failure: [%v] %s", status, message)
		}
		state.device = device 

		width, height := os_get_framebuffer_size()

		canvas_format: wgpu.TextureFormat = .BGRA8Unorm
		when ODIN_OS == .JS {
			// Odin's web bridge exposes getPreferredCanvasFormat() as the sole format.
			caps, result := wgpu.SurfaceGetCapabilities(state.surface, state.adapter)
			if result != .Success || caps.formatCount == 0 {
				panic("No WebGPU canvas format")
			}
			canvas_format = caps.formats[0]
			wgpu.SurfaceCapabilitiesFreeMembers(caps)
		}
		state.config = wgpu.SurfaceConfiguration {
			device      = state.device,
			usage       = { .RenderAttachment },
			format      = canvas_format,
			width       = width,
			height      = height,
			presentMode = .Fifo,
			alphaMode   = .Opaque,
		}
		wgpu.SurfaceConfigure(state.surface, &state.config)

		state.queue = wgpu.DeviceGetQueue(state.device)

		shader :: #load("orbit.wgsl", string)
        buffer = wgpu.DeviceCreateBuffer(device,&{size=size_of(vertices),usage={.Vertex,.CopyDst}})
        attrs := [4]wgpu.VertexAttribute{{format=.Float32x4},{format=.Float32x4,offset=16,shaderLocation=1},
            {format=.Float32x4,offset=32,shaderLocation=2},{format=.Float32x4,offset=48,shaderLocation=3}}
        layout := wgpu.VertexBufferLayout{stepMode=.Vertex,arrayStride=size_of(Vertex),attributeCount=len(attrs),attributes=&attrs[0]}
        state.module = wgpu.DeviceCreateShaderModule(state.device, &{
			nextInChain = &wgpu.ShaderSourceWGSL{
				sType = .ShaderSourceWGSL,
				code  = shader,
			},
		})

		make_lighting(&layout)
        make_materials()
        make_eva()
		state.pipeline = wgpu.DeviceCreateRenderPipeline(state.device, &{
			layout = state.pipeline_layout,
			depthStencil=&{format=.Depth24Plus,depthWriteEnabled=.True,depthCompare=.LessEqual},
        vertex = {bufferCount=1,buffers=&layout,
				module     = state.module,
				entryPoint = "vs_main",
			},
			fragment = &{
				module      = state.module,
				entryPoint  = "fs_main",
				targetCount = 1,
				targets     = &wgpu.ColorTargetState{
					format    = .RGBA16Float,
					writeMask = wgpu.ColorWriteMaskFlags_All,
				},
			},
			primitive = {
				topology = .TriangleList,

			},
			multisample = {
				count = 4,
				mask  = 0xFFFFFFFF,
			},
		})

		os_run()
	}
}

resize :: proc "c" () {
	context = state.ctx

	if state.device == nil {return}
    w,h := os_get_framebuffer_size()
    if w*h==0 {return}
    state.config.width, state.config.height = w,h
    make_targets()
	wgpu.SurfaceConfigure(state.surface, &state.config)
}

frame :: proc "c" (dt: f32) {
	context = state.ctx

	defer free_all(context.temp_allocator)
    if paused {
        count,shadow_end,eva_visible=0,0,false
        instance_counts={}
        aspect=f32(state.config.width)/f32(state.config.height)
        rect(0,0,720*aspect,720,black)
        draw_pause()
    } else {
        advance_orbit(min(dt,0.25))
        update(min(dt,0.05))
    }
    save_changes()
    update_lighting()
    wgpu.QueueWriteBuffer(state.queue,buffer,0,&vertices[0],uint(count*size_of(Vertex)))
    surface_texture := wgpu.SurfaceGetCurrentTexture(state.surface)
	switch surface_texture.status {
	case .SuccessOptimal, .SuccessSuboptimal:
		// All good, could handle suboptimal here.
	case .Timeout, .Outdated, .Lost:
		// Skip this frame, and re-configure surface.
		if surface_texture.texture != nil {
			wgpu.TextureRelease(surface_texture.texture)
		}
		resize()
		return
	case .Occluded:
		// Window is occluded (e.g. minimized), skip this frame.
		return
	case .Error:
		// Fatal error
		fmt.panicf("[astra] get_current_texture status=%v", surface_texture.status)
	}
	defer wgpu.TextureRelease(surface_texture.texture)

	frame := wgpu.TextureCreateView(surface_texture.texture, nil)
	defer wgpu.TextureViewRelease(frame)

	command_encoder := wgpu.DeviceCreateCommandEncoder(state.device, nil)
	defer wgpu.CommandEncoderRelease(command_encoder)

	draw_shadows(command_encoder)
    render_pass_encoder := wgpu.CommandEncoderBeginRenderPass(
		command_encoder, &{
			depthStencilAttachment=&{view=depth,depthLoadOp=.Clear,depthStoreOp=.Store,depthClearValue=1},
            colorAttachmentCount = 1,
			colorAttachments     = &wgpu.RenderPassColorAttachment{
				view       = msaa,
                resolveTarget = hdr,
				loadOp     = .Clear,
				storeOp    = .Discard,
				depthSlice = wgpu.DEPTH_SLICE_UNDEFINED,
				clearValue = { 0, 1, 0, 1 },
			},
		},
	)

	wgpu.RenderPassEncoderSetPipeline(render_pass_encoder, state.pipeline)
	wgpu.RenderPassEncoderSetBindGroup(render_pass_encoder,0,materials)
    wgpu.RenderPassEncoderSetVertexBuffer(render_pass_encoder,0,buffer,0,size_of(vertices))
    wgpu.RenderPassEncoderDraw(render_pass_encoder, vertexCount=u32(count), instanceCount=1, firstVertex=0, firstInstance=0)
    draw_eva(render_pass_encoder)

	wgpu.RenderPassEncoderEnd(render_pass_encoder)
	wgpu.RenderPassEncoderRelease(render_pass_encoder)

	draw_lens(command_encoder,frame)
    command_buffer := wgpu.CommandEncoderFinish(command_encoder, nil)
	defer wgpu.CommandBufferRelease(command_buffer)

	wgpu.QueueSubmit(state.queue, { command_buffer })
	wgpu.SurfacePresent(state.surface)
}

finish :: proc() {
	drop_lighting()
    wgpu.BindGroupRelease(materials)
    wgpu.BufferRelease(buffer)
    wgpu.BufferRelease(eva_vertex_buffer)
    wgpu.BufferRelease(eva_index_buffer)
    wgpu.RenderPipelineRelease(state.pipeline)
	wgpu.PipelineLayoutRelease(state.pipeline_layout)
	wgpu.ShaderModuleRelease(state.module)
	wgpu.QueueRelease(state.queue)
	wgpu.DeviceRelease(state.device)
	wgpu.AdapterRelease(state.adapter)
	wgpu.SurfaceRelease(state.surface)
	wgpu.InstanceRelease(state.instance)
}

buffer: wgpu.Buffer
depth,msaa: wgpu.TextureView
