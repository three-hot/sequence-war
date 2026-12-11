"""CHOP-BLENDER-01. Run Blender --background --factory-startup --python scene.py -- --frames 1,24,38,47,52,57,70,96 --out preview --save-blend sample.blend"""
import bpy, math, sys, os, json, argparse, random
from mathutils import Vector, Matrix, Quaternion, Euler
BASE=os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0,BASE)
V=Vector
def smooth(t): return max(0,min(1,t))**2*(3-2*max(0,min(1,t)))
def curve(f,keys):
    for (a,x),(b,y) in zip(keys,keys[1:]):
        if f<=b:
            t=smooth((f-a)/(b-a)); return x+(y-x)*t
    return keys[-1][1]
def vec(f,keys): return V([curve(f,[(a,p[i]) for a,p in keys]) for i in range(3)])
def mat(name,color,metal=0,rough=.5,emit=0):
    m=bpy.data.materials.new(name);m.diffuse_color=(*color,1);m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*color,1);p.inputs['Metallic'].default_value=metal;p.inputs['Roughness'].default_value=rough
    if emit:p.inputs['Emission Color'].default_value=(*color,1);p.inputs['Emission Strength'].default_value=emit
    return m
def cube(name,loc,scale,m,bevel=.03):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc);o=bpy.context.object;o.name=name;o.scale=scale;bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);o.data.materials.append(m)
    if bevel:mod=o.modifiers.new('Soft edges','BEVEL');mod.width=bevel;mod.segments=3;o.modifiers.new('Normals','WEIGHTED_NORMAL')
    return o
def sphere(name,loc,r,m):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12,ring_count=6,radius=r,location=loc);o=bpy.context.object;o.name=name;o.data.materials.append(m);return o
def aim(o,at):o.rotation_euler=(V(at)-o.location).to_track_quat('-Z','Y').to_euler()
REST={'root':((0,0,0),(0,0,.2),None),'hips':((0,0,1.04),(0,0,1.20),'root'),'chest':((0,0,1.20),(0,0,1.70),'hips'),'head':((0,0,1.70),(0,0,2.65),'chest')}
for side,s in [('R',1),('L',-1)]:
    for n,h,t,p in [('upper_arm',(-.39,0,1.60),(-.55,-.02,1.26),'chest'),('forearm',(-.55,-.02,1.26),(-.62,-.10,.99),'upper_arm'),('hand',(-.62,-.10,.99),(-.62,-.18,.91),'forearm'),('thigh',(-.19,0,1.04),(-.23,-.045,.62),'hips'),('shin',(-.23,-.045,.62),(-.25,0,.19),'thigh'),('foot',(-.25,0,.19),(-.25,-.31,.14),'shin')]:
        REST[n+'.'+side]=(tuple((x*s if i==0 else x) for i,x in enumerate(h)),tuple((x*s if i==0 else x) for i,x in enumerate(t)),p if p in ['chest','hips'] else p+'.'+side)
def rig():
    d=bpy.data.armatures.new('Chop_Rest_Contract');o=bpy.data.objects.new('Character_Rig',d);bpy.context.collection.objects.link(o);bpy.context.view_layer.objects.active=o;o.select_set(True);bpy.ops.object.mode_set(mode='EDIT')
    for n,(h,t,p) in REST.items():
        b=d.edit_bones.new(n);b.head=h;b.tail=t
        if p:b.parent=d.edit_bones[p]
    bpy.ops.object.mode_set(mode='OBJECT');return o
def two(a,c,l1,l2,pole):
    delta=c-a;dist=min(delta.length,l1+l2-.00001);u=delta.normalized();c=a+u*dist
    v=V(pole)-a;v=(v-u*v.dot(u)).normalized();x=(l1*l1-l2*l2+dist*dist)/(2*dist)
    return a+u*x+v*math.sqrt(max(0,l1*l1-x*x)),c
