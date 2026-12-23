#+build !js
package astra

import "core:time"
import "core:os"
import "core:mem"

import "vendor:glfw"
import "vendor:wgpu"
import "vendor:wgpu/glfwglue"

OS :: struct {
	window: glfw.WindowHandle,
}

SMOKE :: #config(ASTRA_SMOKE,false)
os_init :: proc() {
	if !glfw.Init() {
		panic("[glfw] init failure")
	}

	glfw.WindowHint(glfw.CLIENT_API, glfw.NO_API)
	when SMOKE {glfw.WindowHint(glfw.VISIBLE,glfw.FALSE)}
	state.os.window = glfw.CreateWindow(1280, 720, "ASTRA   /   Orbital Service", nil, nil)

	glfw.SetFramebufferSizeCallback(state.os.window, size_callback)
}

os_run :: proc() {
	dt: f32
    w:=state.os.window
    when !SMOKE {glfw.SetInputMode(w,glfw.CURSOR,glfw.CURSOR_DISABLED)}
    glfw.SetKeyCallback(w,key_callback)
    glfw.SetMouseButtonCallback(w,button_callback)
    x,y:=glfw.GetCursorPos(w)
    was_paused:=false

	for !glfw.WindowShouldClose(state.os.window) {
		start := time.tick_now()

		glfw.PollEvents()
		a,b:=glfw.GetCursorPos(w)
        if paused && sliding {
            menu_cursor(w,true)
        } else if dt>0 && !paused && !was_paused {move_pointer(f32(a-x),f32(b-y))}
        was_paused=paused
        x,y=a,b

        if glfw.GetKey(w,glfw.KEY_ESCAPE)==glfw.PRESS {break}
        frame(dt)
        when SMOKE {
            if t>.35 {break}
        }

		dt = f32(time.duration_seconds(time.tick_since(start)))
	}

	finish()

	glfw.DestroyWindow(state.os.window)
	glfw.Terminate()
}

os_get_framebuffer_size :: proc() -> (width, height: u32) {
	iw, ih := glfw.GetFramebufferSize(state.os.window)
	return u32(iw), u32(ih)
}

os_get_surface :: proc(instance: wgpu.Instance) -> wgpu.Surface {
	return glfwglue.GetSurface(instance, state.os.window)
}

@(private="file")
size_callback :: proc "c" (window: glfw.WindowHandle, width, height: i32) {
	resize()
}

key_callback :: proc "c" (w:glfw.WindowHandle,key,scan,action,mods:i32){
    context=state.ctx
    if action==glfw.REPEAT && (!paused || key<glfw.KEY_RIGHT || key>glfw.KEY_UP) {return}
    if paused && action!=glfw.RELEASE {
        switch key {
        case glfw.KEY_UP: physical_input(38,true);return
        case glfw.KEY_DOWN: physical_input(40,true);return
        case glfw.KEY_LEFT: physical_input(37,true);return
        case glfw.KEY_RIGHT: physical_input(39,true);return
        case glfw.KEY_ENTER: physical_input(13,true);return
        }
    }
    if key==glfw.KEY_LEFT_CONTROL || key==glfw.KEY_RIGHT_CONTROL {
        physical_input(CTRL,action==glfw.PRESS)
    } else {physical_input(key,action==glfw.PRESS)}
}
button_callback :: proc "c" (w:glfw.WindowHandle,button,action,mods:i32){
    context=state.ctx
    if paused && button==0 {menu_cursor(w,action==glfw.PRESS);return}
    if button==0 {input_key(MOUSE,action==glfw.PRESS)}
}

os_pause :: proc(on:bool){
    if state.os.window!=nil {
        glfw.SetInputMode(state.os.window,glfw.CURSOR,on ? glfw.CURSOR_NORMAL : glfw.CURSOR_DISABLED)
    }
}
menu_cursor :: proc(w:glfw.WindowHandle,down:bool){
    x,y:=glfw.GetCursorPos(w)
    _,h:=glfw.GetWindowSize(w)
    if h>0 {menu_pointer(f32(x)*720/f32(h),f32(y)*720/f32(h),down)}
}

PROFILE_PATH :: "astra-profile-v1.dat"
read_profile :: proc()->(p:Profile){
    data,err:=os.read_entire_file(PROFILE_PATH,context.temp_allocator)
    if err==nil && len(data)==size_of(Profile) {copy(mem.byte_slice(&p,size_of(Profile)),data)}
    return
}
write_profile :: proc(p:Profile)->bool {
    data:=p
    return os.write_entire_file(PROFILE_PATH,mem.byte_slice(&data,size_of(Profile)))==nil
}
