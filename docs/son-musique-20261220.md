# Sons de match et musique ElevenLabs — 20/12/2026

Source : ElevenLabs (génération de sons et de musique), offre Starter, usage commercial autorisé, générés le 20/12/2026, une prise retenue par fichier. Aucun identifiant de compte ni clé dans ce dépôt. Les MP3 d'origine restent hors dépôt ; `scripts/prepare-sons-musique.py` les convertit (OGG Vorbis 44,1 kHz, niveau fixé) et écrit `native/godot/audio/assets/sons-musique-manifest.json` (SHA-256, niveaux, durées) et `native/godot/audio/music_playlist.gd` (liste de lecture). Les pistes ont été écoutées par Léo le 20/12/2026 (« tout est parfait », aucune à écarter) ; le mix dans le jeu n'a pas été écouté.

## Sons de match et jingles
| Fichier (audio/assets/) | Moment | Durée | Taille | Source | Invite |
| --- | --- | --- | --- | --- | --- |
| `match/sifflet-coup-denvoi.ogg` | coup d'envoi | 1.42 s | 16 Ko | `sifflet-coup-denvoi-v1.mp3` | Referee whistle, one clear medium blast to start a match, outdoor stadium, short |
| `match/foule-occasion.ogg` | occasion manquée du domicile | 3.52 s | 49 Ko | `foule-occasion-v1.mp3` | Stadium crowd collective gasp rising then deflating sigh, tense near miss, outdoor, no words |
| `match/foule-huees.ogg` | carton contre le domicile | 3.5 s | 49 Ko | `foule-huees-v1.mp3` | Stadium crowd mild booing and disapproving groan, outdoor, no words, no individual voices |
| `match/foule-clameur-penalite.ogg` | but ou transformation réussie du domicile | 4.5 s | 62 Ko | `foule-clameur-penalite-v1.mp3` | Stadium crowd rising cheer and applause after a successful kick, outdoor, medium intensity, no words |
| `match/ambiance-stade-forte.ogg` | sous la clameur qui suit l'intensité de la foule (boucle) | 19.25 s | 260 Ko | `ambiance-stade-forte-v1.mp3` | Large rugby stadium crowd, loud sustained roar and chanting murmur, tense and excited, wide stereo, constant texture with no distinct voices, no music, seamless loop |
| `music/jingle-fin-saison.ogg` | ouverture du récapitulatif de saison | 13.77 s | 203 Ko | `jingle-fin-saison-v1.mp3` | Instrumental short fanfare jingle, triumphant yet reflective, brass and strings, ends on a resolved chord, no vocals |
| `music/jingle-titre.ogg` | titre gagné (branchement à venir) | 13.6 s | 204 Ko | `jingle-titre-v1.mp3` | Instrumental celebratory fanfare, bright brass and timpani, powerful and short, ends cleanly, no vocals |
| `music/jingle-saison-ratee.ogg` | saison ratée (branchement à venir) | 12.51 s | 150 Ko | `jingle-saison-ratee-v1.mp3` | Instrumental short somber jingle, soft strings and low piano, hopeful undertone, ends gently, no vocals |

## Liste de lecture partagée (menus et Bureau) : 35 pistes
Pistes coupées à 120 s (fondu de 3 s) ; les plus courtes à l'origine gardent leur durée (Grande salle 60 s, Place du village 60 s), stéréo, OGG qualité 0 pour le poids. Invites d'origine : famille de style seulement (piano et cordes, douce électronique, acoustique chaleureux, orchestral, jazz et groove), tenues par le directeur ; le détail est dans la conversation de génération, pas dans le dépôt. Indice de voix : mesure automatique indicative (bande 300-3400 Hz avec enveloppe de 3 à 8 Hz) ; Léo n'a entendu aucune voix gênante.

