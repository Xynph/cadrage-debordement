# Atelier du visage du manager : recalage, masques et teintes (reprise des essais du 07/12/2026).
# Toutes les images font 512 x 512 par visage, en float32 RGB 0..255. Dépendances : numpy, Pillow, scipy.
import json
import os
import numpy as np
from PIL import Image
from scipy import ndimage as nd, optimize

ICI = os.path.dirname(os.path.abspath(__file__))
YEUX = json.load(open(os.path.join(ICI, 'yeux.json'), encoding='utf-8'))  # [x oeil g, y, x oeil d, y, confiance]
IDS = [f'{s}{k:02d}' for s in 'fh' for k in range(1, 33)]
# Visages qui portent déjà des lunettes sur leur photo.
LUNETTES_ORIGINE = {'f04', 'f11', 'f20', 'f28', 'h04', 'h12', 'h20', 'h28'}
SURVETEMENT = {'f02', 'f04', 'f06', 'f08', 'f10', 'f12', 'f13', 'f15', 'f18', 'f20', 'f21', 'f23', 'f26', 'f28', 'f29', 'f31',
               'h02', 'h04', 'h05', 'h07', 'h10', 'h12', 'h13', 'h15', 'h18', 'h20', 'h21', 'h23', 'h26', 'h28', 'h29', 'h31'}
COULEURS_TENUE = {'rouge': (150, 28, 34), 'bordeaux': (98, 26, 44), 'vert': (30, 86, 58), 'noir': (34, 34, 37)}
LUM = np.array([.299, .587, .114], np.float32)
YY, XX = np.mgrid[0:512, 0:512].astype(np.float32)


def charger(chemin):
    return np.asarray(Image.open(chemin).convert('RGB'), np.float32)


def sm(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def flou(a, s):
    if s <= 0:
        return a
    return nd.gaussian_filter(a, (s, s, 0) if a.ndim == 3 else s, mode='nearest', truncate=3.0)


def lum(a):
    return a @ LUM


def rep(i):
    lx, ly, rx, ry = YEUX[i][:4]
    return (lx + rx) / 2, (ly + ry) / 2, rx - lx


def ell(cx, cy, rx, ry, a=0.85, b=1.1):
    return 1 - sm(np.sqrt(((XX - cx) / rx) ** 2 + ((YY - cy) / ry) ** 2), a, b)


# ------------------------------------------------------------------ recalage d'une variante sur la photo d'origine
def warp(a, s, tx, ty, cx, cy, rot=0.0, n=512):
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    X, Y = xx - cx - tx, yy - cy - ty
    co, si = np.cos(-rot), np.sin(-rot)
    u = np.clip((co * X - si * Y) / s + cx, 0, n - 1)
    v = np.clip((si * X + co * Y) / s + cy, 0, n - 1)
    x0, y0 = np.floor(u).astype(int), np.floor(v).astype(int)
    x1, y1 = np.minimum(x0 + 1, n - 1), np.minimum(y0 + 1, n - 1)
    fx, fy = u - x0, v - y0
    if a.ndim == 3:
        fx, fy = fx[..., None], fy[..., None]
    return a[y0, x0] * (1 - fx) * (1 - fy) + a[y0, x1] * fx * (1 - fy) + a[y1, x0] * (1 - fx) * fy + a[y1, x1] * fx * fy


def _region(i, quoi):
    cx, ey, e = rep(i)
    if quoi == 'coupe':
        m = (np.abs(XX - cx) < 0.95 * e) & (YY > ey - 0.3 * e) & (YY < ey + 1.35 * e)
    elif quoi in ('moustache', 'bouc'):
        m = (np.abs(XX - cx) < 1.0 * e) & (YY > ey - 0.45 * e) & (YY < ey + 0.62 * e)
    else:
        m = (np.abs(XX - cx) < 1.0 * e) & (YY > ey - 0.35 * e) & (YY < ey + 0.62 * e)
    return m


def _score(a, b, m):
    a, b = a[m], b[m]
    a, b = a - a.mean(), b - b.mean()
    return float((a * b).sum() / np.sqrt((a * a).sum() * (b * b).sum() + 1e-6))


def _hp(a):
    l = lum(a)
    return l - flou(l, 4)


def _petit(a):
    return np.asarray(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).resize((256, 256), Image.BILINEAR), np.float32)


