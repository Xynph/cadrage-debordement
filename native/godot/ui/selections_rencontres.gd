extends RefCounted
## Sélections › Compétitions › vue « Rencontres » (choix de Léo du 03/12/2026, proposition P1 « compacte »).
## Liste façon Effectif, une ligne par match, colonnes alignées (date | domicile | score | extérieur | tour | stade | nous),
## groupée par journée puis par tour. Vainqueur en crème gras et score en vert, perdant estompé ; « (t.a.b.) » vert accolé
## au vainqueur d'une égalité départagée ; match à venir = heure dans une pilule cerclée ; nos matchs : fond teinté, trait
## à la couleur de la nation et V / N / D. Filtres en pastilles, seule la liste défile ; clic = petite fenêtre du match.

const Charte = preload("res://ui/charte.gd")
const C = preload("res://ui/immersive08/components.gd")
const GameSkin = preload("res://ui/game_skin.gd")
const Visuel = preload("res://ui/selections_visuel.gd")
const SelVue = preload("res://ui/selections_vue.gd")
const SurvolLigne = preload("res://ui/survol_ligne.gd")

const ClubViews = preload("res://ui/club_views.gd")

const PHASES_COURTES := {"round-of-16": "1/8", "quarter-final": "1/4", "semi-final": "1/2", "bronze-final": "3e place", "final": "Finale", "placement": "Classement", "test": "Test"}
const TOURS := {"round-of-16": "HUITIÈMES DE FINALE", "quarter-final": "QUARTS DE FINALE", "semi-final": "DEMI-FINALES",
	"bronze-final": "FINALES", "final": "FINALES", "placement": "MATCHS DE CLASSEMENT", "test": "TESTS"}
const COULEURS_POULES := [Charte.MORAL, Charte.CONFIANCE, Charte.REPOS, Charte.CONDITION, Color("d98aa6"), Charte.INTENSIF]

static var _couleurs_nations := {}

static func nom_poule(poule: String) -> String: return load("res://ui/selections_classement.gd").nom_poule(poule)
static func _agenda() -> GDScript: return load("res://ui/agenda_calendrier.gd")
static func _iv() -> GDScript: return load("res://ui/international_view.gd")

# ---------------------------------------------------------------- données

## Lignes de l'édition : format de l'agenda (petite fenêtre du match) + vainqueur, départage, groupe.
static func lignes(app: Control, edition: Dictionary, noms: Dictionary) -> Array:
	var nation := str(app.model.get("international", {}).get("nation", ""))
	var sortie: Array = []
	for f: Dictionary in edition.get("fixtures", []):
		var r: Dictionary = _agenda().ligne_rencontre(app, edition, f, noms, nation)
		var phase := str(f.get("phase", ""))
		var poule := str(f.get("pool")) if f.get("pool") is String else ""
		r.phase = nom_poule(poule) if not poule.is_empty() else "Journée %d" % int(f.get("round", 0)) if phase == "league" and f.get("round") != null else "Test" if phase == "test" else ClubViews.phase_name(phase)
		r.phase_cle = phase
		r.poule = poule
		r.a_nous = str(r.dom.id) == nation or str(r.ext.id) == nation
		var res: Variant = f.get("result")
		r.gagnant = ""
		r.tab = false
		if res is Dictionary:
			r.s_dom = int(res.get("home", 0))
			r.s_ext = int(res.get("away", 0))
			if res.get("winnerId") != null: r.gagnant = str(res.winnerId)
			elif r.s_dom != r.s_ext: r.gagnant = str(r.dom.id) if r.s_dom > r.s_ext else str(r.ext.id)
			r.tab = r.s_dom == r.s_ext and not str(r.gagnant).is_empty()
		var tour := int(f.get("round", 0)) if f.get("round") != null else 0
		if phase in ["pool", "league"]:
			r.groupe = "J%d" % tour
			r.groupe_titre = "JOURNÉE %d" % tour if tour > 0 else ClubViews.phase_name(phase).to_upper()
		else:
			var titre_tour := "MATCHS" if phase.is_empty() else str(TOURS.get(phase, ClubViews.phase_name(phase).to_upper()))
			r.groupe = "T" + titre_tour
			r.groupe_titre = titre_tour
		sortie.append(r)
	sortie.sort_custom(func(x: Dictionary, y: Dictionary):
		var kx := str(x.iso) + str(x.heure)
		var ky := str(y.iso) + str(y.heure)
		return kx < ky if kx != ky else str(x.id) < str(y.id))
	var today: String = _iv()._today(app.model)
	for r: Dictionary in sortie:
		if not bool(r.joue) and str(r.iso) >= today:
			r.prochain = true
			break
	return sortie