| Titre | Fichier | Durée | Taille | Source | Indice de voix |
| --- | --- | --- | --- | --- | --- |
| Le Bureau | `music/pistes/bureau-ambiance.ogg` | 120 s | 634 Ko | `bureau-ambiance-v1.mp3` | 0.0 |
| Ouverture | `music/pistes/menu-theme.ogg` | 120 s | 847 Ko | `menu-theme-v1.mp3` | 0.03 |
| Jour de marché | `music/pistes/accordeon-campagne.ogg` | 120 s | 822 Ko | `piste-accordeon-campagne-v1.mp3` | 0.0 |
| Brume | `music/pistes/ambient.ogg` | 120 s | 803 Ko | `piste-ambient-v1.mp3` | 0.0 |
| Grande salle | `music/pistes/big-band.ogg` | 60 s | 479 Ko | `piste-big-band.mp3` | 0.0 |
| Bleu profond | `music/pistes/blues.ogg` | 120 s | 836 Ko | `piste-blues.mp3` | 0.0 |
| Trottoirs | `music/pistes/boom-bap.ogg` | 120 s | 846 Ko | `piste-boom-bap-v1.mp3` | 0.0 |
| Terrasse | `music/pistes/bossa-nova.ogg` | 120 s | 917 Ko | `piste-bossa-nova-v1.mp3` | 0.0 |
| Landes | `music/pistes/celtique.ogg` | 120 s | 907 Ko | `piste-celtique.mp3` | 0.15 |
| Lettre d'hiver | `music/pistes/cordes-romantiques.ogg` | 120 s | 865 Ko | `piste-cordes-romantiques.mp3` | 0.03 |
| Néon | `music/pistes/electronique.ogg` | 120 s | 920 Ko | `piste-electronique-v1.mp3` | 0.16 |
| Chemin de terre | `music/pistes/folk.ogg` | 120 s | 918 Ko | `piste-folk-v1.mp3` | 0.0 |
| Samedi soir | `music/pistes/funk-soul.ogg` | 120 s | 989 Ko | `piste-funk-soul-v1.mp3` | 0.0 |
| Cordes nylon | `music/pistes/guitare-classique.ogg` | 120 s | 810 Ko | `piste-guitare-classique-v1.mp3` | 0.06 |
| Place du village | `music/pistes/guitare-mandoline.ogg` | 60 s | 470 Ko | `piste-guitare-mandoline.mp3` | 0.0 |
| Source | `music/pistes/harpe.ogg` | 120 s | 830 Ko | `piste-harpe.mp3` | 0.27 |
| Piste de nuit | `music/pistes/house.ogg` | 120 s | 943 Ko | `piste-house.mp3` | 0.0 |
| Troisième mi-temps | `music/pistes/indie-pop-rock.ogg` | 120 s | 963 Ko | `piste-indie-pop-rock-v1.mp3` | 0.0 |
| Dernier set | `music/pistes/jazz-trio.ogg` | 120 s | 901 Ko | `piste-jazz-trio.mp3` | 0.0 |
| Veille tardive | `music/pistes/lofi-jazz.ogg` | 120 s | 842 Ko | `piste-lofi-jazz-v1.mp3` | 0.0 |
| Aurore | `music/pistes/new-age.ogg` | 120 s | 671 Ko | `piste-new-age.mp3` | 0.41 |
| Dernier quart d'heure | `music/pistes/orchestral-drame.ogg` | 120 s | 866 Ko | `piste-orchestral-drame.mp3` | 0.43 |
| Victoire | `music/pistes/orchestral-triomphe.ogg` | 120 s | 832 Ko | `piste-orchestral-triomphe.mp3` | 0.14 |
| Grand soir | `music/pistes/orchestre.ogg` | 120 s | 874 Ko | `piste-orchestre-v1.mp3` | 0.38 |
| Dernier verre | `music/pistes/piano-bar.ogg` | 120 s | 883 Ko | `piste-piano-bar.mp3` | 0.0 |
| Avant le coup d'envoi | `music/pistes/piano-cordes-drame.ogg` | 120 s | 804 Ko | `piste-piano-cordes-drame.mp3` | 0.08 |
| Une note | `music/pistes/piano-minimal.ogg` | 120 s | 780 Ko | `piste-piano-minimal.mp3` | 0.38 |
| Seul au piano | `music/pistes/piano-solo.ogg` | 118 s | 619 Ko | `piste-piano-solo-v1.mp3` | 0.0 |
| Les Vestiaires | `music/pistes/piano-violoncelle.ogg` | 120 s | 818 Ko | `piste-piano-violoncelle-v1.mp3` | 0.0 |
| Crépuscule | `music/pistes/post-rock.ogg` | 120 s | 825 Ko | `piste-post-rock-v1.mp3` | 0.05 |
| Quatuor du soir | `music/pistes/quatuor-cordes.ogg` | 119 s | 827 Ko | `piste-quatuor-cordes-v1.mp3` | 0.08 |
| Cap au sud | `music/pistes/reggae.ogg` | 120 s | 950 Ko | `piste-reggae.mp3` | 0.0 |
| Autoroute de nuit | `music/pistes/synthwave.ogg` | 120 s | 868 Ko | `piste-synthwave-v1.mp3` | 0.09 |
| Pluie fine | `music/pistes/trip-hop.ogg` | 120 s | 816 Ko | `piste-trip-hop.mp3` | 0.0 |
| Plaine ouverte | `music/pistes/western.ogg` | 120 s | 878 Ko | `piste-western.mp3` | 0.0 |

Total musique et sons : 30.6 Mo.

## Branchement
- `audio/music_deck.gd` (lecteur, aucun visuel) : ordre aléatoire sans répéter la même piste deux fois de suite (une file mélangée par passage), fondu enchaîné de 1,5 s, pause, suivant, précédent. Même liste pour tous les écrans sauf Match et Préparation, jamais de musique en match. Voix de Gabi : musique coupée en fondu (sans reprise au début). Case ou volume Musique à 0 : fondu puis pause.
- Pistes écartées : `deck.exclude(id)` / `include(id)`, gardées dans `musique-ecartees.json` du dossier du profil.
- Bus `Musique` géré par `audio/soundscape.gd`. Réglages `sound.json` : `music_volume` (défaut 30) et `music_on` (défaut oui), champs optionnels. Curseur et case « Musique » dans l'écran Réglages, la fenêtre Paramètres et les réglages de match.
- Jingle de fin de saison à l'ouverture du récapitulatif ; jingles de titre et de saison ratée présents, branchement à faire.
- Le lecteur visible (titre, pause, suivant, volume) n'est pas dans cette PR : propositions d'emplacement à valider d'abord.
- Le pilote audio muet et le masquage des réglages de son (08/12/2026) sont retirés du projet.

## Lecteur et jingles (variante « dock », choisie par Léo)

- Lecteur dans le menu gauche, au-dessus de Carrière / Réglages / Sauvegarder (`ui/lecteur_musique.gd`, posé par `ui/immersive08/shell_rail.gd`) : titre, précédent, lecture/pause, suivant, volume ; absent des écrans plein cadre.
- Réserves de la DA : zone cliquable du volume haute de 28 px, titre à 13 px minimum, le groupe central du menu défile au-dessus du lecteur (jamais dessous).
- Jingles du récap de saison : `titre` (champion), `saison-ratee` (relégué ou non qualifié), `fin-saison` sinon.
- Test : `tests/godot-lecteur-rail.cjs`.
