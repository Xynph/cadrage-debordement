extends RefCounted
## Onglet « Maillots » de « Ton club » (Créer mon club, lot 6 ; maquette validée captures/personnalisation-20261207/
## maillots.png, maillots-1280.png, maillots.html), dans la DA de l'onglet Blason (creation_blason.gd, qui garde le titre,
## les onglets et le fond) : à gauche Domicile / Extérieur / Alternatif, l'écart domicile / extérieur, le maillot de face
## et de dos, le short et les chaussettes ; à droite motif, couleurs, col, manches, short, chaussettes, blason et dos.
## Un clic choisit ; « Copier le domicile » et « Au hasard » agissent sur le jeu affiché ; « Annuler » revient aux derniers
## maillots validés ; « Valider les maillots » les enregistre.
## État dans app.management_ui["club_cree"] (partagé avec l'onglet Blason) : `maillots` validés (contrat « club créé » :
## domicile, exterieur, alternatif, nomDos, numero), `brouillon_maillots` en cours, `jeu` affiché.
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const Identite = preload("res://ui/immersive08/creation_identite.gd")
const Blason = preload("res://ui/blason.gd")
const Maillot = preload("res://ui/maillot.gd")

## Fond de l'aperçu (dégradé en halo) et des lignes alternées (maquette).
const FOND_HALO := [Color("24403c"), Color("122121"), Color("0b1415")]
const FOND_LIGNE := Color("122021")
const FOND_JEU := Color("132120")
const FOND_JEU_CHOISI := Color("262414")
const ECARTS := {"fort": ["Fort", Color("4fc07a")], "moyen": ["Moyen", Color("e8c23a")], "faible": ["Faible", Color("e5574a")]}
const MOT_GABI := "Ça, ça se vendra en boutique."
const LIGNES := ["Motif", "Couleurs", "Col", "Manches", "Short", "Chaussettes", "Blason", "Dos"]

# ================================================================ état

static func _blason_ecran() -> GDScript:
	return load("res://ui/immersive08/creation_blason.gd")

static func etat(app: Control) -> Dictionary:
	var e: Dictionary = _blason_ecran().etat(app)
	if not str(e.get("jeu", "")) in Blason.cles(Maillot.JEUX): e.jeu = "domicile"
	return e

## Blason porté : le blason validé, sinon celui en cours sur l'onglet Blason.
static func blason(e: Dictionary) -> Dictionary:
	return Blason.normaliser(e.blason if e.get("blason") is Dictionary else e.brouillon)

## Premiers maillots proposés, aux couleurs du club.
static func depart(e: Dictionary) -> Dictionary:
	var b := blason(e)
	var a := Blason._couleur(e.get("color"), b.c1)
	var s := Blason._couleur(e.get("color2"), b.c2)
	var ext: String = Maillot.BLANC if Blason.contraste(a, Maillot.BLANC) >= 2.5 else Maillot.NOIR
	var alt := Maillot.NOIR
	for t: String in [Maillot.NOIR, "#d9a52b", "#5aa9e6", "#c8202f"]:
		if not Maillot.confondus([Color(t)], [Color(a), Color(ext)]):
			alt = t
			break
	return Maillot.normaliser_jeux({
		"domicile": {"motif": "cerceaux", "c1": a, "c2": s, "c3": b.c3, "col": "polo", "manches": "corps", "short": "c3", "chaussettes": "cerclees", "blason": "coeur"},
		"exterieur": {"motif": "chevron", "c1": ext, "c2": a, "c3": s, "col": "rond", "manches": "corps", "short": "c1", "chaussettes": "revers", "blason": "coeur"},
		"alternatif": {"motif": "echarpe", "c1": alt, "c2": s, "c3": "#d9a52b" if alt != "#d9a52b" else Maillot.NOIR, "col": "v", "manches": "corps", "short": "c1", "chaussettes": "bicolores", "blason": "coeur"},
		"numero": 10})

## Les maillots montrés : en cours, sinon validés, sinon ceux de départ (qui suivent le blason).
static func jeux(e: Dictionary) -> Dictionary:
	if e.get("brouillon_maillots") is Dictionary: return e.brouillon_maillots
	if e.get("maillots") is Dictionary: return Maillot.normaliser_jeux(e.maillots)
	return depart(e)

