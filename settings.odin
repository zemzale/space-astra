package astra

import "core:fmt"
import "core:math"

// Gameplay continues to consume logical keys. Physical keys are translated once.
ACTIONS :: "WSAD CQEXFRJBUHLGVTMO"
actions := ACTIONS
letters := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
action_names := [?]string{
    "FORWARD","REVERSE","LEFT","RIGHT","ASCEND","DESCEND","ROLL LEFT",
    "ROLL RIGHT","BRAKE","INSPECT / EXIT","GRIP / USE","DOCK","BOOTS",
    "EQUIPMENT","HELP","LIGHT","STABILIZE","SCAN","TETHER","MATCH","ORBIT RATE",
}
#assert(len(ACTIONS)==len(action_names))
bindings: [len(ACTIONS)]u8
sensitivity := 100
shake_enabled := true
paused, capture_key, sliding: bool
menu_row: int
storage_failed: bool
saved: Profile

key_name :: proc(logical:u8)->string {
    k:=logical
    for b,i in bindings {
        if actions[i]==logical && b!=0 {k=b;break}
    }
    if k==' ' {return "SPACE"}
    return letters[int(k)-65:int(k)-64]
}

defaults :: proc(){
    for &b,i in bindings {b=actions[i]}
    sensitivity=100
    shake_enabled=true
}

bind_action :: proc(index:int, k:u8){
    for &b,i in bindings {
        if b==k {b=bindings[index];break}
    }
    bindings[index]=k
}

pause_game :: proc(on:bool){
    paused=on
    keys,taps={},{}
    set_down(&service)
    capture_key,sliding=false,false
    service.drag=0
    menu_row=0
    when ODIN_OS!=.JS {os_pause(on)}
}

LAST_ROW :: len(ACTIONS)+3
menu_activate :: proc(){
    switch menu_row {
    case 0: pause_game(false)
    case 1: sensitivity=100
    case 2: shake_enabled= !shake_enabled
    case LAST_ROW: defaults()
    case: capture_key=true
    }
}

physical_input :: proc(k:i32,down:bool){
    if k=='P' && down {
        if capture_key {capture_key=false;return}
        pause_game(!paused)
        return
    }
    if paused {
        if !down {return}
        if capture_key {
            if k==' ' || (k>='A' && k<='Z') {
                bind_action(menu_row-3,u8(k))
                capture_key=false
            }
            return
        }
        switch k {
        case 38: menu_row=(menu_row+LAST_ROW)%(LAST_ROW+1)
        case 40: menu_row=(menu_row+1)%(LAST_ROW+1)
        case 37,39:
            if menu_row==1 {sensitivity=clamp(sensitivity+(k==37 ? -5 : 5),25,250)}
            else if menu_row==2 {shake_enabled= !shake_enabled}
            else if menu_row>=3 && menu_row<LAST_ROW {
                other:=menu_row+(menu_row<14 ? 11 : -11)
                if other<LAST_ROW {menu_row=other}
            }
        case 13: menu_activate()
        }
        return
    }
    if k==' ' || (k>='A' && k<='Z') {
        for b,i in bindings {
            if i32(b)==k {input_key(i32(actions[i]),down);return}
        }
        return
    }
    input_key(k,down)
}

menu_pointer :: proc(x,y:f32,pressed_now:bool){
    cx:=360*aspect
    if sliding {
        sensitivity=clamp(int(math.round(25+225*(x-cx+65)/242)),25,250)
        if !pressed_now {sliding=false}
        return
    }
    if !pressed_now {return}
    capture_key=false
    if abs(x-cx)>315 {return}
    if y>=113 && y<158 && x>=cx-75 && x<=cx+187 {
        menu_row=1
        sliding=true
        sensitivity=clamp(int(math.round(25+225*(x-cx+65)/242)),25,250)
        return
    }
    if y>=158 && y<198 {menu_row=2}
    else if y>=244 && y<574 {
        row:=3+int((y-244)/30)+(x>=cx ? 11 : 0)
        if row>=LAST_ROW {return}
        menu_row=row
    } else if y>=592 && y<642 {menu_row=x<cx ? 0 : LAST_ROW}
    else {return}
    menu_activate()
}

draw_pause :: proc(){
    cx:=360*aspect
    rect(cx-330,31,660,658,PANEL)
    rect(cx-330,31,5,658,cyan)
    label(cx-300,54,"ASTRA   /   PAUSED",white,3)
    label(cx+110,62,storage_failed ? "SAVE UNAVAILABLE" : "AUTO SAVE ON",storage_failed ? orange : cyan,1.65)
    rect(cx-301,97,602,2,MUTED)
    label(cx-296,126,"MOUSE SENSITIVITY",menu_row==1 ? cyan : white,1.9)
    fill:=242*f32(sensitivity-25)/225
    rect(cx-65,132,242,5,MUTED)
    rect(cx-65,132,fill,5,cyan)
    rect(cx-70+fill,125,10,19,white)
    label(cx+205,126,fmt.tprintf("%d",sensitivity/100),cyan,1.75)
    rect(cx+216,136,2,2,cyan)
    label(cx+220,126,fmt.tprintf("%02d X",sensitivity%100),cyan,1.75)
    label(cx-296,167,"CAMERA SHAKE",menu_row==2 ? cyan : white,1.9)
    label(cx+205,167,shake_enabled ? "ON" : "OFF",cyan,1.8)
    label(cx-296,211,capture_key ? "PRESS A LETTER OR SPACE   /   P CANCELS" : "KEY BINDINGS   /   SELECT TO CHANGE",orange,1.72)
    for name,i in action_names {
        x:=cx-300+f32(i/11)*310
        y:=244+30*f32(i%11)
        focus:=menu_row==i+3
        rect(x,y,290,27,focus ? MUTED : black)
        label(x+9,y+7,name,white,1.62)
        label(x+215,y+7,focus && capture_key ? "---" : key_name(actions[i]),cyan,1.66)
    }
    for i in 0..<2 {
        x:=cx-300+310*f32(i)
        focus:=menu_row==(i==0 ? 0 : LAST_ROW)
        rect(x,592,290,44,focus ? cyan : black)
        label(x+22,606,i==0 ? "RESUME   /   P" : "RESTORE DEFAULTS",focus ? black : white,2)
    }
    label(cx-296,655,"ARROWS TO NAVIGATE   /   ENTER TO SELECT   /   DUPLICATES SWAP",MUTED,1.55)
}
