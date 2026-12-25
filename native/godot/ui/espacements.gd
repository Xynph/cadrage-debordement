extends RefCounted
## Échelle d'espacements du jeu (oui de Léo le 25/12/2026), en unités du gabarit de l'écran (2560 × 1440 pour la plupart) : une valeur
## de cette liste, jamais une autre (tests/espacements-echelle.cjs, exceptions comprises). Repères : jusqu'à LIGNE dans un tableau ou
## un bouton d'icône ; CARTE à BORD dans une carte (filets et fonds de ligne à BLOC, textes à BORD) ; SECTION entre deux parties de
## la page. FIN et ICONE : réglage d'une icône contre son texte.
const FIN := 2.0
const SERRE := 4.0
const ICONE := 6.0
const LIGNE := 8.0
const CARTE := 12.0       ## entre deux commandes d'un même groupe
const BLOC := 16.0        ## entre deux cartes d'une même partie
const BORD := 24.0        ## bord intérieur d'une carte ; entre deux rangs de cartes
const SECTION := 32.0     ## entre deux parties de la page
