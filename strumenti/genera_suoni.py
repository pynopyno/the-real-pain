"""Suoni di acqua e armi, senza librerie: python strumenti/genera_suoni.py (dalla cartella del progetto)."""
import math, random, struct, wave
SR = 32000
R = random.Random(7)

def lp(x, hz):
    a = 1 - math.exp(-2 * math.pi * hz / SR); y = 0.0; o = []
    for v in x: y += a * (v - y); o.append(y)
    return o
def hp(x, hz): return [a - b for a, b in zip(x, lp(x, hz))]
def noise(s): return [R.gauss(0, 1) for _ in range(int(s * SR))]
def env(x, a, d): return [v * min(1, i / SR / a) * math.exp(-i / SR / d) for i, v in enumerate(x)]
def add(*l):
    o = [0.0] * max(map(len, l))
    for x in l:
        for i, v in enumerate(x): o[i] += v
    return o
def gain(x, g): return [v * g for v in x]
def at(x, s): return [0.0] * int(s * SR) + x
def norm(x, g=1.0):
    m = max(abs(v) for v in x); return [v / m * g for v in x]
def thump(s, f0, f1, d):
    o = []; ph = 0
    for i in range(int(s * SR)):
        t = i / SR; ph += 2 * math.pi * (f1 + (f0 - f1) * math.exp(-t * 28)) / SR; o.append(math.sin(ph) * math.exp(-t / d))
    return o
def cave(x, wet=.4, tail=1.6):
    """Eco di caverna: riflessioni sparse sempre piu' cupe."""
    o = x + [0.0] * int(tail * SR); src = lp(x, 1500)
    for _ in range(26):
        t = R.uniform(.03, tail * .9); g = wet * math.exp(-t * 3.2) * R.choice([-1, 1]) * R.uniform(.5, 1); k = int(t * SR)
        for i, v in enumerate(src): o[k + i] += v * g if k + i < len(o) else 0
    return o
def save(n, x, g):
    with wave.open('assets/sfx/%s.wav' % n, 'w') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b''.join(struct.pack('<h', int(v * 32000)) for v in norm(x, g)))

# acqua: solo fruscio cupo e irregolare, lungo 25 s, senza bolle riconoscibili; fine e inizio sfumati insieme
T, F = 25, 4
x = hp(lp(lp(noise(T + F), 520), 900), 120)
slow = norm(lp(lp(noise(T + F), .35), .35))
x = [v * (1 + .35 * s) for v, s in zip(x, slow)]
n, f = T * SR, F * SR
for i in range(f):
    k = i / f; x[i] = x[i] * math.sin(k * math.pi / 2) + x[n + i] * math.cos(k * math.pi / 2)
save('water', x[:n], .5)

s = .45
save('pistol', cave([math.tanh(v * 2.2) for v in add(gain(env(lp(noise(s), 6500), .0005, .035), .9), gain(thump(s, 230, 62, .07), .9))], .35), .85)
save('shotgun', cave([math.tanh(v * 2.6) for v in add(gain(env(lp(noise(.6), 3200), .0005, .075), 1.1), gain(thump(.6, 170, 42, .13), 1.2))], .5, 2.0), .95)
click = lambda hz, d: env(hp(lp(noise(.09), hz), 700), .0006, d)
save('pump', add(click(5000, .02), at(gain(env(hp(lp(noise(.12), 2600), 500), .02, .05), .6), .02), at(click(4200, .025), .2), at(gain(click(3000, .03), 1.2), .22)), .6)
save('reload', add(click(4500, .015), at(gain(env(hp(lp(noise(.14), 2400), 400), .03, .05), .5), .05), at(gain(click(3500, .03), 1.3), .2)), .55)
save('empty', click(6000, .012), .4)