static func _filtrees(lignes_: Array, filtre: String) -> Array:
	return lignes_.filter(func(r: Dictionary) -> bool:
		match filtre:
			"nous": return bool(r.a_nous)
			"poules": return str(r.phase_cle) in ["pool", "league"]
			"finales": return not str(r.phase_cle) in ["pool", "league"]
			"avenir": return not bool(r.joue)
		return true)

## Couleur d'une nation : teinte dominante saturée de son drapeau (Angleterre : le rouge de la croix), lisible sur fond sombre.
static func couleur_nation(team: Dictionary, defaut: Color) -> Color:
	var code := str(team.get("flagCode", "")).to_lower()
	if _couleurs_nations.has(code): return _couleurs_nations[code]
	var couleur := defaut
	var chemin := "res://art/flags/%s.svg" % code
	if not code.is_empty() and ResourceLoader.exists(chemin):
		var image: Image = (load(chemin) as Texture2D).get_image()
		if image != null:
			if image.is_compressed(): image.decompress()
			var seaux := {}
			for i in 48:
				for j in 32:
					var p := image.get_pixel(int((i + .5) * image.get_width() / 48.0), int((j + .5) * image.get_height() / 32.0))
					if p.a < .5 or p.s < .4 or p.v < .25: continue
					var k := int(p.h * 12.0) % 12
					if not seaux.has(k): seaux[k] = [0, Color(0, 0, 0, 0)]
					seaux[k][0] += 1
					seaux[k][1] += p
			var meilleur := -1
			for k: int in seaux:
				if meilleur < 0 or seaux[k][0] > seaux[meilleur][0]: meilleur = k
			if meilleur >= 0:
				var somme: Color = seaux[meilleur][1]
				couleur = Color(somme.r / seaux[meilleur][0], somme.g / seaux[meilleur][0], somme.b / seaux[meilleur][0])
	couleur = SurvolLigne.accent_lisible(couleur)
	_couleurs_nations[code] = couleur
	return couleur

static func _couleur_poule(poule: String) -> Color:
	if poule.is_empty(): return Charte.IVOIRE
	return COULEURS_POULES[posmod(poule.unicode_at(0) - 65, COULEURS_POULES.size())]

static func _couleur_tour(r: Dictionary) -> Color:
	return _couleur_poule(str(r.poule)) if not str(r.poule).is_empty() else Charte.IVOIRE

static func _plage(a: String, b: String) -> String:
	var ja: String = _agenda()._jour(a)
	if a.left(10) == b.left(10): return ja
	var pa := a.left(10).split("-")
	var pb := b.left(10).split("-")
	if pa.size() == 3 and pb.size() == 3 and pa[1] == pb[1]:
		return "%s – %s" % [("1er" if int(pa[2]) == 1 else str(int(pa[2]))), _agenda()._jour(b).get_slice(" ", 1) + " " + _agenda()._jour(b).get_slice(" ", 2)]
	return "%s – %s" % [ja, _agenda()._jour(b)]

# ---------------------------------------------------------------- petites pièces

static func _t(texte: String, taille: int, couleur: Color, poids: int = 700, police: Font = null) -> Label:
	var l := C.label(texte, taille, couleur, true, poids)
	if police != null: l.add_theme_font_override("font", police)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l

static func _ressort() -> Control:
	var r := Control.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return r

static func _drapeau(app: Control, id: String, largeur: int) -> Control:
	var d: Control
	if id.is_empty():
		d = C.icon("flag", largeur, Charte.IVOIRE_3)
		d.custom_minimum_size = Vector2(C.px(largeur), C.px(largeur * .7))
	else:
		d = Visuel._drapeau(app, id, largeur)
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return d

