extends "res://ui/immersive08/squad_filtres.gd"
## Écran Effectif : titre, tuiles du haut (APTES ouvre l'équilibre par poste), onglets (découpe de squad_canvas.gd).

const Equilibre = preload("res://ui/immersive08/equilibre_postes.gd")

# ---------------------------------------------------------------- titre et tuiles

func _entete_page() -> void:
	var saison := int(app.model.get("meta", {}).get("season", 1))
	var joueurs: Array = app.model.get("squad", [])
	var titre_effectif := D.text(self, 0, 64, "EFFECTIF", 58, C.IVORY, 800, 600)
	titre_effectif.add_theme_font_override("font", Charte.TITRE_FICHE)
	titre_effectif.name = "RosterTitre"
	# Sous le titre : deux pastilles neutres « 36 joueurs » et « 2026-27 » (plus de phrase, 21/11).
	var nombre := R.pastille(self, 0, 104, "%d joueur%s" % [joueurs.size(), "s" if joueurs.size() > 1 else ""], Charte.IVOIRE_2, "people", "RosterSousTitre")
	R.cliquable(nombre, _tous_les_joueurs, "RosterSousTitreOuvrir", "Tous les joueurs sous contrat")
	var saison_p := R.pastille(self, nombre.size.x / C.density + 10, 104, _saison_courte(G.season_label(saison)), Charte.IVOIRE_2, "calendar", "RosterSaison")
	R.cliquable(saison_p, func(): app._navigate("Calendrier"), "RosterSaisonOuvrir", "Calendrier de la saison " + G.season_label(saison))
	# Planificateur (maquette du 07/12) : les onglets se rangent à droite du titre et de ses pastilles.
	var police: Font = Charte.TITRE_FICHE
	var largeur_titre := police.get_string_size("EFFECTIF", HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(58))).x / C.density
	set_meta("titre_droite", maxf(largeur_titre, (nombre.size.x + saison_p.size.x) / C.density + 10.0))
	# Prêts : les tuiles de l'effectif laissent la place aux repères de la règle (maquette B).
	if int(state.get("immersive_tab", 0)) != ONGLET_PRETS: _tuiles(joueurs, saison)

## Moyenne de niveau du XV (numéros 1 à 15) et son évolution depuis le début de saison, si elle est connue pour tout le XV.
func _xv() -> Dictionary:
	var debuts := {}
	for fiche: Variant in app.model.get("decisions", {}).get("development", {}).get("professionals", []):
		if fiche is Dictionary and fiche.get("development") is Dictionary and fiche.development.get("seasonStart") != null:
			debuts[str(fiche.get("id", ""))] = float(fiche.development.seasonStart)
	var total := 0.0
	var debut := 0.0
	var nombre := 0
	var connus := true
	for p: Variant in app.model.get("squad", []):
		if not p is Dictionary: continue
		var numero: Variant = p.get("shirtNumber")
		if not ((numero is int or numero is float) and int(numero) >= 1 and int(numero) <= 15): continue
		if not (p.get("rating") is int or p.get("rating") is float): return {}
		total += float(p.rating)
		nombre += 1
		if debuts.has(str(p.get("id", ""))): debut += float(debuts[str(p.id)])
		else: connus = false
	if nombre == 0: return {}
	var resultat := {"moyenne": total / nombre}
	if connus: resultat.evolution = (total - debut) / nombre
	return resultat

## Pastille « 36 joueurs » : retire filtres et recherche (tous onglets, y compris Contrats).
func _tous_les_joueurs() -> void:
	state.family = "Tous"
	state.contract = "Tous"
	state.search = ""
	state.scroll = 0
	app.roster_filter = "Tous"
	app._render(false)

## « 2026-2027 » devient « 2026-27 » comme dans la maquette.
static func _saison_courte(libelle: String) -> String:
	var m := RegEx.create_from_string("^(\\d{4})-(\\d{2})(\\d{2})$").search(libelle)
	return m.get_string(1) + "-" + m.get_string(3) if m != null else libelle

static func _decimal(valeur: float) -> String:
	return ("%.1f" % valeur).replace(".", ",")