def aligner(o, v, i, quoi):
    """[échelle, dx, dy, rotation] qui pose la variante v sur la photo o."""
    m = _region(i, quoi)
    cx, ey, _ = rep(i)
    ho, hv = _hp(o), _hp(v)

    def descente(p, pas):
        f = lambda q: _score(ho, warp(hv, q[0], q[1], q[2], cx, ey, q[3]), m)
        best = f(p)
        for _ in range(60):
            mieux = False
            for j in range(4):
                for sg in (1, -1):
                    q = list(p)
                    q[j] += sg * pas[j]
                    s = f(q)
                    if s > best:
                        best, p, mieux = s, q, True
            if not mieux:
                pas = [x / 2 for x in pas]
                if pas[1] < 0.12:
                    break
        return p, best

    p, s = descente([1.0, 0.0, 0.0, 0.0], [0.02, 4.0, 4.0, 0.02])
    if s < 0.6 or abs(p[1]) > 3 or abs(p[2]) > 3:  # recherche large à demi-résolution
        h2o, h2v = _hp(_petit(o)), _hp(_petit(v))
        m2 = np.asarray(Image.fromarray(m.astype(np.uint8) * 255).resize((256, 256)), np.float32) > 127
        best, p0 = -9, p
        for sc in np.arange(0.98, 1.15, 0.025):
            for tx in range(-18, 19, 3):
                for ty in range(-9, 28, 3):
                    q = _score(h2o, warp(h2v, sc, tx, ty, cx / 2, ey / 2, n=256), m2)
                    if q > best:
                        best, p0 = q, [float(sc), 2.0 * tx, 2.0 * ty, 0.0]
        p2, s2 = descente(p0, [0.01, 2.0, 2.0, 0.02])
        if s2 > s:
            p, s = p2, s2
    return [float(x) for x in p], s


# ------------------------------------------------------------------ tête rasée « de base » recalée sur la photo
def aligner_base(o, b, i):
    lx, ly, rx, ry = YEUX[i][:4]
    e = rx - lx
    y0, y1 = (int(ly + 0.25 * e), int(ly + 0.85 * e)) if i in LUNETTES_ORIGINE else (int(ly - 0.18 * e), int(ly + 0.78 * e))
    dys = range(-32, 33, 4)
    if i in ('f28', 'h04'):
        y0, y1, dys = int(ly + 0.25 * e), int(ly + 0.9 * e), range(-60, 61, 4)
    x0, x1 = int(lx - 0.14 * e), int(rx + 0.14 * e)
    lb = lum(b)
    la = lum(o)[y0 - 8:y1 + 8, x0 - 8:x1 + 8]

    def mat(p):
        sx, sy, dx, dy = p
        m = np.diag([1 / sy, 1 / sx])
        c = np.array([256., 256.])
        return m, c - m @ (c + np.array([dy, dx]))

    def fabrique(sig):
        def g_(l):
            l = nd.gaussian_filter(l, sig)
            return np.stack([nd.sobel(l, 0), nd.sobel(l, 1)], -1)[8:-8, 8:-8]
        ga = g_(la)
        ga = (ga - ga.mean((0, 1))) / ga.std()

        def cout(p):
            m, off = mat(p)
            c = nd.affine_transform(lb, m, off + m @ np.array([y0 - 8, x0 - 8]), output_shape=(y1 - y0 + 16, x1 - x0 + 16),
                                    order=1, mode='nearest')
            g = g_(c)
            g = (g - g.mean((0, 1))) / (g.std() + 1e-6)
            return -float((g * ga).mean())
        return cout

    def affiner(cout, s0, pas):
        return optimize.minimize(cout, s0, method='Nelder-Mead',
                                 options={'initial_simplex': [s0] + [s0 + d for d in np.diag(pas)], 'xatol': 0.003, 'maxiter': 400})

    doux, net = fabrique(3.0), fabrique(1.1)
    cand = sorted((doux((sc, sc, dx, dy)), (sc, sc, float(dx), float(dy))) for sc in (0.96, 1.0, 1.05)
                  for dx in range(-16, 17, 4) for dy in dys)[:6]
    essais = [affiner(net, affiner(doux, np.array(c), [0.03, 0.03, 3, 3]).x, [0.015, 0.015, 1, 1]) for _, c in cand]
    r = min(essais, key=lambda q: q.fun)
    m, off = mat(r.x)
    w = np.stack([nd.affine_transform(b[..., c], m, off, order=3, mode='nearest') for c in range(3)], -1)
    return np.clip(np.round(w), 0, 255).astype(np.float32)


