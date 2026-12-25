extends RefCounted
## Onglet « Ton club · Identité » (maquette validée captures/personnalisation-20261207/creer-club.png, creer-club-1280.png,
## creer-club.html). À gauche le formulaire (nom, court, ville, fondé en, surnom, stade, deux couleurs) et « Prend la place
## de » (pays, division, liste des clubs, seule zone qui défile) ; à droite l'aperçu (blason, maillots, en match, stade, ce
## qui est repris) ; « Fonder <nom> » forme le champ `clubCree` (management_ui.club_cree.fonde) et mène à l'étape Carrière.
## Colonnes : seules les données du catalogue de création (Conseil, Trésorerie, Stade, Niveau) ; les places ne
## s'affichent que si le catalogue donne `stadiumCapacity`. Le rival vient de l'aperçu moteur (`club_preview`).
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/carnet_skin.gd")
const Identite = preload("res://ui/immersive08/creation_identite.gd")
const Canvas = preload("res://ui/immersive08/creation_canvas.gd")
const Lignes = preload("res://ui/creation_lignes.gd")
const Entry = preload("res://ui/entry_screens.gd")
const Kit = preload("res://ui/creation_options/kit.gd")
const President = preload("res://ui/creation_options/president_word.gd")
const Drapeaux = preload("res://ui/player_identity.gd")
const Blason = preload("res://ui/blason.gd")
const Editeur = preload("res://ui/immersive08/creation_blason.gd")
const Cadre = preload("res://ui/immersive08/creation_club.gd")

const PAYS := ["FR", "GB", "JP", "international"]
## Divisions dans l'ordre de la création, au nom court de la liste.
const DIVISIONS := [["elite", "Élite"], ["accession", "Accession"], ["nationale", "Fédérale"], ["prem", "Élite"], ["champ", "Accession"],
	["jlo-d1", "D1"], ["jlo-d2", "D2"], ["urc", "Intercontinentale"], ["srp", "Pacifique"]]
const FOND_LIGNE := Color("122021")
const FOND_CHOISIE := Color("262414")
const FOND_CELLULE := Color("0e1718")
const FOND_CARTE := Color("16201f")
const FOND_SCORE := Color("0b1314")
const DORE_VIF := Color("f5c043")
const BLEU := Color("5fb3ff")

static var U := 16.0

# ================================================================ données

static func _division(id: String) -> String:
	for d: Array in DIVISIONS:
		if d[0] == id: return d[1]
	return id

static func _rang_division(id: String) -> int:
	for i in DIVISIONS.size():
		if DIVISIONS[i][0] == id: return i
	return DIVISIONS.size()

static func _pays(club: Dictionary) -> String:
	return Entry._creation_country(club)

## Clubs de la liste : pays et division choisis, par division puis niveau de l'effectif.
static func liste(app: Control) -> Array:
	var e := Cadre.etat(app)
	var out: Array = Cadre.clubs(app).filter(func(c: Dictionary): return _pays(c) == e.pays and (str(e.division).is_empty() or str(c.get("division", "")) == e.division))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var da := _rang_division(str(a.get("division", "")))
		var db := _rang_division(str(b.get("division", "")))
		if da != db: return da < db
		if Canvas._niveau(a) != Canvas._niveau(b): return Canvas._niveau(a) > Canvas._niveau(b)
		return G.club_name(a) < G.club_name(b))
	return out

static func _places(club: Dictionary) -> String:
	var n := int(club.get("stadiumCapacity", 0))
	return G.euros(n).trim_suffix(" €") if n > 0 else ""

static func _tresorerie(club: Dictionary) -> String:
	return President.millions(float(club.cashMillions)) if club.has("cashMillions") else "—"

static func _conseil(club: Dictionary) -> String:
	var goal := str(club.get("goal", "")).strip_edges()
	return Lignes._conseil_court(goal) if not goal.is_empty() else "—"

static func _ecusson(app: Control, club: Dictionary, cote: int) -> Control:
	var c: Control = Entry._creation_crest(club, cote, app.pack_manager.selected_id("creation") == "base")
	c.custom_minimum_size = Vector2(cote, cote)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

# ================================================================ choix

static func choisir_club(app: Control, scene: Control, id: int) -> void:
	Cadre.changer(app, "clubId", id)
	_reporter(app)
	Cadre.rafraichir(app, scene)

## La place prise ici est aussi le club choisi de l'étape Club, quelle que soit la sortie de l'écran.
static func _reporter(app: Control) -> void:
	var club := Cadre.remplace(app)
	if club.is_empty(): return
	app.club_division = str(club.get("division", app.club_division))
	app.management_ui[Entry.CREATION_SELECTION] = int(club.id)
	app.selected_club = int(club.id)

static func filtrer(app: Control, scene: Control, cle: String, valeur: String) -> void:
	var e := Cadre.etat(app)
	e[cle] = valeur
	if cle == "pays": e.division = ""
	e.defilement = 0
	Cadre.rafraichir(app, scene)

