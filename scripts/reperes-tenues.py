#!/usr/bin/env python3
"""Repères de tenue des photos des grands moments : qui porte quoi, et dans quel sens.
Pour chaque photo aux tenues neutres : une image (R = numéro de la pièce x 4, V = bord adouci du masque, B = bord élargi pour les tissus foncés) et la liste des pièces
(corps, manches, short, chaussettes) avec leur repère affine. Le shader grand_moment_photo.gdshader y pose le vrai maillot du club.
Usage : python3 scripts/reperes-tenues.py [--essai <dossier>]   (--essai : aperçus à cerceaux et à rayures)
Sortie : native/godot/art/moments/<id>.png et reperes.json. Aucune image nouvelle : tout vient des masques de la banque."""
import json, math, sys, os
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd
RACINE = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'native', 'godot', 'art')
CORPS, MG, MD, SHORT, BAS, FACE = 1, 2, 3, 4, 5, 6


def corps(cx, haut, l, h, ang=0, poly=None, genre=CORPS, cambre=.03):
    a = math.radians(ang)
    c, s = math.cos(a), math.sin(a)
    o = (cx - l / 2 * c, haut - l / 2 * s)
    x = (l * c, l * s)
    y = (-h * s, h * c)
    if poly is None:
        m = .12 if genre in (CORPS, FACE) else .25 if genre == BAS else .07
        p = lambda u, v: (o[0] + x[0] * u + y[0] * v, o[1] + x[1] * u + y[1] * v)
        poly = [p(-m, -.06), p(1 + m, -.06), p(1 + m, 1.03), p(-m, 1.03)]
    return dict(genre=genre, o=o, x=x, y=y, poly=poly, cambre=cambre)


