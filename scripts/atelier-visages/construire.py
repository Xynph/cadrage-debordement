# Atelier du visage du manager : fabrique les calques que le jeu superpose (native/godot/art/managers/atelier/).
# Un fichier par visage, jamais une image par combinaison ; le jeu compose (ui/visage_atelier.gd).
#
# usage : python construire.py --images <dossier des planches « base/ » et « variantes/ »> --planches <planches d'origine>
#                              [--travail <dossier>] [--visages h05 f12 ...] [--processus 6]
# Les images sources (grilles 3 x 2 de portraits inventés) sont hors du dépôt ; les portraits d'origine sont ceux de la banque.
# « carre-masque-NN » : le carré refait avec les cheveux teints en bleu, qui dit exactement où sont les cheveux (femmes).
# Une option qui rend mal sur un visage est retirée de ce visage dans exclusions.json.
import argparse
import base64
import io
import json
import os
import struct
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image
from scipy import ndimage as nd

import noyau as N

RACINE = os.path.dirname(os.path.dirname(N.ICI))
BANQUE = os.path.join(RACINE, 'native', 'godot', 'art', 'managers')
SORTIE = os.path.join(BANQUE, 'atelier')
# calque -> nom de la variante (le carré remplace la coupe courte chez les femmes)
VARIANTES = {'coupe': 'coupe-courte', 'moustache': 'moustache', 'bouc': 'bouc', 'blonds': 'cheveux-blonds', 'gris': 'cheveux-gris',
             'barbe_grise': 'barbe-grise', 'yeux_bleus': 'yeux-bleus', 'yeux_verts': 'yeux-verts', 'casquette': 'casquette',
             'micro': 'casque-micro'}
HOMMES_SEULS = ('moustache', 'bouc', 'barbe_grise')
LUNETTES_PIECE = {'mx': 114.0, 'my': 26.0, 'ed': 98.0}  # repères dans lunettes.png


def exclusions():
    chemin = os.path.join(N.ICI, 'exclusions.json')
    return json.load(open(chemin, encoding='utf-8')) if os.path.exists(chemin) else {}


def portrait(i):
    return N.charger(os.path.join(BANQUE, f'manager-{i}.webp'))


def grille(chemin):
    im = Image.open(chemin).convert('RGB')
    if im.size != (1536, 1024):
        im = im.resize((1536, 1024), Image.LANCZOS)
    return np.asarray(im, np.float32)


