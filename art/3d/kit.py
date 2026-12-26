# Small modelling kit for Starless Dawn. Coordinates are the game's: X forward, Y up, Z to the right.
import bpy, bmesh, math, random, time
from mathutils import Vector, Matrix, noise
from mathutils.bvhtree import BVHTree
ROOT = "D:/Project/game/"
pi = math.pi
def G(p): return Vector((p[0], -p[2], p[1]))

def redraw(pause=0.0):
    try: bpy.ops.wm.redraw_timer(type="DRAW_WIN_SWAP", iterations=1)
    except Exception: pass
    if pause: time.sleep(pause)

def view(center=(0, 1, 0), dist=5.0, yaw=0.7, pitch=0.35):
    from mathutils import Euler
    for w in bpy.context.window_manager.windows:
        for a in w.screen.areas:
            if a.type == "VIEW_3D":
                s = a.spaces.active; r = s.region_3d
                s.shading.type = "SOLID"; s.shading.color_type = "MATERIAL"; s.shading.light = "STUDIO"
                s.shading.show_cavity = True; s.shading.show_shadows = True
                s.overlay.show_extras = False; s.overlay.show_relationship_lines = False; s.overlay.show_object_origins = False
                s.overlay.show_outline_selected = False
                r.view_perspective = "PERSP"; r.view_location = G(center); r.view_distance = dist
                r.view_rotation = Euler((pi / 2 - pitch, 0, pi / 2 + yaw)).to_quaternion()

def begin(name):
    """A fresh collection for the model; the others are hidden, so the window shows only this one."""
    for o in list(bpy.data.objects):
        if not o.users_collection or o.name in ("Cube", "Light", "Camera"): bpy.data.objects.remove(o)
    c = bpy.data.collections.get(name)
    if c:
        for o in list(c.objects): bpy.data.objects.remove(o)
    else:
        c = bpy.data.collections.new(name); bpy.context.scene.collection.children.link(c)
    for k in bpy.context.scene.collection.children: k.hide_viewport = k != c
    global COL; COL = c
    return c

# which surface a material is: numbers of textures/NN_*.png
KIND = {"concrete": 1, "concrete_d": 1, "panel": 2, "panel_d": 2, "trim": 2, "steel": 3, "wsteel": 3, "stone": 4, "bark": 5, "char": 5, "leaf": 6, "leaf2": 6, "moss": 10, "snow": 12, "stem": 8, "cap": 8, "glass": 15, "coral": 4, "coral_tip": 4, "tendon": 8, "wood": 14, "brick": 4}
def cards(ps, m, name="cards"):
    """Leaf cards: (centre, axis right, axis up) in game coordinates; the only faces that have a UV."""
    bm = bmesh.new(); uv = bm.loops.layers.uv.new("UVMap")
    for c, r, u in ps:
        f = bm.faces.new([bm.verts.new(G(c + r * x + u * y)) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
        for l, q in zip(f.loops, ((.01, .01), (.99, .01), (.99, .99), (.01, .99))): l[uv].uv = q
    return obj(bm, name, m, smooth=False)

def mat(name, c=(.5, .5, .5), glow=0.0, rough=.8, metal=0.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.diffuse_color = (*c, 1); m.roughness = rough; m.metallic = metal
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*c, 1); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    b.inputs["Emission Color"].default_value = (*c, 1); b.inputs["Emission Strength"].default_value = glow
    return m

def obj(bm, name, m, smooth=True, parent=None, show=True):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    if smooth:
        for p in me.polygons: p.use_smooth = True
    me.materials.append(m)
    o = bpy.data.objects.new(name, me); COL.objects.link(o)
    if show: redraw(0.012)
    return o

def ball(p, r, m, sc=(1, 1, 1), seg=20, **k):
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=seg // 2, radius=r)
    for v in bm.verts: v.co = Vector((v.co.x * sc[0], v.co.y * sc[2], v.co.z * sc[1])) + G(p)
    return obj(bm, "ball", m, **k)

def rot(r): return Matrix.Rotation(-r[1] * -1, 4, "Z") @ Matrix.Rotation(-r[2], 4, "Y") @ Matrix.Rotation(r[0], 4, "X")

def box(p, s, m, r=(0, 0, 0), bev=.02, **k):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts: v.co = Vector((v.co.x * s[0], v.co.y * s[2], v.co.z * s[1]))
    if bev > 0: bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(bev, min(s) * .45), segments=2, affect="EDGES", profile=.5)
    bm.transform(Matrix.Translation(G(p)) @ rot(r))
    o = obj(bm, "box", m, smooth=False, **k)
    return o

def limb(a, b, r, m, r2=None, seg=14, cap=True, **k):
    """A rod between two points, round at the ends when cap is on."""
    a, b = G(a), G(b); r2 = r if r2 is None else r2; d = b - a; L = max(d.length, 1e-4)
    bm = bmesh.new(); prof = []
    if cap:
        for i in range(4): t = i / 4 * pi / 2; prof.append((-r * math.cos(t), r * math.sin(t)))
    prof += [(0, r), (L, r2)]
    if cap:
        for i in range(1, 5): t = i / 4 * pi / 2; prof.append((L + r2 * math.sin(t), r2 * math.cos(t)))
    rings = []
    for z, rr in prof:
        rr = max(rr, 1e-4)
        rings.append([bm.verts.new((rr * math.cos(2 * pi * i / seg), rr * math.sin(2 * pi * i / seg), z)) for i in range(seg)])
    for q in range(len(rings) - 1):
        for i in range(seg): bm.faces.new((rings[q][i], rings[q][(i + 1) % seg], rings[q + 1][(i + 1) % seg], rings[q + 1][i]))
    bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1])
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=2e-4)
    bm.transform(Matrix.Translation(a) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4())
    return obj(bm, "limb", m, **k)

