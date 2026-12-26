exec(open("D:/Project/game/art/3d/kit.py", encoding="utf8").read())
WHO = "ALL"
bark = mat("bark", (.155, .115, .085), 0, .9); leaf = mat("leaf", (.075, .165, .045), 0, .85); leaf2 = mat("leaf2", (.13, .21, .05), 0, .85); blade = mat("blade", (.13, .22, .07), 0, .85); stone = mat("stone", (.23, .235, .24), 0, .9); moss = mat("moss", (.10, .15, .06), 0, .95); snow = mat("snow", (.75, .84, .92), 0, .7)
rnd = random.Random(3)
def branchy(h, r, n, spread, m, seed, tips=None, up=.55):
    R = random.Random(seed); o = []; p = Vector((0, -.1, 0)); q = Vector((R.uniform(-.1, .1), h * .5, R.uniform(-.1, .1))); t = Vector((R.uniform(-.2, .2), h, R.uniform(-.2, .2)))
    o += [limb(tuple(p), tuple(q), r * 1.25, m, r * .8, 9), limb(tuple(q), tuple(t), r * .8, m, r * .35, 8)]
    for i in range(5): a = 2 * pi * i / 5 + R.random(); o.append(limb((0, .22, 0), (math.cos(a) * r * 3.2, -.05, math.sin(a) * r * 3.2), r * .55, m, r * .15, 6))
    for i in range(n):
        a = 2.4 * i + R.random(); y = h * (.45 + .5 * i / n); s = q.lerp(t, max(0, y / h * 2 - 1)); L = spread * R.uniform(.7, 1.1) * (1.15 - .5 * i / n)
        e = s + Vector((math.cos(a) * L, L * up, math.sin(a) * L)); k = s.lerp(e, .55) + Vector((0, -.08 * L, 0))
        o += [limb(tuple(s), tuple(k), r * .38, m, r * .25, 6), limb(tuple(k), tuple(e), r * .25, m, r * .08, 6)]
        if tips is not None: tips.append(e)
    if tips is not None: tips.append(t)
    return o
def puff(blobs, n, s, seed=1):
    """leaf cards round the blobs (centre, radius), turned every way"""
    R = random.Random(seed); o = []
    for c, r in blobs:
        for i in range(n):
            z = 1 - 2 * (i + .5) / n; a = i * 2.4 + R.random(); k = math.sqrt(1 - z * z); d = Vector((math.cos(a) * k, z * .75, math.sin(a) * k))
            nn = (d + Vector((R.uniform(-.7, .7), R.uniform(-.4, .9), R.uniform(-.7, .7)))).normalized(); t = nn.cross(Vector((R.uniform(-1, 1), R.uniform(-1, 1), R.uniform(-1, 1)))).normalized(); q = s * R.uniform(.75, 1.2)
            o.append((Vector(c) + d * r * R.uniform(.55, 1.0), t * q, nn.cross(t) * q))
    return o
def tree0():
    tp = []; o = branchy(2.9, .17, 7, 1.0, bark, 1, tp)
    b = [((e.x, e.y + .12, e.z), .62 if i < len(tp) - 1 else .80) for i, e in enumerate(tp)]
    o += [cards(puff(b[::2], 15, .46, 1), leaf), cards(puff(b[1::2], 15, .46, 2), leaf2), cards(puff([((0, 2.7, 0), .95)], 26, .50, 3), leaf)]; join(o, "tree")