def case(g, k):
    return g[(k // 3) * 512:(k // 3 + 1) * 512, (k % 3) * 512:(k % 3 + 1) * 512]


def trouver(dossier, nom):
    for ext in ('png', 'webp'):
        p = os.path.join(dossier, f'{nom}.{ext}')
        if os.path.exists(p):
            return p
    return None


def carte_des_planches(planches):
    """visage -> (planche, case), d'après les grilles d'origine ; la première planche gagne (f01, f02 : la 01)."""
    origine = {i: portrait(i) for i in N.IDS}
    carte = {}
    for n in range(1, 12):
        g = grille(trouver(planches, f'planche-{n:02d}'))
        for k in range(6):
            c = case(g, k)
            d, i = min((float(np.abs(origine[i][::4, ::4] - c[::4, ::4]).mean()), i) for i in N.IDS)
            if d < 2 and i not in carte:
                carte[i] = (f'{n:02d}', k)
    assert len(carte) == 64, f'visages retrouvés sur les planches : {len(carte)}'
    return carte


# ------------------------------------------------------------------ encodage
def webp(im, **options):
    tampon = io.BytesIO()
    im.save(tampon, 'WEBP', **options)
    return tampon.getvalue()


def boite(masque, seuil=2 / 255):
    ys, xs = np.nonzero(masque > seuil)
    if len(ys) == 0:
        return None
    return int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1


class Paquet:
    def __init__(self):
        self.entete = {'v': 1, 'calques': {}, 'teintes': {}}
        self.blobs = bytearray()

    def _blob(self, octets, x0, y0, x1, y1):
        e = {'x': x0, 'y': y0, 'w': x1 - x0, 'h': y1 - y0, 'o': len(self.blobs), 'n': len(octets)}
        self.blobs += octets
        return e

    def calque(self, nom, image, alpha):
        b = boite(alpha)
        if b is None:
            return False
        x0, y0, x1, y1 = b
        a = np.where(alpha > 2 / 255, alpha, 0)
        rgba = np.dstack([np.clip(np.round(image), 0, 255), np.clip(np.round(a * 255), 0, 255)])[y0:y1, x0:x1].astype(np.uint8)
        self.entete['calques'][nom] = self._blob(webp(Image.fromarray(rgba, 'RGBA'), quality=82, method=6, alpha_quality=90), x0, y0, x1, y1)
        return True

    def teinte(self, nom, masque, **champs):
        b = boite(masque)
        if b is None:
            return False
        x0, y0, x1, y1 = b
        m = (np.clip(np.round(masque / (4 / 255)) * 4 / 255, 0, 1) * 255).astype(np.uint8)[y0:y1, x0:x1]
        e = self._blob(webp(Image.fromarray(np.dstack([m] * 3), 'RGB'), lossless=True, method=6), x0, y0, x1, y1)
        e.update(champs)
        self.entete['teintes'][nom] = e
        return True

    def octets(self):
        entete = json.dumps(self.entete, separators=(',', ':'), sort_keys=True).encode('utf-8')
        return b'RLVA' + struct.pack('<I', len(entete)) + entete + bytes(self.blobs)


# ------------------------------------------------------------------ lecture et composition de référence (aperçus)
class Lecture:
    def __init__(self, octets):
        assert octets[:4] == b'RLVA'
        n = struct.unpack('<I', octets[4:8])[0]
        self.entete = json.loads(octets[8:8 + n])
        self.blobs = octets[8 + n:]

    def image(self, e):
        return np.asarray(Image.open(io.BytesIO(self.blobs[e['o']:e['o'] + e['n']])), np.float32)

    def poser(self, base, nom):
        e = self.entete['calques'].get(nom)
        if e is None:
            return base
        px = self.image(e)
        out = base.copy()
        zone = out[e['y']:e['y'] + e['h'], e['x']:e['x'] + e['w']]
        a = px[..., 3:4] / 255
        zone[:] = zone * (1 - a) + px[..., :3] * a
        return out

    def masque(self, e):
        m = np.zeros((512, 512), np.float32)
        m[e['y']:e['y'] + e['h'], e['x']:e['x'] + e['w']] = self.image(e)[..., 0] / 255
        return m

    def teindre(self, base, nom, couleur=None):
        e = self.entete['teintes'].get(nom)
        if e is None:
            return base
        if couleur is not None:
            table = np.frombuffer(base64.b64decode(e['tables'][couleur]), np.uint8).reshape(256, 4)
            return N.appliquer_table(base, self.masque(e), table)
        p = {'lut': np.frombuffer(base64.b64decode(e['lut']), np.uint8), 'cbt': e['cbt'], 'cbs': e['cbs'], 'crt': e['crt'], 'crs': e['crs']}
        return N.appliquer_teinte(base, self.masque(e), p)

    def composer(self, origine, r):
        """Même ordre que ui/visage_atelier.gd : coupe, couleur, barbe, barbe grise, yeux, tenue, lunettes, casquette, micro."""
        a = origine
        cheveux = r.get('cheveux')
        coupe = cheveux in ('courte', 'carre')
        if coupe:
            a = self.poser(a, 'coupe')
        elif cheveux == 'tondu':
            a = self.poser(a, 'tondu')
        if r.get('teinte'):
            a = self.teindre(a, 't_' + r['teinte']) if coupe else self.poser(a, r['teinte'])
        barbe = r.get('barbe')
        if barbe:
            a = self.poser(a, barbe)
        if r.get('barbeGrise'):
            if barbe == 'moustache':
                a = self.teindre(a, 't_grise_moustache')
            else:
                a = self.poser(a, 'grise_bouc' if barbe == 'bouc' else 'barbe_grise')
        if r.get('yeux'):
            a = self.poser(a, 'yeux_' + r['yeux'])
        if r.get('tenue'):
            nom = 'tenue_coupe' if coupe and 'tenue_coupe' in self.entete['teintes'] else 'tenue'
            a = self.teindre(a, nom, couleur=r['tenue'])
        for cle in ('lunettes', 'casquette', 'micro'):
            if r.get(cle):
                a = self.poser(a, cle)
        return a


# ------------------------------------------------------------------ un visage
def changement(o, r):
    """Nombre de pixels nettement changés : un calque qui ne change presque rien n'est pas proposé."""
    return int((np.sqrt(((N.flou(r, 1.5) - N.flou(o, 1.5)) ** 2).sum(-1)) > 14).sum())


SEUILS = {'coupe': 2500, 'moustache': 250, 'bouc': 400, 'blonds': 1200, 'gris': 900, 'barbe_grise': 350, 'yeux_bleus': 20,
          'yeux_verts': 20, 'casquette': 5000, 'micro': 300}


def un_visage(tache):
    i, carte, images, cache, travail = tache
    o = portrait(i)
    n, k = carte[i]
    paquet = Paquet()
    lx, ly, rx, ry = N.YEUX[i][:4]
    paquet.entete['yeux'] = [round((lx + rx) / 2), round((ly + ry) / 2)]  # cadrage des vignettes
    mesures, alignements, caches = {}, {}, []
    ex = set(exclusions().get(i, []))
    couches = {}  # nom -> (variante recalée et raccordée, masque)

    for quoi, nom in VARIANTES.items():
        if i[0] == 'f':
            if quoi in HOMMES_SEULS:
                continue
            if quoi == 'coupe':
                nom = 'carre'
        chemin = trouver(os.path.join(images, 'variantes'), f'{nom}-{n}')
        if chemin is None:
            caches.append(f'{quoi} : image absente')
            continue
        v = case(grille(chemin), k)
        cle = f'{quoi}_{i}'
        taille = os.path.getsize(chemin)
        if cle in cache and cache[cle]['taille'] == taille:
            p = cache[cle]['p']
            score = cache[cle]['score']
        else:
            p, score = N.aligner(o, v, i, quoi)
        alignements[cle] = {'p': p, 'score': score, 'taille': taille}
        cx, ey, _ = N.rep(i)
        va = N.warp(v, p[0], p[1], p[2], cx, ey, p[3])
        m = N.masque_variante(quoi, i, o, va)
        va = np.clip(va + N.correction(o, va, m), 0, 255)
        couches[quoi] = (va, m)
        mesures[quoi] = {'recalage': round(score, 3), 'pixels': changement(o, o * (1 - m[..., None]) + va * m[..., None])}

    # tête de base (rasé de près, crâne tondu) : grilles « base » dans l'ordre f01 … h32
    rang = N.IDS.index(i)
    base_chemin = trouver(os.path.join(images, 'base'), f'base-{rang // 6 + 1:02d}')
    cache_base = os.path.join(travail, 'bases', f'{i}.png')
    if os.path.exists(cache_base):
        b = N.charger(cache_base)
    else:
        b = N.aligner_base(o, case(grille(base_chemin), rang % 6), i)
        Image.fromarray(b.astype(np.uint8)).save(cache_base)
    b = N.peau_accordee(o, b, i)

    def proposer(quoi):
        if quoi in ex:
            return False
        if quoi in couches and mesures[quoi]['pixels'] < SEUILS[quoi]:
            caches.append(f"{quoi} : presque rien ne change ({mesures[quoi]['pixels']} px)")
            return False
        return True

    for quoi, (va, m) in couches.items():
        if proposer(quoi):
            paquet.calque(quoi, va, m)
    if proposer('tondu'):
        tete, m = N.tondu(o, b, i)
        paquet.calque('tondu', tete, m)
        mesures['tondu'] = {'pixels': changement(o, o * (1 - m[..., None]) + tete * m[..., None])}
    if i[0] == 'h' and proposer('rase'):
        m = N.masque_rase(o, b, i)
        mesures['rase'] = {'pixels': changement(o, o * (1 - m[..., None]) + b * m[..., None])}
        if mesures['rase']['pixels'] >= 500:
            paquet.calque('rase', b, m)
        else:
            caches.append(f"rase : pas de barbe ({mesures['rase']['pixels']} px)")

    if i not in N.LUNETTES_ORIGINE and proposer('lunettes'):
        lx, ly, rx, ry = N.YEUX[i][:4]
        s = float(np.clip((rx - lx) / LUNETTES_PIECE['ed'], 0.92, 1.08))
        piece = Image.open(os.path.join(N.ICI, 'lunettes.png')).convert('RGBA')
        px = piece.transform((512, 512), Image.AFFINE, (1 / s, 0, LUNETTES_PIECE['mx'] - (lx + rx) / 2 / s,
                                                         0, 1 / s, LUNETTES_PIECE['my'] - (ly + ry) / 2 / s), Image.BICUBIC)
        px = np.asarray(px, np.float32)
        paquet.calque('lunettes', px[..., :3], px[..., 3] / 255)

    presents = paquet.entete['calques']
    avec = lambda base, quoi: base * (1 - couches[quoi][1][..., None]) + couches[quoi][0] * couches[quoi][1][..., None]

    # teinte calculée : couleur de cheveux sur la coupe posée
    cheveux = None  # femmes : où sont exactement les cheveux du carré (image « carre-masque », cheveux teints en bleu)
    if 'coupe' in presents:
        coupee = avec(o, 'coupe')
        if i[0] == 'f':
            q = alignements[f'coupe_{i}']['p']
            cx, ey, _ = N.rep(i)
            bleue = N.warp(case(grille(trouver(os.path.join(images, 'variantes'), f'carre-masque-{n}')), k), q[0], q[1], q[2], cx, ey, q[3])
            cheveux = N.sm(N.ycc(N.flou(bleue, 1.0))[1] - N.ycc(N.flou(coupee, 1.0))[1], 8, 22).astype(np.float32)
        for couleur in ('blonds', 'gris'):
            if couleur not in presents or f't_{couleur}' in ex:
                continue
            va, mc = couches[couleur]
            zone = N.zone_teinte_cheveux(i)
            permis = np.clip(np.maximum(N.grossir(mc, 3), couches['coupe'][1]), 0, 1)
            h = N.pas_peau_ni_fond(i, coupee, o) * zone * permis if cheveux is None else cheveux * (1 - N.sourcils_pleins(i))
            h = h.astype(np.float32)
            hc = mc * N.pas_peau_ni_fond(i, va, o) * zone
            p = N.teinte_calculee(coupee, h, va, hc)
            if p:
                paquet.teinte(f't_{couleur}', h, lut=base64.b64encode(p['lut'].tobytes()).decode(),
                              cbt=p['cbt'], cbs=p['cbs'], crt=p['crt'], crs=p['crs'])
    # barbe grise sur la moustache ou le bouc
    if 'barbe_grise' in presents:
        va, mc = couches['barbe_grise']
        for style in ('moustache', 'bouc'):
            if style not in presents or f't_grise_{style}' in ex:
                continue
            posee = avec(o, style)
            _, _, crb = N.ycc(N.flou(posee, 1.5))
            cx, ey, e = N.rep(i)
            joue = N.ell(cx - 0.45 * e, ey + 0.55 * e, 0.12 * e, 0.1 * e) > 0.9
            levres = N.sm(crb - np.median(crb[joue]), 3, 8)
            permis = np.clip(np.maximum(N.grossir(mc, 3), couches[style][1]), 0, 1)
            h = N.masque_poils(posee, i) * permis * (1 - levres)
            if style == 'moustache':  # ni la lèvre du bas ni le menton : la barbe d'origine n'y est plus
                bas = N.sm(N.YY, ey + 0.96 * e, ey + 1.06 * e) * (1 - N.sm(np.abs(N.XX - cx), 0.28 * e, 0.38 * e))
                h = (h * (1 - bas) * (1 - N.sm(N.YY, ey + 1.16 * e, ey + 1.28 * e))).astype(np.float32)
            d = np.sqrt(((N.flou(va, 1) - N.flou(o, 1)) ** 2).sum(-1))
            p = N.teinte_calculee(posee, h, va, mc * (d > 25))
            if p and style == 'bouc':
                # là où le bouc garde la barbe d'origine, la photo grise est plus nette qu'une teinte calculée
                grisee = o * (1 - mc[..., None]) + va * mc[..., None]
                d = np.sqrt(((N.flou(posee, 1.5) - N.flou(o, 1.5)) ** 2).sum(-1))
                w = (N.flou(1 - N.sm(N.flou(d, 4.0), 12, 24), 1.5) * N.zone_bas(i) * (1 - N.sm(np.abs(N.XX - cx), 0.55 * e, 0.68 * e))).astype(np.float32)
                image = N.appliquer_teinte(posee, h, p) * (1 - w[..., None]) + grisee * w[..., None]
                paquet.calque('grise_bouc', image, np.maximum(h, w * N.grossir(mc, 2)).astype(np.float32))
            elif p:
                paquet.teinte(f't_grise_{style}', h, lut=base64.b64encode(p['lut'].tobytes()).decode(),
                              cbt=p['cbt'], cbs=p['cbs'], crt=p['crt'], crs=p['crs'])
    # couleur du survêtement
    if i in N.SURVETEMENT and 'tenue' not in ex:
        famille, m = N.masque_tenue(o, i)
        # femmes, survêtement noir : tresses et cheveux longs posés dessus (repérés par l'image blonde) gardent leur
        # couleur ; entre l'oreille et l'épaule, il n'y a que le col
        libre = col = 1
        if i[0] == 'f' and famille == 'noir' and 'blonds' in couches:
            d = np.sqrt(((N.flou(couches['blonds'][0], 1.0) - N.flou(o, 1.0)) ** 2).sum(-1))
            libre = 1 - np.clip(N.flou(N.grossir(N.sm(d, 18, 36) * N.zone_cheveux(i), 1), 1.0), 0, 1)
            cx, ey, e = N.rep(i)
            cote = N.sm(np.abs(N.XX - cx), 0.5 * e, 0.62 * e)
            col = 1 - cote * (1 - N.sm(N.YY, ey + 1.48 * e, ey + 1.66 * e))
            libre = libre * col
            m = (m * libre).astype(np.float32)
        couleurs = [c for c in N.COULEURS_TENUE if c != famille and f'tenue_{c}' not in ex]
        if couleurs:
            tables = {c: base64.b64encode(N.table_tenue(o, m, c).tobytes()).decode() for c in couleurs}
            paquet.teinte('tenue', m, tables=tables)
            if 'coupe' in presents:
                _, m2 = N.masque_tenue(avec(o, 'coupe'), i)
                # avec le carré, la tresse n'est plus là : seuls les cheveux du carré gardent leur couleur
                m2 = (m2 * (libre if cheveux is None else col * (1 - cheveux))).astype(np.float32)
                if int((np.abs(m2 - m) > 0.5).sum()) > 300:
                    paquet.teinte('tenue_coupe', m2, tables=tables)

    octets = paquet.octets()
    with open(os.path.join(SORTIE, f'manager-{i}.atelier'), 'wb') as f:
        f.write(octets)
    return i, mesures, caches, alignements, len(octets)


# ------------------------------------------------------------------ planches de contrôle (hors dépôt)
def apercus(ids, travail):
    from PIL import ImageDraw
    paquets = {i: Lecture(open(os.path.join(SORTIE, f'manager-{i}.atelier'), 'rb').read()) for i in ids}
    origines = {i: portrait(i) for i in ids}
    listes = {}
    simples = [('coupe', {'cheveux': 'courte'}), ('tondu', {'cheveux': 'tondu'}), ('blonds', {'teinte': 'blonds'}), ('gris', {'teinte': 'gris'}),
               ('rase', {'barbe': 'rase'}), ('moustache', {'barbe': 'moustache'}), ('bouc', {'barbe': 'bouc'}), ('barbe_grise', {'barbeGrise': True}),
               ('yeux_bleus', {'yeux': 'bleus'}), ('yeux_verts', {'yeux': 'verts'}), ('lunettes', {'lunettes': True}),
               ('casquette', {'casquette': True}), ('micro', {'micro': True})]
    for cle, r in simples:
        listes[cle] = [(i, r) for i in ids if cle in paquets[i].entete['calques']]
    for c in N.COULEURS_TENUE:
        listes['tenue_' + c] = [(i, {'tenue': c}) for i in ids if c in paquets[i].entete['teintes'].get('tenue', {}).get('tables', {})]
    for c in ('blonds', 'gris'):
        listes['coupe_' + c] = [(i, {'cheveux': 'courte', 'teinte': c}) for i in ids if 't_' + c in paquets[i].entete['teintes']]
    for s in ('moustache', 'bouc'):
        listes['grise_' + s] = [(i, {'barbe': s, 'barbeGrise': True}) for i in ids
                                if 't_grise_' + s in paquets[i].entete['teintes'] or 'grise_' + s in paquets[i].entete['calques']]
    has = lambda i, *c: all(x in paquets[i].entete['calques'] for x in c)
    listes['combo_casquette_coupe'] = [(i, {'cheveux': 'courte', 'casquette': True}) for i in ids if has(i, 'coupe', 'casquette')]
    listes['combo_casquette_tondu'] = [(i, {'cheveux': 'tondu', 'casquette': True}) for i in ids if has(i, 'tondu', 'casquette')]
    listes['combo_tondu_rase'] = [(i, {'cheveux': 'tondu', 'barbe': 'rase'}) for i in ids if has(i, 'tondu', 'rase')]
    listes['combo_tenue_coupe'] = [(i, {'cheveux': 'courte', 'tenue': 'rouge'}) for i in ids
                                   if has(i, 'coupe') and 'rouge' in paquets[i].entete['teintes'].get('tenue', {}).get('tables', {})]
    dossier = os.path.join(travail, 'apercus')
    os.makedirs(dossier, exist_ok=True)
    C = 300
    for cle, liste in listes.items():
        for page in range(0, len(liste), 24):
            lot = liste[page:page + 24]
            planche = Image.new('RGB', (6 * (C * 2 + 8), 4 * (C + 8)), (60, 20, 60))
            d = ImageDraw.Draw(planche)
            for m, (i, r) in enumerate(lot):
                x, y = (m % 6) * (C * 2 + 8), (m // 6) * (C + 8)
                for k, a in enumerate((origines[i], paquets[i].composer(origines[i], r))):
                    planche.paste(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).resize((C, C), Image.LANCZOS), (x + k * C, y))
                d.rectangle((x, y, x + 34, y + 16), fill=(0, 0, 0))
                d.text((x + 4, y + 3), i, fill=(255, 255, 0))
            planche.crop((0, 0, planche.width, ((len(lot) + 5) // 6) * (C + 8))).save(os.path.join(dossier, f'{cle}-{page // 24 + 1}.png'))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--images', required=True)
    ap.add_argument('--planches', required=True)
    ap.add_argument('--travail', required=True)
    ap.add_argument('--visages', nargs='*')
    ap.add_argument('--processus', type=int, default=6)
    ap.add_argument('--sans-apercus', action='store_true')
    a = ap.parse_args()
    os.makedirs(SORTIE, exist_ok=True)
    os.makedirs(os.path.join(a.travail, 'bases'), exist_ok=True)
    ids = a.visages or N.IDS
    carte = carte_des_planches(a.planches)
    chemin_cache = os.path.join(a.travail, 'alignement.json')
    cache = json.load(open(chemin_cache)) if os.path.exists(chemin_cache) else {}
    rapport_chemin = os.path.join(a.travail, 'rapport.json')
    rapport = json.load(open(rapport_chemin, encoding='utf-8')) if os.path.exists(rapport_chemin) else {}
    total = 0
    with ProcessPoolExecutor(a.processus) as pool:
        for i, mesures, caches, alignements, poids in pool.map(un_visage, [(i, carte, a.images, cache, a.travail) for i in ids]):
            cache.update(alignements)
            rapport[i] = {'mesures': mesures, 'caches': caches, 'poids': poids}
            total += poids
            json.dump(cache, open(chemin_cache, 'w'))
            print(i, poids, '|', ' ; '.join(caches), flush=True)
    json.dump(rapport, open(rapport_chemin, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    print(f'{len(ids)} visages, {total / 1e6:.2f} Mo')
    if not a.sans_apercus:
        apercus(ids, a.travail)


if __name__ == '__main__':
    main()
