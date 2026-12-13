extends RefCounted
## Sélections › Convocations et Disponibilités en format B (choix de Léo du 05/12/2026) : joueurs groupés par sélection
## sous un bandeau (drapeau, nom, nombre, dates, état), lignes façon Effectif, (i) pour la mini-fiche, clic sur le nom =
## fiche. Affichage seulement : les données viennent du moteur (international.callups, availability).
const C = preload("res://ui/immersive08/components.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const PastillesClub = preload("res://ui/immersive08/pastilles_club.gd")
const CarteSurvol = preload("res://ui/carte_joueur_survol.gd")
const Notation = preload("res://ui/notation_staff.gd")

## Colonnes de « Mes convoqués » : titre, poids de largeur.
const COLONNES := [["JOUEUR", 3.4], ["POSTE", 1.9], ["NIV.", .8], ["CONDITION", 1.9], ["ÂGE", .7], ["CONTRAT", .9], ["RETOUR", 1.7]]

static func _iv() -> GDScript: return load("res://ui/international_view.gd")
static func _vue() -> GDScript: return load("res://ui/selections_vue.gd")
static func _visuel() -> GDScript: return load("res://ui/selections_visuel.gd")

# ---------------------------------------------------------------- données

static func _dispo(international: Dictionary) -> Dictionary:
	return international.get("availability", {}) if international.get("availability") is Dictionary else {}

static func _squad(app: Control) -> Dictionary:
	var r := {}
	for p: Variant in app.model.get("squad", []):
		if p is Dictionary: r[str(p.get("id", ""))] = p
	return r

## Un joueur de availability.players est réellement parti du club à la date du jour : début ≤ aujourd'hui < returnDate.
static func est_absent(p: Dictionary, today: String) -> bool:
	if today.is_empty(): return true
	var du := str(p.get("from", ""))
	var retour := str(p.get("returnDate", ""))
	return (du.is_empty() or du <= today) and (retour.is_empty() or retour > today)

## Joueurs du club réellement absents aujourd'hui (camps libérés + tournée d'été en cours), une ligne par joueur.
## C'est exactement l'ensemble des lignes « convoqué » de Disponibilités.
static func absents(international: Dictionary) -> Array:
	var dispo := _dispo(international)
	if not dispo.get("players") is Array: return []
	var today := str(dispo.get("date", ""))
	var vus := {}
	var r: Array = []
	for p: Variant in dispo.players:
		if not p is Dictionary or not est_absent(p, today): continue
		var pid := str(p.get("id", ""))
		if pid.is_empty() or vus.has(pid): continue
		vus[pid] = true
		r.append(p)
	return r

## Nombre de joueurs réellement partis, une fois chacun. Club dirigé : joueurs uniques de availability.players absents
## aujourd'hui (repli absentCount si availability manque) ; sélectionneur seul : joueurs uniques des rassemblements.
static func compte(international: Dictionary) -> int:
	var dispo := _dispo(international)
	if dispo.get("clubManaged", false):
		if not dispo.get("players") is Array: return int(dispo.get("absentCount", 0))
		return absents(international).size()
	var vus := {}
	for camp: Variant in international.get("callups", []):
		if not camp is Dictionary: continue
		for p: Variant in camp.get("players", []):
			if p is Dictionary: vus[str(p.get("id", ""))] = true
	return vus.size()

## Date du premier retour parmi les joueurs réellement absents (« Retour attendu »), vide s'il n'y en a pas.
static func prochain_retour(international: Dictionary) -> String:
	var r := ""
	var lignes: Array = absents(international) if _dispo(international).get("clubManaged", false) else []
	for p: Dictionary in lignes:
		var d := str(p.get("returnDate", ""))
		if not d.is_empty() and (r.is_empty() or d < r): r = d
	return r

## Convoqués groupés par sélection : [{nation, nom, from, through, joueurs[fiche], etat}]. Club dirigé : les joueurs
## réellement partis (availability.players), « En sélection » pour un camp, « Tournée d'été » pour la tournée, une fois
## chacun ; sélectionneur seul : joueurs uniques des rassemblements en cours.
static func convoques(app: Control, international: Dictionary) -> Array:
	var club: bool = _dispo(international).get("clubManaged", false)
	var squad := _squad(app)
	var groupes: Array = []
	if club:
		var cles := {}
		var vus := {}
		for p: Dictionary in absents(international):
			var pid := str(p.get("id", ""))
			if not squad.has(pid) or vus.has(pid): continue
			vus[pid] = true
			var nid := str(p.get("nation", ""))
			var tournee := str(p.get("competitionId", "")) == "tournee-ete"
			var cle := ("t:" if tournee else "c:") + nid
			if not cles.has(cle): cles[cle] = {"nation": nid, "nom": _nom_nation(app, nid, str(p.get("nationName", nid))), "from": str(p.get("from", "")), "through": str(p.get("through", "")), "joueurs": [], "etat": "tournee" if tournee else "encours", "retours": {}}
			var g: Dictionary = cles[cle]
			if str(p.get("from", "")) < str(g.from): g.from = str(p.get("from", ""))
			if str(p.get("through", "")) > str(g.through): g.through = str(p.get("through", ""))
			g.joueurs.append(squad[pid])
			g.retours[pid] = str(p.get("returnDate", ""))
		for cle: String in cles: groupes.append(cles[cle])
		groupes.sort_custom(func(a: Dictionary, b: Dictionary):
			if a.etat != b.etat: return str(a.etat) == "encours"
			return a.joueurs.size() > b.joueurs.size() if a.joueurs.size() != b.joueurs.size() else str(a.nom) < str(b.nom))
	else:
		var par_nation := {}
		for camp: Variant in international.get("callups", []):
			if not camp is Dictionary: continue
			var nid := str(camp.get("nation", ""))
			if nid.is_empty(): continue
			if not par_nation.has(nid): par_nation[nid] = {"nation": nid, "from": str(camp.get("from", "")), "through": str(camp.get("through", "")), "joueurs": [], "vus": {}, "etat": "encours"}
			var g: Dictionary = par_nation[nid]
			if str(camp.get("from", "")) < str(g.from): g.from = str(camp.get("from", ""))
			if str(camp.get("through", "")) > str(g.through): g.through = str(camp.get("through", ""))
			for p: Variant in camp.get("players", []):
				if not p is Dictionary: continue
				var pid := str(p.get("id", ""))
				if g.vus.has(pid): continue
				g.vus[pid] = true
				g.joueurs.append(squad.get(pid, p))
		for nid: String in par_nation:
			var g: Dictionary = par_nation[nid]
			if (g.joueurs as Array).is_empty(): continue
			g.erase("vus")
			g.nom = _nom_nation(app, nid, nid)
			groupes.append(g)
		groupes.sort_custom(func(a: Dictionary, b: Dictionary): return a.joueurs.size() > b.joueurs.size() if a.joueurs.size() != b.joueurs.size() else str(a.nom) < str(b.nom))
	# Revenus de la semaine (availability.returned) : un bandeau « Revenu » par sélection, après les convoqués.
	var revenus := {}
	for r: Variant in _dispo(international).get("returned", []):
		if not r is Dictionary or not squad.has(str(r.get("id", ""))): continue
		var nid := str(r.get("nation", ""))
		if not revenus.has(nid): revenus[nid] = {"nation": nid, "nom": _nom_nation(app, nid, str(r.get("nationName", nid))), "from": str(r.get("from", "")), "through": str(r.get("through", "")), "joueurs": [], "etat": "revenu", "retour": str(r.get("returnDate", ""))}
		revenus[nid].joueurs.append(squad[str(r.id)])
	for nid: String in revenus: groupes.append(revenus[nid])
	return groupes

static func _nom_nation(app: Control, nid: String, repli: String) -> String:
	var team: Dictionary = _iv().team_by_id(app.model, nid)
	return str(team.get("name", repli)) if not team.is_empty() else repli

# ---------------------------------------------------------------- pièces

## Bandeau de sélection : drapeau, NOM (clic = fiche de la sélection), nombre, dates, pastille d'état.
static func bandeau(app: Control, nid: String, nom: String, n: int, du: String, au: String, etat: String, couleur: Color, icone: String, id: String) -> PanelContainer:
	var cadre := PanelContainer.new()
	cadre.name = id
	cadre.set_meta("immersive_style_applied", true)
	var fond := C.box(Charte.BANDEAU_ENTETE.lerp(couleur, .14), Color.TRANSPARENT, 0, 0)
	fond.shadow_size = 0
	fond.content_margin_left = C.px(10); fond.content_margin_right = C.px(14)
	fond.content_margin_top = C.px(4); fond.content_margin_bottom = C.px(4)
	fond.border_color = couleur
	fond.border_width_left = maxi(2, C.px(5))
	cadre.add_theme_stylebox_override("panel", fond)
	var rangee := C.h(C.px(12))
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(rangee)
	var drapeau: Control = _vue()._drapeau(app, nid, 40)
	drapeau.name = "Drapeau"
	rangee.add_child(drapeau)
	var titre := Button.new()
	titre.name = "Nom"
	titre.text = nom.to_upper()
	titre.flat = true
	titre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	titre.custom_minimum_size.y = maxi(24, C.px(C.reach(36)))
	titre.add_theme_font_override("font", Charte.TITRE_FICHE)
	titre.add_theme_font_size_override("font_size", maxi(15, C.px(30)))
	for e in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: titre.add_theme_color_override(e, Charte.IVOIRE)
	for st in ["normal", "pressed"]: titre.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	titre.add_theme_stylebox_override("hover", C.box(Color(Charte.IVOIRE, .07), Color.TRANSPARENT, Charte.RAYON_PETIT, 2))
	titre.add_theme_stylebox_override("focus", C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_PETIT, 2))
	titre.accessibility_name = "Consulter la sélection · " + nom
	if not _iv().team_by_id(app.model, nid).is_empty():
		titre.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		titre.set_meta("entity_kind", "nation")
		titre.set_meta("entity_id", nid)
		titre.pressed.connect(func(): app.navigation_controller.open_entity({"kind": "nation", "id": nid}))
	else: titre.disabled = true
	rangee.add_child(titre)
	var nombre := C.label(str(n), 30, couleur.lerp(Charte.IVOIRE, .15), true, 800)
	nombre.name = "Nombre"
	nombre.add_theme_font_override("font", Charte.TITRE_FICHE)
	nombre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rangee.add_child(nombre)
	var vide := Control.new()
	C.fill(vide)
	vide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rangee.add_child(vide)
	var dates := C.label("%s → %s" % [_vue()._jj_mm(du), _vue()._jj_mm(au)] if not du.is_empty() and not au.is_empty() else "—", 20, Charte.IVOIRE_2, true, 700)
	dates.name = "Dates"
	dates.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rangee.add_child(dates)
	var pastille := PastillesClub.pastille(etat, couleur, icone, "", 17, "Etat")
	_vue()._ignorer(pastille)
	pastille.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rangee.add_child(pastille)
	return cadre

