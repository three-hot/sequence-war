"""MODEL-ANIME-02: editable native 3D forms, no image planes or textures.
Static art model. Z up and front -Y. Shapes are authored for a standing review.
"""
import bpy, math
from mathutils import Vector
from math import sin, cos, pi

def cel(name, colors, cuts=(.31,.63), flat=False):
    m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*colors[-1],1)
    ns=m.node_tree.nodes;ns.clear();out=ns.new('ShaderNodeOutputMaterial');em=ns.new('ShaderNodeEmission')
    m.node_tree.links.new(em.outputs[0],out.inputs['Surface'])
    if flat:em.inputs[0].default_value=(*colors[-1],1);return m
    dif=ns.new('ShaderNodeBsdfDiffuse');dif.inputs[0].default_value=(1,1,1,1)
    rgb=ns.new('ShaderNodeShaderToRGB');r=ns.new('ShaderNodeValToRGB');r.color_ramp.interpolation='CONSTANT'
    ramp=r.color_ramp;ramp.elements.remove(ramp.elements[1]);ramp.elements[0].position=0;ramp.elements[0].color=(*colors[0],1)
    for t,c in zip(cuts,colors[1:]):e=ramp.elements.new(t);e.color=(*c,1)
    m.node_tree.links.new(dif.outputs[0],rgb.inputs[0]);m.node_tree.links.new(rgb.outputs[0],r.inputs[0]);m.node_tree.links.new(r.outputs[0],em.inputs[0])
    return m