## « Au hasard » : deux couleurs lisibles et un club de la liste affichée.
## Aperçu du moteur (`club_preview`) reçu pendant « Ton club » : seule la colonne de droite est refaite. Faux ailleurs.
static func recevoir_apercu(app: Control) -> bool:
	if app.route != "Création" or not is_instance_valid(app.root_content): return false
	var scene := app.root_content.find_child("CarnetCreation", true, false) as Control
	# La méta « creation_club_step » est posée par toute la création : seule l'étape « Ton club » se refait par colonne.
	if scene == null or str((scene.get_meta("creation_ctx", {}) as Dictionary).get("etape", "")) != Cadre.ETAPE: return false
	# Gardé tout de suite, quel que soit l'onglet : la réponse suivante le retire du modèle.
	var recu: Variant = app.model.get("meta", {}).get("clubPreview")
	if recu is Dictionary: Kit.preview(app, int(recu.get("club", -1)))
	var droite := scene.find_child("ClubCreeApercu", true, false) as VBoxContainer
	if droite != null: _apercu(app, scene, droite)
	# Un autre club choisi entre-temps : son aperçu est demandé à son tour.
	var id := int(Cadre.etat(app).clubId)
	if id >= 0: Kit.request_preview(app, id)
	return true

static func au_hasard(app: Control, scene: Control) -> void:
	var teintes: Array = Blason.PALETTE.map(func(x: Array) -> String: return str(x[1]))
	var c1: String = teintes.pick_random()
	var c2: String = teintes.pick_random()
	while Blason.contraste(c1, c2) < 1.8: c2 = teintes.pick_random()
	Cadre.changer(app, "color", c1)
	Cadre.changer(app, "color2", c2)
	var choix := liste(app)
	if not choix.is_empty():
		Cadre.changer(app, "clubId", int(choix.pick_random().id))
		Cadre.etat(app).montrer = true
		_reporter(app)
	Cadre.rafraichir(app, scene)

static func fonder(app: Control, scene: Control) -> void:
	var champ := Cadre.payload(app)
	if champ.is_empty(): return
	Cadre.etat(app).fonde = champ
	# Suite de la création : étape Carrière sur la place prise (porte « Créer mon club » ouverte : `_create` envoie
	# `clubCree`). Le rôle « Sélection seule », refusé avec un club créé, revient à « Club ».
	app.management_ui["creation_porte"] = "creer"
	_reporter(app)
	if str(app.management_ui.get("creation_role", "club")) == "nation": app.management_ui.creation_role = "club"
	app.management_ui[Entry.CREATION_STEP] = "carriere"
	app._render()

static func retour(app: Control) -> void:
	app.management_ui[Entry.CREATION_STEP] = "club"
	app._render()

# ================================================================ écran

static func remplir(app: Control, scene: Control) -> void:
	U = Cadre.U
	C.configure(app.get_window().size.y, app.get_window().size.x)
	var e := Cadre.etat(app)
	# Le club déjà choisi à l'étape Club est proposé à la place.
	if not e.has("propose"):
		e.propose = true
		if int(e.clubId) < 0: e.clubId = int(app.management_ui.get(Entry.CREATION_SELECTION, -1))
	if str(e.pays).is_empty():
		var choisi := Cadre.remplace(app)
		e.pays = _pays(choisi) if not choisi.is_empty() else "FR"
	if int(e.clubId) >= 0: Kit.request_preview(app, int(e.clubId))
	var gauche := VBoxContainer.new()
	gauche.name = "ClubCreeGauche"
	gauche.add_theme_constant_override("separation", Identite._ri(1.0))
	Identite._poser(scene, gauche, 2.5, 7, 60.3, 51.4)
	_formulaire(app, scene, gauche)
	_clubs(app, scene, gauche)
	var droite := VBoxContainer.new()
	droite.name = "ClubCreeApercu"
	droite.add_theme_constant_override("separation", Identite._ri(1))
	Identite._poser(scene, droite, 64, 7, 53.5, 51.4)
	_apercu(app, scene, droite)
	_gabi(scene)
	var pied := HBoxContainer.new()
	pied.name = "ClubCreePied"
	pied.alignment = BoxContainer.ALIGNMENT_END
	pied.add_theme_constant_override("separation", Identite._ri(1.0))
	var arriere := Identite._retour("←  Club", func(): retour(app), "ClubCreeRetour")
	arriere.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pied.add_child(arriere)
	pied.add_child(Identite._bouton_or("Fonder", func(): fonder(app, scene), "ClubCreeFonder", true))
	Identite._poser(scene, pied, 50, 59.1, 67.5, 3.6, "droite")
	_pied_etat(app, scene)

static func _pied_etat(app: Control, scene: Control) -> void:
	var go := scene.find_child("ClubCreeFonder", true, false) as Button
	if go == null: return
	var e := Cadre.etat(app)
	var nom := str(e.nom).strip_edges()
	var fait: bool = e.get("fonde") is Dictionary
	go.text = ("%s fondé  ✓" % nom if fait else "Fonder %s  →" % (nom if not nom.is_empty() else "ton club")).to_upper()
	go.disabled = fait or not Cadre.complet(app)
	(go.get_parent() as Container).queue_sort()
	scene.queue_sort()

static func _gabi(scene: Control) -> void:
	var rang := HBoxContainer.new()
	rang.name = "ClubCreeGabi"
	rang.add_theme_constant_override("separation", 0)
	var medaillon: Control = Canvas.Medaillon.new()
	medaillon.custom_minimum_size = Vector2.ONE * Identite._r(3.8)
	medaillon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	medaillon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rang.add_child(medaillon)
	var visage := Canvas.PORTRAIT.new() as TextureRect
	medaillon.disc.add_child(visage)
	visage.set_context("territoire")
	var bulle := Lignes.bulle("Un nouveau club est né.", "ClubCreeGabiTexte", 18)
	bulle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var texte := bulle.find_child("ClubCreeGabiTexte", true, false) as Label
	texte.autowrap_mode = TextServer.AUTOWRAP_OFF
	texte.add_theme_font_size_override("font_size", Identite._fs(1.05))
	rang.add_child(bulle)
	Identite._poser(scene, rang, 2.5, 58.9, 40, 4.0, "gauche")

