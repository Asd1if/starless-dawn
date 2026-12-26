exec(open("D:/Project/game/art/3d/kit.py", encoding="utf8").read())
WHO = "ALL"
skin = mat("skin", (.55, .06, .09), 0, .75); deep = mat("deep", (.25, .02, .06), 0, .8); bone = mat("bone", (.85, .76, .60), 0, .5); mouth = mat("mouth", (.05, 0, .015), 0, .4)
eye = mat("eye", (1, .75, .2), 3, .3); pupil = mat("pupil", (.02, 0, .01), 0, .2); hot = mat("hot", (1, .45, .08), 3, .4); acid = mat("acid", (.45, 1, .15), 1.6, .3); mem = mat("membrane", (.60, .10, .22), .1, .6)
def eyes(p, r, s=1.0):
    o = []
    for z in (-1, 1):
        c = (p[0], p[1], p[2] * z); o += [ball((c[0] - r * .25, c[1], c[2]), r * 1.25, deep, seg=14), ball(c, r, eye, seg=14), ball((c[0] + r * .72, c[1], c[2] + r * .1 * z), r * .45, pupil, seg=10)]
    return o
def spikes(c, r, n, sz, m, seed, lo=.1, back=.55):
    rnd = random.Random(seed); o = []
    while len(o) < n:
        d = Vector((rnd.uniform(-1, back), rnd.uniform(lo, 1), rnd.uniform(-1, 1))).normalized(); L = sz * rnd.uniform(.7, 1.4)
        if d.y < lo: continue
        a = Vector(c) + d * r * .82; t = d + Vector((-.45, .1, 0)); o.append(cone(a, a + t.normalized() * L, sz * .24, m, 8))
    return o