# ------------------------------------------------------------------ masques des variantes (zone changée seulement)
def grossir(m, r):
    return np.clip(flou(m, r) * 2.2, 0, 1)


def correction(o, v, m, rayon=14):
    """Décalage de teinte local qui raccorde la variante à la photo d'origine."""
    d = np.sqrt(((flou(v, 1.5) - flou(o, 1.5)) ** 2).sum(-1))
    u = ((d < 7) & (grossir(m, 10) > 0.05)).astype(np.float32)
    num = flou((o - v) * u[..., None], rayon)
    den = flou(u, rayon)[..., None]
    moy = ((o - v) * u[..., None]).sum((0, 1)) / (u.sum() + 1)
    w = np.clip(den / 0.15, 0, 1)
    return np.clip(num / (den + 1e-3) * w + moy * (1 - w), -25, 25)


def masque_zone(o, v, zone, seuil=(5, 12), gross=4, plein=None):
    d = np.sqrt(((flou(v, 1.5) - flou(o, 1.5)) ** 2).sum(-1))
    m = sm(flou(d, 2.5), *seuil) * zone
    if plein is not None:
        m = np.maximum(m, plein)
    m = flou(grossir(m, gross), 2.0)
    return np.clip(m * zone, 0, 1)


def zone_bas(i):
    cx, ey, e = rep(i)
    r = np.sqrt(((XX - cx) / (1.25 * e)) ** 2 + ((YY - (ey + 1.3 * e)) / (1.3 * e)) ** 2)
    return (1 - sm(r, 0.92, 1.05)) * sm(YY, ey + 0.42 * e, ey + 0.58 * e)


def sourcils_pleins(i):
    cx, ey, e = rep(i)
    m = np.zeros((512, 512), np.float32)
    for sg in (-1, 1):
        r = np.sqrt(((XX - (cx + sg * 0.5 * e)) / (0.5 * e)) ** 2 + ((YY - (ey - 0.36 * e)) / (0.22 * e)) ** 2)
        m = np.maximum(m, 1 - sm(r, 0.8, 1.0))
    return m


def zone_coupe(i, o, v):
    """Zone de la coupe courte (hommes) ; rend aussi s'il faut reprendre les sourcils (mèche devant)."""
    cx, ey, e = rep(i)
    haut = 1 - sm(YY, ey - 0.30 * e, ey - 0.12 * e)
    lo0 = lum(flou(o, 1.2))
    ref0 = np.median(lo0[(np.abs(XX - cx) < 0.3 * e) & (YY > ey - 0.3 * e) & (YY < ey + 0.3 * e)])
    bande = (np.abs(np.abs(XX - cx) - 0.82 * e) < 0.1 * e) & (YY > ey - 0.6 * e) & (YY < ey - 0.3 * e)
    meche = float((lo0[bande] < ref0 - 50).mean()) > 0.5
    if not meche:
        lo, lv = lum(flou(o, 1.2)), lum(flou(v, 1.2))
        ref = np.median(lo[(np.abs(XX - cx) < 0.3 * e) & (YY > ey - 0.75 * e) & (YY < ey - 0.55 * e)])
        for sg in (-1, 1):
            r = np.sqrt(((XX - (cx + sg * 0.45 * e)) / (0.36 * e)) ** 2 + ((YY - (ey - 0.36 * e)) / (0.16 * e)) ** 2)
            ellipse = (1 - sm(r, 0.95, 1.3)) * (1 - sm(np.abs(XX - cx), 0.70 * e, 0.80 * e))
            ellipse = ellipse * np.clip(flou(sm(ref - lo, 30, 60) * sm(ref - lv, 30, 60), 2.0) * 2.0, 0, 1)
            haut = haut * (1 - ellipse)
    cotes = (1 - sm(YY, ey + 1.0 * e, ey + 1.25 * e)) * sm(np.abs(XX - cx), 0.92 * e, 1.02 * e)
    tempes = (1 - sm(YY, ey + 0.05 * e, ey + 0.2 * e)) * sm(np.abs(XX - cx), 0.74 * e, 0.86 * e)
    return np.maximum(haut, np.maximum(cotes, tempes)), meche


