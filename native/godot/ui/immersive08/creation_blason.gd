extends RefCounted
## Écran « Ton club · Blason » (Créer mon club, lot 2 ; maquette validée captures/personnalisation-20261207/blason.png,
## blason-1280.png, blason.html), dans la DA de la création du manager (« Plein stade », creation_identite.gd) :
## à gauche l'aperçu (grand blason, nom, ville et année, puis le blason en situation : maillot, carte du menu, score,
## tailles réduites) ; à droite forme, partition, couleurs, emblème, inscription, contour et étoiles. Un clic choisit ;
## « Au hasard » tire un blason lisible ; « Annuler » revient au dernier blason validé ; « Valider le blason » l'enregistre.
## État dans app.management_ui["club_cree"] : identité du club (nom, sigle, ville, annee), `blason` validé (contrat
## « club créé »), `brouillon` en cours, `onglet`. Onglets Identité / Blason / Maillots : seul Blason existe pour l'instant.
## Aucune entrée de la création n'y mène encore (« Créer mon club » attend un choix de Léo) : `ecran(app)` sert au test.
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const Identite = preload("res://ui/immersive08/creation_identite.gd")
const Blason = preload("res://ui/blason.gd")

const ETAT := "club_cree"
const ONGLETS := [["identite", "Identité"], ["blason", "Blason"], ["maillots", "Maillots"]]
## Adversaire du score d'exemple (maquette).
const ADVERSAIRE := {"forme": "rond", "partition": "raye", "c1": "#1d7a3c", "c2": "#f4cd1e", "c3": "#111315", "embleme": "sapin",
	"inscription": "aucune", "contour": "fin", "etoiles": 0}
const ADVERSAIRE_SIGLE := "BRK"
## Fond de l'aperçu « en situation » et de ses cartes (maquette).
const FOND_SITU := Color("0b1314")
const FOND_CARTE := Color("16201f")
const SCORE := Color("f5c043")

static var U := 16.0
static var _maillots: Dictionary = {}

# ================================================================ état

## Club en création : identité saisie (vide tant que l'écran Identité n'existe pas) et blason.
static func etat(app: Control) -> Dictionary:
	if not app.management_ui.get(ETAT) is Dictionary:
		app.management_ui[ETAT] = {"version": 1, "nom": "", "sigle": "", "ville": "", "annee": ""}
	var e: Dictionary = app.management_ui[ETAT]
	if not e.get("brouillon") is Dictionary:
		e.brouillon = Blason.normaliser(e.blason) if e.get("blason") is Dictionary else depart(e)
	if not e.has("onglet"): e.onglet = "blason"
	return e

## Change d'onglet (« Maillots » : creation_maillots.gd).
static func ouvrir(app: Control, scene: Control, onglet: String) -> void:
	etat(app).onglet = onglet
	_rafraichir(app, scene)

## Premier blason proposé : celui de départ, avec le nom, le sigle et l'année du club.
static func depart(e: Dictionary) -> Dictionary:
	var b := Blason.DEFAUT.duplicate()
	b.ruban = str(e.get("nom", ""))
	b.initiales = str(e.get("sigle", ""))
	b.annee = str(e.get("annee", ""))
	b.inscription = "ruban_annee" if not b.annee.is_empty() else "ruban"
	if b.ruban.is_empty(): b.inscription = "annee" if not b.annee.is_empty() else "aucune"
	return Blason.normaliser(b)

static func valide(e: Dictionary) -> bool:
	return e.get("blason") is Dictionary and Blason.normaliser(e.blason) == Blason.normaliser(e.brouillon)

static func choisir(app: Control, scene: Control, cle: String, valeur: Variant) -> void:
	var e := etat(app)
	e.brouillon[cle] = valeur
	e.brouillon = Blason.normaliser(e.brouillon)
	_rafraichir(app, scene)

