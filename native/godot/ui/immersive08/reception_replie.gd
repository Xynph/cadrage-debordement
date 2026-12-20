extends RefCounted
## Réception : les courriers « à savoir » (aucune réponse attendue, classe du moteur `savoir`, native/engine/courrier-classe.cjs)
## vivent sous leur propre onglet ; la vue « À décider » ne garde que les décisions, dans leur ordre. Rien n'est supprimé ni
## marqué lu : l'onglet ne fait que filtrer l'affichage (choix de Léo, 19/12/2026).
const C = preload("res://ui/immersive08/components.gd")
const Reading = preload("res://ui/immersive08/reception_reading.gd")

## Le repli ne vaut que pour la vue « Tous » sans filtre : un filtre (Infos, À faire, service…) montre tout ce qu'il nomme.
static func actif(state: Dictionary) -> bool:
	return int(state.get("folder", 0)) == 0 and str(state.get("activity_filter", "all")) == "all" and str(state.get("category", "Tous")) == "Tous"

## Ligne de la liste (entrée de `Canvas._entries`) dont aucun courrier n'attend de réponse.
static func _a_savoir(app: Control, entry: Dictionary) -> bool:
	for message: Dictionary in entry.messages:
		if Reading.status(message, app.model).key != "info": return false
	return true

## Éléments à dessiner dans l'ordre : {"entry": ligne} ou {"vide": true} (plus aucune décision : une coche verte en tête).
static func plan(app: Control, state: Dictionary, entries: Array) -> Array:
	var result: Array = []
	if not actif(state):
		for entry: Dictionary in entries: result.append({"entry": entry})
		return result
	var decisions: Array = entries.filter(func(entry: Dictionary): return not _a_savoir(app, entry))
	if not entries.is_empty() and decisions.is_empty(): result.append({"vide": true})
	for entry: Dictionary in decisions: result.append({"entry": entry})
	return result

## Pastilles-filtres « À décider N » (la première) et « À savoir N » ; plus de pastille « À faire ».
static func onglets(filters: Array, counts: Dictionary) -> Array:
	var result: Array = []
	var a_savoir: Array = []
	for filter: Array in filters:
		if filter[1] == "InboxActivity_todo": continue
		if filter[1] == "InboxActivity_info":
			filter[0] = "À savoir %d" % int(counts.info)
			a_savoir = filter
			continue
		if filter[1] == "InboxFolder0": filter[0] = "À décider %d" % (int(counts.todo) + int(counts.waiting))
		result.append(filter)
	# « À savoir » juste après « À décider » : les deux onglets se lisent ensemble ; la pastille « Non lus » vient après.
	if not a_savoir.is_empty(): result.insert(1, a_savoir)
	return result

## Plus aucune décision  : une coche verte, rien d'autre.
static func vide(rows: Control) -> void:
	var boite := CenterContainer.new()
	boite.name = "InboxAucuneDecision"
	boite.custom_minimum_size = Vector2(0, C.px(260))
	boite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var colonne := VBoxContainer.new()
	colonne.alignment = BoxContainer.ALIGNMENT_CENTER
	colonne.add_theme_constant_override("separation", C.px(14))
	colonne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var coche := C.icon("check", C.px(120), C.Charte.VERT_CLAIR)
	coche.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	colonne.add_child(coche)
	var mot := C.label("Plus rien à décider", 26, C.IVORY, true, 700)
	mot.name = "InboxAucuneDecisionMot"
	mot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	colonne.add_child(mot)
	boite.add_child(colonne)
	rows.add_child(boite)
