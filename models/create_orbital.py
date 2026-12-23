"""Rebuild the editable orbital equipment library. Dimensions are millimetres."""
from pathlib import Path
import runpy

ROOT = Path(__file__).resolve().parent
import sys
sys.path.insert(0,str(ROOT))
from math import cos, sin, pi
from mesh_helpers import finish, part
from mesh_helpers import (
    bpy, Vector, scene, groups, group_collection, band, block, tube, plate,
    chrome, titanium, bronze, cloth, rubber, pad, orange, ice,
)
# Offsets in the Blender workshop only. Each collection has one in-game pivot.
layout = dict(Station=(0,0,3.8), Bus=(-3,0,0), Array=(-1.1,0,0),
              Hatch=(.5,0,0), Board=(2.25,0,0), Socket=(3.25,0,0), Clamp=(3.25,0,-.55),
              Bolt=(3.55,0,0), Watch=(.55,0,-1.7), Boot=(-.05,0,-1.7),
              Leg=(-.6,0,-1.7), Sleeve=(-1.2,0,-1.7))
for key, offset in layout.items():
    group_collection(key)
    groups[key]['fixture'] = offset

shell = finish('Ceramic', (.83,.85,.82))
foil = finish('Foil', (.97,.43,.045),.6,.33)
pv = finish('Cell', (.015,.047,.21),.36,.21)
lens = finish('Lens', (.02,.16,.28),.53,.1)
navy = finish('Ceramic', (.038,.072,.118))
line = finish('Unlit', (.05,.72,.92))


def strut(name,a,b,r,m,n=8):
    ref = (0,1,0) if abs(b[0]-a[0])>abs(b[1]-a[1]) else (1,0,0)
    tube(name,[(*a,r,r),(*b,r,r)],m,n,ref)


def ring(name,y,r,inner,h,m,n=32):
    # Annular bezels leave the bore and optics visible.
    pts,faces=[],[]
    for i in range(n):
        a=2*pi*i/n
        for radius,t in [(r,-h/2),(r,h/2),(inner,h/2),(inner,-h/2)]:
            pts.append((radius*cos(a),y+t,radius*sin(a)))
        for j in range(4):
            k=(j+1)%4
            faces.append((4*i+j,4*i+k,4*((i+1)%n)+k,4*((i+1)%n)+j))
    part(name,pts,faces,m)


# The bus faces local -Z. The optical assembly and work surface have their own frames.
tube('Bus_Multilayer insulation',[(0,0,z,r,r) for z,r in
     [(-686,676),(-574,795),(650,795),(770,686)]],foil,16)
for z in [-602,-303,10,322,647]:
    strut('Bus_Retaining hoop',(0,0,z-12),(0,0,z+12),804,titanium,32)
for i in range(12):
    a=pi*i/6
    x,y=801*cos(a),801*sin(a)
    strut('Bus_Longeron',(x,y,-590),(x,y,649),17,titanium)
    for z in [-480,510]:
        strut('Bus_Tie',(x,y,z),(x,y,z+47),25,bronze)
for z,r,h,m in [(747,735,142,shell),(875,540,70,titanium),(935,434,195,rubber),
                (1128,451,45,bronze),(1173,390,40,navy)]:
    strut('Bus_Thermal module',(0,0,z),(0,0,z+h),r,m,32)
for i in range(-5,6):
    block('Bus_Louver',0,i*54,1220,2*(350**2-(i*54)**2)**.5,21,30,titanium)
for s in [-1,1]:
    strut('Bus_Yoke',(s*700,0,0),(s*1420,0,0),61,titanium,12)
    for x,r,w,m in [(750,204,163,rubber),(910,217,46,shell),(955,130,148,foil),(1105,102,45,bronze)]:
        strut('Bus_Trunnion',(x*s,0,0),((x+w)*s,0,0),r,m,16)
    for j in range(3):
        x,y=s*(690+28*j),448-30*j
        tube('Bus_Harness',[(x*f,y+dy,z,12,12) for f,dy,z in
            [(.86,0,-650),(1,0,-505),(1.05,32,115),(1,0,420),(.88,-8,730)]],
            [rubber,shell,orange][j],8)
    block('Bus_Avionics',s*430,-681,45,244,154,702,navy,14)
    for j in range(9):
        block('Bus_Heat sink',s*430,-765,60*j-197,221,24,20,titanium)
band('Bus_Antenna base',813,0,0,134,134,227,titanium)
strut('Bus_Feed mast',(0,780,0),(0,1510,0),18,titanium)
# Hollow paraboloid with a rolled rim and radial support ribs.
tube('Bus_Reflector',[(0,y,0,r,r) for y,r in [(846,80),(896,230),(962,372),
    (1055,480),(1120,540),(1145,540),(1082,477),(989,369),(923,227),(873,80)]],shell,32)