def pine(m1, m2, tip=None):
    o = [limb((0, -.1, 0), (0, 3.9, 0), .15, bark, .03, 8)]
    A, B = [], []; R = random.Random(11)
    for i in range(15):
        y = .62 + i * .235; r = 1.30 * (1 - i / 16.5) ** .85 + .10; n = max(4, 9 - i // 3)
        for k in range(n):
            a = 2 * pi * k / n + i * 1.1 + R.uniform(-.2, .2); L = r * R.uniform(.85, 1.12); dr = .42 - i * .035 + R.uniform(-.08, .08); d = Vector((math.cos(a), -dr, math.sin(a))).normalized(); s = Vector((-math.sin(a), R.uniform(-.25, .25), math.cos(a))).normalized()
            (B if tip and k % 3 else A).append((Vector((0, y + .10, 0)) + d * L * .5, s * L * .44, d * L * .5))
    A += [(Vector((0, 4.0, 0)), Vector((math.cos(q), 0, math.sin(q))) * .16, Vector((0, .42, 0))) for q in (0, 1.05, 2.1)]
    o.append(cards(A, m1)); o += [cards(B, tip, "caps")] if tip else []; join(o, "tree"); return
    for i in range(7):
        y = .75 + i * .50; r = 1.12 * (1 - i / 7.6); bm = bmesh.new(); n = 14; a = bm.verts.new(G((0, y + .78, 0))); vs = []
        for k in range(n): an = 2 * pi * k / n + i * .5; rr = r * (1.0 if k % 2 else .70) * rnd.uniform(.92, 1.08); vs.append(bm.verts.new(G((math.cos(an) * rr, y - (.16 if k % 2 else .0) + rnd.uniform(-.04, .04), math.sin(an) * rr))))
        c = bm.verts.new(G((0, y + .16, 0)))
        for k in range(n): bm.faces.new((a, vs[k], vs[(k + 1) % n])); bm.faces.new((c, vs[(k + 1) % n], vs[k]))
        o.append(obj(bm, "cone", m2 if i % 2 else m1, smooth=False))
        if tip:
            bm = bmesh.new(); a = bm.verts.new(G((0, y + .84, 0))); vs = [bm.verts.new(G((math.cos(2 * pi * k / n + i * .5) * r * (.72 if k % 2 else .40), y + (.17 if k % 2 else .42), math.sin(2 * pi * k / n + i * .5) * r * (.72 if k % 2 else .40)))) for k in range(n)]
            for k in range(n): bm.faces.new((a, vs[k], vs[(k + 1) % n]))
            o.append(obj(bm, "cap", tip, smooth=False))
    join(o, "tree")
def tree1(): pine(mat("pine_ice", (.055, .10, .095)), None, mat("pine_snow", (.42, .47, .51)))
def pine0(): pine(mat("pine", (.045, .095, .045)), None)
def tree2():
    ch = mat("char", (.045, .035, .035), 0, .95); em = mat("ember", (1, .28, .04), 2.5); o = branchy(3.1, .20, 9, 1.05, ch, 5, None, .75)
    for i in range(10): a = i * 2.4; y = .25 + i * .2; r = .245 - y * .035; o.append(limb((math.cos(a) * r * .93, y, math.sin(a) * r * .93), (math.cos(a + .3) * r * .9, y + .24, math.sin(a + .3) * r * .9), .018, em, .008, 5))
    join(o, "tree")
def tree3():
    st = mat("stem", (.72, .62, .66), 0, .7); cap = mat("cap", (.42, .13, .52), .05, .6); gl = mat("gill", (.80, .45, .75), .5); sp = mat("spot", (.55, 1, .80), 1.8); o = []
    for x, z, h, r in ((0, 0, 2.9, 1.15), (.75, .45, 1.5, .55), (-.55, .65, 1.0, .42)):
        o += [limb((x, -.1, z), (x * .9, h, z * .9), .19 * r + .05, st, .11 * r + .03, 10), ring((x * .92, h * .72, z * .92), .15 * r + .05, .035, st, seg=14)]
        bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=r)
        for v in bm.verts:
            if v.co.z < 0: v.co.z *= .12; v.co.x *= .97; v.co.y *= .97
            else: v.co.z *= .62
            v.co += Vector((x * .9, -z * .9, h))
        o.append(obj(bm, "cap", cap)); o.append(cone((x * .9, h - .13 * r, z * .9), (x * .9, h - .5 * r, z * .9), r * .86, gl, 20))
        for i in range(9): a = i * 2.4; k = r * math.sqrt((i + .5) / 10) * .92; y = h + .62 * math.sqrt(max(0, r * r - k * k)); o.append(ball((x * .9 + math.cos(a) * k, y, z * .9 + math.sin(a) * k), r * .10, sp, (1, .5, 1), 10))
    join(o, "tree")
