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
	"salaires_joueurs": {"libelle": "Salaires joueurs", "unite": "periode", "def": "salaires des joueurs versés par semaine de paie, hors cotisations"},
	"cotisations": {"libelle": "Cotisations", "unite": "periode", "def": "cotisations versées avec les salaires des joueurs, par semaine de paie"},
	"masse_totale": {"libelle": "Masse totale", "unite": "periode", "def": "salaires joueurs plus cotisations, par semaine de paie"},
	"salaires_contrats": {"libelle": "Salaires des contrats", "unite": "periode", "def": "somme des salaires inscrits aux contrats (base 52 semaines), hors cotisations"},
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

## Paie de la saison (décision de Léo, 22/12/2026 : « il ne doit pas y avoir d'écart ») : Salaires joueurs, Cotisations et
## Masse totale sont tous trois rapportés à la même semaine, la semaine de paie (le moteur verse le salaire annuel des
## contrats sur les `semaines` de jeu de la saison : figures.payroll). Masse totale = Salaires joueurs + Cotisations.
## Montant d'une semaine de paie dans la période des Réglages : au mois et à l'an, la saison compte `semaines` paies.
static func par_periode_paie(hebdo: float, semaines: int) -> float:
	if semaines <= 0: return hebdo * SalaryDisplay.factor()
	match SalaryDisplay.period:
		"monthly": return hebdo * float(semaines) / 12.0
		"annual": return hebdo * float(semaines)
	return hebdo

## « 221 300 € » : montant d'une semaine de paie, arrondi à la centaine, dans la période des Réglages.
static func montant_paie(hebdo: Variant, semaines: int) -> String:
	if not (hebdo is int or hebdo is float) or not is_finite(float(hebdo)): return "—"
	return SalaryDisplay._euros(roundf(par_periode_paie(float(hebdo), semaines) / 100.0) * 100.0)

## Masse de la paie (projection.gd payroll() ; `cle` : "paid" Salaires joueurs, "contributions" Cotisations, "charge" Masse
## totale) dans la période des Réglages. Au mois et à l'an, le total exact de la saison (salaires des contrats sur 52
## semaines, plus les cotisations au taux du budget), sans l'arrondi à la centaine de la semaine de paie.
static func paie_periode(paie: Dictionary, cle: String) -> float:
	var hebdo := float(paie.get(cle + "_weekly", 0.0))
	var taux := float(paie.get("contributions", 0.0))
	if SalaryDisplay.period == "weekly" or taux <= 0.0: return par_periode_paie(hebdo, int(paie.get("weeks", 0)))
	var joueurs := float(paie.get("players_weekly", 0.0)) * 52.0
	var annuel: float = {"paid": joueurs, "contributions": joueurs * taux, "charge": joueurs * (1.0 + taux)}.get(cle, hebdo * float(paie.get("weeks", 0)))
	return annuel / 12.0 if SalaryDisplay.period == "monthly" else annuel

static func montant_paie_de(paie: Dictionary, cle: String) -> String:
	return SalaryDisplay._euros(roundf(paie_periode(paie, cle) / 100.0) * 100.0)

## Repère annuel de la ligue (plafond, limite, marge) rapporté à la même semaine de paie : « 233 000 € /sem. ».
static func paie_annuelle(annuel: Variant, semaines: int) -> String:
	if not (annuel is int or annuel is float) or not is_finite(float(annuel)): return "—"
	if semaines <= 0: return SalaryDisplay.format(float(annuel) / 52.0)
	return montant_paie(float(annuel) / float(semaines), semaines) + " " + SalaryDisplay.period_label(true)

## Masses de la paie (figures.payroll lu par projection.gd payroll()) : [id du libellé, montant hebdomadaire].
## Sans cotisations (carrière sans budget de saison), la masse n'est que les salaires : elle porte alors leur libellé.
static func masse_id(paie: Dictionary) -> String:
	return "masse_totale" if float(paie.get("contributions", 0.0)) > 0.0 else "salaires_joueurs"

## Forme comparable : minuscules, sans accent, sans unité ni espace multiple (pour les tests).
static func forme(texte: String) -> String:
	var t := texte.to_lower().strip_edges()
	for u: String in ["/sem.", "/mois", "/an", "/saison", "·"]: t = t.replace(u, " ")
	for paire: Array in [["é", "e"], ["è", "e"], ["ê", "e"], ["à", "a"], ["ô", "o"], ["î", "i"], ["ï", "i"], ["ç", "c"], ["’", "'"]]: t = t.replace(paire[0], paire[1])
	return " ".join(t.split(" ", false))

static func ids() -> Array:
	return GRANDEURS.keys()