static func au_hasard(app: Control, scene: Control) -> void:
	var e := etat(app)
	var p: Array = Blason.PALETTE.map(func(x: Array) -> String: return str(x[1]))
	var b: Dictionary = e.brouillon.duplicate()
	b.forme = Blason.cles(Blason.FORMES).pick_random()
	b.partition = Blason.cles(Blason.PARTITIONS).pick_random()
	b.embleme = Blason.cles(Blason.EMBLEMES).slice(1).pick_random()
	b.c1 = p.pick_random()
	b.c2 = p.pick_random()
	while Blason.contraste(b.c1, b.c2) < 1.6: b.c2 = p.pick_random()
	b.c3 = p.pick_random()
	while Blason.contraste(b.c3, b.c1) < 2.5: b.c3 = p.pick_random()
	b.contour = ["fin", "epais", "double"].pick_random()
	b.etoiles = [0, 0, 1, 2, 3].pick_random()
	b.inscription = Blason.cles(Blason.INSCRIPTIONS).pick_random()
	e.brouillon = Blason.normaliser(b)
	_rafraichir(app, scene)

static func annuler(app: Control, scene: Control) -> void:
	var e := etat(app)
	e.brouillon = Blason.normaliser(e.blason) if e.get("blason") is Dictionary else depart(e)
	_rafraichir(app, scene)

static func valider(app: Control, scene: Control) -> void:
	var e := etat(app)
	e.blason = Blason.normaliser(e.brouillon)
	_rafraichir(app, scene)

# ================================================================ écran

## Écran entier (barre haute de la création, puis la scène) : seul le test l'ouvre pour l'instant.
static func ecran(app: Control) -> Control:
	var colonne := VBoxContainer.new()
	colonne.name = "ClubCreeEcran"
	colonne.add_theme_constant_override("separation", 0)
	colonne.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	colonne.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var scene := build(app)
	colonne.add_child(load("res://ui/immersive08/creation_canvas.gd")._barre(app, {"etape": "club", "selected": {}}))
	colonne.add_child(scene)
	return colonne

static func build(app: Control) -> Control:
	var screen: Vector2i = app.get_window().size
	C.configure(screen.y, screen.x)
	U = 21.3333 * C.density
	Identite.U = U
	var scene: Container = Identite.Scene.new()
	scene.name = "ClubCreeBlason"
	scene.u = U
	scene.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scene.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scene.theme = load("res://ui/immersive08/legacy_style.gd").theme(C.IVORY)
	_remplir(app, scene)
	return scene

static func _rafraichir(app: Control, scene: Control) -> void:
	for n in scene.get_children():
		scene.remove_child(n)
		n.queue_free()
	_remplir(app, scene)

