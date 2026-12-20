# Sons de match et musique ElevenLabs — 20/12/2026

Source : ElevenLabs (génération audio et musique), offre Starter, usage commercial autorisé, générés le 20/12/2026. Une prise retenue par Léo pour chacun. Aucun identifiant de compte ni clé dans ce dépôt. Les MP3 d'origine restent hors dépôt ; `scripts/prepare-sons-musique.py` les convertit (OGG Vorbis 44,1 kHz, silence de tête retiré, niveau fixé, boucles fondues à puissance constante au point le plus calme près de 90 s pour le menu, 60 s pour le bureau, 22 s pour la tribune) et écrit `native/godot/audio/assets/sons-musique-manifest.json` (SHA-256, niveaux, durées).
Les invites ci-dessous sont celles de la liste remise au générateur.

| Fichier (audio/assets/) | Moment | Durée | Canaux | Taille | Source | Invite |
| --- | --- | --- | --- | --- | --- | --- |
| `match/sifflet-coup-denvoi.ogg` | coup d'envoi (remplace le sifflet court à cet instant) | 1.42 s | 1 | 16 Ko | `sifflet-coup-denvoi-v1.mp3` | Referee whistle, one clear medium blast to start a match, outdoor stadium, short |
| `match/foule-occasion.ogg` | occasion manquée du domicile (tir manqué) | 3.52 s | 2 | 49 Ko | `foule-occasion-v1.mp3` | Stadium crowd collective gasp rising then deflating sigh, tense near miss, outdoor, no words |
| `match/foule-huees.ogg` | carton contre le domicile | 3.5 s | 2 | 49 Ko | `foule-huees-v1.mp3` | Stadium crowd mild booing and disapproving groan, outdoor, no words, no individual voices |
| `match/foule-clameur-penalite.ogg` | but ou transformation réussie du domicile | 4.5 s | 2 | 62 Ko | `foule-clameur-penalite-v1.mp3` | Stadium crowd rising cheer and applause after a successful kick, outdoor, medium intensity, no words |
| `match/ambiance-stade-forte.ogg` | sous la clameur qui suit l'intensité de la foule (boucle) | 19.25 s · boucle | 2 | 260 Ko | `ambiance-stade-forte-v1.mp3` | Large rugby stadium crowd, loud sustained roar and chanting murmur, tense and excited, wide stereo, constant texture with no distinct voices, no music, seamless loop |
| `music/menu-theme.ogg` | Accueil et création (boucle, bus Musique) | 89.5 s · boucle | 2 | 1262 Ko | `menu-theme-v1.mp3` | Instrumental, cinematic sports theme, warm and determined, mid tempo around 90 BPM, strings, soft brass, light percussion, building gently, no vocals, seamless loop |
| `music/bureau-ambiance.ogg` | Réception et Bureau (boucle, bus Musique) | 64.5 s · boucle | 2 | 719 Ko | `bureau-ambiance-v1.mp3` | Instrumental, calm focused office ambience, soft piano and warm pads, slow tempo around 70 BPM, subtle and unobtrusive, no vocals, no drums, seamless loop |
| `music/jingle-fin-saison.ogg` | ouverture du récapitulatif de saison (une fois) | 13.77 s | 2 | 203 Ko | `jingle-fin-saison-v1.mp3` | Instrumental short fanfare jingle, triumphant yet reflective, brass and strings, ends on a resolved chord, no vocals |

Total ajouté : 2624 Ko.

## Branchement
- Bus `Musique` (enfant de Master) géré par `audio/soundscape.gd`, comme `Interface` et `Stade`. Réglages `sound.json` : `music_volume` (0 à 100, défaut 30) et `music_on` (défaut oui), champs optionnels (un ancien fichier reste lisible). Curseur et case « Musique » dans Réglages (écran, fenêtre et réglages de match).
- Menu à l'Accueil et à la création, bureau à la Réception et au Bureau, silence en Match et en Préparation, l'écran précédent continue ailleurs. Jamais de musique en match. Fondu de 0,8 s à la sortie, 1,6 s à l'entrée, atténuée pendant la voix de Gabi. Volume 0 ou case décochée : aucun lecteur ne joue.
- Jingle de fin de saison à l'ouverture du récapitulatif.
- Prévus sans fichier (rien ne joue s'ils manquent) : `music/jingle-titre.ogg`, `music/jingle-saison-ratee.ogg`, `ui/valider.ogg`, `ui/courrier.ogg`.
- Le pilote audio muet et le masquage des réglages de son (08/12/2026) sont retirés du projet.