def shard(a, b, r, m): return [cyl(a, tuple(Vector(a).lerp(Vector(b), .72)), r * .8, m, r, 6, 0), cone(tuple(Vector(a).lerp(Vector(b), .72)), b, r, m, 6)]
def tree4():
    gs = mat("glass", (.16, .24, .48), .12, .1, .2); ar = mat("arc", (.45, .75, 1), 3); o = shard((0, -.2, 0), (.15, 3.4, .05), .26, gs)
    for i in range(9): a = i * 2.4; y = .2 + i * .24; L = 1.25 - i * .07; o += shard((0, y, 0), (math.cos(a) * L, y + L * .95, math.sin(a) * L), .13 - i * .006, gs)
    for i in range(6): a = i * 2.4 + .6; o.append(limb((math.cos(a) * .24, .3 + i * .33, math.sin(a) * .24), (math.cos(a + .8) * .22, .55 + i * .33, math.sin(a + .8) * .22), .016, ar, seg=5))
    join(o, "tree")
def tree5():
    co = mat("coral", (.78, .25, .28), 0, .7); co2 = mat("coral_tip", (1, .62, .50), .6); o = []; R = random.Random(9)
    def grow(p, d, L, r, k):
        e = p + d * L; o.append(limb(tuple(p), tuple(e), r, co, r * .75, 8))
        if k == 0: o.append(ball(tuple(e), r * 1.15, co2, seg=8)); return
        for i in range(2 if k < 3 else 3): grow(e, (d + Vector((R.uniform(-.8, .8), R.uniform(.0, .5), R.uniform(-.8, .8)))).normalized(), L * .74, r * .72, k - 1)
    grow(Vector((0, -.1, 0)), Vector((0, 1, 0)), 1.0, .20, 4); join(o, "tree")
def tree6():
    fl = mat("tendon", (.50, .09, .12), .02, .5); tip = mat("pustule", (1, .55, .40), .9); o = []; R = random.Random(4)
    for i in range(5):
        a = i * 1.26; p = Vector((math.cos(a) * .25, -.1, math.sin(a) * .25)); r = .17
        for k in range(7): q = p + Vector((math.cos(a + k * .7) * .24, .50, math.sin(a + k * .7) * .24)); o.append(limb(tuple(p), tuple(q), r, fl, r * .84, 8)); p = q; r *= .84
        o += [ball(tuple(p), .13, tip, seg=10)] + [cone(tuple(p), tuple(p + Vector((math.cos(j * 2.1) * .3, .25, math.sin(j * 2.1) * .3))), .04, fl, 5) for j in range(3)]
    join(o, "tree")
def bush():
    b = [((0, .30, 0), .34), ((.28, .22, .12), .24), ((-.24, .24, .2), .26), ((.05, .24, -.3), .24)]
    o = [limb((0, -.05, 0), (math.cos(a) * .3, .42, math.sin(a) * .3), .022, bark, .008, 5) for a in (0, 1.3, 2.6, 3.9, 5.1)] + [cards(puff(b[:2], 13, .25, 4), leaf), cards(puff(b[2:], 13, .25, 5), leaf2)]; join(o, "bush")
def boulder(): join([rock((0, .42, 0), (.62, .56, .55), stone, 3, .45, 3), rock((.45, .14, .32), (.24, .2, .22), stone, 5, .4, 2), rock((-.06, .86, 0), (.36, .10, .32), moss, 8, .3, 2)], "boulder")
def cliff(seed, h):
    def f():
        bm = bmesh.new(); n = 11; R = random.Random(seed); rows = []
        for j, (y, k) in enumerate(((-.3, 1.04), (h * .22, .98), (h * .30, .86), (h * .56, .90), (h * .63, .76), (h * .90, .80), (h, .62))):
            rows.append([bm.verts.new(G((math.cos(2 * pi * i / n) * .86 * k * (1 + .24 * noise.noise(Vector((i * 1.7, seed * 5.1, j * .6)))), y + R.uniform(-.05, .05) * h, math.sin(2 * pi * i / n) * .86 * k * (1 + .24 * noise.noise(Vector((i * 1.7, seed * 5.1 + 9, j * .6))))))) for i in range(n)])
        for j in range(len(rows) - 1):
            for i in range(n): bm.faces.new((rows[j][i], rows[j][(i + 1) % n], rows[j + 1][(i + 1) % n], rows[j + 1][i]))
        bm.faces.new(rows[-1]); bmesh.ops.triangulate(bm, faces=bm.faces[:]); o = [obj(bm, "c", stone, smooth=False), rock((0, h * .985, 0), (.56, .10, .56), moss, seed, .3, 2)]; join(o, "cliff")
    return f