static func _remplir(app: Control, scene: Control) -> void:
	var e := etat(app)
	Identite.U = U
	Identite._fond(scene)
	var titre := Identite._t("TON CLUB", 3.6, Charte.CREME, Charte.TITRE_FICHE, .01)
	titre.name = "ClubCreeTitre"
	Identite._poser(scene, titre, 2.5, 1.7, 20, 5.0, "gauche")
	var onglets := HBoxContainer.new()
	onglets.name = "ClubCreeOnglets"
	onglets.add_theme_constant_override("separation", Identite._ri(.45))
	for o: Array in ONGLETS:
		var cle: String = o[0]
		var b := Identite._pil(str(o[1]), cle == e.onglet, null, func(): ouvrir(app, scene, cle), "ClubCreeOnglet_" + cle, "p")
		# Identité viendra ensuite : affiché, pas encore ouvert.
		b.disabled = cle == "identite"
		b.mouse_default_cursor_shape = Control.CURSOR_ARROW if b.disabled else Control.CURSOR_POINTING_HAND
		onglets.add_child(b)
	Identite._poser(scene, onglets, 17.6, 3.1, 40, 2.6, "gauche")
	if e.onglet == "maillots":
		load("res://ui/immersive08/creation_maillots.gd").remplir(app, scene)
		return
	var hasard := Identite._pil("Au hasard", false, null, func(): au_hasard(app, scene), "ClubCreeHasard", "p", Identite._icone(Identite.TRACE_DE, Charte.CREME, Identite._ri(1.3)))
	Identite._poser(scene, hasard, 80, 3.1, 37.5, 2.6, "droite")
	_poser_apercu(app, scene, e)
	var choix := Identite._panneau("ClubCreeChoix", .93, 2.0, 1.0)
	Identite._poser(scene, choix, 49.5, 7, 68, 46.5)
	_formulaire(app, scene, choix, e)
	var pied := HBoxContainer.new()
	pied.name = "ClubCreePied"
	pied.alignment = BoxContainer.ALIGNMENT_END
	pied.add_theme_constant_override("separation", Identite._ri(1.0))
	var annule := Identite._retour("Annuler", func(): annuler(app, scene), "ClubCreeAnnuler")
	annule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pied.add_child(annule)
	var fait := valide(e)
	pied.add_child(Identite._bouton_or("Blason validé  ✓" if fait else "Valider le blason  →", func(): valider(app, scene), "ClubCreeValider", not fait))
	Identite._poser(scene, pied, 50, 54.4, 67.5, 3.6, "droite")

# ---------------------------------------------------------------- aperçu (gauche)

static func _poser_apercu(app: Control, scene: Control, e: Dictionary) -> void:
	var ancien := scene.get_node_or_null("ClubCreeApercu")
	if ancien != null:
		scene.remove_child(ancien)
		ancien.queue_free()
	var cadre := PanelContainer.new()
	cadre.name = "ClubCreeApercu"
	cadre.add_theme_stylebox_override("panel", Charte.ombrer(Identite._boite(Color(Charte.PANNEAU, .93), 1.125), Charte.RAYON_PANNEAU))
	cadre.clip_contents = true
	Identite._poser(scene, cadre, 2.5, 7, 45, 46.5)
	scene.move_child(cadre, mini(scene.get_child_count() - 1, 3))
	var b: Dictionary = e.brouillon
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	cadre.add_child(col)
	var haut := MarginContainer.new()
	haut.size_flags_vertical = Control.SIZE_EXPAND_FILL
	haut.add_theme_constant_override("margin_top", Identite._ri(1.6))
	haut.add_theme_constant_override("margin_bottom", Identite._ri(.4))
	col.add_child(haut)
	var grand := TextureRect.new()
	grand.name = "ClubCreeGrandBlason"
	grand.texture = Blason.texture(b, Identite._r(24.5))
	grand.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	grand.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	grand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grand.tooltip_text = "Blason du club"
	haut.add_child(grand)
	var nom := Identite._t(_nom(e).to_upper(), 2.2, Charte.CREME, Charte.TITRE_EXTRA, .02)
	nom.name = "ClubCreeNom"
	nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(nom)
	var sous: Array = []
	if not str(e.get("ville", "")).is_empty(): sous.append(str(e.ville))
	if not str(b.annee).is_empty(): sous.append("Fondé en " + str(b.annee))
	var detail := Identite._t(" · ".join(sous).to_upper() if not sous.is_empty() else " ", 1.0, Charte.GRIS_VERT, Charte.TITRE_GRAS, .06)
	detail.name = "ClubCreeVille"
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(detail)
	var espace := Control.new()
	espace.custom_minimum_size.y = Identite._r(.9)
	espace.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(espace)
	col.add_child(_situation(e, b))