## Nom d'une équipe : vainqueur crème gras, perdant estompé, match à venir ou nul en gris-vert.
static func _couleur_nom(r: Dictionary, id: String) -> Array:
	if not bool(r.joue) or str(r.gagnant).is_empty(): return [Charte.IVOIRE_2, 700]
	return [Charte.IVOIRE, 800] if str(r.gagnant) == id else [Charte.IVOIRE_3, 600]

## Côté d'une rencontre : [nom (t.a.b.) drapeau] à domicile, [drapeau nom (t.a.b.)] à l'extérieur.
static func _cote(app: Control, r: Dictionary, cote: Dictionary, droite: bool, t_nom: int, l_drapeau: int) -> Array:
	var style := _couleur_nom(r, str(cote.id))
	var nom := _t(str(cote.nom), t_nom, style[0], style[1])
	nom.name = "Nom"
	var pieces: Array = [nom]
	if bool(r.tab) and str(r.gagnant) == str(cote.id):
		var tab := _t("(t.a.b.)", maxi(14, int(t_nom * .8)), Charte.GAIN, 700)
		tab.name = "InternationalFixtureTab"
		tab.tooltip_text = "Tirs au but"
		pieces.append(tab)
	var drapeau := _drapeau(app, str(cote.id), l_drapeau)
	if droite: return [_ressort()] + pieces + [drapeau]
	return [drapeau] + pieces + [_ressort()]

## Score : chiffre du vainqueur en vert, du perdant estompé ; match à venir : l'heure dans une pilule cerclée.
static func _score(r: Dictionary, taille: int, largeur: int) -> Control:
	var cadre := PanelContainer.new()
	cadre.name = "Score"
	cadre.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cadre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cadre.custom_minimum_size.x = C.px(largeur)
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rang := C.h(maxi(4, int(taille * .22)))
	rang.alignment = BoxContainer.ALIGNMENT_CENTER
	rang.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(rang)
	if bool(r.joue):
		var s := Visuel._boite(Charte.PANNEAU_3, Color.TRANSPARENT, Charte.RAYON_PETIT, 0)
		s.content_margin_left = C.px(12); s.content_margin_right = C.px(12)
		s.content_margin_top = C.px(2); s.content_margin_bottom = C.px(2)
		cadre.add_theme_stylebox_override("panel", s)
		var nul := str(r.gagnant).is_empty()
		for i in 3:
			var texte := GameSkin.n(r.s_dom) if i == 0 else "–" if i == 1 else GameSkin.n(r.s_ext)
			var id := str(r.dom.id) if i == 0 else str(r.ext.id)
			var couleur := Charte.IVOIRE_3 if i == 1 else Charte.IVOIRE if nul else Charte.GAIN if str(r.gagnant) == id else Charte.IVOIRE_2
			var l := _t(texte, taille if i != 1 else int(taille * .7), couleur, 800, Charte.TITRE_EXTRA)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			rang.add_child(l)
		cadre.tooltip_text = "%s %s – %s %s" % [r.dom.nom, GameSkin.n(r.s_dom), GameSkin.n(r.s_ext), r.ext.nom]
	else:
		var s := Visuel._boite(Color.TRANSPARENT, Charte.IVOIRE_3, Charte.RAYON_PILULE, 0)
		s.content_margin_left = C.px(12); s.content_margin_right = C.px(12)
		s.content_margin_top = C.px(1); s.content_margin_bottom = C.px(1)
		cadre.add_theme_stylebox_override("panel", s)
		var l := _t(str(r.heure) if not str(r.heure).is_empty() else "—", int(taille * .72), Charte.IVOIRE_2, 700, Charte.TITRE_GRAS)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rang.add_child(l)
	return cadre

## Notre résultat : pastille V / N / D colorée, ou « À jouer ».
static func _notre_resultat(r: Dictionary, taille: int) -> Control:
	if not bool(r.joue): return Visuel._puce("À jouer", Charte.IVOIRE, "hourglass", taille)
	var code := str(r.code)
	var mots := {"V": "Victoire", "D": "Défaite", "N": "Nul"}
	var p: Control = Visuel._puce(code, _agenda()._couleur_code(code), "", taille)
	p.tooltip_text = str(mots.get(code, ""))
	return p

