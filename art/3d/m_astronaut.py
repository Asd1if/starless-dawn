exec(open("D:/Project/game/art/3d/kit.py", encoding="utf8").read())
WHO = "ALL"
cream = mat("cream", (.86, .74, .62), 0, .75); shade_ = mat("cream_d", (.62, .48, .37), 0, .8); suit = mat("suit", (.12, .42, .42), 0, .6); white = mat("white", (.90, .90, .88), 0, .45)
navy = mat("navy", (.045, .035, .10), 0, .55); visor = mat("visor", (.035, .020, .085), .05, .06, .1); teal = mat("visor_low", (.10, .27, .31), .1, .1, .1); gl = mat("glint", (.85, .82, .95), .6, .3); amber = mat("amber", (.85, .42, .05), .4, .5); blue = mat("glow", (.05, .45, 1), 2.5)
def tube(pts, r, m, n=6):
    """A smooth hose through the points."""
    P = [Vector(p) for p in pts]; P = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]; o = []; q = []
    for i in range(1, len(P) - 2):
        for k in range(n):
            t = k / n; a, b, c, d = P[i - 1:i + 3]; q.append(.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    q.append(P[-2]); return [limb(tuple(a), tuple(b), r, m, seg=9, show=False) for a, b in zip(q, q[1:])]
def patch(c, r, m, cen, rad, sc, off=.006, seg=18):
    """A flat spot lying on a ball: visor glints."""
    bm = bmesh.new(); vs = []
    for j in range(5):
        vs.append([bm.verts.new((0, 0, 0)) for _ in range(seg)])
        for i in range(seg):
            k = j / 4; a = 2 * pi * i / seg; y, z = c[0] + r[0] * k * math.cos(a), c[1] + r[1] * k * math.sin(a) + (r[2] * (k * math.cos(a)) ** 2 if len(r) > 2 else 0)
            x = math.sqrt(max(0, 1 - y * y - z * z)); g = Vector((x * sc[0], y * sc[1], z * sc[2])) * (rad + off) + Vector(cen); vs[j][i].co = G(g)
    for j in range(4):
        for i in range(seg): bm.faces.new((vs[j][i], vs[j][(i + 1) % seg], vs[j + 1][(i + 1) % seg], vs[j + 1][i]))
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5); return obj(bm, "glint", m)
def person():
    begin("astronaut"); view((0, .98, 0), 3.0, .32, .06)
    b = [flesh([((0, .98, 0), None, .285, cream), ((0, .80, 0), None, .295, cream), ((.02, .68, .08), (.02, .68, -.08), .235, cream), ((0, 1.12, .12), (0, 1.12, -.12), .20, cream)], .024, 2200, .004)]
    b += [box((.275, .98, 0), (.10, .185, .34), white, (0, 0, .08), .045), box((.330, .985, .085), (.012, .115, .045), suit, (0, 0, .08), .004), box((.332, .995, .020), (.012, .140, .050), amber, (0, 0, .08), .004), box((.332, 1.030, -.105), (.012, .025, .065), navy, (0, 0, .08), .004)]
    b += [cyl((.325, .985 - i * .038, -.105), (.342, .987 - i * .038, -.105), .012, navy, seg=12) for i in range(2)] + [cyl((.325, .985, -.055), (.346, .987, -.055), .024, navy), cyl((.340, .987, -.055), (.352, .988, -.055), .016, blue)]
    for i in range(16):
        a = 2 * pi * i / 16
        if i % 4 != 2: b.append(box((math.cos(a) * .300, .775, math.sin(a) * .300), (.022, .050, .100), suit, (0, -a, 0), .008))
    b.append(box((.305, .775, 0), (.03, .062, .085), white, bev=.012))
    b += [box((.265, .895, .085), (.05, .05, .07), navy, bev=.012)] + tube([(.285, .885, .085), (.335, .76, .115), (.325, .62, .19), (.20, .55, .28), (.05, .62, .315), (-.12, .78, .27), (-.24, .92, .18)], .034, cream) + [ring((.325, .62, .19), .036, .008, shade_, (-.5, -1, .5), 16), ring((.05, .62, .315), .036, .008, shade_, (-1, .4, .1), 16)]
    b += [ring((.262, .885, -.16), .040, .018, cream, (1, .1, -.45), 20)] + tube([(.275, .885, -.16), (.29, .86, -.215), (.20, .84, -.285), (.04, .87, -.315)], .024, cream)
    for z in (-1, 1): b += tube([(.10, 1.27, .16 * z), (.225, 1.17, .165 * z), (.262, 1.08, .13 * z)], .014, shade_)
    b += [flesh([((-.30, 1.20, .15), (-.30, 1.20, -.15), .125, shade_), ((-.31, .92, .15), (-.31, .92, -.15), .125, shade_), ((-.30, 1.06, 0), None, .19, shade_)], .03, 900, .0), box((-.445, 1.10, 0), (.03, .20, .20), white, bev=.014), box((-.462, 1.15, 0), (.010, .035, .13), suit, bev=.003), ball((-.462, 1.05, .05), .016, blue, seg=10)]
    for z in (-.12, .12): b.append(cyl((-.31, .74, z), (-.31, .83, z), .05, navy, .038))
    b.append(ring((0, 1.255, 0), .215, .042, shade_))
    body = join(b, "body", (0, .72, 0))
    c = (.01, 1.555, 0); R = .345
    h = [ball(c, R, white, (1, .97, 1.04), 48), ball((.055, 1.548, 0), R * .96, visor, (1, .84, .97), 48), ring((.112, 1.552, 0), .315, .020, cream, (1, .03, 0), 40)]
    h += [patch((.38, .52), (.42, .10, .16), gl, (.055, 1.548, 0), R * .96, (1, .84, .97)), patch((.34, -.56), (.17, .11), gl, (.055, 1.548, 0), R * .96, (1, .84, .97)), patch((.02, -.52), (.075, .06), gl, (.055, 1.548, 0), R * .96, (1, .84, .97)), patch((-.62, 0), (.20, .56), teal, (.055, 1.548, 0), R * .96, (1, .84, .97), .003, 26)]
    for z in (-1, 1): h += [cyl((-.02, 1.545, .325 * z), (-.02, 1.545, .425 * z), .118, white, bev=.03), cyl((-.02, 1.545, .420 * z), (-.02, 1.545, .436 * z), .075, suit, bev=.006)]
    h += [flesh([((-.20, 1.80, 0), (.14, 1.865, 0), .05, cream)], .016, 300, 0), limb((-.10, 1.82, -.16), (-.11, 2.10, -.17), .008, navy, seg=8), ball((-.11, 2.115, -.17), .020, amber, seg=12)]
    join(h, "head", (0, 1.24, 0), body)
    for s, el, hd in ((1, (.12, .90, .40), (.42, .98, .19)), (-1, (.25, .92, -.36), (.64, 1.01, .05))):
        sh = (0, 1.13, .27 * s); e, k = Vector(el), Vector(hd); d = (k - e).normalized(); w = e + d * (k - e).length * .66
        a = [flesh([(sh, None, .145, cream), (sh, el, .118, cream), (el, tuple(w), .108, cream)], .022, 1100, .004), ring(tuple(w + d * .02), .092, .024, shade_, tuple(d)), ring(tuple(Vector(sh).lerp(e, .45)), .128, .009, shade_, tuple((e - Vector(sh)).normalized())), ring(tuple(e + d * .09), .112, .009, shade_, tuple(d))]
        a += [flesh([(tuple(w + d * .05), hd, .072, navy), (tuple(k + d * .035), None, .080, navy)], .016, 500, 0)]
        for i in range(4): q = k + d * .06 + Vector((0, .055 - i * .035, 0)); a.append(limb(tuple(q), tuple(q + Vector((.035, -.005, -.075 * s))), .025, navy, seg=10))
        a.append(limb(tuple(k + Vector((0, .06, 0))), tuple(k + Vector((.055, .105, -.02 * s))), .026, navy, seg=10))
        a.append(box((.04, 1.10, .27 * s + .135 * s), (.10, .075, .02), suit if s > 0 else white, (.25 * s, 0, 0), .008))
        join(a, "arm_r" if s > 0 else "arm_l", sh, body)
    for s in (1, -1):
        z = .135 * s; hip, kn, an = (0, .62, z), (.01, .37, z * 1.08), (0, .14, z * 1.1); n = "r" if s > 0 else "l"
        th = join([flesh([(hip, kn, .150, cream)], .024, 500, .003), ring((.01, .42, z * 1.07), .150, .010, shade_)], "thigh_" + n, hip)
        sn = [flesh([(kn, an, .138, cream)], .024, 450, .003), ring((0, .205, z * 1.1), .142, .012, suit), flesh([((-.03, .105, z * 1.1), (.11, .095, z * 1.1), .105, white), ((-.02, .15, z * 1.1), None, .125, white)], .022, 600, 0), box((.045, .016, z * 1.1), (.31, .032, .215), navy, bev=.014)]
        join(sn, "shin_" + n, kn, th)
    export("astronaut")