def crystal():
    c = mat("crystal", (.12, .75, .85), 1.0, .1); o = [rock((0, .05, 0), (.5, .18, .5), stone, 4, .4, 2)]
    for i, (a, t, L, r) in enumerate(((0, .08, 1.5, .17), (1.2, .5, 1.05, .12), (2.9, .45, .95, .12), (4.3, .55, .8, .10), (5.4, .4, 1.1, .11))): o += shard((math.cos(a) * .1, 0, math.sin(a) * .1), (math.cos(a) * L * math.sin(t), L * math.cos(t), math.sin(a) * L * math.sin(t)), r, c)
    join(o, "crystal")
def grass():
    bm = bmesh.new(); R = random.Random(2)
    for i in range(26):
        a, d = R.random() * 6.3, R.random() * .30; p = Vector((math.cos(a) * d, 0, math.sin(a) * d)); h = R.uniform(.22, .46); s = Vector((math.cos(a + 1.5), 0, math.sin(a + 1.5))) * .012; l = Vector((math.cos(a), 0, math.sin(a))) * h * .4
        v = [bm.verts.new(G(q)) for q in (p - s, p + s, p + l * .35 + s * .8 + Vector((0, h * .6, 0)), p + l * .35 - s * .8 + Vector((0, h * .6, 0)), p + l + Vector((0, h, 0)))]; bm.faces.new(v[:4]); bm.faces.new((v[3], v[2], v[4]))
    join([obj(bm, "g", blade)], "grass", raw=True)
pan = mat("panel", (.24, .25, .235), 0, .6, .2); pan2 = mat("panel_d", (.085, .09, .095), 0, .7, .2); trim = mat("trim", (.42, .27, .05), 0, .6); lamp = mat("lamp", (1, .88, .62), 3); steel = mat("wsteel", (.40, .43, .46), 0, .4, .6)
def wall(kind):
    def f():
        o = [box((0, 1.35, .46), (1.0, 2.7, .08), pan2, bev=0)]      # face of a one-tile block looks at +Z
        if kind == "crack":
            for i in range(9): o.append(rock((R2.uniform(-.38, .38), R2.uniform(.2, 2.3), .50), (R2.uniform(.12, .26), R2.uniform(.12, .3), .06), pan, i, .5, 1))
            for i in range(6): o.append(rock((R2.uniform(-.45, .45), .06, R2.uniform(.55, .8)), (.10, .07, .09), pan, i + 20, .5, 1))
        else:
            for x in (-.25, .25): o += [box((x, 1.62, .505), (.47, 1.28, .045), pan, bev=.022), box((x, .56, .505), (.47, .62, .045), pan, bev=.022)] + [cyl((x + dx, y, .52), (x + dx, y, .538), .013, steel, seg=8, bev=0) for dx in (-.19, .19) for y in (1.05, 2.19, .31, .81)]
            o.append(box((0, .945, .515), (1.0, .075, .05), trim, bev=.008))
        o += [box((0, .10, .53), (1.0, .20, .12), pan2, bev=.02), cyl((-.5, 2.46, .55), (.5, 2.46, .55), .055, steel, seg=12, bev=0), cyl((-.5, 2.33, .54), (.5, 2.33, .54), .030, trim, seg=10, bev=0), box((.0, 2.42, .52), (.06, .28, .12), pan2, bev=.01)]
        if kind == "lamp": o += [box((0, 1.72, .545), (.50, .20, .07), pan2, bev=.02), box((0, 1.72, .585), (.42, .13, .03), lamp, bev=.012)] + [box((x, 1.72, .605), (.015, .18, .02), steel, bev=.003) for x in (-.13, 0, .13)]
        join(o, "wall")
    return f
