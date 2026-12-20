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
    'music/jingle-fin-saison.ogg': ('jingle-fin-saison-v1.mp3', 2, None, 'actif', -19.0, 0, 0),
    'music/jingle-titre.ogg': ('jingle-titre-v1.mp3', 2, None, 'actif', -19.0, 0, 0),
    'music/jingle-saison-ratee.ogg': ('jingle-saison-ratee-v1.mp3', 2, None, 'actif', -19.0, 0, 0),
}
PEAK_MAX = 10 ** (-1.0 / 20)
# Liste de lecture partagée (menus et Bureau) : toute piste « piste-*.mp3 » du dossier de livraison, plus les deux
# premières (menu-theme, bureau-ambiance). Titres courts en français, sans nom de personne ; une piste inconnue prend
# son nom de fichier en majuscule initiale. Pistes coupées à TRACK_MAX_S (fondu de 3 s), OGG qualité TRACK_Q (poids).
TITRES = {
    'menu-theme': 'Ouverture', 'bureau-ambiance': 'Le Bureau', 'accordeon-campagne': 'Jour de marché',
    'ambient': 'Brume', 'boom-bap': 'Trottoirs', 'bossa-nova': 'Terrasse', 'electronique': 'Néon',
    'folk': 'Chemin de terre', 'funk-soul': 'Samedi soir', 'guitare-classique': 'Cordes nylon',
    'indie-pop-rock': 'Troisième mi-temps', 'lofi-jazz': 'Veille tardive', 'orchestre': 'Grand soir',
    'piano-solo': 'Seul au piano', 'piano-violoncelle': 'Les Vestiaires', 'post-rock': 'Crépuscule',
    'quatuor-cordes': 'Quatuor du soir', 'synthwave': 'Autoroute de nuit',
    'jazz-trio': 'Dernier set', 'celtique': 'Landes', 'reggae': 'Cap au sud', 'new-age': 'Aurore',
    'cordes-romantiques': "Lettre d'hiver", 'house': 'Piste de nuit', 'blues': 'Bleu profond', 'big-band': 'Grande salle',
    'harpe': 'Source', 'trip-hop': 'Pluie fine', 'piano-minimal': 'Une note', 'western': 'Plaine ouverte',
    'orchestral-drame': "Dernier quart d'heure", 'orchestral-triomphe': 'Victoire', 'piano-cordes-drame': "Avant le coup d'envoi",
    'guitare-mandoline': 'Place du village', 'piano-bar': 'Dernier verre',
}
TRACK_MAX_S = 120.0
TRACK_Q = '0'
TRACK_LEVEL = -21.0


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


def voix_score(x):
    """Indice de voix chantée ou parlée (0 à 1, heuristique, PAS une écoute) : part des trames de 32 ms dont l'énergie
    est surtout dans 300-3400 Hz avec une enveloppe qui bat à 3-8 Hz (rythme des syllabes) sur au moins 3 s. Sert à
    signaler les pistes à écouter d'abord ; un score bas ne prouve pas l'absence de voix."""
    m = x.mean(axis=1)
    n = 1024
    frames = len(m) // n
    if frames < 200:
        return 0.0
    w = np.hanning(n)
    spec = np.abs(np.fft.rfft(m[:frames * n].reshape(frames, n) * w, axis=1)) ** 2
    f = np.fft.rfftfreq(n, 1 / RATE)
    band = spec[:, (f >= 300) & (f <= 3400)].sum(axis=1)
    total = spec.sum(axis=1) + 1e-12
    ratio = band / total
    env = np.sqrt(band + 1e-12)
    win = int(3.0 * RATE / n)
    hits = 0
    count = 0
    for i in range(0, frames - win, win // 2):
        e = env[i:i + win]
        e = e - e.mean()
        if e.std() < 1e-9:
            continue
        sp = np.abs(np.fft.rfft(e * np.hanning(len(e)))) ** 2
        fr = np.fft.rfftfreq(len(e), n / RATE)
        mod = sp[(fr >= 3) & (fr <= 8)].sum() / (sp[(fr >= 0.3) & (fr <= 20)].sum() + 1e-12)
        count += 1
        if ratio[i:i + win].mean() > 0.55 and mod > 0.35:
            hits += 1
    return round(hits / max(1, count), 2)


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
    tracks = []
    sources = {}
    for name in sorted(os.listdir(src)):
        base = name[:-4] if name.endswith('.mp3') else None
        if base is None:
            continue
        if base.endswith('-v1'):
            base = base[:-3]
        if base in ('menu-theme', 'bureau-ambiance') or base.startswith('piste-'):
            sources[base] = name
    for base, name in sorted(sources.items()):
        slug = base[6:] if base.startswith('piste-') else base
        x = trim_head(decode(ffmpeg, os.path.join(src, name), 2))
        if len(x) > TRACK_MAX_S * RATE:
            x = x[:int(TRACK_MAX_S * RATE)]
        x = fade_out(x, 3.0)
        gain = TRACK_LEVEL - db(level(x, 'actif'))
        x = x * 10 ** (gain / 20)
        peak = np.abs(x).max()
        if peak > PEAK_MAX:
            x *= PEAK_MAX / peak
        out_name = 'music/pistes/' + slug + '.ogg'
        dest = os.path.join(BASE, out_name)
        os.makedirs(os.path.dirname(dest), exist_ok=True)
        subprocess.run([ffmpeg, '-v', 'error', '-y', '-f', 'f32le', '-ar', str(RATE), '-ac', '2', '-i', '-',
                        '-c:a', 'libvorbis', '-q:a', TRACK_Q, dest], input=x.astype('<f4').tobytes(), check=True)
        data = open(dest, 'rb').read()
        titre = TITRES.get(slug, slug.replace('-', ' ').capitalize())
        score = voix_score(x)
        tracks.append({'id': slug, 'title': titre, 'file': out_name, 'duration_seconds': round(len(x) / RATE, 1), 'bytes': len(data),
                       'source': name, 'source_sha256': hashlib.sha256(open(os.path.join(src, name), 'rb').read()).hexdigest(),
                       'sha256': hashlib.sha256(data).hexdigest(), 'voice_score': score})
        print(out_name, titre, round(len(x) / RATE, 1), 's', len(data), 'o', 'voix', score)
    manifest['tracks'] = tracks
    gd = ['extends RefCounted', '## Liste de lecture partagée (menus et Bureau), générée par scripts/prepare-sons-musique.py : ne pas éditer.',
          'const TRACKS: Array[Dictionary] = [']
    for t in tracks:
        gd.append('\t{"id": "%s", "title": "%s", "file": "%s", "seconds": %s},' % (t['id'], t['title'], t['file'], t['duration_seconds']))
    gd.append(']')
    with open(os.path.join(ROOT, 'native', 'godot', 'audio', 'music_playlist.gd'), 'w', encoding='utf-8', newline='\n') as f:
        f.write('\n'.join(gd) + '\n')
    with open(os.path.join(BASE, 'sons-musique-manifest.json'), 'w', encoding='utf-8') as f:
        json.dump(manifest, f, ensure_ascii=False, indent=1)
        f.write('\n')


main()
