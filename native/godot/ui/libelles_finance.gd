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
	"tresorerie_apres": {"libelle": "Trésorerie après prime", "unite": "", "def": "caisse une fois la prime de ce contrat payée"},
	"plafond": {"libelle": "Plafond salarial", "unite": "/saison", "def": "salaires de la saison que la ligue autorise"},
	"marge_salariale": {"libelle": "Marge salariale", "unite": "/saison", "def": "plafond salarial moins masse salariale des joueurs"},
	"indemnite": {"libelle": "Indemnité", "unite": "", "def": "somme versée au club d'un joueur sous contrat"},
	"prime_signature": {"libelle": "Prime à la signature", "unite": "", "def": "somme versée à un joueur libre qui signe"},
	"prime_prolongation": {"libelle": "Prime de prolongation", "unite": "", "def": "somme versée à un joueur du club qui prolonge"},
	"prime_classement": {"libelle": "Prime de classement", "unite": "/saison", "def": "versement de la ligue selon le rang final"},
	"transferts_alloue": {"libelle": "Alloué", "unite": "", "def": "budget de transferts de la saison : conseil, report et rallonges"},
	"transferts_engage": {"libelle": "Engagé", "unite": "", "def": "indemnités et primes payées, moins les ventes (transfer_budget.gd, engaged)"},
	"transferts_restant": {"libelle": "Restant", "unite": "", "def": "budget de transferts encore disponible"},
	"budget_transferts": {"libelle": "Budget de transferts", "unite": "", "def": "enveloppe d'achats encore disponible"},
	"salaires_joueurs": {"libelle": "Salaires joueurs", "unite": "periode", "def": "salaires des joueurs, hors cotisations"},
	"salaires_apres": {"libelle": "Salaires après signature", "unite": "periode", "def": "salaires des joueurs une fois ce contrat signé, hors cotisations"},
	"cotisations": {"libelle": "Cotisations", "unite": "periode", "def": "cotisations sur les salaires des joueurs"},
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

## Paie (décisions de Léo, 22/12/2026 : « il ne doit pas y avoir d'écart », « tout en base 52 semaines », puis « je suis ta
## recommandation » : pas d'arrondi à la centaine au mois ni à l'an) : Salaires joueurs, Cotisations et Masse totale
## (projection.gd payroll()) partent du total exact de la saison. An = ce total, à l'euro ; mois = an ÷ 12, à l'euro ;
## semaine = an ÷ 52, arrondie à la centaine pour la lecture (elle ne sert jamais de base au mois ni à l'an).
## `cle` : "paid" Salaires joueurs, "contributions" Cotisations, "charge" Masse totale ; montant dans la période des Réglages.
static func paie_periode(paie: Dictionary, cle: String) -> float:
	if SalaryDisplay.period == "weekly": return float(paie.get(cle + "_weekly", 0.0))
	var annuel := float(paie.get(cle + "_annual", float(paie.get(cle + "_weekly", 0.0)) * 52.0))
	return roundf(annuel / 12.0) if SalaryDisplay.period == "monthly" else roundf(annuel)

static func montant_paie_de(paie: Dictionary, cle: String) -> String:
	return SalaryDisplay._euros(paie_periode(paie, cle))

## Somme de salaires hebdomadaires de contrats (base 52) dans la période des Réglages, même règle que la paie.
static func montant_somme(hebdo: Variant) -> String:
	if not (hebdo is int or hebdo is float) or not is_finite(float(hebdo)): return "—"
	match SalaryDisplay.period:
		"monthly": return SalaryDisplay._euros(roundf(float(hebdo) * 52.0 / 12.0))
		"annual": return SalaryDisplay._euros(roundf(float(hebdo) * 52.0))
	return SalaryDisplay._euros(roundf(float(hebdo) / 100.0) * 100.0)

## « 10 183 680 € /an » : la même somme avec son unité.
static func somme(hebdo: Variant) -> String:
	return montant_somme(hebdo) + " " + SalaryDisplay.period_label(true)

## Repère de la ligue (plafond, limite, marge salariale) : toujours le total de la saison, comme la jauge de la barre du haut,
## quelle que soit la période des salaires. « 10,7 M€ » dès le million, « 515 k€ » en dessous.
static func montant_ligue(annuel: Variant) -> String:
	if not (annuel is int or annuel is float) or not is_finite(float(annuel)): return "—"
	var a := absf(float(annuel))
	var corps := ("%.1f M€" % (a / 1000000.0)).replace(".", ",") if a >= 999500.0 else "%d k€" % roundi(a / 1000.0) if a >= 1000.0 else "%d €" % roundi(a)
	return ("−" if float(annuel) < 0.0 and roundi(a) > 0 else "") + corps

## « Marge salariale 515 k€ » ; « plafond 10,7 M€ » (à côté d'un salaire par semaine, ajouter `unite("plafond")`).
static func marge_ligue(annuel: Variant) -> String:
	return libelle("marge_salariale") + " " + montant_ligue(annuel)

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
