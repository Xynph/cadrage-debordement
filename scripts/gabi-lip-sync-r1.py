#!/usr/bin/env python3
"""Pistes de lèvres (20 ms) des clips actifs de Gabi, déduites du son seul.

Pour chaque clip du manifeste : ouverture d'après l'intensité, arrondi d'après
les graves, étirement d'après les aigus, fermeture dans les brèves pauses.
Aucun alignement phonétique : approximation, relue à l'écran, pas à l'oreille.
Usage : python scripts/gabi-lip-sync-r1.py  (depuis la racine du dépôt)
"""
import json, wave
from pathlib import Path
import numpy as np

VOICE = Path("native/godot/guide/assets/voice")
STEP = 480  # 20 ms à 24 kHz


def track(path: Path) -> str:
    with wave.open(str(path)) as w:
        x = np.frombuffer(w.readframes(w.getnframes()), dtype="<i2").astype(np.float64) / 32768
    n = round(len(x) / STEP)
    x = np.pad(x, (0, n * STEP - len(x))) if n * STEP > len(x) else x[: n * STEP]
    frames = x.reshape(n, STEP)
    rms = np.sqrt((frames ** 2).mean(axis=1))
    window = np.hanning(STEP)
    spectrum = np.abs(np.fft.rfft(frames * window, axis=1))
    freqs = np.fft.rfftfreq(STEP, 1 / 24000)
    centroid = (spectrum * freqs).sum(axis=1) / np.maximum(spectrum.sum(axis=1), 1e-9)
    loud = rms > 0.01
    level = np.clip(rms / 0.16, 0, 1) ** 0.7
    smooth = np.convolve(level, [0.25, 0.5, 0.25], mode="same")
    opening = np.where(loud, np.round(smooth * 14), 0).astype(int)
    rounding = np.where(loud & (centroid < 900), np.round((900 - centroid) / 900 * 12), 0).astype(int)
    wide = np.where(loud & (centroid > 1500), np.clip(np.round((centroid - 1500) / 1500 * 12), 0, 12), 0).astype(int)
    press = np.zeros(n, dtype=int)
    for i in range(1, n - 1):
        if not loud[i] and loud[i - 1] and loud[i + 1]:
            press[i] = 9
    out = bytearray()
    for i in range(n):
        out.append(int(min(opening[i], 15)) << 4 | int(min(rounding[i], 15)))
        out.append(int(press[i]) << 4 | int(min(wide[i], 15)))
    return out.hex()


def main() -> None:
    manifest = json.loads((VOICE / "manifest.json").read_text(encoding="utf-8"))
    clips_liste = list(manifest["clips"])
    # Clips de l'accueil de Gabi (manifeste supplémentaire, scripts/gabi-accueil-manifeste.py).
    supplement = VOICE / "accueil-manifest.json"
    if supplement.exists():
        clips_liste += json.loads(supplement.read_text(encoding="utf-8"))["clips"]
    clips = {c["file"]: {"sha256": c["sha256"], "frames": track(VOICE / c["file"])} for c in clips_liste}
    (VOICE / "lip-sync.json").write_text(json.dumps({"version": 2, "step_ms": 20, "clips": clips}), encoding="utf-8")
    print(len(clips), "pistes")


if __name__ == "__main__":
    main()
