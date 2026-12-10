#!/usr/bin/env python3
"""Détoure la planche des seize poses de Gabi : coach-poses.png (fond anthracite, inchangée) -> coach-poses-detoure.png.

Aucune image n'est générée : le fond relié au bord devient transparent, et le liseré de trois pixels est recalculé à
partir de la couleur de la matière voisine (ni fond ni halo). Usage : python scripts/detourer-gabi.py  (Pillow, numpy).
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ASSETS = Path(__file__).resolve().parents[1] / "native/godot/guide/assets"
# Distance au fond (0-255) en dessous de laquelle un pixel relié au bord est du fond : large autour de la tête (mèches
# sombres), serrée sur le pull, dont les ombres sont proches du fond.
FOND_TETE, FOND_CORPS = 34.0, 15.0
HAUT_TETE = 165  # lignes d'une case occupées par la tête
CASE = 313.5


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
    seuil = np.where((np.arange(c.shape[0]) % CASE) < HAUT_TETE, FOND_TETE, FOND_CORPS)[:, None] * np.ones(d.shape)
    # Fond = pixels proches de la couleur du fond ET reliés au bord : les ombres du pull ne sont jamais trouées.
    carte = Image.fromarray(np.where(np.pad(d < seuil, 1, constant_values=True), 255, 0).astype(np.uint8)).copy()
    carte.paste(255, (0, 0, carte.width, 1))
    ImageDraw.floodfill(carte, (0, 0), 128)
    matiere = np.asarray(carte)[1:-1, 1:-1] != 128
    # Une seule silhouette par case (les poussières isolées du fond disparaissent).
    silhouettes = Image.fromarray(np.where(matiere, 255, 0).astype(np.uint8)).copy()
    for ligne in range(4):
        for colonne in range(4):
            ImageDraw.floodfill(silhouettes, (int((colonne + 0.52) * CASE), int((ligne + 0.75) * CASE)), 128)
    matiere = np.asarray(silhouettes) == 128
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

    couleur = np.where(((~coeur) & (poids >= 1) & (longueur >= 30.0 ** 2) & (alpha < 0.98))[..., None], proche, c)
    # Sous la transparence : la couleur voisine, pour que le filtrage n'assombrisse pas le bord.
    poids_large = somme_voisins(matiere.astype(np.float64), 6)
    autour = somme_voisins(couleur * matiere[..., None], 6) / np.maximum(poids_large, 1)[..., None]
    couleur = np.where((alpha <= 0)[..., None], autour, couleur)
    rgba = np.dstack([np.clip(couleur, 0, 255), alpha * 255]).round().astype(np.uint8)
    return Image.fromarray(rgba, "RGBA")


if __name__ == "__main__":
    detourer(Image.open(ASSETS / "coach-poses.png")).save(ASSETS / "coach-poses-detoure.png", optimize=True)
    print(ASSETS / "coach-poses-detoure.png")