## État d'un groupe : [texte, couleur, icône].
static func etat_groupe(etat: String, du: String, today: String) -> Array:
	match etat:
		"revenu": return ["Revenu", Charte.CONDITION, "check"]
		"pressenti": return ["Pressenti", Charte.MORAL, "hourglass"]
		"tournee": return ["Tournée d’été", PastillesClub.ORANGE, "flag"]
	if not du.is_empty() and du > today:
		var jours := int(ceil(_vue()._jours(du) - _vue()._jours(today)))
		return ["Dans %d j" % jours if jours < 14 else "Dans %d sem." % int(round(jours / 7.0)), PastillesClub.ORANGE, "clock"]
	return ["En sélection", Charte.REPOS, "flag"]

## Nom du joueur : lien vers sa fiche (clic) avec le (i) de la mini-fiche (0,5 s sur le (i), rien au survol du nom).
static func nom_joueur(app: Control, pid: String, nom: String, id: String, action: Callable = Callable()) -> Control:
	var source: String = load("res://ui/selections_nation.gd")._source(app, pid)
	if source.is_empty():
		var simple := C.label(nom, 22, Charte.IVOIRE, true, 800)
		simple.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		simple.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		# Un texte tronquable n'a pas de largeur propre : il prend la place restante de la colonne.
		simple.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		return simple
	var lien := Button.new()
	lien.name = id
	lien.text = nom
	lien.flat = true
	lien.alignment = HORIZONTAL_ALIGNMENT_LEFT
	lien.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	lien.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lien.custom_minimum_size.y = maxi(24, C.px(C.reach(30)))
	lien.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	lien.add_theme_font_override("font", C.EXTRA_BOLD)
	lien.add_theme_font_size_override("font_size", maxi(13, C.px(23)))
	for e in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: lien.add_theme_color_override(e, Charte.IVOIRE)
	for st in ["normal", "hover", "pressed"]: lien.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	lien.add_theme_stylebox_override("focus", C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_PETIT, 2))
	lien.accessibility_name = "Consulter la fiche · " + nom
	lien.set_meta("entity_kind", "player")
	lien.set_meta("entity_id", pid)
	if action.is_valid(): lien.pressed.connect(action)
	else: lien.pressed.connect(func(): app.navigation_controller.open_entity({"kind": "player", "id": pid}))
	CarteSurvol.lier_info(app, lien, pid, source)
	return lien

