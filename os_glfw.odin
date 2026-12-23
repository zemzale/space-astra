#+build !js
package astra

import "core:time"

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

	for !glfw.WindowShouldClose(state.os.window) {
		start := time.tick_now()

		glfw.PollEvents()
		a,b:=glfw.GetCursorPos(w)
        if dt>0 { move_pointer(f32(a-x),f32(b-y)) }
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
    if action==glfw.REPEAT {return}
    if key==glfw.KEY_LEFT_CONTROL || key==glfw.KEY_RIGHT_CONTROL {
        input_key(CTRL,action==glfw.PRESS)
    } else {input_key(key,action==glfw.PRESS)}
}
button_callback :: proc "c" (w:glfw.WindowHandle,button,action,mods:i32){
    context=state.ctx
    if button==0 {input_key(MOUSE,action==glfw.PRESS)}
}