# ---------------------------------------------------------------- formulaire

static func _bande(parent: Node, fond: Color, hauteur: float) -> HBoxContainer:
	var bande := PanelContainer.new()
	var s := Identite._boite(fond, 0, Color.TRANSPARENT, 1, 1.2, 0)
	bande.add_theme_stylebox_override("panel", s)
	bande.custom_minimum_size.y = Identite._r(hauteur)
	parent.add_child(bande)
	var rang := HBoxContainer.new()
	rang.add_theme_constant_override("separation", Identite._ri(.5))
	bande.add_child(rang)
	return rang

static func _etiquette(rang: HBoxContainer, texte: String, largeur: float) -> void:
	var l := Identite._sur(texte)
	l.custom_minimum_size.x = Identite._r(largeur)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rang.add_child(l)

static func _formulaire(app: Control, scene: Control, parent: VBoxContainer) -> void:
	var cadre := Identite._panneau("ClubCreeForm", .93, 0, .35)
	parent.add_child(cadre)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	cadre.add_child(col)
	var nom := _bande(col, FOND_LIGNE, 3.3)
	_etiquette(nom, "Nom du club", 8.6)
	_champ(app, scene, nom, "nom", "Nom du club", 32, 0)
	_etiquette(nom, "Court", 6.4)
	_champ(app, scene, nom, "sigle", "Court", 4, 7.5)
	var ville := _bande(col, Color.TRANSPARENT, 3.3)
	_etiquette(ville, "Ville", 8.6)
	_champ(app, scene, ville, "ville", "Ville", 32, 0)
	_etiquette(ville, "Fondé en", 6.4)
	_champ(app, scene, ville, "annee", "Fondé en", 4, 7.5)
	var surnom := _bande(col, FOND_LIGNE, 3.3)
	_etiquette(surnom, "Surnom", 8.6)
	_champ(app, scene, surnom, "surnom", "Surnom", 32, 0)
	_etiquette(surnom, "Stade", 4.4)
	_champ(app, scene, surnom, "stade", "Stade", 40, 0)
	var couleurs := _bande(col, Color.TRANSPARENT, 5.0)
	_etiquette(couleurs, "Couleurs", 8.0)
	var lignes := VBoxContainer.new()
	lignes.add_theme_constant_override("separation", Identite._ri(.375))
	lignes.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	couleurs.add_child(lignes)
	var e := Cadre.etat(app)
	for k: Array in [["color", "Première"], ["color2", "Seconde"]]:
		var cle: String = k[0]
		var rang := HBoxContainer.new()
		rang.add_theme_constant_override("separation", Identite._ri(.25))
		lignes.add_child(rang)
		var pastille := Panel.new()
		pastille.custom_minimum_size = Vector2.ONE * Identite._r(1.1)
		pastille.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pastille.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pastille.add_theme_stylebox_override("panel", Identite._boite(Color(str(e[cle])), 99, Charte.GRIS_VERT, 1))
		rang.add_child(pastille)
		var libelle := Identite._t(str(k[1]).to_upper(), .85, Charte.IVOIRE_2, Charte.TITRE_EXTRA, .04)
		libelle.custom_minimum_size.x = Identite._r(6.2)
		rang.add_child(libelle)
		for t: Array in Blason.PALETTE:
			var hexa: String = t[1]
			rang.add_child(Editeur._teinte(hexa, str(t[0]), str(e[cle]) == hexa, func():
				Cadre.changer(app, cle, hexa)
				Cadre.rafraichir(app, scene), "ClubCreeId_%s_%s" % [cle, hexa.trim_prefix("#")]))

## Liseré du champ ; les champs courts (nom court, année) réduisent leurs marges : quatre signes larges y tiennent.
static func _liser(champ: LineEdit, valide: bool) -> void:
	Identite._style_champ(champ, valide)
	if not champ.has_meta("court"): return
	for etat_champ in ["normal", "focus"]:
		var boite := champ.get_theme_stylebox(etat_champ) as StyleBoxFlat
		boite.content_margin_left = Identite._r(.5)
		boite.content_margin_right = Identite._r(.5)

## Champ de l'identité : l'aperçu suit la frappe, le formulaire ne bouge pas ; liseré rouge si le moteur le refuserait.
static func _champ(app: Control, scene: Control, rang: HBoxContainer, cle: String, libelle: String, longueur: int, largeur: float) -> void:
	var e := Cadre.etat(app)
	var champ := LineEdit.new()
	champ.name = "ClubCreeId_" + cle
	champ.text = str(e[cle])
	champ.max_length = longueur
	var taille := Identite._fs(1.15)
	champ.add_theme_font_override("font", Identite._police(Charte.TEXTE, 0, taille, 600))
	champ.add_theme_font_size_override("font_size", taille)
	champ.add_theme_constant_override("minimum_character_width", 0)
	champ.custom_minimum_size = Vector2(Identite._r(largeur if largeur > 0 else 8.0), Identite._r(2.5))
	champ.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if largeur <= 0: champ.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	champ.accessibility_name = libelle
	if largeur > 0: champ.set_meta("court", true)
	_liser(champ, str(e[cle]).is_empty() or Cadre.champ_valide(app, cle))
	champ.text_changed.connect(func(texte: String):
		# Le nom court s'écrit en capitales.
		if cle == "sigle" and texte != texte.to_upper():
			var curseur := champ.caret_column
			texte = texte.to_upper()
			champ.text = texte
			champ.caret_column = curseur
		Cadre.changer(app, cle, texte)
		_liser(champ, texte.is_empty() or Cadre.champ_valide(app, cle))
		var droite := scene.find_child("ClubCreeApercu", true, false) as VBoxContainer
		if droite != null: _apercu(app, scene, droite)
		_pied_etat(app, scene))
	rang.add_child(champ)