## Barre de condition + pourcentage (vert ≥ 85, orange ≥ 60, rouge en dessous), comme l'Effectif.
static func _condition(valeur: float) -> Control:
	var r := C.h(C.px(8))
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ton := Charte.CONDITION if valeur >= 85 else (Charte.INTENSIF if valeur >= 60 else Charte.PERTE)
	var barre := Control.new()
	barre.custom_minimum_size = Vector2(C.px(70), C.px(10))
	barre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	barre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	barre.draw.connect(func():
		var h := barre.size.y
		barre.draw_rect(Rect2(0, h * .3, barre.size.x, h * .4), Charte.PANNEAU_3)
		barre.draw_rect(Rect2(0, h * .3, barre.size.x * clampf(valeur / 100.0, 0.0, 1.0), h * .4), ton))
	r.add_child(barre)
	var t := C.label("%d %%" % roundi(valeur), 19, Charte.IVOIRE, true, 700)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(t)
	return r

## Pastille de Niveau ronde de l'Effectif (lettre du staff).
static func _niveau(app: Control, p: Dictionary) -> Control:
	var note: Dictionary = Notation.resume(app.model, p, true).niveau_note
	# Taille en pixels de maquette (la pastille est posée à l'échelle de l'écran, comme dans l'Effectif).
	var taille := 34.0
	var porte := Control.new()
	porte.custom_minimum_size = Vector2(Notation.largeur_note(note, taille), taille) * C.density
	porte.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	porte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Notation.pastille_note(porte, 0, taille / 2.0, note, taille, "ConvocNiveau")
	return porte

