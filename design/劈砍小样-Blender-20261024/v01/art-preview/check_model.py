import bpy,sys,json,os
BASE=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0,BASE)
import scene,model
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
r=scene.rig();a=model.build_character(r)
errors=[];weighted=0;vertices=0
for o in a['objects']:
    if o.type!='MESH':continue
    valid={b.name for b in r.data.bones}
    for g in o.vertex_groups:
        if g.name not in valid:errors.append(o.name+': bad group '+g.name)
    for v in o.data.vertices:
        total=sum(g.weight for g in v.groups)
        if abs(total-1)>1e-5:errors.append(o.name+': non-normalized/unweighted '+str(v.index))
    vertices+=len(o.data.vertices);weighted+=1
result={'mesh_objects':weighted,'base_vertices':vertices,'errors':errors,'all_group_names_match_bones':not errors,'all_vertices_normalized':not errors,'weapon_grip':a['weapon_grip'],'cape_panels':len(a['cape_panels']),'notes':'Structural skinning check only; not a visual deformation approval.'}
with open(os.path.join(BASE,'art-preview','model-check.json'),'w',encoding='utf8') as f:json.dump(result,f,indent=2)
print('MODEL_CHECK',json.dumps(result))
assert not errors
