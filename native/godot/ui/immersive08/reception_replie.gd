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
const Messages = preload("res://ui/immersive08/reception_messages.gd")
const D = preload("res://ui/immersive08/primitives.gd")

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
		# B (onglets) : le courrier ouvert se lit à droite, la liste « À décider » ne le garde pas ; A et C le laissent en place.
		if message.id == state.selected and _variante() != "B": return false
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

## Éléments à dessiner dans l'ordre : {"entry": ligne, "court": bool} ou {"pile": clé, "libelle", "service", "nombre", "non_lus", "ouverte"}.
static func plan(app: Control, state: Dictionary, entries: Array) -> Array:
	var result: Array = []
	if not actif(state):
		for entry: Dictionary in entries: result.append({"entry": entry})
		return result
	var infos: Array = entries.filter(func(entry: Dictionary): return _a_savoir(app, state, entry))
	# Plus aucune décision : une coche verte en tête de liste (rien d'autre n'est dit).
	if not entries.is_empty() and not entries.any(func(entry: Dictionary): return entry.messages.any(func(message: Dictionary): return Reading.status(message, app.model).key != "info")):
		result.append({"vide": true})
	var decisions: Array = entries.filter(func(entry: Dictionary): return not entry in infos)
	if not state.get("infos_ouvertes") is Dictionary: state.infos_ouvertes = {}
	var ouvertes: Dictionary = state.infos_ouvertes
	match _variante():
		"B":
			# Vue par défaut = « À décider » ; les informations vivent sous l'onglet « À savoir ».
			for entry: Dictionary in decisions: result.append({"entry": entry})
		"C":
			var urgentes: Array = decisions.filter(func(entry: Dictionary): return entry.messages.any(func(message: Dictionary): return Reading.status(message, app.model).urgent))
			for entry: Dictionary in urgentes: result.append({"entry": entry})
			for entry: Dictionary in decisions:
				if not entry in urgentes: result.append({"entry": entry})
			for entry: Dictionary in infos: result.append({"entry": entry, "court": true})
		_:
			for entry: Dictionary in decisions: result.append({"entry": entry})
			var services: Array = []
			for entry: Dictionary in infos:
				var service: String = Canvas._service(entry.messages[0])
				if not service in services: services.append(service)
			for service: String in services:
				var groupe: Array = infos.filter(func(entry: Dictionary): return Canvas._service(entry.messages[0]) == service)
				var cle := "cat:" + service
				var pile := _pile(cle, groupe, state, ouvertes)
				pile.libelle = service
				pile.service = service
				result.append(pile)
				if pile.ouverte:
					for entry: Dictionary in groupe: result.append({"entry": entry})
	return result

static func _pile(cle: String, savoir: Array, state: Dictionary, ouvertes: Dictionary) -> Dictionary:
	var nombre := 0
	var non_lus := 0
	for entry: Dictionary in savoir:
		nombre += _nombre(entry)
		non_lus += _non_lus(state, entry)
	return {"pile": cle, "nombre": nombre, "non_lus": non_lus, "ouverte": ouvertes.get(cle, false)}

## Variante B : pastilles-filtres « À décider N » (la première) et « À savoir N » ; plus de pastille « À faire ».
static func onglets(filters: Array, counts: Dictionary) -> Array:
	if _variante() != "B": return filters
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

