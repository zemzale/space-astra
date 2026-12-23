"""Shared scene setup and mesh builders for Blender background scripts."""
from pathlib import Path
from math import sin, cos, pi
import bpy
import bmesh
from mathutils import Vector

ROOT = Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'
bpy.context.preferences.filepaths.save_version = 0


def finish(name, rgb, metal=0, rough=.55):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*rgb, 1)
    bs = m.node_tree.nodes.get('Principled BSDF')
    bs.inputs['Base Color'].default_value = m.diffuse_color
    bs.inputs['Metallic'].default_value = metal
    bs.inputs['Roughness'].default_value = rough
    return m


chrome = finish('Chrome', (.71,.77,.82), .96, .24)
titanium = finish('Alloy', (.26,.33,.41), .85, .36)
bronze = finish('Alloy', (.91,.44,.095), .78, .33)
cloth = finish('Suit', (.84,.81,.72))
rubber = finish('Polymer', (.018,.024,.033))
pad = finish('Ceramic', (.16,.2,.24))
orange = finish('Ceramic', (1,.17,.022))
ice = finish('Unlit', (.025,.95,.84))
groups = {}
def group_collection(group):
    groups[group] = bpy.data.collections.new(group)
    scene.collection.children.link(groups[group])


# Author in game-space millimetres. Blender Z is game Y.
def part(name, verts, faces, material, bevel=0, smooth=False):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([(x*.001,-z*.001,y*.001) for x,y,z in verts], [], faces)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    uv = mesh.uv_layers.new(name='Surface')
    for face in mesh.polygons:
        face.use_smooth = smooth and len(face.vertices)==4
        for i in face.loop_indices:
            x,y,z = mesh.vertices[mesh.loops[i].vertex_index].co
            u,v = x,z
            if material != chrome:
                if abs(face.normal.x)>.7: u = -y
                elif abs(face.normal.z)>.7: v = -y
            uv.data[i].uv = (u,1-v)
    obj = bpy.data.objects.new(name,mesh)
    groups[name.split('_')[0]].objects.link(obj)
    mesh.materials.append(material)
    if bevel:
        mod = obj.modifiers.new('Edge radius','BEVEL')
        mod.width = bevel*.001
        mod.segments = 2
        mod.angle_limit = .36
        mod.harden_normals = True
        obj.modifiers.new('Machined faces','WEIGHTED_NORMAL')
    return obj


def solid(name, rows, material, bevel=0, smooth=False):
    n = len(rows[0])
    faces = [list(range(n)), list(range((len(rows)-1)*n,len(rows)*n))]
    for j in range(len(rows)-1):
        for i in range(n):
            a,b = j*n+i,j*n+(i+1)%n
            faces.append((a,b,b+n,a+n))
    return part(name, [p for row in rows for p in row], faces, material, bevel, smooth)


def plate(name, outline, z, thickness, mat, radius=0):
    return solid(name, [[(x,y,h) for x,y in outline] for h in (z-thickness/2,z+thickness/2)],mat,radius)


def block(name, x,y,z,w,h,d,mat,r=0):
    return plate(name,[(x+i*w/2,y+j*h/2) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]],z,d,mat,r)


def tube(name, path, mat, sides=10, ref=(1,0,0), squareness=1, cap_from=None):
    # Parallel cross sections normal to the centreline, with a rounded rectangular profile.
    pts = [Vector(row[:3]) for row in path]
    rows = []
    def shape(x): return (1 if x>=0 else -1)*abs(x)**squareness
    for i,(_,_,_,a,b) in enumerate(path):
        axis = (pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]).normalized()
        v = axis.cross(Vector(ref)).normalized()
        u = v.cross(axis)
        rows.append([pts[i]+u*a*shape(cos(2*pi*j/sides))+v*b*shape(sin(2*pi*j/sides)) for j in range(sides)])
    obj = solid(name,rows,mat,smooth=True)
    if cap_from is not None:
        obj.data.materials.append(pad)
        for face in obj.data.polygons:
            if min(face.vertices) >= cap_from*sides:
                face.material_index = 1
    return obj


def band(name,y,x,z,a,b,h,mat,n=20):
    tube(name,[(x,y+dy*h,z,a*s,b*s) for dy,s in [(-.5,.95),(-.32,1),(.32,1),(.5,.95)]],mat,n)
