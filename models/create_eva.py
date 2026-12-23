"""Recreate the EVA source scene and game export."""
from pathlib import Path
import runpy

ROOT = Path(__file__).resolve().parent
import sys
sys.path.insert(0,str(ROOT))
from mesh_helpers import (
    bpy, Vector, scene, groups, group_collection, band, block, tube, plate,
    chrome, titanium, bronze, cloth, rubber, pad, orange, ice,
)
for group in ['Wrench','Power','Left','Fingers','Grip']:
    group_collection(group)

# A 100 mm jaw opening on the service spindle at 376 mm.
edge = [(30,-140),(30,14),(27,164),(30,223),(38,249),(61,265),(86,280),
        (101,300),(109,326),(109,351),(102,385),(86,412),(65,434),(51,434),
        (50,425),(50,345),(43,336),(23,325),(0,322)]
plate('Wrench_Drop forged body',edge+[(-x,y) for x,y in edge[-2::-1]],0,42,chrome,5)
for sign in [-1,1]:
    plate('Wrench_Recess border',[(-20,8),(20,8),(18,203),(12,224),(-12,224),(-18,203)],sign*21,3,titanium,1)
    plate('Wrench_Web',[(-14,12),(14,12),(12,200),(8,214),(-8,214),(-12,200)],sign*23,2,rubber,.7)
    for i in range(5):
        block('Wrench_Grip inlay',0,40+i*13,sign*24,23,4,2,titanium,.7)
    for x in (-1,1):
        plate('Wrench_Cheek',[ (x*a,b) for a,b in [(56,297),(76,303),(94,328),(92,359),(83,376),(76,345),(69,323)] ],sign*21,2,titanium,.6)
    block('Wrench_Witness stripe',0,193,sign*24,18,6,2,orange,.6)
band('Wrench_Elastomer',-102,0,0,50,48,195,rubber)
for y in [-194,-184,-12,-2]:
    band('Wrench_Ferrule',y,0,0,52,50,8,bronze if y==-2 else titanium)
band('Power_Actuator',94,0,0,49,42,143,titanium)
for y in [33,45,138,150]:
    band('Power_Gasket',y,0,0,51,44,7,ice if y in [45,138] else rubber)
block('Power_Indicator',0,91,-42,40,77,9,rubber,3)
for i in range(5):
    block('Power_Cell',0,65+i*13,-47,27,6,2,ice)

# Right gauntlet. Four fingers wrap around the front of the rubber handle.
tube('Grip_Palm',[(56,-277,0,94,83),(60,-221,2,97,82),(69,-170,7,90,81),
                  (84,-89,9,71,75),(85,-48,5,55,59),(82,-37,6,40,47)],cloth,16,squareness=.75)
for y,r,h,mat in [(-280,118,45,cloth),(-265,123,24,titanium),(-250,120,9,bronze),
                  (-237,111,15,rubber),(-226,112,12,cloth),(-214,110,9,cloth)]:
    band('Grip_Wrist lock',y,59,0,r,r*.91,h,mat)
for j in range(4):
    y = -172+j*41
    length = [43,54,57,51][j]
    tube('Grip_Finger',[(96,y,1,18,24),(84,y,-46,22,25),(54,y,-66,22,23),
        (16,y,-72,21,22),(-24,y,-63,20,20),(-length,y,-38,19,19),
        (-length-9,y,-13,17,17),(-length-10,y,1,10,10)],cloth,12,(0,1,0),.78,cap_from=4)
    block('Grip_Knuckle guard',30,y,-91,46,29,11,pad,5)
    for x in [20,32,44]:
        block('Grip_Tread',x,y,-97,5,21,3,rubber,1)
tube('Grip_Thumb',[(122,-154,-22,35,38),(121,-117,-64,34,32),(95,-77,-91,31,31),
    (57,-43,-102,28,29),(25,-32,-100,24,25),(11,-31,-98,13,16),
    (7,-31,-98,9,9)],cloth,12,(0,0,1),cap_from=3)
block('Grip_Latch',57,-263,-111,69,32,16,rubber,5)
block('Grip_Release',57,-263,-120,48,18,8,orange,3)

# Left dorsal glove. The last two phalanges pivot as a group around y=92.
tube('Left_Palm',[(0,-87,-20,62,47),(0,-51,-7,68,43),(-3,-8,0,74,42),
    (-3,35,1,74,39),(-3,56,4,65,30)],cloth,16,squareness=.68)
for y,r in [(-76,81),(-64,79),(-52,77)]:
    band('Left_Bellows',y,0,-13,r,55,12,cloth)
for j in range(4):
    x = -54+j*34
    y = [121,139,145,135][j]
    dx = (j-1.6)*5
    tube('Left_Proximal',[(x,31,0,18,24),(x,55,0,18,23),(x+dx*.5,78,1,16,19),
        (x+dx,95,6,15,17)],cloth,12,squareness=.76)
    x+=dx
    band('Left_Joint',88,x,5,16,18,9,rubber,12)
    tube('Fingers_Distal',[(x,89,6,15,17),(x,100,8,16,18),(x,y-9,19,15,16),
        (x,y,30,14,14),(x,y+4,37,11,11),(x,y+5,41,6,6)],cloth,12,cap_from=2)
    block('Left_Knuckle',x-dx,42,-30,29,30,16,pad,7)
    for h in [61,69,77]:
        block('Left_Pleat',x-dx*.45,h,-18,23,4,5,cloth,1.8)
tube('Left_Thumb',[(43,-29,0,32,31),(70,-6,9,28,29),(87,19,25,24,23),
    (94,41,38,22,22),(93,55,49,21,21),(89,65,60,14,14),
    (87,67,65,8,8)],cloth,12,(0,0,1),cap_from=3)
shield = [(-56,18),(-43,30),(38,30),(53,15),(41,-29),(26,-40),(-37,-40),(-54,-24)]
plate('Left_Dorsal seal',shield,-40,13,rubber,4)
plate('Left_Dorsal shell',[(x*.91,y*.88) for x,y in shield],-47,10,cloth,3)
block('Left_Safety tab',-31,-4,-53,12,43,4,orange,1.5)
for y in [-16,-5,6]:
    block('Left_Flex seam',9,y,-52,49,4,3,pad,1)
for x in [-37,34]:
    for y in [-23,16]:
        tube('Left_Fastener',[(x,y,-51,3,3),(x,y,-54,3,3)],titanium,6)
for x in (-1,1):
    for y in (313,331):
        tube('Wrench_Retainer',[(x*81,y,-22,4,4),(x*81,y,-24,4,4)],rubber,8)
        tube('Wrench_Pin',[(x*81,y,-24,2.7,2.7),(x*81,y,-25,2.7,2.7)],chrome,6)

for obj in scene.objects:
    if obj.name.startswith(('Left_', 'Fingers_')):
        obj.location.x = -.36
for area in bpy.context.screen.areas:
    if area.type == 'VIEW_3D':
        space = area.spaces.active
        space.overlay.show_overlays = False
        space.shading.color_type = 'MATERIAL'
        space.shading.show_cavity = True
        region = space.region_3d
        region.view_location = (-.13,0,.065)
        region.view_distance = 1.15
        region.view_rotation = Vector((-.28,1,-.28)).to_track_quat('-Z','Y')
        region.view_perspective = 'ORTHO'
bpy.context.view_layer.update()
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'eva.blend'),compress=True)
import runpy
runpy.run_path(str(ROOT/'export_eva.py'))['export_eva'](ROOT)
