extends RefCounted
## Amicaux du club (model.amicaux) montrés au calendrier, au Bureau et dans Traitement. Lecture seule : ils ne sont
## jamais dans model.calendar (classement, statistiques et préparation ne les voient pas).

const P = preload("res://ui/immersive08/projection.gd")

static func liste(model: Dictionary) -> Array:
	var valeur: Variant = model.get("amicaux")
	return valeur if valeur is Array else []

## La rencontre est-elle un amical (model.next le jour venu, ou une ligne de model.amicaux) ?
static func est(rencontre: Variant) -> bool:
	return rencontre is Dictionary and str(rencontre.get("competitionId", "")) == "amical"

## Match de la sélection dirigée joué avec les écrans du club (double poste, 11/12/2026) : model.next le jour venu.
static func selection(rencontre: Variant) -> bool:
	return rencontre is Dictionary and str(rencontre.get("competitionId", "")) == "selection"

## Hors championnat (amical ou sélection) : ni classement, ni rang, ni journée, ni presse.
static func hors_championnat(rencontre: Variant) -> bool:
	return est(rencontre) or selection(rencontre)

## Côté du manager dans la rencontre (0 : domicile, 1 : extérieur). Sélection : la nation dirigée (`international.nation`) ;
## les identifiants des deux équipes sont des index de rencontre, jamais ceux des clubs.
static func cote_nous(model: Dictionary, rencontre: Variant) -> int:
	if not rencontre is Dictionary: return 0
	if selection(rencontre):
		var nation := str(rencontre.get("international", {}).get("nation", ""))
		return 1 if not nation.is_empty() and str(rencontre.get("away", {}).get("nation", "")) == nation else 0
	var club_id: Variant = model.get("club", {}).get("id") if model.get("club") is Dictionary else null
	return 1 if club_id != null and rencontre.get("away", {}).get("id") == club_id else 0

## Le prochain amical quand c'est le prochain match du club (avant la prochaine rencontre officielle) ; {} sinon.
static func prochain(model: Dictionary) -> Dictionary:
	if liste(model).is_empty(): return {}
	var aujourdhui := str(model.get("meta", {}).get("calendarToday", ""))
	# Le jour venu, la rencontre du moteur est l'amical lui-même : il reste le prochain match.
	var rencontre := P.next_fixture(model)
	var officielle := "" if est(rencontre) else str(rencontre.get("date", ""))
	for amical: Dictionary in liste(model):
		if bool(amical.get("played", false)) or str(amical.get("date", "")) < aujourdhui: continue
		return amical if officielle.is_empty() or str(amical.date) < officielle else {}
	return {}

## Rencontres officielles (ordre du moteur gardé) avec les amicaux glissés à leur date.
static func avec(model: Dictionary, rencontres: Array) -> Array:
	var out := rencontres.duplicate()
	for amical: Dictionary in liste(model):
		var rang := 0
		while rang < out.size() and str(out[rang].get("date", "")) <= str(amical.date): rang += 1
		out.insert(rang, amical)
	return out