## Le blason en situation : maillot à cerceaux, carte du menu, score, tailles réduites (64, 40, 24, 16 px).
static func _situation(e: Dictionary, b: Dictionary) -> Control:
	var petit := U < 13.0
	var bande := PanelContainer.new()
	bande.name = "ClubCreeSituation"
	var fond := Identite._boite(FOND_SITU, 0, Color.TRANSPARENT, 1, 1.2, 1.0)
	fond.corner_radius_bottom_left = Identite._ri(1.125)
	fond.corner_radius_bottom_right = Identite._ri(1.125)
	bande.add_theme_stylebox_override("panel", fond)
	var rangee := HBoxContainer.new()
	rangee.add_theme_constant_override("separation", Identite._ri(1.0))
	bande.add_child(rangee)
	var maillot := TextureRect.new()
	maillot.name = "ClubCreeMaillot"
	maillot.texture = _maillot(b, Identite._ri(8.5 if not petit else 7.0))
	maillot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	maillot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	maillot.custom_minimum_size = Vector2(Identite._r(8.5 if not petit else 7.0), Identite._r(8.5 if not petit else 7.0))
	maillot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	maillot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rangee.add_child(maillot)
	var droite := VBoxContainer.new()
	droite.add_theme_constant_override("separation", Identite._ri(.6))
	droite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rangee.add_child(droite)
	# Carte du menu.
	var carte := _carte("ClubCreeCarteMenu")
	droite.add_child(carte)
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", Identite._ri(.8))
	carte.add_child(ligne)
	ligne.add_child(Blason.controle(b, 30 if petit else 40))
	var textes := VBoxContainer.new()
	textes.add_theme_constant_override("separation", 0)
	textes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	textes.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(textes)
	var nom_carte := Identite._t(_nom(e).to_upper(), 1.3, Charte.CREME, Charte.TITRE_EXTRA)
	nom_carte.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	textes.add_child(nom_carte)
	if not str(e.get("ville", "")).is_empty(): textes.add_child(Identite._t(str(e.ville), .85, Charte.GRIS_VERT, Charte.TEXTE))
	# Score.
	var score := _carte("ClubCreeScore")
	droite.add_child(score)
	var ls := HBoxContainer.new()
	ls.add_theme_constant_override("separation", Identite._ri(.6))
	score.add_child(ls)
	ls.add_child(Blason.controle(b, 24 if petit else 30))
	ls.add_child(Identite._t(_sigle(e, b), 1.5, Charte.CREME, Charte.TITRE_EXTRA))
	var marque := PanelContainer.new()
	marque.add_theme_stylebox_override("panel", Identite._boite(FOND_SITU, .4, Color.TRANSPARENT, 1, .6, .15))
	marque.add_child(Identite._t("24 – 17", 1.5, SCORE, Charte.TITRE_EXTRA))
	ls.add_child(marque)
	ls.add_child(Identite._t(ADVERSAIRE_SIGLE, 1.5, Charte.CREME, Charte.TITRE_EXTRA))
	ls.add_child(Blason.controle(ADVERSAIRE, 24 if petit else 30))
	# Tailles réduites : jusqu'à 16 px, comme dans les listes.
	var minis := HBoxContainer.new()
	minis.name = "ClubCreeMinis"
	minis.alignment = BoxContainer.ALIGNMENT_BEGIN
	minis.add_theme_constant_override("separation", Identite._ri(.9))
	droite.add_child(minis)
	for w: int in [64, 40, 24, 16]:
		var m := Blason.controle(b, roundi(w * (.75 if petit else 1.0)))
		m.name = "ClubCreeMini%d" % w
		m.size_flags_vertical = Control.SIZE_SHRINK_END
		minis.add_child(m)
	return bande