static func _ligne_bouton(app: Control, r: Dictionary, hauteur: int, fond: Color) -> Button:
	var b := Button.new()
	b.name = "InternationalFixture_" + str(r.id).validate_node_name()
	b.custom_minimum_size.y = maxi(25, C.px(C.reach(hauteur)))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.accessibility_name = "%s · %s – %s · %s" % [_agenda()._jour_long(str(r.iso)), r.dom.nom, r.ext.nom, r.phase]
	b.set_meta("fixture_id", str(r.id))
	b.set_meta("joue", bool(r.joue))
	b.set_meta("nous", bool(r.a_nous))
	b.pressed.connect(_agenda()._detail.bind(app, r))
	# Survol : liseré crème (le liseré de couleur reste celui de nos matchs).
	SurvolLigne.appliquer(b, false, fond, Charte.IVOIRE)
	return b

static func _rangee(b: Button) -> HBoxContainer:
	var rangee := C.h(8)
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(rangee)
	_agenda()._marges(rangee)
	return rangee

static func _cellule(rangee: Control, ratio: float) -> HBoxContainer:
	var c: HBoxContainer = SelVue._cellule(ratio)
	rangee.add_child(c.get_meta("enveloppe"))
	return c

static func _bandeau(titre: String, n: int, detail: String, couleur: Color, id: String) -> PanelContainer:
	var carte := PanelContainer.new()
	carte.name = id
	var s := Visuel._boite(Charte.PANNEAU, Color.TRANSPARENT, 0, 0)
	s.content_margin_left = C.px(12); s.content_margin_right = C.px(16)
	s.content_margin_top = C.px(8); s.content_margin_bottom = C.px(6)
	carte.add_theme_stylebox_override("panel", s)
	var r := C.h(12)
	carte.add_child(r)
	var barre := ColorRect.new()
	barre.color = couleur
	barre.custom_minimum_size = Vector2(C.px(5), C.px(24))
	barre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(barre)
	r.add_child(_t(titre, 25, Charte.IVOIRE, 800))
	r.add_child(_t(str(n), 25, couleur, 800))
	r.add_child(_ressort())
	if not detail.is_empty(): r.add_child(_t(detail, 20, Charte.IVOIRE_3, 700))
	return carte

# ---------------------------------------------------------------- page commune

static func vue(app: Control, parent: Control, edition: Dictionary, noms: Dictionary, titre: String) -> void:
	var toutes := lignes(app, edition, noms)
	var etat := Visuel._etat(app, "rencontres")
	var visibles := _filtrees(toutes, str(etat.filtre))
	var couleur_comp: Color = _iv().couleur_competition(str(edition.get("id", "")) + " " + str(edition.get("name", "")))
	var nation := str(app.model.get("international", {}).get("nation", ""))
	var team: Dictionary = _iv().team_by_id(app.model, nation)
	var ma_couleur := couleur_nation(team, Charte.MORAL)
	var page := C.v(10)
	page.name = "InternationalFixtures"
	C.fill(page, true)
	parent.add_child(page)
	# Barre : compétition à gauche, filtres en pastilles.
	var pastilles: Array = []
	var tete := C.h(10)
	var barre := ColorRect.new()
	barre.color = couleur_comp
	barre.custom_minimum_size = Vector2(C.px(6), C.px(36))
	barre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tete.add_child(barre)
	var nom_comp := _t(titre.to_upper(), 34, Charte.IVOIRE, 400, Charte.TITRE_FICHE)
	tete.add_child(nom_comp)
	var marge := Control.new()
	marge.custom_minimum_size.x = C.px(18)
	tete.add_child(marge)
	pastilles.append(tete)
	var compte := func(f: String) -> int: return _filtrees(toutes, f).size()
	pastilles.append(Visuel._filtre_pastille(app, etat, "rencontres", "tous", "Toutes", toutes.size(), Charte.MORAL, "calendar"))
	if compte.call("nous") > 0:
		var nous: Button = Visuel._filtre_pastille(app, etat, "rencontres", "nous", str(noms.get(nation, nation)), compte.call("nous"), ma_couleur, "")
		var code := str(team.get("flagCode", "")).to_lower()
		if ResourceLoader.exists("res://art/flags/%s.svg" % code):
			nous.icon = load("res://art/flags/%s.svg" % code)
			nous.add_theme_constant_override("icon_max_width", C.px(30))
			nous.add_theme_constant_override("h_separation", C.px(8))
		pastilles.append(nous)
	if compte.call("poules") > 0 and compte.call("finales") > 0:
		pastilles.append(Visuel._filtre_pastille(app, etat, "rencontres", "poules", "Poules", compte.call("poules"), Charte.REPOS, "people"))
		pastilles.append(Visuel._filtre_pastille(app, etat, "rencontres", "finales", "Phases finales", compte.call("finales"), Charte.CONFIANCE, "trophy"))
	pastilles.append(Visuel._filtre_pastille(app, etat, "rencontres", "avenir", "À jouer", compte.call("avenir"), Charte.INTENSIF, "hourglass"))
	for p: Control in pastilles:
		if p is Button:
			p.add_theme_font_size_override("font_size", maxi(13, C.px(23)))
			p.add_theme_constant_override("icon_max_width", C.px(30 if p.name == "Filtre_rencontres_nous" else 22))
			p.custom_minimum_size.y = maxi(25, C.px(C.reach(44)))
	var filtres: Control = Visuel._barre_filtres(pastilles)
	filtres.name = "InternationalFixtureFilters"
	page.add_child(filtres)
	var corps := C.v(0)
	corps.name = "InternationalFixtureRows"
	var liste: Array = _agenda()._liste_defilante(_entetes(), corps)
	var defile: ScrollContainer = liste[1]
	defile.name = "InternationalFixtureScroll"
	defile.follow_focus = true
	page.add_child(liste[0])
	if visibles.is_empty():
		corps.add_child(_agenda()._vide())
		Visuel.marquer(page)
		return
	var cible: Control = _groupes(app, corps, visibles, ma_couleur)
	# Styles posés ici : le style hérité de la page ne repasse pas dessus.
	Visuel.marquer(page)
	_montrer(app, defile, corps, cible)