def zone_cheveux(i):
    """Là où la couleur des cheveux peut changer ; femmes : cheveux longs jusqu'en bas de l'image, cou écarté."""
    cx, ey, e = rep(i)
    if i[0] == 'f':
        cou = (1 - sm(np.abs(XX - cx), 0.5 * e, 0.65 * e)) * sm(YY, ey + 1.3 * e, ey + 1.5 * e)
        tete = (1 - sm(np.abs(XX - cx), 1.9 * e, 2.1 * e)) * (1 - cou)
    else:
        tete = (1 - sm(np.abs(XX - cx), 1.6 * e, 1.8 * e)) * (1 - sm(YY, ey + 1.1 * e, ey + 1.35 * e))
    visage = ell(cx, ey + 0.55 * e, 0.66 * e, 1.02 * e)
    barbe = zone_bas(i) if i[0] == 'h' else 0  # la barbe a son propre réglage
    return np.clip(tete * (1 - visage) * (1 - barbe), 0, 1)


def plein_casquette(i):
    cx, ey, e = rep(i)
    return (1 - sm(YY, ey - 0.32 * e, ey - 0.18 * e)) * (1 - sm(np.abs(XX - cx), 1.35 * e, 1.6 * e))


def masque_variante(quoi, i, o, v):
    cx, ey, e = rep(i)
    if quoi == 'coupe' and i[0] == 'h':
        z, meche = zone_coupe(i, o, v)
        return masque_zone(o, v, z, plein=sourcils_pleins(i) if meche else None)
    if quoi == 'coupe':  # carré
        tete = 1 - sm(np.abs(XX - cx), 1.9 * e, 2.1 * e)
        visage = ell(cx, ey + 0.55 * e, 0.66 * e, 1.02 * e)
        cou = (1 - sm(np.abs(XX - cx), 0.5 * e, 0.65 * e)) * sm(YY, ey + 1.3 * e, ey + 1.5 * e)
        bas = sm(YY, ey + 1.25 * e, ey + 1.45 * e) * sm(np.abs(XX - cx), 0.62 * e, 0.75 * e) * (1 - sm(np.abs(XX - cx), 1.9 * e, 2.1 * e))
        return masque_zone(o, v, np.clip(tete * (1 - visage) * (1 - cou), 0, 1), seuil=(7, 16), gross=5, plein=bas)
    if quoi in ('moustache', 'bouc'):
        return masque_zone(o, v, zone_bas(i))
    if quoi in ('blonds', 'gris'):
        # sous le menton, seuils plus hauts : le col redessiné par l'image ne doit pas passer pour des cheveux
        bas = sm(YY, ey + 1.1 * e, ey + 1.5 * e) if i[0] == 'f' else 0
        return masque_zone(o, v, zone_cheveux(i), seuil=(7 + 7 * bas, 16 + 14 * bas), gross=5)
    if quoi == 'barbe_grise':
        return masque_zone(o, v, zone_bas(i), seuil=(6, 14), gross=4)
    if quoi in ('yeux_bleus', 'yeux_verts'):
        lx, ly, rx, ry = YEUX[i][:4]
        zone = np.maximum(ell(lx, ly, 0.2 * e, 0.13 * e), ell(rx, ry, 0.2 * e, 0.13 * e))
        plein = np.maximum(ell(lx, ly, 0.12 * e, 0.085 * e), ell(rx, ry, 0.12 * e, 0.085 * e))
        return masque_zone(o, v, zone, seuil=(4, 10), gross=1, plein=plein)
    if quoi == 'casquette':
        zone = (1 - sm(np.abs(XX - cx), 1.55 * e, 1.8 * e)) * (1 - sm(YY, ey + 1.2 * e, ey + 1.45 * e)) * (1 - ell(cx, ey + 0.75 * e, 0.62 * e, 0.85 * e))
        return masque_zone(o, v, zone, seuil=(8, 18), gross=4, plein=plein_casquette(i))
    if quoi == 'micro':
        # l'image pose l'écouteur à droite ou à gauche : on garde le côté qui a réellement changé
        def cote(x):
            return (sm(x, cx - 0.55 * e, cx - 0.4 * e) * sm(YY, ey - 0.3 * e, ey - 0.15 * e) * (1 - sm(YY, ey + 1.65 * e, ey + 1.8 * e))
                    * (1 - sm(x, cx + 1.35 * e, cx + 1.5 * e)))
        d = np.sqrt(((flou(v, 1.5) - flou(o, 1.5)) ** 2).sum(-1))
        oreille = (np.abs(YY - (ey + 0.3 * e)) < 0.35 * e) & (np.abs(np.abs(XX - cx) - 0.95 * e) < 0.3 * e)
        gauche = (d[oreille & (XX < cx)] > 40).sum() > (d[oreille & (XX > cx)] > 40).sum()
        return masque_zone(o, v, cote(2 * cx - XX) if gauche else cote(XX), seuil=(12, 26), gross=2)
    raise KeyError(quoi)


