import bpy,os,sys,math,argparse
from mathutils import Vector
BASE=os.path.dirname(os.path.abspath(__file__));sys.path.insert(0,BASE)
import model
def aim(ob,p):ob.rotation_euler=(Vector(p)-ob.location).to_track_quat('-Z','Y').to_euler()
def main():
    args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
    p=argparse.ArgumentParser();p.add_argument('--height',type=int,default=780);p.add_argument('--out',default='preview.png');p.add_argument('--save',action='store_true');p.add_argument('--view',choices=['front','side','back'],default='front');a=p.parse_args(args)
    bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
    character=model.build_character();sc=bpy.context.scene;sc.render.engine='BLENDER_EEVEE_NEXT';sc.eevee.taa_render_samples=24
    sc.render.resolution_y=a.height;sc.render.resolution_x=round(a.height*1100/1300);sc.render.resolution_percentage=100
    sc.render.image_settings.file_format='PNG';sc.render.film_transparent=False
    sc.view_settings.view_transform='Standard';sc.view_settings.look='Medium High Contrast';sc.view_settings.exposure=0;sc.view_settings.gamma=1
    sc.world.use_nodes=True;bg=sc.world.node_tree.nodes.get('Background');bg.inputs[0].default_value=(.72,.70,.67,1);bg.inputs[1].default_value=.25
    bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.012));floor=bpy.context.object;floor.name='Warm grey matte ground'
    ma=bpy.data.materials.new('Grey ivory background');ma.diffuse_color=(.69,.67,.63,1);ma.use_nodes=True;pr=ma.node_tree.nodes.get('Principled BSDF');pr.inputs['Base Color'].default_value=(.69,.67,.63,1);pr.inputs['Roughness'].default_value=1;floor.data.materials.append(ma)
    bpy.ops.object.light_add(type='SUN',location=(-3,-4,6));sun=bpy.context.object;sun.name='Broad anime key';sun.data.energy=2.0;sun.data.angle=.35;aim(sun,(0,0,1.4))
    bpy.ops.object.light_add(type='AREA',location=(1,-4,4));fill=bpy.context.object;fill.name='Gentle frontal fill';fill.data.energy=70;fill.data.size=5;aim(fill,(0,0,1.7))
    bpy.ops.object.camera_add(location=(-2.8,-10,3.05));cam=bpy.context.object;cam.name='Standing reference camera';aim(cam,(-.31,0,1.52));cam.data.type='ORTHO';cam.data.ortho_scale=3.70;sc.camera=cam
    if a.view=='side':cam.location=(10,-.5,3);aim(cam,(-.10,0,1.52));cam.data.ortho_scale=3.70
    if a.view=='back':cam.location=(0,10,3);aim(cam,(-.31,0,1.52));cam.data.ortho_scale=3.70
    # Freestyle silhouette only: no PBR sheen and no wireframe interior clutter.
    sc.render.use_freestyle=True;sc.render.line_thickness=.75
    ls=bpy.context.view_layer.freestyle_settings.linesets[0];ls.select_silhouette=True;ls.select_border=True;ls.select_crease=False
    ls.select_edge_mark=False;ls.select_external_contour=True;ls.linestyle.color=(.025,.021,.033);ls.linestyle.thickness=.8
    sc.render.filepath=os.path.join(BASE,a.out)
    if a.save:bpy.ops.wm.save_as_mainfile(filepath=os.path.join(BASE,'角色模型.blend'))
    bpy.ops.render.render(write_still=True)
if __name__=='__main__':main()