## Ligne d'un convoqué (style Effectif) : visage, nom + (i), poste, niveau, condition, âge, contrat, retour.
static func ligne_convoque(app: Control, p: Dictionary, retour: String, revenu: bool, ratios: Array) -> Control:
	var duo: Array = _visuel()._ligne(ratios)
	var ligne: Control = duo[0]
	var cellules: Array = duo[1]
	var pid := str(p.get("id", ""))
	ligne.name = "ConvocJoueur_" + pid.replace(":", "_").validate_node_name()
	var nom := str(p.get("name", ""))
	for i in COLONNES.size():
		var c: HBoxContainer = cellules[i]
		match str(COLONNES[i][0]):
			"JOUEUR":
				var visage := G.portrait(posmod(pid.hash(), 32), C.px(40), p)
				visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
				visage.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				c.add_child(visage)
				c.add_child(nom_joueur(app, pid, nom, "ConvocJoueurNom_" + pid.replace(":", "_").validate_node_name()))
			"POSTE": c.add_child(_visuel()._txt(str(p.get("pos", "—")), 20, Charte.IVOIRE, 700))
			"NIV.":
				if str(load("res://ui/selections_nation.gd")._source(app, pid)) == "squad": c.add_child(_niveau(app, p))
				else: c.add_child(_visuel()._txt("—", 20, Charte.IVOIRE_3))
			"CONDITION":
				if p.get("condition") is float or p.get("condition") is int: c.add_child(_condition(float(p.condition)))
				else: c.add_child(_visuel()._txt("—", 20, Charte.IVOIRE_3))
			"ÂGE": c.add_child(_visuel()._txt(str(int(p.age)) if p.has("age") else "—", 20, Charte.IVOIRE_2))
			"CONTRAT": c.add_child(_visuel()._txt(G.contract_year(p.get("contractEnd")), 20, Charte.IVOIRE_2))
			"RETOUR":
				if retour.is_empty(): c.add_child(_visuel()._txt("—", 20, Charte.IVOIRE_3))
				elif revenu: _visuel()._centre(c, _visuel()._puce("De retour", Charte.CONDITION, "check", 17))
				else: _visuel()._centre(c, _visuel()._puce("Retour " + _visuel()._date(retour), Charte.INTENSIF, "clock", 17))
	return ligne

