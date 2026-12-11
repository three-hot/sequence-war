"""Run on saved independent blend: blender -b chop-sample.blend -P mesh_qc.py.
Checks evaluated boot soles and camera bounds; does not establish natural motion."""
import bpy,json,os,math
from mathutils import Vector
from bpy_extras.object_utils import world_to_camera_view
base=os.path.dirname(os.path.abspath(__file__))
s=bpy.context.scene;r=bpy.data.objects['Character_Rig']
rows=[];bounds=[1.,1.,0.,0.];violations=[];arms=[]
for f in range(1,97):
 s.frame_set(f);dg=bpy.context.evaluated_depsgraph_get();rec={'frame':f,'soles':{}}
 for side in ['R','L']:
  ob=bpy.data.objects['Boot sole and toe '+side];eo=ob.evaluated_get(dg);me=eo.to_mesh()
  pts=[eo.matrix_world@v.co for v in me.vertices];mn=min(p.z for p in pts);mx=max(p.z for p in pts)
  rec['soles'][side]={'min_z':mn,'max_z':mx}
  if mn<-.012:violations.append({'frame':f,'side':side,'floor_penetration':mn})
  eo.to_mesh_clear()
 for side in ['R','L']:
  a=r.pose.bones['upper_arm.'+side];b=r.pose.bones['forearm.'+side]
  arms.append({'frame':f,'side':side,'extension_ratio':(b.tail-a.head).length/(a.length+b.length)})
 if f in [1,24,33,38,44,47,49,50,51,52,53,54,55,58,70,96]:
  for ob in bpy.data.objects:
   if ob.type!='MESH' or not any(m.type=='ARMATURE' and m.object==r for m in ob.modifiers):continue
   eo=ob.evaluated_get(dg);me=eo.to_mesh()
   for v in me.vertices:
    p=world_to_camera_view(s,s.camera,eo.matrix_world@v.co);bounds[0]=min(bounds[0],p.x);bounds[1]=min(bounds[1],p.y);bounds[2]=max(bounds[2],p.x);bounds[3]=max(bounds[3],p.y)
   eo.to_mesh_clear()
 rows.append(rec)
rear=[x['soles']['R']['min_z'] for x in rows]
front_plant=[x['soles']['L']['min_z'] for x in rows if x['frame']>=47]
data={'scope':'Evaluated mesh geometry, all96frames; visual naturalness and intersections still manually reviewed','camera_character_ndc_bounds':bounds,'camera_all_selected_poses_inside':bounds[0]>=0 and bounds[1]>=0 and bounds[2]<=1 and bounds[3]<=1,'rear_sole_z_range':[min(rear),max(rear)],'front_planted_sole_z_range':[min(front_plant),max(front_plant)],'floor_penetrations':violations,'arm_extension':arms,'frames':rows}
os.makedirs(os.path.join(base,'review'),exist_ok=True)
with open(os.path.join(base,'review','evaluated-mesh-qc.json'),'w',encoding='utf8') as f:json.dump(data,f,ensure_ascii=False,indent=2)
print(json.dumps({k:v for k,v in data.items() if k not in ['arm_extension','frames']},ensure_ascii=False))

