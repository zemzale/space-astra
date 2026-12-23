package astra

import "base:runtime"

import "core:sys/wasm/js"

import "vendor:wgpu"

OS :: struct {
	initialized: bool,
}

os_init :: proc() {
	ok := js.add_window_event_listener(.Resize, nil, size_callback)
	assert(ok)
}

// NOTE: frame loop is done by the runtime.js repeatedly calling `step`.
os_run :: proc() {
	state.os.initialized = true
}

@(private="file", export)
step :: proc(dt: f32) -> bool {
	if !state.os.initialized {
		return true
	}

	frame(dt)
	return true
}

os_get_framebuffer_size :: proc() -> (width, height: u32) {
	rect := js.get_bounding_client_rect("body")
	dpi := js.device_pixel_ratio()
	return u32(f64(rect.width) * dpi), u32(f64(rect.height) * dpi)
}

os_get_surface :: proc(instance: wgpu.Instance) -> wgpu.Surface {
	return wgpu.InstanceCreateSurface(
		instance,
		&wgpu.SurfaceDescriptor{
			nextInChain = &wgpu.SurfaceSourceCanvasHTMLSelector{
				sType = .SurfaceSourceCanvasHTMLSelector,
				selector = "#wgpu-canvas",
			},
		},
	)
}

@(private="file", fini)
os_fini :: proc "contextless" () {
	context = runtime.default_context()
	js.remove_window_event_listener(.Resize, nil, size_callback)

	finish()
}

@(private="file")
size_callback :: proc(e: js.Event) {
	resize()
}

@(export)
control :: proc "c" (key:i32,down:i32,x,y:f32){
    context=state.ctx
    if key== -1 {if paused {menu_pointer(x,y,down!=0)}; return}
    if key== -2 {sliding=false; if !paused {pause_game(true)}; return}
    if key== -3 {if paused && sliding {menu_pointer(x,y,true)}; return}
    physical_input(key,down!=0)
    if !paused && (x!=0 || y!=0) {move_pointer(x,y)}
}

@(export)
is_paused :: proc "c" () -> i32 {return i32(paused)}

foreign import storage "fx"
foreign storage {
    profile_io :: proc "contextless" (ptr:rawptr, size,write:i32)->i32 ---
}
read_profile :: proc()->(p:Profile){
    profile_io(&p,size_of(Profile),0)
    return
}
write_profile :: proc(p:Profile)->bool {
    data:=p
    return profile_io(&data,size_of(Profile),1)!=0
}