static func _carte(id: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.name = id
	p.add_theme_stylebox_override("panel", Identite._boite(FOND_CARTE, .7, Color.TRANSPARENT, 1, .9, .5))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

static func _nom(e: Dictionary) -> String:
	var n := str(e.get("nom", "")).strip_edges()
	return n if not n.is_empty() else str(e.brouillon.get("ruban", ""))

static func _sigle(e: Dictionary, b: Dictionary) -> String:
	var s := str(e.get("sigle", "")).strip_edges()
	return (s if not s.is_empty() else str(b.initiales)).to_upper()

## Maillot simple à cerceaux (c1 / c2, col et poignets c3), blason sur le cœur ; le module des maillots viendra après.
static func _maillot(b: Dictionary, cote: int) -> Texture2D:
	var cle := JSON.stringify([b, cote])
	if _maillots.has(cle): return _maillots[cle]
	var corps := "M104 22C120 34 180 34 196 22L246 40C262 46 270 56 276 72L298 140L250 158L236 120L236 304C200 314 100 314 64 304L64 120L50 158L2 140L24 72C30 56 38 46 54 40Z"
	var cerceaux := ""
	for i in 7: cerceaux += '<rect y="%d" width="300" height="22" fill="%s"/>' % [46 + i * 44, b.c2]
	var poignet := "M2 140L50 158L53.5 148L5.5 130Z"
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="-4 -4 308 324"><defs><clipPath id="m"><path d="%s"/></clipPath>' % [cote, roundi(cote * 324.0 / 308.0), corps]
	svg += '<linearGradient id="o" x1="0" x2="1"><stop offset="0" stop-color="#fff" stop-opacity=".14"/><stop offset=".35" stop-color="#fff" stop-opacity="0"/><stop offset=".7" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity=".26"/></linearGradient></defs>'
	svg += '<path d="M104 22C120 10 180 10 196 22C180 34 120 34 104 22Z" fill="%s"/>' % Blason.melange(b.c1, "#000000", .5)
	svg += '<g clip-path="url(#m)"><rect x="-10" y="-10" width="320" height="340" fill="%s"/>%s<path d="%s" fill="%s"/><g transform="translate(300 0) scale(-1 1)"><path d="%s" fill="%s"/></g><rect x="-10" y="-10" width="320" height="340" fill="url(#o)"/></g>' % [b.c1, cerceaux, poignet, b.c3, poignet, b.c3]
	svg += '<path d="%s" fill="none" stroke="#000" stroke-opacity=".6" stroke-width="2.4"/>' % corps
	svg += '<path d="M104 22C120 34 180 34 196 22L201 30C184 46 116 46 99 30Z" fill="%s"/><path d="M150 42L112 30L124 68Z M150 42L188 30L176 68Z" fill="%s" stroke="#000" stroke-opacity=".35" stroke-width="1.5"/>' % [b.c3, b.c3]
	svg += '<rect x="143" y="42" width="14" height="40" fill="%s"/><circle cx="150" cy="54" r="2.6" fill="%s"/><circle cx="150" cy="70" r="2.6" fill="%s"/></svg>' % [Blason.melange(b.c1, "#000000", .15), b.c3, b.c3]
	var image := Image.new()
	if image.load_svg_from_string(svg, 1.0) != OK: return null
	# Blason sur le cœur, à droite de la patte.
	var ecu := (Blason.texture(b, cote * .2) as ImageTexture)
	if ecu != null:
		var petite := ecu.get_image()
		petite.convert(image.get_format())
		var x := roundi(cote * (196.0 + 4.0) / 308.0 - petite.get_width() / 2.0)
		var y := roundi(cote * (70.0 + 4.0) / 308.0)
		image.blend_rect(petite, Rect2i(Vector2i.ZERO, petite.get_size()), Vector2i(x, y))
	var tex := ImageTexture.create_from_image(image)
	if _maillots.size() > 64: _maillots.erase(_maillots.keys()[0])
	_maillots[cle] = tex
	return tex

# ---------------------------------------------------------------- choix (droite)

static func _formulaire(app: Control, scene: Control, cadre: Control, e: Dictionary) -> void:
	var b: Dictionary = e.brouillon
	var col := VBoxContainer.new()
	col.name = "ClubCreeLignes"
	col.add_theme_constant_override("separation", 0)
	cadre.add_child(col)
	var vignette := Identite._ri(2.6) if U >= 13.0 else Identite._ri(2.75)
	# Forme : chaque forme en plein, contour fin.
	var formes := _rangee(col, "ClubCreeRangForme", "Forme")
	for f: String in Blason.cles(Blason.FORMES):
		var cle := f
		formes.add_child(_vignette(Blason.texture({"forme": f, "partition": "plein", "c1": b.c1, "c2": b.c2, "c3": b.c3, "embleme": "aucun", "inscription": "aucune", "contour": "fin", "etoiles": 0}, vignette - 6),
			b.forme == f, func(): choisir(app, scene, "forme", cle), "ClubCreeForme_" + f, vignette, _libelle(Blason.FORMES, f)))
	_filet(col)
	var parts := _rangee(col, "ClubCreeRangPartition", "Partition")
	for p: String in Blason.cles(Blason.PARTITIONS):
		var cle := p
		parts.add_child(_vignette(Blason.texture({"forme": "classique", "partition": p, "c1": b.c1, "c2": b.c2, "c3": b.c3, "embleme": "aucun", "inscription": "aucune", "contour": "aucun", "etoiles": 0}, vignette - 6),
			b.partition == p, func(): choisir(app, scene, "partition", cle), "ClubCreePartition_" + p, vignette, _libelle(Blason.PARTITIONS, p)))
	_filet(col)
	# Couleurs : trois rangées de 21 teintes.
	var couleurs := _rangee(col, "ClubCreeRangCouleurs", "Couleurs")
	var lignes := VBoxContainer.new()
	lignes.add_theme_constant_override("separation", Identite._ri(.35))
	couleurs.add_child(lignes)
	for k: Array in [["c1", "Fond"], ["c2", "Partition"], ["c3", "Emblème"]]:
		var rang := HBoxContainer.new()
		rang.add_theme_constant_override("separation", Identite._ri(.22))
		lignes.add_child(rang)
		var cle_c: String = k[0]
		var pastille := Panel.new()
		pastille.custom_minimum_size = Vector2(Identite._r(1.0), Identite._r(1.0))
		pastille.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pastille.add_theme_stylebox_override("panel", Identite._boite(Color(str(b[cle_c])), 99, Charte.FILET, 1))
		pastille.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rang.add_child(pastille)
		var nom := Identite._t(str(k[1]).to_upper(), .85, Charte.IVOIRE_2, Charte.TITRE_EXTRA, .04)
		# Jamais sous 14 px : en 1280, « PARTITION » demande plus que ses 5,4 unités.
		var plus_long := Identite._t("PARTITION", .85, Charte.IVOIRE_2, Charte.TITRE_EXTRA, .04)
		nom.custom_minimum_size.x = maxf(Identite._r(5.6), plus_long.get_combined_minimum_size().x + Identite._r(.5))
		plus_long.free()
		rang.add_child(nom)
		for t: Array in Blason.PALETTE:
			var hexa: String = t[1]
			rang.add_child(_teinte(hexa, str(t[0]), str(b[cle_c]) == hexa, func(): choisir(app, scene, cle_c, hexa), "ClubCreeCouleur_%s_%s" % [cle_c, hexa.trim_prefix("#")]))
	_filet(col)
	var emb := _rangee(col, "ClubCreeRangEmbleme", "Emblème")
	for m: String in Blason.cles(Blason.EMBLEMES):
		var cle := m
		var tex: Texture2D = null if m == "aucun" else Blason.texture_embleme(m, "#e7e1d2", "#172423", _sigle(e, b), vignette - 8)
		emb.add_child(_vignette(tex, b.embleme == m, func(): choisir(app, scene, "embleme", cle), "ClubCreeEmbleme_" + m, vignette, _libelle(Blason.EMBLEMES, m)))
	_filet(col)
	# Inscription : cinq choix, puis les trois textes.
	var ins := _rangee(col, "ClubCreeRangInscription", "Inscription")
	var bloc := VBoxContainer.new()
	bloc.add_theme_constant_override("separation", Identite._ri(.5))
	ins.add_child(bloc)
	var pils := HBoxContainer.new()
	pils.add_theme_constant_override("separation", Identite._ri(.4))
	bloc.add_child(pils)
	for i: Array in Blason.INSCRIPTIONS:
		var cle: String = i[0]
		pils.add_child(Identite._pil(str(i[1]), b.inscription == cle, null, func(): choisir(app, scene, "inscription", cle), "ClubCreeInscription_" + cle, "p"))
	var champs := HBoxContainer.new()
	champs.add_theme_constant_override("separation", Identite._ri(.5))
	bloc.add_child(champs)
	for c: Array in [["ruban", "Ruban", 13.0, 24], ["initiales", "Initiales", 4.6, 4], ["annee", "Année", 4.6, 4]]:
		var etiquette := Identite._sur(str(c[1]))
		etiquette.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		champs.add_child(etiquette)
		champs.add_child(_champ(app, scene, str(c[0]), float(c[2]), int(c[3])))
	_filet(col)
	# Contour et étoiles.
	var bas := _rangee(col, "ClubCreeRangContour", "Contour")
	for t: Array in Blason.CONTOURS:
		var cle: String = t[0]
		bas.add_child(Identite._pil(str(t[1]), b.contour == cle, null, func(): choisir(app, scene, "contour", cle), "ClubCreeContour_" + cle, "p"))
	var ecart := Control.new()
	ecart.custom_minimum_size.x = Identite._r(1.6)
	bas.add_child(ecart)
	var etoiles := Identite._sur("Étoiles")
	etoiles.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bas.add_child(etoiles)
	for n in 4:
		var nombre := n
		var actif := int(b.etoiles) == n
		var pil := Identite._pil("—" if n == 0 else "", actif, null, func(): choisir(app, scene, "etoiles", nombre), "ClubCreeEtoiles_%d" % n, "p",
			null if n == 0 else _etoiles(n, Charte.ENCRE if actif else Charte.CREME, Identite._ri(1.0)))
		if n > 0:
			pil.add_theme_constant_override("icon_max_width", 0)
			pil.add_theme_constant_override("h_separation", 0)
		pil.accessibility_name = "%d étoile%s" % [n, "s" if n > 1 else ""] if n > 0 else "Sans étoile"
		bas.add_child(pil)

## Ligne du formulaire : surtitre à gauche (colonne fixe), contenu à droite ; les lignes se partagent la hauteur.
static func _rangee(col: VBoxContainer, id: String, titre: String) -> HBoxContainer:
	var ligne := HBoxContainer.new()
	ligne.name = id
	ligne.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ligne.add_theme_constant_override("separation", Identite._ri(.5))
	col.add_child(ligne)
	var t := Identite._sur(titre)
	t.custom_minimum_size.x = Identite._r(7.2)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(t)
	var contenu := HBoxContainer.new()
	contenu.add_theme_constant_override("separation", Identite._ri(.32))
	contenu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contenu.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(contenu)
	return contenu

static func _filet(col: VBoxContainer) -> void:
	var f := ColorRect.new()
	f.color = Color(Charte.CREME, .07)
	f.custom_minimum_size.y = 1
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(f)

static func _libelle(liste: Array, cle: String) -> String:
	for x: Array in liste:
		if x[0] == cle: return str(x[1])
	return cle

## Vignette carrée (forme, partition, emblème) : un clic choisit ; cadre doré une fois choisie.
static func _vignette(tex: Texture2D, actif: bool, action: Callable, id: String, cote: int, libelle: String) -> Button:
	var b := Button.new()
	b.name = id
	b.custom_minimum_size = Vector2(cote, cote)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = libelle
	b.accessibility_name = libelle
	var fond := Charte.PANNEAU_2
	for look in ["normal", "hover", "pressed", "hover_pressed"]:
		var f: Color = fond.lerp(Charte.CREME, .1) if look == "hover" and not actif else fond
		b.add_theme_stylebox_override(look, Identite._boite(f, .45, Charte.OR if actif else Charte.FILET, 2 if actif else 1))
	b.add_theme_stylebox_override("focus", Identite._boite(Color.TRANSPARENT, .45, Charte.OR, 2))
	b.set_meta("choisi", actif)
	if tex != null:
		var r := TextureRect.new()
		r.texture = tex
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for cote_m in [SIDE_LEFT, SIDE_TOP]: r.set_offset(cote_m, 3)
		for cote_m in [SIDE_RIGHT, SIDE_BOTTOM]: r.set_offset(cote_m, -3)
		b.add_child(r)
	else:
		b.text = "—"
		b.add_theme_font_override("font", Charte.TITRE_EXTRA)
		b.add_theme_font_size_override("font_size", Identite._fs(1.0))
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(k, Charte.CREME)
	b.pressed.connect(action)
	return b

## Teinte de la palette : un clic choisit ; cadre doré une fois choisie.
static func _teinte(hexa: String, nom: String, actif: bool, action: Callable, id: String) -> Button:
	var b := Button.new()
	b.name = id
	var cote := Identite._r(1.62)
	b.custom_minimum_size = Vector2(cote, cote)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = nom
	b.accessibility_name = nom
	var c := Color(hexa)
	for look in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(look, Identite._boite(c, .3, Charte.OR if actif else (Charte.CREME if look == "hover" else Color(0, 0, 0, .35)), 2 if actif or look == "hover" else 1))
	b.add_theme_stylebox_override("focus", Identite._boite(Color.TRANSPARENT, .3, Charte.OR, 2))
	b.set_meta("choisi", actif)
	b.pressed.connect(action)
	return b

## Champ de texte du ruban, des initiales ou de l'année : l'aperçu suit la frappe, le formulaire ne bouge pas.
static func _champ(app: Control, scene: Control, cle: String, largeur: float, longueur: int) -> LineEdit:
	var e := etat(app)
	var champ := LineEdit.new()
	champ.name = "ClubCreeChamp_" + cle
	champ.text = str(e.brouillon.get(cle, ""))
	champ.max_length = longueur
	var taille := Identite._fs(1.15)
	champ.add_theme_font_override("font", Identite._police(Charte.TEXTE, 0, taille, 600))
	champ.add_theme_font_size_override("font_size", taille)
	champ.custom_minimum_size = Vector2(Identite._r(largeur), Identite._r(2.4))
	champ.accessibility_name = {"ruban": "Ruban", "initiales": "Initiales", "annee": "Année"}.get(cle, cle)
	Identite._style_champ(champ, true)
	champ.text_changed.connect(func(texte: String):
		var f := etat(app)
		f.brouillon[cle] = texte
		var ok := cle != "annee" or texte.is_empty() or texte.is_valid_int()
		Identite._style_champ(champ, ok)
		_poser_apercu(app, scene, f)
		var go := scene.find_child("ClubCreeValider", true, false) as Button
		if go != null:
			go.disabled = valide(f)
			go.text = ("Blason validé  ✓" if go.disabled else "Valider le blason  →").to_upper())
	return champ

## Étoiles de la pilule (1 à 3), dessinées.
static func _etoiles(n: int, couleur: Color, hauteur: int) -> Texture2D:
	var s := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d 24">' % [hauteur * n + roundi(hauteur * .15 * (n - 1)), hauteur, 24 * n + 4 * (n - 1)]
	for i in n: s += '<polygon points="%s" fill="#%s"/>' % [Blason._etoile(12 + i * 28, 12.5, 12, 5), couleur.to_html(false)]
	s += "</svg>"
	var image := Image.new()
	if image.load_svg_from_string(s, 1.0) != OK: return null
	return ImageTexture.create_from_image(image)