# ragnatela: schiocco umido, poi il filo che fischia via e si tende
def sweep(s, f0, f1, d):
    o = []; ph = 0
    for i in range(int(s * SR)):
        t = i / SR; f = f1 + (f0 - f1) * math.exp(-t / d); ph += 2 * math.pi * f / SR; o.append(math.sin(ph))
    return o
fz = hp(lp(noise(.32), 5200), 1600)
hiss = [v * math.sin(math.pi * min(1, i / len(fz))) ** 2 for i, v in enumerate(fz)]
tw = env([a * .6 + b * .4 for a, b in zip(sweep(.3, 1900, 420, .06), sweep(.3, 2870, 610, .05))], .002, .07)
save('web', cave(add(gain(env(lp(noise(.08), 1400), .001, .018), 1.0), at(gain(norm(hiss), .8), .02), at(gain(tw, .7), .03)), .25, .8), .75)
# presa: colpo appiccicoso e scricchiolio di corda tesa
cr = [0.0] * int(.9 * SR); t = .1
while t < .8:
    k = int(t * SR)
    for i, v in enumerate(env(lp(hp(noise(.03), 900), 3000), .0005, .006)): cr[k + i] += v * (1 - t) if k + i < len(cr) else 0
    t += R.uniform(.012, .05)
save('web_hit', add(gain(env(lp(noise(.2), 700), .001, .05), 1.3), gain(thump(.25, 180, 70, .06), .8), gain(norm(cr), .55)), .75)
# sputo: gorgoglio che scatta
gl = [math.tanh(2 * v * (1 + .8 * math.sin(2 * math.pi * 38 * i / SR))) for i, v in enumerate(env(lp(noise(.28), 900), .006, .07))]
save('spit', cave(add(gain(norm(gl), .9), gain(env(sweep(.28, 700, 160, .07), .004, .08), .6)), .25, .8), .7)

# colpi in mischia: il fischio della lama, la carne, il guscio, la roccia
fs = lp(hp(noise(.26), 700), 3800)
save('swing', [v * math.sin(math.pi * min(1, i / len(fs))) ** 3 for i, v in enumerate(fs)], .45)
save('hit_flesh', [math.tanh(1.8 * v) for v in add(gain(env(lp(noise(.05), 5200), .0004, .008), .8), gain(thump(.3, 190, 55, .07), 1.1), at(gain(env(lp(noise(.25), 800), .004, .05), .9), .012))], .9)
crk = [0.0] * int(.22 * SR)
for t0 in (.0, .014, .035, .05, .085):
    for i, v in enumerate(env(lp(hp(noise(.03), 1100), 5500), .0003, .005)):
        k = int(t0 * SR) + i
        if k < len(crk): crk[k] += v * (1 - t0 * 5)
save('hit_shell', [math.tanh(1.8 * v) for v in add(crk, gain(thump(.25, 230, 75, .05), .9), at(gain(env(lp(noise(.2), 1000), .003, .035), .6), .02))], .85)
ring = lambda s, fr, d: [sum(math.sin(2 * math.pi * f * i / SR) * math.exp(-i / SR / (d * (1 - .12 * j))) for j, f in enumerate(fr)) for i in range(int(s * SR))]
save('clank', add(gain(ring(.35, (1730, 2890, 4310, 5170), .05), .22), gain(env(hp(noise(.05), 1500), .0003, .008), .8), gain(thump(.12, 260, 110, .03), .6)), .55)
# cose che si rompono
def bits(s, n, lo, hi, d):
    o = [0.0] * int(s * SR)
    for _ in range(n):
        t0 = s * .7 * R.random() ** 2; g = R.uniform(.3, 1) * (1 - t0 / s)
        for i, v in enumerate(env(lp(hp(noise(d * 5), lo), hi), .0004, d)):
            k = int(t0 * SR) + i
            if k < len(o): o[k] += v * g
    return o