# ---------------------------------------------------------------- « Prend la place de »

static func _largeur(texte: String, police: Font, unites: float) -> float:
	return police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, Identite._fs(unites)).x

static func _clubs(app: Control, scene: Control, parent: VBoxContainer) -> void:
	var e := Cadre.etat(app)
	var cadre := Identite._panneau("ClubCreeClubs", .93, 0, .5)
	cadre.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(cadre)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	cadre.add_child(col)
	var tete := MarginContainer.new()
	for cote in ["left", "right"]: tete.add_theme_constant_override("margin_" + cote, Identite._ri(1))
	for cote in ["top", "bottom"]: tete.add_theme_constant_override("margin_" + cote, Identite._ri(.375))
	col.add_child(tete)
	# Deux lignes : le titre et les pays, puis les divisions du pays.
	var filtres := VBoxContainer.new()
	filtres.add_theme_constant_override("separation", Identite._ri(.375))
	tete.add_child(filtres)
	var haut := HBoxContainer.new()
	haut.add_theme_constant_override("separation", Identite._ri(.375))
	filtres.add_child(haut)
	var titre := Identite._sur("Prend la place de")
	titre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	haut.add_child(titre)
	var divisions := HBoxContainer.new()
	divisions.name = "ClubCreeDivisions"
	divisions.add_theme_constant_override("separation", Identite._ri(.375))
	divisions.alignment = BoxContainer.ALIGNMENT_END
	filtres.add_child(divisions)
	var catalogue := Cadre.clubs(app)
	for p: String in PAYS:
		if not catalogue.any(func(c: Dictionary): return _pays(c) == p): continue
		var info: Array = Entry.CREATION_COUNTRIES.get(p, [p, null])
		var cle := p
		haut.add_child(Identite._pil(str(info[0]), e.pays == p, null, func(): filtrer(app, scene, "pays", cle), "ClubCreePays_" + p, "p", info[1]))
	var presentes: Array = DIVISIONS.filter(func(d: Array): return catalogue.any(func(c: Dictionary): return _pays(c) == e.pays and str(c.get("division", "")) == d[0]))
	for d: Array in [["", "Toutes"]] + presentes:
		var cle: String = d[0]
		divisions.add_child(Identite._pil(str(d[1]), e.division == cle, null, func(): filtrer(app, scene, "division", cle), "ClubCreeDivision_" + (cle if not cle.is_empty() else "toutes"), "p"))
	var rangees := liste(app)
	# Largeur des colonnes : le texte le plus long de la liste ; le nom du club prend le reste.
	var etroit := U < 13.0
	var colonnes: Array = [["division", "Division", Charte.TITRE_GRAS, .95], ["conseil", "Conseil", Charte.TITRE_GRAS, .95],
		["tresorerie", "Trésorerie", Charte.TITRE_EXTRA, 1.15], ["stade", "Stade", Charte.TITRE_GRAS, .95]]
	if not etroit: colonnes.append(["niveau", "Niveau", Charte.TITRE_GRAS, .9])
	for colonne: Array in colonnes:
		var w := _largeur(str(colonne[1]).to_upper(), Charte.TITRE_GRAS, .8)
		for c: Dictionary in rangees: w = maxf(w, _largeur(_cellule_texte(c, colonne[0]), colonne[2], colonne[3]))
		colonne.append(ceilf(w) + 2.0)
	var entetes := _bande(col, Color.TRANSPARENT, 1.8)
	(entetes.get_parent() as PanelContainer).add_theme_stylebox_override("panel", Identite._boite(Color.TRANSPARENT, 0, Color.TRANSPARENT, 1, _marge(), 0))
	entetes.add_theme_constant_override("separation", Identite._ri(_ecart()))
	_colonne_titre(entetes, "", Identite._r(2.4))
	_colonne_titre(entetes, "Club", 0)
	for colonne: Array in colonnes: _colonne_titre(entetes, colonne[1], colonne[4])
	var defile := ScrollContainer.new()
	defile.name = "ClubCreeListe"
	defile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defile.follow_focus = true
	col.add_child(defile)
	var lignes := VBoxContainer.new()
	lignes.name = "ClubCreeLignes"
	lignes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lignes.add_theme_constant_override("separation", 0)
	defile.add_child(lignes)
	for i in rangees.size():
		lignes.add_child(_ligne(app, scene, rangees[i], i, colonnes))
	_defilement(app, defile, int(e.defilement), bool(e.get("montrer", false)))
	e.erase("montrer")

## Rend la liste à sa hauteur de lecture (ou montre le club tiré au hasard) une fois la page placée.
static func _defilement(app: Control, defile: ScrollContainer, position: int, montrer: bool) -> void:
	await app.get_tree().process_frame
	if not is_instance_valid(defile) or not defile.is_inside_tree(): return
	defile.scroll_vertical = position
	var choisie := defile.find_child("ClubCreeClub_%d" % int(Cadre.etat(app).clubId), true, false) as Control
	if choisie != null and montrer: defile.ensure_control_visible(choisie)
	defile.get_v_scroll_bar().value_changed.connect(func(v: float): Cadre.etat(app).defilement = int(v))

