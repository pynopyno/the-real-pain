"""Ridisegna i murales in grande: ingrandisce e ricostruisce i contorni (filtro a urto di traverso ai tratti), cosi' restano netti da vicino.
Uso: python murali_grandi.py <sorgente con soggetto/0..4.png> <uscita> [soggetto ...]
Serve Pillow; il conto lo fa il Python di Blender, che ha numpy (BLENDER_PY per indicarlo)."""
import sys, os, glob, subprocess, tempfile
LATO = 3072      # lato massimo
PICCOLI = {'variante': 1400, 'segno': 800}      # quanto serve a 3,6 m e a 1,7 m: di piu' peserebbe e basta

def conto(path, W, H, k):
    import numpy as np
    def G(a, s):
        r = max(1, int(s * 2.5 + .5)); w = np.exp(-np.arange(-r, r + 1) ** 2 / (2 * s * s)).astype(np.float32); w /= w.sum()
        for ax in (0, 1):
            p = [(0, 0)] * a.ndim; p[ax] = (r, r); b = np.pad(a, p, mode='edge'); o = np.zeros_like(a)
            for i, x in enumerate(w): o += x * (b[i:i + a.shape[0]] if ax == 0 else b[:, i:i + a.shape[1]])
            a = o
        return a
    im = np.fromfile(path, np.uint8).reshape(H, W, 4).astype(np.float32) / 255
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    for _ in range(7 if k > 3 else 2):
        g = G((im[..., :3].mean(-1) * im[..., 3]) + im[..., 3] * .5, k * .6)
        gy, gx = np.gradient(g)
        a, b, c = G(gx * gx, k * 2), G(gx * gy, k * 2), G(gy * gy, k * 2)
        t = .5 * np.arctan2(2 * b, a - c); nx, ny = np.cos(t), np.sin(t)      # di traverso al tratto
        gxy, gxx = np.gradient(gx); gyy = np.gradient(gy, axis=0)
        v = nx * nx * gxx + 2 * nx * ny * gxy + ny * ny * gyy                   # > 0: sta dalla parte scura
        m = np.hypot(gx, gy); co = np.sqrt((a - c) ** 2 + 4 * b * b) / (a + c + 1e-7)      # quanto e' un tratto e quanto solo grana
        f = np.clip(m / (m.mean() * 1.6 + 1e-6), 0, 1) * np.clip((co - .3) * 2.5, 0, 1)
        s = np.where(nx * gx + ny * gy >= 0, 1., -1.) * np.where(v > 0, -1., 1.) * f * .8
        qx, qy = np.clip(xx + s * nx, 0, W - 1.001), np.clip(yy + s * ny, 0, H - 1.001)
        x0, y0 = qx.astype(np.int32), qy.astype(np.int32); u, w = (qx - x0)[..., None], (qy - y0)[..., None]
        im = ((im[y0, x0] * (1 - u) + im[y0, x0 + 1] * u) * (1 - w) + (im[y0 + 1, x0] * (1 - u) + im[y0 + 1, x0 + 1] * u) * w).astype(np.float32)
    im[..., :3] += .35 * (im[..., :3] - G(im[..., :3], k * .8))
    im[..., 3] = (im[..., 3] - .5) * 1.4 + .5
    (im.clip(0, 1) * 255 + .5).astype(np.uint8).tofile(path)

def giusta(im, prima, src):
    from PIL import Image
    lato = PICCOLI['segno'] if prima == (640, 640) else PICCOLI['variante'] if os.path.basename(src) != '0.png' else LATO
    if max(im.size) > lato: im = im.convert('RGBa').resize([round(v * lato / max(im.size)) for v in im.size], Image.LANCZOS).convert('RGBA')
    return im

def fai(src, dst):
    from PIL import Image
    a = Image.open(src).convert('RGBA'); w, h = a.size; k = min(4 if max(w, h) < 700 and (w, h) != (640, 640) else 2.5, LATO / max(w, h)); W, H = round(w * k), round(h * k)
    b = a.convert('RGBa').resize((W, H), Image.BICUBIC).convert('RGBA')      # alfa premoltiplicato, niente aloni
    t = tempfile.mktemp('.raw'); open(t, 'wb').write(b.tobytes())
    py = os.environ.get('BLENDER_PY') or sorted(glob.glob(r'C:\Program Files\Blender Foundation\*\*\python\bin\python.exe'))[-1]
    subprocess.run([py, __file__, '--conto', t, str(W), str(H), str(k)], check=True)
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    im = Image.frombytes('RGBA', (W, H), open(t, 'rb').read()); im = giusta(im, (w, h), src)
    im.save(dst, 'WEBP', quality=90, method=3); os.remove(t)

if __name__ == '__main__':
    if sys.argv[1] == '--conto': conto(sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), float(sys.argv[5])); sys.exit()
    from concurrent.futures import ThreadPoolExecutor
    s, d = sys.argv[1:3]; L = []
    for n in sys.argv[3:] or sorted(os.listdir(s)):
        for f in sorted(glob.glob(os.path.join(s, n, '*.png'))): L.append((f, os.path.join(d, n, os.path.basename(f)[:-3] + 'webp')))
    with ThreadPoolExecutor(5) as e: list(e.map(lambda x: fai(*x), L))
