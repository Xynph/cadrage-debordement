extends RefCounted
## Sélections › Compétitions, vues « Classement » et « Accueil » (27/12/2026) : même page que « Rencontres »
## (ui/selections_rencontres.gd) : bandeau de la compétition, en-têtes, lignes qui s'ouvrent sur la fiche de la sélection.
## Poules en pastilles dans le bandeau ; notre sélection : fond teinté et trait à la couleur de la nation.
## Exemple : `Classement.vue(app, parent, edition.tables, noms, etat, titre, couleur)`.
const Charte = preload("res://ui/charte.gd")
const C = preload("res://ui/immersive08/components.gd")
const G = preload("res://ui/game_skin.gd")
const Visuel = preload("res://ui/selections_visuel.gd")
const Rencontres = preload("res://ui/selections_rencontres.gd")
const Projection = preload("res://ui/immersive08/projection.gd")
const SurvolLigne = preload("res://ui/survol_ligne.gd")

## Poules nommées par le moteur en anglais ; les autres gardent leur lettre.
const POULES := {"north": "Hémisphère Nord", "south": "Hémisphère Sud", "pacific": "Pacifique"}
## [en-tête, champ du moteur, largeur, nom entier]
const COLONNES := [["J", "played", .7, "Joués"], ["V", "won", .7, "Victoires"], ["N", "drawn", .7, "Nuls"], ["D", "lost", .7, "Défaites"],
	["ESSAIS", "triesFor", .9, "Essais marqués"], ["DIFF.", "pointDifference", .9, "Différence de points"], ["PTS", "points", .9, "Points"]]

static func _iv() -> GDScript: return load("res://ui/international_view.gd")

static func nom_poule(poule: String) -> String:
	return str(POULES.get(poule.to_lower(), "Poule " + poule))

## Bandeau commun : trait de la compétition, titre, puis les pastilles.
static func bandeau(titre: String, couleur: Color, pastilles: Array = []) -> Control:
	var tete := C.h(12)
	var barre := ColorRect.new()
	barre.color = couleur
	barre.custom_minimum_size = Vector2(C.px(6), C.px(36))
	barre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tete.add_child(barre)
	tete.add_child(Rencontres._t(titre.to_upper(), 34, Charte.IVOIRE, 400, Charte.TITRE_FICHE))
	var marge := Control.new()
	marge.custom_minimum_size.x = C.px(16)
	tete.add_child(marge)
	var barre_filtres: Control = Visuel._barre_filtres([tete] + pastilles)
	barre_filtres.name = "InternationalStandingsHead"
	return barre_filtres

static func vue(app: Control, parent: Control, tables: Array, noms: Dictionary, etat: Dictionary, titre: String, couleur: Color) -> void:
	var page := C.v(12)
	page.name = "InternationalStandings"
	C.fill(page, true)
	parent.add_child(page)
	var choisie := clampi(int(etat.get("pool", 0)), 0, maxi(0, tables.size() - 1))
	var pastilles: Array = []
	if tables.size() > 1:
		for i in tables.size():
			var poule: String = str(tables[i].pool) if tables[i].get("pool") != null else ""
			var teinte: Color = Rencontres._couleur_poule(poule.to_upper())
			var b: Button = Visuel._pilule(nom_poule(poule) if not poule.is_empty() else "Classement", teinte, func():
				etat.pool = i
				_iv()._refresh_editions(app, "InternationalEditionPool_%d" % i), "InternationalEditionPool_%d" % i, "", 23)
			b.custom_minimum_size.y = maxi(25, C.px(C.reach(44)))
			if i == choisie:
				var s: StyleBoxFlat = (b.get_theme_stylebox("normal") as StyleBoxFlat).duplicate()
				s.bg_color = Charte.PANNEAU_3.lerp(teinte, .45)
				s.border_color = Charte.IVOIRE
				s.set_border_width_all(2)
				for st: String in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(st, s)
			pastilles.append(b)
	page.add_child(bandeau(titre, couleur, pastilles))
	var corps := C.v(0)
	corps.name = "InternationalStandingRows"
	var liste: Array = load("res://ui/agenda_calendrier.gd")._liste_defilante(_entetes(), corps)
	(liste[1] as ScrollContainer).follow_focus = true
	page.add_child(liste[0])
	if tables.is_empty(): corps.add_child(Rencontres._t("Aucun classement pour cette édition.", 22, Charte.IVOIRE_2, 600))
	else: lignes(app, corps, tables[choisie].get("rows", []), noms)
	Visuel.marquer(page)