ring('Bus_Rim',1132,548,530,23,titanium)
for i in range(8):
    a=pi*i/4
    def radial(r,y): return (r*cos(a),y,r*sin(a))
    strut('Bus_Spar',radial(95,825),radial(538,1120),10,titanium)
    if i%2==0: strut('Bus_Stay',radial(513,1134),radial(52,1490),9,bronze)
band('Bus_Receiver',1483,0,0,85,85,60,rubber)

# One detachable wing segment. The shader adds the individual wafer grid.
for x in [-291,291]:
    for y in [-377,377]:
        obj=block('Array_Laminate',x,y,0,573,745,28,pv)
        for loop in obj.data.loops:
            v=obj.data.vertices[loop.vertex_index].co
            obj.data.uv_layers.active.data[loop.index].uv=((v.x-x*.001)/.573+.5,.5-(v.z-y*.001)/.745)
for x in [-590,0,590]:
    block('Array_Rail',x,0,0,18,1560,48,titanium)
for y in [-776,0,776]:
    block('Array_Cross rail',0,y,0,1192,18,49,titanium)
for y in [-628,0,628]:
    strut('Array_Hinge',(-614,y-62,0),(-614,y+62,0),37,bronze)
    block('Array_Lug',-579,y,0,78,68,72,pad,6)
for s in [-1,1]:
    strut('Array_Collector',(s*564,-749,16),(s*564,749,16),5,bronze,6)
    block('Array_Junction',s*471,-695,34,136,82,45,navy,6)


# The docking collar projects toward +Z. Keep the port clear of the two truss wings.
tube('Station_Habitat',[(0,y,0,r,r) for y,r in [(-1810,632),(-1660,940),(-1410,1120),
     (1410,1120),(1660,940),(1810,632)]],shell,32)
for y in [-1480,-1300,-694,694,1300,1480]:
    band('Station_Bulkhead',y,0,0,1144,1144,85,bronze if abs(y)==1300 else titanium,32)
for s in [-1,1]:
    band('Station_Lock',s*1820,0,0,655,655,146,navy,24)
    band('Station_Lock face',s*1894,0,0,521,521,68,titanium,24)
    for i in range(10):
        a=i*pi/5
        x,z=1080*cos(a),1080*sin(a)
        strut('Station_Light strip',(x,784*s,z),(x,1230*s,z),55,line if i%2 else pad)
    for y in [-167,167]:
        strut('Station_Chord',(s*948,y,0),(s*4650,y,0),38,titanium)
    for i in range(10):
        h=(-1)**i*167
        strut('Station_Truss',(s*(1020+i*360),h,0),(s*(1380+i*360),-h,0),24,bronze)
    for j in range(3):
        x=s*(1890+1130*j)
        block('Station_Drive',x,0,0,220,472,210,navy,22)
        for sy in [-1,1]:
            block('Station_Blanket frame',x,sy*961,0,1095,1510,71,titanium)
            for k in range(3):
                block('Station_Power bank',x,sy*(468+493*k),0,1051,470,82,pv)
for z,r,h,m in [(829,841,333,titanium),(1150,770,118,shell),(1261,682,74,rubber),
                (1333,571,40,ice),(1371,519,74,navy),(1444,430,23,titanium)]:
    strut('Station_Docking tunnel',(0,0,z),(0,0,z+h),r,m,32)
for i in range(12):
    a=pi*i/6
    x,y=700*cos(a),700*sin(a)
    strut('Station_Capture latch',(x,y,1255),(x,y,1385),53,bronze,8)
    if i%3==0: block('Station_Beacon',x,y,1398,58,58,28,line)
for i in range(-2,3):
    block('Station_Viewport',i*255,971,1080-27*i*i,203,255,92,navy,26)
    block('Station_Glass',i*255,971,1132-27*i*i,157,196,26,pad,12)

# Sliding hatch, relay board and rotary hardware use local Y as the spindle.
for y,r,h,m in [(683,756,65,titanium),(737,741,66,shell),(781,607,27,titanium),
                (807,590,44,rubber),(849,465,52,shell),(902,433,115,titanium),
                (978,354,74,rubber),(1015,285,32,titanium),(1030,251,19,rubber)]:
    band('Hatch_Barrel',y,0,0,r,r,h,m,48)
for y,r in [(882,445),(922,441),(949,414),(991,354)]:
    ring('Hatch_Focus ring',y,r,r-30,13,rubber,48)
