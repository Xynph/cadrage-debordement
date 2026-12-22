extends RefCounted
## Glossaire des libellés financiers (lot « un libellé = un chiffre », 22/12/2026).
## Chaque grandeur d'argent a UN libellé et UNE unité ; deux grandeurs différentes ne partagent jamais un libellé.
## Tout écran qui montre l'une d'elles lit son libellé ici (jamais un texte écrit en dur), avec `intitule` quand la
## grandeur a une période. Les montants salariaux suivent la période choisie dans Réglages (par semaine, mois ou an) ;
## les flux hebdomadaires explicites (« Parts hebdomadaires ») utilisent `intitule_hebdo` et restent par semaine.
## tests/godot-libelles-financiers.gd vérifie : libellés distincts, tous utilisés, aucune répétition sur un écran.
const SalaryDisplay = preload("res://ui/salary_display.gd")

## Unités : "" aucune (montant à la date du jour), "periode" période des salaires (Réglages), "/sem." fixe, "/saison" fixe.
const GRANDEURS := {
	"tresorerie": {"libelle": "Trésorerie", "unite": "", "def": "argent disponible en caisse aujourd'hui"},
	"fin_de_saison": {"libelle": "Fin de saison prévue", "unite": "", "def": "trésorerie attendue au dernier match"},
	"budget": {"libelle": "Budget", "unite": "/saison", "def": "résultat prévu de la saison (recettes moins charges)"},
	"marge": {"libelle": "Marge courante", "unite": "/sem.", "def": "recettes régulières moins charges d'une semaine"},
	"budget_transferts": {"libelle": "Budget de transferts", "unite": "", "def": "enveloppe d'achats encore disponible"},
	"salaires_joueurs": {"libelle": "Salaires joueurs", "unite": "periode", "def": "salaires des joueurs, hors cotisations"},
	"masse_totale": {"libelle": "Masse totale", "unite": "periode", "def": "salaires des joueurs plus cotisations"},
	"budget_staff": {"libelle": "Budget du staff", "unite": "periode", "def": "salaires du staff"},
	"guichet": {"libelle": "Guichet · soutien", "unite": "/saison", "def": "billetterie et soutien attendus sur la saison"},
	"masse_plafond": {"libelle": "Masse salariale · joueurs", "unite": "/saison", "def": "salaires des joueurs de la saison, comparés au plafond de la ligue"},
	"recettes": {"libelle": "Recettes", "unite": "/sem.", "def": "recettes régulières d'une semaine"},
	"charges": {"libelle": "Charges", "unite": "/sem.", "def": "charges d'une semaine"},
}

## Libellé seul (sans unité), à employer pour un intitulé de panneau ou de colonne.
static func libelle(id: String) -> String:
	assert(GRANDEURS.has(id), "Grandeur financière inconnue : " + id)
	return str(GRANDEURS[id].libelle)

## Unité de la grandeur telle qu'affichée (« /sem. », « /mois », « /an », « /saison » ou vide).
static func unite(id: String) -> String:
	assert(GRANDEURS.has(id), "Grandeur financière inconnue : " + id)
	var brute: String = str(GRANDEURS[id].unite)
	return SalaryDisplay.period_label(true) if brute == "periode" else brute

## « Salaires joueurs /sem. » : libellé et unité, dans la période choisie pour les salaires.
static func intitule(id: String) -> String:
	var u := unite(id)
	return libelle(id) if u.is_empty() else libelle(id) + " " + u

## Libellé d'un flux hebdomadaire explicite : toujours « /sem. », quelle que soit la période des salaires.
static func intitule_hebdo(id: String) -> String:
	return libelle(id) + " /sem."

## Libellé d'un total de saison (budget de la saison) : toujours « /saison ».
static func intitule_saison(id: String) -> String:
	return libelle(id) + " /saison"

## Forme comparable : minuscules, sans accent, sans unité ni espace multiple (pour les tests).
static func forme(texte: String) -> String:
	var t := texte.to_lower().strip_edges()
	for u: String in ["/sem.", "/mois", "/an", "/saison", "·"]: t = t.replace(u, " ")
	for paire: Array in [["é", "e"], ["è", "e"], ["ê", "e"], ["à", "a"], ["ô", "o"], ["î", "i"], ["ï", "i"], ["ç", "c"], ["’", "'"]]: t = t.replace(paire[0], paire[1])
	return " ".join(t.split(" ", false))

static func ids() -> Array:
	return GRANDEURS.keys()
