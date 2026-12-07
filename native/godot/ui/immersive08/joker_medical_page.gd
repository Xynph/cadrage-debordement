extends RefCounted
## Joker médical (moteur : native/engine/joker-medical.cjs, clubLife.jokerMedical). Onglet du Recrutement (maquette C
## validée le 07/12/2026) : compteurs en haut, absents à gauche et jokers engagés dessous, blessé comparé aux
## candidats, frise de la saison. Bloc du courrier du médecin (maquette A). Rien sans clubLife.jokerMedical.available.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Attributs = preload("res://ui/player_attributes.gd")
const Identity = preload("res://ui/player_identity.gd")
const ClubMail = preload("res://ui/club_mail.gd")
const Fenetre = preload("res://ui/immersive08/fenetre_visuelle.gd")

const ONGLET := 4
const TYPE_MAIL := "joker_medical"
const META := "joker_nego"
const ROUGE := Color("ee6a55")
const VERT := Color("7fd08a")
const ORANGE := Color("eaa448")
const BLEU := Color("5fa8ea")
const VIOLET := Color("ad8ee6")
## Pastille courte d'un candidat verrouillé (verrou du moteur).
const VERROUS := {"plafond": "PLAFOND", "non_forme": "NON-JIFF", "refus_club": "REFUS CLUB", "gestion": "A2R"}
const MOIS := ["JANV.", "FÉVR.", "MARS", "AVR.", "MAI", "JUIN", "JUIL.", "AOÛT", "SEPT.", "OCT.", "NOV.", "DÉC."]
const H_LIGNE := 74.0
const L_TABLE := 1672.0
const COLONNES := [["JOUEUR", 92.0, 330.0, 0], ["FORMATION", 450.0, 170.0, 0], ["ÂGE", 628.0, 56.0, 1], ["NIV.", 692.0, 60.0, 1],
	["TOUCHE", 764.0, 76.0, 1], ["MÊLÉE", 842.0, 76.0, 1], ["PLAQ.", 920.0, 76.0, 1], ["GRATT.", 998.0, 76.0, 1],
	["CONDITION", 1086.0, 140.0, 0], ["CLUB", 1234.0, 150.0, 0], ["€ / SEM.", 1374.0, 96.0, 2], ["MASSE", 1474.0, 96.0, 1]]
const QUALITES := [[764.0, "lineoutThrow"], [842.0, "scrumTechnique"], [920.0, "tackling"], [998.0, "jackal"]]

# ---------------------------------------------------------------- données

static func vue(model: Dictionary) -> Dictionary:
	var life: Variant = model.get("clubLife")
	var v: Variant = life.get("jokerMedical") if life is Dictionary else null
	return v if v is Dictionary else {}

static func disponible(model: Dictionary) -> bool:
	return vue(model).get("available", false) == true

static func absents(model: Dictionary) -> Array:
	var liste: Variant = vue(model).get("absents")
	return liste if liste is Array else []

static func a_pourvoir(model: Dictionary) -> int:
	return absents(model).filter(func(a: Dictionary): return a.get("ouvert", false)).size()

static func _du_club(model: Dictionary, id: String) -> Dictionary:
	for p: Dictionary in model.get("squad", []):
		if str(p.get("id", "")) == id: return p
	return {}

## Ligne du moteur lue comme un joueur (portrait, notation) : `id` en plus de `playerId`.
static func _joueur(ligne: Dictionary) -> Dictionary:
	var copie := ligne.duplicate()
	copie["id"] = str(ligne.get("playerId", ""))
	return copie

static func _jour(date: String) -> String:
	return date.substr(8, 2) + "/" + date.substr(5, 2) if date.length() >= 10 else "—"

static func _unix(date: String) -> float:
	return float(Time.get_unix_time_from_datetime_string(date)) if date.length() >= 10 else 0.0

static func _jours(de: String, a: String) -> int:
	return roundi((_unix(a) - _unix(de)) / 86400.0)

static func _millions(montant: Variant) -> String:
	return ("%.2f" % (float(montant) / 1000000.0)).replace(".", ",") if montant is int or montant is float else "—"

static func _milliers(valeur: Variant) -> String:
	var brut := str(int(valeur))
	var sortie := ""
	while brut.length() > 3:
		sortie = " " + brut.right(3) + sortie
		brut = brut.left(brut.length() - 3)
	return brut + sortie

static func _cle(id: String) -> String:
	return id.replace(":", "_").replace(".", "_")

# ---------------------------------------------------------------- navigation

## Courrier du médecin et Recrutement : ouvre l'onglet, sur le blessé donné.
static func preparer(app: Control, blesse: String = "") -> void:
	var etat: Dictionary = app.management_ui.market
	etat.immersive_tab = ONGLET
	etat.navigation_id = ""
	etat.source = ""
	etat.followed = false
	etat.joker_blesse = blesse
	etat.joker_candidat = ""
	etat.focus = "MarketTabJoker"
	app.management_ui.erase("recrutement_page")
	app.management_ui.erase("fiche_joueur")
	if app.has_meta(META): app.remove_meta(META)

static func _choisir(app: Control, cle: String, valeur: String, focus: String) -> void:
	app.management_ui.market[cle] = valeur
	if cle == "joker_blesse": app.management_ui.market.joker_candidat = ""
	app.management_ui.market.focus = focus
	app._render(false)

static func _fiche(app: Control, id: String) -> void:
	if is_instance_valid(app.navigation_controller): app.navigation_controller.open_entity({"kind": "player", "id": id})

