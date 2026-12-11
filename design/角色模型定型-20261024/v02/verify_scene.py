"""Run against the saved master blend, not a reconstructed in-memory model."""
import bpy,json,os,math
BASE=os.path.dirname(os.path.abspath(__file__))
meshes=[o for o in bpy.data.objects if o.type=='MESH' and o.name!='Pale matte grounded backdrop']
image_nodes=[(m.name,n.name) for m in bpy.data.materials if m.use_nodes for n in m.node_tree.nodes if n.type=='TEX_IMAGE']
errors=[]
for o in meshes:
    if any(not math.isfinite(v) for p in o.data.vertices for v in p.co):errors.append(o.name+': non-finite coordinate')
blade=bpy.data.objects['Katana long slender curved blade']
minblade=min((blade.matrix_world@v.co).z for v in blade.data.vertices)
if minblade<0:errors.append('blade below z=0')
if image_nodes:errors.append('unexpected image texture')
data={'saved_blend_reopened':bpy.data.filepath,'meshes':len(meshes),'base_vertices':sum(len(o.data.vertices) for o in meshes),'subdivision_modifiers':sum(md.type=='SUBSURF' for o in meshes for md in o.modifiers),'image_texture_nodes':image_nodes,'armatures':sum(o.type=='ARMATURE' for o in bpy.data.objects),'blade_min_world_z':minblade,'errors':errors,'scope':'File integrity and basic geometry only; visual observations are recorded separately in notes.md.'}
with open(os.path.join(BASE,'saved-blend-check.json'),'w',encoding='utf8') as f:json.dump(data,f,ensure_ascii=False,indent=2)
print('SAVED_BLEND_CHECK',json.dumps(data,ensure_ascii=False));assert not errors
