extends RefCounted
## Caractère d'un joueur tel qu'il s'écrit à l'écran (le moteur garde ses clés sans accent).
const ECRITS := {"Competiteur": "Compétiteur"}

static func texte(cle: String) -> String:
	return str(ECRITS.get(cle, cle))
