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
	while taille > maxi(C.plancher, C.px(mini)) and police.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x > cible: taille -= 1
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
	var cadre := D.rect(parent, zone, Charte.PANNEAU_3, 999)
	cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var image: Control = G.portrait_lazy(int(joueur.get("portraitIndex", 0)), C.px(zone.size.x), joueur)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(image)
	# Photo calée en haut du cercle (pas de liseré de fond au-dessus de la tête), un peu plus grande vers le bas.
	D.place(image, Rect2(-zone.size.x * .04, 0, zone.size.x * 1.08, zone.size.y * 1.12))
	# Fond homogène : un voile radial sombre gagne le bord du cercle, quelle que soit la couleur du fond de la photo.
	var voile := TextureRect.new()
	voile.name = "PortraitVoile"
	voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	voile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	voile.stretch_mode = TextureRect.STRETCH_SCALE
	voile.texture = _voile_portrait()
	cadre.add_child(voile)
	D.place(voile, Rect2(0, 0, zone.size.x, zone.size.y))
	# Anneau posé PAR-DESSUS la photo : un cercle entier, centré, jamais un arc qui dépasse au-dessus de la tête.
	if bord != Color.TRANSPARENT:
		var anneau := D.rect(parent, zone, Color.TRANSPARENT, 999, bord)
		anneau.name = "PortraitAnneau"
		anneau.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := anneau.get_theme_stylebox("panel") as StyleBoxFlat
		if style != null:
			style.set_border_width_all(maxi(2, C.px(3)))
			style.shadow_size = 0
	return cadre

static var _voile_portrait_cache: GradientTexture2D

## Dégradé radial (transparent au centre, panneau sombre au bord) partagé par tous les portraits ronds du Bureau.
static func _voile_portrait() -> GradientTexture2D:
	if _voile_portrait_cache != null: return _voile_portrait_cache
	var degrade := Gradient.new()
	degrade.offsets = PackedFloat32Array([0.0, .46, .74, 1.0])
	degrade.colors = PackedColorArray([Color(Charte.PANNEAU_3, 0.0), Color(Charte.PANNEAU_3, 0.0), Color(Charte.PANNEAU_3, .7), Color(Charte.PANNEAU_3, .96)])
	var texture := GradientTexture2D.new()
	texture.gradient = degrade
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(.5, .5)
	texture.fill_to = Vector2(1.0, .5)
	texture.width = 128
	texture.height = 128
	_voile_portrait_cache = texture
	return texture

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
	# L'objectif du conseil n'est plus répété ici : il est dans le bloc SAISON (OfficeBoardObjective).
	var lignes: Array = []
	for action: Dictionary in obligations: lignes.append({"obligation": true, "item": action})
	for item: Dictionary in tasks: lignes.append({"obligation": false, "item": item})
	var haut := 68.0
	var dispo := h - haut - 8.0
	if lignes.is_empty():
		var fait := R.pastille(card, 24, haut + 40, "✓  À jour", R.VERT, "", "OfficeActionsClear", 21)
		fait.tooltip_text = "Aucune action en attente"
		return
	var pas := clampf(dispo / lignes.size(), atteinte(48.0), maxf(64.0, atteinte(48.0)))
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
	# Titre entier avant tout (page tenue sur un écran) : sans sa place au plancher, le compteur s'efface (il est dans LE
	# GROUPE et à l'écran ouvert), puis l'échéance (gardée dans l'infobulle de la ligne).
	var ecrit := place_info(app.model, str(item.title), 16, C.font(700))
	var besoin := _largeur(ecrit, 16, C.font(700)) + 4.0
	if compte != null and not tuile_seule:
		var tw0 := 14.0 + R.largeur(G.n(compte), 26, 800) + 12.0 + R.largeur(str(item.get("unit", "")).to_upper(), 17) + 16.0
		if droite - x_titre - tw0 - 12.0 < besoin: compte = null
	if compte == null and droite - x_titre < besoin:
		pastille.visible = false
		droite = zone.end.x - 40.0
	if compte != null:
		var unite := str(item.get("unit", ""))
		var tw := minf(droite - x_titre, 14.0 + R.largeur(G.n(compte), 26, 800) + 12.0 + R.largeur(unite.to_upper(), 17) + 16.0)
		var tx := x_titre if tuile_seule else droite - tw
		R.tuile(card, Rect2(tx, zone.position.y + (zone.size.y - 40) / 2.0, tw, 40), G.n(compte), unite, R.ROUGE if item.id == "OfficeMedicalPriorityAction" else R.ORANGE, "OfficePriorityTile" + str(rang), 26, true)
		droite = tx - 12.0
	if tuile_seule: return
	var titre := _ajuste_texte(D.text(card, x_titre, base, ecrit, 22, Charte.IVOIRE, 700, droite - x_titre), droite - x_titre, 16)
	titre.name = "OfficePriorityTitle" + str(rang)
	titre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	titre.tooltip_text = str(item.title)
	noms_cliquables(app, card, Rect2(x_titre, base - 22, droite - x_titre, 30), ecrit, roundi(titre.get_theme_font_size("font_size") / C.density), C.font(700))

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
	if str(action.get("ouvrir", "")) == "conversation":
		var entretien: Dictionary = load("res://ui/conversation_panneau.gd").courante(app.model)
		return "Entretien avec " + str(entretien.get("nom", "un joueur"))
	if str(action.get("ouvrir", "")) == "conversation_staff":
		return "Entretien avec " + str(load("res://ui/conversation_panneau.gd").courante_staff(app.model).get("nom", "ton staff"))
	if str(action.get("ouvrir", "")) == "conversation_groupe":
		return "Réunion du groupe"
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
	if str(action.get("ouvrir", "")) == "conversation":
		load("res://ui/conversation_panneau.gd").ouvrir(app)
		return
	if str(action.get("ouvrir", "")) == "conversation_staff":
		load("res://ui/conversation_panneau.gd").ouvrir(app, true)
		return
	if str(action.get("ouvrir", "")) == "conversation_groupe":
		load("res://ui/conversation_panneau.gd").ouvrir(app, false, true)
		return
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

