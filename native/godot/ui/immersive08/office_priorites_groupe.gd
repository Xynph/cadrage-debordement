extends "res://ui/immersive08/office_affiche.gd"
## Écran Bureau : aides de dessin des colonnes, ACTION À FAIRE (obligations + priorités), LE GROUPE (chiffres clés, joueurs en forme, infirmerie) ; ancien bloc des priorités gardé tant qu'il est appelé.

# ---------------------------------------------------------------------------------------------------------
# Priorités
# ---------------------------------------------------------------------------------------------------------

static func _priorities(card: Panel, app: Control, w: int = 900) -> void:
	_objectif(card, app, w)
	var tasks := Office.priorities(app.model)
	if tasks.is_empty(): D.text(card, 26, 130, "Reprends une carrière pour retrouver les décisions du club.", 21, Charte.IVOIRE_2, 400, w - 56, HORIZONTAL_ALIGNMENT_LEFT, true)
	for i in tasks.size():
		var y := 100.0 + i * 90.0
		var item: Dictionary = tasks[i]
		# Rouge si urgent, orange si c'est pour aujourd'hui, bleu sinon (le seul doré de l'écran reste Continuer).
		var tint: Color = R.ROUGE if item.level == "urgent" else R.ORANGE if str(item.deadline) in ["Aujourd’hui", "Maintenant", "Résultat en attente"] else R.BLEU
		D.line(card, Vector2(20, y), Vector2(w - 20, y), Color(Charte.FILET, .7))
		D.rect(card, Rect2(20, y + 10, 4, 66), tint).name = "OfficePriority" + str(i + 1)
		_ex(D.text(card, 44, y + 60, str(i + 1), 46, Charte.IVOIRE, 800, 44))
		var echeance_w := _largeur(str(item.deadline), 19, C.font(600)) + 70
		var action := _zone(card, Rect2(20, y + 2, w - 40, 84), str(item.title), Office.open_priority.bind(app, item), str(item.id), 22, 66, 40)
		action.set_meta("priority_number", i + 1)
		action.set_meta("inline_number", false)
		action.tooltip_text = item.title + "\n" + Office.priority_description(item)
		action.accessibility_name = action.tooltip_text.replace("\n", " · ")
		# Échéance : pastille (icône + mot) au bord droit ; plus de phrase d'explication sous le titre (21/11) :
		# le motif reste dans l'infobulle de la ligne, un compte devient une tuile (chiffre + légende courte).
		var pastille := R.pastille(card, 0, y + 30, str(item.deadline), tint, "calendar", "OfficePriorityDeadline" + str(i + 1), 21)
		pastille.position.x = C.px(w - 40) - pastille.size.x
		var compte: Variant = item.get("count")
		var tuile_seule: bool = bool(item.get("tile_only", false)) and compte != null
		if tuile_seule:
			action.text = ""
			R.tuile(card, Rect2(92, y + 14, minf(w - 150 - echeance_w, R.largeur(G.n(compte), 40, 800) + R.largeur(str(item.get("unit", "")).to_upper(), 17) + 56), 62), G.n(compte), str(item.get("unit", "")), R.ORANGE, "OfficePriorityTile" + str(i + 1), 40, true)
		elif compte != null:
			R.tuile(card, Rect2(92, y + 44, minf(w - 150 - echeance_w, R.largeur(G.n(compte), 26, 800) + R.largeur(str(item.get("unit", "")).to_upper(), 17) + 56), 38), G.n(compte), str(item.get("unit", "")), R.ROUGE if item.id == "OfficeMedicalPriorityAction" else R.ORANGE, "OfficePriorityTile" + str(i + 1), 26, true)
		else:
			for etat in ["normal", "hover", "pressed", "focus"]:
				var style := action.get_theme_stylebox(etat) as StyleBoxFlat
				if style != null: style.content_margin_bottom = 0
		# Noms de joueurs du titre : fiche au clic, mini-fiche au survol.
		if not tuile_seule: noms_cliquables(app, card, Rect2(90, y + (10 if compte != null else 28), w - 260, 30), str(item.title), 22, C.font(700))
	var y_pied := 100.0 + 3 * 90.0 + 14.0
	# « Mon carnet personnel » (une fenêtre) n'est plus au Bureau : décision de Léo, plus de petite fenêtre ; le carnet
	# de la semaine est celui de Gabi, à droite.
	if not tasks.any(func(item: Dictionary): return item.id == "OfficeTrainingAction") and not app.model.meta.get("canAdvanceSeason", false) and app.model.meta.get("phase", "") != "ended":
		_lien(card, 24, y_pied, "Entraînement →", func(): app.Immersive.open_training(app), "OfficeTrainingAction", 20)

## « Objectif du conseil : … » sous le titre ; sans objectif : « Aucun objectif fixé ».
static func _objectif(card: Panel, app: Control, w: int) -> void:
	var statut := objective_status(app.model, P.standings(app.model))
	var texte := "Aucun objectif fixé"
	if not statut.is_empty():
		var place := "" if statut.rank == null else " · %s%s" % [G.n(statut.rank), "er" if int(statut.rank) == 1 else "e"]
		texte = "%s%s · %s" % [str(statut.label), place, statut.trend]
	var libelle := D.text(card, 24, 84, "OBJECTIF DU CONSEIL", 16, Charte.IVOIRE_2, 700, 220)
	var objectif := D.text(card, 24 + _largeur("OBJECTIF DU CONSEIL", 16, C.font(700)) + 16, 84, texte, 20, Charte.IVOIRE, 600, w - 330, HORIZONTAL_ALIGNMENT_LEFT, true)
	objectif.name = "OfficeBoardObjective"
	libelle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not statut.is_empty(): objectif.tooltip_text = "Objectif du conseil : %s (place visée : %d)" % [str(statut.label), int(statut.target)]

