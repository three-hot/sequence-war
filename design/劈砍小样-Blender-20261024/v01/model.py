"""CHOP-BLENDER-01 native mesh character. Z up, face -Y. No scene/rig creation."""
import bpy, math
from mathutils import Vector
from math import sin, cos, pi

def material(name, color, metallic=0, rough=.45):
    m=bpy.data.materials.new(name); m.diffuse_color=(*color,1); m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF'); p.inputs['Base Color'].default_value=(*color,1)
    p.inputs['Metallic'].default_value=metallic; p.inputs['Roughness'].default_value=rough
    return m

def build_character(armature):
    objects=[]
    M={k:material(k,*v) for k,v in {
        'porcelain_skin':((.77,.49,.36),0,.59),'hair_obsidian':((.025,.023,.035),.05,.32),
        'hair_ridges':((.052,.047,.067),.08,.38),'cloth_charcoal':((.038,.044,.057),0,.79),
        'armor_graphite':((.105,.125,.165),.65,.36),'armor_edge':((.23,.27,.34),.7,.29),
        'steel':((.53,.59,.67),.82,.24),'blade_edge':((.79,.84,.91),.9,.2),
        'blade_core':((.26,.31,.40),.85,.27),'cape_crimson':((.38,.018,.036),0,.67),
        'cape_lining':((.17,.008,.022),0,.85),'leather':((.052,.036,.032),0,.66),
        'warm_metal':((.31,.25,.17),.7,.33),'eye_white':((.72,.73,.75),0,.35),
        'iris_slate':((.24,.29,.34),.15,.27),'pupil':((.008,.01,.016),0,.36),
        'lip_line':((.22,.095,.075),0,.7),'eye_glint':((.94,.96,1),0,.2)}.items()}
    def mesh(name,verts,faces,mat,weights=None,sub=0,bevel=0):
        me=bpy.data.meshes.new(name); me.from_pydata(verts,[],faces); me.update()
        ob=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(ob); objects.append(ob)
        me.materials.append(M[mat])
        for p in me.polygons:p.use_smooth=True
        if weights:
            groups={n:ob.vertex_groups.new(name=n) for n in sorted({n for w in weights for n in w})}
            for i,w in enumerate(weights):
                for n,v in w.items():
                    if v>0:groups[n].add([i],v,'REPLACE')
            mod=ob.modifiers.new('Skeleton deformation','ARMATURE');mod.object=armature;mod.use_deform_preserve_volume=True
        if bevel:
            mod=ob.modifiers.new('Soft tailored edges','BEVEL');mod.width=bevel;mod.segments=3
        if sub:
            mod=ob.modifiers.new('Surface refinement','SUBSURF');mod.levels=sub;mod.render_levels=sub
        return ob
    def rigid(name,verts,faces,mat,bone,**kw):return mesh(name,verts,faces,mat,[{bone:1} for _ in verts],**kw)
    def rings(name,rs,mat,bone,sub=1,n=32):
        # rs: z, center-x, center-y, width, depth; longitudinally continuous surface.
        vs=[];ws=[]
        for row,r in enumerate(rs):
            z,x,y,rx,ry=r
            for j in range(n):
                a=j*2*pi/n;vs.append((x+rx*cos(a),y+ry*sin(a),z))
                ws.append(bone(z) if callable(bone) else {bone:1})
        fs=[tuple(range(n-1,-1,-1))]
        for k in range(len(rs)-1):
            for j in range(n):a=k*n+j;b=k*n+(j+1)%n;fs.append((a,b,b+n,a+n))
        fs.append(tuple((len(rs)-1)*n+j for j in range(n)))
        return mesh(name,vs,fs,mat,ws,sub)
    def uv(name,center,scale,mat,bone,seg=32,rings_n=16):
        rs=[]
        for i in range(rings_n+1):
            a=-pi/2+pi*i/rings_n
            rs.append((center[2]+scale[2]*sin(a),center[0],center[1],max(.001,scale[0]*cos(a)),max(.001,scale[1]*cos(a))))
        return rings(name,rs,mat,bone,0,seg)
    def line(name,pts,radius,mat,bone):
        # Actual round geometry, not screen-facing stroke.
        vs=[]
        for i,p in enumerate(pts):
            t=Vector(pts[min(i+1,len(pts)-1)])-Vector(pts[max(i-1,0)])
            t.normalize();u=t.cross(Vector((0,1,0)))
            if u.length<.01:u=t.cross(Vector((1,0,0)))
            u.normalize();v=t.cross(u).normalized()
            for j in range(8):vs.append(Vector(p)+radius*(u*cos(j*pi/4)+v*sin(j*pi/4)))
        fs=[]
        for i in range(len(pts)-1):
            for j in range(8):a=i*8+j;b=i*8+(j+1)%8;fs.append((a,b,b+8,a+8))
        return rigid(name,vs,fs,mat,bone)
    def patch(name,outline,depth,mat,bone,bevel=.008):
        # Outline is a real 3D boundary; extrusion into +Y makes a closed solid.
        vs=list(outline)+[(x,y+depth,z) for x,y,z in outline];n=len(outline)
        fs=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]
        fs +=[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
        return rigid(name,vs,fs,mat,bone,bevel=bevel)
    # Continuous torso and fitted tunic, hips to high collar.
    def torso_w(z):
        t=max(0,min(1,(z-1.10)/.22));return {'hips':1-t,'chest':t}
    rings('Tunic continuous waist and torso',[(.96,0,0,.285,.17),(1.04,0,0,.29,.18),(1.15,0,0,.265,.16),(1.30,0,0,.29,.17),(1.52,0,0,.35,.185),(1.64,0,0,.30,.17),(1.70,0,0,.15,.115)],'cloth_charcoal',torso_w,2)
    rings('Neck under high collar',[(1.64,0,0,.13,.105),(1.80,0,0,.135,.11),(1.91,0,0,.15,.12)],'cloth_charcoal','head')
    # Sculpted cheek/jaw cross-sections; face is broad and flattened, with a small chin.
    head=rings('Sculpted face jaw and cranium',[(1.88,0,-.045,.065,.09),(1.93,0,-.045,.17,.16),(2.04,0,-.015,.29,.25),(2.17,0,0,.395,.305),(2.34,0,.015,.44,.325),(2.51,0,.025,.438,.335),(2.66,0,.035,.36,.295),(2.74,0,.035,.23,.20),(2.77,0,.035,.025,.025)],'porcelain_skin','head',2)
    for s in [-1,1]:
        uv(('Right' if s<0 else 'Left')+' ear',(s*.426,.015,2.22),(.075,.07,.115),'porcelain_skin','head')
        uv('Ear inner relief '+str(s),(s*.455,-.045,2.22),(.029,.015,.061),'lip_line','head')
    # Facial planes face -Y; almond whites and thick upper lids express the cold stare.
    for s in [-1,1]:
        def face_y(x,extra=0):return .015-.325*math.sqrt(max(.01,1-(x/.44)**2))-.009-extra
        def mirror(coords):return [(s*x,face_y(x),z) for x,y,z in coords]
        eye=mirror([(.065,-.315,2.354),(.13,-.329,2.375),(.272,-.275,2.365),(.315,-.248,2.382),(.282,-.276,2.302),(.18,-.326,2.292),(.103,-.327,2.318)])
        patch('Almond eye white '+str(s),eye,.018,'eye_white','head',.005)
        for name,cx,ex,z,scale,mat in [('Slate iris',.191,.005,2.333,(.039,.005,.034),'iris_slate'),('Vertical pupil',.191,.011,2.335,(.018,.003,.025),'pupil'),('Eye reflected light',.178,.015,2.350,(.009,.003,.007),'eye_glint')]:
            ob=uv(name+' '+str(s),(s*cx,face_y(cx,ex),z),scale,mat,'head')
            for v in ob.data.vertices:v.co.y+=face_y(abs(v.co.x))-face_y(cx)
        line('Upper eyelid '+str(s),mirror([(.065,-.330,2.354),(.14,-.343,2.367),(.23,-.311,2.365),(.315,-.264,2.382)]),.012,'pupil','head')
        patch('Angled stern eyebrow '+str(s),mirror([(.067,-.323,2.420),(.10,-.330,2.453),(.29,-.269,2.474),(.31,-.253,2.453)]),.022,'hair_obsidian','head')
    uv('Subtle nose bridge',(0,-.311,2.253),(.023,.027,.058),'porcelain_skin','head',24,14)
    uv('Soft small nose tip',(0,-.333,2.216),(.024,.023,.020),'porcelain_skin','head',24,12)
    line('Small neutral mouth',[(-.075,-.295,2.096),(0,-.310,2.107),(.069,-.297,2.106)],.007,'lip_line','head')
    # Cap only covers crown/back, leaving a clear face. Numerous tapered curved solid locks.
    rings('Hair back sculpted volume',[(2.01,0,.11,.20,.16),(2.13,0,.13,.36,.225),(2.35,0,.10,.465,.32),(2.56,0,.06,.475,.35),(2.73,0,.05,.365,.28),(2.81,0,.045,.17,.14),(2.83,0,.04,.015,.015)],'hair_obsidian','head',2)
    def lock(name,points,width,mat='hair_obsidian'):
        vs=[]
        for i,p in enumerate(points):
            t=i/(len(points)-1);w=width*(sin(pi*(.24+.76*t))**.7 if t<1 else .005)
            # flattened almond cross section, tapered and following the curved strand
            for j in range(8):a=j*2*pi/8;vs.append((p[0]+w*cos(a),p[1]+w*.18*sin(a),p[2]))
        fs=[]
        for i in range(len(points)-1):
            for j in range(8):a=i*8+j;b=i*8+(j+1)%8;fs.append((a,b,b+8,a+8))
        fs +=[tuple(range(7,-1,-1)),tuple((len(points)-1)*8+j for j in range(8))]
        return rigid(name,vs,fs,mat,'head',sub=2)
    # swept asymmetrical fringe avoids a uniform helmet silhouette
    for i,(x,tipx,tipz) in enumerate([(-.34,-.42,2.25),(-.26,-.32,2.33),(-.16,-.23,2.39),(-.03,-.11,2.36),(.10,-.035,2.27),(.23,.09,2.30),(.34,.30,2.34),(.42,.43,2.20)]):
        lock('Swept fringe lock %02d'%i,[(x+.09,-.19,2.76),(x+.06,-.31,2.64),(x,-.365,2.48),(tipx,-.36 if abs(tipx)<.3 else -.25,tipz)],.105 if i<7 else .075)
        if i in [1,3,5]:
            line('Fine raised hair ridge '+str(i),[(x+.05,-.341,2.65),(x,-.395,2.52),(tipx+.012,-.383,tipz+.05)],.006,'hair_ridges','head')
    for s in [-1,1]:
        for i in range(3):
            z=2.17+i*.16
            lock('Layered side spike %s %s'%(s,i),[(s*.34,.08,z+.25),(s*.43,.015,z+.14),(s*.47,-.015,z+.045),(s*(.48+.055*(i%2)),-.025,z-.065)],.065)
        lock('Nape pointed lock '+str(s),[(s*.25,.26,2.39),(s*.34,.24,2.22),(s*.35,.19,2.04)],.11)
        lock('Face framing tapered sideburn '+str(s),[(s*.35,-.15,2.49),(s*.405,-.18,2.32),(s*.397,-.18,2.17)],.064)
    lock('Overlapping swept upper left layer',[(.14,-.23,2.78),(-.05,-.32,2.72),(-.28,-.34,2.59),(-.43,-.27,2.53)],.115)
    lock('Overlapping swept upper right layer',[(.16,-.19,2.79),(.29,-.29,2.71),(.39,-.29,2.62),(.48,-.20,2.59)],.090)
    lock('Crown flyaway',[(.02,.02,2.73),(.19,.015,2.83),(.16,.025,2.91),(.025,.04,2.96)],.08)
    lock('Crown swept tuft',[(-.05,.04,2.73),(-.27,.025,2.81),(-.43,.02,2.78),(-.51,.035,2.82)],.095)
    # Tunic lapels, rib armor, high split collar and silver piping.
    patch('Asymmetric chest plate',[(-.29,-.17,1.60),(-.10,-.205,1.64),(.22,-.183,1.43),(.17,-.19,1.24),(-.23,-.17,1.31)],.065,'armor_graphite','chest',.017)
    line('Diagonal chest plate silver seam',[(-.25,-.198,1.59),(-.03,-.236,1.48),(.17,-.215,1.40)],.012,'armor_edge','chest')
    for s in [-1,1]:
        patch('High angular collar '+str(s),[(s*.05,-.11,1.68),(s*.15,-.10,1.87),(s*.37,-.035,1.91),(s*.30,.07,1.68)],.06,'armor_graphite','chest',.012)
        patch('Split coat skirt '+str(s),[(s*.03,-.17,1.12),(s*.26,-.14,1.13),(s*.34,-.12,.91),(s*.10,-.23,.84)],.045,'armor_graphite','hips',.012)
        line('Coat skirt binding '+str(s),[(s*.04,-.195,1.10),(s*.11,-.25,.86),(s*.33,-.15,.92)],.013,'armor_edge','hips')
    rings('Leather waist belt',[(1.09,0,0,.281,.18),(1.11,0,0,.289,.186),(1.18,0,0,.289,.186),(1.20,0,0,.28,.18)],'leather','hips',1)
    patch('Belt silver buckle',[(.06,-.203,1.155),(.115,-.205,1.22),(.18,-.20,1.155),(.115,-.213,1.09)],.035,'steel','hips',.008)
    # Longitudinal tubes remain single connected cloth meshes through elbow/knee/ankle.
    for s,label in [(-1,'R'),(1,'L')]:
        def armw(z,l=label):
            t=max(0,min(1,(z-1.19)/.14));return {'upper_arm.'+l:t,'forearm.'+l:1-t}
        rings('Continuous sleeve '+label,[(.98,s*.62,-.10,.076,.075),(1.08,s*.604,-.072,.09,.085),(1.20,s*.565,-.035,.10,.10),(1.26,s*.55,-.02,.108,.106),(1.33,s*.515,-.012,.119,.115),(1.49,s*.437,0,.143,.133),(1.61,s*.385,0,.142,.14),(1.66,s*.35,0,.10,.11)],'cloth_charcoal',armw,2)
        rings('Silver flared vambrace '+label,[(1.01,s*.617,-.095,.09,.09),(1.03,s*.617,-.095,.105,.099),(1.18,s*.575,-.053,.12,.11),(1.23,s*.562,-.04,.106,.108)],'steel','forearm.'+label,1)
        line('Vambrace raised ridge '+label,[(s*.62,-.192,1.035),(s*.60,-.173,1.12),(s*.565,-.153,1.22)],.012,'blade_edge','forearm.'+label)
        uv('Gloved palm '+label,(s*.62,-.145,.95),(.09,.09,.105),'cloth_charcoal','hand.'+label)
        for j in range(4):
            uv('Curled glove finger %s %d'%(label,j),(s*(.563+j*.035),-.204,.929),(.019,.026,.049),'porcelain_skin','hand.'+label,16,10)
        uv('Thumb '+label,(s*.69,-.19,.985),(.035,.04,.053),'porcelain_skin','hand.'+label,20,12)
        def legw(z,l=label):
            # Full pants to ankle; the short ankle overlap blends with actual foot bone.
            if z<.26:
                t=max(0,min(1,(z-.13)/.13));return {'foot.'+l:1-t,'shin.'+l:t}
            t=max(0,min(1,(z-.54)/.17));return {'thigh.'+l:t,'shin.'+l:1-t}
        rings('Continuous trouser hip knee ankle '+label,[(.14,s*.25,0,.085,.08),(.23,s*.248,0,.092,.085),(.40,s*.241,-.02,.10,.105),(.53,s*.233,-.04,.112,.12),(.62,s*.23,-.045,.13,.13),(.70,s*.223,-.036,.145,.14),(.87,s*.207,-.015,.16,.15),(1.04,s*.19,0,.155,.16),(1.10,s*.18,0,.14,.14)],'cloth_charcoal',legw,2)
        patch('Diamond knee guard '+label,[(s*.23,-.186,.73),(s*.36,-.155,.63),(s*.23,-.190,.51),(s*.11,-.162,.63)],.04,'armor_graphite','shin.'+label,.018)
        # Boot mesh heel/toe shares ankle with foot bone, and trouser penetrates tall cuff.
        def cuffw(z,l=label):
            t=max(0,min(1,(z-.17)/.18));return {'foot.'+l:1-t,'shin.'+l:t}
        rings('Boot tall cuff '+label,[(.17,s*.25,.008,.12,.125),(.24,s*.25,.008,.133,.13),(.35,s*.25,.008,.14,.13),(.38,s*.25,.008,.148,.137)],'armor_graphite',cuffw,1)
        rings('Boot sole and toe '+label,[(0,s*.25,-.105,.145,.255),(0,s*.25,-.105,.15,.26),(.02,s*.25,-.105,.155,.265),(.07,s*.25,-.105,.155,.265),(.10,s*.25,-.105,.15,.26),(.16,s*.25,-.08,.142,.23),(.22,s*.25,-.025,.115,.16)],'leather','foot.'+label,1)
        rings('Armored boot instep '+label,[(.08,s*.25,-.12,.142,.236),(.105,s*.25,-.12,.148,.237),(.16,s*.25,-.11,.135,.214),(.205,s*.25,-.04,.11,.14)],'armor_edge','foot.'+label,1)
        line('Boot cuff silver rim '+label,[(s*.25+.145*cos(j*2*pi/32),.008+.136*sin(j*2*pi/32),.37) for j in range(33)],.014,'steel','shin.'+label)
    # Short three-panel solid cloth cape, behind the body. Shape keys allow authored follow-through.
    cape=[]
    for k,(lo,hi) in enumerate([(-1,-.30),(-.34,.34),(.30,1)]):
        vs=[];rows=9;cols=9
        for i in range(rows):
            t=i/(rows-1)
            for j in range(cols):
                u=lo+(hi-lo)*j/(cols-1);x=u*(.31+.29*t)
                y=.13+.24*t+.055*sin(u*4*pi+t*2)
                z=1.70-.87*t+.055*cos(u*5*pi)*t*t
                vs.append((x,y,z))
        fs=[]
        for i in range(rows-1):
            for j in range(cols-1):a=i*cols+j;fs.append((a,a+1,a+1+cols,a+cols))
        ob=rigid('Crimson cape panel '+str(k),vs,fs,'cape_crimson','chest',sub=2)
        sol=ob.modifiers.new('Woven cloth thickness','SOLIDIFY');sol.thickness=.018
        ob.shape_key_add(name='Basis');key=ob.shape_key_add(name='FollowThrough')
        for i,v in enumerate(key.data):
            t=(i//cols)/(rows-1);v.co.y+=.23*t*t;v.co.x+=.13*t*t;v.co.z+=.09*t*t
        cape.append(ob)
    for s in [-1,1]:
        patch('Cape draped shoulder '+str(s),[(s*.08,-.12,1.73),(s*.25,-.16,1.73),(s*.47,-.01,1.58),(s*.50,.20,1.58),(s*.28,.22,1.73)],.028,'cape_crimson','chest',.025)
    uv('Silver cape clasp',(-.16,-.218,1.655),(.069,.025,.069),'steel','chest')
    uv('Clasp dark inset',(-.16,-.244,1.655),(.048,.008,.048),'armor_graphite','chest')
    # Wide single-edged curved blade: closed faceted volume with separate polished cutting bevel.
    handle=(-.62,-.18,.91)
    rings('Sword wrapped grip',[(.80,-.62,-.18,.035,.035),(.82,-.62,-.18,.038,.038),(1.03,-.62,-.18,.036,.036),(1.05,-.62,-.18,.03,.03)],'leather','hand.R',1,20)
    for z in [.83,.865,.90,.935,.97,1.005]:
        rings('Grip wrap %.3f'%z,[(z,-.62,-.18,.039,.039),(z+.012,-.62,-.18,.039,.039)],'warm_metal','hand.R',0,20)
    uv('Sword pommel',(-.62,-.18,1.067),(.046,.046,.045),'warm_metal','hand.R')
    uv('Sword oval guard',(-.62,-.18,.792),(.133,.072,.029),'warm_metal','hand.R')
    outline=[(-.685,-.18,.77),(-.545,-.18,.77),(-.515,-.18,.52),(-.51,-.18,.26),(-.54,-.18,.015),(-.62,-.18,-.12),(-.675,-.18,.13),(-.695,-.18,.43)]
    weapon=patch('Weapon curved wide steel blade',outline,.038,'blade_core','hand.R',.003)
    edge=[(-.545,-.187,.77),(-.515,-.187,.52),(-.51,-.187,.26),(-.54,-.187,.015),(-.62,-.187,-.12),(-.59,-.209,.10),(-.56,-.209,.34),(-.58,-.209,.77)]
    patch('Weapon polished cutting bevel',edge,.008,'blade_edge','hand.R',.001)
    line('Blade spine ridge',[(-.684,-.197,.75),(-.696,-.197,.43),(-.675,-.197,.13),(-.62,-.197,-.12)],.008,'steel','hand.R')
    return {'objects':objects,'materials':M,'weapon':weapon,'head':head,'cape':cape,'cape_panels':cape,'weapon_grip':handle,'height':2.96,'front_axis':'-Y'}