def build_motion(r):
    desired={};samples=[]
    def put(n,h,q):
        rest=r.data.bones[n].matrix_local
        m=Matrix.Translation(h)@q.to_matrix().to_4x4();p=r.data.bones[n].parent
        basis=rest.inverted()@r.data.bones[p.name].matrix_local@desired[p.name].inverted()@m if p else rest.inverted()@m
        pb=r.pose.bones[n];pb.rotation_mode='QUATERNION';pb.matrix_basis=basis;desired[n]=m
        for path in ['location','rotation_quaternion','scale']:pb.keyframe_insert(path,frame=sample_frame,group=n)
    def segment(n,a,b):
        rd=(V(REST[n][1])-V(REST[n][0])).normalized();q=rd.rotation_difference((b-a).normalized())@r.data.bones[n].matrix_local.to_quaternion();put(n,a,q)
    for sample_frame in range(1,97):
        f=52 if 52<=sample_frame<=54 else sample_frame
        desired={}
        root=vec(f,[(1,(0,0,0)),(24,(.025,.045,-.10)),(38,(.015,-.02,-.13)),(48,(.01,-.18,-.10)),(54,(0,-.24,-.16)),(70,(0,-.23,-.09)),(96,(0,-.22,-.11))])
        yaw=math.radians(curve(f,[(1,0),(30,-18),(42,-24),(52,15),(62,22),(96,5)]));pitch=math.radians(curve(f,[(1,0),(30,-7),(43,-5),(52,18),(54,18),(70,8),(96,1)]))
        put('root',root,r.data.bones['root'].matrix_local.to_quaternion())
        hip=V((0,0,1.04))+root;hq=Euler((0,0,yaw*.65)).to_quaternion();put('hips',hip,hq@r.data.bones['hips'].matrix_local.to_quaternion())
        chest=hip+hq@V((0,0,.16));cq=Euler((pitch,0,yaw)).to_quaternion();put('chest',chest,cq@r.data.bones['chest'].matrix_local.to_quaternion())
        head=chest+cq@V((0,0,.50));headq=Euler((pitch*.25,0,yaw*.25)).to_quaternion();put('head',head,headq@r.data.bones['head'].matrix_local.to_quaternion())
        feet={}
        for side,sgn in [('R',-1),('L',1)]:
            foot=V((sgn*.25,0,.19))
            if side=='L':
                t=smooth((f-33)/14);foot.y=-.60*t
                if 33<f<47:foot.z+=.20*math.sin(math.pi*(f-33)/14)
            else:foot.y=0
            a=hip+hq@V((sgn*.19,0,0));n='thigh.'+side;kn,ank=two(a,foot,r.data.bones[n].length,r.data.bones['shin.'+side].length,(sgn*.32,-1,.5));segment(n,a,kn);segment('shin.'+side,kn,ank)
            put('foot.'+side,ank,r.data.bones['foot.'+side].matrix_local.to_quaternion());feet[side]=list(ank)
        grip=vec(f,[(1,(-.61,-.18,1.08)),(24,(-.72,.02,1.57)),(38,(-.80,.04,1.76)),(44,(-.82,-.10,1.78)),(49,(-.65,-.50,1.62)),(52,(-.78,-.64,1.23)),(54,(-.78,-.64,1.23)),(59,(-.67,-.72,.91)),(70,(-.58,-.59,.98)),(96,(-.61,-.42,1.10))])
        blade=vec(f,[(1,(-.12,-.35,-.93)),(24,(0,.55,.84)),(38,(-.28,.48,.83)),(44,(-.24,.15,.96)),(49,(.02,-.65,.76)),(52,(-.55,-.70,-.45)),(54,(-.55,-.70,-.45)),(59,(0,-.62,-.78)),(70,(-.08,-.5,-.86)),(96,(-.10,-.4,-.91))]).normalized()
        weaponq=V((0,0,-1)).rotation_difference(blade)
        wrist=grip-weaponq@V((0,-.08,-.08));requested_wrist=wrist.copy();shoulder=chest+cq@V((-.39,0,.40));elbow,wrist=two(shoulder,wrist,r.data.bones['upper_arm.R'].length,r.data.bones['forearm.R'].length,(-1,.2,1.6));wrist_error=(wrist-requested_wrist).length;segment('upper_arm.R',shoulder,elbow);segment('forearm.R',elbow,wrist);put('hand.R',wrist,weaponq@r.data.bones['hand.R'].matrix_local.to_quaternion());grip=wrist+weaponq@V((0,-.08,-.08))
        shoulder=chest+cq@V((.39,0,.40));left=vec(f,[(1,(.60,-.14,1.04)),(35,(.55,-.26,1.17)),(52,(.47,-.62,1.12)),(70,(.55,-.39,.99)),(96,(.60,-.2,1.04))]);elbow,left=two(shoulder,left,r.data.bones['upper_arm.L'].length,r.data.bones['forearm.L'].length,(.7,-.5,.85));segment('upper_arm.L',shoulder,elbow);segment('forearm.L',elbow,left);segment('hand.L',left,left+V((.02,-.06,-.09)))
        bpy.context.view_layer.update()
        samples.append({'frame':sample_frame,'feet':feet,'hips':list(hip),'grip':list(grip),'requested_wrist':list(requested_wrist),'ik_wrist_error':wrist_error,'blade_dir':list(blade),'tip':list(grip+blade*1.03)})
    if r.animation_data and r.animation_data.action:
        for fc in r.animation_data.action.fcurves:
            for k in fc.keyframe_points:k.interpolation='LINEAR'
    return samples
