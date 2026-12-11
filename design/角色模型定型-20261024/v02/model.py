"""MODEL-ROUND-03. Native editable, volumetric stylized character.
No imported art, textures, image planes, animation or reused v01 geometry.
"""
import bpy, math
from mathutils import Vector
from math import sin,cos,pi

def material(name,c,rough=.8,metal=0,spec=.18):
    m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*c,1)
    p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1)
    p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal
    p.inputs['Specular IOR Level'].default_value=spec
    return m

def build_character():
    O=[];M={
      'skin':material('Warm porcelain skin',(.83,.56,.43),.88,0,.12),
      'ear':material('Soft ear shadows',(.49,.25,.22),.9,0,.12),
      'hair':material('Near black violet hair',(.031,.027,.042),.72,0,.17),
      'hair2':material('Alternate soft hair clumps',(.045,.039,.060),.75,0,.16),
      'cloth':material('Charcoal woven fabric',(.054,.058,.074),.95,0,.10),
      'cloth2':material('Raised charcoal fabric seams',(.085,.09,.115),.95,0,.10),
      'armor':material('Curved graphite armor',(.12,.15,.205),.68,.12,.25),
      'edge':material('Slate armor edge bindings',(.235,.28,.365),.7,.12,.25),
      'steel':material('Satin silver guards',(.48,.54,.64),.48,.32,.32),
      'bright':material('Blade polished bevel',(.72,.77,.84),.39,.40,.3),
      'cape':material('Soft crimson cloth',(.43,.023,.05),.98,0,.10),
      'capedark':material('Wine red cloth underside',(.23,.012,.029),.98,0,.10),
      'belt':material('Dark leather',(.075,.050,.048),.9,0,.15),
      'gold':material('Muted sword bronze',(.39,.31,.21),.65,.24,.26),
      'ink':material('Soft black facial lines',(.009,.009,.014),.9,0,.1),
      'white':material('Cool eye whites',(.77,.77,.79),.86,0,.1),
      'iris':material('Grey blue irises',(.23,.28,.34),.76,0,.15),
      'irislit':material('Iris reflected lower grey',(.43,.48,.54),.76,0,.15),
      'glint':material('Tiny eye catches',(.95,.96,.98),.65,0,.1),
      'lip':material('Muted neutral lip line',(.30,.13,.115),.9,0,.1)}
    def mesh(name,vs,fs,mat,sub=0,solid=0,bevel=0):
        me=bpy.data.meshes.new(name);me.from_pydata(vs,[],fs);me.update();ob=bpy.data.objects.new(name,me)
        bpy.context.collection.objects.link(ob);O.append(ob);me.materials.append(M[mat])
        for p in me.polygons:p.use_smooth=True
        if sub:md=ob.modifiers.new('Authored smooth surface','SUBSURF');md.levels=sub;md.render_levels=sub
        if solid:md=ob.modifiers.new('Physical shell thickness','SOLIDIFY');md.thickness=solid;md.offset=0
        if bevel:md=ob.modifiers.new('Soft crafted bevel','BEVEL');md.width=bevel;md.segments=3
        return ob
    def rings(name,rows,mat,n=32,sub=1):
        vs=[]
        for z,x,y,rx,ry in rows:
            for j in range(n):a=j*2*pi/n;vs.append((x+rx*cos(a),y+ry*sin(a),z))
        fs=[tuple(range(n-1,-1,-1))]
        for i in range(len(rows)-1):
            for j in range(n):a=i*n+j;b=i*n+(j+1)%n;fs.append((a,b,b+n,a+n))
        fs.append(tuple((len(rows)-1)*n+j for j in range(n)))
        return mesh(name,vs,fs,mat,sub)
    def oval(name,c,r,mat,n=28,rows=16):
        return rings(name,[(c[2]+r[2]*sin(-pi/2+pi*i/rows),c[0],c[1],max(.0005,r[0]*cos(-pi/2+pi*i/rows)),max(.0005,r[1]*cos(-pi/2+pi*i/rows))) for i in range(rows+1)],mat,n,1)
    def line(name,pts,w,mat='ink'):
        cu=bpy.data.curves.new(name,'CURVE');cu.dimensions='3D';cu.resolution_u=12;cu.bevel_depth=w;cu.bevel_resolution=3
        sp=cu.splines.new('POLY');sp.points.add(len(pts)-1)
        for v,p in zip(sp.points,pts):v.co=(*p,1)
        ob=bpy.data.objects.new(name,cu);bpy.context.collection.objects.link(ob);cu.materials.append(M[mat]);O.append(ob);return ob
    def plate(name,pts,mat,depth=.018,bevel=.008):
        n=len(pts);vs=list(pts)+[(x,y+depth,z) for x,y,z in pts]
        fs=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]+[(j,(j+1)%n,(j+1)%n+n,j+n) for j in range(n)]
        return mesh(name,vs,fs,mat,bevel=bevel)
    # Rounded cheeks, a gently curved facial surface and a small but clear chin.
    rows=[(2.005,.045,.08,-.032),(2.025,.115,.135,-.025),(2.075,.235,.20,-.012),(2.17,.355,.275,0),(2.30,.418,.325,.012),(2.43,.437,.345,.020),(2.59,.42,.342,.035),(2.73,.345,.30,.045),(2.82,.215,.20,.045),(2.86,.025,.035,.04)]
    def face_y(x,z):
        i=max(0,min(len(rows)-2,next((i for i in range(len(rows)-1) if rows[i][0]<=z<=rows[i+1][0]),len(rows)-2)))
        a,b=rows[i],rows[i+1];t=max(0,min(1,(z-a[0])/(b[0]-a[0])))
        w=a[1]*(1-t)+b[1]*t;d=a[2]*(1-t)+b[2]*t;cy=a[3]*(1-t)+b[3]*t
        return cy-d*max(.0001,1-(x/w)**2)**.34
    vs=[];n=48
    for z,w,d,cy in rows:
        for j in range(n):
            a=j*2*pi/n;x=w*cos(a)
            y=cy-d*abs(sin(a))**.68 if sin(a)<0 else cy+d*sin(a)
            vs.append((x,y,z))
    fs=[]
    for i in range(len(rows)-1):
        for j in range(n):a=i*n+j;b=i*n+(j+1)%n;fs.append((a,b,b+n,a+n))
    fs.extend([tuple(range(n-1,-1,-1)),tuple((len(rows)-1)*n+j for j in range(n))])
    mesh('Head - continuous cheek jaw cranium',vs,fs,'skin',2)
    rings('Neck between head and collar',[(1.83,0,.04,.11,.10),(1.90,0,.025,.12,.11),(2.065,0,.015,.13,.11)],'skin',28,2)
    # Expressive narrow eyes; more alert upper lid and angled brows than v01.
    for s in [-1,1]:
        def pts(p,off=.009):return [(s*x,face_y(x,z)-off,z) for x,z in p]
        # Dense curved almond surface follows the cheek in X,Y,Z; no trapezoid plaque.
        def eyelids(u):
            base=2.376+.047*u
            return base+.014*sin(pi*u),base-.060*sin(pi*u)**.82
        ev=[];EU=27;EV=9
        for j in range(EU):
            u=.008+.984*j/(EU-1);x=.065+.245*u;top,bottom=eyelids(u)
            for k in range(EV):
                v=k/(EV-1);z=bottom+(top-bottom)*v
                ev.append((s*x,face_y(x,z)-.009-.003*sin(pi*u)*sin(pi*v),z))
        ef=[]
        for j in range(EU-1):
            for k in range(EV-1):q=j*EV+k;ef.append((q,q+EV,q+EV+1,q+1))
        mesh('Curved almond eye white '+str(s),ev,ef,'white',1,.002)
        plate('Slate iris '+str(s),pts([(.153,2.397),(.209,2.405),(.233,2.379),(.227,2.347),(.196,2.335),(.162,2.347)],.014),'iris',.004,.004)
        plate('Iris lower grey '+str(s),pts([(.166,2.351),(.196,2.341),(.223,2.351),(.225,2.360),(.169,2.360)],.019),'irislit',.002,.001)
        plate('Pupil '+str(s),pts([(.180,2.399),(.201,2.401),(.203,2.356),(.192,2.348),(.182,2.355)],.022),'ink',.002,.002)
        oval('Small eye catch '+str(s),(s*.177,face_y(.177,2.384)-.027,2.384),(.008,.003,.009),'glint',16,10)
        line('Soft curved upper eyelid '+str(s),pts([(.065+.245*u,eyelids(u)[0]+.001) for u in [j/24 for j in range(25)]],.014),.0055)
        line('Subtle curved lower eyelid '+str(s),pts([(.065+.245*u,eyelids(u)[1]) for u in [.16+.72*j/20 for j in range(21)]],.011),.0018,'ear')
        plate('Angled calm eyebrow '+str(s),pts([(.066,2.444),(.078,2.466),(.281,2.492),(.298,2.477)],.013),'hair',.010,.004)
        oval('Rounded ear '+str(s),(s*.421,.015,2.305),(.061,.065,.102),'skin',24,16)
        oval('Inner ear '+str(s),(s*.443,-.040,2.309),(.029,.018,.058),'ear',20,14)
        line('Ear curved fold '+str(s),[(s*.446,-.058,2.344),(s*.458,-.061,2.322),(s*.449,-.06,2.286)],.006,'skin')
    # Subtle continuous nose, kept small enough to retain anime face.
    # One integrated small nose volume, most of it buried in the curved face.
    rings('Single subtle nose form',[(2.229,.012,-.295,.010,.010),(2.241,.012,-.301,.018,.019),(2.260,.009,-.303,.017,.021),(2.290,.006,-.302,.012,.015),(2.319,.004,-.296,.005,.006)],'skin',24,2)
    line('Nose side accent',[(.024,-.323,2.251),(.021,-.320,2.238)],.0017,'ear')
    line('Short calm mouth',[(-.062,face_y(-.062,2.137)-.008,2.137),(.008,face_y(.008,2.145)-.008,2.145),(.064,face_y(.064,2.142)-.008,2.142)],.0035,'lip')
    # Closed 3D clumps swept along cubic curves; broad middle, pointed tip, varying depth.
    def clump(name,ps,width,depth,mat='hair'):
        ps=[Vector(p) for p in ps];vs=[];n=12;steps=16
        for i in range(steps):
            t=i/(steps-1)
            p=(1-t)**3*ps[0]+3*(1-t)**2*t*ps[1]+3*(1-t)*t*t*ps[2]+t**3*ps[3]
            tangent=3*(1-t)**2*(ps[1]-ps[0])+6*(1-t)*t*(ps[2]-ps[1])+3*t*t*(ps[3]-ps[2]);tangent.normalize()
            across=Vector((tangent.z,0,-tangent.x))
            if across.length<.01:across=Vector((1,0,0))
            across.normalize();out=tangent.cross(across).normalized()
            if out.y>0:across=-across;out=-out
            taper=max(.008,(.64+.50*sin(pi*t))*(1-t)**.68)
            for j in range(n):
                a=j*2*pi/n;v=p+across*(width*taper*cos(a))+out*(depth*taper*sin(a));vs.append(v)
        fs=[tuple(range(n-1,-1,-1))]
        for i in range(steps-1):
            for j in range(n):a=i*n+j;b=i*n+(j+1)%n;fs.append((a,b,b+n,a+n))
        fs.append(tuple((steps-1)*n+j for j in range(n)))
        return mesh(name,vs,fs,mat,1)
    # Inner hair volume stays beneath clumps; it is not the visible back hairstyle.
    rings('Hair inner skull volume',[(2.22,0,.13,.22,.19),(2.37,0,.13,.40,.27),(2.60,0,.09,.46,.34),(2.80,0,.07,.38,.29),(2.95,0,.04,.20,.17),(2.995,0,.04,.02,.02)],'hair',36,2)
    fringe=[
      ([(.16,-.12,2.96),(-.02,-.30,2.98),(-.30,-.36,2.86),(-.48,-.25,2.82)],.14,.060),
      ([(.16,-.18,2.95),(-.06,-.37,2.85),(-.31,-.39,2.61),(-.48,-.24,2.57)],.15,.064),
      ([(.18,-.20,2.95),(.04,-.38,2.79),(-.19,-.42,2.53),(-.34,-.29,2.45)],.14,.059),
      ([(.23,-.17,2.96),(.23,-.35,2.80),(.10,-.44,2.51),(-.075,-.40,2.35)],.125,.058),
      ([(.29,-.13,2.94),(.40,-.29,2.78),(.33,-.39,2.53),(.18,-.34,2.40)],.105,.052),
      ([(.34,-.09,2.91),(.49,-.18,2.75),(.46,-.29,2.52),(.43,-.18,2.29)],.087,.046),
      ([(-.26,-.16,2.77),(-.42,-.28,2.61),(-.44,-.27,2.37),(-.39,-.17,2.25)],.068,.044),
      ([(.35,-.10,2.75),(.45,-.23,2.56),(.42,-.25,2.34),(.39,-.14,2.23)],.060,.040)]
    for i,(ps,w,d) in enumerate(fringe):clump('Swept volumetric fringe %02d'%i,ps,w,d,'hair2' if i in [0,2,4] else 'hair')
    # Side clumps fan at different angles in all three axes, with pointed separated tips.
    for s in [-1,1]:
        side=[
          ([(s*.25,.14,2.92),(s*.43,.11,2.95),(s*.55,.05,2.84),(s*.58,.13,2.89)],.09,.055),
          ([(s*.35,.08,2.82),(s*.49,.02,2.71),(s*.49,-.03,2.56),(s*.58,.04,2.57)],.095,.052),
          ([(s*.37,.15,2.69),(s*.49,.09,2.54),(s*.48,.04,2.39),(s*.54,.09,2.35)],.085,.05),
          ([(s*.32,.23,2.57),(s*.45,.20,2.42),(s*.40,.14,2.26),(s*.45,.20,2.20)],.080,.049),
          ([(s*.24,.29,2.49),(s*.35,.26,2.32),(s*.29,.22,2.20),(s*.34,.26,2.15)],.078,.045)]
        for i,(ps,w,d) in enumerate(side):clump('Side irregular layered clump %s %d'%(s,i),ps,w,d,'hair2' if i%3==1 else 'hair')
    # Back clumps cover the inner volume with curved interleaved locks, not a smooth helmet.
    for i,x in enumerate([-.33,-.19,-.045,.11,.26,.37]):
        endx=x+(.035 if i%2 else -.035);z=2.18+abs(x)*.24
        clump('Back curved overlapping lock %02d'%i,[(x*.50,.23,2.91),(x*.95,.43,2.70),(x*1.10,.43,2.41),(endx,.27,z)],.105 if i<5 else .075,.063,'hair2' if i in [1,4] else 'hair')
    clump('Crown raised irregular tuft',[(.05,.03,2.92),(.20,-.01,3.04),(.16,.02,3.15),(.035,.045,3.19)],.065,.042,'hair2')
    clump('Left swept crown tuft',[(-.11,.08,2.93),(-.28,.05,3.00),(-.45,.06,2.92),(-.54,.10,2.99)],.075,.046)
    # Tailored rounded torso. Multiple rings control the silhouette before subdivision.
    rings('Continuous fitted tunic',[(.98,0,.015,.25,.15),(1.08,0,.015,.268,.17),(1.23,0,.02,.246,.162),(1.39,0,.02,.28,.178),(1.60,0,.025,.335,.19),(1.74,0,.03,.34,.178),(1.82,0,.04,.285,.15),(1.87,0,.04,.125,.105)],'cloth',36,2)
    # Curved chest armor follows torso; grid bends in both dimensions.
    def curved_panel(name,corners,mat,depth=.022,bulge=.03):
        # Four corner surface with gently convex center. Smooth support borders.
        a,b,c,d=[Vector(p) for p in corners];vs=[];N=9
        for i in range(N):
            v=i/(N-1)
            for j in range(N):
                u=j/(N-1);p=(1-v)*((1-u)*a+u*b)+v*((1-u)*d+u*c);p.y-=bulge*sin(pi*u)*sin(pi*v);vs.append(p)
        fs=[]
        for i in range(N-1):
            for j in range(N-1):q=i*N+j;fs.append((q,q+1,q+N+1,q+N))
        return mesh(name,vs,fs,mat,1,depth,.003)
    curved_panel('Contoured breastplate',[(-.29,-.145,1.72),(.20,-.164,1.68),(.18,-.17,1.32),(-.21,-.16,1.32)],'armor',.030,.056)
    curved_panel('Left contoured armor panel',[(-.29,-.177,1.72),(-.12,-.208,1.73),(-.105,-.225,1.44),(-.24,-.187,1.51)],'edge',.017,.012)
    line('Chest diagonal narrow silver seam',[(-.23,-.208,1.73),(-.14,-.239,1.67),(-.02,-.245,1.60),(.12,-.219,1.53),(.18,-.194,1.51)],.0075,'steel')
    for s in [-1,1]:
        # Cloth folds are raised convex 3D ridges, not flat triangles.
        clump('Torso soft diagonal wrinkle '+str(s),[(s*.23,-.142,1.30),(s*.15,-.20,1.36),(s*.14,-.20,1.43),(s*.19,-.16,1.49)],.020,.008,'cloth2')
        curved_panel('Curved split high collar '+str(s),[(s*.065,-.09,1.87),(s*.135,-.075,2.035),(s*.34,.025,2.075),(s*.28,.10,1.82)],'armor',.028,.022)
        line('High collar bound rim '+str(s),[(s*.07,-.10,1.89),(s*.14,-.085,2.04),(s*.25,-.035,2.06),(s*.34,.018,2.078)],.0075,'edge')
        curved_panel('Curved split coat skirt '+str(s),[(s*.028,-.165,1.20),(s*.25,-.135,1.20),(s*.34,-.125,.95),(s*.115,-.228,.87)],'armor',.025,.025)
        line('Coat skirt bound curved rim '+str(s),[(s*.032,-.182,1.18),(s*.064,-.231,1.04),(s*.116,-.243,.876),(s*.24,-.202,.913),(s*.335,-.142,.96)],.009,'edge')
    rings('Soft leather waist belt',[(1.145,0,.014,.265,.172),(1.16,0,.014,.271,.179),(1.245,0,.014,.268,.175),(1.26,0,.014,.261,.168)],'belt',40,1)
    plate('Small silver belt buckle',[(.075,-.189,1.205),(.13,-.192,1.273),(.182,-.188,1.211),(.13,-.197,1.143)],'steel',.020,.009)
    plate('Buckle recessed leather',[(.102,-.203,1.207),(.13,-.206,1.245),(.156,-.202,1.211),(.13,-.209,1.171)],'belt',.005,.003)
    # Continuous arms with gentle bent elbows and soft cloth crease rings.
    for s in [-1,1]:
        lab='R' if s<0 else 'L';zoff=0 if s<0 else -.035
        armrows=[(1.045+zoff,s*.63,-.07,.071,.070),(1.13+zoff,s*.605,-.05,.079,.08),(1.29+zoff,s*.54,-.015,.098,.097),(1.34+zoff,s*.52,-.005,.109,.103),(1.39+zoff,s*.50,.01,.103,.101),(1.46+zoff,s*.47,.025,.116,.109),(1.54+zoff,s*.44,.035,.119,.113),(1.66+zoff,s*.40,.04,.126,.118),(1.75+zoff,s*.35,.045,.12,.12),(1.80+zoff,s*.32,.045,.09,.09)]
        rings('Continuous softly folded sleeve '+lab,armrows,'cloth',28,2)
        for k,z in enumerate([1.39,1.47,1.57]):
            x=s*(.50-(z-1.39)*.53)
            line('Rounded sleeve wrinkle %s %d'%(lab,k),[(x-s*.07,-.078,z+.018+zoff),(x,-.102,z+zoff),(x+s*.065,-.065,z-.026+zoff)],.006,'cloth2')
        # Open curved forearm shell covering front and sides, with a pointed proximal end.
        vs=[];A=17;B=9
        for i in range(B):
            t=i/(B-1);z=(1.07+zoff)*(1-t)+(1.42+zoff)*t;x=s*(.63*(1-t)+.515*t);cy=-.07*(1-t)-.01*t
            for j in range(A):
                a=pi*.12+(pi*.76)*j/(A-1);rx=.088+.018*t;ry=.094+.015*t
                zz=z+(.055*sin(a)**3*t**5);vs.append((x+rx*cos(a),cy-ry*sin(a),zz))
        fs=[]
        for i in range(B-1):
            for j in range(A-1):q=i*A+j;fs.append((q,q+1,q+A+1,q+A))
        mesh('Curved full satin silver vambrace '+lab,vs,fs,'steel',1,.022,.005)
        line('Vambrace subtle central ridge '+lab,[(s*.63,-.174,1.08+zoff),(s*.59,-.166,1.20+zoff),(s*.54,-.14,1.34+zoff),(s*.515,-.13,1.46+zoff)],.008,'bright')
        rings('Vambrace lower cuff '+lab,[(1.065+zoff,s*.63,-.07,.088,.088),(1.083+zoff,s*.627,-.069,.091,.09),(1.102+zoff,s*.62,-.066,.087,.088)],'edge',28,1)
        oval('Gloved hand palm '+lab,(s*.655,-.103,.998+zoff),(.079,.067,.088),'cloth',24,16)
        for j in range(4):
            x=s*(.599+j*.030);z=.962+zoff-(.011 if j==3 else 0)
            oval('Curled finger %s %d'%(lab,j),(x,-.155,z),(.018,.025,.039),'skin',16,12)
            line('Finger joint crease %s %d'%(lab,j),[(x-.010,-.178,z+.003),(x+.010,-.178,z+.003)],.0016,'ear')
        oval('Rounded thumb '+lab,(s*.71,-.15,1.015+zoff),(.028,.028,.044),'skin',20,14)
    # Trousers shaped by smooth support rings from pelvis to boot interior.
    for s in [-1,1]:
        lab='R' if s<0 else 'L';x=s*.30
        rings('Continuous trousers to ankle '+lab,[(.20,x,.018,.088,.087),(.34,x,.015,.103,.106),(.44,s*.306,.008,.112,.112),(.53,s*.303,-.006,.119,.12),(.60,s*.29,-.015,.134,.137),(.68,s*.273,-.012,.146,.146),(.78,s*.245,-.005,.157,.151),(.94,s*.20,.012,.16,.16),(1.10,s*.18,.015,.15,.15)],'cloth',32,2)
        for i,(z,xx) in enumerate([(.75,.25),(.83,.23),(.48,.305)]):
            line('Trouser small curved fold %s %d'%(lab,i),[(s*(xx-.07),-.10,z+.025),(s*xx,-.15,z),(s*(xx+.07),-.11,z-.02)],.006,'cloth2')
        # Rounded diamond knee armor with a central curved cross section.
        curved_panel('Curved knee guard '+lab,[(s*.29,-.16,.72),(s*.415,-.12,.63),(s*.30,-.177,.50),(s*.18,-.14,.60)],'armor',.027,.035)
        line('Knee guard upper binding '+lab,[(s*.18,-.15,.60),(s*.24,-.186,.66),(s*.29,-.176,.72),(s*.35,-.16,.677),(s*.415,-.131,.63)],.007,'edge')
        # One continuously rounded foot+shaft silhouette; support rings keep sole planar.
        bootrows=[(0,x,-.075,.148,.23),(.012,x,-.075,.151,.234),(.04,x,-.075,.153,.235),(.07,x,-.075,.153,.232),(.11,x,-.073,.15,.223),(.16,x,-.057,.142,.20),(.21,x,-.020,.126,.158),(.27,x,.012,.117,.129),(.35,x,.018,.122,.126),(.425,x,.018,.128,.128),(.44,x,.018,.129,.129)]
        rings('Continuous shaped armored boot '+lab,bootrows,'armor',36,1)
        rings('Thick grounded boot sole '+lab,[(0,x,-.075,.155,.239),(.005,x,-.075,.160,.244),(.050,x,-.075,.163,.247),(.068,x,-.075,.158,.241)],'ink',36,1)
        # Separate rounded toe/instep armor follows the entire curved front of the foot.
        tv=[];TN=21;TM=12
        for i in range(TM):
            v=i/(TM-1);z=.080+.139*v
            if z<.11:rx=.153;ry=.230;cy=-.075
            elif z<.16:
                t=(z-.11)/.05;rx=.150*(1-t)+.142*t;ry=.223*(1-t)+.20*t;cy=-.073*(1-t)-.057*t
            else:
                t=(z-.16)/.06;rx=.142*(1-t)+.124*t;ry=.20*(1-t)+.154*t;cy=-.057*(1-t)-.016*t
            for j in range(TN):
                u=-.92+1.84*j/(TN-1);tv.append((x+rx*u,cy-ry*math.sqrt(1-u*u)-.011,z+.006))
        tf=[]
        for i in range(TM-1):
            for j in range(TN-1):q=i*TN+j;tf.append((q,q+1,q+TN+1,q+TN))
        mesh('Rounded raised toe and instep armor '+lab,tv,tf,'edge',1,.016)
        # Instep strap bends around the actual foot rather than floating as a flat panel.
        vs=[];N=17
        for i in range(3):
            t=i/2
            for j in range(N):
                a=pi*j/(N-1);vs.append((x+.14*cos(a),-.036-.178*sin(a)-.018*t,.235-.074*sin(a)+.033*t))
        fs=[]
        for i in range(2):
            for j in range(N-1):q=i*N+j;fs.append((q,q+1,q+N+1,q+N))
        mesh('Curved silver boot instep strap '+lab,vs,fs,'steel',1,.018)
        line('Soft boot collar rim '+lab,[(x+.130*cos(j*2*pi/40),.018+.130*sin(j*2*pi/40),.435) for j in range(41)],.007,'edge')
    # Many-column smooth drape. Fold amplitude, depth and hanging hem are actual geometry.
    vs=[];U=41;V=25
    for i in range(V):
        v=i/(V-1)
        for j in range(U):
            u=-1+2*j/(U-1);width=.29+.53*sin(v*pi/2);x=u*width-.11*v*v
            y=.16+.19*v+.075*sin(3*pi*u+.65*v)*sin(v*pi*.80)+.045*(1-u*u)
            z=1.875-.90*v-.055*(1-u*u)*sin(pi*v)+.05*cos(u*3*pi)*v**6
            vs.append((x,y,z))
    fs=[]
    for i in range(V-1):
        for j in range(U-1):q=i*U+j;fs.append((q,q+1,q+U+1,q+U))
    cape=mesh('Continuous pleated hanging crimson cape',vs,fs,'cape',2,.018)
    # Curved radial shoulder mantle connects the upper drape around the neck.
    vs=[];A=41;B=9
    for i in range(B):
        t=i/(B-1);r=.13+.35*t
        for j in range(A):
            a=-.23*pi+1.46*pi*j/(A-1);z=1.90-.22*t+.023*cos(a*4)*sin(pi*t)
            vs.append((r*cos(a),.025+r*.73*sin(a),z))
    fs=[]
    for i in range(B-1):
        for j in range(A-1):q=i*A+j;fs.append((q,q+1,q+A+1,q+A))
    mesh('Soft curved shoulder mantle',vs,fs,'cape',2,.018)
    oval('Cape clasp silver rim',(-.15,-.212,1.80),(.062,.020,.062),'steel',28,16)
    oval('Cape clasp inset',(-.15,-.234,1.80),(.043,.006,.043),'edge',24,14)
    # A true thin curved single-edged katana, approx22:1 long:wide.
    grip=Vector((-.655,-.15,1.005));direction=Vector((-.835,0,-.55)).normalized();across=Vector((-direction.z,0,direction.x))
    def blade_center(t):return grip+direction*t+across*(.125*(max(0,t)/1.565)**2)
    def sp(t,w,y=0):return blade_center(t)+across*w+Vector((0,y,0))
    def weapon_ring(name,t,r,mat,depth=.022):
        vs=[];n=32
        for d in [-depth/2,depth/2]:
            for j in range(n):a=j*2*pi/n;vs.append(sp(t+d,r*cos(a),r*sin(a)))
        fs=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]+[(j,(j+1)%n,(j+1)%n+n,j+n) for j in range(n)]
        return mesh(name,vs,fs,mat,bevel=.004)
    # Long hilt extends above hand, allowing two hands to grip it in future.
    vs=[];n=20
    for t in [-.25,.145]:
        for j in range(n):a=j*2*pi/n;vs.append(sp(t,.027*cos(a),.027*sin(a)))
    mesh('Katana long two-hand leather hilt',vs,[(j,(j+1)%n,(j+1)%n+n,j+n) for j in range(n)]+[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))],'belt',bevel=.006)
    for k in range(10):weapon_ring('Fine hilt wrap %02d'%k,-.23+k*.037,.0285,'cloth2',.009)
    weapon_ring('Small oval katana tsuba',.16,.071,'gold',.020);weapon_ring('Katana pommel',-.262,.032,'gold',.023)
    # Diamond cross-section forms spine, two broad faces and an actual thin edge.
    vs=[];steps=40
    for i in range(steps):
        t=.185+(1.565-.185)*i/(steps-1);u=i/(steps-1);w=.0305*(1-.12*u)
        if u>.92:w*=max(.012,(1-u)/.08)
        for ww,yy in [(-w,0),(-w*.20,-.010),(w,-.002),(w*.82,.004),(-w*.20,.010)]:vs.append(sp(t,ww,yy))
    fs=[]
    for i in range(steps-1):
        for j in range(5):q=i*5+j;fs.append((q,i*5+(j+1)%5,(i+1)*5+(j+1)%5,q+5))
    fs.extend([tuple(range(4,-1,-1)),tuple((steps-1)*5+j for j in range(5))])
    blade=mesh('Katana long slender curved blade',vs,fs,'steel')
    # Cutting bevel follows the blade curvature and narrows into the kissaki tip.
    vs=[]
    for i in range(steps):
        t=.185+(1.565-.185)*i/(steps-1);u=i/(steps-1);w=.0305*(1-.12*u)
        if u>.92:w*=max(.012,(1-u)/.08)
        vs.extend([sp(t,w*.30,-.009),sp(t,w,-.003)])
    mesh('Katana continuous narrow bright edge',vs,[(i*2,i*2+1,i*2+3,i*2+2) for i in range(steps-1)],'bright',solid=.0015)
    root=bpy.data.objects.new('CHARACTER - rounded anime swordsman',None);bpy.context.collection.objects.link(root)
    for ob in O:ob.parent=root
    return {'root':root,'objects':O,'materials':M,'cape':cape,'weapon':blade,'blade_length':1.38,'blade_max_width':.061,'blade_ratio':1.38/.061,'blade_tip_world':list(blade_center(1.565))}