# ---------------------------------------------------------------------------------------------------------
# Aides de dessin des colonnes du Bureau (30/11/2026)
# ---------------------------------------------------------------------------------------------------------

## Réduit le corps d'un libellé jusqu'à ce que tout le texte tienne dans `largeur` (unités) ; la ligne de base ne bouge pas.
## Jamais sous `mini` (puis points de suspension, dernier recours).
static func _ajuste_texte(label: Label, largeur: float, mini: int = 14) -> Label:
	var police: Font = label.get_theme_font("font")
	var taille: int = label.get_theme_font_size("font_size")
	var depart := taille
	var cible := C.px(largeur)
	while taille > maxi(12, C.px(mini)) and police.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x > cible: taille -= 1
	if taille != depart:
		label.add_theme_font_size_override("font_size", taille)
		label.position.y += police.get_ascent(depart) - police.get_ascent(taille)
		label.size.y = police.get_height(taille)
	return label

## Écusson aux seules couleurs du club (aucune initiale : il fait moins de 140 px).
static func _blason_couleurs(parent: Control, club: Dictionary, zone: Rect2) -> Control:
	var image := G.crest(club, C.px(zone.size.x), 1.0e9)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	D.place(image, zone)
	return image

## Portrait rond cerclé (comme centre_visuel.portrait en mode rond).
static func _portrait_cercle(parent: Control, zone: Rect2, joueur: Dictionary, bord: Color = Color.TRANSPARENT) -> Control:
	var cadre := D.rect(parent, zone, Charte.PANNEAU_3, 999, bord)
	if bord != Color.TRANSPARENT: (cadre.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(2, C.px(3)))
	cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var image: Control = G.portrait_lazy(int(joueur.get("portraitIndex", 0)), C.px(zone.size.x), joueur)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(image)
	D.place(image, Rect2(0, zone.size.y * .04, zone.size.x, zone.size.y * 1.12))
	return cadre