def effects(samples,no_fx=False):
    hit=samples[51];grip=V(hit['grip']);d=V(hit['blade_dir']);contact=grip+d*.60
    center=contact+V((-.15,-.12,0))
    wood=mat('Target warm cut wood',(.26,.14,.065),0,.7);iron=mat('Target iron rings',(.15,.20,.25),.7,.32);scar=mat('Fresh exposed cut',(.76,.49,.18))
    pivot=bpy.data.objects.new('Target_recoil_pivot',None);bpy.context.collection.objects.link(pivot);pivot.location=(center.x,center.y,.12)
    height=contact.z-.16
    o=cube('Low_training_target', (center.x,center.y,.16+height/2),(.42,.33,height),wood,.055)
    mw=o.matrix_world.copy();o.parent=pivot;o.matrix_world=mw
    for z in [.22,contact.z-.10]:
        o=cube('Target_iron_band',(center.x,center.y,z),(.44,.35,.045),iron,.012);mw=o.matrix_world.copy();o.parent=pivot;o.matrix_world=mw
    cube('Target_base',(center.x,center.y,.065),(.61,.52,.13),iron)
    for f,a in [(1,0),(52,0),(56,-15),(63,7),(72,-3),(84,0),(96,0)]:pivot.rotation_euler.x=math.radians(a);pivot.keyframe_insert('rotation_euler',frame=f)
    mark=cube('Impact_cut_imprint',contact+V((0,0,.005)),(.045,.30,.008),scar,.002);mw=mark.matrix_world.copy();mark.parent=pivot;mark.matrix_world=mw
    for f,s in [(1,.00001),(51,.00001),(52,1),(96,1)]:mark.scale=(s,s,s);mark.keyframe_insert('scale',frame=f)
    if no_fx:return contact
    gold=mat('Impact gold', (1,.46,.06),.2,.3,3);white=mat('Contact white',(1,.89,.60),0,.4,8);dust=mat('Ground pale dust',(.36,.40,.43),0,1)
    flash=sphere('Contact_flash',contact,.095,white)
    for f,s in [(1,.00001),(51,.00001),(52,1),(53,.7),(55,.00001),(96,.00001)]:flash.scale=(s,s,s);flash.keyframe_insert('scale',frame=f)
    rng=random.Random(17)
    for i in range(26):
        o=sphere('Impact_spark' if i<17 else 'Wood_chip',contact,rng.uniform(.012,.025),gold if i<17 else scar);vel=V((rng.uniform(-1,1),rng.uniform(-1,1),rng.uniform(.3,1.8)))
        for f in [1,51,52,55,59,64,96]:
            t=max(0,(f-52)/30);o.location=contact+vel*t+V((0,0,-3*t*t));s=1 if 52<=f<60 else .00001;o.scale=(s,s,s*(3 if i<17 else 1));o.keyframe_insert('location',frame=f);o.keyframe_insert('scale',frame=f)
    # Short geometric sword trails: only the two samples immediately preceding impact.
    trail=mat('Fine blade arc',(.45,.75,1),.1,.4,1.4)
    for f in [50,51,52]:
        a=samples[f-2];b=samples[f-1];verts=[V(a['grip'])+V(a['blade_dir'])*.32,V(a['tip']),V(b['tip']),V(b['grip'])+V(b['blade_dir'])*.32];mesh=bpy.data.meshes.new('Blade_path_mesh');mesh.from_pydata(verts,[],[(0,1,2,3)]);o=bpy.data.objects.new('Blade_trail_'+str(f),mesh);bpy.context.collection.objects.link(o);mesh.materials.append(trail)
        for t,s in [(1,.00001),(f-1,.00001),(f,1),(f+1,.00001),(96,.00001)]:o.scale=(s,s,s);o.keyframe_insert('scale',frame=t)
    for event,pos in [(47,V(samples[46]['feet']['L'])),(53,contact.copy())]:
        pos.z=.035
        for i in range(9):
            o=sphere('Small_ground_dust',pos,.025,dust);angle=i*2*math.pi/9
            for f in [1,event-1,event,event+4,event+9,96]:
                dt=max(0,(f-event)/9);o.location=pos+V((math.cos(angle)*dt*.23,math.sin(angle)*dt*.23,dt*.035));s=1.0 if event<=f<event+8 else .00001;o.scale=(s*1.8,s*1.8,s*.5);o.keyframe_insert('location',frame=f);o.keyframe_insert('scale',frame=f)
    return contact