def manche(a, b, l, cote, poly=None):
    """De l'épaule `a` au poignet `b` (axe), large de `l` ; `cote` : MG à gauche de l'image, MD à droite."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    n = math.hypot(dx, dy)
    ux, uy = dx / n, dy / n
    # En travers : du dehors vers le corps.
    tx, ty = (uy, -ux) if cote == MG else (-uy, ux)
    o = (a[0] - tx * l / 2, a[1] - ty * l / 2)
    if poly is None:
        e = .62
        poly = [(a[0] - tx * l * e, a[1] - ty * l * e), (a[0] + tx * l * e, a[1] + ty * l * e),
                (b[0] + tx * l * e + ux * 14, b[1] + ty * l * e + uy * 14), (b[0] - tx * l * e + ux * 14, b[1] - ty * l * e + uy * 14)]
    return dict(genre=cote, o=o, x=(tx * l, ty * l), y=(dx, dy), poly=poly, cambre=0)


def bas(x0, y0, x1, y1, l):
    a = math.degrees(math.atan2(-(x1 - x0), y1 - y0))
    return corps(x0, y0, l, math.hypot(x1 - x0, y1 - y0), a, genre=BAS, cambre=.02)


def short(cx, haut, l, h, ang=0):
    return corps(cx, haut, l, h, ang, genre=SHORT)


P = {
    # La coupe : du fond vers l'avant.
    'resultat-titre-trophee-leve': [
        # Chaque contour suit l'épaule visible : un bord droit posé sur le voisin casserait ses cerceaux.
        corps(1735, 600, 190, 330, 4, [(1690, 560), (1774, 560), (1774, 887), (1730, 887)]),
        corps(940, 560, 170, 300, 0, [(905, 560), (985, 560), (985, 700), (905, 700)]),
        corps(1500, 555, 190, 320, 0, [(1455, 555), (1545, 555), (1545, 650), (1455, 650)]),
        corps(775, 595, 180, 310, 2, [(680, 560), (805, 580), (810, 760), (675, 760)]),
        manche((735, 620), (712, 565), 50, MG, [(695, 560), (735, 565), (738, 615), (695, 645)]),
        corps(1245, 525, 255, 440, 0, [(1080, 460), (1440, 460), (1440, 740), (1080, 740)]),
        manche((1150, 590), (1125, 475), 84, MG, [(1078, 462), (1174, 462), (1180, 540), (1165, 590), (1098, 640), (1080, 600)]),
        manche((1340, 575), (1400, 480), 70, MD, [(1340, 520), (1375, 465), (1435, 465), (1430, 525), (1340, 560)]),
        corps(590, 592, 240, 420, 6, [(430, 590), (640, 590), (665, 640), (687, 655), (699, 672), (704, 695), (703, 738), (680, 757), (662, 787), (650, 887), (430, 887)]),
        manche((655, 650), (600, 775), 105, MD, [(640, 650), (665, 641), (687, 655), (699, 672), (704, 695), (703, 738), (680, 757), (662, 790), (572, 765), (583, 730), (605, 690)]),
        corps(800, 672, 250, 430, 8, [(790, 672), (800, 660), (900, 665), (900, 887), (620, 887), (620, 840), (655, 820), (666, 790), (680, 757), (700, 743), (720, 722), (740, 713), (777, 700)]),
        corps(1660, 580, 290, 470, 3, [(1497, 641), (1527, 626), (1547, 621), (1577, 627), (1587, 613), (1613, 600), (1677, 585), (1700, 592), (1710, 616), (1743, 622), (1774, 650), (1774, 887), (1480, 887), (1430, 733)]),
        manche((1600, 650), (1520, 700), 120, MG, [(1497, 641), (1527, 626), (1547, 621), (1580, 628), (1602, 680), (1604, 735), (1535, 735), (1480, 690)]),
        corps(1028, 625, 330, 540, 0, [(780, 825), (798, 780), (807, 757), (820, 737), (840, 710), (857, 695), (900, 682), (920, 671), (958, 656), (972, 620), (1075, 620), (1090, 657), (1100, 662),
                                      (1123, 672), (1160, 692), (1190, 706), (1214, 734), (1210, 887), (770, 887)]),
        manche((880, 720), (815, 850), 105, MG, [(780, 825), (798, 780), (807, 757), (820, 737), (840, 710), (862, 693), (874, 740), (870, 800), (864, 880), (765, 850)]),
        manche((1175, 715), (1215, 830), 90, MD, [(1165, 694), (1192, 706), (1216, 735), (1210, 887), (1172, 887), (1177, 760)]),
        corps(1420, 695, 330, 540, 3, [(1186, 835), (1193, 813), (1198, 783), (1203, 757), (1220, 730), (1247, 712), (1280, 704), (1313, 695), (1345, 695), (1400, 720), (1433, 738), (1473, 752), (1530, 755),
                                      (1573, 769), (1600, 783), (1617, 800), (1627, 827), (1647, 863), (1664, 887), (1170, 887)]),
        manche((1290, 750), (1240, 845), 105, MG, [(1186, 835), (1193, 813), (1198, 783), (1203, 757), (1220, 730), (1247, 712), (1285, 703), (1299, 760), (1299, 887), (1175, 855)]),
        manche((1580, 790), (1630, 880), 90, MD, [(1573, 769), (1600, 783), (1617, 800), (1627, 827), (1647, 863), (1664, 887), (1600, 887), (1585, 840)]),
    ],
    'resultat-finale-gagnee': [
        corps(775, 388, 145, 245), manche((705, 430), (685, 492), 52, MG, [(700, 405), (702, 500), (660, 500), (680, 430)]),
        corps(1560, 375, 150, 255, 0, [(1495, 370), (1630, 370), (1645, 630), (1500, 632)]),
        manche((1620, 430), (1645, 488), 48, MD, [(1610, 395), (1665, 490), (1632, 500), (1612, 470)]),
        manche((1510, 405), (1480, 410), 50, MG, [(1462, 385), (1510, 390), (1512, 430), (1462, 430)]),
        corps(1095, 330, 175, 275, 0, [(1010, 325), (1190, 325), (1195, 602), (1010, 602)]),
        manche((1020, 375), (960, 390), 62, MG, [(940, 345), (1030, 345), (1025, 420), (940, 415)]),
        manche((1170, 375), (1200, 385), 62, MD, [(1165, 340), (1225, 350), (1200, 400), (1180, 415), (1165, 410)]),
        corps(915, 405, 150, 235), manche((850, 440), (815, 480), 62, MG, [(850, 405), (850, 500), (795, 480), (800, 440)]),
        manche((985, 430), (1000, 445), 55, MD, [(980, 410), (1020, 415), (1020, 455), (985, 462)]),
        corps(1275, 380, 155, 255), manche((1205, 440), (1175, 475), 62, MG, [(1210, 410), (1205, 500), (1155, 470), (1170, 430)]),
        manche((1350, 440), (1380, 485), 62, MD, [(1342, 415), (1380, 430), (1405, 485), (1350, 510)]),
        corps(1430, 425, 145, 222, 2), manche((1500, 475), (1530, 510), 52, MD, [(1495, 450), (1550, 490), (1515, 525), (1498, 510)]),
        short(762, 620, 140, 100), short(915, 627, 158, 108, 2), short(1098, 597, 190, 128), short(1275, 632, 155, 115),
        short(1435, 645, 162, 112, 2), short(1578, 627, 135, 108),
        bas(700, 803, 705, 960, 56), bas(778, 812, 782, 970, 56), bas(850, 832, 850, 990, 60), bas(967, 827, 967, 985, 56),
        bas(1030, 812, 1030, 970, 58), bas(1148, 814, 1150, 972, 62), bas(1255, 848, 1255, 1000, 58), bas(1322, 846, 1322, 1000, 56),
        bas(1390, 842, 1392, 1000, 56), bas(1495, 838, 1498, 995, 56), bas(1557, 835, 1557, 990, 60), bas(1637, 830, 1640, 985, 54),
    ],
    'resultat-victoire': [
        corps(745, 360, 135, 245, 0, [(640, 355), (790, 355), (790, 605), (640, 605)]),
        manche((755, 400), (745, 445), 55, MD, [(725, 395), (785, 385), (790, 450), (725, 440)]),
        manche((680, 420), (665, 540), 50, MG, [(640, 480), (665, 430), (668, 560), (640, 560)]),
        corps(855, 350, 145, 255, 0, [(780, 345), (905, 345), (900, 612), (765, 612)]),
        corps(1445, 375, 125, 240, 0, [(1390, 370), (1512, 370), (1515, 622), (1390, 622)]),
        corps(1585, 375, 125, 240, 0, [(1505, 370), (1655, 370), (1655, 612), (1505, 612)]),
        manche((1625, 420), (1642, 480), 44, MD, [(1615, 395), (1655, 420), (1652, 480), (1625, 480)]),
        manche((1535, 420), (1515, 550), 40, MG, [(1505, 420), (1540, 405), (1530, 480), (1520, 570), (1500, 560)]),
        corps(1115, 315, 155, 275, 0, [(1030, 312), (1205, 312), (1210, 590), (1030, 590)]),
        manche((1180, 350), (1232, 205), 52, MD, [(1165, 345), (1205, 290), (1215, 195), (1260, 195), (1255, 290), (1215, 375), (1190, 375)]),
        corps(955, 345, 150, 265, 0, [(880, 342), (1035, 342), (1035, 612), (875, 612)]),
        manche((890, 410), (785, 540), 60, MG, [(880, 385), (900, 440), (870, 490), (790, 560), (770, 540), (820, 480), (850, 420)]),
        manche((1020, 430), (1145, 480), 50, MD, [(1012, 400), (1050, 410), (1160, 470), (1130, 500), (1035, 500), (1012, 460)]),
        manche((1075, 358), (925, 365), 46, MG, [(1080, 334), (1080, 395), (1000, 400), (905, 372), (905, 342)]),
        corps(1310, 340, 155, 265, 0, [(1232, 337), (1400, 337), (1405, 612), (1232, 612)]),
        manche((1245, 400), (1230, 455), 58, MG, [(1245, 370), (1262, 480), (1200, 430), (1215, 385)]),
        manche((1390, 400), (1425, 455), 50, MD, [(1385, 375), (1410, 390), (1450, 440), (1400, 472), (1388, 450)]),
        manche((1415, 490), (1315, 545), 44, MG, [(1405, 468), (1432, 490), (1400, 530), (1318, 568), (1312, 528), (1370, 495)]),
        short(700, 602, 125, 100), short(820, 607, 118, 102), short(945, 605, 165, 112), short(1120, 585, 180, 110),
        short(1315, 608, 170, 118), short(1455, 622, 115, 98), short(1583, 608, 135, 100),
        bas(658, 805, 655, 950, 34), bas(688, 812, 685, 965, 58), bas(772, 808, 768, 965, 50), bas(812, 816, 812, 970, 56),
        bas(877, 826, 877, 980, 56), bas(978, 826, 978, 985, 60), bas(1068, 812, 1065, 970, 62), bas(1196, 810, 1200, 970, 58),
        bas(1297, 846, 1297, 1000, 60), bas(1384, 842, 1384, 1000, 58), bas(1450, 816, 1455, 975, 52), bas(1503, 810, 1510, 970, 50),
        bas(1580, 813, 1585, 970, 54), bas(1650, 805, 1658, 960, 46),
    ],
    'resultat-finale-perdue': [
        corps(1000, 155, 140, 235, 0, [(925, 150), (1072, 150), (1072, 392), (915, 392)]),
        manche((925, 200), (908, 268), 50, MG, [(930, 185), (932, 300), (885, 275), (900, 205)]),
        manche((1075, 205), (1088, 285), 48, MD, [(1068, 190), (1110, 285), (1068, 295), (1066, 250)]),
        corps(1235, 234, 98, 165, 0, [(1184, 230), (1290, 230), (1290, 398), (1180, 398)]),
        manche((1186, 265), (1170, 320), 36, MG, [(1190, 250), (1188, 335), (1150, 325), (1162, 270)]),
        manche((1284, 265), (1295, 318), 34, MD, [(1280, 250), (1310, 320), (1282, 325), (1280, 300)]),
        corps(1438, 228, 104, 165, 0, [(1384, 224), (1492, 224), (1494, 394), (1382, 394)]),
        manche((1386, 262), (1368, 314), 36, MG, [(1390, 245), (1388, 330), (1348, 320), (1360, 265)]),
        manche((1490, 262), (1500, 312), 34, MD, [(1487, 245), (1516, 316), (1487, 318), (1485, 290)]),
        short(995, 385, 145, 88), short(1235, 395, 103, 72), short(1438, 392, 108, 72),
        bas(960, 558, 970, 715, 48), bas(1028, 545, 1015, 720, 52), bas(1214, 513, 1222, 640, 34), bas(1256, 522, 1247, 645, 32),
        bas(1416, 516, 1425, 640, 34), bas(1462, 526, 1455, 645, 32),
    ],
    'vestiaire-victoire': [
        corps(745, 258, 100, 275, 0, [(690, 250), (790, 250), (792, 545), (680, 545)], FACE),
        manche((700, 290), (680, 372), 42, MG, [(703, 262), (706, 380), (660, 378), (676, 275)]),
        manche((782, 295), (795, 385), 32, MD, [(775, 268), (812, 372), (812, 392), (785, 392), (778, 340)]),
        corps(995, 302, 58, 192, 0, [(965, 298), (1026, 298), (1026, 500), (960, 500)], FACE),
        manche((968, 325), (958, 380), 26, MG, [(970, 305), (970, 385), (945, 385), (952, 318)]),
        manche((1022, 325), (1032, 378), 20, MD, [(1019, 312), (1042, 378), (1024, 384), (1020, 360)]),
        corps(1624, 328, 64, 130, 0, [(1590, 322), (1658, 322), (1658, 465), (1588, 465)], FACE),
        manche((1595, 345), (1583, 386), 26, MG, [(1597, 330), (1597, 392), (1570, 388), (1580, 340)]),
        manche((1654, 345), (1665, 386), 26, MD, [(1651, 330), (1675, 386), (1653, 392), (1651, 370)]),
        corps(1345, 305, 66, 112, 0, [(1318, 295), (1392, 295), (1392, 420), (1315, 420)]),
        manche((1322, 325), (1314, 352), 24, MG, [(1322, 312), (1322, 362), (1302, 356), (1306, 322)]),
        corps(1498, 305, 66, 112, 0, [(1460, 295), (1534, 295), (1536, 420), (1462, 420)]),
        manche((1528, 325), (1536, 352), 24, MD, [(1524, 312), (1545, 356), (1526, 358)]),
        corps(1423, 281, 76, 128, 0, [(1382, 278), (1466, 278), (1462, 411), (1380, 411)]),
        short(1342, 418, 68, 49), short(1420, 409, 82, 53), short(1499, 417, 72, 53),
        bas(1316, 517, 1318, 600, 24), bas(1347, 518, 1346, 600, 26), bas(1392, 521, 1392, 605, 26), bas(1438, 523, 1436, 600, 26),
        bas(1491, 523, 1492, 595, 26), bas(1527, 523, 1526, 590, 24),
    ],
}


def construire(essai=None):
    banque = json.load(open(os.path.join(RACINE, 'banque', 'banque-images.json')))
    images = {x['id']: x for x in (banque.get('images') if isinstance(banque, dict) else banque)}
    os.makedirs(os.path.join(RACINE, 'moments'), exist_ok=True)
    sortie = {}
    for nom, pieces in P.items():
        masque = np.array(Image.open(os.path.join(RACINE, 'banque', images[nom + '-neutre-masque-nous']['fichier'])).convert('L')) > 127
        photo = np.array(Image.open(os.path.join(RACINE, 'banque', images[nom + '-neutre']['fichier'])).convert('RGB')).astype(int)
        # Bord du tissu : trous d'un pixel bouchés, rentré d'un pixel, puis fondu sur deux à trois.
        masque = nd.binary_closing(masque, iterations=2) | masque
        bord = nd.gaussian_filter(nd.binary_erosion(masque, iterations=1).astype(float), 1.15)
        bord = np.clip(bord * 1.12 - .06, 0, 1)
        if nom == 'vestiaire-victoire':
            # Couture beige du short de gauche : trop colorée pour passer pour du tissu, elle est traitée comme un bord.
            c = np.s_[422:454, 1373:1380]
            bord[c] = np.where(photo[c].mean(2) > 70, np.minimum(np.maximum(bord[c], .9), .92), bord[c])
        large = np.clip(nd.gaussian_filter(nd.binary_dilation(masque, iterations=2).astype(float), .8), 0, 1)
        h, l = masque.shape
        num = Image.new('L', (l, h), 0)
        d = ImageDraw.Draw(num)
        for i, p in enumerate(pieces):
            d.polygon([tuple(map(float, q)) for q in p['poly']], fill=i + 1)
        num = np.array(num)
        # Un pixel de tissu hors de toute pièce prend la plus proche.
        pres = nd.distance_transform_edt((num == 0) | ~masque, return_distances=False, return_indices=True)
        num = np.where(nd.binary_dilation(masque, iterations=5), num[pres[0], pres[1]], 0)
        plans = np.dstack([num * 4, (bord * 255).round().astype(int), (large * 255).round().astype(int)]).astype('uint8')
        Image.fromarray(plans).save(os.path.join(RACINE, 'moments', nom + '.png'), optimize=True)
        sortie[nom] = []
        for p in pieces:
            (a, c), (b, e) = p['x'], p['y']
            det = a * e - b * c
            sortie[nom].append([p['genre'], round(p['o'][0], 1), round(p['o'][1], 1)] + [round(v, 7) for v in (e / det, -b / det, -c / det, a / det)] + [p['cambre']])
        if essai:
            apercu(essai, nom, photo, num, bord, sortie[nom])
    with open(os.path.join(RACINE, 'moments', 'reperes.json'), 'w') as f:
        json.dump(sortie, f, separators=(',', ':'))


def apercu(dossier, nom, photo, num, bord, pieces):
    yy, xx = np.mgrid[0:num.shape[0], 0:num.shape[1]]
    s = np.zeros(num.shape)
    t = np.zeros(num.shape)
    g = np.zeros(num.shape, int)
    for i, p in enumerate(pieces):
        m = num == i + 1
        dx, dy = xx[m] - p[1], yy[m] - p[2]
        s[m] = p[3] * dx + p[4] * dy
        t[m] = p[5] * dx + p[6] * dy
        t[m] -= p[7] * 4 * (.25 - (np.clip(s[m], 0, 1) - .5) ** 2)
        g[m] = p[0]
    lum = photo @ np.array([.299, .587, .114]) / 255
    c1, c2, c3 = np.array([.07, .15, .3]), np.array([.78, .13, .18]), np.array([.95, .94, .88])
    man = (g == MG) | (g == MD)
    vues = []
    for motif in ('cerceaux', 'rayures'):
        q = np.where(man, t * 3, t * 7) if motif == 'cerceaux' else np.where(man, s * 2, s * 7)
        c = np.where((np.floor(q).astype(int) % 2 == 0)[..., None], c1, c2)
        c = np.where((g == SHORT)[..., None], c3, c)
        c = np.where((g == BAS)[..., None], np.where((np.floor(t * 8).astype(int) % 3 == 1)[..., None], c3, c1), c)
        o = (lum / .46)[..., None]
        v = c * np.minimum(o, 1) + np.clip(o - 1, 0, .6) * .25
        vues.append(photo / 255 * (1 - bord[..., None]) + v * bord[..., None])
    gauche = max(0, np.where(bord.max(0) > .5)[0][0] - 20)
    im = np.concatenate([v[:, gauche:] for v in vues], 1)
    Image.fromarray((np.clip(im * 1.25, 0, 1) * 255).astype('uint8')).save(os.path.join(dossier, nom + '.jpg'), quality=88)


if __name__ == '__main__':
    construire(sys.argv[2] if len(sys.argv) > 2 and sys.argv[1] == '--essai' else None)