static func valide(e: Dictionary) -> bool:
	return e.get("maillots") is Dictionary and Maillot.normaliser_jeux(e.maillots) == jeux(e)

static func _garder(e: Dictionary, j: Dictionary) -> void:
	e.brouillon_maillots = Maillot.normaliser_jeux(j)

## Change un réglage du jeu affiché.
static func choisir(app: Control, scene: Control, cle: String, valeur: String) -> void:
	var e := etat(app)
	var j := jeux(e).duplicate(true)
	j[e.jeu][cle] = valeur
	_garder(e, j)
	_rafraichir(app, scene)

static func montrer(app: Control, scene: Control, jeu: String) -> void:
	etat(app).jeu = jeu
	_rafraichir(app, scene)

static func numero(app: Control, scene: Control, pas: int) -> void:
	var e := etat(app)
	var j := jeux(e).duplicate(true)
	j.numero = clampi(int(j.numero) + pas, 1, Maillot.NUMERO_MAX)
	_garder(e, j)
	_rafraichir(app, scene)

static func copier_domicile(app: Control, scene: Control) -> void:
	var e := etat(app)
	if e.jeu == "domicile": return
	var j := jeux(e).duplicate(true)
	j[e.jeu] = (j.domicile as Dictionary).duplicate()
	_garder(e, j)
	_rafraichir(app, scene)

## Tirage lisible sur le jeu affiché : motif, couleurs (corps et motif contrastés), col, manches, chaussettes.
static func au_hasard(app: Control, scene: Control) -> void:
	var e := etat(app)
	var j := jeux(e).duplicate(true)
	var p: Array = Blason.PALETTE.map(func(x: Array) -> String: return str(x[1]))
	var k: Dictionary = j[e.jeu]
	k.motif = Blason.cles(Maillot.MOTIFS).pick_random()
	k.c1 = p.pick_random()
	k.c2 = p.pick_random()
	while Blason.contraste(k.c1, k.c2) < 1.6: k.c2 = p.pick_random()
	k.c3 = p.pick_random()
	while k.c3 == k.c1: k.c3 = p.pick_random()
	k.col = Blason.cles(Maillot.COLS).pick_random()
	k.manches = ["corps", "corps", "c2", "c3"].pick_random()
	k.chaussettes = Blason.cles(Maillot.CHAUSSETTES).pick_random()
	_garder(e, j)
	_rafraichir(app, scene)

static func annuler(app: Control, scene: Control) -> void:
	etat(app).erase("brouillon_maillots")
	_rafraichir(app, scene)

static func valider(app: Control, scene: Control) -> void:
	var e := etat(app)
	e.maillots = Maillot.normaliser_jeux(jeux(e))
	e.erase("brouillon_maillots")
	_rafraichir(app, scene)

## Écart domicile / extérieur, en un mot : faible quand les deux tenues se confondent sur le terrain.
static func ecart(j: Dictionary) -> String:
	var contraste := Blason.contraste(j.domicile.c1, j.exterieur.c1)
	if contraste <= 2.5 or Maillot.confondus(Maillot.dominantes(j.domicile), Maillot.dominantes(j.exterieur)): return "faible"
	return "fort" if contraste > 6.0 else "moyen"

static func _rafraichir(app: Control, scene: Control) -> void:
	_blason_ecran()._rafraichir(app, scene)

# ================================================================ écran

