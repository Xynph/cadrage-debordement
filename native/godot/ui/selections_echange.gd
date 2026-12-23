extends RefCounted
## Groupe du sélectionneur (22/12/2026) : petite fenêtre ouverte depuis la feuille de match de la sélection. À gauche les
## convoqués, à droite les joueurs appelables ; un convoqué puis un joueur (deux clics, dans l'ordre voulu), ou l'un glissé
## sur l'autre : échange un pour un, enregistré par le moteur (`national_set_groupe`). Lecture : `national_groupe`.
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const Visuel = preload("res://ui/selections_visuel.gd")
const Notation = preload("res://ui/notation_staff.gd")

const FENETRE := "SelectionsPetiteFenetre"

## Rassemblement en cours de la sélection dirigée ; vide sinon.
static func rassemblement(international: Dictionary) -> Dictionary:
	for camp: Variant in international.get("callups", []):
		if camp is Dictionary and str(camp.get("nation", "")) == str(international.get("nation", "")): return camp
	return {}

## Liste annoncée du prochain rassemblement (avant son premier jour) ; vide sinon.
static func annonce(international: Dictionary) -> Dictionary:
	var liste: Variant = international.get("annonce")
	return liste if liste is Dictionary else {}

static func ouvrir(app: Control) -> void:
	if app.waiting: return
	var inter: Dictionary = app.model.get("international", {})
	var etat := {"sortant": "", "entrant": "", "groupe": {}}
	var calque: Control = Visuel.fenetre(app, "GROUPE", str(inter.get("nation", "")), Charte.REPOS, func(col: VBoxContainer):
		var corps := C.h(18)
		corps.name = "GroupeCorps"
		corps.custom_minimum_size.y = minf(app.get_viewport_rect().size.y * .66, float(C.px(860)))
		col.add_child(corps))
	calque.set_meta("groupe", etat)
	var cadre := calque.find_child("SelectionsPetiteFenetreCadre", true, false) as Control
	if cadre != null: cadre.custom_minimum_size.x = minf(app.get_viewport_rect().size.x * .8, float(C.px(1360)))
	_lire(app, calque)

## La fenêtre survit aux redessins de la page : elle attend la réponse du moteur, puis se remplit.
static func _reponse(app: Control, calque: Control) -> bool:
	while is_instance_valid(app) and app.is_inside_tree() and app.waiting: await app.get_tree().process_frame
	return is_instance_valid(app) and is_instance_valid(calque) and calque.is_inside_tree()

static func _lire(app: Control, calque: Control) -> void:
	if not app._command("national_groupe", {}): return
	if not await _reponse(app, calque): return
	var recu: Variant = app.model.get("nationalGroupe")
	if not app.bridge.last_response_ok or not recu is Dictionary:
		Visuel._fermer_fenetre(app)
		return
	calque.get_meta("groupe").groupe = recu
	_remplir(app, calque)

static func _echanger(app: Control, calque: Control) -> void:
	var etat: Dictionary = calque.get_meta("groupe")
	if app.waiting or str(etat.sortant).is_empty() or str(etat.entrant).is_empty(): return
	var parti: bool = app._command("national_set_groupe", {"sortant": etat.sortant, "entrant": etat.entrant})
	etat.sortant = ""
	etat.entrant = ""
	if parti and await _reponse(app, calque): _lire(app, calque)

static func _choisir(app: Control, calque: Control, cote: String, id: String) -> void:
	var etat: Dictionary = calque.get_meta("groupe")
	if app.waiting: return
	etat[cote] = "" if str(etat[cote]) == id else id
	if not str(etat.sortant).is_empty() and not str(etat.entrant).is_empty(): _echanger(app, calque)
	else: _remplir(app, calque)

static func _remplir(app: Control, calque: Control) -> void:
	var corps := calque.find_child("GroupeCorps", true, false) as Control
	if corps == null: return
	var etat: Dictionary = calque.get_meta("groupe")
	var groupe: Dictionary = etat.groupe
	var defilements := {}
	for ancien: Node in corps.find_children("Groupe*Liste", "ScrollContainer", true, false): defilements[str(ancien.name)] = (ancien as ScrollContainer).scroll_vertical
	for enfant in corps.get_children():
		corps.remove_child(enfant)
		enfant.queue_free()
	var notation: Dictionary = load("res://ui/immersive08/tactics_nation.gd").notation(app)
	# Avant le rassemblement, aucun convoqué n'est encore dans la sélection : les lettres se lisent parmi la liste.
	if Array(notation.get("squad", [])).is_empty(): notation.squad = Array(groupe.get("convoques", []))
	var convoques: Array = Array(groupe.get("convoques", [])).duplicate()
	convoques.sort_custom(func(a: Dictionary, b: Dictionary): return [int(a.get("fam", 0)), str(a.get("name", ""))] < [int(b.get("fam", 0)), str(b.get("name", ""))])
	# Un convoqué choisi : les joueurs de sa ligne d'abord, dans l'ordre du staff.
	var famille := -1
	for p: Dictionary in convoques:
		if str(p.id) == str(etat.sortant): famille = int(p.get("fam", -1))
	var candidats: Array = Array(groupe.get("candidats", []))
	if famille >= 0: candidats = candidats.filter(func(p: Dictionary): return int(p.get("fam", -1)) == famille) + candidats.filter(func(p: Dictionary): return int(p.get("fam", -1)) != famille)
	_colonne(app, calque, corps, "Convoqués", convoques, "sortant", notation)
	_colonne(app, calque, corps, "Appelables", candidats, "entrant", notation)
	Visuel.marquer(corps)
	for nom: String in defilements:
		var liste := corps.find_child(nom, true, false) as ScrollContainer
		if liste != null and not (nom == "GroupeEntrantListe" and famille >= 0): liste.set_deferred("scroll_vertical", defilements[nom])