static func _entetes() -> Control:
	var bande := PanelContainer.new()
	bande.name = "InternationalStandingHeaders"
	var s := Visuel._boite(Charte.BANDEAU_ENTETE, Color.TRANSPARENT, 0, 0)
	s.content_margin_left = C.px(12)
	s.content_margin_right = C.px(12)
	s.content_margin_top = C.px(8)
	s.content_margin_bottom = C.px(8)
	bande.add_theme_stylebox_override("panel", s)
	var rangee := C.h(8)
	bande.add_child(rangee)
	for col: Array in [["N°", "", .6, ""], ["SÉLECTION", "", 4.0, ""]] + COLONNES:
		var l := Rencontres._t(str(col[0]), 17, Charte.IVOIRE_3, 700)
		C.fill(l, false, float(col[2]))
		l.custom_minimum_size.x = 0
		l.clip_text = true
		if not str(col[1]).is_empty():
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.tooltip_text = str(col[3])
			l.mouse_filter = Control.MOUSE_FILTER_PASS
		rangee.add_child(l)
	return bande

static func lignes(app: Control, corps: Control, rows: Array, noms: Dictionary) -> void:
	var nation := str(app.model.get("international", {}).get("nation", ""))
	for row: Dictionary in rows: corps.add_child(_ligne(app, row, noms, nation))

static func _ligne(app: Control, row: Dictionary, noms: Dictionary, nation: String) -> Control:
	var id := str(row.get("teamId", ""))
	var nom := str(noms.get(id, id))
	var nous := not nation.is_empty() and id == nation
	var ma_couleur: Color = Rencontres.couleur_nation(_iv().team_by_id(app.model, id), Charte.MORAL) if nous else Color.TRANSPARENT
	var fond := Charte.PANNEAU_3.lerp(ma_couleur, .09) if nous else Color.TRANSPARENT
	var cible := {"kind": "nation", "id": id}
	var hauteur := maxi(25, C.px(C.reach(66)))
	var cadre: Control
	if app.navigation_controller.entity_available(cible):
		var b := Button.new()
		b.name = "InternationalStandingNation_" + id.validate_node_name()
		b.focus_mode = Control.FOCUS_ALL
		b.set_meta("entity_kind", "nation")
		b.set_meta("entity_id", id)
		b.accessibility_name = "Consulter · " + nom
		b.pressed.connect(func(): app.navigation_controller.open_entity(cible))
		SurvolLigne.appliquer(b, false, fond, Charte.IVOIRE)
		cadre = b
	else:
		cadre = Panel.new()
		cadre.add_theme_stylebox_override("panel", Visuel._boite(fond, Color.TRANSPARENT, Charte.RAYON_PETIT, 0))
	cadre.custom_minimum_size.y = hauteur
	cadre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rangee := C.h(8)
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(rangee)
	load("res://ui/agenda_calendrier.gd")._marges(rangee)
	var c: HBoxContainer = Rencontres._cellule(rangee, .6)
	if nous:
		var marque := ColorRect.new()
		marque.color = ma_couleur
		marque.custom_minimum_size = Vector2(C.px(5), C.px(30))
		marque.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		marque.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(marque)
	c.add_child(Rencontres._t(G.n(row.get("rank", 0)), 25, Charte.IVOIRE_2, 700))
	c = Rencontres._cellule(rangee, 4.0)
	c.add_child(Rencontres._drapeau(app, id if not _iv().team_by_id(app.model, id).is_empty() else "", 40))
	c.add_child(Rencontres._t(nom, 27, Charte.IVOIRE, 800))
	for col: Array in COLONNES:
		c = Rencontres._cellule(rangee, float(col[2]))
		c.alignment = BoxContainer.ALIGNMENT_CENTER
		var valeur: Variant = row.get(col[1])
		var connu := valeur is int or valeur is float
		var texte := G.n(valeur) if connu else "—"
		var teinte := Charte.IVOIRE_2
		if str(col[1]) == "pointDifference" and connu:
			if float(valeur) > 0.0: texte = "+" + texte
			teinte = Charte.GAIN if float(valeur) > 0.0 else Charte.PERTE if float(valeur) < 0.0 else Charte.IVOIRE_2
		var chiffre := Rencontres._t(texte, 25, teinte, 700)
		if str(col[1]) == "points": chiffre = Rencontres._t(texte, 30, Charte.IVOIRE, 800, Charte.TITRE_EXTRA)
		chiffre.name = "Valeur_" + str(col[1])
		c.add_child(chiffre)
	return cadre