# ---------------------------------------------------------------- petites pièces

static func _texte(parent: Node, x: float, base: float, valeur: String, taille: int, couleur: Color = Charte.IVOIRE, poids: int = 700, largeur: float = 0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, id: String = "") -> Label:
	var t := D.text(parent, x, base, valeur, taille, couleur, poids, largeur, align)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not id.is_empty(): t.name = id
	return t

static func _fond(parent: Node, zone: Rect2, couleur: Color, rayon: int = 10, bord: Color = Color.TRANSPARENT, id: String = "") -> Panel:
	var p := D.rect(parent, zone, couleur, rayon, bord)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not id.is_empty(): p.name = id
	return p

static func _largeur_pilule(texte: String, taille: int = 17) -> float:
	return Kit.largeur(texte, taille) + 24.0

## Pastille de couleur franche : rend sa largeur.
static func _pilule(parent: Node, x: float, y: float, texte: String, couleur: Color, id: String = "", taille: int = 17) -> float:
	var l := _largeur_pilule(texte, taille)
	var h := taille + 15.0
	var fond := _fond(parent, Rect2(x, y, l, h), Charte.PANNEAU_3.lerp(couleur, .22), 8, Color.TRANSPARENT, id)
	_texte(fond, l / 2.0, h - 9.0, texte, taille, couleur.lightened(.12), 800, l, HORIZONTAL_ALIGNMENT_CENTER)
	return l

static func _zone(parent: Node, zone: Rect2, action: Callable, id: String, libelle: String, rayon: int = 10) -> Button:
	var b := Button.new()
	b.name = id
	b.accessibility_name = libelle
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal", C.box(Color.TRANSPARENT, Color.TRANSPARENT, rayon, 0))
	b.add_theme_stylebox_override("hover", C.box(Color(Charte.CREME, .06), Color.TRANSPARENT, rayon, 0))
	b.add_theme_stylebox_override("pressed", C.box(Color(Charte.CREME, .10), Color.TRANSPARENT, rayon, 0))
	b.add_theme_stylebox_override("focus", C.box(Color.TRANSPARENT, Charte.IVOIRE, rayon, 0))
	parent.add_child(b)
	D.place(b, zone)
	b.pressed.connect(action)
	return b

static func _bouton(parent: Node, zone: Rect2, texte: String, action: Callable, id: String, plein: bool = true, taille: int = 21) -> Button:
	var b := Button.new()
	b.name = id
	b.text = texte
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", Charte.TITRE_GRAS)
	b.add_theme_font_size_override("font_size", maxi(12, C.px(taille)))
	for etat: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(etat, Charte.ENCRE if plein else Charte.IVOIRE)
	for etat: String in ["normal", "hover", "pressed"]:
		var couleur := (Charte.CREME if etat == "normal" else Charte.CREME.darkened(.1)) if plein else (Charte.PANNEAU_2 if etat == "normal" else Charte.PANNEAU_3)
		b.add_theme_stylebox_override(etat, C.box(couleur, Color.TRANSPARENT if plein else Color(Charte.CREME, .2), Charte.RAYON_PILULE, 0))
	b.add_theme_stylebox_override("focus", C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_PILULE, 0))
	parent.add_child(b)
	D.place(b, zone)
	b.pressed.connect(action)
	return b

static func _visage(parent: Control, p: Dictionary, zone: Rect2) -> void:
	var visage: Control = load("res://ui/carnet_skin.gd").portrait(0, int(zone.size.x * C.density), p)
	visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(visage)
	D.place(visage, zone)

static func _drapeau(parent: Control, p: Dictionary, zone: Rect2) -> void:
	var faits: Variant = p.get("playerFacts")
	var texture := Identity.flag_texture(str(faits.get("flagCode", "")) if faits is Dictionary else "")
	if texture == null: return
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	D.place(image, zone)

static func _ronds(parent: Node, x: float, cy: float, utilises: int, maximum: int) -> float:
	for i in maximum:
		_fond(parent, Rect2(x + i * 26.0, cy - 10.0, 20, 20), VERT if i < utilises else Color.TRANSPARENT, 10, VERT)
	return maximum * 26.0

# ---------------------------------------------------------------- l'onglet

static func construire(page: Control, app: Control) -> void:
	var v := vue(app.model)
	var etat: Dictionary = app.management_ui.market
	var liste := absents(app.model)
	var blesse := {}
	for a: Dictionary in liste:
		if str(a.playerId) == str(etat.get("joker_blesse", "")): blesse = a
	if blesse.is_empty():
		for a: Dictionary in liste:
			if a.get("ouvert", false):
				blesse = a
				break
	if blesse.is_empty() and not liste.is_empty(): blesse = liste[0]
	var candidats: Array = blesse.get("candidats", [])
	var choisi := {}
	for c: Dictionary in candidats:
		if str(c.playerId) == str(etat.get("joker_candidat", "")): choisi = c
	if choisi.is_empty():
		for c: Dictionary in candidats:
			if c.get("verrou") == null:
				choisi = c
				break
	_compteurs(page, v)
	_absents(page, app, v, liste, blesse)
	_table(page, app, v, blesse, candidats, choisi)
	_frise(page, app, v, blesse, choisi)
	if app.has_meta(META): _fenetre.call_deferred(app)