def foot_shadows(samples):
    for side in ['R','L']:
        m=bpy.data.materials.new('Soft contact shadow '+side);m.use_nodes=True;m.surface_render_method='DITHERED'
        ns=m.node_tree.nodes;ns.clear();out=ns.new('ShaderNodeOutputMaterial');p=ns.new('ShaderNodeBsdfPrincipled');p.inputs['Base Color'].default_value=(.008,.012,.018,1);p.inputs['Roughness'].default_value=1
        tex=ns.new('ShaderNodeTexCoord');dist=ns.new('ShaderNodeVectorMath');dist.operation='DISTANCE';dist.inputs[1].default_value=(.5,.5,0)
        sub=ns.new('ShaderNodeMath');sub.operation='SUBTRACT';sub.inputs[0].default_value=.5
        mul=ns.new('ShaderNodeMath');mul.operation='MULTIPLY';mul.inputs[1].default_value=.9;mul.use_clamp=True
        links=m.node_tree.links;links.new(tex.outputs['UV'],dist.inputs[0]);links.new(dist.outputs['Value'],sub.inputs[1]);links.new(sub.outputs[0],mul.inputs[0]);links.new(mul.outputs[0],p.inputs['Alpha']);links.new(p.outputs[0],out.inputs[0])
        bpy.ops.mesh.primitive_plane_add(size=2);o=bpy.context.object;o.name='Foot_contact_shadow_'+side;o.scale=(.23,.36,1);o.data.materials.append(m)
        for x in samples:
            ankle=V(x['feet'][side]);o.location=(ankle.x,ankle.y-.10,.014);o.keyframe_insert('location',frame=x['frame']);mul.inputs[1].default_value=.9*max(0,1-(ankle.z-.19)/.19);mul.inputs[1].keyframe_insert('default_value',frame=x['frame'])
def environment():
    ground=mat('Stage slate blue',(.095,.135,.18),.12,.62);cube('Ground',(0,-.3,-.10),(200,200,.20),ground,.0)
    ring=mat('Subtle stage circle',(.13,.19,.23),.1,.7)
    bpy.ops.mesh.primitive_cylinder_add(vertices=96,radius=2.6,depth=.012,location=(0,-.35,.001));bpy.context.object.name='Practice_stage';bpy.context.object.data.materials.append(ring)
    world=bpy.context.scene.world;world.use_nodes=True;world.node_tree.nodes['Background'].inputs[0].default_value=(.08,.11,.16,1);world.node_tree.nodes['Background'].inputs[1].default_value=.45
    for name,loc,power,size,color in [('Key',(-3,-4,7),850,2.5,(.82,.90,1)),('Warm_rim',(2,2,5),1150,3,(1,.63,.32)),('Fill',(4,-3,3),450,4,(.58,.75,1))]:
        bpy.ops.object.light_add(type='AREA',location=loc);o=bpy.context.object;o.name=name;o.data.energy=power;o.data.shape='DISK';o.data.size=size;o.data.color=color;aim(o,(0,0,1.2))
    bpy.ops.object.camera_add(location=(-3.8,-9,3.7));cam=bpy.context.object;cam.name='Fixed_three_quarter';aim(cam,(0,-.35,1.35));cam.data.type='ORTHO';cam.data.ortho_scale=7.4;bpy.context.scene.camera=cam
def animate_cape(assets):
    for i,o in enumerate(assets.get('cape_panels',[])):
        if not o.data.shape_keys:continue
        key=o.data.shape_keys.key_blocks.get('FollowThrough')
        if not key:continue
        for f,v in [(1,0),(30,.25),(43,.45),(52,.75),(54,.8),(61,1),(76,.3),(96,.05)]:
            key.value=v;key.keyframe_insert('value',frame=f+i)
