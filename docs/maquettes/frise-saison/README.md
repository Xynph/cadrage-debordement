# Frise de la saison (Bureau du manager) — 3 maquettes

Ouvrir `A.html`, `B.html`, `C.html` (1280×720, mise à l'échelle auto, 1920×1080 contrôlé). Données factices ; `apercu.png` = planche contact.

- **A « Carnet »** : une case par journée (V/N/D), phases en bandeau, mercatos et 1er juillet sous la bande. Lecture « match par match », la plus claire.
- **B « Soir de match »** : bandeau télé compact en diagonale, gros « Journée 15 », prochain adversaire. Le plus beau et le plus petit (~160 px) : peut rester visible partout.
- **C « Vestiaire »** : vraie échelle de dates juillet → juillet, résultats en pastilles, bandes de mercato, aujourd'hui, finale. Le plus parlant pour « ce qui arrive », mais les journées se tassent.

**Recommandation : B en bandeau toujours visible, avec les repères de dates de C (mercato d'hiver, 1er juillet) déjà présents.** Compact, lisible, cohérent avec « Soir de match » ; A reste la meilleure variante si on le garde seulement au Bureau.

**Données (grep `native/engine/`)**
- Existe : calendrier du club (`calendar-planning.cjs` `fixturesOf`, dates + domicile/extérieur), journées, barrages, finales, `playoffSeeds` (`league-one-d1.cjs`), états `calendarToday`/`calendarStatus`.
- Existe : fenêtres de mercato (`calendrier-mutations.cjs` `periode`, périodes MM-JJ via `vente-joueurs.json`) ; `contractEnd` des joueurs (`prolongations-staff.cjs`).
- À vérifier/manque : résultat V/N/D par journée à plat (à dériver de l'historique du match), liste ordonnée des phases (poules/barrages/finale) par compétition, nombre de contrats échus au 1er juillet (à compter sur `contractEnd`), rang et écart de points.
- Aucune implémentation faite ; rien branché dans Godot.