## Ouverture sur le groupe du prochain match ; quand la fin de liste est courte, le défilement s'arrête sur le haut d'une
## ligne ou d'un bandeau (jamais une ligne coupée en haut de la liste).
static func _montrer(app: Control, defile: ScrollContainer, corps: Control, cible: Control) -> void:
	if cible == null: return
	for i in 3: await app.get_tree().process_frame
	if not (is_instance_valid(defile) and is_instance_valid(cible) and defile.is_inside_tree()): return
	defile.scroll_vertical = haut_entier(corps, cible.position.y, corps.size.y - defile.size.y)

## Défilement le plus proche de `voulu` (sans dépasser le maximum) qui tombe sur le haut d'un enfant de `corps`.
static func haut_entier(corps: Control, voulu: float, maximum: float) -> int:
	var limite := minf(voulu, maxf(0.0, maximum))
	var haut := 0.0
	for enfant: Node in corps.get_children():
		if enfant is Control and (enfant as Control).visible and (enfant as Control).position.y <= limite + .5: haut = (enfant as Control).position.y
	return int(ceilf(haut - .5))

## Repère du défilement : le groupe du prochain match (sinon le dernier) ; la liste s'arrête en bas si la fin est courte.
static func _cible(lignes_: Array, bandeaux: Dictionary, cle: String) -> Control:
	for r: Dictionary in lignes_:
		if not bool(r.joue): return bandeaux.get(str(r[cle]))
	return bandeaux.get(str(lignes_.back()[cle])) if not lignes_.is_empty() else null

# ---------------------------------------------------------------- lignes

const COLONNES := [["DATE", 1.45, HORIZONTAL_ALIGNMENT_LEFT], ["DOMICILE", 3.0, HORIZONTAL_ALIGNMENT_RIGHT], ["SCORE", 1.35, HORIZONTAL_ALIGNMENT_CENTER],
	["EXTÉRIEUR", 3.0, HORIZONTAL_ALIGNMENT_LEFT], ["TOUR", 1.15, HORIZONTAL_ALIGNMENT_LEFT], ["STADE", 2.3, HORIZONTAL_ALIGNMENT_LEFT], ["NOUS", 0.85, HORIZONTAL_ALIGNMENT_LEFT]]