def validate(r,samples,contact,assets):
    lengths={};joint=0;griperr=0;footerr=0;tiperr=0;boot_samples=[]
    boot_objects=[o for o in assets.get('objects',[]) if o.name.startswith('Boot sole and toe')]
    for x in samples:
        bpy.context.scene.frame_set(x['frame']);bpy.context.view_layer.update()
        for n in r.pose.bones:
            lengths[n.name]=max(lengths.get(n.name,0),abs((n.tail-n.head).length-r.data.bones[n.name].length))
            if n.parent and n.name.split('.')[0] in ['forearm','hand','shin','foot']:joint=max(joint,(n.head-n.parent.tail).length)
        actual=r.pose.bones['hand.R'].matrix@r.data.bones['hand.R'].matrix_local.inverted()@V((-.62,-.18,.91));griperr=max(griperr,(actual-V(x['grip'])).length)
        for side in ['R','L']:footerr=max(footerr,(r.pose.bones['foot.'+side].head-V(x['feet'][side])).length)
        deps=bpy.context.evaluated_depsgraph_get();weapon=assets.get('weapon')
        if weapon:
            obj=weapon.evaluated_get(deps);mesh=obj.to_mesh();tiperr=max(tiperr,min((obj.matrix_world@v.co-V(x['tip'])).length for v in mesh.vertices));obj.to_mesh_clear()
        row={'frame':x['frame']}
        for boot in boot_objects:
            obj=boot.evaluated_get(deps);mesh=obj.to_mesh();row[boot.name]=min((obj.matrix_world@v.co).z for v in mesh.vertices);obj.to_mesh_clear()
        boot_samples.append(row)
    data={'task':'CHOP-BLENDER-01','sampled_frames':96,'fps':30,'hit_frame':52,'contact_world':list(contact),'max_bone_length_error':max(lengths.values()),'max_chain_joint_gap':joint,'max_hand_grip_math_error':griperr,'max_ankle_evaluation_error':footerr,'rear_ankle_max_drift':max((V(x['feet']['R'])-V(samples[0]['feet']['R'])).length for x in samples),'front_ankle_lift_max':max(x['feet']['L'][2]-.19 for x in samples),'front_step_distance':abs(samples[-1]['feet']['L'][1]-samples[0]['feet']['L'][1]),'root_forward_travel':.22,'hip_lowest_z':min(x['hips'][2] for x in samples),'blade_contact_distance':(contact-(V(samples[51]['grip'])+V(samples[51]['blade_dir'])*.88)).length,'scope':'Analytic rig and sampled evaluated pose only; mesh penetration and naturalness require images and continuous playback.','samples':samples}
    data['evaluated_blade_tip_nearest_vertex_max_error']=tiperr
    data['evaluated_boot_sole_min_z_per_frame']=boot_samples
    data['hold_frames']=[52,53,54]
    data['blade_contact_distance']=(contact-(V(samples[51]['grip'])+V(samples[51]['blade_dir'])*.60)).length
    data['contact_method']='Offline authored blade point at 0.60m from grip placed at target top corner; not runtime collision detection.'
    with open(os.path.join(BASE,'rig-validation.json'),'w',encoding='utf-8') as f:json.dump(data,f,ensure_ascii=False,indent=2)
def main():
    p=argparse.ArgumentParser();p.add_argument('--frames',default='');p.add_argument('--out',default=os.path.join(BASE,'preview'));p.add_argument('--save-blend');p.add_argument('--no-fx',action='store_true');p.add_argument('--camera',choices=['full','foot'],default='full');p.add_argument('--samples',type=int,default=16);p.add_argument('--resolution',type=int,default=720);args=p.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    args.out=os.path.abspath(args.out) if os.path.isabs(args.out) else os.path.join(BASE,args.out)
    if args.save_blend:args.save_blend=os.path.abspath(args.save_blend) if os.path.isabs(args.save_blend) else os.path.join(BASE,args.save_blend)
    bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False);r=rig();import model;assets=model.build_character(r);samples=build_motion(r);animate_cape(assets);contact=effects(samples,args.no_fx);environment();foot_shadows(samples)
    scene=bpy.context.scene;scene.render.engine='CYCLES' if False else 'BLENDER_EEVEE_NEXT';scene.eevee.taa_render_samples=args.samples;scene.render.resolution_x=round(args.resolution*16/9);scene.render.resolution_y=args.resolution;scene.render.resolution_percentage=100;scene.render.image_settings.file_format='PNG';scene.render.fps=30;scene.frame_start=1;scene.frame_end=96;scene.view_settings.view_transform='AgX'
    if args.camera=='foot':
        scene.camera.location=(-2.6,-6.2,1.6);aim(scene.camera,(0,-.35,.52));scene.camera.data.ortho_scale=2.8
    validate(r,samples,contact,assets);scene.frame_set(1)
    if args.save_blend:bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(args.save_blend))
    os.makedirs(args.out,exist_ok=True)
    for f in [int(x) for x in args.frames.split(',') if x.strip()]:scene.frame_set(f);scene.render.filepath=os.path.join(args.out,f'f{f:04d}.png');bpy.ops.render.render(write_still=True)
if __name__=='__main__':main()





