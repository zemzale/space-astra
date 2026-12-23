"""Export an edited eva.blend from a background Blender process. Does not resave it."""
from pathlib import Path
import bpy
from mathutils import Matrix, Vector

def export_eva(root):
    # The left hand sits on a separate fixture in the editing layout.
    # Bake object transforms into local vertices, leaving game pivots at zero.
    for obj in bpy.context.scene.objects:
        if obj.type != 'MESH':
            continue
        if obj.parent:
            raise ValueError(f'Unparent {obj.name} before exporting')
        if obj.data.users > 1:
            obj.data = obj.data.copy()
        xf = obj.matrix_world.copy()
        if 'fixture' in obj.users_collection[0]:
            xf.translation -= Vector(obj.users_collection[0]['fixture'])
        if obj.name.startswith(('Left_', 'Fingers_')):
            xf.translation.x += .36
        obj.data.transform(xf)
        obj.matrix_world = Matrix.Identity(4)
    bpy.context.view_layer.update()
    bpy.ops.export_scene.gltf(filepath=str(root/Path(bpy.data.filepath).with_suffix('.glb').name), export_format='GLB', export_apply=True,
                              export_yup=True, export_animations=False, export_cameras=False)


if __name__ == '__main__':
    export_eva(Path(bpy.data.filepath).parent)
