extends "res://ui/immersive08/recruitment_cout.gd"
## Écran Recrutement : une ligne du tableau (cellules, étoile, action, survol) (découpe de recruitment_canvas.gd, sans changement).
const Style = preload("res://ui/style_lecture.gd")
const Echelle = preload("res://ui/echelle_attributs.gd")
const EtoileSuivi = preload("res://ui/immersive08/etoile_suivi.gd")
const SIGNES_JEU := {"▲▲": Color("2ee676"), "▲": Color("9be0ad"), "=": Color("b9c4bf"), "▼": Color("ff6b66"), "—": Color("7f8c87")}

func _cellule(row: Control, id: String, valeur: String, couleur: Color = Charte.IVOIRE, gras: bool = false) -> Label:
	var col := _col(id)
	if col.is_empty(): return null
	var droite: bool = col.align == 2
	var texte := D.text(row, col.x + (col.w if droite else 0), 22 + _dy_ligne(), valeur, 20 if gras else 18, couleur, 700 if gras else 600, col.w, HORIZONTAL_ALIGNMENT_RIGHT if droite else HORIZONTAL_ALIGNMENT_LEFT)
	texte.tooltip_text = ""
	return texte

## Décalage vertical du contenu d'une ligne plus haute que 32 (720p) : le contenu reste centré.
static func _dy_ligne() -> float:
	return (_h_ligne() - ROW_HEIGHT) / 2.0

## Observation d'une piste en pastille (charte : icône + chiffre, pas de phrase) : [icône, mot court, couleur, infobulle].
## En cours = sablier + semaines restantes ; rapport ou observée = œil + mot du rapport ; non observée = œil éteint + « — ».
func _observation_text(item: Dictionary, report: Dictionary) -> Array:
	var scouting: Dictionary = item.get("scouting", {}) if item.get("scouting") is Dictionary else {}
	if scouting.get("pending", false):
		var job: Variant = scouting.get("job")
		if job is Dictionary and job.get("remainingWeeks") != null:
			return ["hourglass", "%s sem." % G.n(job.remainingWeeks), Charte.REPOS, "Observation en cours · " + P.plural(int(job.remainingWeeks), "semaine restante", "semaines restantes")]
		return ["hourglass", "…", Charte.REPOS, "Observation en cours"]
	if not report.is_empty():
		var source := str(report.get("assessment", {}).get("source", ""))
		return ["search", _report_label(report), Charte.IVOIRE, source if not source.is_empty() else "Rapport conservé"]
	if _observed(item): return ["search", Sort.report_label(item), Charte.IVOIRE_2, "Observé"]
	return ["search", "—", Charte.IVOIRE_3, "Non observé"]