def build_character():
    O=[]
    M={
      'ink':cel('Ink - deep warm black',[(.012,.010,.016)],flat=True),
      'skin':cel('Skin - porcelain peach',[(.53,.30,.25),(.82,.54,.43),(.96,.72,.59)],(.19,.58)),
      'skinshadow':cel('Skin warm inner planes',[(.54,.29,.24)],flat=True),
      'hair':cel('Hair - charcoal violet',[(.015,.013,.021),(.035,.030,.046),(.072,.061,.089)],(.27,.72)),
      'hairlit':cel('Hair alternate cool planes',[(.023,.020,.031),(.052,.044,.068),(.105,.086,.126)],(.27,.75)),
      'cloth':cel('Charcoal folded fabric',[(.025,.026,.034),(.057,.059,.074),(.104,.107,.131)],(.29,.73)),
      'clothlit':cel('Fabric raised folds',[(.037,.039,.051),(.080,.083,.105),(.133,.139,.17)],(.29,.73)),
      'armor':cel('Graphite armor planes',[(.037,.043,.060),(.10,.12,.17),(.19,.22,.29)],(.30,.72)),
      'edge':cel('Blue grey armor bindings',[(.12,.15,.21),(.23,.28,.37),(.37,.43,.53)],(.28,.70)),
      'steel':cel('Silver armor three planes',[(.20,.23,.30),(.43,.49,.59),(.73,.78,.85)],(.28,.70)),
      'bright':cel('Bright silver edges',[(.40,.45,.54),(.67,.72,.80),(.88,.90,.94)],(.25,.65)),
      'cape':cel('Crimson cloak folds',[(.19,.014,.032),(.43,.031,.062),(.68,.064,.105)],(.28,.68)),
      'capedark':cel('Cloak wine underside',[(.12,.009,.023),(.25,.018,.044),(.38,.027,.064)],(.28,.70)),
      'belt':cel('Dark brown leather',[(.037,.026,.027),(.09,.064,.061),(.16,.12,.11)],(.27,.73)),
      'gold':cel('Warm sword fittings',[(.16,.13,.10),(.34,.28,.20),(.59,.50,.36)],(.25,.70)),
      'white':cel('Cool eye whites',[(.64,.64,.68)],flat=True),
      'iris':cel('Cold slate irises',[(.26,.29,.35)],flat=True),
      'irislight':cel('Iris lower reflected grey',[(.48,.51,.57)],flat=True),
      'lip':cel('Fine muted mouth',[(.31,.14,.13)],flat=True),
    }
    def mesh(name,vs,fs,mat,smooth=False,bevel=0,solid=0):
        me=bpy.data.meshes.new(name);me.from_pydata(vs,[],fs);me.update()
        ob=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(ob);O.append(ob);me.materials.append(M[mat])
        for p in me.polygons:p.use_smooth=smooth
        if bevel:md=ob.modifiers.new('Small crafted edge bevel','BEVEL');md.width=bevel;md.segments=1
        if solid:md=ob.modifiers.new('Real thickness','SOLIDIFY');md.thickness=solid
        return ob
    def plate(name,pts,mat,depth=.025,bevel=.004):
        n=len(pts);vs=list(pts)+[(x,y+depth,z) for x,y,z in pts]
        fs=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
        return mesh(name,vs,fs,mat,False,bevel)
    def tube(name,rows,mat,n=10,smooth=False):
        vs=[]
        for z,x,y,w,d in rows:
            for j in range(n):a=2*pi*j/n;vs.append((x+w*cos(a),y+d*sin(a),z))
        fs=[tuple(range(n-1,-1,-1))]
        for i in range(len(rows)-1):
            for j in range(n):a=i*n+j;b=i*n+(j+1)%n;fs.append((a,b,b+n,a+n))
        fs.append(tuple((len(rows)-1)*n+j for j in range(n)))
        return mesh(name,vs,fs,mat,smooth)
    def line(name,pts,width,mat='ink',res=2):
        cu=bpy.data.curves.new(name,'CURVE');cu.dimensions='3D';cu.resolution_u=12;cu.bevel_depth=width;cu.bevel_resolution=res
        sp=cu.splines.new('POLY');sp.points.add(len(pts)-1)
        for v,p in zip(sp.points,pts):v.co=(*p,1)
        ob=bpy.data.objects.new(name,cu);bpy.context.collection.objects.link(ob);cu.materials.append(M[mat]);O.append(ob);return ob
    def ellipsoid(name,c,sc,mat,n=24,rows=14):
        return tube(name,[(c[2]+sc[2]*sin(-pi/2+pi*i/rows),c[0],c[1],max(.0001,sc[0]*cos(-pi/2+pi*i/rows)),max(.0001,sc[1]*cos(-pi/2+pi*i/rows))) for i in range(rows+1)],mat,n,True)
    # Flattened anime face with authored jaw widths. Front surface is almost planar.
    face_rows=[(2.00,.025,.10,-.265),(2.035,.12,.15,-.29),(2.10,.245,.21,-.325),(2.22,.355,.27,-.35),(2.36,.415,.31,-.356),(2.51,.425,.33,-.350),(2.67,.38,.31,-.32),(2.80,.265,.245,-.25),(2.86,.07,.10,-.06)]
    vs=[];n=48
    for z,w,back,front in face_rows:
        for j in range(n):
            a=j*2*pi/n;x=w*cos(a)
            y=front+.13*abs(cos(a))**3 if sin(a)<0 else .015+back*sin(a)
            vs.append((x,y,z))
    fs=[]
    for i in range(len(face_rows)-1):
        for j in range(n):a=i*n+j;b=i*n+(j+1)%n;fs.append((a,b,b+n,a+n))
    fs +=[tuple(range(n-1,-1,-1)),tuple((len(face_rows)-1)*n+j for j in range(n))]
    mesh('Face sculpt - planar cheeks pointed jaw',vs,fs,'skin',True)
    tube('Neck',[(1.83,0,.01,.104,.094),(2.06,0,.01,.12,.095)],'skin',16,True)
    # Low relief almond eyes, actual inset curved surfaces rather than spheres.
    def fy(x):return -.356+.13*(abs(x)/.415)**3
    for s in [-1,1]:
        def eyepts(coords,extra=.008):return [(s*x,fy(x)-extra,z) for x,z in coords]
        white=[(.064,2.374),(.13,2.381),(.255,2.405),(.321,2.423),(.285,2.346),(.202,2.327),(.119,2.341)]
        plate('Narrow half-lidded eye '+str(s),eyepts(white),'white',.008,0)
        # Truncated iris deliberately disappears beneath the upper lid.
        iris=[(.151,2.386),(.214,2.395),(.238,2.374),(.232,2.345),(.197,2.334),(.164,2.348)]
        plate('Cold grey iris '+str(s),eyepts(iris,.012),'iris',.003,0)
        plate('Iris lower plane '+str(s),eyepts([(.169,2.348),(.199,2.340),(.227,2.350),(.230,2.359),(.172,2.357)],.015),'irislight',.002,0)
        plate('Dark narrow pupil '+str(s),eyepts([(.183,2.390),(.204,2.393),(.207,2.354),(.193,2.348),(.184,2.357)],.018),'ink',.002,0)
        line('Upper black eyelid '+str(s),eyepts([(.062,2.378),(.13,2.386),(.25,2.410),(.324,2.430)],.021),.009)
        line('Lower thin eyelid '+str(s),eyepts([(.12,2.339),(.20,2.324),(.282,2.343)],.012),.003)
        plate('Low diagonal eyebrow '+str(s),eyepts([(.065,2.441),(.076,2.468),(.287,2.492),(.308,2.478)],.014),'hair',.008,0)
        ellipsoid('Ear '+str(s),(s*.421,-.006,2.304),(.060,.065,.103),'skin',20,12)
        line('Inner ear fold '+str(s),[(s*.445,-.063,2.345),(s*.458,-.068,2.312),(s*.442,-.066,2.273)],.007,'skinshadow')
    # Nose is a small plane at the center, mouth a fine short broken line.
    plate('Nose small anime plane',[(.006,-.363,2.333),(.034,-.393,2.252),(.015,-.398,2.237),(.027,-.363,2.25)],'skin',.008,0)
    line('Nose fine shadow',[(.031,-.397,2.259),(.021,-.401,2.239)],.0035,'skinshadow')
    line('Quiet neutral mouth',[(-.063,-.343,2.131),(.014,-.350,2.143),(.068,-.342,2.142)],.0035,'lip')
    # Crown/back is a shaped open shell. Facial opening stops above eyebrows.
    vs=[];n=40;rows=10
    for i in range(rows):
        t=i/(rows-1)
        for j in range(n):
            a=j*2*pi/n;front=max(0,-sin(a));bottom=2.22+.41*front
            z=bottom+(3.015-bottom)*sin(t*pi/2);rad=cos(t*pi/2)
            vs.append((.485*cos(a)*rad,.045+.37*sin(a)*rad,z))
    fs=[]
    for i in range(rows-1):
        for j in range(n):a=i*n+j;b=i*n+(j+1)%n;fs.append((a,b,b+n,a+n))
    mesh('Hair back and crown open shell',vs,fs,'hair',True,solid=.025)
    def leaf(name,ps,width,mat='hair',ridge=.035):
        # Curved sharp leaf with five cross-section rails, never a cylindrical strand.
        ps=[Vector(p) for p in ps];vs=[];steps=12
        for i in range(steps):
            t=i/(steps-1);p=(1-t)**3*ps[0]+3*(1-t)**2*t*ps[1]+3*(1-t)*t*t*ps[2]+t**3*ps[3]
            tangent=3*(1-t)**2*(ps[1]-ps[0])+6*(1-t)*t*(ps[2]-ps[1])+3*t*t*(ps[3]-ps[2])
            sideways=Vector((tangent.z,0,-tangent.x)).normalized()
            w=width*(.60+.65*sin(pi*t))*(1-t)**.55
            for q in [-1,-.5,0,.5,1]:
                v=p+sideways*w*q;v.y-=ridge*(1-abs(q))*sin(pi*(.15+.85*t));vs.append(v)
        fs=[]
        for i in range(steps-1):
            for j in range(4):a=i*5+j;fs.append((a,a+1,a+6,a+5))
        return mesh(name,vs,fs,mat,True,solid=.014)
    # Radial sweep, uneven lengths and broad negative spaces are the primary identity.
    locks=[
      ([(.13,-.16,2.99),(-.08,-.38,2.91),(-.34,-.40,2.74),(-.53,-.28,2.72)],.145,'hairlit'),
      ([(.11,-.20,2.96),(-.12,-.39,2.83),(-.31,-.43,2.59),(-.48,-.30,2.57)],.15,'hair'),
      ([(.14,-.22,2.96),(-.04,-.39,2.78),(-.22,-.44,2.55),(-.39,-.32,2.45)],.14,'hairlit'),
      ([(.17,-.22,2.96),(.10,-.39,2.77),(-.03,-.46,2.52),(-.16,-.39,2.44)],.135,'hair'),
      ([(.23,-.19,2.96),(.29,-.37,2.78),(.12,-.46,2.49),(-.035,-.42,2.345)],.12,'hairlit'),
      ([(.28,-.16,2.94),(.39,-.31,2.77),(.32,-.40,2.52),(.18,-.37,2.405)],.115,'hair'),
      ([(.31,-.13,2.94),(.48,-.24,2.76),(.46,-.30,2.58),(.45,-.21,2.34)],.10,'hairlit'),
      ([(-.25,-.21,2.79),(-.42,-.29,2.60),(-.44,-.29,2.39),(-.39,-.23,2.25)],.075,'hair'),
      ([(.36,-.13,2.73),(.46,-.23,2.55),(.44,-.25,2.34),(.42,-.17,2.24)],.065,'hair'),
    ]
    for i,(ps,w,m) in enumerate(locks):leaf('Swept leaf fringe %02d'%i,ps,w,m)
    for s in [-1,1]:
        for i in range(4):
            z=2.33+i*.135
            leaf('Outer jagged side layer %s %s'%(s,i),[(s*.34,.04,z+.23),(s*.49,-.04,z+.10),(s*.49,-.04,z-.015),(s*(.49+.065*(i%2)),.015,z-.04)],.07 if i<3 else .10,'hairlit' if i%2 else 'hair')
        leaf('Back nape pointed layer '+str(s),[(s*.27,.28,2.63),(s*.40,.26,2.43),(s*.37,.18,2.22),(s*.43,.15,2.17)],.09)
    leaf('Crown stray upward sweep',[(.12,.02,2.94),(.25,-.01,3.04),(.18,.01,3.16),(.065,.015,3.20)],.058,'hairlit')
    leaf('Crown leftward flick',[(-.15,.02,2.96),(-.31,-.01,3.02),(-.49,-.005,2.94),(-.57,.025,3.01)],.075)
    leaf('Crown rightward flick',[(.26,.10,2.96),(.43,.02,3.06),(.54,.04,2.95),(.60,.10,2.96)],.058,'hairlit')
    # Torso is tailored, angular and narrow at waist, not inflated.
    tube('Fitted tunic torso',[(1.04,0,0,.26,.155),(1.20,0,.005,.245,.155),(1.40,0,.01,.282,.17),(1.67,0,.015,.34,.18),(1.81,0,.025,.31,.16),(1.86,0,.02,.13,.105)],'cloth',12)
    plate('Angular layered breastplate',[(-.29,-.162,1.73),(-.12,-.211,1.78),(.235,-.167,1.56),(.18,-.184,1.32),(-.14,-.20,1.31),(-.275,-.167,1.46)],'armor',.055)
    plate('Chest left blue armor plane',[(-.29,-.18,1.73),(-.12,-.225,1.73),(-.095,-.231,1.46),(-.22,-.20,1.53)],'edge',.012,0)
    line('Diagonal chest silver inset',[(-.235,-.213,1.73),(-.03,-.243,1.60),(.172,-.206,1.51)],.009,'steel')
    plate('Lower torso diagonal fabric fold',[(-.22,-.172,1.30),(.11,-.19,1.51),(.19,-.18,1.40),(-.13,-.18,1.25)],'clothlit',.018,0)
    for s in [-1,1]:
        plate('Tall split collar '+str(s),[(s*.052,-.10,1.88),(s*.13,-.085,2.045),(s*.365,.005,2.09),(s*.288,.105,1.82)],'armor',.035)
        line('Collar edge '+str(s),[(s*.06,-.113,1.90),(s*.13,-.10,2.05),(s*.365,-.005,2.095)],.008,'edge')
        plate('Split fitted coat skirt '+str(s),[(s*.018,-.17,1.20),(s*.25,-.15,1.20),(s*.35,-.13,.94),(s*.113,-.23,.85)],'armor',.045)
        line('Coat skirt pale binding '+str(s),[(s*.027,-.195,1.18),(s*.112,-.25,.86),(s*.348,-.15,.95)],.013,'edge')
    tube('Wide dark leather belt',[(1.16,0,0,.263,.17),(1.26,0,0,.263,.17)],'belt',16)
    plate('Diamond silver belt buckle',[(.077,-.193,1.207),(.13,-.195,1.278),(.182,-.193,1.212),(.13,-.20,1.145)],'bright',.024)
    plate('Buckle dark inset',[(.100,-.201,1.209),(.13,-.203,1.25),(.158,-.201,1.211),(.13,-.206,1.17)],'belt',.009,0)
    # Arms: pointed shoulder transition and cloth fold cross sections.
    for s in [-1,1]:
        lab='R' if s<0 else 'L'
        tube('Folded narrow upper sleeve '+lab,[(1.30,s*.52,-.015,.090,.092),(1.34,s*.52,-.01,.106,.10),(1.43,s*.48,0,.108,.103),(1.50,s*.45,.025,.122,.115),(1.61,s*.415,.035,.115,.112),(1.74,s*.36,.03,.125,.13),(1.80,s*.33,.035,.09,.09)],'cloth',9)
        # Triangular raised crease planes break the smooth sleeve cylinder.
        plate('Sleeve elbow diagonal crease '+lab,[(s*.415,-.092,1.52),(s*.53,-.095,1.40),(s*.47,-.12,1.34),(s*.55,-.06,1.40)],'clothlit',.008,0)
        line('Sleeve seam '+lab,[(s*.40,-.10,1.67),(s*.46,-.12,1.54),(s*.49,-.105,1.47)],.004,'ink')
        # Pointed vambrace shell, multiple planes along the entire forearm.
        ztop=1.43 if s<0 else 1.39;zbot=1.06 if s<0 else 1.04
        xbot=s*.63;xtop=s*.52
        tube('Forearm cloth under armor '+lab,[(zbot,xbot,-.07,.073,.07),(ztop,xtop,-.015,.09,.09)],'cloth',10)
        front=[(s*.47,-.105,ztop-.02),(s*.51,-.14,ztop+.065),(s*.60,-.13,ztop-.04),(s*.711,-.13,zbot+.04),(s*.65,-.20,zbot-.015),(s*.565,-.18,zbot+.055)]
        plate('Silver pointed full forearm armor '+lab,front,'steel',.085,.005)
        plate('Vambrace central bright ridge '+lab,[(s*.51,-.155,ztop+.05),(s*.56,-.182,ztop-.015),(s*.66,-.219,zbot+.045),(s*.638,-.225,zbot+.015)],'bright',.012,0)
        line('Silver cuff lower edging '+lab,[(s*.565,-.194,zbot+.055),(s*.65,-.216,zbot-.015),(s*.711,-.145,zbot+.04)],.010,'edge')
        # Compact glove mass with four individually shaped curled fingers.
        tube('Black glove palm '+lab,[(zbot-.12,s*.66,-.11,.068,.065),(zbot-.02,s*.65,-.09,.085,.072),(zbot+.025,s*.63,-.075,.07,.065)],'cloth',10)
        for j in range(4):
            x=s*(.602+j*.029);z=zbot-.084-(.014 if j==3 else 0)
            tube('Visible folded finger %s %d'%(lab,j),[(z-.032,x,-.155,.013,.018),(z-.005,x,-.177,.018,.021),(z+.041,x,-.15,.016,.018)],'skin',8,True)
        ellipsoid('Glove thumb '+lab,(s*.708,-.143,zbot-.012),(.028,.028,.045),'skin',16,10)
    # Spread stance: front-facing faceted trousers and continuous calf-to-boot shapes.
    for s in [-1,1]:
        lab='R' if s<0 else 'L';x=s*.30
        tube('Angular trousers '+lab,[(.34,s*.315,.02,.102,.105),(.47,s*.31,.012,.117,.112),(.56,s*.30,-.003,.132,.123),(.66,s*.28,-.025,.14,.14),(.77,s*.25,-.01,.16,.155),(.95,s*.20,0,.16,.16),(1.13,s*.18,0,.15,.15)],'cloth',10)
        plate('Trouser sweeping fold '+lab,[(s*.18,-.154,1.02),(s*.30,-.15,.77),(s*.42,-.10,.68),(s*.33,-.16,.71),(s*.21,-.17,.86)],'clothlit',.008,0)
        plate('Large faceted knee guard '+lab,[(s*.29,-.165,.74),(s*.425,-.125,.63),(s*.30,-.185,.49),(s*.18,-.15,.60)],'edge',.065)
        plate('Knee darker inset face '+lab,[(s*.29,-.183,.71),(s*.405,-.148,.63),(s*.30,-.20,.52)],'armor',.012,0)
        tube('High armored boot shaft '+lab,[(.12,x,.02,.137,.147),(.21,x,.02,.135,.14),(.37,x,.02,.13,.13),(.43,x,.02,.15,.14)],'armor',10)
        # Flat sole and angled toe, no round brown shoe.
        tube('Thick boot black sole '+lab,[(0,x,-.07,.155,.235),(.045,x,-.07,.16,.24),(.075,x,-.07,.156,.237)],'ink',12)
        tube('Angular steel boot toe '+lab,[(.073,x,-.08,.151,.228),(.13,x,-.075,.15,.22),(.20,x,-.025,.125,.155),(.235,x,.02,.112,.118)],'armor',10)
        plate('Boot instep bright armor strap '+lab,[(x-.132,-.16,.23),(x-.10,-.23,.19),(x+.12,-.19,.13),(x+.146,-.12,.17)],'steel',.027)
        line('Boot toe grey perimeter '+lab,[(x-.14,-.15,.09),(x-.10,-.277,.09),(x+.10,-.277,.09),(x+.15,-.13,.09)],.009,'edge')
        line('Boot upper lip '+lab,[(x+.148*cos(j*2*pi/20),.02+.14*sin(j*2*pi/20),.43) for j in range(21)],.010,'edge')
    # Tailored short cape: three-dimensional radial shoulder drape and flared asymmetric hem.
    # Each explicit ridge folds in Y; the left hem blows outward to expose the silhouette.
    cape_rows=[
      [(-.35,.12,1.86),(-.21,.18,1.89),(0,.205,1.91),(.23,.18,1.88),(.39,.10,1.81)],
      [(-.52,.22,1.65),(-.29,.31,1.70),(0,.29,1.73),(.28,.26,1.68),(.48,.15,1.58)],
      [(-.71,.26,1.42),(-.42,.39,1.43),(-.12,.33,1.48),(.23,.29,1.42),(.50,.19,1.32)],
      [(-.94,.22,1.13),(-.55,.41,1.18),(-.19,.33,1.17),(.18,.30,1.12),(.53,.17,1.09)],
      [(-1.03,.17,.99),(-.66,.37,.89),(-.27,.31,.98),(.10,.28,.87),(.52,.14,.98)],
    ]
    vs=[p for row in cape_rows for p in row];fs=[]
    for i in range(4):
        for j in range(4):a=i*5+j;fs.extend([(a,a+1,a+6),(a,a+6,a+5)])
    mesh('Cape sculpted flared pleated back',vs,fs,'cape',False,solid=.022)
    for s in [-1,1]:
        # front shoulder fabric has radial folds and wraps into back cape
        pts=[(s*.07,-.11,1.86),(s*.22,-.16,1.91),(s*.39,-.06,1.79),(s*.53,.055,1.65),(s*.39,.22,1.72),(s*.20,.20,1.88)]
        plate('Crimson shoulder mantle '+str(s),pts,'cape',.022,0)
        plate('Shoulder cloak bright fold '+str(s),[(s*.14,-.155,1.87),(s*.33,-.085,1.83),(s*.51,.045,1.67),(s*.29,-.035,1.79)],'cape',.01,0)
        line('Shoulder draped crease '+str(s),[(s*.12,-.17,1.85),(s*.31,-.11,1.78),(s*.49,.035,1.68)],.005,'capedark')
    ellipsoid('Silver round cape clasp',(-.15,-.221,1.79),(.064,.020,.064),'steel',24,12)
    ellipsoid('Clasp inner disc',(-.15,-.243,1.79),(.046,.006,.046),'edge',24,12)
    # A long, broad curved single-edged sword points diagonally down-left in the camera.
    # Construct in a local XZ blade plane around the actual right-hand grip.
    grip=Vector((-.65,-.17,1.035));direction=Vector((-.68,0,-.73)).normalized();side=Vector((-direction.z,0,direction.x))
    def swordpoint(t,w,y=0):return grip+direction*t+side*w+Vector((0,y,0))
    # Grip projects up/right of guard and is visibly enclosed by the hand.
    def sword_ring(name,t,r,mat):
        vs=[]
        for dt in [-.009,.009]:
            for j in range(24):a=2*pi*j/24;vs.append(swordpoint(t+dt,r*cos(a),r*sin(a)))
        fs=[tuple(range(23,-1,-1)),tuple(range(24,48))]+[(j,(j+1)%24,(j+1)%24+24,j+24) for j in range(24)]
        return mesh(name,vs,fs,mat,True)
    vs=[]
    for t in [-.18,.14]:
        for j in range(12):a=2*pi*j/12;vs.append(swordpoint(t,.033*cos(a),.033*sin(a)))
    mesh('Sword dark leather grip',vs,[(j,(j+1)%12,(j+1)%12+12,j+12) for j in range(12)]+[tuple(range(11,-1,-1)),tuple(range(12,24))],'belt')
    for t in [-.16,-.11,-.06,-.01,.04,.09]:sword_ring('Sword grip winding '+str(t),t,.036,'gold')
    sword_ring('Sword rounded pommel',-.19,.047,'gold');sword_ring('Broad oval sword guard',.16,.113,'gold')
    # closed blade core and separate sharp silver bevel, length approx1.32 from guard
    outline=[(.19,-.074),(.19,.092),(.50,.104),(.84,.085),(1.15,.020),(1.46,-.13),(1.18,-.112),(.73,-.096)]
    p=[swordpoint(t,w,-.025) for t,w in outline];blade=plate('Long wide single edged sword',p,'steel',.05,.002)
    bevel=[(.19,.092),(.50,.104),(.84,.085),(1.15,.020),(1.46,-.13),(1.17,-.026),(.82,.025),(.48,.045),(.19,.04)]
    plate('Sword broad white cutting plane',[swordpoint(t,w,-.031) for t,w in bevel],'bright',.008,0)
    line('Sword spine dark line',[swordpoint(t,w,-.029) for t,w in [(.20,-.074),(.73,-.096),(1.18,-.112),(1.46,-.13)]],.004,'edge')
    # Native objects are retained individually and editable; a single root is convenient to inspect.
    root=bpy.data.objects.new('CHARACTER - cold swordsman',None);bpy.context.collection.objects.link(root)
    for ob in O:ob.parent=root
    return {'root':root,'objects':O,'materials':M,'weapon':blade}
