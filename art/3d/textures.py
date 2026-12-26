"""Рисует бесшовные текстуры материалов для вида от первого лица. Всё считается из шума, чужих картинок нет.
Запуск: python art/3d/textures.py   ->  textures/<номер>_<имя>.png (цвет*0.5 + шероховатость) и _n.png (нормаль + затенение)"""
import numpy as np, os
from PIL import Image, ImageDraw
N = 512; OUT = os.path.join(os.path.dirname(__file__), "..", "..", "textures")
R = np.random.default_rng(7)
fx = np.fft.fftfreq(N)[:, None] * N; fy = np.fft.fftfreq(N)[None, :] * N
def nrm(a): return (a - a.min()) / (a.max() - a.min() + 1e-9)
def std(a): return (a - a.mean()) / (a.std() + 1e-9)
def noise(f0, p=2.0, ax=1.0, ay=1.0, lo=0.0):
    """fractal noise, tiles by construction; f0 = main frequency, ax/ay stretch it"""
    k = np.sqrt((fx * ay) ** 2 + (fy * ax) ** 2); amp = 1 / (1 + (k / f0) ** (p + 1)); amp[k < lo] = 0; amp[0, 0] = 0
    return std(np.real(np.fft.ifft2(np.fft.fft2(R.standard_normal((N, N))) * amp)))
def blur(a, s): return np.real(np.fft.ifft2(np.fft.fft2(a) * np.exp(-2 * (np.pi * s / N) ** 2 * (fx ** 2 + fy ** 2))))
def voro(n, warp=0.0):
    p = R.random((n, 2)) * N; y, x = np.mgrid[0:N, 0:N].astype(float)
    if warp: x += noise(8) * warp; y += noise(8) * warp
    d1 = np.full((N, N), 1e9); d2 = d1.copy(); idx = np.zeros((N, N), int)
    for i, (a, b) in enumerate(p):
        dx = np.abs(x - a) % N; dx = np.minimum(dx, N - dx); dy = np.abs(y - b) % N; dy = np.minimum(dy, N - dy); d = np.sqrt(dx * dx + dy * dy)
        m = d < d1; d2 = np.where(m, d1, np.minimum(d2, d)); idx = np.where(m, i, idx); d1 = np.where(m, d, d1)
    return d1, d2, R.random(n)[idx]
def sm(a, lo, hi): t = np.clip((a - lo) / (hi - lo), 0, 1); return t * t * (3 - 2 * t)
def mix(a, b, k): return a * (1 - k[..., None]) + b * k[..., None]
def rgb(*c): return np.ones((N, N, 3)) * np.array(c)
def save(i, name, col, rough, h, depth=2.0):
    a = np.dstack([np.clip(col * .5, 0, 1), np.broadcast_to(np.clip(rough, .02, 1), (N, N))]); Image.fromarray((a * 255 + .5).astype(np.uint8), "RGBA").save(f"{OUT}/{i:02d}_{name}.png")
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * depth; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * depth
    l = np.sqrt(gx * gx + gy * gy + 1); ao = np.clip(1 - (blur(h, 6) - h) * .55, .35, 1)
    Image.fromarray((np.dstack([(-gx / l * .5 + .5), (-gy / l * .5 + .5), 1 / l, ao]) * 255 + .5).astype(np.uint8), "RGBA").save(f"{OUT}/{i:02d}_{name}_n.png")