# ------------------------------------------------------------------ rasé de près et crâne tondu (tête de base)
def peau_accordee(o, b, i):
    cx, ey, e = rep(i)
    dans = lambda x0, y0, rx, ry: ((XX - x0) / rx) ** 2 + ((YY - y0) / ry) ** 2 < 1
    ref = (dans(cx, ey + 0.35 * e, 0.14 * e, 0.35 * e) | dans(cx - 0.55 * e, ey + 0.42 * e, 0.22 * e, 0.14 * e)
           | dans(cx + 0.55 * e, ey + 0.42 * e, 0.22 * e, 0.14 * e))
    gain = np.median(o[ref], 0) / np.median(b[ref], 0)
    fondb = np.median(b[20:150, 6:40].reshape(-1, 3), 0)
    peau = nd.gaussian_filter((np.sqrt(((b - fondb) ** 2).sum(-1)) > 18).astype(np.float32), 1.0)[..., None]
    return np.clip(b * (1 + (gain - 1) * peau), 0, 255)


def fond_modele(a):
    """Le fond uni de la photo, reconstruit derrière la tête (dégradé lent + grain)."""
    l = np.zeros((512, 512), bool)
    l[:300, :36] = True
    l[:300, -36:] = True
    yy, xx = YY / 512, XX / 512
    X = np.stack([np.ones_like(xx), xx, yy, xx * yy, xx * xx], -1)
    f = np.stack([X @ np.linalg.lstsq(X[l], a[..., k][l], rcond=None)[0] for k in range(3)], -1)
    vrai = nd.binary_erosion(np.sqrt(((nd.gaussian_filter(a, (1, 1, 0)) - f) ** 2).sum(-1)) < 9, iterations=3)
    w = nd.gaussian_filter(vrai.astype(np.float32), 22)
    d = np.stack([nd.gaussian_filter((a[..., k] - f[..., k]) * vrai, 22) for k in range(3)], -1) / (w[..., None] + 1e-4)
    f = f + np.clip(d, -8, 8)
    res = (a - f)[20:150, 4:34]
    res = res - res.mean((0, 1))
    br = nd.gaussian_filter(np.random.default_rng(7).standard_normal((512, 512)), 0.9)
    br /= br.std()
    return f + br[..., None] * float((res @ LUM).std())


