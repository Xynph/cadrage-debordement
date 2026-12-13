extends RefCounted
## Feuilles détaillées du club, saison en cours. Le poste principal est celui de l'effectif actuel.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Champs = preload("res://ui/immersive08/champs_charte.gd")
const Link = preload("res://ui/entity_link.gd")
const NotesMatch = preload("res://ui/notes_match.gd")
const Postes = preload("res://ui/immersive08/squad_socle.gd")
const Survol = preload("res://ui/survol_ligne.gd")

const MINUTES_COMPARABLES := 80
const COLONNES := [
	["JOUEUR", 0, 384], ["MATCHS", 397, 88], ["MINUTES", 505, 112], ["ESSAIS / 80", 639, 175],
	["MÈTRES / 80", 835, 178], ["PLAQ. RÉUSSIS / TENTÉS", 1033, 286],
]

static func construire(card: Panel, app: Control, joueur: Dictionary, nom_competition: Callable) -> void:
	var model: Dictionary = app.model
	var id := str(joueur.get("id", ""))
	var postes := Postes.primary_numbers(joueur)
	var groupe: Array[Dictionary] = [joueur]
	for autre: Dictionary in model.get("squad", []):
		if str(autre.get("id", "")) != id and not postes.is_empty() and Postes.primary_numbers(autre) == postes:
			groupe.append(autre)

	var feuilles := {}
	var competitions := {}
	for membre: Dictionary in groupe:
		var lignes: Variant = NotesMatch.joueur(model, str(membre.id)).get("historique")
		var par_competition := {}
		if lignes is Array:
			for ligne: Variant in lignes:
				if not _ligne_valide(ligne): continue
				var code := str(ligne.competitionId)
				if not competitions.has(code): competitions[code] = str(nom_competition.call(model, ligne))
				if not par_competition.has(code): par_competition[code] = []
				par_competition[code].append(ligne)
		feuilles[str(membre.id)] = par_competition

	var perimetre := D.text(card, 24, 91, "POSTE PRINCIPAL ACTUEL · " + Postes.primary_caption(joueur) + " · Saison en cours", 20, C.IVORY, 600, 1010)
	perimetre.name = "PosteStatsPerimetre"
	perimetre.tooltip_text = "Coéquipiers du même poste principal actuel · saison en cours · matchs détaillés au club"
	perimetre.mouse_filter = Control.MOUSE_FILTER_PASS
	var etat := D.text(card, 1090, 39, "", 18, C.MUTED, 600, 400, HORIZONTAL_ALIGNMENT_RIGHT)
	etat.name = "PosteStatsEtat"
	if competitions.is_empty():
		etat.text = "AUCUNE FEUILLE"
		return

	var selection := OptionButton.new()
	selection.name = "PosteStatsCompetition"
	selection.accessibility_name = "Compétition · performances par poste"
	selection.fit_to_longest_item = false
	Champs.liste(selection)
	for style: String in ["normal", "hover"]:
		var fond := selection.get_theme_stylebox(style)
		fond.set_content_margin(SIDE_TOP, C.px(3))
		fond.set_content_margin(SIDE_BOTTOM, C.px(3))
	for code: String in competitions:
		var libelle := str(competitions[code])
		selection.add_item(libelle if not libelle.is_empty() else code)
		selection.set_item_metadata(selection.item_count - 1, code)
		if code == str(app.management_ui.get("fiche_stats_competition", "")):
			selection.select(selection.item_count - 1)
	if selection.selected < 0: selection.select(0)
	card.add_child(selection)
	D.place(selection, Rect2(1118, 8, 528, 42))

	for i in COLONNES.size():
		var col: Array = COLONNES[i]
		var bord: int = 0 if i == 0 else col[2]
		var alignement := HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		D.text(card, 24 + col[1] + bord, 126, col[0], 18, C.MUTED, 600, col[2], alignement)
	D.line(card, Vector2(24, 134), Vector2(1646, 134))

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	card.add_child(scroll)
	D.place(scroll, Rect2(24, 140, 1622, 102))
	var liste := C.v(1)
	liste.name = "PosteStatsLignes"
	C.fill(liste)
	scroll.add_child(liste)
	var afficher := func(index: int) -> void:
		var code := str(selection.get_item_metadata(index))
		_lignes(app, groupe, feuilles, code, liste, etat)
		scroll.scroll_vertical = 0
	selection.item_selected.connect(func(index: int) -> void:
		app.management_ui.fiche_stats_competition = str(selection.get_item_metadata(index))
		afficher.call(index))
	afficher.call(selection.selected)

static func _compte(valeur: Variant) -> bool:
	return (valeur is int or valeur is float) and is_finite(float(valeur)) and valeur >= 0 and valeur == floorf(float(valeur))

static func _ligne_valide(ligne: Variant) -> bool:
	return ligne is Dictionary and ligne.get("competitionId") is String and not ligne.competitionId.is_empty() and _compte(ligne.get("minutes")) and ligne.minutes > 0

