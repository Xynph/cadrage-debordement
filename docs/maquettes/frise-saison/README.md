# Frise de la saison (Bureau du manager) — 3 maquettes sur la charte réelle

Ouvrir `A.html`, `B.html`, `C.html` (1280×720, mise à l'échelle auto ; 1920×1080 contrôlé, rien de coupé). Décor = vraie capture du Bureau Godot (`ref/bureau.png`, carrière Monde, graine 7) ; seule la frise est dessinée. Données factices, état mi-saison (le décor reste celui du début de saison). `apercu.png` = jeu réel + A + B + C.

**Jetons réels** (`ui/charte.gd`, `ui/immersive08/components.gd`, échantillons de pixels) : ardoise `#202d2d`, panneau `#0b1517` (rendu `#0d1618`), crème `#f2ecdc`, gris-vert `#abb7b1`, doré `#d7aa5a` (le seul « cri » : prochain match), vert clair `#b6d6b6`, sélection `#1c372d`, lien `#9dc3e6`, voiles `#252f2c`/`#2d2a20`/`#2d2321` ; V `#7fbf7a`, N `#e0a04a`, D `#d9634f` (lettre toujours écrite). Panneau : rayon 18, sans bordure, ombre noir 50 % étendue 4 ; carte 12 ; pastille 6. Polices : Barlow Condensed (titres, chiffres, étiquettes) et DM Sans, chargées depuis `fonts/` (copiées du jeu, OFL). Textes ≥ 12 px.

**Différence A/B/C (composition seulement)**
- **A** : panneau « Saison » en bas du Bureau (remplace le mini-calendrier, Actualités et Budget) ; une case par journée (J1–J26, V/N/D + score), prochain match, phases, mercato d'hiver, 1er juillet (23 contrats).
- **B** : bandeau de 42 px sous l'en-tête (à la place de « Premiers pas »), toujours visible : prochain match, 26 pastilles, phases, mercato, 1er juillet.
- **C** : même panneau en bas, échelle de dates juillet → juillet : résultats placés à leur date, bandes de mercato, aujourd'hui, finale, 1er juillet.

**Recommandation : B** (rien déplacé dans le Bureau, toujours sous les yeux), avec de C le repère « 1er juillet · 23 contrats » déjà présent. A est le plus lisible match par match mais prend la place d'Actualités et du Budget ; C montre le mieux « ce qui arrive », les journées s'y tassent.

**Données du moteur (`native/engine/`)** : existent — calendrier du club (`calendar-planning.cjs` `fixturesOf`), journées, barrages, finales, `playoffSeeds` (`league-one-d1.cjs`), `calendarToday`, fenêtres de mercato (`calendrier-mutations.cjs`), `contractEnd`. À dériver — V/N/D par journée (historique des matchs), liste ordonnée des phases, nombre de contrats échus au 1er juillet. Rien branché dans Godot.