band('Hatch_Objective',1038,0,0,235,235,14,lens,48)
for obj in list(groups['Hatch'].objects):
    if obj.name.startswith('Hatch_Objective'):
        for loop in obj.data.loops:
            v=obj.data.vertices[loop.vertex_index].co
            obj.data.uv_layers.active.data[loop.index].uv=(v.x,1+v.y)
for i in range(12):
    a=pi*i/6
    x,z=661*cos(a),661*sin(a)
    band('Hatch_Captives',783,x,z,39,39,36,titanium,8)
    band('Hatch_Hex drive',802,x,z,17,17,6,rubber,6)
band('Board_Carrier',728,0,0,721,721,107,titanium,48)
band('Board_Backplane',798,0,0,680,680,40,navy,48)
ring('Board_Bumper',795,715,683,44,bronze,48)
for i in range(16):
    a=pi*i/8
    x,z=666*cos(a),666*sin(a)
    band('Board_Captive',821,x,z,14,14,9,titanium,6)
    if i%4==2:
        band('Board_Port',821,x*.89,z*.89,36,36,15,rubber,12)
        band('Board_Contact',830,x*.89,z*.89,23,23,11,bronze,8)
for y,r,h,m in [(825,201,26,titanium),(847,193,25,rubber),(868,136,21,pad),(884,103,15,rubber)]:
    band('Clamp_Restraint',y,0,0,r,r,h,m,32)
for i in range(6):
    a=pi*i/3
    band('Clamp_Capture screw',861,175*cos(a),175*sin(a),9,9,5,bronze,6)
band('Socket_Seat',827,0,0,131,131,24,titanium,24)
for i in range(4):
    a=pi*.5*i+pi/4
    band('Socket_Rivet',840,108*cos(a),108*sin(a),10,10,9,bronze,6)
for y,r,h,m,n in [(903,41,67,rubber,16),(938,59,12,titanium,24),
                   (968,55,64,shell,6),(1000,36,6,titanium,6),(1004,18,4,rubber,6)]:
    band('Bolt_Spindle',y,0,0,r,r,h,m,n)

# Suit segments are one metre long before the game fits them between joints.
for name,r in [('Sleeve',86),('Leg',112)]:
    tube(name+'_Pressure bladder',[(0,y,0,r*k,r*k) for y,k in
         [(-515,.82),(-473,1),(-380,1.04),(-90,1.07),(176,.98),(428,.97),(507,.88)]],cloth,16)
    for j in range(11):
        y=-419+j*82
        rr=r*(1.12-.06*j/10)
        band(name+'_Gore',y,0,0,rr,rr,58,cloth,16)
    for y in [-450,422]:
        band(name+'_Lock',y,0,0,r*1.14,r*1.14,56,pad,16)
        band(name+'_Trim',y+12,0,0,r*1.15,r*1.15,15,orange,16)
    block(name+'_Webbing',0,0,-r*1.08,37,799,12,shell,5)
    for i in [-1,0,1]:
        block(name+'_Loop',0,i*318,-r*1.16,52,29,14,pad,4)
block('Watch_Housing',0,0,0,202,106,133,pad,14)
block('Watch_Seal',0,0,-63,187,94,18,titanium,7)
block('Watch_Screen',0,0,-72,175,83,10,rubber,4)
for x in [-94,94]:
    for y in [-36,36]:
        strut('Watch_Screw',(x,y,-60),(x,y,-68),4,bronze,6)
for y in [-21,0,21]:
    block('Watch_Key',102,y,0,9,16,40,orange if y==0 else rubber,3)
block('Boot_Outsole',0,-93,75,218,49,355,rubber,20)
block('Boot_Toe box',0,-18,105,207,129,285,cloth,39)
block('Boot_Bumper',0,-38,224,208,92,68,pad,20)
band('Boot_Ankle',39,0,0,111,113,151,cloth)
for y in [12,69,101]:
    band('Boot_Cuff',y,0,0,116,118,20,titanium)
for z in [91,139,185]:
    block('Boot_Strap',0,42,z,184,22,25,pad,7)
for i in range(8):
    block('Boot_Tread',0,-121,-67+41*i,202,17,26,pad,5)

for key,offset in layout.items():
    for obj in groups[key].objects:
        obj.location = offset
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        space=area.spaces.active
        space.overlay.show_overlays=False
        space.shading.color_type='MATERIAL'
        space.shading.show_cavity=True
        region=space.region_3d
        region.view_location=(0,0,1.5)
        region.view_distance=14
        region.view_rotation=Vector((.26,-1,-.38)).to_track_quat('-Z','Y')
        region.view_perspective='ORTHO'
bpy.context.view_layer.update()
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'orbital.blend'),compress=True)
runpy.run_path(str(ROOT/'export_eva.py'))['export_eva'](ROOT)