func _tuiles(joueurs: Array, saison: int) -> void:
	var blesses := 0
	var commotions := 0
	var suspendus := 0
	var selection := 0
	var fins := 0
	for p: Variant in joueurs:
		if not p is Dictionary: continue
		match U.indisponibilite(p):
			"blesse":
				var commotion: Variant = p.get("commotion")
				if commotion is Dictionary and bool(commotion.get("enCours", false)): commotions += 1
				else: blesses += 1
			"suspendu": suspendus += 1
			"selection": selection += 1
		if p.get("contractEnd") != null and int(p.contractEnd) <= saison: fins += 1
	var indispos := blesses + commotions + suspendus + selection
	var detail: Array[String] = []
	if blesses > 0: detail.append("%d blessé%s" % [blesses, "s" if blesses > 1 else ""])
	if commotions > 0: detail.append("%d commotion%s" % [commotions, "s" if commotions > 1 else ""])
	if suspendus > 0: detail.append("%d suspendu%s" % [suspendus, "s" if suspendus > 1 else ""])
	if selection > 0: detail.append("%d sél." % selection)
	var xv := _xv()
	var tendance := ""
	if xv.has("evolution"):
		var e: float = xv.evolution
		# Notation façon FM : sens de l'évolution seulement, jamais l'écart chiffré.
		tendance = "—" if absf(e) < .05 else ("▲" if e > 0 else "▼")
	var etroit := _etroit()
	var definitions := [
		{"id": "Aptes", "cap": "APTES ▾", "val": str(joueurs.size() - indispos), "suf": "/ %d" % joueurs.size(), "l": 250.0 if not etroit else 210.0, "act": "aptes", "aide": "Équilibre par poste"},
		{"id": "Indisponibles", "cap": "INDISPONIBLES", "val": str(indispos), "suf": " · ".join(detail) if not etroit else "", "l": 330.0 if not etroit else 250.0, "act": "indisponibles", "aide": "Indisponibles : " + (" · ".join(detail) if not detail.is_empty() else "aucun")},
		{"id": "Contrats", "cap": "FINS DE CONTRAT", "val": str(fins), "suf": "cette saison", "l": 290.0 if not etroit else 250.0, "act": "fin", "aide": "Contrats qui s’achèvent cette saison."},
		# Notation façon FM (choix B de Léo) : palier du XV écrit (absolu, vague), jamais la moyenne chiffrée.
		{"id": "Niveau", "cap": "NIVEAU DU XV", "val": str(Notation.palier_groupe(xv.moyenne).texte) if xv.has("moyenne") else "—", "taille": 36, "suf": tendance if not etroit else "", "l": 470.0 if not etroit else 340.0, "act": "niveau", "aide": "Niveau des quinze titulaires (clic : trier par niveau)." + ("
" + ("Stable cette saison" if tendance == "—" else ("En progrès" if tendance == "▲" else "En baisse") + " cette saison") if not tendance.is_empty() else "")},
	]
	# La case des indisponibles s'élargit pour écrire tout son détail.
	if not etroit: definitions[1].l = maxf(float(definitions[1].l), 40.0 + _largeur(str(indispos), 48, false, 800) + _largeur(str(definitions[1].suf), 18))
	# Planificateur : tuiles resserrées à leur contenu, chaque chiffre dans sa couleur.
	if _planificateur():
		var couleurs := [Color("3fcf7e"), Color("ff5d57"), Color("ecca35"), Color("4da3ff")]
		for i in definitions.size():
			var d: Dictionary = definitions[i]
			# Petite fenêtre : ces deux tuiles gardent le chiffre seul, la rangée des onglets passe à leur gauche.
			if d.id == "Indisponibles": d.suf = " · ".join(detail) if not etroit else ""
			if d.id == "Contrats" and etroit: d.suf = ""
			if etroit: d.cap = {"Indisponibles": "INDISPOS", "Contrats": "FINS CONTRAT"}.get(d.id, d.cap)
			if d.id == "Niveau": d.suf = tendance
			d.couleur = couleurs[i]
			var bas := _largeur(str(d.val), float(d.get("taille", 48)), false, 800) + (12.0 + _largeur(str(d.suf), 18) if not str(d.suf).is_empty() else 0.0)
			d.l = maxf(120.0 if etroit else 150.0, maxf(_largeur(str(d.cap), 17, false, 700), bas) + (28.0 if etroit else 34.0))
	var x := LARGEUR
	for i in range(definitions.size() - 1, -1, -1):
		var d: Dictionary = definitions[i]
		x -= float(d.l)
		_tuile(Rect2(x, 0, float(d.l), 88), d)
		x -= 14.0

func _tuile(zone: Rect2, d: Dictionary) -> void:
	var tuile := Button.new()
	tuile.name = "EffectifTuile" + str(d.id)
	tuile.focus_mode = Control.FOCUS_ALL
	tuile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tuile.accessibility_name = "%s %s %s" % [str(d.cap).trim_suffix(" ▾"), d.val, d.suf]
	tuile.tooltip_text = "" if d.id == "Aptes" else str(d.aide)
	tuile.add_theme_stylebox_override("normal", _plat(Charte.PANNEAU, Color.TRANSPARENT, 0, 16))
	tuile.add_theme_stylebox_override("hover", _plat(Charte.PANNEAU_2, Color.TRANSPARENT, 0, 16))
	tuile.add_theme_stylebox_override("pressed", _plat(Charte.PANNEAU_3, Color.TRANSPARENT, 0, 16))
	tuile.add_theme_stylebox_override("focus", _plat(Color.TRANSPARENT, Charte.IVOIRE, 2, 16))
	add_child(tuile)
	D.place(tuile, zone)
	load("res://ui/retour_tuile.gd").brancher(tuile, tuile, C.px(16))
	D.text(tuile, 16, 28, d.cap, 17, C.MUTED, 700, zone.size.x - 28)
	var taille := int(d.get("taille", 48))
	var valeur := _italique(D.text(tuile, 16, 72 if taille >= 40 else 70, d.val, taille, d.get("couleur", C.IVORY), 800, zone.size.x - 60 if taille < 40 else 200.0), false)
	valeur.name = "EffectifTuileValeur"
	var l := _largeur(str(d.val), taille, false, 800)
	if not str(d.suf).is_empty():
		D.text(tuile, 16 + l + 12, 68, d.suf, 18, C.MUTED, 500, zone.size.x - l - 40, HORIZONTAL_ALIGNMENT_LEFT, true).name = "EffectifTuileDetail"
	var marque_active := _marqueur(tuile, Rect2(0, 0, 6, zone.size.y))
	marque_active.name = "EffectifTuileActive"
	marque_active.visible = _tuile_active(str(d.act))
	_marques_tuiles[str(d.act)] = marque_active
	if d.id == "Aptes":
		# Le filtre « aptes » seuls reste à un clic, sur le compte en tête de la fenêtre.
		tuile.pressed.connect(func(): Equilibre.ouvrir(self, tuile))
		tuile.tree_exiting.connect(_fermer_equilibre)
	else:
		tuile.pressed.connect(_action_tuile.bind(str(d.act)))

func _action_tuile(action: String) -> void:
	if action == "niveau":
		state.immersive_tab = 0
		state.sort = "Niveau"; state.descending = true; app.roster_sort = "Niveau"
		state.scroll = 0
		state.focus = "EffectifTuileNiveau"
		app._render(false)
		return
	_appliquer_puce(action)

## Équilibre par poste (maquette « Les visages » du 07/12) : la fenêtre sous la tuile (equilibre_postes.gd).
func _fermer_equilibre() -> void:
	Equilibre.fermer(app)

# ---------------------------------------------------------------- onglets et liens

func _onglets() -> void:
	var courant := int(state.get("immersive_tab", 0))
	var planif := _planificateur()
	var x: float = get_meta("titre_droite", 230.0) + 28.0 if planif else 0.0
	var y := 22.0 if planif else Y_ONGLETS
	# Planificateur : « Comparer » et « Vestiaire » finissent la rangée des saisons.
	var y_liens := 120.0 if planif else Y_ONGLETS
	for i in VUES.size():
		# Planificateur en petite fenêtre : la rangée partage sa ligne avec les tuiles, ses onglets se resserrent.
		var largeur := _largeur(VUES[i], 19) + (20.0 if planif and _etroit() else 44.0)
		var onglet := _lien(self, Rect2(x, y, largeur, 44), VUES[i], func():
			state.immersive_tab = i
			state.erase("plan_fenetre")
			state.sort = ["Poste","Condition","Échéance","Potentiel","Poste","Poste"][i]
			state.descending = i in [1,3]
			app.roster_sort = state.sort
			app._render(), "RosterTab" + str(i), Charte.IVOIRE if i == courant else Charte.IVOIRE_2, 19.0, HORIZONTAL_ALIGNMENT_CENTER)
		onglet.accessibility_name = "Onglet " + VUES[i] + (" · actif" if i == courant else "")
		# Charte §7.1 : onglet en pilule, même rendu que les onglets de la coque (D.tab_state, sans icône).
		D.tab_state(onglet, Vector2(largeur, 44), i == courant, "")
		onglet.icon = null
		if planif and _etroit():
			for etat: String in ["normal", "hover", "pressed", "hover_pressed"]:
				var boite := onglet.get_theme_stylebox(etat) as StyleBoxFlat
				boite.content_margin_left = C.px(8)
				boite.content_margin_right = C.px(8)
		var focus_onglet := _plat(Color.TRANSPARENT, Charte.IVOIRE, 2, Charte.RAYON_PILULE)
		focus_onglet.set_expand_margin_all(2)
		onglet.add_theme_stylebox_override("focus", focus_onglet)
		x += largeur + (6.0 if planif and _etroit() else 8.0)
	if preload("res://ui/immersive08/prets_page.gd").ouverts(app):
		_onglet_prets(x, y, courant)
		x += _largeur("Prêts", 19) + 44.0 + (36.0 if preload("res://ui/immersive08/prets_page.gd").en_cours(app.model) > 0 else 0.0) + 8.0
	if preload("res://ui/immersive08/capitaines_page.gd").ouverts(app): _onglet_capitaines(x, y, courant)
	# Prêts : la droite de la rangée porte les repères de la règle.
	if courant == ONGLET_PRETS: return
	# À droite : changer d'onglet, comparer, Vestiaire.
	var droite := LARGEUR
	var largeur_vestiaire := _largeur("Vestiaire →", 19) + 24.0 if planif else 170.0
	var vestiaire := _lien(self, Rect2(droite - largeur_vestiaire, y_liens, largeur_vestiaire, 44), "Vestiaire →", func(): app._navigate("Vestiaire"), "RosterOpenLocker", Charte.IVOIRE, 19.0, HORIZONTAL_ALIGNMENT_CENTER, true)
	vestiaire.tooltip_text = "Ouvrir le vestiaire"
	droite -= largeur_vestiaire + (4.0 if planif else 16.0)
	var texte := "Comparer %d/2 →" % app.management_ui.compare.size()
	var largeur_comparer := _largeur("Comparer 2/2 →", 19) + (24.0 if planif else 36.0)
	compare = _lien(self, Rect2(droite - largeur_comparer, y_liens, largeur_comparer, 44), texte, func(): app.SquadViews.comparison(app), "OpenComparison", Charte.IVOIRE, 19.0, HORIZONTAL_ALIGNMENT_CENTER, true)
	droite -= largeur_comparer + (4.0 if planif else 16.0)
	# « Ctrl Tab » (onglet suivant) est dans l'aide « ? » du pied du tableau (21/11).
	if app.model.get("epcrPreparation") is Dictionary:
		var texte_europe := "Europe →" if planif else "Préparer l’Europe →"
		var largeur_europe := _largeur(texte_europe, 19) + 24.0 if planif else 300.0
		var europe := _lien(self, Rect2(droite - largeur_europe, y_liens, largeur_europe, 44), texte_europe, func(): load("res://ui/immersive08/europe_canvas.gd").open(app), "OpenEpcrPreparation", Charte.IVOIRE, 19.0, HORIZONTAL_ALIGNMENT_CENTER, true)
		europe.tooltip_text = "Préparer la campagne européenne"
		droite -= largeur_europe + 4.0
	set_meta("plan_liens_x", droite - 4.0)

## Onglet « Prêts » et le nombre de joueurs partis.
func _onglet_prets(x: float, y: float, courant: int) -> void:
	var nombre: int = preload("res://ui/immersive08/prets_page.gd").en_cours(app.model)
	var actif := courant == ONGLET_PRETS
	var largeur := _largeur("Prêts", 19) + 44.0 + (36.0 if nombre > 0 else 0.0)
	var onglet := _lien(self, Rect2(x, y, largeur, 44), "Prêts", func():
		state.immersive_tab = ONGLET_PRETS
		state.erase("plan_fenetre")
		app._render(), "RosterTab%d" % ONGLET_PRETS, Charte.IVOIRE if actif else Charte.IVOIRE_2, 19.0, HORIZONTAL_ALIGNMENT_CENTER)
	onglet.accessibility_name = "Onglet Prêts" + (" · actif" if actif else "")
	D.tab_state(onglet, Vector2(largeur, 44), actif, "")
	onglet.icon = null
	var focus_onglet := _plat(Color.TRANSPARENT, Charte.IVOIRE, 2, Charte.RAYON_PILULE)
	focus_onglet.set_expand_margin_all(2)
	onglet.add_theme_stylebox_override("focus", focus_onglet)
	if nombre > 0:
		onglet.alignment = HORIZONTAL_ALIGNMENT_LEFT
		for etat: String in ["normal", "hover", "pressed", "hover_pressed"]:
			var style := onglet.get_theme_stylebox(etat) as StyleBoxFlat
			if style != null: style.content_margin_left = C.px(24)
		var badge := D.rect(onglet, Rect2(largeur - 46, 8, 28, 28), Color("4fd1c5"), 999)
		badge.name = "PretsBadge"
		D.text(badge, 14, 21, str(nombre), 17, Charte.ENCRE, 800, 28, HORIZONTAL_ALIGNMENT_CENTER)

## Onglet « Capitaines » (carrières qui ont le brassard).
func _onglet_capitaines(x: float, y: float, courant: int) -> void:
	var actif := courant == ONGLET_CAPITAINES
	var serre := _planificateur() and _etroit()
	var largeur := _largeur("Capitaines", 19) + (20.0 if serre else 44.0)
	var onglet := _lien(self, Rect2(x, y, largeur, 44), "Capitaines", func():
		state.immersive_tab = ONGLET_CAPITAINES
		state.erase("plan_fenetre")
		app._render(), "RosterTab%d" % ONGLET_CAPITAINES, Charte.IVOIRE if actif else Charte.IVOIRE_2, 19.0, HORIZONTAL_ALIGNMENT_CENTER)
	onglet.accessibility_name = "Onglet Capitaines" + (" · actif" if actif else "")
	D.tab_state(onglet, Vector2(largeur, 44), actif, "")
	onglet.icon = null
	if serre:
		for etat: String in ["normal", "hover", "pressed", "hover_pressed"]:
			var boite := onglet.get_theme_stylebox(etat) as StyleBoxFlat
			boite.content_margin_left = C.px(8)
			boite.content_margin_right = C.px(8)
	var focus_onglet := _plat(Color.TRANSPARENT, Charte.IVOIRE, 2, Charte.RAYON_PILULE)
	focus_onglet.set_expand_margin_all(2)
	onglet.add_theme_stylebox_override("focus", focus_onglet)

func _planificateur() -> bool:
	return int(state.get("immersive_tab", 0)) == 4

func _onglet_suivant() -> void:
	var onglets: Array = range(VUES.size())
	if preload("res://ui/immersive08/prets_page.gd").ouverts(app): onglets.append(ONGLET_PRETS)
	if preload("res://ui/immersive08/capitaines_page.gd").ouverts(app): onglets.append(ONGLET_CAPITAINES)
	var i: int = onglets[(onglets.find(int(state.get("immersive_tab", 0))) + 1) % onglets.size()]
	state.immersive_tab = i
	state.sort = ["Poste","Condition","Échéance","Potentiel","Poste","Poste","Poste","Poste"][i]
	state.descending = i in [1,3]
	app.roster_sort = state.sort
	app._render()

func _input(event: InputEvent) -> void:
	var touche := event as InputEventKey
	if touche == null or not touche.pressed or touche.echo or not is_visible_in_tree(): return
	if touche.keycode == KEY_TAB and touche.ctrl_pressed and not touche.alt_pressed:
		get_viewport().set_input_as_handled()
		_onglet_suivant()
		return
	var recherche := find_child("RosterSearch", true, false) as LineEdit
	if recherche != null and touche.keycode == KEY_SLASH and not touche.ctrl_pressed and not touche.alt_pressed and not (get_viewport().gui_get_focus_owner() is LineEdit):
		get_viewport().set_input_as_handled()
		recherche.grab_focus()
