extends RefCounted
## L'objectif de la saison, dit d'une seule façon partout (H4, 02/01/2027) : la place que le conseil NOTE
## (jalon de classement), jamais la phrase générale du catalogue. Lecture seule.
##   mot(12) → « Top 12 » · mot(1) → « Titre » · mot(14) → « 14e ou mieux » (« Top 14 » est un championnat).

static func mot(rang: int) -> String:
	if rang == 1: return "Titre"
	return "%de ou mieux" % rang if rang >= 14 else "Top %d" % rang

## Avec son article, au milieu d'une phrase : « le top 12 », « le titre », « la 14e place ».
static func groupe(rang: int) -> String:
	if rang == 1: return "le titre"
	return "la %de place" % rang if rang >= 14 else "le top %d" % rang

## Place notée par le conseil dans la carrière ouverte ; 0 si le modèle n'en porte pas.
static func rang(modele: Dictionary) -> int:
	var vie: Variant = modele.get("clubLife")
	var strategie: Variant = vie.get("clubStrategy") if vie is Dictionary else null
	var conseil: Variant = strategie.get("board") if strategie is Dictionary else null
	var jalons: Variant = conseil.get("objectives") if conseil is Dictionary else null
	if jalons is Array:
		for o: Variant in jalons:
			if o is Dictionary and str(o.get("type", "")) == "rank" and int(o.get("target", 0)) > 0: return int(o.target)
	return 0

## Au choix du club, avant la carrière : la place que le conseil demandera (catalogue, champ « attente ») ;
## un défi garde sa phrase et la précise ; sans le champ (club créé, ancien catalogue), la phrase du club.
static func creation(club: Dictionary, defi: Dictionary = {}) -> String:
	if not defi.is_empty():
		var but := str(defi.get("objectif", ""))
		var place := int(defi.get("rang", 0))
		if place <= 0 or but.begins_with("Top "): return but
		return "%s · %s" % [but, mot(place).to_lower()]
	var attente := int(club.get("attente", 0))
	return mot(attente) if attente > 0 else str(club.get("goal", "")).strip_edges()