## Écart des colonnes et marge de la liste (unités), resserrés en 1280.
static func _ecart() -> float:
	return .4 if U < 13.0 else .7

static func _marge() -> float:
	return .7 if U < 13.0 else 1.2

static func _colonne_titre(rang: HBoxContainer, texte: String, largeur: float) -> void:
	var l := Identite._t(texte.to_upper(), .8, Charte.IVOIRE_3, Charte.TITRE_GRAS)
	if largeur > 0: l.custom_minimum_size.x = largeur
	else:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
	rang.add_child(l)

static func _cellule_texte(club: Dictionary, colonne: String) -> String:
	match colonne:
		"division": return _division(str(club.get("division", ""))).to_upper()
		"conseil": return _conseil(club).to_upper()
		"tresorerie": return _tresorerie(club)
		"stade":
			var places := _places(club)
			return places + " pl." if not places.is_empty() else str(club.get("stadium", "—"))
		"niveau": return str(Lignes._palier(club).texte).to_upper()
	return ""

static func _ligne(app: Control, scene: Control, club: Dictionary, index: int, colonnes: Array) -> Button:
	var id := int(club.id)
	var choisie := id == int(Cadre.etat(app).clubId)
	var b := Button.new()
	b.name = "ClubCreeClub_%d" % id
	b.custom_minimum_size.y = maxf(30.0, Identite._r(3.55))
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.accessibility_name = G.club_name(club)
	b.tooltip_text = "%s · %s" % [G.club_name(club), str(club.get("stadium", ""))]
	b.set_meta("choisi", choisie)
	var fond := FOND_CHOISIE if choisie else (FOND_LIGNE if index % 2 == 0 else Color(FOND_LIGNE, 0))
	for look in ["normal", "hover", "pressed", "hover_pressed"]:
		var f: Color = Charte.PANNEAU_3 if look == "hover" and not choisie else fond
		b.add_theme_stylebox_override(look, Identite._boite(f, 0, DORE_VIF if choisie else Color.TRANSPARENT, 2))
	b.add_theme_stylebox_override("focus", Identite._boite(Color.TRANSPARENT, 0, Charte.OR, 2))
	b.pressed.connect(func(): choisir_club(app, scene, id))
	var rang := HBoxContainer.new()
	rang.add_theme_constant_override("separation", Identite._ri(_ecart()))
	rang.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(rang)
	rang.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rang.offset_left = Identite._r(_marge())
	rang.offset_right = -Identite._r(_marge())
	var ecu := CenterContainer.new()
	ecu.custom_minimum_size.x = Identite._r(2.4)
	ecu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ecu.add_child(_ecusson(app, club, Identite._ri(2.2)))
	rang.add_child(ecu)
	var nom := Identite._t(G.club_name(club).to_upper(), 1.15, Charte.CREME, Charte.TITRE_EXTRA)
	nom.name = "ClubCreeLigneNom"
	nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nom.clip_text = true
	nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	rang.add_child(nom)
	for colonne: Array in colonnes:
		var cle: String = colonne[0]
		var couleur: Color = Charte.IVOIRE_2
		match cle:
			"conseil": couleur = Lignes._conseil_couleur(str(club.get("goal", "")))
			"tresorerie": couleur = Charte.GAIN
			"stade": couleur = Charte.CREME
			"niveau": couleur = Lignes._couleur_palier(Lignes._palier(club)).lerp(Charte.CREME, .25)
		var l := Identite._t(_cellule_texte(club, cle), colonne[3], couleur, colonne[2])
		l.custom_minimum_size.x = colonne[4]
		if cle != "niveau":
			rang.add_child(l)
			continue
		var pile := VBoxContainer.new()
		pile.add_theme_constant_override("separation", Identite._ri(.25))
		pile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var p := Lignes._palier(club)
		var crans: Control = Lignes.Crans.new()
		crans.bas = int(p.get("bas", -1))
		crans.haut = int(p.get("haut", -1))
		crans.couleur = Lignes._couleur_palier(p)
		crans.custom_minimum_size = Vector2(colonne[4], maxf(3.0, Identite._r(.35)))
		crans.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pile.add_child(crans)
		pile.add_child(l)
		rang.add_child(pile)
	return b

# ---------------------------------------------------------------- aperçu (droite)

## Texte réduit pour tenir dans `largeur` (jamais sous 14 px), coupé avec « … » au-delà.
static func _ajuste(texte: String, unites: float, couleur: Color, police: Font, largeur: float) -> Label:
	var l := Identite._t(texte, unites, couleur, police)
	var taille := Identite._fs(unites)
	while taille > 14 and police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x > largeur: taille -= 1
	l.add_theme_font_size_override("font_size", taille)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.custom_minimum_size.y = ceilf(police.get_height(taille))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