static func _calculer(lignes: Array) -> Dictionary:
	var total := {"matchs": lignes.size(), "minutes": 0, "essais": 0, "essais_min": 0, "metres": 0, "metres_min": 0, "reussis": 0, "tentes": 0, "plaq_min": 0}
	for ligne: Dictionary in lignes:
		var minutes := int(ligne.minutes)
		total.minutes += minutes
		if _compte(ligne.get("essais")):
			total.essais += int(ligne.essais)
			total.essais_min += minutes
		var manques_connus := _compte(ligne.get("plaquagesManques"))
		# Avant la feuille commune, les mètres de la fiche ne comptaient que les courses du journal.
		var feuille_commune := manques_connus or _compte(ligne.get("courses")) or _compte(ligne.get("passes"))
		if feuille_commune and _compte(ligne.get("metres")):
			total.metres += int(ligne.metres)
			total.metres_min += minutes
		if manques_connus and _compte(ligne.get("plaquages")):
			total.reussis += int(ligne.plaquages)
			total.tentes += int(ligne.plaquages) + int(ligne.plaquagesManques)
			total.plaq_min += minutes
	return total

static func _lignes(app: Control, groupe: Array[Dictionary], feuilles: Dictionary, code: String, liste: VBoxContainer, etat: Label) -> void:
	for enfant: Node in liste.get_children():
		liste.remove_child(enfant)
		enfant.queue_free()
	var joueur := groupe[0]
	var total := _calculer(feuilles[str(joueur.id)].get(code, []))
	if total.matchs == 0:
		etat.text = "AUCUNE FEUILLE"
		etat.tooltip_text = ""
		return
	_ligne(app, liste, joueur, total, true)
	if total.minutes < MINUTES_COMPARABLES:
		etat.text = "ÉCHANTILLON INSUFFISANT"
		etat.tooltip_text = "Comparaison à partir de %d minutes détaillées dans la même compétition." % MINUTES_COMPARABLES
		etat.mouse_filter = Control.MOUSE_FILTER_PASS
		return

	var pairs: Array[Dictionary] = []
	for i in range(1, groupe.size()):
		var pair := groupe[i]
		var stats := _calculer(feuilles[str(pair.id)].get(code, []))
		if stats.minutes >= MINUTES_COMPARABLES:
			pairs.append({"joueur": pair, "total": stats})
	pairs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.total.minutes != b.total.minutes: return a.total.minutes > b.total.minutes
		return str(a.joueur.id) < str(b.joueur.id))
	for pair: Dictionary in pairs:
		_ligne(app, liste, pair.joueur, pair.total, false)
	etat.text = "COMPARAISON INDISPONIBLE" if pairs.is_empty() else ""
	etat.tooltip_text = etat.text

static func _duree(minutes: int) -> String:
	return "%d′" % minutes

static func _couverture(valeur: String, minutes: int, total: int) -> String:
	return valeur + (" · " + _duree(minutes) if minutes < total else "")

static func _par_80(valeur: int, minutes: int, total: int) -> String:
	if minutes == 0: return "—"
	if minutes < MINUTES_COMPARABLES: return _couverture("%d total" % valeur, minutes, total)
	var equivalent := 80.0 * valeur / minutes
	var texte := ("%.1f" % equivalent).replace(".", ",").trim_suffix(",0")
	return _couverture(texte, minutes, total)

static func _ligne(app: Control, liste: VBoxContainer, joueur: Dictionary, total: Dictionary, consulte: bool) -> void:
	var rangee := Control.new()
	var id := str(joueur.id)
	rangee.name = "PosteStats_" + id.validate_node_name()
	rangee.custom_minimum_size.y = C.px(32)
	liste.add_child(rangee)
	var fond: Control = Survol.rayure(rangee, rangee.get_index())
	if fond != null:
		fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var nom := str(joueur.get("name", ""))
	if consulte:
		D.text(rangee, 4, 22, nom, 18, C.IVORY, 700, 384)
	else:
		var lien := Link.name_link(app, rangee, Rect2(0, 0, 384, 32), "player", id, nom, 18, C.IVORY)
		lien.set_meta("immersive_style_applied", true)
	var plaque := "—" if total.plaq_min == 0 else _couverture("%d/%d" % [total.reussis, total.tentes], total.plaq_min, total.minutes)
	var cellules := [
		["Matchs", str(total.matchs), "1 match détaillé" if total.matchs == 1 else "%d matchs détaillés" % total.matchs],
		["Minutes", _duree(total.minutes), "1 minute détaillée" if total.minutes == 1 else "%d minutes détaillées" % total.minutes],
		["Essais", _par_80(total.essais, total.essais_min, total.minutes), "%d essai%s sur %d minute%s" % [total.essais, "" if total.essais == 1 else "s", total.essais_min, " renseignée" if total.essais_min == 1 else "s renseignées"]],
		["Metres", _par_80(total.metres, total.metres_min, total.minutes), "%d mètre%s sur %d minute%s" % [total.metres, "" if total.metres == 1 else "s", total.metres_min, " renseignée" if total.metres_min == 1 else "s renseignées"]],
		["Plaquages", plaque, "%d réussi%s sur %d tenté%s · %d minute%s" % [total.reussis, "" if total.reussis == 1 else "s", total.tentes, "" if total.tentes == 1 else "s", total.plaq_min, " renseignée" if total.plaq_min == 1 else "s renseignées"]],
	]
	for i in cellules.size():
		var colonne: Array = COLONNES[i + 1]
		var cellule: Array = cellules[i]
		var label := D.text(rangee, colonne[1] + colonne[2], 22, cellule[1], 18, C.IVORY if consulte else C.MUTED, 600, colonne[2], HORIZONTAL_ALIGNMENT_RIGHT, true)
		label.name = "PosteStats" + cellule[0]
		label.tooltip_text = "Donnée indisponible" if cellule[1] == "—" else cellule[2]
		label.mouse_filter = Control.MOUSE_FILTER_PASS