## Accueil d'une édition : une carte par pays hôte, puis la finale et les dates.
static func accueil(app: Control, parent: Control, hote: Dictionary, titre: String, couleur: Color) -> void:
	var iv := _iv()
	var page := C.v(12)
	page.name = "InternationalHostDetails"
	C.fill(page, true)
	parent.add_child(page)
	page.add_child(bandeau(titre, couleur))
	var pays: Array = hote.get("countries") if hote.get("countries") is Array else []
	var noms := {}
	var cartes := HFlowContainer.new()
	cartes.name = "InternationalHostCountries"
	cartes.add_theme_constant_override("h_separation", C.px(16))
	cartes.add_theme_constant_override("v_separation", C.px(16))
	page.add_child(cartes)
	for p: Dictionary in pays:
		var nom: String = iv._host_text(p, "name")
		if nom.is_empty(): continue
		noms[p.get("id", nom)] = nom
		var pile := _carte(cartes, couleur)
		var tete := C.h(16)
		pile.add_child(tete)
		tete.add_child(Rencontres._drapeau(app, str(p.get("id", "")) if not iv.team_by_id(app.model, str(p.get("id", ""))).is_empty() else "", 72))
		tete.add_child(Rencontres._t(nom, 36, Charte.IVOIRE, 800))
		var capitale: String = iv._host_text(p, "capital")
		if not capitale.is_empty(): pile.add_child(Visuel._puce("Capitale · " + capitale, Charte.MORAL, "home", 21))
		if p.get("details") is Array:
			for detail: Variant in p.details:
				if detail is String and not detail.strip_edges().is_empty(): pile.add_child(C.wrap(detail, 22, Charte.IVOIRE_2, false, 500))
	var finale: String = iv._host_text(hote, "finalCountry")
	var lieu: Array[String] = []
	for morceau: String in [iv._host_text(hote, "stadium"), iv._host_text(hote, "city"), str(noms.get(finale, finale))]:
		if not morceau.is_empty(): lieu.append(morceau)
	if not lieu.is_empty():
		var pile := _carte(cartes, Charte.DORE)
		var tete := C.h(16)
		pile.add_child(tete)
		var trophee := C.icon("trophy", 40, Charte.DORE)
		trophee.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tete.add_child(trophee)
		tete.add_child(Rencontres._t("Finale", 36, Charte.IVOIRE, 800))
		pile.add_child(C.wrap(" · ".join(lieu), 24, Charte.IVOIRE, false, 600))
	var dates := HFlowContainer.new()
	dates.add_theme_constant_override("h_separation", C.px(8))
	dates.add_theme_constant_override("v_separation", C.px(8))
	page.add_child(dates)
	for champ: Array in [["opens", "Ouverture", Charte.GAIN], ["ends", "Clôture", Charte.CONFIANCE], ["announcementDate", "Annonce", Charte.IVOIRE_2]]:
		var date: String = Projection.fixture_date({"date": iv._host_text(hote, champ[0])})
		if not date.is_empty(): dates.add_child(Visuel._puce(str(champ[1]) + " · " + date, champ[2], "calendar", 23))
	Visuel.marquer(page)

static func _carte(parent: Control, couleur: Color) -> VBoxContainer:
	var carte := PanelContainer.new()
	var fond := Visuel._boite(Charte.PANNEAU_2, Color.TRANSPARENT, Charte.RAYON_CARTE, 24)
	fond.border_color = couleur
	fond.border_width_left = maxi(3, C.px(6))
	carte.add_theme_stylebox_override("panel", Charte.ombrer(fond, Charte.RAYON_CARTE))
	carte.custom_minimum_size.x = C.px(620)
	parent.add_child(carte)
	var pile := C.v(12)
	carte.add_child(pile)
	return pile
