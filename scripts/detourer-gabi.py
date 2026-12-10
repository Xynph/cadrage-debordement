#!/usr/bin/env python3
"""Détoure les sept poses de Gabi (1254 x 1254, fond anthracite) et les cadre pour le jeu.

direction-artistique/gabi-net-20261210/pose-NN.png (originaux, inchangés) -> native/godot/guide/assets/gabi/pose-NN.png.
Aucune image n'est générée : le fond relié au bord devient transparent, le liseré de trois pixels est recalculé à
partir de la couleur de la matière voisine (ni fond ni halo), puis le personnage est réduit et placé dans le repère
de coach_portrait.gd (313,5 x 302). Usage : python scripts/detourer-gabi.py  (Pillow, numpy).
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

RACINE = Path(__file__).resolve().parents[1]
SOURCES = RACINE / "direction-artistique/gabi-net-20261210"
SORTIE = RACINE / "native/godot/guide/assets/gabi"
# Distance au fond (0-255) en dessous de laquelle un pixel relié au bord est du fond : large autour de la tête (mèches
# sombres), serrée sur le pull, dont les ombres sont proches du fond.
FOND_TETE, FOND_CORPS = 34.0, 15.0
HAUT_TETE = 580  # lignes d'un original occupées par la tête
LISIERE = 18
# Repère de coach_portrait.gd (unités), et taille des images du jeu : Gabi au plus grand en 2560 x 1440.
CASE, BAS = 313.5, 302.0
LARGEUR, HAUTEUR = 1003, 966
# unité = ANCRE + REDUCTION * (0,25 * pixel + décalage - ANCRE) : le décalage met la tête de chaque pose au même
# endroit, la réduction autour du sommet du crâne fait tenir le personnage entier jusqu'au bas du pull.
ANCRE = (158.0, 27.0)
REDUCTION = 0.94
DECALAGES = {0: (2.0, 16.5), 3: (3.5, 17.0), 6: (4.0, 17.0), 8: (4.0, 17.5), 10: (4.5, 18.0), 12: (3.5, 17.5),
             14: (4.0, 17.5)}


def eroder(masque, tours=1):
    for _ in range(tours):
        m = np.pad(masque, 1)
        masque = m[1:-1, 1:-1] & m[:-2, 1:-1] & m[2:, 1:-1] & m[1:-1, :-2] & m[1:-1, 2:]
    return masque


def somme_voisins(a, r):
    """Somme sur un carré de côté 2r+1 (images 2D ou 3D)."""
    for axe in (0, 1):
        large = [(0, 0)] * a.ndim
        large[axe] = (r + 1, r)
        c = np.cumsum(np.pad(a, large), axis=axe)
        n = a.shape[axe]
        a = np.take(c, range(2 * r + 1, 2 * r + 1 + n), axis=axe) - np.take(c, range(0, n), axis=axe)
    return a


def detourer(source):
    c = np.asarray(source.convert("RGB"), dtype=np.float64)
    nominal = np.median(c[:8, :], axis=(0, 1))
    fond = c[np.linalg.norm(c - nominal, axis=2) < 12].mean(axis=0)
    d = np.linalg.norm(c - fond, axis=2)
    seuil = np.where(np.arange(c.shape[0]) < HAUT_TETE, FOND_TETE, FOND_CORPS)[:, None] * np.ones(d.shape)
    # Fond = pixels proches de la couleur du fond ET reliés au bord : les ombres du pull ne sont jamais trouées.
    carte = Image.fromarray(np.where(np.pad(d < seuil, 1, constant_values=True), 255, 0).astype(np.uint8)).copy()
    carte.paste(255, (0, 0, carte.width, 1))
    ImageDraw.floodfill(carte, (0, 0), 128)
    matiere = np.asarray(carte)[1:-1, 1:-1] != 128
    # Une seule silhouette (les poussières isolées du fond disparaissent).
    silhouette = Image.fromarray(np.where(matiere, 255, 0).astype(np.uint8)).copy()
    ImageDraw.floodfill(silhouette, (int(0.52 * c.shape[1]), int(0.75 * c.shape[0])), 128)
    matiere = np.asarray(silhouette) == 128
    # Les brins de moins de cinq pixels, sombres sur fond clair, sont retirés (ouverture de la silhouette).
    ouverte = eroder(matiere, 2)
    for _ in range(2):
        ouverte = ~eroder(~ouverte)
    matiere &= ouverte

    coeur = eroder(matiere, 3)
    poids = somme_voisins(coeur.astype(np.float64), 4)
    proche = somme_voisins(c * coeur[..., None], 4) / np.maximum(poids, 1)[..., None]
    ecart = proche - fond
    longueur = (ecart ** 2).sum(axis=2)
    alpha = np.clip(((c - fond) * ecart).sum(axis=2) / np.maximum(longueur, 1), 0, 1)
    alpha = np.where(longueur < 30.0 ** 2, np.clip(d / 40.0, 0, 1), alpha)  # matière sombre : repli sur la distance
    alpha = np.where(poids < 1, np.clip(d / 140.0, 0, 1), alpha)            # mèche sans matière voisine
    alpha = np.clip((alpha - 0.18) / 0.72, 0, 1)                            # plus de voile autour des cheveux
    # Sur le liseré, un pixel presque de la couleur du fond reste transparent, quelle que soit la matière voisine.
    alpha *= np.clip((d - seuil * 0.8) / 30.0, 0, 1)
    alpha = np.where(coeur, 1.0, np.where(matiere, alpha, 0.0))

    couleur_brute = c
    couleur = np.where(((~coeur) & (poids >= 1) & (longueur >= 30.0 ** 2) & (alpha < 0.98))[..., None], proche, c)
    # Autour de la tête, les mèches fines enferment des poches de fond : sur 18 pixels depuis le dehors, la transparence
    # suit l'écart au fond, et la couleur est débarrassée de sa part de fond.
    lisiere = matiere & ~eroder(matiere, LISIERE) & (np.arange(c.shape[0]) < HAUT_TETE)[:, None]
    meche = np.clip((d - 16.0) / 56.0, 0, 1)
    alpha = np.where(lisiere, np.minimum(meche, np.where(coeur, 1.0, np.maximum(alpha, meche))), alpha)
    propre = fond + (couleur_brute - fond) / np.maximum(meche, 0.4)[..., None]
    couleur = np.where(lisiere[..., None], propre, couleur)
    # Sous la transparence : la couleur voisine, pour que le filtrage n'assombrisse pas le bord.
    poids_large = somme_voisins(matiere.astype(np.float64), 6)
    autour = somme_voisins(couleur * matiere[..., None], 6) / np.maximum(poids_large, 1)[..., None]
    couleur = np.where((alpha <= 0)[..., None], autour, couleur)
    rgba = np.dstack([np.clip(couleur, 0, 255), alpha * 255]).round().astype(np.uint8)
    return Image.fromarray(rgba, "RGBA")


def cadrer(image, pose):
    """Réduit l'original détouré dans le repère du jeu (couleurs prémultipliées : aucun liseré au bord)."""
    marge = 200
    large = Image.new("RGBA", (image.width + 2 * marge, image.height + 2 * marge))
    large.paste(image, (marge, marge))
    boite = []
    for unite_x, unite_y in ((0.0, 0.0), (CASE, BAS)):
        for unite, ancre, decalage in zip((unite_x, unite_y), ANCRE, DECALAGES[pose]):
            boite.append(((unite - ancre) / REDUCTION + ancre - decalage) * 4.0 + marge)
    return large.convert("RGBa").resize((LARGEUR, HAUTEUR), Image.LANCZOS, box=tuple(boite)).convert("RGBA")


if __name__ == "__main__":
    SORTIE.mkdir(parents=True, exist_ok=True)
    for pose in DECALAGES:
        cadrer(detourer(Image.open(SOURCES / f"pose-{pose:02d}.png")), pose).save(SORTIE / f"pose-{pose:02d}.png", optimize=True)
        print(SORTIE / f"pose-{pose:02d}.png")
