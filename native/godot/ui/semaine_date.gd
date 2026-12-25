extends RefCounted
## Semaine du moteur écrite en date : un manager retient « 24 janv. », pas « S23 ». Le calendrier du club donne la semaine et la
## date de chaque rencontre ; tout le reste s'en déduit. Sans rencontre datée, rend « sem. 23 » (numéro affiché = moteur + 1).
const MOIS := ["janv.", "févr.", "mars", "avril", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]
const MOIS_LONGS := ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre", "novembre", "décembre"]
const JOUR := 86400

static func _nombre(v: Variant) -> bool: return v is int or v is float

## Lundi de la semaine du moteur `semaine` (0 = première), en secondes ; -1 si le calendrier ne le dit pas.
static func _lundi(model: Dictionary, semaine: int) -> int:
	var rencontres: Variant = model.get("calendar")
	if not rencontres is Array: return -1
	for f: Variant in rencontres:
		if not f is Dictionary or not _nombre(f.get("week")): continue
		var date := str(f.get("date", "")).left(10)
		if date.length() != 10: continue
		var jour := int(Time.get_unix_time_from_datetime_string(date + "T00:00:00"))
		var rang := (int(Time.get_datetime_dict_from_unix_time(jour).weekday) + 6) % 7
		return jour + (semaine - int(f.week)) * 7 * JOUR - rang * JOUR
	return -1

static func _ecrire(instant: int, longs: bool) -> String:
	var d := Time.get_datetime_dict_from_unix_time(instant)
	return "%s %s" % ["1er" if int(d.day) == 1 else str(int(d.day)), (MOIS_LONGS if longs else MOIS)[int(d.month) - 1]]

## Début de la semaine du moteur (un fait daté de cette semaine) : « 12 oct. ».
static func debut(model: Dictionary, semaine: int, longs: bool = false) -> String:
	var lundi := _lundi(model, semaine)
	return ("semaine %d" if longs else "sem. %d") % (semaine + 1) if lundi < 0 else _ecrire(lundi, longs)

## Échéance donnée en numéro affiché (jalons du conseil : 46 = dernière semaine) : le dimanche qui la clôt, « 27 juin ».
static func echeance(model: Dictionary, affichee: int, longs: bool = false) -> String:
	var lundi := _lundi(model, affichee - 1)
	return ("semaine %d" if longs else "sem. %d") % affichee if lundi < 0 else _ecrire(lundi + 6 * JOUR, longs)
