extends RefCounted
## Banc de finisseurs : couleurs des vagues et titres, communs à Tactique › Finisseurs, à la fenêtre du match et à
## l'après-match (maquette B choisie par Léo le 07/12/2026).
## Exemple : `Fin.couleur(1)` (turquoise), `Fin.titre({"i":0, "nom":"Mêlée"})` → « VAGUE 1 · MÊLÉE ».

## Couleur par rang de vague : violet, turquoise, jaune, rose.
const COULEURS: Array[Color] = [Color("b58cff"), Color("3fd0c0"), Color("ffd23f"), Color("ff7eb6")]
## Tranche sans vague (les titulaires).
const TITULAIRES := Color("c9d2cd")
## Conditions d'une vague : [identifiant, libellé, couleur].
const QUAND := [["toujours", "Toujours", Color("c9d2cd")], ["devant", "▲ Devant", Color("7fd48a")], ["mene", "▼ Mené", Color("ff8670")], ["bout", "◐ À bout", Color("e0a04a")]]

## Couleur de la vague de rang `i` (0 à 3) ; -1 : les titulaires.
static func couleur(i: int) -> Color:
	return TITULAIRES if i < 0 else COULEURS[i % COULEURS.size()]

## « VAGUE 1 · MÊLÉE ». Le rang est lu dans `i` (vague du match) ou `vague` (tranche du bilan, null = titulaires).
static func titre(vague: Dictionary) -> String:
	var rang: Variant = vague.get("i", vague.get("vague"))
	if not (rang is int or rang is float): return "LES TITULAIRES"
	var nom := str(vague.get("nom", ""))
	var debut := "VAGUE %d" % (int(rang) + 1)
	return debut if nom.is_empty() else "%s · %s" % [debut, nom.to_upper()]
