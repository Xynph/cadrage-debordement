"""Prépare sons et musiques ElevenLabs (20/12/2026) pour Godot : OGG Vorbis 44,1 kHz.

Usage : python scripts/prepare-sons-musique.py <dossier des MP3 livrés> [ffmpeg]
Dépendances : numpy et un ffmpeg avec libvorbis (par défaut celui du paquet imageio-ffmpeg).
Décode, coupe le silence de tête, fixe le niveau (RMS actif ou crête, voir SONS), fond la fin dans le
début pour les boucles (puissance constante, coupe au point le plus calme près de la durée visée),
écrit les OGG et un manifest.json (SHA-256 des sources et des fichiers). Le rendu n'est pas
garanti bit à bit d'un ffmpeg à l'autre : les fichiers publiés font foi.
"""
import hashlib, json, os, subprocess, sys
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BASE = os.path.join(ROOT, 'native', 'godot', 'audio', 'assets')
RATE = 44100
# publié : (source, canaux, boucle (durée visée en s) ou None, mesure, niveau dBFS, fondu de boucle s, coupe max s)
SONS = {
    'match/sifflet-coup-denvoi.ogg': ('sifflet-coup-denvoi-v1.mp3', 1, None, 'crete', -16.0, 0, 1.6),
    'match/foule-occasion.ogg': ('foule-occasion-v1.mp3', 2, None, 'actif', -29.0, 0, 0),
    'match/foule-huees.ogg': ('foule-huees-v1.mp3', 2, None, 'actif', -31.0, 0, 3.5),
    'match/foule-clameur-penalite.ogg': ('foule-clameur-penalite-v1.mp3', 2, None, 'actif', -30.0, 0, 4.5),
    'match/ambiance-stade-forte.ogg': ('ambiance-stade-forte-v1.mp3', 2, 22.0, 'actif', -33.0, 2.0, 0),
    'music/menu-theme.ogg': ('menu-theme-v1.mp3', 2, 90.0, 'actif', -21.0, 3.0, 0),
    'music/bureau-ambiance.ogg': ('bureau-ambiance-v1.mp3', 2, 60.0, 'actif', -23.0, 3.0, 0),
    'music/jingle-fin-saison.ogg': ('jingle-fin-saison-v1.mp3', 2, None, 'actif', -19.0, 0, 0),
}
PEAK_MAX = 10 ** (-1.0 / 20)


def decode(ffmpeg, path, ch):
    out = subprocess.run([ffmpeg, '-v', 'error', '-i', path, '-f', 'f32le', '-ac', str(ch), '-ar', str(RATE), '-'],
                         check=True, capture_output=True).stdout
    return np.frombuffer(out, dtype='<f4').reshape(-1, ch).astype(np.float64)


def env(x, w=0.05):
    m = x.mean(axis=1) if x.shape[1] > 1 else x[:, 0]
    k = int(RATE * w)
    n = len(m) // k
    return np.sqrt((m[:n * k].reshape(n, k) ** 2).mean(axis=1) + 1e-20)


def level(x, kind):
    st = env(x)
    if kind == 'crete':
        return float(st.max())
    top = np.sort(st)[::-1][:max(1, len(st) // 2)]
    return float(np.sqrt((top ** 2).mean()))


def db(v):
    return 20 * np.log10(max(v, 1e-12))


def trim_head(x):
    st = env(x, 0.01)
    on = np.nonzero(st > 10 ** (-50 / 20))[0]
    return x[max(0, (on[0] - 1)) * int(RATE * 0.01):] if len(on) else x


def trim_tail(x, max_s):
    st = env(x, 0.01)
    on = np.nonzero(st > 10 ** (-45 / 20))[0]
    end = (on[-1] + 8) * int(RATE * 0.01) if len(on) else len(x)
    if max_s:
        end = min(end, int(max_s * RATE))
    return x[:min(end, len(x))]


def fade_out(x, s):
    n = min(len(x), int(RATE * s))
    x = x.copy()
    x[-n:] *= np.linspace(1, 0, n)[:, None] ** 1.0
    return x


def make_loop(x, target, fade):
    """Coupe près de `target` s au point le plus calme, puis fond la queue (au-delà) dans le début."""
    L = int(RATE * fade)
    st = env(x, 0.25)
    lo, hi = int((target - 6) / 0.25), int((target + 6) / 0.25)
    hi = min(hi, len(st) - 1 - int(fade / 0.25) - 1)
    lo = min(lo, hi)
    i = lo + int(np.argmin(st[lo:hi + 1]))
    n = int(i * 0.25 * RATE)
    n = min(n, len(x) - L)
    out = x[:n].copy()
    t = np.linspace(0, np.pi / 2, L)[:, None]
    out[:L] = out[:L] * np.sin(t) + x[n:n + L] * np.cos(t)
    return out


def main():
    src, ffmpeg = sys.argv[1], (sys.argv[2] if len(sys.argv) > 2 else None)
    if ffmpeg is None:
        import imageio_ffmpeg
        ffmpeg = imageio_ffmpeg.get_ffmpeg_exe()
    manifest = {'version': 1, 'origin': 'ElevenLabs (sons et musique), générés le 20/12/2026, offre Starter (usage commercial autorisé)',
                'processor': 'scripts/prepare-sons-musique.py', 'format': 'OGG Vorbis 44,1 kHz', 'sounds': []}
    for out_name, (source, ch, loop, kind, target, fade, cut) in SONS.items():
        path = os.path.join(src, source)
        x = decode(ffmpeg, path, ch)
        x = trim_head(x)
        if loop:
            x = make_loop(x, loop, fade)
        else:
            x = trim_tail(x, cut)
            x = fade_out(x, 0.03 if kind == 'crete' else 0.6)
        gain = target - db(level(x, kind))
        x = x * 10 ** (gain / 20)
        peak = np.abs(x).max()
        if peak > PEAK_MAX:
            x *= PEAK_MAX / peak
        dest = os.path.join(BASE, out_name)
        os.makedirs(os.path.dirname(dest), exist_ok=True)
        subprocess.run([ffmpeg, '-v', 'error', '-y', '-f', 'f32le', '-ar', str(RATE), '-ac', str(ch), '-i', '-',
                        '-c:a', 'libvorbis', '-q:a', '4', dest], input=x.astype('<f4').tobytes(), check=True)
        data = open(dest, 'rb').read()
        manifest['sounds'].append({
            'file': out_name, 'source': source,
            'source_sha256': hashlib.sha256(open(path, 'rb').read()).hexdigest(),
            'loop': bool(loop), 'channels': ch, 'sample_rate': RATE, 'duration_seconds': round(len(x) / RATE, 3),
            'measure': kind, 'target_dbfs': target, 'gain_db': round(float(gain), 1),
            'peak_dbfs': round(db(float(np.abs(x).max())), 1), 'bytes': len(data),
            'sha256': hashlib.sha256(data).hexdigest()})
        print(out_name, round(len(x) / RATE, 2), 's', len(data), 'o')
    with open(os.path.join(BASE, 'sons-musique-manifest.json'), 'w', encoding='utf-8') as f:
        json.dump(manifest, f, ensure_ascii=False, indent=1)
        f.write('\n')


main()