def cyl(a, b, r, m, r2=None, seg=20, bev=.008, **k):
    a, b = G(a), G(b); d = b - a; bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=max(r if r2 is None else r2, 1e-4), depth=d.length)
    if bev > 0 and (r2 is None or r2 > bev * 2):
        e = [e for e in bm.edges if any(len(f.verts) > 4 for f in e.link_faces)]
        bmesh.ops.bevel(bm, geom=e, offset=bev, segments=1, affect="EDGES")
    bm.transform(Matrix.Translation((a + b) / 2) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4())
    return obj(bm, "cyl", m, **k)

def cone(a, b, r, m, seg=10, **k): return cyl(a, b, r, m, 0.0, seg, 0, **k)

def ring(p, r, w, m, n=(0, 1, 0), seg=28, **k):
    bm = bmesh.new(); vs = []
    for i in range(seg):
        a = 2 * pi * i / seg; c = Vector((math.cos(a), math.sin(a), 0))
        vs.append([bm.verts.new(c * (r + w * math.cos(2 * pi * j / 8)) + Vector((0, 0, w * math.sin(2 * pi * j / 8)))) for j in range(8)])
    for i in range(seg):
        for j in range(8): bm.faces.new((vs[i][j], vs[(i + 1) % seg][j], vs[(i + 1) % seg][(j + 1) % 8], vs[i][(j + 1) % 8]))
    bm.transform(Matrix.Translation(G(p)) @ G(n).to_track_quat("Z", "Y").to_matrix().to_4x4())
    return obj(bm, "ring", m, **k)

def rock(p, sc, m, seed=0, rough=.35, sub=2, flat=True, **k):
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
    off = Vector((seed * 7.3, seed * 3.1, seed * 5.7))
    for v in bm.verts:
        n = v.co.normalized(); d = 1 + rough * noise.noise(n * 1.3 + off) * 1.6 + rough * .5 * noise.noise(n * 3.1 + off)
        c = n * d; v.co = Vector((c.x * sc[0], c.y * sc[2], c.z * sc[1])) + G(p)
    return obj(bm, "rock", m, smooth=not flat, **k)

def flesh(parts, voxel=.035, tris=2600, bump=.02, freq=6.0):
    """Melts balls and rods into one skin. parts: (a, b or None, radius, material)."""
    tmp = []
    for a, b, r, m in parts: tmp.append(ball(a, r, m) if b is None else limb(a, b, r, m))
    o = join(tmp, "flesh", raw=True)
    for md, kw in (("REMESH", dict(mode="VOXEL", voxel_size=voxel, use_smooth_shade=True)), ("SMOOTH", dict(factor=.6, iterations=6))):
        q = o.modifiers.new(md, md)
        for n, v in kw.items(): setattr(q, n, v)
    apply(o)
    for v in o.data.vertices: v.co += v.normal * bump * noise.noise(v.co * freq)
    n = sum(len(p.vertices) - 2 for p in o.data.polygons)
    if n > tris:
        q = o.modifiers.new("d", "DECIMATE"); q.ratio = tris / n; apply(o)
    ms = []
    for _, _, _, m in parts:
        if m not in ms: ms.append(m)
    o.data.materials.clear()
    for m in ms: o.data.materials.append(m)
    seg = [(G(a), G(b) if b is not None else G(a), r, ms.index(m)) for a, b, r, m in parts]
    for p in o.data.polygons:
        best = (9e9, 0)
        for a, b, r, i in seg:
            d = b - a; t = 0 if d.length < 1e-6 else max(0, min(1, (p.center - a).dot(d) / d.length_squared))
            q = (p.center - (a + d * t)).length - r
            if q < best[0]: best = (q, i)
        p.material_index = best[1]; p.use_smooth = True
    redraw(.05)
    return o