def tondu(o, b, i):
    """Haut de la tête rasée, avec le fond de la photo autour : rend (image, masque)."""
    cx, ey, e = rep(i)
    F = fond_modele(o)
    fm = np.median(o[20:150, 6:40].reshape(-1, 3), 0)
    k = sm(np.sqrt(((F - fm) ** 2).sum(-1)), 10, 18)[..., None]
    F = F * (1 - k) + fm * k
    fondb = np.median(b[20:150, 6:40].reshape(-1, 3), 0)
    sil = nd.binary_fill_holes(nd.binary_opening(np.sqrt(((nd.gaussian_filter(b, (0.8, 0.8, 0)) - fondb) ** 2).sum(-1)) > 14, iterations=2))
    lb, _ = nd.label(sil)
    sil = lb == 1 + np.argmax(np.bincount(lb.ravel())[1:])
    sil = (nd.gaussian_filter(sil.astype(np.float32), 0.8) * sm(YY, 3, 7))[..., None]
    tete = F + (b - F) * sil
    m = np.maximum(1 - sm(YY, ey - 0.42 * e, ey - 0.24 * e),
                   (1 - sm(YY, ey + 0.75 * e, ey + 0.95 * e)) * sm(np.abs(XX - cx), 0.9 * e, 1.04 * e))
    return np.clip(tete, 0, 255), m


def masque_rase(o, b, i):
    """Bas du visage : ce qui est peau sur la tête rasée, jusque sous la mâchoire ; jamais sur le vêtement."""
    cx, ey, e = rep(i)
    fondb = np.median(b[20:150, 6:40].reshape(-1, 3), 0)
    ref = ell(cx, ey + 0.35 * e, 0.14 * e, 0.3 * e, 0.99, 1.01) > 0.5
    peau = np.median(b[ref], 0)
    bas = 1 - sm(((np.abs(XX - cx) / (1.17 * e)) ** 4 + (np.abs(YY - (ey + 1.4 * e)) / (1.35 * e)) ** 4) ** 0.25, 0.94, 1.06)
    bas = bas * sm(YY, ey + 0.32 * e, ey + 0.55 * e)
    chroma = lambda a: a / (a.sum(-1, keepdims=True) + 30)

    def peau_de(im):
        g = nd.gaussian_filter(im, (1.5, 1.5, 0))
        d = np.sqrt(((chroma(g) - chroma(peau[None, None])) ** 2).sum(-1))
        return (1 - sm(d, 0.075, 0.11)) * sm(lum(g), 0.35 * lum(peau), 0.55 * lum(peau))

    fondo = np.median(o[20:150, 6:40].reshape(-1, 3), 0)
    go = nd.gaussian_filter(o, (0.8, 0.8, 0))
    pas_fond = np.sqrt(((go - fondo) ** 2).sum(-1)) > 10
    h = (peau_de(o) < 0.5) & pas_fond & (YY > ey + 1.5 * e) & ~(((XX - cx) / (0.8 * e)) ** 2 + ((YY - (ey + 1.3 * e)) / (0.75 * e)) ** 2 < 1)
    h = nd.binary_opening(h, iterations=1)
    lab, _ = nd.label(h)
    bords = np.unique(np.concatenate([lab[-1], lab[int(ey + 2.2 * e):, 0], lab[int(ey + 2.2 * e):, -1]]))
    habit = np.isin(lab, bords[bords > 0])
    habit = nd.binary_fill_holes(nd.binary_closing(habit, iterations=4)) | habit
    habit = nd.gaussian_filter(nd.binary_dilation(habit, iterations=2).astype(np.float32), 1.2)
    zc = sm(YY, ey + 1.35 * e, ey + 1.6 * e)
    manque = nd.gaussian_filter(peau_de(o) * (1 - sm(np.sqrt(((b - fondb) ** 2).sum(-1)), 14, 26)), 2.0)
    bas = bas * (1 - zc * np.clip(manque * 1.6, 0, 1))
    bas = bas * (1 - np.clip(habit * 1.3, 0, 1))
    bas = bas * (1 - sm(YY, ey + 2.4 * e, ey + 2.7 * e))
    return np.clip(bas * nd.gaussian_filter(nd.binary_dilation(pas_fond, iterations=2).astype(np.float32), 1.5), 0, 1)