def hands():
    begin("hands"); view((-.05, -.1, 0), 1.7, 2.6, .5)
    def finger(pts, r=.021):
        return [limb(a, b, r, navy, r * .96, 12) for a, b in zip(pts, pts[1:])]
    r = [flesh([((-.12, -.10, .056), (-.12, -.165, .062), .038, navy), ((-.15, -.15, .062), (-.20, -.185, .085), .048, navy)], .010, 900, 0)]
    for i in range(4):
        y = -.080 - i * .034; x = -.075 - i * .010
        r += finger([(x - .02, y + .012, .064), (x + .055, y + .020, .058), (x + .088, y + .018, .026)] if i == 0 else [(x - .02, y, .064), (x + .042, y - .002, .052), (x + .046, y - .004, -.006), (x + .010, y - .006, -.044)])
    r += finger([(-.150, -.085, .050), (-.125, -.035, .032), (-.080, -.028, -.030)], .023)
    dr = (-.8, -.5, .35)
    r += [ring((-.225, -.205, .098), .064, .020, shade_, dr), flesh([((-.24, -.21, .105), (-.74, -.52, .31), .088, cream)], .02, 1200, .004), ring((-.36, -.283, .152), .092, .012, suit, dr), ring((-.52, -.383, .22), .094, .008, shade_, dr)]
    r += [box((-.335, -.187, .135), (.13, .035, .085), white, (0, -.35, .55), .014), box((-.338, -.168, .134), (.090, .012, .050), blue, (0, -.35, .55), .004)]
    join(r, "hand_r")
    l = [flesh([((.285, -.085, -.005), (.205, -.090, -.010), .040, navy), ((.215, -.105, -.025), (.150, -.150, -.062), .048, navy)], .010, 900, 0)]
    for i in range(4):
        x = .300 - i * .034; l += finger([(x, -.085, .020), (x + .004, -.055, .070), (x + .004, -.008, .074), (x + .002, .022, .052)], .0205)
    l += finger([(.225, -.085, -.045), (.245, -.045, -.080), (.268, .008, -.068)], .023); dl = (-.8, -.45, -.4)
    l += [ring((.125, -.168, -.078), .064, .020, shade_, dl), flesh([((.11, -.175, -.085), (-.44, -.51, -.37), .088, cream)], .02, 1200, .004), ring((.0, -.244, -.142), .092, .012, suit, dl), ring((-.16, -.34, -.222), .094, .008, shade_, dl)]
    join(l, "hand_l"); export("hands")
for n, f in (("astronaut", person), ("hands", hands)):
    if WHO in ("ALL", n): f()