static func _colonne(app: Control, calque: Control, corps: Control, titre: String, joueurs: Array, cote: String, notation: Dictionary) -> void:
	var col := C.v(8)
	C.fill(col, true)
	corps.add_child(col)
	col.add_child(C.label("%s · %d" % [titre, joueurs.size()] if cote == "sortant" else titre, 22, Charte.IVOIRE_2, true, 700))
	var defile := ScrollContainer.new()
	defile.name = "Groupe%sListe" % cote.capitalize()
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	C.fill(defile, true)
	col.add_child(defile)
	var lignes := C.v(2)
	C.fill(lignes)
	defile.add_child(lignes)
	for p: Dictionary in joueurs: lignes.add_child(_ligne(app, calque, p, cote, notation))

static func _ligne(app: Control, calque: Control, p: Dictionary, cote: String, notation: Dictionary) -> Button:
	var etat: Dictionary = calque.get_meta("groupe")
	var id := str(p.get("id", ""))
	var choisi := str(etat[cote]) == id
	var bouton := Button.new()
	bouton.name = ("GroupeConvoque_" if cote == "sortant" else "GroupeAppelable_") + id.validate_node_name()
	bouton.set_meta("joueur", id)
	bouton.custom_minimum_size.y = maxi(28, C.px(C.reach(46)))
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.disabled = p.get("joue", false) == true
	for style: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var fond := Charte.PANNEAU_3 if style in ["hover", "pressed"] else Charte.PANNEAU_2
		bouton.add_theme_stylebox_override(style, C.box(fond if style != "focus" else Color.TRANSPARENT, Charte.IVOIRE if choisi or style == "focus" else Color.TRANSPARENT, Charte.RAYON_PETIT, 0))
	var rangee := C.h(C.px(10))
	rangee.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rangee.offset_left = C.px(12)
	rangee.offset_right = -C.px(12)
	bouton.add_child(rangee)
	var note: Dictionary = Notation.resume(notation, p, cote == "sortant").niveau_note
	var porte := Control.new()
	porte.custom_minimum_size = Vector2(Notation.largeur_note(note, 32.0), 32.0) * C.density
	porte.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Notation.pastille_note(porte, 0, 16.0, note, 32.0, "GroupeNiveau")
	rangee.add_child(porte)
	var nom := C.label(str(p.get("name", "")), 21, Charte.IVOIRE, true, 800)
	C.fill(nom)
	nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	rangee.add_child(nom)
	var marque := "A joué" if p.get("joue", false) else ("Blessé" if p.get("blesse", false) else ("Suspendu" if p.get("suspendu", false) else ""))
	if not marque.is_empty(): rangee.add_child(C.label(marque, 18, Charte.IVOIRE_2 if marque == "A joué" else Charte.PERTE, true, 700))
	rangee.add_child(C.label("%s · %s" % [str(p.get("pos", "—")), str(int(p.age)) + " ans" if p.has("age") else "—"], 18, Charte.IVOIRE_2, true, 600))
	for enfant: Node in rangee.get_children():
		if enfant is Label: (enfant as Label).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	load("res://ui/selections_vue.gd")._ignorer(rangee)
	bouton.accessibility_name = "%s · %s" % [str(p.get("name", "")), str(p.get("pos", ""))]
	if bouton.disabled: return bouton
	bouton.pressed.connect(func(): _choisir(app, calque, cote, id))
	# Glisser un joueur d'une colonne sur un joueur de l'autre : même échange.
	bouton.set_drag_forwarding(func(_ou: Vector2) -> Variant:
		var apercu := C.label(str(p.get("name", "")), 21, Charte.IVOIRE, true, 800)
		bouton.set_drag_preview(apercu)
		return {"groupe_selection": cote, "id": id},
	func(_ou: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.has("groupe_selection") and str(data.groupe_selection) != cote,
	func(_ou: Vector2, data: Variant) -> void:
		etat[str(data.groupe_selection)] = str(data.id)
		etat[cote] = id
		_echanger(app, calque))
	return bouton