## Liste « Mes convoqués » de la vue d'ensemble : en-têtes fixes, puis groupes (bandeau + lignes) dans le seul cadre qui
## défile (SelectionsListeDefile).
static func remplir_convoques(app: Control, col: VBoxContainer, groupes: Array, today: String) -> void:
	var visuel := _visuel()
	var colonnes: Array = COLONNES.map(func(c: Array): return {"t": c[0], "k": "", "r": c[1]})
	var ratios: Array = COLONNES.map(func(c: Array): return float(c[1]))
	col.add_child(visuel._entetes(app, {"tri": "", "asc": true}, colonnes))
	var corps := C.v(0)
	corps.name = "ConvocListe"
	C.fill(corps)
	var defile: ScrollContainer = visuel._defilant(corps)
	defile.follow_focus = true
	col.add_child(defile)
	if groupes.is_empty():
		var complet: Button = visuel._pilule("Groupe au complet", Charte.CONDITION, func(): app._navigate("Composition"), "ConvocAucun", "check", 20)
		complet.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		corps.add_child(complet)
		return
	for g: Dictionary in groupes:
		var revenu := str(g.etat) == "revenu"
		var tournee := str(g.etat) == "tournee"
		var nid := str(g.nation).validate_node_name()
		var bloc := C.v(0)
		bloc.name = ("ConvocGroupeRevenu_" if revenu else ("ConvocGroupeTournee_" if tournee else "ConvocGroupe_")) + nid
		corps.add_child(bloc)
		var e := etat_groupe(str(g.etat), str(g.from), today)
		bloc.add_child(bandeau(app, str(g.nation), str(g.nom), (g.joueurs as Array).size(), str(g.from), str(g.through), e[0], e[1], e[2], ("ConvocBandeauRevenu_" if revenu else ("ConvocBandeauTournee_" if tournee else "ConvocBandeau_")) + nid))
		var retour: String = str(g.get("retour", "")) if revenu else _vue()._lendemain(str(g.through))
		for p: Dictionary in g.joueurs:
			var retour_p: String = str((g.retours as Dictionary).get(str(p.get("id", "")), retour)) if g.has("retours") else retour
			bloc.add_child(ligne_convoque(app, p, retour_p, revenu, ratios))

## Bouton de bascule « Sélections 24 » / « Mes convoqués N » (crème quand choisi, comme les onglets).
static func bouton_mode(texte: String, actif: bool, action: Callable, id: String) -> Button:
	var b := Button.new()
	b.name = id
	b.text = texte
	b.custom_minimum_size.y = maxi(25, C.px(C.reach(36)))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", C.BOLD)
	b.add_theme_font_size_override("font_size", maxi(14, C.px(21)))
	for s in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var style := C.box(Charte.CREME if actif else Charte.PANNEAU_3, Color.TRANSPARENT, Charte.RAYON_PILULE, 6)
		style.content_margin_left = C.px(18); style.content_margin_right = C.px(18)
		style.content_margin_top = C.px(4); style.content_margin_bottom = C.px(4)
		if s == "hover" and not actif: style.bg_color = Charte.PANNEAU_3.lerp(Charte.CREME, .14)
		if s == "focus": style.draw_center = false; style.border_color = Charte.IVOIRE; style.set_border_width_all(2)
		b.add_theme_stylebox_override(s, style)
	for s in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(s, Charte.ENCRE if actif else Charte.IVOIRE)
	b.accessibility_name = texte
	b.pressed.connect(action)
	return b