R2 = random.Random(6)
conc = mat("concrete", (.33, .325, .30), 0, .9); concd = mat("concrete_d", (.16, .16, .15), 0, .9); win = mat("window", (1, .78, .42), 1.6)
def house(kind):
    def f():
        o = [box((0, 1.5, .46), (1.0, 3.0, .08), conc, bev=0), box((0, .16, .52), (1.0, .32, .10), concd, bev=.02), box((0, 2.90, .54), (1.0, .20, .16), concd, bev=.02), box((-.47, 1.55, .52), (.06, 2.5, .05), concd, bev=.012)]
        if kind: o += [box((.03, 1.62, .515), (.74, .84, .06), concd, bev=.015), box((.03, 1.62, .54), (.60, .70, .03), win, bev=.008), box((.03, 1.62, .56), (.035, .72, .02), concd, bev=.004), box((.03, 1.62, .56), (.62, .035, .02), concd, bev=.004), box((.03, 1.17, .56), (.80, .05, .12), concd, bev=.012)]
        else: o += [rock((R2.uniform(-.3, .4), R2.uniform(.6, 2.4), .495), (.10, .07, .02), concd, i, .4, 1) for i in range(3)]
        join(o, "wall")
    return f
def ruin():
    o = []; R = random.Random(8)
    for j in range(7):
        for i in range(2 if j % 2 else 3):
            w = .5 if j % 2 else .34
            if j == 6 and i == 1: continue
            o.append(box((-.5 + w * (i + .5), .13 + j * .27, R.uniform(-.03, .03)), (w - .02, .255, .82), stone if R.random() > .25 else moss, (0, R.uniform(-.04, .04), 0), .035))
    join(o, "wall")
def lift():
    o = [box((0, .05, 0), (1.9, .10, 1.9), pan2, bev=.02)] + [box((x, .108, 0), (.04, .015, 1.7), steel, bev=.004) for x in (-.6, -.3, 0, .3, .6)]
    for x in (-.92, .92):
        for z in (-.92, .92): o += [box((x, 1.35, z), (.12, 2.7, .12), trim, bev=.02), ball((x, 2.78, z), .07, lamp, seg=12)]
    for z in (-.92, .92): o.append(box((0, 2.62, z), (1.9, .14, .12), trim, bev=.02))
    for x in (-.92, .92): o += [box((x, 2.62, 0), (.12, .14, 1.9), trim, bev=.02), box((x, .95, -.0), (.05, .05, 1.8), steel, bev=.01), box((x, .55, 0), (.04, .04, 1.8), steel, bev=.01)]
    o += [box((0, .95, -.92), (1.8, .05, .05), steel, bev=.01), box((0, 2.72, 0), (.5, .16, .5), pan2, bev=.03), cyl((-.1, 2.78, 0), (-.1, 6, 0), .025, steel, seg=8, bev=0), cyl((.1, 2.78, 0), (.1, 6, 0), .025, steel, seg=8, bev=0), box((.80, 1.25, .80), (.16, .26, .10), pan, bev=.02), ball((.80, 1.30, .86), .03, lamp, seg=8)]
    join(o, "lift")
ALL = {"tree0": (tree0, 1.9, 8), "pine0": (pine0, 2, 8), "tree1": (tree1, 2, 8), "tree2": (tree2, 1.9, 8), "tree3": (tree3, 1.6, 7), "tree4": (tree4, 1.7, 7), "tree5": (tree5, 1.6, 7), "tree6": (tree6, 1.7, 7), "bush": (bush, .3, 2.4), "boulder": (boulder, .4, 2.8), "cliff0": (cliff(1, 3.0), 1.5, 6.5), "cliff1": (cliff(2, 3.6), 1.7, 7), "cliff2": (cliff(3, 2.5), 1.3, 6), "crystal": (crystal, .7, 3.6), "grass": (grass, .2, 1.3), "wall": (wall("wall"), 1.3, 5), "wall_lamp": (wall("lamp"), 1.3, 5), "wall_crack": (wall("crack"), 1.3, 5), "house": (house(0), 1.5, 5.5), "house_win": (house(1), 1.5, 5.5), "ruin": (ruin, .9, 4), "lift": (lift, 1.5, 7)}
for n, (f, y, d) in ALL.items():
    if WHO == "ALL" or n in WHO.split(): begin(n); view((0, y, 0), d, .75 if "wall" not in n and "house" not in n else -1.1, .25); f(); export(n, paint=True); bpy.context.window_manager.windows[0]; redraw(.3)