## Joueurs en forme : moyenne des notes récentes (clubLife.matchNotes, dès un match noté), les meilleurs d'abord,
## blessés exclus (ils sont à l'infirmerie). [{player, note, matchs}]
static func joueurs_en_forme(model: Dictionary, nombre: int = 4) -> Array:
	var liste: Array = []
	for player: Dictionary in model.get("squad", []):
		var id := str(player.get("id", ""))
		if id.is_empty() or float(player.get("injury", 0)) > 0: continue
		var donnees := NotesMatch.joueur(model, id)
		if donnees.is_empty(): continue
		var notes: Array = NotesMatch.forme(donnees).filter(func(v: Variant): return v != null)
		if notes.is_empty(): continue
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
	# Grande fenêtre : la place en trop sous les portraits fait d'abord grandir les tuiles (jusqu'à 126, comme la maquette)
	# au lieu de laisser un grand vide entre elles et les portraits.
	var th := 96.0 + clampf(_surplus_groupe(app, group, w, h) * .5, 0.0, 30.0)
	for i in tuiles.size():
		var t: Array = tuiles[i]
		var zone := Rect2(20 + i * (tw + ecart), 70, tw, th)
		var fond := D.rect(card, zone, Charte.PANNEAU_3.lerp(t[2], .14), Charte.RAYON_CARTE)
		fond.name = str(t[5]) + "Tuile"
		# Libellé entier ou abrégé (petite fenêtre), jamais coupé.
		var libelle := str(t[0]) if _largeur(str(t[0]), 16, C.font(700)) <= tw - 24 else str({"DISPONIBLES": "DISPO.", "CONDITION": "FORME"}.get(t[0], t[0]))
		D.text(fond, 14, 28, libelle, 16, t[2], 700, tw - 24)
		var chiffre := D.text(fond, 14, th - 22, t[1], 44, Charte.IVOIRE, 800, tw - 24)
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
		x_pastille += _pastille_action(card, x_pastille, y + 24, "%d fatigué%s < %d %%" % [titulaires, "s" if titulaires > 1 else "", int(fatigue.seuil)], R.ORANGE, "warning", func(): app._navigate("Composition"), "OfficeFatigueAction", texte_fatigue + " · ouvrir la composition") + 12
		alerte = true
	if int(group.watched) > 0 and nav != null:
		x_pastille += _pastille_action(card, x_pastille, y + 24, "%s surveillé%s" % [G.n(group.watched), "s" if int(group.watched) > 1 else ""], R.ORANGE, "flag", nav.open_watched_roster, "OfficeWatchedAction", U.watch_caption(group.watched)) + 14
		_exemple_surveille(card, app, x_pastille, y + 24, w - 20 - x_pastille)
		alerte = true
	if alerte: y += 44.0
	# Joueurs en forme (dès un match noté) : portraits en grand, note moyenne colorée ; avant le premier match noté, les
	# cadres de l'effectif (meilleur Niveau montré, lettre du staff) à la même place : le bloc n'est jamais vide.
	var forme := joueurs_en_forme(model, 4)
	var titre_portraits := "EN FORME"
	if forme.is_empty():
		forme = cadres(model, 4)
		titre_portraits = "CADRES"
	# Petite fenêtre : au-delà de 3 puis de 2 joueurs, ils s'effacent plutôt qu'un nom coupé (l'Effectif les garde).
	var info_u := info_px() / C.density + 4.0
	while forme.size() > 2 and forme.any(func(l: Dictionary): return _largeur(_nom_court(str(l.player.get("name", ""))), 15, Charte.TITRE_GRAS_ITALIQUE) > (w - 40.0) / forme.size() - 24.0 - info_u - 10.0):
		forme = forme.slice(0, forme.size() - 1)
	var blesses: Array = model.get("squad", []).filter(func(p: Dictionary): return float(p.get("injury", 0)) > 0 and not str(p.get("id", "")).is_empty())
	blesses.sort_custom(func(a: Dictionary, b: Dictionary): return float(a.injury) > float(b.injury))
	var par_ligne := _par_ligne_infirmerie(blesses, w)
	var lignes_infirmerie := mini(2, ceili(blesses.size() / float(par_ligne)))
	# Les portraits passent avant le détail de l'infirmerie : d'abord sa 2e rangée, puis ses blessés (il reste l'en-tête
	# cliquable « ✚ INFIRMERIE · N » et « +N → ») ; EN FORME ne s'efface qu'en tout dernier recours.
	while lignes_infirmerie > 0 and h - y - _place_infirmerie(lignes_infirmerie) < 172.0: lignes_infirmerie -= 1
	var place_infirmerie := _place_infirmerie(lignes_infirmerie)
	var cw := (w - 40.0) / 4.0
	var reste := h - y - place_infirmerie
	# Portraits aussi grands que la place le permet (96 à la largeur de colonne), l'espace restant réparti autour.
	var cote := clampf(reste - 100.0, 72.0, _cote_max_portrait(cw))
	var hauteur_forme := cote + 100.0
	var debut := card.get_child_count()
	if not forme.is_empty() and reste >= 172.0:
		# Place en trop répartie : un quart au-dessus des portraits, un quart avant l'infirmerie, la moitié sous elle.
		var marge := maxf(0.0, (reste - hauteur_forme) / 2.0)
		_en_forme(card, app, forme, y + marge * .5, w, cote, titre_portraits)
		y += hauteur_forme + marge
		_infirmerie(card, app, blesses, y, w, y + place_infirmerie + .5)
	else:
		_infirmerie(card, app, blesses, y, w, h)
	# Choix de Léo (02/12/2026) : quand la bulle ouverte de Gabi ne tient pas sans couvrir une commande, les portraits
	# (EN FORME / CADRES) et l'infirmerie s'effacent pendant qu'il parle (coach_socle.gd), puis reviennent ; les titres restent.
	for i in range(debut, card.get_child_count()):
		var noeud := card.get_child(i)
		if str(noeud.name) not in ["OfficeFormHeading", "OfficeFormNiveauTitre"]: noeud.set_meta("gabi_efface", true)

