extends RefCounted
## Réception : les courriers « à savoir » (aucune réponse attendue, classe du moteur `savoir`, native/engine/courrier-classe.cjs)
## repliés derrière une seule ligne cliquable ; les décisions restent en vue, dans leur ordre. Rien n'est supprimé ni marqué
## lu : la ligne ne fait que masquer l'affichage. Trois mises en page à choisir (propositions du 19/12/2026) :
##   A « sous les décisions » : toutes les décisions d'abord, une ligne, puis les informations quand elle est ouverte ;
##   B « une ligne par jour » : chaque journée garde ses décisions, puis sa propre ligne d'informations ;
##   C « ligne en tête » : une ligne tout en haut de la liste, la liste ouverte reprend l'ordre du temps.
const C = preload("res://ui/immersive08/components.gd")
const Reading = preload("res://ui/immersive08/reception_reading.gd")
const Canvas = preload("res://ui/immersive08/reception_canvas.gd")

## Mise en page active (A, B ou C) ; CD_COURRIER_REPLIE la force pour les captures.
static var variante := "A"

static func _variante() -> String:
	var forcee := OS.get_environment("CD_COURRIER_REPLIE")
	return forcee if forcee in ["A", "B", "C"] else variante

## Le repli ne vaut que pour la vue « Tous » sans filtre : un filtre (Infos, À faire, service…) montre tout ce qu'il nomme.
static func actif(state: Dictionary) -> bool:
	return int(state.get("folder", 0)) == 0 and str(state.get("activity_filter", "all")) == "all" and str(state.get("category", "Tous")) == "Tous"

## Ligne de la liste (entrée de `Canvas._entries`) dont aucun courrier n'attend de réponse ; jamais celle du courrier ouvert.
static func _a_savoir(app: Control, state: Dictionary, entry: Dictionary) -> bool:
	for message: Dictionary in entry.messages:
		if message.id == state.selected: return false
		if Reading.status(message, app.model).key != "info": return false
	return true

static func _nombre(entry: Dictionary) -> int:
	if entry.get("selections", false) or not entry.get("single", false): return entry.messages.size()
	return Canvas.members(entry.messages[0]).size()

static func _non_lus(state: Dictionary, entry: Dictionary) -> int:
	var total := 0
	for message: Dictionary in entry.messages:
		for id: String in Canvas.members(message):
			if not state.marks.get(id, {}).get("read", false): total += 1
	return total

## Éléments à dessiner dans l'ordre : {"entry": ligne} ou {"pile": clé, "nombre": N, "non_lus": M, "ouverte": bool}.
static func plan(app: Control, state: Dictionary, entries: Array) -> Array:
	var result: Array = []
	if not actif(state):
		for entry: Dictionary in entries: result.append({"entry": entry})
		return result
	var infos: Array = entries.filter(func(entry: Dictionary): return _a_savoir(app, state, entry))
	if infos.is_empty():
		for entry: Dictionary in entries: result.append({"entry": entry})
		return result
	if not state.get("infos_ouvertes") is Dictionary: state.infos_ouvertes = {}
	var ouvertes: Dictionary = state.infos_ouvertes
	match _variante():
		"B":
			var jours: Array = []
			for entry: Dictionary in entries:
				if not entry.section in jours: jours.append(entry.section)
			for jour: String in jours:
				var du_jour: Array = entries.filter(func(entry: Dictionary): return entry.section == jour)
				var savoir: Array = du_jour.filter(func(entry: Dictionary): return entry in infos)
				for entry: Dictionary in du_jour:
					if not entry in savoir: result.append({"entry": entry})
				if savoir.is_empty(): continue
				result.append(_pile("jour:" + jour, savoir, state, ouvertes))
				if ouvertes.get("jour:" + jour, false):
					for entry: Dictionary in savoir: result.append({"entry": entry})
		"C":
			result.append(_pile("tout", infos, state, ouvertes))
			var ouverte: bool = ouvertes.get("tout", false)
			for entry: Dictionary in entries:
				if ouverte or not entry in infos: result.append({"entry": entry})
		_:
			for entry: Dictionary in entries:
				if not entry in infos: result.append({"entry": entry})
			result.append(_pile("tout", infos, state, ouvertes))
			if ouvertes.get("tout", false):
				for entry: Dictionary in infos: result.append({"entry": entry})
	return result

static func _pile(cle: String, savoir: Array, state: Dictionary, ouvertes: Dictionary) -> Dictionary:
	var nombre := 0
	var non_lus := 0
	for entry: Dictionary in savoir:
		nombre += _nombre(entry)
		non_lus += _non_lus(state, entry)
	return {"pile": cle, "nombre": nombre, "non_lus": non_lus, "ouverte": ouvertes.get(cle, false)}

## La ligne unique : « ▸ 12 informations », pastille des non lus à droite ; un clic ouvre ou referme.
static func ligne(rows: Control, app: Control, state: Dictionary, element: Dictionary) -> void:
	var cle: String = element.pile
	var ouverte: bool = element.ouverte
	var nombre: int = element.nombre
	var id := "InboxInfosPile" if cle == "tout" else "InboxInfosPile_" + cle.sha256_text().left(8)
	var mot := "information" if nombre == 1 else "informations"
	var bouton := C.button(("▾ " if ouverte else "▸ ") + "%d %s" % [nombre, mot], func():
		state.infos_ouvertes[cle] = not ouverte
		Canvas._redraw(app, id), false, app.accent)
	bouton.name = id
	bouton.set_meta("pile_cle", cle)
	bouton.set_meta("pile_nombre", nombre)
	bouton.add_theme_font_size_override("font_size", maxi(12, C.px(18)))
	bouton.custom_minimum_size.y = C.px(46)
	bouton.alignment = HORIZONTAL_ALIGNMENT_LEFT
	bouton.add_theme_stylebox_override("normal", C.box(Color(C.PANEL, 0), Color(C.LINE, .35), 0, 22))
	rows.add_child(bouton)
	if int(element.non_lus) > 0:
		var pastille := C.label("%d non lus" % int(element.non_lus), 15, C.MUTED, true, 600)
		pastille.name = "InboxInfosPileUnread"
		pastille.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pastille.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pastille.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pastille.offset_right = -C.px(18)
		pastille.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bouton.add_child(pastille)
