# Bord de terrain du match 3D

`bord_terrain.glb` est une création originale du projet (27/12/2026) : abri de touche validé en image par Léo le 27 décembre 2026, siège baquet, protection de poteau et drapeau de touche. Tout est modelé par le script `tools/blender/abri_touche.py` (Blender 5.3.1 par le module Python `bpy`, sans interface). Aucun objet téléchargé, aucune texture, aucune marque, aucun logo réel, aucune génération par IA d'image ou de maillage.

Régénérer : `python tools/blender/abri_touche.py <dossier> --sans-images`, puis copier `bord-terrain.glb` ici sous le nom `bord_terrain.glb`.

| Pièce | Dimensions | Triangles |
| --- | --- | --- |
| Abri (dalle, dossier, arceaux, bandeau) | 11,5 × 2,2 × 2,2 m | 1 320 |
| Vitre (toit et flancs) | 11,4 × 2,0 × 2,1 m | 40 |
| Siège, 12 par abri | 0,50 × 0,60 × 0,69 m | 156 |
| Protection de poteau et sa bande | 0,42 × 0,42 × 1,60 m | 156 |
| Drapeau (hampe et toile) | 1,50 m, toile 0,40 × 0,28 m | 40 |

Places et dimensions des drapeaux et des protections : règle 1 de World Rugby (1.7 à 1.10), voir `native/godot/match_bord_terrain.gd`.