static func _compteurs(page: Control, v: Dictionary) -> void:
	var k: Dictionary = v.compteur
	var places: Dictionary = v.get("nonFormes", {}) if v.get("nonFormes") is Dictionary else {}
	var limite := str(v.dates.limiteDossier)
	var reste := _jours(str(v.aujourdhui), limite)
	var blocs := [["JokerTuileCompteur", "JOKERS DE LA SAISON", 300.0], ["JokerTuileMasse", "MASSE SALARIALE", 330.0], ["JokerTuileNonJiff", "NON-JIFF", 200.0], ["JokerTuileDossier", "DOSSIERS AVANT LE", 280.0]]
	var x := 2248.0 - 300.0 - 330.0 - 200.0 - 280.0 - 36.0
	for i in blocs.size():
		var l: float = blocs[i][2]
		var f := _fond(page, Rect2(x, 8, l, 104), Charte.PANNEAU, Charte.RAYON_CARTE, Color.TRANSPARENT, blocs[i][0])
		_texte(f, 20, 34, blocs[i][1], 17, Charte.IVOIRE_2, 800, l - 30)
		match i:
			0:
				var dx := 20.0 + _ronds(f, 20, 72, int(k.utilises), int(k.max))
				_texte(f, dx + 12, 85, "%d / %d" % [int(k.utilises), int(k.max)], 36, Charte.IVOIRE, 800, 100, HORIZONTAL_ALIGNMENT_LEFT, "JokerCompteur")
				if int(k.premiereLigne) > 0: _pilule(f, dx + 116, 58, "+%d 1RE L." % int(k.premiereLigne), BLEU)
			1:
				var masse := _millions(v.masse)
				var plein: bool = v.plafond != null and float(v.masse) > float(v.plafond)
				_texte(f, 20, 85, masse, 36, ROUGE if plein else Charte.IVOIRE, 800, 130)
				_texte(f, 26 + Kit.largeur(masse, 36), 85, "/ %s M€" % _millions(v.plafond), 20, Charte.IVOIRE_2, 700, 170)
			2:
				var utilises := int(places.get("utilises", 0))
				_texte(f, 20, 85, str(utilises), 36, ROUGE if utilises > int(places.get("max", 0)) else ORANGE, 800, 70)
				_texte(f, 26 + Kit.largeur(str(utilises), 36), 85, "/ %d" % int(places.get("max", 0)), 20, Charte.IVOIRE_2, 700, 80)
			3:
				_texte(f, 20, 85, _jour(limite), 36, Charte.IVOIRE, 800, 130)
				_texte(f, 32 + Kit.largeur(_jour(limite), 36), 85, "J-%d" % reste if reste >= 0 else "CLOS", 20, ORANGE, 700, 100)
		x += l + 12.0

static func _absents(page: Control, app: Control, v: Dictionary, liste: Array, blesse: Dictionary) -> void:
	var contrats: Array = v.get("contrats", [])
	var ordinaires := contrats.filter(func(c: Dictionary): return not c.premiereLigne)
	var premieres := contrats.filter(func(c: Dictionary): return c.premiereLigne)
	var places := maxi(int(v.compteur.max), ordinaires.size())
	var cases := mini(4, places + premieres.size())
	var h_cases := 48.0 + cases * 86.0
	var panneau := _fond(page, Rect2(0, 196, 560, 1030), Charte.PANNEAU, Charte.RAYON_PANNEAU, Color.TRANSPARENT, "JokerAbsents")
	panneau.mouse_filter = Control.MOUSE_FILTER_PASS
	_texte(panneau, 20, 36, "ABSENTS 3 MOIS ET PLUS", 18, Charte.IVOIRE_2, 800, 520)
	var scroll := ScrollContainer.new()
	scroll.name = "JokerAbsentsListe"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panneau.add_child(scroll)
	D.place(scroll, Rect2(0, 52, 560, 1030 - 52 - h_cases - 12))
	var contenu := Control.new()
	contenu.custom_minimum_size = Vector2(540, liste.size() * 128.0) * C.density
	scroll.add_child(contenu)
	if liste.is_empty(): _texte(panneau, 20, 100, "Aucun", 22, Charte.IVOIRE_3, 600, 200, HORIZONTAL_ALIGNMENT_LEFT, "JokerAucun")
	for i in liste.size():
		var a: Dictionary = liste[i]
		var id := str(a.playerId)
		var p := _du_club(app.model, id)
		var ligne := Control.new()
		ligne.name = "JokerAbsentLigne_" + _cle(id)
		contenu.add_child(ligne)
		D.place(ligne, Rect2(0, i * 128.0, 560, 126))
		var actif: bool = str(blesse.get("playerId", "")) == id
		if actif: _fond(ligne, Rect2(6, 0, 548, 124), Charte.PANNEAU_3, 8, Charte.IVOIRE)
		else: D.line(ligne, Vector2(12, 125), Vector2(548, 125), Charte.FILET)
		_zone(ligne, Rect2(6, 0, 548, 124), _choisir.bind(app, "joker_blesse", id, "JokerAbsent_" + _cle(id)), "JokerAbsent_" + _cle(id), str(a.name))
		_visage(ligne, p if not p.is_empty() else _joueur(a), Rect2(20, 22, 76, 76))
		_texte(ligne, 112, 40, Kit.casse(str(a.name)), 25, Charte.IVOIRE, 700, 330)
		_texte(ligne, 112, 68, str(a.pos).to_upper(), 17, Charte.IVOIRE_2, 700, 330)
		var x := 112.0
		x += _pilule(ligne, x, 80, "BLE", ROUGE) + 6.0
		if a.get("premiereLigne", false): x += _pilule(ligne, x, 80, "1RE LIGNE ∞", BLEU) + 6.0
		if a.get("selection", false):
			x += _pilule(ligne, x, 80, "SÉL", VIOLET) + 6.0
			if not v.compteur.horsPlafondUtilise: x += _pilule(ligne, x, 80, "HORS PLAFOND", VERT) + 6.0
		if a.get("joker") is Dictionary: _pilule(ligne, x, 80, "JOKER ✓", VERT, "JokerPris_" + _cle(id))
		elif not a.get("ouvert", false): _pilule(ligne, x, 80, "FERMÉ", Charte.IVOIRE_3)
		if not p.is_empty(): Notation.pastille_note(ligne, 478, 40, Notation.lettre_niveau(app.model, p, true), 44)
		_texte(ligne, 544, 102, _jour(str(a.retour)), 24, ROUGE, 800, 124, HORIZONTAL_ALIGNMENT_RIGHT)
	var y := 1030.0 - h_cases
	_texte(panneau, 20, y + 28, "JOKERS ENGAGÉS", 18, Charte.IVOIRE_2, 800, 520)
	var pris: Array = []
	pris.append_array(ordinaires)
	for i in places - ordinaires.size(): pris.append({})
	pris.append_array(premieres)
	for i in cases:
		var c: Dictionary = pris[i]
		var zone := Rect2(14, y + 44 + i * 86.0, 532, 76)
		var carte := _fond(panneau, zone, Charte.PANNEAU_2, 10, Color(VERT, .35) if c.is_empty() else Color(BLEU, .6), "JokerCase_%d" % i)
		if c.is_empty():
			_fond(carte, Rect2(18, 16, 44, 44), Color.TRANSPARENT, 22, VERT)
			_texte(carte, 40, 48, "+", 30, VERT, 800, 44, HORIZONTAL_ALIGNMENT_CENTER)
			_texte(carte, 80, 47, "Joker %d" % (i + 1), 24, Charte.IVOIRE, 700, 300)
			continue
		var fini: bool = c.get("termine") != null
		_texte(carte, 18, 33, Kit.casse(str(c.get("nom", "—"))), 23, Charte.IVOIRE, 700, 330)
		_texte(carte, 18, 62, "↔ " + Kit.casse(str(c.get("blesseNom", "—"))), 18, Charte.IVOIRE_2, 600, 330)
		var texte := "TERMINÉ" if fini else "→ " + _jour(str(c.fin))
		_pilule(carte, 532 - _largeur_pilule(texte) - 14, 22, texte, Charte.IVOIRE_3 if fini else BLEU)
		_zone(panneau, zone, _fiche.bind(app, str(c.playerId)), "JokerContrat_" + _cle(str(c.playerId)), str(c.get("nom", "")))