save('break_wood', add(gain(thump(.2, 240, 95, .04), .9), bits(.45, 14, 500, 3200, .008)), .8)
save('break_stone', add(gain(thump(.2, 170, 60, .05), 1.1), bits(.6, 20, 250, 1900, .012)), .85)
save('break_plastic', add(gain(ring(.12, (410, 690, 1120), .022), .5), bits(.3, 8, 900, 4200, .006)), .7)
save('break_metal', add(gain(ring(.6, (520, 1130, 1870, 2660), .11), .3), bits(.5, 9, 900, 5200, .008)), .7)
gls = bits(.5, 8, 3000, 9000, .004)
for _ in range(12):
    t0 = .3 * R.random(); x = gain(ring(.12, (R.uniform(2600, 6200), R.uniform(3000, 7000)), .025), R.uniform(.1, .4))
    for i, v in enumerate(x):
        k = int(t0 * SR) + i
        if k < len(gls): gls[k] += v
save('break_glass', gls, .6)
sf = bits(.35, 26, 900, 4200, .012)
save('break_soft', add(sf, gain(env(lp(noise(.2), 600), .004, .04), .7)), .6)
save('break_leaf', bits(.32, 40, 2200, 7500, .010), .5)
# canti del Bardo (0.37): liuto pizzicato, una frase sola, senza ripetizioni
def pluck(f, s, soft=.5):
    n = int(SR / f); b = lp([R.uniform(-1, 1) for _ in range(n)], 900 + 3200 * soft); o = []
    for i in range(int(s * SR)):
        v = b[i % n]; o.append(v); b[i % n] = (v * .5 + b[(i + 1) % n] * .5) * .996
    m = max(abs(v) for v in o); return [v / m * min(1, (len(o) - i) / 3000) for i, v in enumerate(o)]
def song(name, beat, notes, soft, g):
    """notes: (battito, semitoni dal la grave, forza)."""
    end = max(t for t, _, _ in notes) * beat + 1.6; o = [0.0] * int(end * SR)
    for t, st, v in notes:
        k = int(t * beat * SR)
        for i, x in enumerate(pluck(110 * 2 ** (st / 12), 1.5, soft)):
            if k + i < len(o): o[k + i] += x * v
    save(name, cave(o, .22, .9), g)
song('song_march', .27, [(0, 0, 1), (1, 7, .6), (2, 12, .8), (3, 7, .5), (4, 3, 1), (5, 10, .6), (6, 15, .8), (7, 10, .5), (8, 5, 1), (9, 12, .7), (10, 14, .7), (11, 15, .7), (12, 7, 1), (12, 14, .8), (14, 0, 1), (14, 12, .8)], .6, .5)
song('song_war', .21, [(0, 0, 1), (0, 7, .9), (1, 0, .7), (1.5, 0, .7), (2, 3, 1), (2, 10, .9), (4, 0, 1), (4, 7, .9), (5, 0, .7), (5.5, 0, .7), (6, 6, 1), (6, 12, .9), (8, 5, 1), (8, 12, .9), (9, 3, .8), (10, 0, 1), (10, 7, 1), (10, 12, .9)], 1, .55)
song('song_rest', .46, [(0, 12, .7), (1, 15, .6), (2, 19, .7), (3, 17, .5), (4, 8, .7), (4, 15, .6), (5.5, 14, .5), (6.5, 12, .5), (8, 7, .6), (8, 10, .5), (9.5, 12, .7), (9.5, 0, .5)], .1, .4)
# la magia che va a segno: un colpo sordo, uno schiocco di brace e una nota di vetro che resta un attimo
save('spell_hit', add(gain(thump(.35, 190, 60, .07), 1.0), gain(env(hp(noise(.12), 2500), .001, .018), .35), gain(env([math.sin(2 * math.pi * 880 * i / SR) + .6 * math.sin(2 * math.pi * 1325 * i / SR) + .3 * math.sin(2 * math.pi * 2210 * i / SR) for i in range(int(.45 * SR))], .002, .09), .38)), .8)