## Pastille de note de match (barème unique de la charte), chiffre écrit dedans.
static func _note_match(parent: Control, zone: Rect2, note: float) -> Panel:
	var fond := D.rect(parent, zone, Charte.couleur_note(note), 6)
	fond.name = "OfficeNote"
	D.text(fond, zone.size.x / 2.0, zone.size.y / 2.0 + 8, NotesMatch.texte_note(note), 21, Charte.encre_note(note), 800, zone.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	return fond

## Largeur (unités) du titre posé par `_titree` sur le panneau, pour ranger une pastille juste après.
static func _largeur_titre(card: Control, defaut: String) -> float:
	var titre := card.find_child("CardTitle", false, false) as Label
	var texte := titre.text if titre != null else defaut
	return _largeur(texte, 26, Charte.TITRE_EXTRA_ITALIQUE)

## Lien sur un joueur : fiche complète au clic, (i) = mini-fiche après 0,5 s ; rien au survol du nom.
static func _lien_joueur(app: Control, parent: Control, zone: Rect2, player: Dictionary, id: String, info: bool = true) -> Button:
	var bouton := Link.styled_button(parent, zone, "", 18, Charte.IVOIRE, id)
	bouton.accessibility_name = str(player.get("name", ""))
	bouton.tooltip_text = bouton.accessibility_name
	var cible := {"kind": "player", "id": str(player.get("id", ""))}
	if app.get("navigation_controller") != null and is_instance_valid(app.navigation_controller) and app.navigation_controller.entity_available(cible):
		bouton.pressed.connect(func(): app.navigation_controller.open_entity(cible))
		if info: CarteSurvol.lier_info(app, bouton, str(player.id), "squad", Callable(), false)
	return bouton

## Nom de famille en capitales (« Rhys Pendleton » -> « PENDLETON ») ; le prénom n'est gardé que pour un nom d'un mot.
static func _nom_court(nom: String) -> String:
	var parts := nom.strip_edges().split(" ", false)
	if parts.size() <= 1: return nom.to_upper()
	return " ".join(parts.slice(1)).to_upper()

static func _poste_joueur(player: Dictionary, compact: bool = true) -> String:
	return load("res://ui/squad_views_socle.gd").position_label(str(player.get("pos", "")), compact)

# ---------------------------------------------------------------------------------------------------------
# Action à faire (obligations du bouton rouge, puis priorités du club)
# ---------------------------------------------------------------------------------------------------------

## Lignes cliquables de ce qui attend le manager : d'abord les courriers obligatoires (même lecture que le bouton rouge
## « ACTION À FAIRE » de la barre, ui/action_obligatoire.gd), puis les priorités du club (office_priorities.gd).
static func _actions(card: Panel, app: Control, largeur: Variant = 740.0, hauteur: Variant = 230.0) -> void:
	var w := float(largeur)
	var h := float(hauteur)
	var model: Dictionary = app.model
	var obligatoire: Script = load("res://ui/action_obligatoire.gd")
	var obligations: Array = obligatoire.en_attente(model) if obligatoire != null and not model.is_empty() else []
	var tasks: Array = Office.priorities(model)
	var x := 24.0 + _largeur_titre(card, "ACTION À FAIRE") + 14.0
	if not obligations.is_empty():
		var compte := G.n(obligations.size())
		var large := maxf(34.0, R.largeur(compte, 19, 800) + 18.0)
		var rond := D.rect(card, Rect2(x, 20, large, 34), R.ROUGE, 999)
		rond.name = "OfficeActionsCount"
		rond.tooltip_text = "%s action%s obligatoire%s" % [compte, "s" if obligations.size() > 1 else "", "s" if obligations.size() > 1 else ""]
		D.text(rond, large / 2.0, 25, compte, 19, Charte.IVOIRE, 800, large, HORIZONTAL_ALIGNMENT_CENTER)
		x += large + 12.0
	# Entraînement toujours à portée (hors des lignes s'il n'y figure pas) ; objectif du conseil en pastille sur la ligne du titre.
	var fin := w - 20.0
	if not tasks.any(func(item: Dictionary): return item.id == "OfficeTrainingAction") and not model.get("meta", {}).get("canAdvanceSeason", false) and model.get("meta", {}).get("phase", "") != "ended" and not model.is_empty():
		var entrainement := _lien(card, w - 20, 14, "Entraînement →", func(): app.Immersive.open_training(app), "OfficeTrainingAction", 20, true)
		fin = entrainement.position.x / C.density - 12.0
	_objectif_pastille(card, app, x, fin)
	var lignes: Array = []
	for action: Dictionary in obligations: lignes.append({"obligation": true, "item": action})
	for item: Dictionary in tasks: lignes.append({"obligation": false, "item": item})
	var haut := 68.0
	var dispo := h - haut - 8.0
	if lignes.is_empty():
		var fait := R.pastille(card, 24, haut + 40, "✓  À jour", R.VERT, "", "OfficeActionsClear", 21)
		fait.tooltip_text = "Aucune action en attente"
		return
	var pas := clampf(dispo / lignes.size(), 48.0, 64.0)
	var nombre := mini(lignes.size(), maxi(1, int(dispo / pas)))
	if nombre < lignes.size():
		var reste := D.text(card, fin, 40, "+%d" % (lignes.size() - nombre), 19, Charte.IVOIRE_2, 700, 60, HORIZONTAL_ALIGNMENT_RIGHT)
		reste.name = "OfficeActionsMore"
	var rang_priorite := 0
	var rang_obligation := 0
	for i in nombre:
		var y := haut + i * pas
		D.line(card, Vector2(20, y), Vector2(w - 20, y), Color(Charte.FILET, .7))
		if lignes[i].obligation:
			rang_obligation += 1
			_ligne_obligation(card, app, lignes[i].item, Rect2(16, y, w - 32, pas), rang_obligation)
		else:
			rang_priorite += 1
			_ligne_priorite(card, app, lignes[i].item, Rect2(16, y, w - 32, pas), rang_priorite)

## Pastille « objectif du conseil » (Top 6 · 3e) : couleur selon l'avance ; ouvre le Club.
static func _objectif_pastille(card: Panel, app: Control, x: float, fin: float) -> void:
	var statut := objective_status(app.model, P.standings(app.model))
	if statut.is_empty(): return
	var texte := str(statut.label) + ("" if statut.rank == null else " · %s%s" % [G.n(statut.rank), "er" if int(statut.rank) == 1 else "e"])
	var teinte: Color = {"good": R.VERT, "warn": R.ORANGE, "bad": R.ROUGE}.get(str(statut.tone), R.VIOLET)
	if x + R.largeur(texte, 18) + 60.0 > fin: return
	var fond := R.pastille(card, x, 43, texte, teinte, "trophy", "OfficeBoardObjective", 18)
	var aide := "Objectif du conseil : %s (place visée : %d) · %s" % [str(statut.label), int(statut.target), str(statut.trend)]
	var libelle := fond.find_child("OfficeBoardObjective", false, false) as Label
	if libelle != null: libelle.tooltip_text = aide
	R.cliquable(fond, func(): app._navigate("Club"), "OfficeBoardObjectiveAction", aide)

## Ligne d'une priorité : icône teintée, titre (noms de joueurs cliquables) ou tuile chiffrée, échéance, flèche.
static func _ligne_priorite(card: Panel, app: Control, item: Dictionary, zone: Rect2, rang: int) -> void:
	var tint: Color = R.ROUGE if item.level == "urgent" else R.ORANGE if str(item.deadline) in ["Aujourd’hui", "Maintenant", "Résultat en attente"] else R.BLEU
	var action := _zone(card, zone, "", Office.open_priority.bind(app, item), str(item.id), 21)
	action.set_meta("priority_number", rang)
	action.set_meta("inline_number", false)
	action.tooltip_text = str(item.title) + "\n" + Office.priority_description(item)
	action.accessibility_name = action.tooltip_text.replace("\n", " · ")
	D.rect(card, Rect2(zone.position.x, zone.position.y + 8, 4, zone.size.y - 16), tint).name = "OfficePriority" + str(rang)
	_icone_ligne(card, Rect2(zone.position.x + 12, zone.position.y + (zone.size.y - 40) / 2.0, 40, 40), str(item.get("icon", "calendar")), tint)
	var base := zone.position.y + zone.size.y / 2.0 + 8.0
	var droite := zone.end.x - 40.0
	_fleche_ligne(card, Rect2(droite + 8, zone.position.y + (zone.size.y - 22) / 2.0, 22, 22))
	var pastille := R.pastille(card, 0, base, str(item.deadline), tint, "calendar", "OfficePriorityDeadline" + str(rang), 19)
	pastille.position.x = C.px(droite) - pastille.size.x
	droite = pastille.position.x / C.density - 12.0
	var x_titre := zone.position.x + 66.0
	var compte: Variant = item.get("count")
	var tuile_seule: bool = bool(item.get("tile_only", false)) and compte != null
	if compte != null:
		var unite := str(item.get("unit", ""))
		var tw := minf(droite - x_titre, 14.0 + R.largeur(G.n(compte), 26, 800) + 12.0 + R.largeur(unite.to_upper(), 17) + 16.0)
		var tx := x_titre if tuile_seule else droite - tw
		R.tuile(card, Rect2(tx, zone.position.y + (zone.size.y - 40) / 2.0, tw, 40), G.n(compte), unite, R.ROUGE if item.id == "OfficeMedicalPriorityAction" else R.ORANGE, "OfficePriorityTile" + str(rang), 26, true)
		droite = tx - 12.0
	if tuile_seule: return
	var titre := _ajuste_texte(D.text(card, x_titre, base, str(item.title), 22, Charte.IVOIRE, 700, droite - x_titre), droite - x_titre, 16)
	titre.name = "OfficePriorityTitle" + str(rang)
	titre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	noms_cliquables(app, card, Rect2(x_titre, base - 22, droite - x_titre, 30), str(item.title), roundi(titre.get_theme_font_size("font_size") / C.density), C.font(700))

## Ligne d'une action obligatoire (courrier ou rendez-vous) : en rouge, même voie que le bouton rouge de la barre.
static func _ligne_obligation(card: Panel, app: Control, action: Dictionary, zone: Rect2, rang: int) -> void:
	var titre_texte := _titre_obligation(app, action)
	var bouton := _zone(card, zone, "", func(): _ouvrir_obligation(app, action), "OfficeObligation" + str(rang), 21)
	bouton.tooltip_text = titre_texte + "\nAction obligatoire avant de continuer"
	bouton.accessibility_name = bouton.tooltip_text.replace("\n", " · ")
	D.rect(card, Rect2(zone.position.x, zone.position.y, zone.size.x, zone.size.y), Color(R.ROUGE, .08), 0).mouse_filter = Control.MOUSE_FILTER_IGNORE
	D.rect(card, Rect2(zone.position.x, zone.position.y + 8, 4, zone.size.y - 16), R.ROUGE).name = "OfficeObligationMark" + str(rang)
	_icone_ligne(card, Rect2(zone.position.x + 12, zone.position.y + (zone.size.y - 40) / 2.0, 40, 40), "warning" if str(action.get("ouvrir", "")) == "rendez_vous" else "mail", R.ROUGE)
	var base := zone.position.y + zone.size.y / 2.0 + 8.0
	var droite := zone.end.x - 40.0
	_fleche_ligne(card, Rect2(droite + 8, zone.position.y + (zone.size.y - 22) / 2.0, 22, 22))
	var pastille := R.pastille(card, 0, base, "Obligatoire", R.ROUGE, "warning", "OfficeObligationTag" + str(rang), 19)
	pastille.position.x = C.px(droite) - pastille.size.x
	droite = pastille.position.x / C.density - 12.0
	var x_titre := zone.position.x + 66.0
	_ajuste_texte(D.text(card, x_titre, base, titre_texte, 22, Charte.IVOIRE, 700, droite - x_titre), droite - x_titre, 16).mouse_filter = Control.MOUSE_FILTER_IGNORE

## Titre d'une action obligatoire : objet du courrier en Réception, ou nature du rendez-vous.
static func _titre_obligation(app: Control, action: Dictionary) -> String:
	if str(action.get("ouvrir", "")) == "rendez_vous":
		var reunions: Variant = app.model.get("clubLife", {}).get("clubMeetings")
		var candidats: Array = []
		if reunions is Dictionary:
			if reunions.get("scene") is Dictionary: candidats.append(reunions.scene)
			if reunions.get("queue") is Array: candidats.append_array(reunions.queue)
		for reunion: Variant in candidats:
			if reunion is Dictionary and str(reunion.get("id", "")) == str(action.get("id", "")):
				if not str(reunion.get("title", "")).is_empty(): return str(reunion.title)
				match str(reunion.get("kind", "")):
					"medical": return "Point médical"
					"board": return "Rendez-vous avec la direction"
		return "Rendez-vous du club"
	var reception: Script = load("res://ui/immersive08/reception_canvas.gd")
	if reception != null:
		for message: Dictionary in reception._messages(app):
			if str(message.get("id", "")) == str(action.get("id", "")): return str(message.get("subject", reception._subject(str(message.get("text", "")))))
	return "Courrier à traiter"

## Ouvre une action obligatoire précise (ui/action_obligatoire.gd ouvre la plus ancienne ; ici celle de la ligne).
static func _ouvrir_obligation(app: Control, action: Dictionary) -> void:
	if str(action.get("ouvrir", "")) == "rendez_vous":
		var directeur: Variant = app.get("contextual_director")
		if is_instance_valid(directeur): directeur.render_if_needed()
		return
	if app.has_method("_reset_reception"): app._reset_reception(str(action.get("id", "")))
	else:
		if not app.management_ui.has("reception"): app.management_ui.reception = {"folder": 0, "category": "Tous", "selected": "", "oldest_first": false, "marks": {}, "scroll": 0}
		app.management_ui.reception.selected = str(action.get("id", ""))
	app._navigate("Réception")

static func _icone_ligne(card: Control, zone: Rect2, icone: String, teinte: Color) -> void:
	var fond := D.rect(card, zone, Color(teinte, .16), Charte.RAYON_PETIT)
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var image := C.icon(icone if not icone.is_empty() else "calendar", C.px(zone.size.x * .55), teinte)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.add_child(image)
	D.place(image, Rect2(zone.size.x * .225, zone.size.y * .225, zone.size.x * .55, zone.size.y * .55))

static func _fleche_ligne(card: Control, zone: Rect2) -> void:
	var image := C.icon("arrow", C.px(zone.size.x), Charte.IVOIRE_2)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(image)
	D.place(image, zone)

# ---------------------------------------------------------------------------------------------------------
# Le groupe : chiffres clés, joueurs en forme, infirmerie
# ---------------------------------------------------------------------------------------------------------

## Joueurs en forme : moyenne des notes récentes (clubLife.matchNotes, au moins 2 matchs), les meilleurs d'abord,
## blessés exclus (ils sont à l'infirmerie). [{player, note, matchs}]
static func joueurs_en_forme(model: Dictionary, nombre: int = 4) -> Array:
	var liste: Array = []
	for player: Dictionary in model.get("squad", []):
		var id := str(player.get("id", ""))
		if id.is_empty() or float(player.get("injury", 0)) > 0: continue
		var donnees := NotesMatch.joueur(model, id)
		if donnees.is_empty(): continue
		var notes: Array = NotesMatch.forme(donnees).filter(func(v: Variant): return v != null)
		if notes.size() < 2: continue
		var somme := 0.0
		for v: Variant in notes: somme += float(v)
		liste.append({"player": player, "note": somme / notes.size(), "matchs": notes.size()})
	liste.sort_custom(func(a: Dictionary, b: Dictionary): return a.note > b.note or (a.note == b.note and a.matchs > b.matchs))
	return liste.slice(0, nombre)

## Hauteur <= 0 : hauteur du contrat (520). Types alignés sur la redéfinition de office_canvas.gd.
static func _group(card: Panel, app: Control, largeur: int = 740, hauteur: int = -1) -> void:
	var w := float(largeur)
	var h := float(hauteur) if hauteur > 0 else 520.0
	var model: Dictionary = app.model
	var group := P.group(model)
	var nav: Variant = app.get("navigation_controller")
	var vers_groupe := func():
		if nav != null: nav.open_roster_group()
	_lien(card, w - 20, 14, "Effectif →", vers_groupe, "OfficeSquadAction", 20, true)
	# Chiffres clés : quatre tuiles (couleur franche par donnée, chiffre écrit), chacune ouvre son écran.
	var moral := float(model.get("meta", {}).get("morale", 0))
	var confiance := float(model.get("meta", {}).get("trust", 0))
	var tuiles: Array = [
		["DISPONIBLES", G.n(group.available), R.VERT, -1.0, vers_groupe, "OfficeGroupAvailable", "Voir les %s joueurs disponibles" % G.n(group.available)],
		["CONDITION", "%d %%" % int(group.condition), R.TURQUOISE, float(group.condition), vers_groupe, "OfficeGroupCondition", "Condition physique · %d %%" % int(group.condition)],
		["MORAL", G.n(int(moral)), R.BLEU, moral, func(): app._navigate("Vestiaire"), "OfficeGroupMorale", "Moral du vestiaire · %d / 100" % int(moral)],
		["CONSEIL", G.n(int(confiance)), R.VIOLET, confiance, func(): app._navigate("Club"), "OfficeGroupTrust", "Confiance du conseil · %d / 100" % int(confiance)],
	]
	var ecart := 12.0
	var tw := (w - 40.0 - ecart * 3.0) / 4.0
	var th := 96.0
	for i in tuiles.size():
		var t: Array = tuiles[i]
		var zone := Rect2(20 + i * (tw + ecart), 70, tw, th)
		var fond := D.rect(card, zone, Charte.PANNEAU_3.lerp(t[2], .14), Charte.RAYON_CARTE)
		fond.name = str(t[5]) + "Tuile"
		D.text(fond, 14, 28, t[0], 16, t[2], 700, tw - 24)
		var chiffre := D.text(fond, 14, 74, t[1], 44, Charte.IVOIRE, 800, tw - 24)
		chiffre.add_theme_font_override("font", Charte.TITRE_EXTRA_ITALIQUE)
		_ajuste_texte(chiffre, tw - 24, 28)
		if float(t[3]) >= 0.0: D.bar(fond, Rect2(14, th - 14, tw - 28, 5), float(t[3]), t[2])
		var bouton := _zone(card, zone, "", t[4], t[5], 16)
		bouton.tooltip_text = t[6]
		bouton.accessibility_name = t[6]
		if i == 1 or i == 2: preload("res://ui/mini_courbe_survol.gd").lier(app, bouton, ["condition", "morale"][i - 1], ["Condition du groupe", "Moral du vestiaire"][i - 1])
	var y := 70.0 + th + 14.0
	# Alertes en pastilles cliquables : titulaires fatigués (composition), joueurs sous surveillance (effectif filtré).
	var fatigue := Avis.fatigue_resume(model)
	var titulaires := int(fatigue.count)
	var x_pastille := 20.0
	var alerte := false
	if titulaires > 0:
		var texte_fatigue := "%d titulaire%s du prochain match sous %d %%" % [titulaires, "s" if titulaires > 1 else "", int(fatigue.seuil)]
		x_pastille += _pastille_action(card, x_pastille, y + 24, "%d < %d %%" % [titulaires, int(fatigue.seuil)], R.ORANGE, "warning", func(): app._navigate("Composition"), "OfficeFatigueAction", texte_fatigue + " · ouvrir la composition") + 12
		alerte = true
	if int(group.watched) > 0 and nav != null:
		x_pastille += _pastille_action(card, x_pastille, y + 24, G.n(group.watched), R.ORANGE, "flag", nav.open_watched_roster, "OfficeWatchedAction", U.watch_caption(group.watched)) + 14
		_exemple_surveille(card, app, x_pastille, y + 24, w - 20 - x_pastille)
		alerte = true
	if alerte: y += 44.0
	# Joueurs en forme : portraits en grand, note moyenne colorée (rien avant deux matchs notés).
	var forme := joueurs_en_forme(model, 4)
	var blesses: Array = model.get("squad", []).filter(func(p: Dictionary): return float(p.get("injury", 0)) > 0 and not str(p.get("id", "")).is_empty())
	blesses.sort_custom(func(a: Dictionary, b: Dictionary): return float(a.injury) > float(b.injury))
	var hauteur_forme := 196.0
	var place_infirmerie := 42.0 + (58.0 if not blesses.is_empty() else 0.0)
	if not forme.is_empty() and y + hauteur_forme + place_infirmerie <= h:
		_en_forme(card, app, forme, y, w)
		y += hauteur_forme
	_infirmerie(card, app, blesses, y, w, h)

## Bloc « EN FORME » : jusqu'à quatre portraits ronds, nom (fiche), (i) mini-fiche, poste et note moyenne.
static func _en_forme(card: Panel, app: Control, forme: Array, y: float, w: float) -> void:
	D.text(card, 24, y + 22, "EN FORME", 16, Charte.IVOIRE_2, 700, 200).name = "OfficeFormHeading"
	D.text(card, w - 24, y + 22, "NOTE MOY.", 16, Charte.IVOIRE_3, 700, 160, HORIZONTAL_ALIGNMENT_RIGHT)
	var colonnes := forme.size()
	var cw := (w - 40.0) / 4.0
	var depart := 20.0 + (w - 40.0 - cw * colonnes) / 2.0
	var cote := minf(96.0, cw - 40.0)
	for i in colonnes:
		var ligne: Dictionary = forme[i]
		var player: Dictionary = ligne.player
		var cx := depart + i * cw + cw / 2.0
		var haut := y + 36.0
		var cle := str(player.get("id", "")).validate_node_name()
		_portrait_cercle(card, Rect2(cx - cote / 2.0, haut, cote, cote), player, Charte.couleur_note(float(ligne.note)))
		_note_match(card, Rect2(cx + cote / 2.0 - 36, haut + cote - 26, 52, 32), float(ligne.note)).name = "OfficeFormNote_" + cle
		var nom := _ajuste_texte(D.text(card, cx, haut + cote + 30, _nom_court(str(player.get("name", ""))), 21, Charte.IVOIRE, 800, cw - 34, HORIZONTAL_ALIGNMENT_CENTER), cw - 34, 15)
		nom.add_theme_font_override("font", Charte.TITRE_GRAS_ITALIQUE)
		nom.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var poste := D.text(card, cx, haut + cote + 54, _poste_joueur(player), 17, Charte.IVOIRE_2, 500, cw - 12, HORIZONTAL_ALIGNMENT_CENTER, true)
		poste.mouse_filter = Control.MOUSE_FILTER_IGNORE
		poste.tooltip_text = "%s · %s matchs notés" % [_poste_joueur(player, false), G.n(ligne.matchs)]
		# Portrait et nom ouvrent la fiche ; le (i) au bout du nom ouvre la mini-fiche.
		var texte_w := minf(cw - 34, _largeur(nom.text, 21, Charte.TITRE_GRAS_ITALIQUE))
		_lien_joueur(app, card, Rect2(cx - cote / 2.0, haut, cote, cote), player, "OfficeFormPortrait_" + cle, false)
		_lien_joueur(app, card, Rect2(cx - texte_w / 2.0 - 2, haut + cote + 8, texte_w + 4, 30), player, "OfficeFormPlayer_" + cle)

## Infirmerie : en-tête cliquable (effectif filtré sur les blessés, « +N → » au bout s'ils ne tiennent pas tous), puis
## les blessés côte à côte, trois par ligne (portrait cerclé, nom, semaines restantes en pastille, blessure).
static func _infirmerie(card: Panel, app: Control, blesses: Array, y: float, w: float, h: float) -> void:
	var nav: Variant = app.get("navigation_controller")
	var vers_blesses := func():
		if nav == null: return
		if nav.has_method("open_roster_injured"): nav.open_roster_injured()
		else: nav.open_roster_group()
	var teinte: Color = R.ROUGE if not blesses.is_empty() else R.VERT
	var entete := "✚ INFIRMERIE · %s" % G.n(blesses.size()) if not blesses.is_empty() else "✓ INFIRMERIE · 0"
	D.line(card, Vector2(20, y + 4), Vector2(w - 20, y + 4), Color(Charte.FILET, .9))
	var titre := D.text(card, 24, y + 30, entete, 17, teinte, 700, w - 60)
	titre.name = "OfficeInjuredHeading"
	titre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bouton := _zone(card, Rect2(16, y + 8, _largeur(entete, 17, C.font(700)) + 24, 32), "", vers_blesses, "OfficeGroupInjured", 16)
	bouton.tooltip_text = "Voir les %s joueurs blessés" % G.n(blesses.size())
	bouton.accessibility_name = bouton.tooltip_text
	var haut := y + 42.0
	var pas := 58.0
	var par_ligne := 3 if w >= 600 else 2
	var cw := (w - 40.0) / par_ligne
	var capacite := int(maxf(0.0, h - 6.0 - haut) / pas) * par_ligne
	var nombre := mini(blesses.size(), capacite)
	if nombre < blesses.size():
		var reste := blesses.size() - nombre
		var plus := _lien(card, w - 20, y + 8, "+%d →" % reste, vers_blesses, "OfficeInjuredMore", 19, true)
		plus.tooltip_text = "Voir tous les joueurs blessés"
	for i in nombre:
		var player: Dictionary = blesses[i]
		var x := 20.0 + (i % par_ligne) * cw
		var ly := haut + int(i / par_ligne) * pas
		var cle := str(player.get("id", "")).validate_node_name()
		var semaines := int(ceil(float(player.get("injury", 0))))
		var couleur: Color = R.ROUGE if semaines >= 3 else R.ORANGE
		_portrait_cercle(card, Rect2(x + 4, ly + 6, 44, 44), player, couleur)
		var texte_x := x + 58.0
		var texte_w := cw - 62.0
		var nom := _ajuste_texte(D.text(card, texte_x, ly + 24, _nom_court(str(player.get("name", ""))), 19, Charte.IVOIRE, 800, texte_w - 24), texte_w - 24, 14)
		nom.add_theme_font_override("font", Charte.TITRE_GRAS_ITALIQUE)
		nom.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pastille := R.pastille(card, texte_x, ly + 48, "%s sem." % G.n(semaines), couleur, "hourglass", "OfficeInjuredWeeks_" + cle, 15)
		pastille.tooltip_text = "Indisponible encore %s semaine%s" % [G.n(semaines), "s" if semaines > 1 else ""]
		var x_type := texte_x + pastille.size.x / C.density + 8.0
		var genre := str(player.get("injuryType", "")) if not str(player.get("injuryType", "")).is_empty() else _poste_joueur(player)
		pastille.tooltip_text += " · " + genre
		# Nature de la blessure seulement si elle tient entière (sinon elle reste dans l'infobulle de la pastille).
		var place := x + cw - 6.0 - x_type
		if place > 30.0 and C.BODY.get_string_size(genre, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(12, C.px(13))).x / C.density <= place:
			_ajuste_texte(D.text(card, x_type, ly + 47, genre, 15, Charte.IVOIRE_2, 500, place, HORIZONTAL_ALIGNMENT_LEFT, true), place, 13).mouse_filter = Control.MOUSE_FILTER_IGNORE
		var nom_w := minf(texte_w - 24, _largeur(nom.text, 19, Charte.TITRE_GRAS_ITALIQUE))
		_lien_joueur(app, card, Rect2(x + 2, ly + 4, 48, 48), player, "OfficeInjuredPortrait_" + cle, false)
		_lien_joueur(app, card, Rect2(texte_x - 2, ly + 2, nom_w + 4, 28), player, "OfficeInjured_" + cle)

## Premier joueur surveillé (« nom · raison ») : ouvre sa fiche, mini-fiche au survol.
static func _exemple_surveille(card: Panel, app: Control, x: float, baseline: float, largeur: float) -> void:
	if largeur < 80.0: return
	for player: Dictionary in app.model.get("squad", []):
		var reason := U.watch_reason(player)
		if reason.is_empty(): continue
		var contenu := str(player.name) + " · " + reason
		var exemple := D.text(card, x, baseline, contenu, 19, Charte.IVOIRE_2, 500, largeur)
		# Zone cliquable à la largeur réelle du texte : le (i) se pose juste après, pas au bout du bloc.
		exemple.size.x = minf(exemple.size.x, exemple.get_theme_font("font").get_string_size(contenu, HORIZONTAL_ALIGNMENT_LEFT, -1, exemple.get_theme_font_size("font_size")).x + C.px(4))
		exemple.tooltip_text = exemple.text
		var lien_exemple := _label_reading(app, card, exemple, {"kind": "player", "id": str(player.id)}, "OfficeWatchedPlayer_" + str(player.id).validate_node_name(), str(player.name))
		if lien_exemple != null: CarteSurvol.lier_info(app, lien_exemple, str(player.id), "squad", Callable(), false)
		return

## Blessés : « ! Blessés : nom, nom » ; chaque nom ouvre la fiche (mini-fiche au survol). Rien sans blessé.
static func _blesses(card: Panel, app: Control, baseline: float, w: int) -> bool:
	var noms: Array[Dictionary] = []
	for player: Dictionary in app.model.get("squad", []):
		if float(player.get("injury", 0)) > 0 and not str(player.get("id", "")).is_empty(): noms.append(player)
	if noms.is_empty(): return false
	var x := 25.0
	var entete := D.text(card, x, baseline, "! Blessés :", 20, R.ROUGE, 700, 130)
	entete.name = "OfficeInjuredHeading"
	x += 112
	for player: Dictionary in noms.slice(0, 2):
		var nom := str(player.get("name", ""))
		var largeur := _largeur(nom, 20) + 14
		if x + largeur > w - 24: break
		var lien := Link.styled_button(card, Rect2(x, baseline - 24, largeur, maxf(30, C.reach(30))), nom, 20, Charte.IVOIRE, "OfficeInjured_" + str(player.id).validate_node_name())
		lien.add_theme_font_override("font", Charte.texte_moyen())
		var cible := {"kind": "player", "id": str(player.id)}
		if app.navigation_controller.entity_available(cible):
			lien.pressed.connect(func(): app.navigation_controller.open_entity(cible))
			CarteSurvol.lier_info(app, lien, str(player.id), "squad", Callable(), false)
		x += largeur + 30  # place du (i) posé juste après le nom
	if noms.size() > 2:
		var reste := "+%d blessé%s →" % [noms.size() - 2, "s" if noms.size() > 3 else ""]
		var plus := _lien(card, x, baseline - 24, reste, func():
			if app.navigation_controller.has_method("open_roster_injured"): app.navigation_controller.open_roster_injured()
			else: app.navigation_controller.open_roster_group(), "OfficeInjuredMore", 20)
		plus.tooltip_text = "Voir tous les joueurs blessés"
	return true

## Pastille d'alerte cliquable (contour fin = cliquable) ; renvoie sa largeur (gabarit).
static func _pastille_action(card: Panel, x: float, baseline: float, texte: String, couleur: Color, icone: String, action: Callable, id: String, aide: String) -> float:
	var fond := R.pastille(card, x, baseline, texte, couleur, icone, id + "Texte", 20)
	var style := (fond.get_theme_stylebox("panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
	style.border_color = Color(couleur, .55)
	style.set_border_width_all(1)
	fond.add_theme_stylebox_override("panel", style)
	var zone := Rect2(fond.position / C.density, fond.size / C.density)
	var bouton := _zone(card, zone, "", action, id, 20)
	bouton.tooltip_text = aide
	bouton.accessibility_name = aide
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return zone.size.x

## Objectif du conseil : place visée, place actuelle et tendance.
## Jalon « place au classement » de la direction s'il existe, sinon l'objectif sportif du club (« Top 6 », « Maintien »…).
static func objective_status(model: Dictionary, rows: Array) -> Dictionary:
	var club: Dictionary = model.get("club", {})
	var size := rows.size()
	for league in model.get("leagues", []):
		if league is Dictionary and league.get("id") == model.get("meta", {}).get("leagueId"): size = maxi(size, league.get("rows", []).size())
	var target := 0
	var label := ""
	var strategy: Variant = model.get("clubLife", {}).get("clubStrategy", {})
	var board: Dictionary = strategy.get("board", {}) if strategy is Dictionary and strategy.get("board") is Dictionary else {}
	for goal in board.get("objectives", []):
		if goal is Dictionary and str(goal.get("type", "")) == "rank" and str(goal.get("status", "pending")) == "pending" and goal.get("target") != null:
			target = int(goal.get("target"))
			label = "Top %d" % target if target > 1 else "Titre"
			break
	if target <= 0:
		var text := str(club.get("goal", "")).strip_edges()
		var lower := text.to_lower()
		if lower.begins_with("top "): target = int(text.substr(4))
		elif lower.contains("titre"): target = 2
		elif lower.contains("maintien") and size > 2: target = size - 2
		label = "Titre" if lower.contains("titre") else text
	if target <= 0 or size == 0: return {}
	var rank: Variant = null
	for row: Dictionary in rows:
		if row.get("id") == club.get("id") and P.standings_open(row): rank = row.get("rank")
	if rank == null: return {"label": label, "target": target, "rank": null, "trend": "à lancer", "tone": "muted"}
	var delta := target - int(rank)
	var trend := "en avance" if delta >= 2 else "dans l’objectif" if delta >= 0 else "à portée" if delta >= -2 else "en retard"
	return {"label": label, "target": target, "rank": int(rank), "trend": trend, "tone": "good" if delta >= 0 else "warn" if delta >= -2 else "bad"}