## Plus grand portrait de la rangée EN FORME / CADRES (unités) pour une colonne de `cw`.
static func _cote_max_portrait(cw: float) -> float:
	return minf(162.0, cw - 14.0)

## Place verticale (unités) qui resterait autour des portraits du GROUPE avec des tuiles de 96 : mêmes règles que _group.
static func _surplus_groupe(app: Control, group: Dictionary, w: float, h: float) -> float:
	var model: Dictionary = app.model
	var y := 70.0 + 96.0 + 14.0
	if int(Avis.fatigue_resume(model).count) > 0 or (int(group.watched) > 0 and app.get("navigation_controller") != null): y += 44.0
	if joueurs_en_forme(model, 4).is_empty() and cadres(model, 4).is_empty(): return 0.0
	var blesses: Array = model.get("squad", []).filter(func(p: Dictionary): return float(p.get("injury", 0)) > 0 and not str(p.get("id", "")).is_empty())
	var lignes := mini(2, ceili(blesses.size() / float(_par_ligne_infirmerie(blesses, w))))
	while lignes > 0 and h - y - _place_infirmerie(lignes) < 172.0: lignes -= 1
	var reste := h - y - _place_infirmerie(lignes)
	if reste < 172.0: return 0.0
	var cote := clampf(reste - 100.0, 72.0, _cote_max_portrait((w - 40.0) / 4.0))
	return maxf(0.0, reste - cote - 100.0)