## Pastille d'observation dans la cellule « obs » (non cliquable par elle-même : le lien du rapport la recouvre).
func _pastille_observation(row: Control, observation: Array) -> void:
	var col := _col("obs")
	if col.is_empty(): return
	var texte := str(observation[1])
	# Jusqu'à 10 unités dans l'écart avant la colonne « Action » : un avis long reste dans sa pilule.
	var largeur := minf(col.w + 10.0, _largeur_pastille(texte, true) - 6.0)
	var pilule := D.rect(row, Rect2(col.x, _dy_ligne() + 4, largeur, 24), Charte.PANNEAU_3.lerp(observation[2], .14) if observation[2] != Charte.IVOIRE_3 else Color.TRANSPARENT, Charte.RAYON_PILULE)
	pilule.name = "MarketObservationPastille"
	pilule.tooltip_text = str(observation[3])
	pilule.mouse_filter = Control.MOUSE_FILTER_PASS
	var image := TextureRect.new()
	image.texture = C.icon_texture(str(observation[0]), observation[2])
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pilule.add_child(image)
	D.place(image, Rect2(8, 4, 16, 16))
	var mot := D.text(pilule, 24, 18, texte, 16, observation[2], 700, largeur - 34)
	mot.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _row(item: Dictionary, index: int, selected: bool) -> void:
	var player := item if tab != 3 else _market_player(str(item.get("playerId", "")))
	var report: Dictionary = item if tab == 3 else report_by_player.get(str(item.id), {})
	var player_id := str(item.get("playerId", item.id))
	var row := Button.new()
	row.name = "MarketReport_" + str(item.id) if tab == 3 else "MarketPlayer_" + player_id.replace(":", "_")
	row.set_meta("player_id", player_id)
	row.accessibility_name = "%s, %s" % [item.get("name", "Joueur inconnu"), item.get("pos", "Poste inconnu")]
	load("res://ui/survol_ligne.gd").appliquer(row, selected, Color.TRANSPARENT, app.accent)
	table_rows.add_child(row)
	# Hauteur de ligne : 32 unités, portée à 24 px affichés au moins à 720p (cible de clic) ; contenu centré.
	var h := _h_ligne()
	var dy := _dy_ligne()
	D.place(row, Rect2(0, index * h, WIDTH, h))
	D.line(row, Vector2(0, h - 1), Vector2(WIDTH, h - 1), Color(Charte.FILET, .5))
	var assessment: Dictionary = report.get("assessment", {})
	var releve := _releve()
	var ancienne: bool = Releve.suivi(item) if releve else player_id in app.management_ui.shortlist
	# Liste de suivi (toutes sources) : l'étoile est pleine aussi pour un joueur épinglé ailleurs ou suivi au Marché entre clubs.
	var suivi: bool = ancienne or EtoileSuivi.suivi(app, player_id)
	_portrait(row, Rect2(56, 2 + dy, 28, 28), player, player_id)
	var drapeau := Identity.flag_texture(str(player.get("playerFacts", {}).get("flagCode", "")) if player.get("playerFacts") is Dictionary else "")
	var x_nom := 128.0
	if drapeau != null:
		var image := TextureRect.new()
		image.name = "MarketFlag"
		image.texture = drapeau
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(image)
		D.place(image, Rect2(92, 7 + dy, 26, 18))
		x_nom = 128.0
	var ligne_nom := D.text(row, x_nom, 22 + dy, str(item.get("name", "—")), 20, Charte.IVOIRE, 700, _col("nom").get("w", 300.0) - 26.0 if tab != 3 else 300.0)
	ligne_nom.name = "MarketName"
	if tab == 3:
		_cellule(row, "poste", str(item.get("pos", "—")))
		_cellule(row, "date", str(assessment.get("source", "Date non conservée")), Charte.IVOIRE_2)
		_cellule(row, "obs", _report_label(report), Charte.IVOIRE)
	else:
		_cellule(row, "poste", str(item.get("pos", "—")), Charte.IVOIRE_2)
		var nom_club := _club(item)
		if not nom_club.is_empty(): _cellule(row, "club", nom_club, Charte.IVOIRE_2)
		_cellule(row, "age", G.n(item.get("age", "—")))
		# Couleur de la lettre MONTRÉE (palette de la notation), jamais celle de la valeur cachée.
		var staff: Script = load("res://ui/notation_staff.gd")
		var lettre_niveau: Dictionary = staff.lettre_champ(item, "rating", load("res://ui/player_knowledge_text.gd").owned(item))
		# Jamais observé : « — » plutôt que « ? », comme la Base des joueurs (décision de Léo, 17/12/2026).
		var niv := G.rating_text(item)
		var pot := G.potential_text(item if not item.is_empty() else report)
		_cellule(row, "niveau", "—" if niv == "?" else niv, staff.couleur(int(lettre_niveau.bas)).lightened(.15) if int(lettre_niveau.bas) >= 0 else Charte.IVOIRE_3, true)
		_cellule(row, "potentiel", "—" if pot == "?" else pot, Charte.IVOIRE_2, true)
		var jeu := _col("jeu")
		if not jeu.is_empty():
			var style := Style.plan(app.model)
			D.rect(row, Rect2(jeu.x - 10, 0, jeu.w + 20, _h_ligne() - 1), Color(Style.style(style).couleur, .10)).mouse_filter = Control.MOUSE_FILTER_IGNORE
			var signe: String = Style.recrue(app.model, item, style, load("res://ui/immersive08/rapport_recruteur.gd")._poste(item)).signe
			var marque := D.text(row, jeu.x + jeu.w / 2.0, 22 + dy, signe, 19, SIGNES_JEU[signe], 800, jeu.w, HORIZONTAL_ALIGNMENT_CENTER)
			marque.name = "MarketNotreJeu"
			marque.set_meta("signe", signe)
			marque.set_meta("joueur", str(item.get("id", "")))
		var forme := _col("forme")
		if not forme.is_empty() and item.get("formeRecente") is Dictionary:
			# Cinq cases à la largeur de la colonne (plus étroite à 720p, où les attributs restent visibles).
			Listes.dessiner_forme(self, row, Rect2(forme.x, 1 + dy, forme.w, ROW_HEIGHT - 2), item.formeRecente, str(item.get("name", "")), minf(34.0, (forme.w + 6.0) / 5.0 - 6.0)).name = "MarketForm"
		var attributs := Attributs.detail(item, false)
		if not attributs.is_empty() or Attributs.cachees(item):
			for pair: Array in [["touche", "lineoutThrow"], ["melee", "scrumTechnique"], ["gratt", "jackal"], ["plaq", "tackling"]]:
				var valeur: Variant = attributs.get(pair[1])
				if valeur is int or valeur is float: _cellule(row, pair[0], Echelle.texte(valeur), Echelle.couleur(valeur), true)
				elif Attributs.cachees(item): _cellule(row, pair[0], "?", Charte.IVOIRE_3, true)
		var fin: Variant = item.get("contractEnd")
		if fin is int or fin is float: _cellule(row, "fin", G.contract_year(fin), Charte.IVOIRE_2)
		# Indemnité : montant entier dès 1080p, court (« 1,2 M€ ») à 720p pour tenir dans la colonne.
		var indemnite: Variant = item.get("fee")
		_cellule(row, "indemnite", _compact(int(indemnite)) if C.dense() and (indemnite is int or indemnite is float) else _money(indemnite), Charte.IVOIRE, true)
		_cellule(row, "salaire", G.salary(item.get("salary")), Charte.IVOIRE_2)
		# Relève : un candidat bloqué dit pourquoi (effectif complet, trésorerie, match en cours…) à la place de l'observation.
		var blocage := str(item.get("reason", "")) if releve else ""
		_pastille_observation(row, ["warning", blocage, Charte.PERTE, blocage] if not blocage.is_empty() else _observation_text(item, report))
	# Étoile : suivre / ne plus suivre (l'état est dit en mots dans l'infobulle et le nom accessible).
	if tab != 3 and not player.is_empty():
		var etoile := Button.new()
		etoile.name = "Star_" + player_id.replace(":", "_")
		etoile.flat = true
		etoile.text = "★" if suivi else "☆"
		etoile.add_theme_font_override("font", Charte.TITRE_GRAS)
		etoile.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(20)))
		for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]: etoile.add_theme_color_override(etat, Charte.IVOIRE if suivi else Charte.IVOIRE_3)
		etoile.add_theme_stylebox_override("normal", C.box(Color.TRANSPARENT, Color.TRANSPARENT, 8, 0))
		etoile.add_theme_stylebox_override("hover", C.box(Charte.PANNEAU_3, Color.TRANSPARENT, 8, 0))
		var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, 8, 0)
		focus.set_border_width_all(2)
		etoile.add_theme_stylebox_override("focus", focus)
		etoile.accessibility_name = ("Retirer du suivi : " if suivi else "Suivre cette piste : ") + str(item.get("name", ""))
		etoile.tooltip_text = ""
		var context: Variant = app.model.get("clubLife", {}).get("managerCareer", {}).get("context")
		if releve:
			# Relève : la commande de suivi de l'ancienne page (`regen_shortlist`), même liste suivie partagée.
			# Cadenas seul : le motif est dit une fois après les filtres (recruitment_filtres.gd).
			Ferme.si(etoile, Releve.suivi_bloque(app, item) and not app.waiting, _motif_etoiles() if not _motif_etoiles().is_empty() else "ferme", "", Ferme.ICONE)
			Ferme.occupe(etoile, app.waiting)
			etoile.pressed.connect(func():
				if suivi and not ancienne: EtoileSuivi.basculer(app, player_id, "cibles")
				else: Releve.suivre(app, item))
		else:
			Ferme.si(etoile, not app.waiting and (not app._live().is_empty() or app.model.meta.get("phase", "") == "ended" or not context is Dictionary), _motif_etoiles() if not _motif_etoiles().is_empty() else "ferme", "", Ferme.ICONE)
			Ferme.occupe(etoile, app.waiting)
			etoile.pressed.connect(func():
				# Joueur suivi ailleurs (liste de suivi) mais pas dans l'ancienne liste : le retrait passe par la liste de suivi.
				if suivi and not ancienne: EtoileSuivi.basculer(app, player_id, "cibles")
				else: app._command("manager_recruitment_watch", {"context": context.duplicate(true), "playerId": player_id}))
		etoile.set_meta("player_id", player_id)
		row.add_child(etoile)
		# 48 unités de large, portées à 24 px affichés au moins à 720p (C.reach), sans mordre sur le portrait (x 56).
		D.place(etoile, Rect2(2, 0, maxf(48.0, C.reach(48.0)), h))
	# Action de la ligne : Observer · frais (envoie le recruteur, comme le bouton du bas), En cours, Approcher (écran d'offre).
	if tab != 3 and not player.is_empty():
		var col := _col("action")
		var en_cours: bool = item.get("scouting", {}).get("pending", false) if item.get("scouting") is Dictionary else false
		var approcher: bool = (_observed(item) or releve) and not en_cours
		# Vedette qui refuse notre club : dit sur la ligne, ni observation ni approche à proposer d’ici.
		var refuse: bool = item.get("vedette", false) or player.get("vedette", false)
		var libelle := "Refuse" if refuse else "En cours" if en_cours else "Approcher" if approcher else "Observer"
		# Les frais sont sur le bouton avant le clic ; observation impossible (trésorerie, file pleine…) : grisé, raison en infobulle.
		var suivi_ligne: Dictionary = player.scouting if player.get("scouting") is Dictionary else {}
		var observe_ligne := libelle == "Observer" and not suivi_ligne.is_empty()
		var impossible := observe_ligne and not bool(suivi_ligne.get("available", false))
		# 720p (texte au plancher) : frais abrégés (« 5 k€ », comme la pastille du bas), le mot tient dans sa colonne.
		if observe_ligne: libelle += " · " + (_compact(int(suivi_ligne.get("cost", 0))) if C.plancher > C.px(17) else G.euros(suivi_ligne.get("cost", 0)))
		var action := Button.new()
		action.name = "MarketRowAction_" + player_id.replace(":", "_")
		action.text = libelle
		action.focus_mode = Control.FOCUS_ALL
		action.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		C.style_bouton_lien(action, 17)
		action.add_theme_color_override("font_color", Charte.IVOIRE if approcher else Charte.IVOIRE_2)
		action.alignment = HORIZONTAL_ALIGNMENT_LEFT
		# Relève : « Approcher » comme sur l'ancienne page, sans observation préalable, fermé si le candidat est bloqué.
		var bloque: bool = releve and not bool(item.get("available", false))
		Ferme.si(action, not refuse and not en_cours and (impossible or bloque), _cle_observation(str(suivi_ligne.get("reason", ""))) if impossible else _cle_approche(item), str(suivi_ligne.get("reason", "")) if impossible else str(item.get("reason", "")))
		Ferme.occupe(action, refuse or en_cours or (releve and app.waiting))
		if refuse: action.tooltip_text = str(item.get("reason", player.get("reason", "")))
		action.set_meta("player_id", player_id)
		action.accessibility_name = "%s : %s" % [libelle, item.get("name", "")]
		action.pressed.connect(func():
			if approcher: _approcher(item)
			else:
				state.player_id = str(item.id)
				_refresh()
				_observer(player))
		row.add_child(action)
		# Toute la hauteur de la ligne (≥ 24 px affichés à 720p).
		D.place(action, Rect2(col.x + 6, 0, col.w - 12, h))
	# Nom et portrait : survol = rien, clic = fiche complète ; la carte joueur vient seulement du « i » juste après le nom
	# (0,5 s de survol, ou focus + I) : règle de Léo du 25/11.
	var entity_target := {"kind":"report", "id":str(item.id)} if tab == 3 else {"kind":"market", "id":player_id}
	if tab != 3 and not player.is_empty():
		_reading_area(row, Rect2(52, 0, 72, h), entity_target, "MarketPortrait_" + str(item.id).validate_node_name(), str(item.get("name", "Dossier")))
	var largeur_nom: float = _col("nom").get("w", 330.0) if tab != 3 else 330.0
	var nom_lien := _reading_area(row, Rect2(x_nom - 4, 0, largeur_nom, h), entity_target, "MarketEntity_" + str(item.id).validate_node_name(), str(item.get("name", "Dossier")))
	if tab != 3 and nom_lien != null and not player.is_empty():
		# Liaison clavier seulement (focus + I) : sans « carte_info », le guetteur n'ouvre rien au survol du nom.
		CarteSurvol.lier(app, nom_lien, player_id, "market")
		var police: Font = C.font(700)
		# (i) : 18 unités dès 1080p ; à 720p, porté à 24 px affichés (C.reach), toujours juste après le nom.
		var ti := C.reach(24.0) if C.dense() else 18.0
		var largeur := minf(largeur_nom - 26.0 - ti, police.get_string_size(str(item.get("name", "—")), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(20))).x / C.density)
		# À 720p la zone reste de 24 px mais le cercle dessiné rétrécit (centré) : on rapproche la zone du nom d'autant.
		var marge := ti * .16 if C.dense() else 0.0
		var info_ligne := CarteSurvol.icone(app, row, Rect2(x_nom + largeur + 6 - marge, (h - ti) / 2.0, ti, ti), player_id, "market")
		_glyphe_reduit(info_ligne, .68)
	if tab != 3 and not report.is_empty():
		var col := _col("obs")
		if not col.is_empty(): _reading_area(row, Rect2(col.x - 4, 0, mini(col.w, 360), h), {"kind":"report", "id":str(report.get("id", ""))}, "MarketReportLink_" + str(report.get("id", "")).validate_node_name(), "Rapport d’observation · " + str(item.get("name", "")))
	row.pressed.connect(func():
		state["report_id" if tab == 3 else "player_id"] = str(item.id)
		var target := str(row.name)
		_refresh()
		var focused := table_rows.get_node_or_null(target) as Button
		if focused != null: FocusLater.grab(focused))