static func _qualites(ligne: Control, p: Dictionary, notre: bool) -> void:
	var attributs := Attributs.detail(p, notre)
	for q: Array in QUALITES:
		var valeur: Variant = attributs.get(q[1])
		var connu: bool = valeur is int or valeur is float
		_texte(ligne, q[0] + 38.0, 46, Attributs.caption_joueur(p, q[1], valeur) if connu else "—", 22 if connu else 20, Charte.couleur_attribut(valeur) if connu else Charte.IVOIRE_3, 800, 76, HORIZONTAL_ALIGNMENT_CENTER)

static func _identite(ligne: Control, app: Control, p: Dictionary, nom: String, age: Variant, notre: bool) -> void:
	_visage(ligne, p, Rect2(16, 9, 56, 56))
	_drapeau(ligne, p, Rect2(92, 24, 32, 24))
	_texte(ligne, 136, 46, Kit.casse(nom), 24, Charte.IVOIRE, 700, 300)
	_texte(ligne, 656, 45, str(int(age)) if age is int or age is float else "—", 21, Charte.IVOIRE, 700, 56, HORIZONTAL_ALIGNMENT_CENTER)
	Notation.pastille_note(ligne, 702, 37, Notation.lettre_niveau(app.model, p, notre), 40)
	_qualites(ligne, p, notre)

static func _condition(ligne: Control, valeur: Variant) -> void:
	if not (valeur is int or valeur is float): return
	var n := clampf(float(valeur), 0, 100)
	var couleur := VERT if n >= 80 else ORANGE if n >= 60 else ROUGE
	_fond(ligne, Rect2(1086, 34, 76, 8), Charte.PANNEAU_3, 4)
	_fond(ligne, Rect2(1086, 34, 76 * n / 100.0, 8), couleur, 4)
	_texte(ligne, 1170, 45, "%d %%" % roundi(n), 19, Charte.IVOIRE, 600, 60)

static func _nouvelle_ligne(parent: Control, y: float, nom: String) -> Control:
	var ligne := Control.new()
	ligne.name = nom
	parent.add_child(ligne)
	D.place(ligne, Rect2(0, y, L_TABLE, H_LIGNE))
	return ligne

