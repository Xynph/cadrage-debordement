extends RefCounted
## Amicaux du club (model.amicaux) montrés au calendrier, au Bureau et dans Traitement. Lecture seule : ils ne sont
## jamais dans model.calendar (classement, statistiques et préparation ne les voient pas).

const P = preload("res://ui/immersive08/projection.gd")

static func liste(model: Dictionary) -> Array:
	var valeur: Variant = model.get("amicaux")
	return valeur if valeur is Array else []

## Le prochain amical quand c'est le prochain match du club (avant la prochaine rencontre officielle) ; {} sinon.
static func prochain(model: Dictionary) -> Dictionary:
	if liste(model).is_empty(): return {}
	var aujourdhui := str(model.get("meta", {}).get("calendarToday", ""))
	var officielle := str(P.next_fixture(model).get("date", ""))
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