def swarm():
    b = [flesh([((-.12, .31, 0), None, .235, skin), ((-.36, .33, 0), None, .20, skin), ((-.55, .37, 0), None, .11, skin), ((.12, .30, 0), None, .19, skin), ((.30, .30, 0), None, .165, deep), ((.42, .25, 0), None, .09, deep)], .022, 2200, .02, 9)]
    b += eyes((.40, .38, .085), .048) + eyes((.33, .43, .13), .026) + spikes((-.2, .33, 0), .25, 13, .15, bone, 1, .35)
    for z in (-1, 1): b += [cone((.44, .21, .06 * z), (.62, .13, .02 * z), .032, bone), cone((.42, .19, .11 * z), (.60, .16, .11 * z), .026, bone)]
    r = [join(b, "body")]
    for i in range(6):
        z = -1 if i % 2 else 1; p = (-.22 + (i // 2) * .20, .26, .16 * z); f = (i // 2 - 1) * .09
        k = (p[0] + f, .44, .37 * z); e = (p[0] + f * 1.8, .0, .56 * z)
        join([limb(p, k, .045, deep, .032, 10), limb(k, e, .034, skin, .009, 10), cone(k, (k[0] - .03, k[1] + .10, k[2] + .02 * z), .022, bone, 6)], "leg_%d" % i, p)
def tank():
    b = [flesh([((0, .98, .2), (0, .98, -.2), .56, skin), ((-.15, 1.38, .25), (-.15, 1.38, -.25), .44, deep), ((-.35, 1.0, 0), None, .5, deep), ((.42, 1.22, 0), None, .33, skin), ((.58, 1.02, .1), (.58, 1.02, -.1), .20, skin), ((0, 1.35, .62), None, .28, skin), ((0, 1.35, -.62), None, .28, skin), ((.1, .62, 0), None, .42, skin)], .04, 3600, .05, 4)]
    b += [ball((.70, 1.05, 0), .17, mouth, (.7, .65, 1.35))] + eyes((.68, 1.33, .16), .062)
    b += [limb((.66, 1.42, .06), (.62, 1.44, .30), .05, deep), limb((.66, 1.42, -.06), (.62, 1.44, -.30), .05, deep)]
    for i in range(6):
        z = -.20 + i * .08; b += [cone((.78, 1.14, z), (.82, 1.02, z), .030, bone, 7)]
    for z in (-1, 1): b += [cone((.76, .93, .17 * z), (.90, 1.20, .20 * z), .045, bone), cone((.76, .94, .08 * z), (.82, 1.06, .08 * z), .03, bone, 7)]
    b += spikes((-.18, 1.30, 0), .56, 17, .34, bone, 4, .25, .2)
    join(b, "body")
    for i, z in enumerate((-1, 1)):
        s = (.1, 1.35, .78 * z); e = (.26, .82, .98 * z); h = (.52, .34, .86 * z)
        a = [flesh([(s, None, .27, deep), (s, e, .19, skin), (e, h, .23, skin), (h, None, .24, skin)], .04, 1300, .035, 5)]
        for k in range(3): a.append(cone((h[0] + .14, h[1] - .08, h[2] + (k - 1) * .13), (h[0] + .36, h[1] - .20, h[2] + (k - 1) * .15), .055, bone, 8))
        a += [cone((e[0] - .1, e[1] + .05, e[2] + .1 * z), (e[0] - .34, e[1] + .18, e[2] + .2 * z), .07, bone)]
        join(a, "arm_%d" % i, s)
        p = (-.05, .55, .36 * z); l = [flesh([(p, (.04, .18, .38 * z), .22, deep), ((.04, .14, .38 * z), (.16, .10, .38 * z), .14, deep)], .035, 700, .02, 6)]
        for k in range(3): l.append(cone((.26, .07, (.38 + (k - 1) * .09) * z), (.40, .02, (.38 + (k - 1) * .11) * z), .045, bone, 7))
        join(l, "leg_%d" % i, p)
def spitter():
    b = [flesh([((0, .60, 0), None, .27, skin), ((-.10, .84, 0), None, .20, skin), ((-.02, 1.02, 0), None, .12, skin), ((.08, 1.16, .05), (.08, 1.16, -.05), .19, skin), ((.28, 1.12, 0), None, .13, deep), ((-.25, .45, 0), (-.55, .30, 0), .09, skin)], .025, 2300, .025, 8)]
    b += [ball((.20, .66, 0), .22, acid, (.8, 1.1, 1.05)), cyl((.33, 1.11, 0), (.50, 1.09, 0), .075, deep, .115), cyl((.485, 1.092, 0), (.505, 1.09, 0), .09, acid, .09)] + eyes((.24, 1.28, .13), .058)
    for z in (-1, 1):
        for i in range(3): b.append(limb((.05, .82 - i * .12, .20 * z), (.36, .80 - i * .12, .10 * z), .022, deep, .012, 8))
        b += [limb((-.02, .86, .22 * z), (.10, .60, .34 * z), .05, skin, .035), limb((.10, .60, .34 * z), (.36, .62, .24 * z), .036, deep, .025)]
        for k in range(2): b.append(cone((.35, .62, (.22 + k * .05) * z), (.48, .55, (.20 + k * .06) * z), .02, bone, 6))
        b += [cone((-.02, 1.28, .15 * z), (-.26, 1.44, .26 * z), .05, bone)]
    b += [ball((-.30, .82 + i * .0, 0), .001, acid, seg=6) for i in range(1)] + [ball((-.24 + .02 * i, .96 - i * .15, .05 * (-1) ** i), .055, acid, seg=12) for i in range(3)]
    join(b, "body")
    for i, z in enumerate((-1, 1)):
        p = (0, .46, .17 * z); k = (.12, .28, .21 * z); a = (-.08, .10, .22 * z)
        l = [limb(p, k, .105, skin, .07), limb(k, a, .068, deep, .045), limb(a, (.06, .03, .22 * z), .042, deep, .036)]
        for q in (-1, 0, 1): l.append(cone((.07, .03, (.22 + q * .03) * z), (.19, .015, (.22 + q * .06) * z), .022, bone, 6))
        join(l, "leg_%d" % i, p)
def bomber():
    b = [flesh([((0, .56, 0), None, .37, skin), ((.12, .50, 0), None, .30, skin), ((-.12, .72, .1), None, .22, skin), ((-.05, .45, -.16), None, .24, skin)], .03, 2200, .04, 7)]
    rnd = random.Random(8)
    for i in range(15):
        d = Vector((rnd.uniform(-1, .55), rnd.uniform(-.3, 1), rnd.uniform(-1, 1))).normalized(); r = rnd.uniform(.07, .125); c = Vector((0, .56, 0)) + d * .37
        b += [ball(c, r, hot, seg=14), ring(c + d * .01, r * .92, .018, deep, tuple(d), 14)]
    b += eyes((.36, .66, .12), .056) + [ball((.37, .46, 0), .12, mouth, (.6, .55, 1.2))]
    for i in range(5): b.append(cone((.43, .51, -.09 + i * .045), (.45, .44, -.09 + i * .045), .017, bone, 6))
    b += [limb((-.05, .92, 0), (-.12, 1.08, .02), .03, deep, .02), limb((-.12, 1.08, .02), (-.04, 1.20, .05), .02, deep, .012), ball((-.03, 1.22, .05), .05, hot, seg=12)]
    join(b, "body")
    for i, z in enumerate((-1, 1)):
        p = (0, .28, .17 * z); join([limb(p, (.03, .10, .19 * z), .09, deep, .06), ball((.07, .045, .19 * z), .075, deep, (1.4, .6, 1))] + [cone((.14, .04, (.19 + q * .04) * z), (.23, .02, (.19 + q * .055) * z), .022, bone, 6) for q in (-1, 0, 1)], "leg_%d" % i, p)
def digger():
    b = [flesh([((.36, .33, 0), None, .28, skin), ((.12, .32, 0), None, .25, deep), ((-.12, .30, 0), None, .225, skin), ((-.36, .27, 0), None, .19, deep), ((-.58, .24, 0), None, .15, skin), ((-.78, .20, 0), None, .10, deep)], .024, 2600, .02, 8)]
    for i in range(5):
        x = .22 - i * .23; b += [box((x, .53 - i * .055, 0), (.20, .07, .34 - i * .045), bone, (0, 0, .22), .03), cone((x - .03, .55 - i * .055, 0), (x - .15, .72 - i * .06, 0), .05, bone)]
    b += [cone((.56, .33, 0), (.98, .28, 0), .17, bone, 12)] + eyes((.55, .50, .15), .05)
    for i in range(3): b.append(ring((.62 + i * .11, .322 - i * .012, 0), .145 - i * .045, .014, deep, (1, -.1, 0), 16))
    for i in range(8): z = 1 if i % 2 else -1; b.append(limb((.05 - (i // 2) * .22, .18, .18 * z), (.02 - (i // 2) * .22, .01, .30 * z), .03, deep, .012, 8))
    join(b, "body")
    for i, z in enumerate((-1, 1)):
        p = (.36, .30, .26 * z); a = [flesh([(p, (.50, .28, .42 * z), .085, skin), ((.50, .28, .42 * z), (.66, .20, .40 * z), .11, skin)], .025, 700, .015, 8)]
        for k in range(3): a.append(cone((.70, .19, (.33 + k * .075) * z), (.98, .07, (.30 + k * .10) * z), .042, bone, 8))
        join(a, "arm_%d" % i, p)
def flyer():
    b = [flesh([((0, .45, 0), None, .20, skin), ((.14, .48, 0), None, .17, skin), ((.29, .53, 0), None, .145, deep), ((-.20, .42, 0), None, .13, skin), ((-.38, .38, 0), None, .085, deep), ((-.54, .33, 0), None, .055, skin)], .02, 2000, .015, 9)]
    b += eyes((.36, .59, .085), .055) + [cone((-.56, .32, 0), (-.80, .20, 0), .045, bone)]
    for z in (-1, 1): b += [cone((.40, .46, .05 * z), (.56, .36, .02 * z), .026, bone, 7), limb((.32, .66, .06 * z), (.50, .84, .14 * z), .014, deep, .006, 6), limb((.05, .30, .08 * z), (.14, .14, .13 * z), .02, deep, .01, 6), limb((-.1, .29, .07 * z), (-.08, .12, .12 * z), .02, deep, .01, 6)]
    join(b, "body")
    for i, z in enumerate((-1, 1)):
        p = (0, .55, .16 * z); tips = [(.18, .57, .30), (.26, .58, .95), (.02, .56, 1.10), (-.16, .55, .78), (-.34, .55, .62), (-.30, .54, .28)]
        bm = bmesh.new(); c = bm.verts.new(G((0, .555, .14 * z))); v = [bm.verts.new(G((x, y, q * z))) for x, y, q in tips]
        for j in range(5): bm.faces.new((c, v[j], v[j + 1]))
        bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=2, use_grid_fill=True)
        for q in bm.verts: q.co.z += .05 * math.sin(abs(q.co.y) * 2.6) + .015 * noise.noise(q.co * 9)
        g = bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=.008); w = [obj(bm, "wing", mem)]
        for t in (tips[1], tips[2], tips[3], tips[4]): w.append(limb((0, .56, .15 * z), (t[0], t[1] + .045, t[2] * z), .022, bone, .008, 8))
        join(w, "arm_%d" % i, p)
ALL = {"beast0": (swarm, .3, 2.1), "beast1": (tank, .95, 4.2), "beast2": (spitter, .7, 2.9), "beast3": (bomber, .6, 2.5), "beast4": (digger, .3, 2.8), "beast5": (flyer, .5, 3.0)}
for n, (f, y, d) in ALL.items():
    if WHO in ("ALL", n): begin(n); view((0, y, 0), d, .75, .25); f(); export(n); redraw(.5)