static func _table(page: Control, app: Control, v: Dictionary, blesse: Dictionary, candidats: Array, choisi: Dictionary) -> void:
	var table := _fond(page, Rect2(576, 196, L_TABLE, 48 + 9 * H_LIGNE), Charte.PANNEAU, Charte.RAYON_PANNEAU, Color.TRANSPARENT, "JokerTable")
	table.mouse_filter = Control.MOUSE_FILTER_PASS
	_fond(table, Rect2(0, 0, L_TABLE, 48), Charte.BANDEAU_ENTETE, Charte.RAYON_PETIT)
	for c: Array in COLONNES:
		# D.text : x est l'ancre (bord droit si aligné à droite, milieu si centré).
		var ancre: float = 136.0 if c[0] == "JOUEUR" else c[1] + (c[2] / 2.0 if c[3] == 1 else c[2] if c[3] == 2 else 0.0)
		_texte(table, ancre, 31, c[0], 17, Charte.IVOIRE_3, 800, c[2],
			HORIZONTAL_ALIGNMENT_CENTER if c[3] == 1 else HORIZONTAL_ALIGNMENT_RIGHT if c[3] == 2 else HORIZONTAL_ALIGNMENT_LEFT)
	if blesse.is_empty(): return
	var id := str(blesse.playerId)
	var p := _du_club(app.model, id)
	if p.is_empty(): p = _joueur(blesse)
	var tete := _nouvelle_ligne(table, 48, "JokerBlesse")
	tete.set_meta("player_id", id)
	_fond(tete, Rect2(0, 0, L_TABLE, H_LIGNE), Charte.PANNEAU.lerp(ROUGE, .18), 0)
	_fond(tete, Rect2(0, H_LIGNE - 3, L_TABLE, 3), ROUGE, 0)
	_identite(tete, app, p, str(blesse.name), p.get("age"), true)
	_pilule(tete, 450, 21, "BLESSÉ", ROUGE)
	var salaire: Variant = p.get("salary")
	if salaire is int or salaire is float: _texte(tete, 1470, 45, _milliers(salaire), 22, Charte.IVOIRE, 800, 96, HORIZONTAL_ALIGNMENT_RIGHT)
	_zone(tete, Rect2(0, 0, 440, H_LIGNE), _fiche.bind(app, id), "JokerBlesseFiche", str(blesse.name), 0)
	if blesse.get("joker") is Dictionary:
		var j: Dictionary = blesse.joker
		var recrue := _du_club(app.model, str(j.playerId))
		var ligne := _nouvelle_ligne(table, 48 + H_LIGNE, "JokerEngage")
		if not recrue.is_empty():
			_identite(ligne, app, recrue, str(recrue.get("name", j.get("nom", ""))), recrue.get("age"), true)
			_condition(ligne, recrue.get("condition"))
		else: _texte(ligne, 136, 46, Kit.casse(str(j.get("nom", "—"))), 24, Charte.IVOIRE, 700, 300)
		_pilule(ligne, 450, 21, "JOKER → " + _jour(str(j.fin)), BLEU)
		_texte(ligne, 1470, 45, _milliers(j.salaire), 22, Charte.IVOIRE, 800, 96, HORIZONTAL_ALIGNMENT_RIGHT)
		if j.get("horsPlafond", false): _pilule(ligne, 1482, 21, "HORS PL.", VERT, "", 15)
		_zone(ligne, Rect2(0, 0, 440, H_LIGNE), _fiche.bind(app, str(j.playerId)), "JokerEngageFiche", str(j.get("nom", "")), 0)
		return
	if candidats.is_empty():
		var motif := "AUCUN CANDIDAT" if blesse.get("ouvert", false) else str(blesse.get("raison", "")).trim_suffix(".").to_upper()
		_pilule(table, 24, 48 + H_LIGNE + 22, motif, ORANGE, "JokerFerme", 19)
		return
	for i in mini(candidats.size(), 8):
		var c: Dictionary = candidats[i]
		var cid := str(c.playerId)
		var verrou: Variant = c.get("verrou")
		var ligne := _nouvelle_ligne(table, 48 + H_LIGNE * (i + 1), "JokerRow_" + _cle(cid))
		ligne.set_meta("player_id", cid)
		ligne.set_meta("verrou", "" if verrou == null else str(verrou))
		var actif: bool = str(choisi.get("playerId", "")) == cid
		if actif: _fond(ligne, Rect2(1, 1, L_TABLE - 2, H_LIGNE - 2), Charte.PANNEAU_3, 8, Charte.IVOIRE)
		else:
			if i % 2 == 1: _fond(ligne, Rect2(0, 0, L_TABLE, H_LIGNE), Color(Charte.CREME, .03), 0)
			D.line(ligne, Vector2(0, H_LIGNE - 1), Vector2(L_TABLE, H_LIGNE - 1), Color(Charte.FILET, .6))
		_zone(ligne, Rect2(0, 0, L_TABLE, H_LIGNE), _choisir.bind(app, "joker_candidat", cid, "JokerChoisir_" + _cle(cid)), "JokerChoisir_" + _cle(cid), str(c.name), 8)
		var cellules := Control.new()
		cellules.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ligne.add_child(cellules)
		D.place(cellules, Rect2(0, 0, 1608, H_LIGNE))
		_identite(cellules, app, _joueur(c), str(c.name), c.get("age"), false)
		var forme: bool = c.get("formeFrance", false)
		_pilule(cellules, 450, 21, "JIFF" if forme else "NON-JIFF +1" if blesse.get("formeFrance", false) else "NON-JIFF", VERT if forme else ORANGE)
		_condition(cellules, c.get("condition"))
		var club := _texte(cellules, 1234, 45, "Sans club" if c.get("clubName") == null else str(c.clubName), 19, Charte.IVOIRE, 600, 150)
		club.clip_text = true
		club.size.x = 150 * C.density
		_texte(cellules, 1470, 45, _milliers(c.salaire), 22, Charte.IVOIRE, 800, 96, HORIZONTAL_ALIGNMENT_RIGHT)
		# Verrouillé : la pastille du motif prend la place de la masse.
		if verrou != null: pass
		elif c.get("horsPlafond", false): _pilule(cellules, 1482, 21, "HORS PL.", VERT, "", 16)
		else:
			var texte := _millions(c.masseApres)
			_pilule(cellules, 1522 - _largeur_pilule(texte) / 2.0, 21, texte, VERT)
		if verrou != null:
			cellules.modulate.a = .42
			var court := str(VERROUS.get(str(verrou), "FERMÉ"))
			var largeur := _largeur_pilule(court, 15)
			_pilule(ligne, 1572 - largeur / 2.0, 22, court, ROUGE, "JokerVerrou_" + _cle(cid), 15)
			(ligne.find_child("JokerChoisir_" + _cle(cid), false, false) as Button).tooltip_text = str(c.get("raison", ""))
			continue
		var cote := C.reach(46.0)
		var negocier := _bouton(ligne, Rect2(L_TABLE - cote - 12, (H_LIGNE - cote) / 2.0, cote, cote), "→", joker_negocier.bind(app, c, blesse), "JokerNegocier_" + _cle(cid), actif, 26)
		negocier.accessibility_name = "Négocier : " + str(c.name)
		negocier.tooltip_text = "Négocier"