## Contenu de l'onglet, posé sur la scène de « Ton club » (titre, onglets et fond déjà là).
static func remplir(app: Control, scene: Control) -> void:
	var e := etat(app)
	var haut := HBoxContainer.new()
	haut.name = "ClubCreeActions"
	haut.add_theme_constant_override("separation", Identite._ri(.8))
	var copie := Identite._pil("Copier le domicile", false, null, func(): copier_domicile(app, scene), "ClubCreeCopier", "p")
	copie.disabled = e.jeu == "domicile"
	copie.modulate.a = .45 if copie.disabled else 1.0
	haut.add_child(copie)
	haut.add_child(Identite._pil("Au hasard", false, null, func(): au_hasard(app, scene), "ClubCreeHasard", "p", Identite._icone(Identite.TRACE_DE, Charte.CREME, Identite._ri(1.3))))
	Identite._poser(scene, haut, 62, 3.1, 55.5, 2.6, "droite")
	_poser_apercu(app, scene, e)
	var choix := _masque("ClubCreeChoix", Color(Charte.PANNEAU, .93))
	Identite._poser(scene, choix, 62, 7, 55.5, 46.5)
	_formulaire(app, scene, choix, e)
	Identite._poser(scene, _gabi(), 2.5, 54.4, 44, 3.6, "gauche")
	var pied := HBoxContainer.new()
	pied.name = "ClubCreePied"
	pied.alignment = BoxContainer.ALIGNMENT_END
	pied.add_theme_constant_override("separation", Identite._ri(1.0))
	var annule := Identite._retour("Annuler", func(): annuler(app, scene), "ClubCreeAnnuler")
	annule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pied.add_child(annule)
	var fait := valide(e)
	pied.add_child(Identite._bouton_or("Maillots validés  ✓" if fait else "Valider les maillots  →", func(): valider(app, scene), "ClubCreeValider", not fait))
	Identite._poser(scene, pied, 50, 54.4, 67.5, 3.6, "droite")