static func _entetes() -> Control:
	var bande := PanelContainer.new()
	bande.name = "InternationalFixtureHeaders"
	var s := Visuel._boite(Charte.BANDEAU_ENTETE, Color.TRANSPARENT, 0, 0)
	s.content_margin_top = C.px(8); s.content_margin_bottom = C.px(8)
	bande.add_theme_stylebox_override("panel", s)
	var rangee := C.h(8)
	var marges := MarginContainer.new()
	marges.add_theme_constant_override("margin_left", C.px(12))
	marges.add_theme_constant_override("margin_right", C.px(12))
	marges.add_child(rangee)
	bande.add_child(marges)
	for col: Array in COLONNES:
		var cadre := HBoxContainer.new()
		cadre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cadre.size_flags_stretch_ratio = float(col[1])
		cadre.custom_minimum_size.x = 0
		cadre.clip_contents = true
		rangee.add_child(cadre)
		var l := _t(str(col[0]), 17, Charte.IVOIRE_3, 700)
		l.horizontal_alignment = col[2]
		C.fill(l)
		cadre.add_child(l)
	return bande

static func _groupes(app: Control, corps: VBoxContainer, visibles: Array, ma_couleur: Color) -> Control:
	var groupes := {}
	var ordre: Array = []
	for r: Dictionary in visibles:
		if not groupes.has(r.groupe):
			groupes[r.groupe] = []
			ordre.append(r.groupe)
		groupes[r.groupe].append(r)
	var bandeaux := {}
	for cle: String in ordre:
		var g: Array = groupes[cle]
		var bandeau := _bandeau(str(g[0].groupe_titre), g.size(), _plage(str(g[0].iso), str(g.back().iso)),
			Charte.IVOIRE_2 if cle.begins_with("J") else g[0].couleur, "InternationalFixtureGroup_" + cle.validate_node_name())
		bandeaux[cle] = bandeau
		corps.add_child(bandeau)
		var rang := 0
		for r: Dictionary in g:
			corps.add_child(_ligne(app, r, rang, ma_couleur))
			rang += 1
	return _cible(visibles, bandeaux, "groupe")

static func _ligne(app: Control, r: Dictionary, _rang: int, ma_couleur: Color) -> Button:
	var fond := Charte.PANNEAU_3.lerp(ma_couleur, .09) if bool(r.a_nous) else Color.TRANSPARENT
	var b := _ligne_bouton(app, r, 58, fond)
	var rangee := _rangee(b)
	# Date
	var c := _cellule(rangee, COLONNES[0][1])
	if bool(r.a_nous):
		var marque := ColorRect.new()
		marque.color = ma_couleur
		marque.custom_minimum_size = Vector2(C.px(5), C.px(30))
		marque.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		marque.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(marque)
	c.add_child(_t(_agenda()._jour(str(r.iso)), 21, Charte.IVOIRE if not bool(r.joue) else Charte.IVOIRE_2, 700))
	# Domicile | score | extérieur
	c = _cellule(rangee, COLONNES[1][1])
	for n: Control in _cote(app, r, r.dom, true, 25, 40): c.add_child(n)
	c = _cellule(rangee, COLONNES[2][1])
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_child(_score(r, 32, 118))
	c = _cellule(rangee, COLONNES[3][1])
	for n: Control in _cote(app, r, r.ext, false, 25, 40): c.add_child(n)
	# Tour : poule colorée ou tour court
	c = _cellule(rangee, COLONNES[4][1])
	var tour := nom_poule(str(r.poule)) if not str(r.poule).is_empty() else ("J%d" % int(r.brut.get("round", 0))) if str(r.phase_cle) == "league" else str(PHASES_COURTES.get(str(r.phase_cle), r.phase))
	var puce: Control = Visuel._puce(tour, _couleur_tour(r), "", 19)
	puce.tooltip_text = str(r.phase)
	c.add_child(puce)
	# Stade
	c = _cellule(rangee, COLONNES[5][1])
	if not str(r.lieu).is_empty():
		var stade := _t(str(r.lieu), 19, Charte.IVOIRE_3, 600)
		stade.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		C.fill(stade)
		c.add_child(stade)
	# Nous
	c = _cellule(rangee, COLONNES[6][1])
	if bool(r.a_nous): c.add_child(_notre_resultat(r, 21))
	return b