static func _frise(page: Control, app: Control, v: Dictionary, blesse: Dictionary, choisi: Dictionary) -> void:
	var panneau := _fond(page, Rect2(576, 926, L_TABLE, 300), Charte.PANNEAU, Charte.RAYON_PANNEAU, Color.TRANSPARENT, "JokerFrise")
	panneau.mouse_filter = Control.MOUSE_FILTER_PASS
	var aujourdhui := str(v.aujourdhui)
	var an := int(str(v.dates.finMax).left(4)) - 1
	var titre := _texte(panneau, 24, 46, "SAISON %d-%02d" % [an, (an + 1) % 100], 28, Charte.IVOIRE, 800, 260)
	titre.add_theme_font_override("font", Charte.TITRE_FICHE)
	var x := 300.0
	if not choisi.is_empty():
		var semaines := ceili(_jours(aujourdhui, str(blesse.finJoker)) / 7.0)
		x += _pilule(panneau, x, 20, "%s · %d SEM." % [str(choisi.name).to_upper(), semaines], Charte.IVOIRE) + 10.0
		if choisi.get("horsPlafond", false): x += _pilule(panneau, x, 20, "HORS PLAFOND", VERT) + 10.0
		else: x += _pilule(panneau, x, 20, "+%s M€" % _millions(float(choisi.masseApres) - float(v.masse)), Charte.IVOIRE) + 10.0
	if not blesse.is_empty():
		var depose: Variant = blesse.get("dossier")
		if depose != null: _pilule(panneau, x, 20, "DOSSIER ✓ " + _jour(str(depose)), VERT, "JokerDossierDepose")
		elif blesse.get("ouvert", false) and aujourdhui <= str(v.dates.limiteDossier):
			var h := C.reach(34.0)
			_bouton(panneau, Rect2(L_TABLE - 280, 36 - h / 2.0, 256, h), "Déposer le dossier", func(): app._command("joker_dossier", {"blesseId": str(blesse.playerId)}), "JokerDossier", false, 19)
	var debut := "%d-%s" % [an, "08-01" if aujourdhui >= "%d-08-01" % an else "07-01"]
	var fin := str(v.dates.finMax)
	var gauche := 190.0
	var large := L_TABLE - gauche - 30.0
	var total := maxf(1.0, _unix(fin) - _unix(debut))
	var place := func(date: String) -> float: return gauche + large * clampf((_unix(date) - _unix(debut)) / total, 0.0, 1.0)
	var mois := int(debut.substr(5, 2))
	var annee := an
	while "%d-%02d-01" % [annee, mois] <= fin:
		var mx: float = place.call("%d-%02d-01" % [annee, mois])
		_texte(panneau, mx, 90, MOIS[mois - 1], 16, Charte.IVOIRE_3, 800, 80)
		D.line(panneau, Vector2(mx, 100), Vector2(mx, 282), Color(Charte.CREME, .08))
		mois += 1
		if mois > 12:
			mois = 1
			annee += 1
	var barre := func(y: float, de: String, a: String, texte: String, couleur: Color, id: String) -> void:
		var x1: float = place.call(de)
		var x2: float = place.call(a)
		if x2 - x1 < 4.0: return
		var f := _fond(panneau, Rect2(x1, y, x2 - x1 - 2, 36), couleur, 6, Color.TRANSPARENT, id)
		f.clip_contents = true
		# Le trait d'aujourd'hui ne barre pas le libellé : il commence après lui.
		var marge: float = place.call(aujourdhui) - x1
		marge = marge + 10.0 if marge > 0.0 and marge < 220.0 else 10.0
		_texte(f, marge, 25, texte, 17, Charte.ENCRE, 800, maxf(1.0, x2 - x1 - marge - 6))
	var y := 112.0
	if not blesse.is_empty():
		var nom := str(blesse.name)
		_texte(panneau, 24, y + 26, preload("res://ui/person_name.gd").surname(nom).to_upper(), 21, Charte.IVOIRE, 800, 160)
		var contrat: Variant = blesse.get("joker")
		var retour := str(blesse.retour)
		barre.call(y, str(blesse.debut), retour, "INDISPONIBLE", ROUGE, "JokerBarreAbsence")
		barre.call(y, retour, fin, "RETOUR " + _jour(retour), VERT, "JokerBarreRetour")
		y += 56.0
		var qui: Variant = contrat.get("nom") if contrat is Dictionary else choisi.get("name")
		if qui != null:
			var depuis := str(contrat.signe) if contrat is Dictionary else aujourdhui
			var jusque := str(contrat.fin) if contrat is Dictionary else str(blesse.finJoker)
			_texte(panneau, 24, y + 26, preload("res://ui/person_name.gd").surname(str(qui)).to_upper(), 21, Charte.IVOIRE, 800, 160)
			barre.call(y, depuis, jusque, "JOKER · %s → %s" % [_jour(depuis), _jour(jusque)], BLEU, "JokerBarreContrat")
			y += 56.0
	var limite := str(v.dates.limiteContrat) if blesse.get("dossier") != null else str(v.dates.limiteDossier)
	_texte(panneau, 24, y + 26, "DOSSIERS", 21, Charte.IVOIRE, 800, 160)
	barre.call(y, debut, limite, "OUVERTS JUSQU'AU " + _jour(limite), ORANGE, "JokerBarreDossiers")
	var ax: float = place.call(aujourdhui)
	D.line(panneau, Vector2(ax, 100), Vector2(ax, 282), Charte.IVOIRE, 3)