# ------------------------------------------------------------------ survêtement
def masque_tenue(a, i):
    _, ey, e = rep(i)
    r, g, b = [nd.gaussian_filter(a[..., k], 0.7) for k in range(3)]
    bas = np.zeros((512, 512))
    bas[int(ey + 1.25 * e):] = 1
    coin = np.concatenate([a[470:505, 40:150].reshape(-1, 3), a[470:505, 362:470].reshape(-1, 3)])
    c = np.median(coin, 0)
    if c[2] - c[0] > 8 and c[2] > c[1] + 6:
        famille, score = 'marine', sm(b - r, 0, 8)
    elif c[1] - c[0] > 6:
        famille, score = 'vert', sm(g - r, 0, 7)
    else:
        famille, score = 'noir', sm(-(r - b), -13, -6) * sm(-(r + g + b) / 3, -85, -60)
    m = score * bas
    dur = m > 0.5
    lab, n = nd.label(dur)
    if n:
        t = nd.sum(dur, lab, range(1, n + 1))
        keep = np.isin(lab, [k + 1 for k in range(n) if t[k] > 1500])
        keep = nd.binary_closing(keep, iterations=2)
        derniere = np.arange(512)[:, None] >= 511
        keep = nd.binary_fill_holes(keep | derniere) & ~derniere | keep
        m = np.maximum(m * nd.binary_dilation(keep, iterations=2), nd.binary_erosion(keep, iterations=1).astype(float))
    return famille, np.clip(nd.gaussian_filter(m, 0.6), 0, 1).astype(np.float32)


def table_tenue(a, m, couleur):
    """Table de 256 entrées (R, G, B, part d'origine) indexée par la luminance : la teinture du survêtement."""
    cible = np.array(COULEURS_TENUE[couleur], np.float32)
    ref = float(np.median(lum(a)[m > 0.9]))
    r = np.arange(256, dtype=np.float32) / ref
    clair = float(np.clip((float(cible @ LUM) - 70) / 60, 0, 1))
    rgb_ = np.clip(cible[None] * (r[:, None] ** (0.85 - 0.35 * clair)), 0, 255)
    z = np.clip((r - 1.9) / 0.8, 0, 1)  # reflets métal de la fermeture
    return np.concatenate([np.round(rgb_), np.round(z * 255)[:, None]], 1).astype(np.uint8)


# ------------------------------------------------------------------ teinte calculée (cheveux ou poils d'une couche posée)
def ycc(a):
    y = lum(a)
    return y, (a[..., 2] - y) * 0.564, (a[..., 0] - y) * 0.713


def rgb(y, cb, cr):
    r = y + cr / 0.713
    b = y + cb / 0.564
    return np.stack([r, (y - .299 * r - .114 * b) / .587, b], -1)


def pas_peau_ni_fond(i, a, o):
    cx, ey, e = rep(i)
    y, cb, cr = ycc(flou(a, 1.2))
    yo, cbo, cro = ycc(flou(o, 1.2))
    joues = np.maximum(ell(cx - 0.42 * e, ey + 0.55 * e, 0.12 * e, 0.1 * e), ell(cx + 0.42 * e, ey + 0.55 * e, 0.12 * e, 0.1 * e)) > 0.9
    ys, bs, rs = np.median(yo[joues]), np.median(cbo[joues]), np.median(cro[joues])
    l = lum(a)
    tex = np.sqrt(np.clip(flou(l * l, 2) - flou(l, 2) ** 2, 0, None))
    lisse = lambda m: nd.gaussian_filter1d(m, 6, axis=0, mode='nearest', truncate=3.0)
    gauche, droite = lisse(np.median(o[:, 4:40], 1)), lisse(np.median(o[:, -40:-4], 1))
    t = np.linspace(0, 1, 512, dtype=np.float32)[None, :, None]
    F = gauche[:, None, :] * (1 - t) + droite[:, None, :] * t
    ok = (np.sqrt(((flou(a, 2.0) - F) ** 2).sum(-1)) < 10) & (tex < 5)
    bord = np.zeros_like(ok)
    bord[:, :3] = bord[:, -3:] = True
    bord[:3] = True
    fond = nd.binary_propagation(ok & bord, mask=ok)  # le fond relié aux bords
    p_fond = flou(fond.astype(np.float32), 1.0)
    p_peau = (1 - sm(np.sqrt((cb - bs) ** 2 + (cr - rs) ** 2), 7, 16)) * sm(y, ys - 95, ys - 65)
    return np.clip(flou((1 - p_fond) * (1 - p_peau), 1.0), 0, 1)