## La ligne-groupe (A) : « ▸ Médical 5 », icône et teinte de la catégorie, non lus à droite ; un clic ouvre ou referme.
static func ligne(rows: Control, app: Control, state: Dictionary, element: Dictionary) -> void:
	var cle: String = element.pile
	var ouverte: bool = element.ouverte
	var nombre: int = element.nombre
	var service: String = element.get("service", "")
	var teinte: Color = Messages.couleur(service) if not service.is_empty() else C.MUTED
	var id := "InboxInfosPile_" + cle.sha256_text().left(8)
	var bouton := C.button(("▾ " if ouverte else "▸ ") + "%s %d" % [element.get("libelle", "Informations"), nombre], func():
		state.infos_ouvertes[cle] = not ouverte
		Canvas._redraw(app, id), false, app.accent)
	bouton.name = id
	bouton.set_meta("pile_cle", cle)
	bouton.set_meta("pile_nombre", nombre)
	bouton.add_theme_font_size_override("font_size", maxi(13, C.px(22)))
	bouton.custom_minimum_size.y = C.px(46)
	bouton.alignment = HORIZONTAL_ALIGNMENT_LEFT
	bouton.add_theme_stylebox_override("normal", C.box(Color(C.PANEL, 0), Color(C.LINE, .35), 0, 22))
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: bouton.add_theme_color_override(key, teinte)
	rows.add_child(bouton)
	var barre := ColorRect.new()
	barre.color = teinte
	barre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bouton.add_child(barre)
	barre.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	barre.offset_right = C.px(4)
	if int(element.non_lus) > 0:
		var pastille := C.label("%d non lus" % int(element.non_lus), 23, C.MUTED, true, 600)
		pastille.name = "InboxInfosPileUnread"
		pastille.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pastille.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pastille.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pastille.offset_right = -C.px(18)
		pastille.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bouton.add_child(pastille)

## Ligne courte d'une information (C) : barre de famille, point si non lu, expéditeur, objet, heure ; une seule ligne.
static func ligne_courte(rows: Control, app: Control, state: Dictionary, message: Dictionary) -> void:
	var id := Canvas._row_id(message)
	var largeur := Canvas.LIST_WIDTH - 16
	var hauteur := 42.0
	var non_lu: bool = Canvas._any_unread(state.marks, message)
	var service := Canvas._service(message)
	var teinte: Color = Messages.couleur(service)
	var ligne := C.button("", func():
		state.selected = message.id
		Canvas._mark_members(state, message, "read", true)
		Canvas._redraw(app, id), false, app.accent)
	ligne.name = id
	ligne.set_meta("message_id", message.id)
	ligne.set_meta("message_text", message.text)
	ligne.set_meta("message_count", Canvas.members(message).size())
	ligne.custom_minimum_size = Vector2(largeur, hauteur) * C.density
	ligne.accessibility_name = "%s%s · %s" % ["Non lu · " if non_lu else "", message.get("subject", message.category), message.text]
	rows.add_child(ligne)
	load("res://ui/survol_ligne.gd").appliquer(ligne, message.id == state.selected, Color(C.PANEL, 0), app.accent)
	D.rect(ligne, Rect2(0, hauteur - 1, largeur, 1), Color(C.LINE, .35), 1).name = "RowRule"
	D.rect(ligne, Rect2(0, 0, 4, hauteur), teinte, 0).name = "InboxRowFamily"
	if non_lu: D.rect(ligne, Rect2(14, 15, 12, 12), teinte, 6).name = "UnreadDot"
	var expediteur: String = Canvas._sender(app, message)
	D.text(ligne, 36, 27, expediteur, 15, teinte, 600, 172).name = "InboxRowSender"
	var objet := str(message.get("subject", message.get("pack_subject", Canvas._subject(message.text))))
	D.text(ligne, 214, 27, objet, 17, C.IVORY if non_lu else Color(C.IVORY, .62), 700 if non_lu else 500, largeur - 214 - 100)
	var heure := str(message.get("hour", ""))
	if not heure.is_empty(): D.text(ligne, largeur - 18, 27, heure, 16, C.FAINT.lightened(.2), 500, 80, HORIZONTAL_ALIGNMENT_RIGHT, true).name = "InboxRowHour"

## Plus aucune décision (B) : une coche verte, rien d'autre.
static func vide(rows: Control) -> void:
	var boite := CenterContainer.new()
	boite.name = "InboxAucuneDecision"
	boite.custom_minimum_size = Vector2(0, C.px(260))
	boite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boite.add_child(C.icon("check", C.px(120), C.Charte.VERT_CLAIR))
	rows.add_child(boite)