## Hauteur (unités) de l'infirmerie : en-tête cliquable puis ses rangées de blessés.
static func _place_infirmerie(lignes: int) -> float:
	return _entete_infirmerie() + lignes * _pas_infirmerie() + 6.0

## Hauteur (unités) de l’en-tête de l’infirmerie : ses cibles (en-tête, « +N → ») gardent 24 px réels.
static func _entete_infirmerie() -> float:
	return maxf(42.0, maxf(26.0 + atteinte(32.0) / 2.0, 10.0 + maxf(32.0, C.reach(32.0))))

## Blessés par rangée : trois (deux en petite densité), moins si un nom ne tient pas entier au plus petit corps.
static func _par_ligne_infirmerie(blesses: Array, w: float) -> int:
	var par_ligne := 3 if w >= 600 and C.density >= .6 else 2
	var k := _pas_infirmerie() / 58.0
	while par_ligne > 1:
		var nom_max := (w - 40.0) / par_ligne - 18.0 - 44.0 * k - 8.0 - info_px() / C.density
		if not blesses.any(func(p: Dictionary): return _largeur(_nom_court(str(p.get("name", ""))), 14, Charte.TITRE_GRAS_ITALIQUE) > nom_max): break
		par_ligne -= 1
	return par_ligne

## Cadres de l'effectif (avant le premier match noté) : les joueurs disponibles au meilleur Niveau montré (lettre du
## staff, jamais le chiffre caché ; à lettre égale, ordre du nom). [{player, lettre}]
static func cadres(model: Dictionary, nombre: int = 4) -> Array:
	var Notation: Script = load("res://ui/notation_staff.gd")
	var liste: Array = []
	for player: Dictionary in model.get("squad", []):
		if str(player.get("id", "")).is_empty() or float(player.get("injury", 0)) > 0: continue
		var lettre: Dictionary = Notation.lettre_champ(player, "rating", true, model)
		var rang: float = Notation.rang_lettre(lettre)
		if rang < 0.0: continue
		liste.append({"player": player, "lettre": lettre, "rang": rang})
	liste.sort_custom(func(a: Dictionary, b: Dictionary): return a.rang > b.rang or (a.rang == b.rang and str(a.player.get("name", "")) < str(b.player.get("name", ""))))
	return liste.slice(0, nombre)