static func _lien(texte: String, action: Callable, id: String) -> Button:
	var b := Button.new()
	b.name = id
	b.text = texte.to_upper()
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", Charte.TITRE_EXTRA)
	b.add_theme_font_size_override("font_size", Identite._fs(1.0))
	for look in ["normal", "hover", "pressed", "disabled"]: b.add_theme_stylebox_override(look, StyleBoxEmpty.new())
	b.add_theme_stylebox_override("focus", Identite._boite(Color.TRANSPARENT, .3, Charte.OR, 1))
	b.add_theme_color_override("font_color", DORE_VIF)
	for k in ["font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(k, Charte.CREME)
	b.custom_minimum_size.y = maxf(24.0, Identite._r(1.7))
	b.pressed.connect(action)
	return b

static func _puce(texte: String, drapeau: Texture2D = null) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Identite._boite(Color(Charte.PANNEAU_2, .9), 99, Charte.FILET, 1, .8, .2))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", Identite._ri(.375))
	p.add_child(h)
	if drapeau != null:
		var r := Identite._icone_rect(drapeau, Identite._r(.9), "Drapeau")
		r.custom_minimum_size = Vector2(Identite._r(1.3), Identite._r(.9))
		r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(r)
	h.add_child(Identite._t(texte.to_upper(), .9, Charte.CREME, Charte.TITRE_GRAS, .03))
	return p

static func _bloc_titre(col: VBoxContainer, titre: String) -> HBoxContainer:
	var rang := HBoxContainer.new()
	var t := Identite._sur(titre)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.clip_text = true
	rang.add_child(t)
	col.add_child(rang)
	return rang

static func _apercu(app: Control, scene: Control, droite: VBoxContainer) -> void:
	for n in droite.get_children():
		droite.remove_child(n)
		n.queue_free()
	var e := Cadre.etat(app)
	var b: Dictionary = e.brouillon
	var club := Cadre.remplace(app)
	var nom := str(e.nom).strip_edges()
	var affiche := (nom if not nom.is_empty() else "Ton club").to_upper()
	var sigle := str(e.sigle).strip_edges().to_upper()
	_hero(droite, e, b, club, affiche)
	var bloc := HBoxContainer.new()
	bloc.add_theme_constant_override("separation", Identite._ri(1))
	droite.add_child(bloc)
	_maillots(app, scene, bloc, e, b)
	_en_match(app, scene, bloc, b, club, affiche, sigle if not sigle.is_empty() else "XV")
	_stade(droite, e, club)
	_repris(app, droite, b, club)

static func _hero(droite: VBoxContainer, e: Dictionary, b: Dictionary, club: Dictionary, affiche: String) -> void:
	var cadre := PanelContainer.new()
	cadre.name = "ClubCreeHero"
	cadre.add_theme_stylebox_override("panel", Charte.ombrer(Identite._boite(Color("14211f"), 1.125), Charte.RAYON_PANNEAU))
	droite.add_child(cadre)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	cadre.add_child(col)
	var marge := MarginContainer.new()
	for cote in ["left", "right"]: marge.add_theme_constant_override("margin_" + cote, Identite._ri(1.5))
	for cote in ["top", "bottom"]: marge.add_theme_constant_override("margin_" + cote, Identite._ri(.75))
	col.add_child(marge)
	var rang := HBoxContainer.new()
	rang.add_theme_constant_override("separation", Identite._ri(1.5))
	marge.add_child(rang)
	var ecu := TextureRect.new()
	ecu.name = "ClubCreeGrandBlason"
	ecu.texture = Blason.texture(b, Identite._r(11.6))
	ecu.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ecu.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ecu.custom_minimum_size = Vector2(Identite._r(10.0), Identite._r(11.6))
	ecu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rang.add_child(ecu)
	var textes := VBoxContainer.new()
	textes.add_theme_constant_override("separation", Identite._ri(.25))
	textes.alignment = BoxContainer.ALIGNMENT_CENTER
	textes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rang.add_child(textes)
	var place := Identite._r(53.5 - 14.5)
	var titre := _ajuste(affiche, 3.6, Charte.CREME, Charte.TITRE_EXTRA, place)
	titre.name = "ClubCreeNom"
	textes.add_child(titre)
	var surnom := str(e.surnom).strip_edges()
	if not surnom.is_empty():
		var s := _ajuste("« %s »" % surnom, 1.5, DORE_VIF, Charte.TITRE_GRAS, place)
		s.name = "ClubCreeSurnom"
		textes.add_child(s)
	var puces := HFlowContainer.new()
	puces.name = "ClubCreePuces"
	puces.add_theme_constant_override("h_separation", Identite._ri(.5))
	puces.add_theme_constant_override("v_separation", Identite._ri(.375))
	textes.add_child(puces)
	var ville := str(e.ville).strip_edges()
	var drapeau := str(club.get("country", "")).to_lower()
	# Le code GB du catalogue couvre aussi les clubs britanniques de la compétition intercontinentale.
	if drapeau == "gb" and str(club.get("division", "")) in ["prem", "champ"]: drapeau = "gb-eng"
	if not ville.is_empty(): puces.add_child(_puce(ville, Drapeaux.flag_texture(drapeau)))
	var annee := str(e.annee).strip_edges()
	if not annee.is_empty(): puces.add_child(_puce("Fondé en " + annee))
	if not club.is_empty(): puces.add_child(_puce(_division(str(club.get("division", "")))))
	var bande := HBoxContainer.new()
	bande.add_theme_constant_override("separation", 0)
	col.add_child(bande)
	for c: String in [str(e.color), str(e.color2), str(e.color)]:
		var r := ColorRect.new()
		r.color = Color(c)
		r.custom_minimum_size.y = Identite._r(.5)
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bande.add_child(r)