# ---------------------------------------------------------------- engagement

## Seul point d'entrée de la négociation d'un joker (à rebrancher sur l'écran de discussion quand il sera fusionné).
## Provisoire : petite fenêtre, montant libre, « Proposer » envoie joker_signer et la réponse s'affiche.
static func joker_negocier(app: Control, candidat: Dictionary, blesse: Dictionary) -> void:
	app.set_meta(META, {"candidat": candidat.duplicate(true), "blesse": blesse.duplicate(true), "salaire": int(candidat.salaire), "envoye": false})
	_fenetre(app)

static func _fermer(app: Control) -> void:
	if app.has_meta(META): app.remove_meta(META)

static func _fenetre(app: Control) -> void:
	if not is_instance_valid(app) or not app.has_meta(META) or not is_instance_valid(app.root_content): return
	var page := app.root_content.find_child("CarnetMarket", true, false) as Control
	if page == null or page.is_queued_for_deletion(): return
	var nego: Dictionary = app.get_meta(META)
	var c: Dictionary = nego.candidat
	var blesse: Dictionary = nego.blesse
	var v := vue(app.model)
	var fond := Fenetre.ouvrir(page, "JokerNego", str(c.name), "", 780, 450, _fermer.bind(app))
	_visage(fond, _joueur(c), Rect2(30, 82, 90, 90))
	_texte(fond, 138, 112, str(c.pos).to_upper(), 19, Charte.IVOIRE_2, 800, 300)
	var x := 138.0
	x += _pilule(fond, x, 128, "JOKER → " + _jour(str(blesse.finJoker)), BLEU) + 8.0
	_pilule(fond, x, 128, "Sans club" if c.get("clubName") == null else str(c.clubName), Charte.IVOIRE)
	var reponse: Variant = app.model.get("meta", {}).get("jokerMedical")
	if nego.envoye and reponse is Dictionary and str(reponse.get("playerId", "")) == str(c.playerId) and not app.waiting:
		var statut := str(reponse.get("status", ""))
		var couleur := VERT if statut == "signe" else ORANGE if statut == "refus_joueur" else ROUGE
		var bloc := _fond(fond, Rect2(30, 196, 720, 100), Charte.PANNEAU_3.lerp(couleur, .2), 12, couleur, "JokerReponse")
		bloc.set_meta("statut", statut)
		_texte(bloc, 360, 62, str(reponse.get("message", "")), 26, Charte.IVOIRE, 800, 700, HORIZONTAL_ALIGNMENT_CENTER, "JokerReponseTexte")
		if statut != "refus_joueur":
			_bouton(fond, Rect2(260, 346, 260, 64), "Fermer", func(): Fenetre.fermer(page, "JokerNego"), "JokerNegoTerminer")
			return
	_texte(fond, 390, 224 if not nego.envoye else 326, "€ / SEMAINE", 17, Charte.IVOIRE_2, 800, 200, HORIZONTAL_ALIGNMENT_CENTER)
	var y := 240.0 if not nego.envoye else 336.0
	var champ := LineEdit.new()
	champ.name = "JokerSalaire"
	champ.text = str(int(nego.salaire))
	champ.alignment = HORIZONTAL_ALIGNMENT_CENTER
	champ.add_theme_font_override("font", Charte.TITRE_GRAS)
	champ.add_theme_font_size_override("font_size", maxi(14, C.px(32)))
	champ.add_theme_stylebox_override("normal", C.box(Charte.PANNEAU_3, Color(Charte.CREME, .25), 10, 0))
	champ.add_theme_stylebox_override("focus", C.box(Color.TRANSPARENT, Charte.IVOIRE, 10, 0))
	fond.add_child(champ)
	D.place(champ, Rect2(300, y, 180, 58))
	var masse := _fond(fond, Rect2(30, 360 if not nego.envoye else 270, 0, 0), Color.TRANSPARENT)
	var maj := func() -> void:
		for enfant: Node in masse.get_children():
			masse.remove_child(enfant)
			enfant.queue_free()
		if c.get("horsPlafond", false):
			_pilule(masse, 0, 14, "HORS PLAFOND", VERT, "", 19)
			return
		var apres := float(v.get("masse", 0)) + float(nego.salaire) * 52.0
		var trop: bool = v.get("plafond") != null and apres > float(v.plafond)
		_pilule(masse, 0, 14, "MASSE %s / %s M€" % [_millions(apres), _millions(v.get("plafond"))], ROUGE if trop else VERT, "JokerNegoMasse", 19)
	maj.call()
	champ.text_changed.connect(func(texte: String):
		nego.salaire = int(texte.replace(" ", "")) if texte.replace(" ", "").is_valid_int() else 0
		maj.call())
	var pas := [[-500, 36.0], [-100, 168.0], [100, 492.0], [500, 624.0]]
	for q: Array in pas:
		var delta: int = q[0]
		_bouton(fond, Rect2(q[1], y, 120, 58), "%+d" % delta, func():
			nego.salaire = clampi(int(nego.salaire) + delta, 0, 100000)
			champ.text = str(int(nego.salaire))
			maj.call(), "JokerSalaire%s%d" % ["Plus" if delta > 0 else "Moins", absi(delta)], false)
	var envoyer := _bouton(fond, Rect2(490, 362 if not nego.envoye else 270, 260, 64 if not nego.envoye else 52), "Proposer", func():
		if app.waiting or int(nego.salaire) <= 0: return
		nego.envoye = true
		app._command("joker_signer", {"playerId": str(c.playerId), "blesseId": str(blesse.playerId), "salary": int(nego.salaire)}), "JokerProposer")
	champ.text_submitted.connect(func(_t: String): envoyer.pressed.emit())