def streaks(): return sm(noise(26, 1.4, 1.0, 12.0) + noise(5) * .7, .8, 2.2)          # вниз по стене
def base(v): return np.repeat(v[..., None], 3, 2)
# 0 гладкий пластик: пыль и мелкие царапины
s = sm(np.abs(noise(40, 1.2, .25, 5)), 0, .06); f = noise(90, .6); g = noise(6)
save(0, "plain", base(1 + g * .05 + f * .03 - (1 - s) * .05), .52 + g * .08 + (1 - s) * .1, f * .06 + s * .12, 1.2)
# 1 бетон: пятна, поры, трещины, подтёки
d1, d2, _ = voro(9, 26); cr = 1 - sm(d2 - d1, .4, 2.6); cr *= sm(noise(5), -.2, .8); f = noise(120, .5); g = noise(5, 1.6); pores = sm(noise(60, 1.0), 1.7, 2.4); st = streaks()
c = 1 + g * .13 + f * .06 - cr * .55 - pores * .35; save(1, "concrete", mix(base(c), rgb(.42, .37, .30), st * .55), .86 + g * .05 - st * .15, f * .15 + g * .3 - cr * 2.2 - pores * 1.4, 1.5)
# 2 крашеный металл: сколы до железа, ржавчина, грязь снизу
g = noise(5, 1.5); f = noise(110, .5); chip = sm(noise(20, 1.3) + g * .8, 2.0, 2.25); halo = sm(noise(20, 1.3) * 0 + blur(chip, 7) * 3, .08, .8); st = streaks(); scr = 1 - sm(np.abs(noise(30, 1.1, .3, 4) + 1.4), 0, .035)
c = mix(base(1 + g * .09 + f * .03), rgb(.62, .33, .15), np.clip(halo * .75 + st * .5, 0, 1)); c = mix(c, rgb(.55, .52, .50), chip * .9) + base(scr * .25)
save(2, "paint", c, .50 + g * .07 + halo * .3 + st * .2 - scr * .15, f * .06 - chip * 1.1 + blur(f, 2) * .1 - scr * .3, 1.6)
# 3 голая сталь со ржавчиной
br = noise(90, .8, .06, 1.6); g = noise(6, 1.4); rust = sm(noise(12, 1.2) + g * .8, .7, 2.0); f = noise(110, .5)
c = mix(base(1 + br * .09 + g * .08), rgb(.72, .36, .15) * (1 + f[..., None] * .16), rust * .85); save(3, "steel", c, .34 + br * .04 + g * .06 + rust * .5, br * .10 + rust * (.6 + f * .35), 1.5)
# 4 скала
d1, d2, v = voro(26, 34); g = noise(5, 1.7); r = -np.abs(noise(9, 1.5)); f = noise(100, .6); cr = 1 - sm(d2 - d1, 0, 7); h = v * 1.6 + r * 1.3 + f * .22 - cr * 1.6 + g * .5
save(4, "rock", base(1 + (v - .5) * .30 + r * .12 + f * .08 - cr * .32 + g * .10) * np.array([1.03, 1.0, .95]), .90 + g * .04, h, 1.9)
# 5 кора: продольные борозды
b = noise(22, 1.5, 1.0, 5.5) + noise(8, 1.5, 1, 4) * .6; rd = sm(np.abs(b), .0, .75); f = noise(110, .6); g = noise(5); moss = sm(noise(8) + g * .4, 1.0, 2.0)
save(5, "bark", mix(base(.52 + rd * .62 + f * .08 + g * .08), rgb(.55, .85, .35), moss * .5), .95, rd * 2.4 + f * .25, 2.2)
# 6 листва под карточки и кусты
d1, d2, v = voro(260, 5); f = noise(110, .5); save(6, "leaf", base(.62 + v * .62 + f * .05 - (1 - sm(d2 - d1, 0, 3)) * .25), .62 + f * .04, v * 1.2 + d1 * -.10, 1.6)
# 7 ткань скафандра: переплетение, складки, грязь
y, x = np.mgrid[0:N, 0:N]; w = np.sin(x * 2 * np.pi * 64 / N) * np.cos(y * 2 * np.pi * 64 / N); fold = noise(6, 2.2, 1, 2.2); g = noise(4, 1.5); dirt = sm(noise(10, 1.2) + g, 1.2, 2.8)
save(7, "cloth", mix(base(1 + w * .07 + fold * .06 + g * .05), rgb(.46, .38, .29), dirt * .55), .88, w * .30 + fold * 1.1, 1.3)
# 8 плоть: жилы, бугры, слизь
vein = np.abs(noise(11, 1.7)); ve = 1 - sm(vein, 0, .22); d1, d2, v = voro(150, 7); f = noise(100, .6); g = noise(5)
save(8, "flesh", mix(base(1 + g * .16 + f * .07 - sm(d1, 6, 22) * .20), rgb(.42, .22, .40), ve * .6), np.clip(.34 + g * .10 + sm(d1, 4, 20) * .25, .12, 1), ve * .9 - d1 * .07 + f * .15 + g * .4, 1.8)
# 9 грязь
g = noise(5, 1.6); f = noise(90, .5); d1, d2, v = voro(90, 6); st = (1 - sm(d1, 5, 10)) * (v > .72); h = g * .8 + f * .35 + noise(24) * .5 + st * 2
save(9, "dirt", mix(base(1 + g * .16 + f * .10 + noise(24) * .07), rgb(1.25, 1.2, 1.12), st * .5), .93 - sm(g, .8, 2) * .35, h, 1.7)
# 10 трава сверху: короткие стебли
h = np.zeros((N, N)); c = np.ones((N, N)) * .55; im = Image.new("L", (N, N), 60); dr = ImageDraw.Draw(im); q = R.random((5200, 4))
for a, b, t, l in q:
    x, y, an, L = a * N, b * N, t * 6.28, 7 + l * 15; s = int(90 + 165 * R.random())
    for ox in (-N, 0, N):
        for oy in (-N, 0, N):
            if -30 < x + ox < N + 30 and -30 < y + oy < N + 30: dr.line((x + ox, y + oy, x + ox + np.cos(an) * L, y + oy + np.sin(an) * L), fill=s, width=2)