static func _maillots(app: Control, scene: Control, bloc: HBoxContainer, e: Dictionary, b: Dictionary) -> void:
	var cadre := Identite._panneau("ClubCreeMaillots", .93, 1.1, .6)
	cadre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bloc.add_child(cadre)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", Identite._ri(.25))
	cadre.add_child(col)
	var titre := _bloc_titre(col, "Maillots")
	if Cadre.ouvert("maillots"): titre.add_child(_lien("Modifier  →", func(): Cadre.ouvrir(app, scene, "maillots"), "ClubCreeVersMaillots"))
	var rang := HBoxContainer.new()
	rang.alignment = BoxContainer.ALIGNMENT_CENTER
	rang.add_theme_constant_override("separation", Identite._ri(1))
	col.add_child(rang)
	var jeux := Cadre.maillots(e)
	for j: Array in [["domicile", "Domicile"], ["exterieur", "Extérieur"]]:
		var pile := VBoxContainer.new()
		pile.add_theme_constant_override("separation", Identite._ri(.25))
		rang.add_child(pile)
		var m := TextureRect.new()
		m.name = "ClubCreeMaillot_" + str(j[0])
		m.texture = Editeur._maillot(jeux[j[0]], b, Identite._ri(6.2))
		m.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		m.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		m.custom_minimum_size = Vector2(Identite._r(6.2), Identite._r(6.5))
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pile.add_child(m)
		var l := Identite._t(str(j[1]).to_upper(), .8, Charte.GRIS_VERT, Charte.TITRE_GRAS, .05)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pile.add_child(l)

