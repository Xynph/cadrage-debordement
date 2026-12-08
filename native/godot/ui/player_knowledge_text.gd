extends RefCounted
## Lecture des seules informations publiées. Aucune fourchette n'est construite ici.
const POTENTIAL_COLOR := Color("ffb454")
const SeasonLabel = preload("res://ui/season_label.gd")

static func number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

static func _metadata(person: Dictionary) -> Dictionary:
	return person.knowledge if person.get("knowledge") is Dictionary else {}

static func owned(person: Dictionary, own_context: bool = false) -> bool:
	var knowledge: Variant = person.get("knowledge")
	if knowledge is Dictionary and knowledge.get("owned") is bool: return knowledge.owned
	return own_context

## Joueur d'un autre club vu en clair (option de carrière « Précises », défaut, décision de Léo du 25/11/2026) :
## qualités et notes au poste comme pour les nôtres ; Niveau et Potentiel restent l’estimation du staff (25/11).
static func exact(person: Dictionary, own_context: bool = false) -> bool:
	return owned(person,own_context) or _metadata(person).get("exact",false) == true

## Qualités visibles (exactes, ou en fourchette : knowledge.qualitesLargeur).
static func qualities_visible(person: Dictionary, own_context: bool = false) -> bool:
	var largeur: Variant = _metadata(person).get("qualitesLargeur")
	return exact(person,own_context) or (number(largeur) and float(largeur) > 0.0)

static func _unobserved(person: Dictionary, own_context: bool) -> bool:
	if exact(person,own_context) or _metadata(person).get("stage","") != "unobserved": return false
	# Option « Précises » : joueur jamais observé mais le staff en a une idée (fourchette large) : une lettre, qui peut se tromper.
	var largeur: Variant = _metadata(person).get("qualitesLargeur")
	return not (number(largeur) and float(largeur) > 0.0)

static func bounds(person: Dictionary, field: String, own_context: bool = false) -> Dictionary:
	if field in ["rating","note","roleNote"] and exact(person,own_context):
		var valeur_exacte: Variant = person.get(field)
		if number(valeur_exacte): return {"min":valeur_exacte,"max":valeur_exacte}
	if _unobserved(person,own_context): return {}
	var value: Variant = person.get("potentialRange" if field == "potential" else "ratingRange")
	if not value is Dictionary: return {}
	var minimum: Variant = value.get("min")
	var maximum: Variant = value.get("max")
	if not number(minimum) or not number(maximum) or float(minimum) < 0 or float(maximum) > 100 or float(minimum) >= float(maximum): return {}
	return {"min":minimum,"max":maximum}

static func _n(value: Variant) -> String:
	return str(value).trim_suffix(".0").replace(".",",")

static func text(person: Dictionary, field: String, own_context: bool = false) -> String:
	var value := bounds(person,field,own_context)
	if value.is_empty(): return "—"
	if value.min == value.max: return _n(value.min)
	return _n(value.min)+"–"+_n(value.max)

## Niveau et Potentiel : lettre du staff E- à S+ (notation façon FM, choix de Léo du 24/11), jamais le chiffre du moteur.
static func rating_text(person: Dictionary, own_context: bool = false) -> String:
	return load("res://ui/notation_staff.gd").texte_champ(person,"rating",owned(person,own_context))

static func potential_text(person: Dictionary) -> String:
	return load("res://ui/notation_staff.gd").texte_champ(person,"potential",owned(person))

static func potential_tooltip(person: Dictionary) -> String:
	var result := "Potentiel évolutif : un plafond possible, sans garantie de l’atteindre. Réévaluation à l’intersaison selon le travail, les performances, la progression et la personnalité."
	var review: Variant = person.get("potentialDevelopment")
	if owned(person) and review is Dictionary and review.get("label") is String:
		result += "\nBilan de la saison %s · %s" % [SeasonLabel.label(review.get("season","—")),str(review.label)]
	return result

static func sort_value(person: Dictionary, field: String, own_context: bool = false) -> Variant:
	var value := bounds(person,field,own_context)
	return value.min if not value.is_empty() else null

static func attributes_known(person: Dictionary, own_context: bool = false) -> bool:
	return qualities_visible(person,own_context)

static func range_delta(left: Dictionary, right: Dictionary, field: String, own_context: bool = false, right_own_context: Variant = null) -> String:
	var first := bounds(left,field,own_context)
	var second := bounds(right,field,own_context if right_own_context == null else bool(right_own_context))
	if first.is_empty() or second.is_empty(): return "Non comparable"
	var minimum: float = float(second.min)-float(first.max)
	var maximum: float = float(second.max)-float(first.min)
	var low := ("+" if minimum > 0 else "")+_n(minimum)
	var high := ("+" if maximum > 0 else "")+_n(maximum)
	return low if minimum == maximum else low+" à "+high