## Panneau arrondi qui découpe son contenu (halo, lignes alternées).
static func _masque(id: String, fond: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.name = id
	p.add_theme_stylebox_override("panel", Identite._boite(fond, 1.125))
	p.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	return p

static func _gabi() -> Control:
	var ligne := HBoxContainer.new()
	ligne.name = "ClubCreeGabi"
	ligne.add_theme_constant_override("separation", Identite._ri(.2))
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var canvas: GDScript = load("res://ui/immersive08/creation_canvas.gd")
	var medaillon: Control = canvas.Medaillon.new()
	medaillon.custom_minimum_size = Vector2(Identite._r(3.5), Identite._r(3.5))
	medaillon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_child(medaillon)
	var visage: TextureRect = canvas.PORTRAIT.new()
	medaillon.disc.add_child(visage)
	visage.set_context("territoire")
	var bulle := PanelContainer.new()
	bulle.add_theme_stylebox_override("panel", Identite._boite(Charte.CREME, .7, Color.TRANSPARENT, 1, 1.0, .5))
	bulle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bulle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mot := Identite._t(MOT_GABI, .95, Charte.ENCRE, Identite._police(Charte.TEXTE, 0, Identite._fs(.95), 600))
	mot.name = "ClubCreeGabiMot"
	bulle.add_child(mot)
	var pointe := Pointe.new()
	pointe.custom_minimum_size = Vector2(Identite._r(.8), Identite._r(1.2))
	pointe.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pointe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var corps := HBoxContainer.new()
	corps.add_theme_constant_override("separation", 0)
	corps.add_child(pointe)
	corps.add_child(bulle)
	ligne.add_child(corps)
	return ligne

## Pointe de la bulle, tournée vers le médaillon.
class Pointe extends Control:
	func _draw() -> void:
		draw_colored_polygon(PackedVector2Array([Vector2(0, size.y * .5), Vector2(size.x + 1, 0), Vector2(size.x + 1, size.y)]), Charte.CREME)

# ---------------------------------------------------------------- aperçu (gauche)

static func _poser_apercu(app: Control, scene: Control, e: Dictionary) -> void:
	var ancien := scene.get_node_or_null("ClubCreeApercu")
	if ancien != null:
		scene.remove_child(ancien)
		ancien.queue_free()
	var cadre := _masque("ClubCreeApercu", FOND_HALO[2])
	Identite._poser(scene, cadre, 2.5, 7, 58, 46.5)
	var halo := TextureRect.new()
	var degrade := Gradient.new()
	degrade.offsets = PackedFloat32Array([0.0, .55, 1.0])
	degrade.colors = PackedColorArray(FOND_HALO)
	var tex := GradientTexture2D.new()
	tex.gradient = degrade
	tex.width = 256
	tex.height = 256
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(.5, .38)
	tex.fill_to = Vector2(1.05, .75)
	halo.texture = tex
	halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(halo)
	var marge := MarginContainer.new()
	for cote in ["left", "right"]: marge.add_theme_constant_override("margin_" + cote, Identite._ri(1.1))
	marge.add_theme_constant_override("margin_top", Identite._ri(.9))
	marge.add_theme_constant_override("margin_bottom", Identite._ri(1.1))
	cadre.add_child(marge)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", Identite._ri(.8))
	marge.add_child(col)
	var j := jeux(e)
	var ecu := blason(e)
	var k: Dictionary = j[e.jeu]
	var rangee := HBoxContainer.new()
	rangee.name = "ClubCreeJeux"
	rangee.add_theme_constant_override("separation", Identite._ri(.55))
	col.add_child(rangee)
	for jeu: Array in Maillot.JEUX:
		rangee.add_child(_jeu(app, scene, str(jeu[0]), str(jeu[1]), j[jeu[0]], ecu, e.jeu == jeu[0]))
	var ressort := Control.new()
	ressort.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rangee.add_child(ressort)
	rangee.add_child(_ecart(j))
	var vues := HBoxContainer.new()
	vues.name = "ClubCreeVues"
	vues.add_theme_constant_override("separation", Identite._ri(2.0))
	vues.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(vues)
	var largeur := Identite._ri(26.0)
	var face := Maillot.controle(Maillot.texture(k, largeur, ecu))
	face.name = "ClubCreeMaillotFace"
	var dos := Maillot.controle(Maillot.texture(k, largeur, null, true, int(j.numero), str(j.nomDos)))
	dos.name = "ClubCreeMaillotDos"
	for v: TextureRect in [face, dos]:
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vues.add_child(v)
	var bas := HBoxContainer.new()
	bas.name = "ClubCreeBas"
	bas.alignment = BoxContainer.ALIGNMENT_CENTER
	bas.add_theme_constant_override("separation", Identite._ri(3.0))
	col.add_child(bas)
	var short := Maillot.controle(Maillot.texture_short(k, Identite._ri(10.6)), Vector2(Identite._r(10.6), Identite._r(6.4)))
	short.name = "ClubCreeShort"
	short.size_flags_vertical = Control.SIZE_SHRINK_END
	bas.add_child(short)
	var chaussettes := Maillot.controle(Maillot.texture_chaussettes(k, Identite._ri(8.2)), Vector2(Identite._r(8.2), Identite._r(6.5)))
	chaussettes.name = "ClubCreeChaussettes"
	chaussettes.size_flags_vertical = Control.SIZE_SHRINK_END
	bas.add_child(chaussettes)

## Bouton d'un jeu : petit maillot, nom, motif (le motif disparaît en petit écran).
static func _jeu(app: Control, scene: Control, cle: String, nom: String, k: Dictionary, ecu: Dictionary, actif: bool) -> Button:
	var b := Button.new()
	b.name = "ClubCreeJeu_" + cle
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.accessibility_name = nom
	b.set_meta("choisi", actif)
	for look in ["normal", "hover", "pressed", "hover_pressed"]:
		var fond: Color = FOND_JEU_CHOISI if actif else (FOND_JEU.lerp(Charte.CREME, .08) if look == "hover" else FOND_JEU)
		b.add_theme_stylebox_override(look, Identite._boite(fond, .7, Charte.OR if actif else Charte.FILET, 2 if actif else 1))
	b.add_theme_stylebox_override("focus", Identite._boite(Color.TRANSPARENT, .7, Charte.OR, 2))
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", Identite._ri(.6))
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cote := Identite._r(2.8)
	ligne.add_child(Maillot.controle(Maillot.texture(k, Identite._ri(2.8), ecu), Vector2(cote, cote)))
	var textes := VBoxContainer.new()
	textes.add_theme_constant_override("separation", 0)
	textes.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	textes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	textes.add_child(Identite._t(nom.to_upper(), 1.15, Charte.CREME, Charte.TITRE_EXTRA))
	if Identite.U >= 13.0: textes.add_child(Identite._t(Maillot.libelle(Maillot.MOTIFS, str(k.motif)).to_upper(), .8, Charte.GRIS_VERT, Charte.TITRE_GRAS, .04))
	ligne.add_child(textes)
	b.add_child(ligne)
	# Un bouton ne suit pas la taille de ses enfants : il est tenu à celle de sa ligne.
	var marge := Vector2(Identite._r(.8), Identite._r(.35))
	var tenir := func() -> void:
		var minimum := ligne.get_combined_minimum_size()
		b.custom_minimum_size = minimum + marge * 2.0 + Vector2(Identite._r(.3), 0)
		ligne.position = marge
		ligne.size = minimum
	ligne.minimum_size_changed.connect(tenir)
	ligne.ready.connect(tenir)
	tenir.call()
	b.pressed.connect(func(): montrer(app, scene, cle))
	return b

static func _ecart(j: Dictionary) -> Control:
	var ligne := HBoxContainer.new()
	ligne.name = "ClubCreeEcart"
	ligne.add_theme_constant_override("separation", Identite._ri(.5))
	ligne.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var etiquette := Identite._sur("Écart dom. / ext.")
	etiquette.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(etiquette)
	var valeur: Array = ECARTS[ecart(j)]
	var pil := PanelContainer.new()
	pil.name = "ClubCreeEcartValeur"
	pil.add_theme_stylebox_override("panel", Identite._boite(valeur[1], 99, Color.TRANSPARENT, 1, .9, .3))
	pil.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var mot := Identite._t(str(valeur[0]).to_upper(), .98, Charte.ENCRE, Charte.TITRE_EXTRA, .03)
	mot.name = "ClubCreeEcartMot"
	pil.add_child(mot)
	ligne.add_child(pil)
	return ligne

# ---------------------------------------------------------------- choix (droite)

static func _formulaire(app: Control, scene: Control, cadre: Control, e: Dictionary) -> void:
	var j := jeux(e)
	var k: Dictionary = j[e.jeu]
	var col := VBoxContainer.new()
	col.name = "ClubCreeLignes"
	col.add_theme_constant_override("separation", 0)
	cadre.add_child(col)
	# Colonne des intitulés : la même pour toutes les lignes, jamais plus étroite que le plus long.
	var large := Identite._r(7.0)
	for titre: String in LIGNES:
		var essai := Identite._sur(titre)
		large = maxf(large, essai.get_combined_minimum_size().x + Identite._r(.4))
		essai.free()
	var motifs: Control = _ligne(col, "Motif", large, 1.7 if Identite.U < 13.0 else 1.4)
	var vignette := Identite._ri(2.7)
	# Petit écran : vignettes plus grandes sur deux rangées (maquette 1280).
	if Identite.U < 13.0:
		vignette = Identite._ri(3.2)
		var grille := GridContainer.new()
		grille.columns = 11
		for sens in ["h_separation", "v_separation"]: grille.add_theme_constant_override(sens, Identite._ri(.3))
		motifs.add_child(grille)
		motifs = grille
	for m: String in Blason.cles(Maillot.MOTIFS):
		var cle := m
		var apercu := k.duplicate()
		apercu.motif = m
		apercu.col = "rond"
		motifs.add_child(_blason_ecran()._vignette(Maillot.texture(apercu, vignette - 6), k.motif == m, func(): choisir(app, scene, "motif", cle), "ClubCreeMotif_" + m, vignette, Maillot.libelle(Maillot.MOTIFS, m)))
	var couleurs := _ligne(col, "Couleurs", large, 1.4)
	var lignes := VBoxContainer.new()
	lignes.add_theme_constant_override("separation", Identite._ri(.35))
	couleurs.add_child(lignes)
	var plus_long := Identite._t("CORPS", .85, Charte.IVOIRE_2, Charte.TITRE_EXTRA, .04)
	var largeur_nom := maxf(Identite._r(4.2), plus_long.get_combined_minimum_size().x + Identite._r(.5))
	plus_long.free()
	for c: Array in [["c1", "Corps"], ["c2", "Motif"], ["c3", "Col"]]:
		var rang := HBoxContainer.new()
		rang.add_theme_constant_override("separation", Identite._ri(.2))
		lignes.add_child(rang)
		var cle_c: String = c[0]
		var pastille := Panel.new()
		pastille.custom_minimum_size = Vector2(Identite._r(1.0), Identite._r(1.0))
		pastille.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pastille.add_theme_stylebox_override("panel", Identite._boite(Color(str(k[cle_c])), 99, Charte.FILET, 1))
		pastille.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rang.add_child(pastille)
		var nom := Identite._t(str(c[1]).to_upper(), .85, Charte.IVOIRE_2, Charte.TITRE_EXTRA, .04)
		nom.custom_minimum_size.x = largeur_nom
		rang.add_child(nom)
		for t: Array in Blason.PALETTE:
			var hexa: String = t[1]
			var puce: Button = _blason_ecran()._teinte(hexa, str(t[0]), str(k[cle_c]) == hexa, func(): choisir(app, scene, cle_c, hexa), "ClubCreeCouleur_%s_%s" % [cle_c, hexa.trim_prefix("#")])
			puce.custom_minimum_size = Vector2(Identite._r(1.5), Identite._r(1.5))
			# Filet clair : le noir et le marine restent visibles sur le panneau (maquette).
			if str(k[cle_c]) != hexa: puce.add_theme_stylebox_override("normal", Identite._boite(Color(hexa), .3, Color(1, 1, 1, .18), 1))
			rang.add_child(puce)
	_pils(app, scene, _ligne(col, "Col", large), "col", Maillot.COLS, k, "ClubCreeCol_")
	_pils(app, scene, _ligne(col, "Manches", large), "manches", Maillot.MANCHES, k, "ClubCreeManches_")
	var shorts := _ligne(col, "Short", large)
	for s: Array in Maillot.SHORTS:
		var cle: String = s[0]
		var essai := k.duplicate()
		essai.short = cle
		var pil := Identite._pil(str(s[1]), k.short == cle, null, func(): choisir(app, scene, "short", cle), "ClubCreeShort_" + cle, "p", _rond(Maillot.couleur_short(essai), Identite._ri(.95)))
		pil.add_theme_constant_override("icon_max_width", 0)
		shorts.add_child(pil)
	_pils(app, scene, _ligne(col, "Chaussettes", large), "chaussettes", Maillot.CHAUSSETTES, k, "ClubCreeChaussettes_")
	_pils(app, scene, _ligne(col, "Blason", large), "blason", Maillot.POSITIONS, k, "ClubCreeBlason_")
	var dos := _ligne(col, "Dos", large)
	dos.add_child(_champ_nom(app, scene, str(j.nomDos)))
	var ecart_pas := Control.new()
	ecart_pas.custom_minimum_size.x = Identite._r(.6)
	dos.add_child(ecart_pas)
	dos.add_child(_pas(app, scene, int(j.numero)))

static func _pils(app: Control, scene: Control, ligne: HBoxContainer, cle: String, liste: Array, k: Dictionary, prefixe: String) -> void:
	for x: Array in liste:
		var valeur: String = x[0]
		ligne.add_child(Identite._pil(str(x[1]), k[cle] == valeur, null, func(): choisir(app, scene, cle, valeur), prefixe + valeur, "p"))

## Ligne du formulaire, une sur deux teintée : intitulé à gauche, choix à droite ; rend la rangée des choix.
static func _ligne(col: VBoxContainer, titre: String, large: float, poids := 1.0) -> HBoxContainer:
	var fond := PanelContainer.new()
	fond.name = "ClubCreeRang" + titre
	var boite := Identite._boite(FOND_LIGNE if col.get_child_count() % 2 == 0 else Color.TRANSPARENT, 0, Color.TRANSPARENT, 1, 1.1, 0)
	boite.border_color = Color(Charte.CREME, .07)
	boite.border_width_bottom = 1
	fond.add_theme_stylebox_override("panel", boite)
	fond.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fond.size_flags_stretch_ratio = poids
	col.add_child(fond)
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", Identite._ri(.5))
	fond.add_child(ligne)
	var t := Identite._sur(titre)
	t.custom_minimum_size.x = large
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(t)
	var contenu := HBoxContainer.new()
	contenu.add_theme_constant_override("separation", Identite._ri(.32))
	contenu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contenu.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(contenu)
	return contenu

static func _rond(couleur: String, cote: int) -> Texture2D:
	var image := Image.new()
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 24 24"><circle cx="12" cy="12" r="10.5" fill="%s" stroke="#808080" stroke-opacity=".7" stroke-width="2"/></svg>' % [cote, cote, couleur]
	if image.load_svg_from_string(svg, 1.0) != OK: return null
	return ImageTexture.create_from_image(image)

## Nom au dos : le maillot suit la frappe, le formulaire ne bouge pas.
static func _champ_nom(app: Control, scene: Control, texte: String) -> LineEdit:
	var champ := LineEdit.new()
	champ.name = "ClubCreeNomDos"
	champ.text = texte
	champ.placeholder_text = "Nom au dos"
	champ.max_length = Maillot.NOM_DOS_MAX
	var taille := Identite._fs(1.15)
	champ.add_theme_font_override("font", Identite._police(Charte.TEXTE, 0, taille, 600))
	champ.add_theme_font_size_override("font_size", taille)
	champ.custom_minimum_size = Vector2(Identite._r(13.0), Identite._r(2.5))
	champ.accessibility_name = "Nom au dos"
	Identite._style_champ(champ, true)
	champ.text_changed.connect(func(saisi: String):
		var propre := Maillot.nom_dos(saisi)
		if propre != saisi:
			var colonne := champ.caret_column
			champ.text = propre
			champ.caret_column = mini(colonne, propre.length())
		var e := etat(app)
		var j := jeux(e).duplicate(true)
		j.nomDos = propre
		_garder(e, j)
		_poser_apercu(app, scene, e)
		var go := scene.find_child("ClubCreeValider", true, false) as Button
		if go != null:
			go.disabled = valide(e)
			go.text = ("Maillots validés  ✓" if go.disabled else "Valider les maillots  →").to_upper())
	return champ

## Numéro au dos, de 1 à 23 : − numéro +.
static func _pas(app: Control, scene: Control, valeur: int) -> Control:
	var cadre := PanelContainer.new()
	cadre.name = "ClubCreeNumero"
	cadre.add_theme_stylebox_override("panel", Identite._boite(Charte.PANNEAU_2, .45, Charte.FILET, 1))
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", 0)
	cadre.add_child(ligne)
	var chiffre := Identite._t(str(valeur), 1.35, Charte.CREME, Charte.TITRE_EXTRA)
	chiffre.name = "ClubCreeNumeroValeur"
	chiffre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chiffre.custom_minimum_size.x = Identite._r(3.4)
	for sens: Array in [["−", -1, "ClubCreeNumeroMoins", "Numéro précédent", 1], ["+", 1, "ClubCreeNumeroPlus", "Numéro suivant", Maillot.NUMERO_MAX]]:
		var b := Button.new()
		b.name = str(sens[2])
		b.text = str(sens[0])
		b.accessibility_name = str(sens[3])
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.disabled = valeur == int(sens[4])
		b.custom_minimum_size = Vector2(Identite._r(2.6), Identite._r(2.4))
		b.add_theme_font_override("font", Charte.TITRE_EXTRA)
		b.add_theme_font_size_override("font_size", Identite._fs(1.3))
		for look in ["normal", "hover", "pressed", "disabled"]:
			b.add_theme_stylebox_override(look, Identite._boite(Charte.PANNEAU_3 if look == "hover" else Charte.PANNEAU_2, .45))
		b.add_theme_stylebox_override("focus", Identite._boite(Color.TRANSPARENT, .45, Charte.OR, 2))
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(c, Charte.CREME)
		b.add_theme_color_override("font_disabled_color", Charte.IVOIRE_3)
		var pas: int = sens[1]
		b.pressed.connect(func(): numero(app, scene, pas))
		ligne.add_child(b)
		if pas < 0: ligne.add_child(chiffre)
	return cadre