b = np.asarray(im).astype(float) / 255; g = noise(5, 1.5); bare = sm(noise(9) + g * .5, 1.1, 2.0)
save(10, "grass", mix(base(.42 + b * .88 + g * .13) * np.array([1.0, 1.0, .9]), rgb(.95, .72, .50), bare * .45), .88, blur(b, .8) * 3.2 * (1 - bare * .7), 1.5)
# 11 гравий и песок
d1, d2, v = voro(420, 2); e = sm(d2 - d1, 0, 6); f = noise(120, .4); g = noise(5)
save(11, "gravel", base(.50 + e * (.35 + v * .42) + f * .07 + g * .07) * np.array([1.02, 1, .96]), .92, e * 2.4 * (.5 + v) + f * .2, 1.6)
# 12 снег
g = noise(5, 2.0); f = noise(140, .2); w = noise(12, 1.8, 1, 3); save(12, "snow", base(1.02 + g * .03 + f * .02) * np.array([.97, 1.0, 1.05]), .55 + f * .10, g * 1.6 + w * .5 + f * .10, 1.1)
# 13 пол бункера: плиты с фаской, следы, масло
p = 256; x = np.arange(N) % p; ed = np.minimum(x, p - 1 - x); e = sm(np.minimum(ed[None, :], ed[:, None]).astype(float), 1, 6); g = noise(5, 1.4); f = noise(120, .5); oil = sm(noise(7) + g * .5, 1.2, 2.2); scr = 1 - sm(np.abs(noise(24, 1.1, .4, 3) - 1.2), 0, .04); cr = voro(7, 30); ck = (1 - sm(cr[1] - cr[0], .3, 2)) * sm(noise(5), .2, 1)
save(13, "floor", mix(base(1 + g * .12 + f * .07 - (1 - e) * .6 - ck * .4 + scr * .08), rgb(.32, .28, .24), oil * .6), np.clip(.72 + f * .04 - oil * .45, .1, 1), e * 2.4 + f * .14 - ck * 1.5, 1.6)
# 14 дерево: доски
y, x = np.mgrid[0:N, 0:N]; b = x // 64; gr = noise(40, 1.3, 1.0, 14); g = noise(5); ed = np.minimum(x % 64, 63 - x % 64).astype(float); e = sm(ed, 0, 3); t = R.random(8)[b]
save(14, "wood", base(.78 + t * .36 + gr * .13 + g * .05 - (1 - e) * .5) * np.array([1.05, 1, .92]), .80 + gr * .03, e * 2 + gr * .5, 1.5)
# 15 лёд и стекло: трещины внутри
d1, d2, v = voro(14, 20); cr = 1 - sm(d2 - d1, .2, 3); g = noise(5, 1.8); f = noise(70, .7)
save(15, "ice", base(1 + g * .10 + cr * .45 + (v - .5) * .10), np.clip(.14 + sm(g, 0, 2) * .3 + cr * .3, .04, 1), cr * -.8 + g * .3 + f * .05, 1.0)
# лист-карточка: ветка с листьями, альфа по краю; и хвойная лапа
def card(name, kind):
    S = 1024; im = Image.new("RGBA", (S, S), (70, 70, 70, 0)); d = ImageDraw.Draw(im); r = np.random.default_rng(3)
    def leaf(x, y, a, L, w, s):
        dx, dy = np.cos(a), np.sin(a); pts = [(x + dx * L * t + sg * -dy * w * np.sin(np.pi * t ** .8), y + dy * L * t + sg * dx * w * np.sin(np.pi * t ** .8)) for sg, ts in ((1, np.linspace(0, 1, 9)), (-1, np.linspace(1, 0, 9))) for t in ts]
        g = int(s); d.polygon(pts, fill=(g, g, g, 255)); d.line((x, y, x + dx * L * .9, y + dy * L * .9), fill=(int(g * .7),) * 3 + (255,), width=3)
    if kind == "leaf":
        for i in range(330):
            a = r.random() * 6.28; k = r.random() ** .55 * S * .40; x, y = S / 2 + np.cos(a) * k, S / 2 + np.sin(a) * k; leaf(x, y, a + r.normal() * .9, 70 + r.random() * 50, 18 + r.random() * 9, (95 + 150 * i / 330) * r.uniform(.8, 1.05))
    else:
        d.line((S / 2, S - 6, S / 2, 40), fill=(60, 48, 38, 255), width=14)
        for t in np.linspace(.03, .97, 17):
            for sg in (-1, 1):
                L = (1 - t) ** .75 * S * .46 + 26; x, y = S / 2, S - 10 - t * (S - 60); an = -np.pi / 2 + sg * (1.05 - t * .3); ex, ey = x + np.cos(an) * L, y + np.sin(an) * L; d.line((x, y, ex, ey), fill=(58, 48, 40, 255), width=6)
                for u in np.linspace(.05, 1, int(L / 12) + 3):
                    for s2 in (-1, 1): b2 = an + s2 * .75; px, py = x + (ex - x) * u, y + (ey - y) * u; q = 34 * (1.1 - u * .4); g = int(r.uniform(95, 235)); d.line((px, py, px + np.cos(b2) * q, py + np.sin(b2) * q), fill=(g, g, g, 255), width=4)
    im = im.resize((512, 512), Image.LANCZOS); a = np.asarray(im).astype(float); al = a[..., 3:] / 255; col = a[..., :3]; m = (col * al).sum((0, 1)) / al.sum(); col = np.where(al > .15, col, m); Image.fromarray(np.dstack([col, a[..., 3]]).astype(np.uint8), "RGBA").save(f"{OUT}/card_{name}.png")
card("leaf", "leaf"); card("pine", "pine")
if __name__ == "__main__":
    import glob; fs = sorted(glob.glob(OUT + "/[01]*.png")); sh = Image.new("RGB", (8 * 200, 4 * 200))
    a = [f for f in fs if not f.endswith("_n.png")]
    for i, f in enumerate(a): sh.paste(Image.open(f).convert("RGB").resize((200, 200)), (i % 8 * 200, i // 8 * 400)); sh.paste(Image.open(f[:-4] + "_n.png").convert("RGB").resize((200, 200)), (i % 8 * 200, i // 8 * 400 + 200))
    import sys
    if len(sys.argv) > 1: sh.save(sys.argv[1])