# ---------------------------------------------------------------- courrier du médecin

## Sous la lettre : le blessé, les compteurs. Le bouton « Ouvrir · Joker médical » du pied mène à l'onglet.
static func bloc_mail(app: Control, mail: Dictionary, largeur: float) -> Control:
	if str(mail.get("type", "")) != TYPE_MAIL or not disponible(app.model): return null
	var id := str(mail.get("joueur", ""))
	var a := {}
	for ligne: Dictionary in absents(app.model):
		if str(ligne.playerId) == id: a = ligne
	if a.is_empty(): return null
	var v := vue(app.model)
	var p := _du_club(app.model, id)
	if p.is_empty(): p = _joueur(a)
	var racine := Control.new()
	racine.name = "JokerMail"
	var carte := _fond(racine, Rect2(0, 0, largeur, 120), Charte.PANNEAU_2, Charte.RAYON_CARTE)
	_visage(carte, p, Rect2(22, 16, 88, 88))
	_texte(carte, 130, 54, Kit.casse(str(a.name)), 28, Charte.IVOIRE, 700, 340)
	var age: Variant = p.get("age")
	_texte(carte, 130, 88, str(a.pos).to_upper() + (" · %d ANS" % int(age) if age is int or age is float else ""), 18, Charte.IVOIRE_2, 700, 340)
	Notation.pastille_note(carte, 486, 60, Notation.lettre_niveau(app.model, p, true), 46)
	var x := 552.0 + _pilule(carte, 552, 44, "BLE", ROUGE, "", 19) + 16.0
	_texte(carte, x, 68, ClubMail.injury_label(app.model, p), 24, Charte.IVOIRE, 700, maxf(80.0, largeur - 330 - x))
	_texte(carte, largeur - 300, 42, "RETOUR", 17, Charte.IVOIRE_2, 800, 140)
	_texte(carte, largeur - 300, 92, _jour(str(a.retour)), 40, ROUGE, 800, 150, HORIZONTAL_ALIGNMENT_LEFT, "JokerMailRetour")
	_texte(carte, largeur - 130, 42, "ABSENCE", 17, Charte.IVOIRE_2, 800, 120)
	var semaines := ceili(_jours(str(v.aujourdhui), str(a.retour)) / 7.0)
	_texte(carte, largeur - 130, 92, str(semaines), 40, Charte.IVOIRE, 800, 70)
	_texte(carte, largeur - 126 + Kit.largeur(str(semaines), 40), 92, "sem.", 19, Charte.IVOIRE_2, 700, 50)
	var titre := _texte(racine, 0, 174, "JOKER MÉDICAL", 32, Charte.IVOIRE, 800, 290)
	titre.add_theme_font_override("font", Charte.TITRE_FICHE)
	var bx := 290.0
	var mot := Kit.largeur("JOKERS", 20) + 14.0
	var compte := "%d / %d" % [int(v.compteur.utilises), int(v.compteur.max)]
	var large := mot + int(v.compteur.max) * 26.0 + Kit.largeur(compte, 20) + 34.0
	var jokers := _fond(racine, Rect2(bx, 146, large, 35), Charte.PANNEAU_3.lerp(VERT, .22), 8, Color.TRANSPARENT, "JokerMailCompteur")
	_texte(jokers, 12, 26, "JOKERS", 20, VERT, 800, mot)
	var apres := 12.0 + mot + _ronds(jokers, 12.0 + mot, 17.5, int(v.compteur.utilises), int(v.compteur.max))
	_texte(jokers, apres + 4, 26, compte, 20, VERT, 800, Kit.largeur(compte, 20) + 10)
	bx += large + 12.0
	bx += _pilule(racine, bx, 146, "CONTRAT JUSQU'AU " + _jour(str(a.finJoker)), BLEU, "", 20) + 12.0
	bx += _pilule(racine, bx, 146, "DOSSIER AVANT LE " + _jour(str(v.dates.limiteDossier)), ORANGE, "", 20) + 12.0
	_pilule(racine, bx, 146, "MASSE %s / %s M€" % [_millions(v.masse), _millions(v.plafond)], Charte.IVOIRE, "", 20)
	racine.custom_minimum_size = Vector2(C.px(largeur), C.px(190.0))
	return racine