## Bloc « EN FORME » (note moyenne) ou « CADRES » (Niveau en lettre) : jusqu'à quatre portraits ronds, nom (fiche),
## (i) mini-fiche, poste.
static func _en_forme(card: Panel, app: Control, forme: Array, y: float, w: float, cote: float = 96.0, titre: String = "EN FORME") -> void:
	var cadres_seuls := titre != "EN FORME"
	D.text(card, 24, y + 22, titre, 16, Charte.IVOIRE_2, 700, 200).name = "OfficeFormHeading"
	D.text(card, w - 24, y + 22, "NIVEAU" if cadres_seuls else "NOTE MOY.", 16, Charte.IVOIRE_3, 700, 160, HORIZONTAL_ALIGNMENT_RIGHT).name = "OfficeFormNiveauTitre"
	var Notation: Script = load("res://ui/notation_staff.gd")
	var colonnes := forme.size()
	var cw := (w - 40.0) / maxf(1.0, colonnes)
	var depart := 20.0 + (w - 40.0 - cw * colonnes) / 2.0
	for i in colonnes:
		var ligne: Dictionary = forme[i]
		var player: Dictionary = ligne.player
		var cx := depart + i * cw + cw / 2.0
		var haut := y + 36.0
		var cle := str(player.get("id", "")).validate_node_name()
		if cadres_seuls:
			_portrait_cercle(card, Rect2(cx - cote / 2.0, haut, cote, cote), player, Charte.IVOIRE_3)
			var pastille: Control = Notation.pastille_note(card, cx + cote / 2.0 - 30, haut + cote - 12, ligne.lettre, 38, "OfficeCadreNiveau_" + cle)
			pastille.tooltip_text = "Niveau · " + str(Notation.texte_note(ligne.lettre))
		else:
			_portrait_cercle(card, Rect2(cx - cote / 2.0, haut, cote, cote), player, Charte.couleur_note(float(ligne.note)))
			_note_match(card, Rect2(cx + cote / 2.0 - 36, haut + cote - 26, 52, 32), float(ligne.note)).name = "OfficeFormNote_" + cle
		# Nom + (i) centrés ensemble dans la colonne : le (i) ne déborde jamais sur la colonne voisine.
		var info_u := info_px() / C.density + 4.0
		var nom_max := cw - 24.0 - info_u
		var nom := D.text(card, cx, haut + cote + 30, _nom_court(str(player.get("name", ""))), 21, Charte.IVOIRE, 800, nom_max, HORIZONTAL_ALIGNMENT_CENTER)
		nom.add_theme_font_override("font", Charte.TITRE_GRAS_ITALIQUE)
		_ajuste_texte(nom, nom_max, 15)
		var texte_w := minf(nom_max, Charte.TITRE_GRAS_ITALIQUE.get_string_size(nom.text, HORIZONTAL_ALIGNMENT_LEFT, -1, nom.get_theme_font_size("font_size")).x / C.density)
		nom.position.x -= C.px(info_u / 2.0)
		nom.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var poste := D.text(card, cx, haut + cote + 54, _poste_joueur(player), 17, Charte.IVOIRE_2, 500, cw - 12, HORIZONTAL_ALIGNMENT_CENTER, true)
		poste.mouse_filter = Control.MOUSE_FILTER_IGNORE
		poste.tooltip_text = _poste_joueur(player, false) if cadres_seuls else "%s · %s match%s noté%s" % [_poste_joueur(player, false), G.n(ligne.matchs), "s" if int(ligne.matchs) > 1 else "", "s" if int(ligne.matchs) > 1 else ""]
		# Portrait et nom ouvrent la fiche ; le (i) au bout du nom ouvre la mini-fiche.
		_lien_joueur(app, card, Rect2(cx - cote / 2.0, haut, cote, cote), player, "OfficeFormPortrait_" + cle, false)
		_lien_joueur(app, card, _cible_24(Rect2(cx - info_u / 2.0 - texte_w / 2.0 - 2, haut + cote + 8, texte_w + 4, 30)), player, "OfficeFormPlayer_" + cle)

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
	var bouton := _zone(card, _cible_24(Rect2(16, y + 8, _largeur(entete, 17, C.font(700)) + 24, 32)), "", vers_blesses, "OfficeGroupInjured", 16)
	bouton.tooltip_text = "Voir les %s joueurs blessés" % G.n(blesses.size())
	bouton.accessibility_name = bouton.tooltip_text
	var haut := y + _entete_infirmerie()
	# Petite fenêtre : rangées agrandies (portrait, nom et cible d'au moins 24 px réels).
	var k := _pas_infirmerie() / 58.0
	var pas := _pas_infirmerie()
	var par_ligne := _par_ligne_infirmerie(blesses, w)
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
		_portrait_cercle(card, Rect2(x + 4, ly + 6, 44 * k, 44 * k), player, couleur)
		var texte_x := x + 14.0 + 44.0 * k
		var texte_w := cw - 18.0 - 44.0 * k
		# Le nom laisse la place de son (i) avant la colonne voisine.
		var nom_max := texte_w - 8.0 - info_px() / C.density
		var nom := D.text(card, texte_x, ly + 24 * k, _nom_court(str(player.get("name", ""))), 19, Charte.IVOIRE, 800, nom_max)
		nom.add_theme_font_override("font", Charte.TITRE_GRAS_ITALIQUE)
		_ajuste_texte(nom, nom_max, 14)
		nom.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pastille := R.pastille(card, texte_x, ly + 48 * k, preload("res://ui/club_mail.gd").duree_blessure(player, "%s sem." % G.n(semaines)).trim_prefix("retour "), couleur, "hourglass", "OfficeInjuredWeeks_" + cle, 15)
		pastille.tooltip_text = "Indisponible · " + preload("res://ui/club_mail.gd").duree_blessure(player, "encore %s semaine%s" % [G.n(semaines), "s" if semaines > 1 else ""])
		var x_type := texte_x + pastille.size.x / C.density + 8.0
		var genre: String = preload("res://ui/club_mail.gd").injury_label(app.model, player) if not str(player.get("injuryType", "")).is_empty() else _poste_joueur(player)
		pastille.tooltip_text += " · " + genre
		# Nature de la blessure seulement si elle tient entière (sinon elle reste dans l'infobulle de la pastille).
		var place := x + cw - 6.0 - x_type
		if place > 30.0 and C.BODY.get_string_size(genre, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(13))).x / C.density <= place:
			_ajuste_texte(D.text(card, x_type, ly + 48 * k - 1, genre, 15, Charte.IVOIRE_2, 500, place, HORIZONTAL_ALIGNMENT_LEFT, true), place, 13).mouse_filter = Control.MOUSE_FILTER_IGNORE
		var nom_w := minf(nom_max, Charte.TITRE_GRAS_ITALIQUE.get_string_size(nom.text, HORIZONTAL_ALIGNMENT_LEFT, -1, nom.get_theme_font_size("font_size")).x / C.density)
		_lien_joueur(app, card, Rect2(x + 2, ly + 4, 48 * k, 48 * k), player, "OfficeInjuredPortrait_" + cle, false)
		_lien_joueur(app, card, _cible_24(Rect2(texte_x - 2, ly + 2, nom_w + 4, 28 * k)), player, "OfficeInjured_" + cle)