def apply(o):
    dg = bpy.context.evaluated_depsgraph_get(); dg.update()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); old = o.data
    o.modifiers.clear(); o.data = me
    if old.users == 0: bpy.data.meshes.remove(old)

def join(parts, name, origin=(0, 0, 0), parent=None, raw=False):
    bm = bmesh.new(); ms = []
    for o in parts:
        n0 = len(bm.faces); bm.from_mesh(o.data); bm.faces.ensure_lookup_table()
        loc = []
        for m in o.data.materials:
            if m not in ms: ms.append(m)
            loc.append(ms.index(m))
        for i in range(n0, len(bm.faces)): bm.faces[i].material_index = loc[bm.faces[i].material_index]
    old = bpy.data.objects.get(name)
    for o in parts:
        me = o.data; bpy.data.objects.remove(o)
        if me.users == 0: bpy.data.meshes.remove(me)
    if old and not raw:
        try: bpy.data.objects.remove(old)
        except ReferenceError: pass
    g = G(origin); bmesh.ops.translate(bm, verts=bm.verts[:], vec=-g)
    if not raw: bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for m in ms: me.materials.append(m)
    o = bpy.data.objects.new(name, me); COL.objects.link(o); o.location = g
    if parent: o.parent = parent; o.matrix_parent_inverse = Matrix.Translation(-parent.matrix_world.translation) if parent.parent is None else parent.matrix_world.inverted()
    bpy.context.view_layer.update()
    return o

def shade(objs, rays=14, far=.9, low=.42, paint=False):
    """Bakes soft contact shadows into vertex colours; with paint also the material colour, and the glow into alpha."""
    dirs = []
    for i in range(rays * 2):
        z = 1 - (i + .5) / rays; a = i * 2.39996; r = math.sqrt(max(0, 1 - z * z)); dirs.append(Vector((r * math.cos(a), r * math.sin(a), z)))
    vs, fs = [], []
    for o in objs:
        n = len(vs); vs += [o.matrix_world @ v.co for v in o.data.vertices]; fs += [[i + n for i in p.vertices] for p in o.data.polygons]
    t = BVHTree.FromPolygons(vs, fs)
    for o in objs:
        me = o.data; at = me.color_attributes.get("Col") or me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
        val = []
        for v in me.vertices:
            p = o.matrix_world @ v.co; n = v.normal; hit = tot = 0
            for d in dirs:
                k = d.dot(n)
                if k > .15:
                    tot += k; h = t.ray_cast(p + n * .012, d, far)
                    if h[0]: hit += k * (1 - h[3] / far * .6)
            val.append(low + (1 - low) * (1 - hit / max(tot, 1e-4)))
        look = []
        for m in me.materials:
            b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"); g = b.inputs["Emission Strength"].default_value
            look.append((*m.diffuse_color[:3], .5 + min(1, g / 4) / 2 if g > .3 else KIND.get(m.name, 0) / 32) if paint else (1, 1, 1, 1))
        for f in me.polygons:
            k = look[f.material_index]
            for i in f.loop_indices: c = max(val[me.loops[i].vertex_index], .8 if paint and k[3] > .5 else 0); at.data[i].color = (c * k[0], c * k[1], c * k[2], k[3])
        me.color_attributes.active_color = at; me.color_attributes.render_color_index = me.color_attributes.active_color_index

def export(name, ao=True, paint=False):
    """paint: one material for the whole model, colours live in the vertices. Cheap to draw by the hundred."""
    objs = [o for o in COL.objects if o.type == "MESH"]
    if ao: shade(objs, paint=paint)
    keep = {o: o.data for o in objs}
    if paint:
        one = mat("paint", (1, 1, 1))
        for o in objs:
            o.data = o.data.copy(); o.data.materials.clear(); o.data.materials.append(one)
            for f in o.data.polygons: f.material_index = 0
    for o in bpy.data.objects: o.select_set(False)
    for o in COL.objects: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(filepath=ROOT + "models/" + name + ".glb", export_format="GLB", use_selection=True, export_yup=True, export_apply=True,
        export_animations=False, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True, export_texcoords=paint and any(o.data.uv_layers for o in objs))
    for o in COL.objects: o.select_set(False)
    if paint:
        for o, me in keep.items(): x = o.data; o.data = me; bpy.data.meshes.remove(x)
    n = sum(len(p.vertices) - 2 for o in objs for p in o.data.polygons)
    print(name, "tris", n, "parts", [o.name for o in objs])
    bpy.ops.wm.save_as_mainfile(filepath=ROOT + "art/3d/starless.blend", compress=True)