def zone_teinte_cheveux(i):
    cx, ey, e = rep(i)
    oreilles = sm(YY, ey - 0.05 * e, ey + 0.1 * e) * sm(np.abs(XX - cx), 0.86 * e, 0.95 * e)
    bande = sm(YY, ey - 0.5 * e, ey - 0.38 * e) * (1 - sm(YY, ey + 0.3 * e, ey + 0.4 * e)) * (1 - sm(np.abs(XX - cx), 0.8 * e, 0.9 * e))
    return zone_cheveux(i) * (1 - sourcils_pleins(i)) * (1 - oreilles) * (1 - bande)


def masque_poils(v, i):
    cx, ey, e = rep(i)
    zone = 1 - sm(np.sqrt(((XX - cx) / (0.62 * e)) ** 2 + ((YY - (ey + 0.9 * e)) / (0.26 * e)) ** 2), 0.85, 1.1)
    for x0, y0, rx, ry in ((cx, ey + 1.42 * e, 0.42 * e, 0.34 * e), (cx - 0.42 * e, ey + 1.12 * e, 0.14 * e, 0.34 * e),
                           (cx + 0.42 * e, ey + 1.12 * e, 0.14 * e, 0.34 * e)):
        zone = np.maximum(zone, 1 - sm(np.sqrt(((XX - x0) / rx) ** 2 + ((YY - y0) / ry) ** 2), 0.85, 1.1))
    l = lum(flou(v, 1.0))
    ref = np.median(l[(np.abs(XX - cx) < 0.9 * e) & (np.abs(XX - cx) > 0.55 * e) & (YY > ey + 0.55 * e) & (YY < ey + 0.8 * e)])
    return flou(np.clip(flou(sm(ref - l, 8, 28) * zone, 2.0) * 1.6, 0, 1), 1.2)


def teinte_calculee(base, masque, cible, masque_cible):
    """Paramètres du transfert de teinte : luminance appariée par quantiles, chrominance de la cible
    (+ la moitié de la variation d'origine). None si trop peu de pixels."""
    y, cb, cr = ycc(base)
    yt, cbt, crt = ycc(cible)
    s, t = masque > 0.6, masque_cible > 0.6
    if s.sum() < 200 or t.sum() < 200:
        return None
    qs = np.linspace(0, 100, 257)
    a, b = np.percentile(y[s], qs), np.percentile(yt[t], qs)
    lut = np.clip(np.round(np.interp(np.arange(256), a, b)), 0, 255).astype(np.uint8)
    return {'lut': lut, 'cbt': float(cbt[t].mean()), 'cbs': float(cb[s].mean()), 'crt': float(crt[t].mean()), 'crs': float(cr[s].mean())}


def appliquer_teinte(base, masque, p):
    y, cb, cr = ycc(base)
    yn = p['lut'][np.clip(np.round(y), 0, 255).astype(int)].astype(np.float32)
    out = np.clip(rgb(yn, p['cbt'] + (cb - p['cbs']) * 0.5, p['crt'] + (cr - p['crs']) * 0.5), 0, 255)
    return base * (1 - masque[..., None]) + out * masque[..., None]


def appliquer_table(base, masque, table):
    t = table[np.clip(np.round(lum(base)), 0, 255).astype(int)].astype(np.float32)
    z = t[..., 3:4] / 255.0
    out = t[..., :3] * (1 - z) + base * z
    return base * (1 - masque[..., None]) + out * masque[..., None]