## Hauteur d'une rangée de l'infirmerie (agrandie en petite fenêtre).
static func _pas_infirmerie() -> float: return 58.0 * (1.3 if C.dense() else 1.0)

## Premier joueur surveillé (« nom · raison ») : ouvre sa fiche, mini-fiche au survol.
static func _exemple_surveille(card: Panel, app: Control, x: float, baseline: float, largeur: float) -> void:
	if largeur < 80.0: return
	for player: Dictionary in app.model.get("squad", []):
		var reason := U.watch_reason(player)
		if reason.is_empty(): continue
		var contenu := str(player.name) + " · " + reason
		# Jamais coupé : sans la place du texte entier (et de son (i)), l'exemple s'efface ; la pastille reste.
		if _largeur(contenu, 19, C.font(500)) > largeur - info_px() / C.density - 8.0: return
		var exemple := D.text(card, x, baseline, contenu, 19, Charte.IVOIRE_2, 500, largeur - info_px() / C.density - 8.0)
		# Zone cliquable à la largeur réelle du texte : le (i) se pose juste après, pas au bout du bloc.
		exemple.size.x = minf(exemple.size.x, exemple.get_theme_font("font").get_string_size(contenu, HORIZONTAL_ALIGNMENT_LEFT, -1, exemple.get_theme_font_size("font_size")).x + C.px(4))
		exemple.tooltip_text = exemple.text
		var lien_exemple := _label_reading(app, card, exemple, {"kind": "player", "id": str(player.id)}, "OfficeWatchedPlayer_" + str(player.id).validate_node_name(), str(player.name))
		if lien_exemple != null:
			# Cible d'au moins 24 px réels en petite fenêtre, centrée sur la ligne du texte.
			var haut_reel := maxf(lien_exemple.size.y, C.TARGET_MIN)
			lien_exemple.position.y -= (haut_reel - lien_exemple.size.y) / 2.0
			lien_exemple.size.y = haut_reel
			CarteSurvol.lier_info(app, lien_exemple, str(player.id), "squad", Callable(), false)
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
	var bouton := _zone(card, _cible_24(zone), "", action, id, 20)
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
	var status := ""
	var strategy: Variant = model.get("clubLife", {}).get("clubStrategy", {})
	var board: Dictionary = strategy.get("board", {}) if strategy is Dictionary and strategy.get("board") is Dictionary else {}
	for goal in board.get("objectives", []):
		if goal is Dictionary and str(goal.get("type", "")) == "rank" and goal.get("target") != null:
			target = int(goal.get("target"))
			label = "Top %d" % target if target > 1 else "Titre"
			status = str(goal.get("status", "pending"))
			break
	if target <= 0:
		status = ""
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
	var verdict: Array = {"met": ["Atteint", "good"], "missed": ["Manqué", "bad"], "unverified": ["Non vérifié", "muted"]}.get(status, [])
	if not verdict.is_empty():
		return {"label": label, "target": target, "rank": rank, "trend": verdict[0], "tone": verdict[1]}
	if rank == null: return {"label": label, "target": target, "rank": null, "trend": "à lancer", "tone": "muted"}
	var delta := target - int(rank)
	var trend := "en avance" if delta >= 2 else "dans l’objectif" if delta >= 0 else "à portée" if delta >= -2 else "en retard"
	return {"label": label, "target": target, "rank": int(rank), "trend": trend, "tone": "good" if delta >= 0 else "warn" if delta >= -2 else "bad"}