static func _carte(id: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.name = id
	p.add_theme_stylebox_override("panel", Identite._boite(FOND_CARTE, .6, Color.TRANSPARENT, 1, .7, .45))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

static func _en_match(app: Control, scene: Control, bloc: HBoxContainer, b: Dictionary, club: Dictionary, affiche: String, sigle: String) -> void:
	var cadre := Identite._panneau("ClubCreeEnMatch", .93, 1.1, .6)
	cadre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bloc.add_child(cadre)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", Identite._ri(.5))
	cadre.add_child(col)
	_bloc_titre(col, "En match").add_child(_lien("Blason  →", func(): Cadre.ouvrir(app, scene, "blason"), "ClubCreeVersBlason"))
	var carte := _carte("ClubCreeCarteMenu")
	col.add_child(carte)
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", Identite._ri(.75))
	carte.add_child(ligne)
	ligne.add_child(Blason.controle(b, Identite._r(2.4)))
	var textes := VBoxContainer.new()
	textes.add_theme_constant_override("separation", 0)
	textes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	textes.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(textes)
	textes.add_child(_ajuste(affiche, 1.15, Charte.CREME, Charte.TITRE_EXTRA, Identite._r(18.0)))
	if not club.is_empty(): textes.add_child(Identite._t(_division(str(club.get("division", ""))), .85, Charte.GRIS_VERT, Charte.TEXTE))
	# Affiche d'exemple contre un autre club de la même division.
	var adversaire := {}
	for c: Dictionary in Cadre.clubs(app):
		if not club.is_empty() and int(c.id) != int(club.id) and str(c.get("division", "")) == str(club.get("division", "")):
			adversaire = c
			break
	var score := _carte("ClubCreeScore")
	col.add_child(score)
	var ls := HBoxContainer.new()
	ls.add_theme_constant_override("separation", Identite._ri(.5))
	score.add_child(ls)
	ls.add_child(Blason.controle(b, Identite._r(1.9)))
	ls.add_child(Identite._t(sigle, 1.3, Charte.CREME, Charte.TITRE_EXTRA))
	var marque := PanelContainer.new()
	marque.add_theme_stylebox_override("panel", Identite._boite(FOND_SCORE, .35, Color.TRANSPARENT, 1, .5, .1))
	marque.add_child(Identite._t("0 – 0", 1.3, DORE_VIF, Charte.TITRE_EXTRA))
	ls.add_child(marque)
	if not adversaire.is_empty():
		ls.add_child(Identite._t(G.club_abbr(adversaire), 1.3, Charte.CREME, Charte.TITRE_EXTRA))
		ls.add_child(_ecusson(app, adversaire, Identite._ri(1.9)))

static func _stade(droite: VBoxContainer, e: Dictionary, club: Dictionary) -> void:
	var cadre := Identite._panneau("ClubCreeStade", .93, 1.1, .6)
	cadre.size_flags_vertical = Control.SIZE_EXPAND_FILL
	droite.add_child(cadre)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", Identite._ri(.375))
	cadre.add_child(col)
	var stade := str(e.stade).strip_edges()
	var titre := _bloc_titre(col, stade if not stade.is_empty() else "Stade")
	var places := _places(club)
	if not places.is_empty():
		var p := PanelContainer.new()
		p.name = "ClubCreePlaces"
		p.add_theme_stylebox_override("panel", Identite._boite(Charte.GAIN, 99, Color.TRANSPARENT, 1, .9, .15))
		p.add_child(Identite._t((places + " places").to_upper(), .95, Charte.ENCRE, Charte.TITRE_EXTRA, .03))
		titre.add_child(p)
	var vue := TextureRect.new()
	vue.name = "ClubCreeStadeVue"
	vue.texture = dessin_stade(str(e.color), str(e.color2), stade.to_upper(), Identite._ri(51.0))
	vue.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vue.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vue.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(vue)

## Tribune, projecteurs et poteaux aux deux couleurs, nom du stade au fronton (stadeSvg de la maquette ; lettres en tracés).
static func dessin_stade(c1: String, c2: String, nom: String, largeur: int) -> Texture2D:
	var sieges := ""
	for i in 5: sieges += '<path d="M%d %dH%d" stroke="%s" stroke-width="2.4"/>' % [46 - i * 3, 66 + i * 7, 354 + i * 3, Blason.melange(c1, "#ffffff", .18)]
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 400 130">' % [largeur, roundi(largeur * .325)]
	svg += '<defs><linearGradient id="ciel" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0d1b2a"/><stop offset="1" stop-color="#1f3a44"/></linearGradient></defs>'
	svg += '<rect width="400" height="130" rx="10" fill="url(#ciel)"/>'
	for x: int in [60, 340]:
		svg += '<rect x="%d" y="8" width="4" height="96" fill="#7d877f"/><rect x="%d" y="4" width="28" height="12" rx="2" fill="#e9e3c8"/>' % [x - 2, x - 14]
		svg += '<path d="M%d 16L%d 90H%dL%d 16Z" fill="#fff8d0" fill-opacity=".06"/>' % [x - 14, x - 40, x + 40, x + 14]
	svg += '<path d="M24 108L44 48H356L376 108Z" fill="%s"/>%s' % [c1, sieges]
	svg += '<path d="M36 50H364L356 34H44Z" fill="%s"/><rect x="90" y="36" width="220" height="13" rx="2" fill="%s"/>' % [c2, Blason.melange(c2, "#000000", .25)]
	if not nom.is_empty():
		var corps := 11.5
		var large := float(Blason._lettres(nom, corps, 1.2).largeur)
		if large > 212.0: corps *= 212.0 / large
		svg += Blason._texte(nom, 200, 42.5 + corps * .35, corps, Blason.lisible(Blason.melange(c2, "#000000", .25), "#f4f1e8"), 1.2 * corps / 11.5)
	svg += '<rect y="106" width="400" height="24" fill="#2f7a3e"/><path d="M0 106H400" stroke="#f4f1e8" stroke-opacity=".5" stroke-width="1.5"/>'
	svg += '<path d="M120 130L130 112H270L280 130" fill="none" stroke="#f4f1e8" stroke-opacity=".35" stroke-width="1.5"/>'
	svg += '<g fill="#f4f1e8"><rect x="192" y="96" width="2.5" height="14"/><rect x="206" y="96" width="2.5" height="14"/><rect x="192" y="104" width="16.5" height="2"/></g></svg>'
	var image := Image.new()
	if image.load_svg_from_string(svg, 1.0) != OK: return null
	return ImageTexture.create_from_image(image)

## Ce qui est repris au club remplacé.
static func _repris(app: Control, droite: VBoxContainer, b: Dictionary, club: Dictionary) -> void:
	var rang := HBoxContainer.new()
	rang.name = "ClubCreeRepris"
	rang.add_theme_constant_override("separation", Identite._ri(.5))
	droite.add_child(rang)
	var passage := PanelContainer.new()
	passage.add_theme_stylebox_override("panel", Identite._boite(FOND_CELLULE, .7, Color.TRANSPARENT, 1, .6, .35))
	rang.add_child(passage)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", Identite._ri(.25))
	passage.add_child(h)
	if not club.is_empty():
		h.add_child(_ecusson(app, club, Identite._ri(2.1)))
		h.add_child(Identite._t("→", 1.3, Charte.GRIS_VERT, Charte.TITRE_EXTRA))
	var neuf := Blason.controle(b, Identite._r(2.1))
	neuf.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(neuf)
	var rival := "—"
	if not club.is_empty():
		var rivaux: Variant = Kit.preview(app, int(club.id)).get("rivals", [])
		if rivaux is Array and not rivaux.is_empty():
			rival = Kit.club_name(app, int(rivaux[0].get("id", -1)), str(rivaux[0].get("name", "—")))
	var joueurs := Canvas._joueurs(club) if not club.is_empty() else 0
	var cellules: Array = [
		["division", "Division", _division(str(club.get("division", ""))) if not club.is_empty() else "—", BLEU, 8.6],
		["conseil", "Conseil", _conseil(club), Charte.CREME, 10.4],
		["tresorerie", "Trésorerie", _tresorerie(club), Charte.GAIN, 6.6],
		["effectif", "Effectif", str(joueurs) if joueurs > 0 else "—", DORE_VIF, 5.4],
		["rival", "Rival", rival, Charte.PERTE, 12.6],
	]
	for c: Array in cellules:
		var cadre := PanelContainer.new()
		cadre.name = "ClubCreeRepris_" + str(c[0])
		cadre.add_theme_stylebox_override("panel", Identite._boite(FOND_CELLULE, .7, Color.TRANSPARENT, 1, .65, .35))
		cadre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cadre.size_flags_stretch_ratio = c[4]
		cadre.tooltip_text = "%s : %s" % [c[1], c[2]]
		rang.add_child(cadre)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		cadre.add_child(col)
		col.add_child(Identite._t(str(c[1]).to_upper(), .8, Charte.GRIS_VERT, Charte.TITRE_GRAS))
		var place := Identite._r(float(c[4]) - 1.4)
		var v := _ajuste(str(c[2]), 1.45, c[3], Charte.TITRE_EXTRA, place)
		v.name = "Valeur"
		# Jamais coupée : un mot seul garde sa largeur, plusieurs mots trop longs passent sur deux lignes.
		var mot := 0.0
		for m: String in str(c[2]).split(" "):
			mot = maxf(mot, Charte.TITRE_EXTRA.get_string_size(m, HORIZONTAL_ALIGNMENT_LEFT, -1, v.get_theme_font_size("font_size")).x)
		v.clip_text = false
		v.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.custom_minimum_size.x = ceilf(mot) + 1.0
		v.add_theme_constant_override("line_spacing", -3)
		col.add_child(v)
