extends RefCounted
## Un visage par personne : source unique des portraits. Tout écran dessine par GameSkin.portrait (ou portrait_lazy), qui
## demande ici l'apparence de la personne : celle de sa fiche dans la carrière (effectif, staff de tous les clubs, candidats,
## dirigeants), jamais celle d'une ligne recopiée à moitié. Une personne inconnue d'ici garde l'apparence de sa ligne, que le
## moteur a déjà posée (portrait-looks.cjs).
## Exemple : `Visages.de({"id": "pres-29", "name": "…"})` rend la même apparence que l'organigramme.

const APPARENCE := ["appearanceId", "appearanceBuild", "appearanceBankVersion", "appearanceAge", "sourcePlayerId", "portraitRole", "age"]

static var _app: WeakRef
static var _modele: Variant
static var _personnes: Dictionary = {}
static var _noms: Dictionary = {}

## Écran principal dont le modèle sert d'annuaire (main_moteur.gd).
static func suivre(app: Object) -> void:
	_app = weakref(app)
	_modele = null

static func _annuaire() -> Dictionary:
	var app: Object = _app.get_ref() if _app != null else null
	var modele: Variant = app.get("model") if app != null else null
	if not modele is Dictionary:
		_modele = null
		_personnes = {}
		_noms = {}
	elif _modele == null or not is_same(_modele, modele):
		_modele = modele
		_lire(modele)
	return _personnes

static func _lire(modele: Dictionary) -> void:
	_personnes = {}
	_noms = {}
	var vie: Dictionary = modele.get("clubLife") if modele.get("clubLife") is Dictionary else {}
	var carriere: Dictionary = vie.get("staffCareer") if vie.get("staffCareer") is Dictionary else {}
	_ranger(modele.get("squad"), false)
	var staff: Variant = modele.get("staff")
	if staff is Dictionary and staff.get("teams") is Array:
		for equipe: Variant in staff.teams:
			if equipe is Dictionary: _ranger(equipe.get("members"), true)
	for cle: String in ["candidates", "market"]: _ranger(carriere.get(cle), true)
	var direction: Variant = vie.get("visagesDirection")
	if direction is Dictionary:
		for id: String in direction: _personnes[id] = direction[id]

static func _ranger(liste: Variant, du_staff: bool) -> void:
	if not liste is Array: return
	for p: Variant in liste:
		if not p is Dictionary: continue
		var id := str(p.get("id", ""))
		if id.is_empty() or _personnes.has(id): continue
		_personnes[id] = p
		if du_staff: continue
		var nom := str(p.get("name", ""))
		_noms[nom] = "" if _noms.has(nom) else id

## Dirigeant du club joué (« pres », « ds », « tres », « com », « form ») : {id, apparence} ; vide sans la donnée.
static func dirigeant(cle: String) -> Dictionary:
	var vie: Variant = _modele.get("clubLife") if _annuaire().size() > 0 and _modele is Dictionary else null
	var direction: Variant = vie.get("visagesDirection") if vie is Dictionary else null
	if direction is Dictionary:
		for id: String in direction:
			if str(direction[id].get("cle", "")) == cle: return direction[id]
	return {}

## Titulaire d'une fonction du staff du club joué (« doctor »…), le premier que le moteur y range ; vide s'il n'y en a pas.
static func fonction(cle: String) -> Dictionary:
	var vie: Variant = _modele.get("clubLife") if _annuaire().size() > 0 and _modele is Dictionary else null
	var services: Variant = vie.get("staffServices") if vie is Dictionary else null
	if not services is Dictionary: return {}
	for s: Variant in services.get("services", []):
		for f: Variant in s.get("fonctions", []):
			if str(f.get("cle", "")) != cle: continue
			for id: Variant in f.get("ids", []):
				if _personnes.has(str(id)): return _personnes[str(id)]
	return {}

static func photo(personne: Dictionary) -> String:
	var identite: Variant = personne.get("identity")
	var chemin: Variant = personne.get("portraitPath", identite.get("portraitPath") if identite is Dictionary else null)
	return str(chemin) if chemin != null else ""

## Identifiant d'une personne nommée sans identifiant : le joueur de l'effectif de ce nom, s'il est seul à le porter.
static func _identifiant(personne: Dictionary) -> String:
	var id: Variant = personne.get("id")
	if id != null and not str(id).is_empty(): return str(id)
	_annuaire()
	return str(_noms.get(str(personne.get("name", "")), ""))

## La personne avec l'apparence à dessiner. Une photo déjà donnée (pack d'identités) passe toujours d'abord.
## `visageFixe` : aperçu d'une carrière à créer, où la carrière ouverte n'a rien à dire.
static func de(personne: Dictionary) -> Dictionary:
	if personne.has("visageFixe"): return personne
	var id := _identifiant(personne)
	if id.is_empty(): return personne
	var connu: Variant = _annuaire().get(id)
	# Dirigeant d'un autre club : toujours un portrait de dirigeant, au même âge d'un écran à l'autre.
	if connu == null and (id.begins_with("pres-") or id.begins_with("ds-")): connu = {"id": id, "portraitRole": "staff", "age": 61 if id.begins_with("pres-") else 52}
	if connu == null or is_same(connu, personne): return personne
	var vu := personne.duplicate()
	vu["id"] = id
	for cle: String in APPARENCE:
		if connu.get(cle) != null: vu[cle] = connu[cle]
		elif cle != "age" and cle != "portraitRole": vu.erase(cle)
	# Un membre du staff a un portrait d'adulte même quand la ligne ne dit pas son rôle.
	if connu.get("role") is String and not connu.has("pos"): vu["portraitRole"] = "staff"
	if photo(vu).is_empty() and not photo(connu).is_empty(): vu["portraitPath"] = photo(connu)
	return vu

## Ce qui est dessiné pour cette personne, en une chaîne (contrôle « même personne, même visage ») : la photo, sinon l'image de
## la banque et sa composition.
static func empreinte(personne: Dictionary) -> String:
	return dessin(de(personne))

static func dessin(vu: Dictionary) -> String:
	var image := photo(vu)
	if not image.is_empty(): return image
	var d: Dictionary = preload("res://ui/regen_portrait.gd").describe(vu)
	return "%s:%d:%s" % [d.atlas if d.get("bankVersion", 1) == 2 else str(d.atlas) + "-1", d.cell, d.appearanceId]
