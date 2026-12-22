#!/usr/bin/env python3
"""Manifeste des clips de l'accueil de Gabi (voix R1, VoxCPM2 local).

Usage (racine du dépôt) : python scripts/gabi-accueil-manifeste.py <dossier des WAV r1-accueil-*.wav> [rapport.json]
Copie les WAV dans native/godot/guide/assets/voice/, écrit accueil-manifest.json (texte exact de
guide/accueil_gabi.json, empreintes), puis relancer scripts/gabi-lip-sync-r1.py pour les pistes de lèvres.
"""
import hashlib, json, shutil, sys, wave
from pathlib import Path

VOICE = Path("native/godot/guide/assets/voice")
TEXTES = Path("native/godot/guide/accueil_gabi.json")


def main() -> None:
    source = Path(sys.argv[1])
    rapport = {r["id"]: r for r in json.loads(Path(sys.argv[2]).read_text(encoding="utf-8"))} if len(sys.argv) > 2 else {}
    cfg = json.loads(TEXTES.read_text(encoding="utf-8"))
    clips = []
    for cle in cfg["enregistrees"]:
        wav = source / f"r1-accueil-{cle}.wav"
        texte = cfg["lignes"][cle]
        shutil.copyfile(wav, VOICE / wav.name)
        with wave.open(str(wav)) as w:
            assert w.getframerate() == 24000 and w.getnchannels() == 1 and w.getsampwidth() == 2
            duree = round(w.getnframes() / 24000, 2)
        clips.append({
            "id": f"accueil-{cle}", "pageId": "accueil-gabi", "text": texte,
            "text_sha256": hashlib.sha256(texte.encode("utf-8")).hexdigest(),
            "file": wav.name, "sha256": hashlib.sha256(wav.read_bytes()).hexdigest(),
            "durationSeconds": duree, "sampleRate": 24000, "channels": 1, "format": "PCM16",
            "generationUTC": "2026-12-20", "quality": {"asrScore": rapport.get(cle, {}).get("score")},
        })
    (VOICE / "accueil-manifest.json").write_text(json.dumps({"version": 2, "voice": "gabi-r1", "clips": clips}, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print(len(clips), "clips")


if __name__ == "__main__":
    main()
