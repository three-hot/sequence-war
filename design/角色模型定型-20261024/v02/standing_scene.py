import bpy,sys,os,argparse,json,math
from mathutils import Vector
BASE=os.path.dirname(os.path.abspath(__file__));sys.path.insert(0,BASE)
import model
def aim(o,p):o.rotation_euler=(Vector(p)-o.location).to_track_quat('-Z','Y').to_euler()
def main():
    p=argparse.ArgumentParser();p.add_argument('--height',type=int,default=780);p.add_argument('--views',default='hero');p.add_argument('--clay',action='store_true');p.add_argument('--save',action='store_true');p.add_argument('--samples',type=int,default=24)
    a=p.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
    assets=model.build_character();s=bpy.context.scene;s.render.engine='BLENDER_EEVEE_NEXT';s.eevee.taa_render_samples=a.samples
    s.render.resolution_y=a.height;s.render.resolution_x=round(a.height*1100/1300);s.render.resolution_percentage=100
    s.render.image_settings.file_format='PNG';s.view_settings.view_transform='AgX';s.view_settings.look='AgX - Medium High Contrast'
    s.world.use_nodes=True;s.world.node_tree.nodes['Background'].inputs[0].default_value=(.76,.79,.83,1);s.world.node_tree.nodes['Background'].inputs[1].default_value=.43
    bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.012));ground=bpy.context.object;ground.name='Pale matte grounded backdrop'
    m=model.material('Pale grey backdrop',(.77,.76,.73),1,0,.05);ground.data.materials.append(m)
    for name,loc,energy,size,col in [('Large soft key',(-3,-4,6),500,4.0,(1,.92,.85)),('Broad fill',(4,-2,3.6),250,5,(.80,.88,1)),('Soft back separation',(1,3,4.8),350,3,(1,.90,.84))]:
        bpy.ops.object.light_add(type='AREA',location=loc);o=bpy.context.object;o.name=name;o.data.energy=energy;o.data.shape='DISK';o.data.size=size;o.data.color=col;aim(o,(0,0,1.5))
    bpy.ops.object.camera_add(location=(-3.2,-10,3.15));cam=bpy.context.object;cam.name='Model review camera';cam.data.type='ORTHO';cam.data.ortho_scale=3.72;s.camera=cam
    # Clay override explicitly exposes geometry. Facial features stay distinguishable for review.
    if a.clay:
        grey=model.material('Geometry review matte grey',(.45,.47,.50),.9,0,.12)
        for o in assets['objects']:
            if o.type=='MESH' and not any(t in o.name.lower() for t in ['eye','iris','pupil','catch','eyebrow','nose','mouth','ear']):
                o.data.materials.clear();o.data.materials.append(grey)
    def view(v):
        cam.location={'hero':(-3.2,-10,3.15),'front':(0,-10,1.53),'side':(10,0,1.53),'back':(0,10,1.53)}[v]
        aim(cam,(-.34,0,1.53) if v=='hero' else (0,0,1.53));cam.data.ortho_scale=3.82
        cam.data.shift_x={'hero':0,'front':-.10,'side':0,'back':.10}[v]
    view('hero');s.render.filepath=os.path.join(BASE,'hero-geometry.png' if a.clay else 'hero.png')
    # Save the colored master only; clay does not overwrite the main model.
    if a.save and not a.clay:bpy.ops.wm.save_as_mainfile(filepath=os.path.join(BASE,'角色模型.blend'))
    for v in a.views.split(','):
        view(v);s.render.filepath=os.path.join(BASE,v+('-geometry' if a.clay else '')+'.png');bpy.ops.render.render(write_still=True)
    check={'task':'MODEL-ROUND-03','meshes':sum(o.type=='MESH' for o in assets['objects']),'curves':sum(o.type=='CURVE' for o in assets['objects']),'native_image_textures':sum(n.type=='TEX_IMAGE' for m in bpy.data.materials if m.use_nodes for n in m.node_tree.nodes),'blade_length':assets['blade_length'],'blade_max_width':assets['blade_max_width'],'blade_ratio':assets['blade_ratio'],'views':a.views,'clay':a.clay,'geometry_only_not_visual_approval':True}
    with open(os.path.join(BASE,'geometry-check.json'),'w',encoding='utf8') as f:json.dump(check,f,ensure_ascii=False,indent=2)
if __name__=='__main__':main()
