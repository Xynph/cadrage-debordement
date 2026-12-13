extends RefCounted
## Onglet « Les quatre zones » (maquette A) : le terrain est l'écran. Quatre bandes de ton en-but (gauche) au leur
## (droite), la forme de l'attaque dessinée, une pastille Attaque et Défense par bande (liste sous la pastille) ; en bas,
## les palettes du plan principal (un clic choisit : `set_tactics`, même commande que les Consignes).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Rules = preload("res://ui/playbook_view.gd")
const Styles = preload("res://ui/immersive08/playbook_styles.gd")
const G = preload("res://ui/game_skin.gd")
const IdentiteClub = preload("res://ui/contextual/rooms/room_identity.gd")

const LARGEUR := 2248.0
## Palettes sous le terrain ; le terrain prend le reste de la hauteur de l'onglet.
const PALETTE_H := 180.0
const ECART := 16.0
## Bords des quatre bandes (part de la largeur), les 4 % de chaque côté étant les en-buts.
const BORDS := [.04, .26, .50, .74, .96]
const FOND_SOMBRE := Color("0b1517")
const GAZON_1 := Color("23663f")
const GAZON_2 := Color("1e5a37")

class Gazon extends Control:
	func _draw() -> void:
		var bande := size.x / 32.0
		for i in 32:
			draw_rect(Rect2(i * bande, 0, bande + 1.0, size.y), GAZON_1 if i % 2 == 0 else GAZON_2)
		for x: float in [0.0, .96]:
			draw_rect(Rect2(size.x * x, 0, size.x * .04, size.y), Color(FOND_SOMBRE, .35))

## Lignes du terrain et liseré aux couleurs des deux clubs, par-dessus les bandes.
class Lignes extends Control:
	var nous := Color.WHITE
	var eux := Color.WHITE

	func _draw() -> void:
		var craie := Color("dce7cb", .55)
		var epais := maxf(1.0, C.density * 2.6)
		for i in BORDS.size():
			var x: float = size.x * BORDS[i]
			if i == 1 or i == 3: draw_dashed_line(Vector2(x, 0), Vector2(x, size.y), Color(craie, .4), epais, C.px(14))
			else: draw_line(Vector2(x, 0), Vector2(x, size.y), craie, epais)
		var haut := float(C.px(7))
		var gauche: float = size.x * BORDS[0]
		var droite: float = size.x * BORDS[4]
		draw_polygon(PackedVector2Array([Vector2(gauche, size.y - haut), Vector2(droite, size.y - haut), Vector2(droite, size.y), Vector2(gauche, size.y)]),
			PackedColorArray([nous, eux, eux, nous]))

## Une bande : voile de la couleur du style d'attaque et la forme du jeu (repère 200 × 120 de la maquette).
class Bande extends Control:
	var style := "equilibre"
	var teinte := Color.WHITE

	const FLECHES := {
		"equilibre": [[Vector2(30, 60), Vector2(150, 60)], [Vector2(30, 60), Vector2(150, 22)]],
		"large": [[Vector2(30, 60), Vector2(165, 14)], [Vector2(30, 60), Vector2(165, 106)], [Vector2(30, 60), Vector2(145, 60)]],
		"conquete": [[Vector2(30, 60), Vector2(135, 60)], [Vector2(30, 34), Vector2(130, 48)], [Vector2(30, 86), Vector2(130, 72)]],
	}

	func _draw() -> void:
		var haut := Color(teinte, .55)
		var milieu := Color(teinte, .16)
		var rien := Color(teinte, 0.0)
		for tranche: Array in [[0.0, .30, haut, milieu], [.30, .55, milieu, rien]]:
			var y0: float = size.y * tranche[0]
			var y1: float = size.y * tranche[1]
			draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(size.x, y0), Vector2(size.x, y1), Vector2(0, y1)]),
				PackedColorArray([tranche[2], tranche[2], tranche[3], tranche[3]]))
		draw_rect(Rect2(0, 0, size.x, C.px(8)), teinte)
		var zone := Rect2(size.x * .08, size.y * .15, size.x * .84, size.y * .42)
		var k := minf(zone.size.x / 200.0, zone.size.y / 120.0)
		var origine := zone.position + (zone.size - Vector2(200, 120) * k) / 2.0
		draw_set_transform(origine, 0.0, Vector2(k, k))
		if style == "occupation": _arc()
		else:
			for fleche: Array in FLECHES.get(style, FLECHES.equilibre):
				_trait(fleche[0], fleche[1])
				_pointe(fleche[1], (fleche[1] - fleche[0]).normalized())
		draw_circle(Vector2(30, 60), 9.0, Color("f2ecdc"), true, -1.0, true)

	func _trait(a: Vector2, b: Vector2) -> void:
		draw_line(a, b, teinte, 7.0, true)
		draw_circle(a, 3.5, teinte, true, -1.0, true)

	func _pointe(bout: Vector2, sens: Vector2) -> void:
		var travers := Vector2(-sens.y, sens.x)
		draw_colored_polygon(PackedVector2Array([bout + sens * 10.0, bout - sens * 12.0 + travers * 11.0, bout - sens * 12.0 - travers * 11.0]), teinte)

	## Coup de pied : courbe en pointillés (M20 100 Q100 -25 180 60).
	func _arc() -> void:
		var points: Array[Vector2] = []
		for i in 121:
			var t := i / 120.0
			points.append(Vector2(20, 100) * (1 - t) * (1 - t) + Vector2(100, -25) * 2.0 * (1 - t) * t + Vector2(180, 60) * t * t)
		var parcouru := 15.0
		for i in range(1, 112):
			parcouru += points[i].distance_to(points[i - 1])
			if parcouru >= 17.0:
				parcouru = 0.0
				draw_circle(points[i], 4.2, teinte, true, -1.0, true)
		_pointe(points[117], (points[120] - points[108]).normalized())

class Chevron extends Control:
	func _draw() -> void:
		var centre := size / 2.0
		var r := float(C.px(9))
		draw_colored_polygon(PackedVector2Array([centre + Vector2(-r, -r * .45), centre + Vector2(r, -r * .45), centre + Vector2(0, r * .7)]), Charte.IVOIRE_2)

static func construire(app: Control, page: Control, data: Dictionary, disponible: bool, hauteur: float) -> void:
	var terrain_h := hauteur - PALETTE_H - ECART
	_terrain(app, page, data, disponible, terrain_h)
	_palettes(app, page, data, disponible, terrain_h + ECART)

static func differences(data: Dictionary) -> int:
	var general: Dictionary = data.get("general", {})
	var total := 0
	for zone: Dictionary in data.get("zones", []):
		if zone.get("effectiveAttack") != general.get("attack") or zone.get("effectiveDefence") != general.get("defence"): total += 1
	return total

static func _terrain(app: Control, page: Control, data: Dictionary, disponible: bool, terrain_h: float) -> void:
	var cadre := Panel.new()
	cadre.name = "PlaybookPitch"
	var fond := C.box(GAZON_2, Color.TRANSPARENT, 24, 0)
	Charte.sans_ombre(fond)
	cadre.add_theme_stylebox_override("panel", fond)
	cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	page.add_child(cadre)
	D.place(cadre, Rect2(0, 0, LARGEUR, terrain_h))
	var gazon := Gazon.new()
	gazon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(gazon)
	D.place(gazon, Rect2(0, 0, LARGEUR, terrain_h))
	var zones: Array = data.get("zones", [])
	var bandes: Array[Control] = []
	for i in mini(4, zones.size()):
		var zone: Dictionary = zones[i]
		var bande := Bande.new()
		bande.name = "PlaybookZoneBande_" + str(zone.id)
		bande.style = str(zone.get("effectiveAttack", "equilibre"))
		bande.teinte = Styles.couleur("attack", bande.style)
		bande.mouse_filter = Control.MOUSE_FILTER_PASS
		cadre.add_child(bande)
		D.place(bande, Rect2(LARGEUR * BORDS[i], 0, LARGEUR * (BORDS[i + 1] - BORDS[i]), terrain_h))
		bandes.append(bande)
	var lignes := Lignes.new()
	lignes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lignes.nous = _couleur_club(app.model.get("club", {}))
	var adversaire := adversaire_de(app)
	lignes.eux = _couleur_club(adversaire) if not adversaire.is_empty() else Charte.DORE
	cadre.add_child(lignes)
	D.place(lignes, Rect2(0, 0, LARGEUR, terrain_h))
	_ecusson(cadre, app.model.get("club", {}), Vector2(LARGEUR * .02, terrain_h / 2.0), "PlaybookCrestUs")
	if not adversaire.is_empty(): _ecusson(cadre, adversaire, Vector2(LARGEUR * .98, terrain_h / 2.0), "PlaybookCrestThem")
	for i in bandes.size():
		_bande(app, bandes[i], i, zones[i], data, disponible, terrain_h)

static func adversaire_de(app: Control) -> Dictionary:
	var suivant: Variant = app.model.get("next")
	if not suivant is Dictionary or suivant.is_empty(): return {}
	var nous: Variant = app.model.get("club", {}).get("id")
	var domicile: Dictionary = suivant.get("home", {})
	var exterieur: Dictionary = suivant.get("away", {})
	if domicile.get("id") == nous: return exterieur
	if exterieur.get("id") == nous: return domicile
	return {}

static func _couleur_club(club: Dictionary) -> Color:
	return IdentiteClub.primary(G.identity(club))

static func _ecusson(cadre: Control, club: Dictionary, centre: Vector2, id: String) -> void:
	if club.is_empty(): return
	var blason := G.crest(club, C.px(64))
	blason.name = id
	cadre.add_child(blason)
	D.place(blason, Rect2(centre - Vector2(32, 32), Vector2(64, 64)))

static func _bande(app: Control, bande: Control, i: int, zone: Dictionary, data: Dictionary, disponible: bool, terrain_h: float) -> void:
	var id := str(zone.id)
	var largeur: float = LARGEUR * (BORDS[i + 1] - BORDS[i])
	var active: bool = data.get("currentZone") == zone.id
	# Titre de la zone : « 01 Tes 22 mètres » en pastille sombre.
	var rang := C.h(0)
	rang.alignment = BoxContainer.ALIGNMENT_CENTER
	rang.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bande.add_child(rang)
	D.place(rang, Rect2(0, 28, largeur, 56))
	var titre := PanelContainer.new()
	titre.name = "PlaybookZone_" + id
	titre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sombre := C.box(Color(FOND_SOMBRE, .78), Charte.VERT_CLAIR if active else Color.TRANSPARENT, Charte.RAYON_PILULE, 0)
	Charte.sans_ombre(sombre)
	sombre.set_border_width_all(2 if active else 0)
	sombre.content_margin_left = C.px(22)
	sombre.content_margin_right = C.px(22)
	titre.add_theme_stylebox_override("panel", sombre)
	rang.add_child(titre)
	var mots := C.h(12)
	titre.add_child(mots)
	for mot: Array in [["%02d" % (i + 1), 40, 800], [str(zone.label).to_upper(), 25, 700]]:
		var texte := C.label(mot[0], mot[1], Charte.IVOIRE, true, mot[2])
		texte.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mots.add_child(texte)
	if active:
		var marque := C.h(0)
		marque.alignment = BoxContainer.ALIGNMENT_CENTER
		marque.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bande.add_child(marque)
		D.place(marque, Rect2(0, 94, largeur, 40))
		var encours := _etiquette("En cours", Charte.PANNEAU, Charte.VERT_CLAIR)
		encours.name = "PlaybookZoneActuelle_" + id
		marque.add_child(encours)
	var hauteur_tag := 48.0 if C.dense() else 34.0
	var h := 112.0 + hauteur_tag + 12.0
	var l := minf(360.0, largeur - 40.0)
	var y := terrain_h - 22.0 - h * 2.0 - 14.0
	for j in 2:
		_case(app, bande, Rect2((largeur - l) / 2.0, y + j * (h + 14.0), l, h), zone, j, data, disponible, hauteur_tag)

## Case Attaque ou Défense d'une bande : pastille du style appliqué (liste dessous) et repère « plan principal ».
static func _case(app: Control, bande: Control, rectangle: Rect2, zone: Dictionary, j: int, data: Dictionary, disponible: bool, hauteur_tag: float) -> void:
	var id := str(zone.id)
	var cle: String = ["attack", "defence"][j]
	var options: Array = data.get(["attackOptions", "defenceOptions"][j], [])
	var applique := str(zone.get(["effectiveAttack", "effectiveDefence"][j], ""))
	var choisi := str(zone.get(cle, "inherit"))
	var principal := str(data.get("general", {}).get(cle, ""))
	var carte := D.rect(bande, rectangle, Color(FOND_SOMBRE, .76), 18)
	carte.name = "PlaybookSlot_%s_%s" % [id, cle]
	carte.mouse_filter = Control.MOUSE_FILTER_PASS
	var tete := C.h(8)
	tete.alignment = BoxContainer.ALIGNMENT_CENTER
	tete.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.add_child(tete)
	D.place(tete, Rect2(0, 10, rectangle.size.x, 30))
	var picto := C.icon("ball" if j == 0 else "shield", 22, Charte.IVOIRE_2)
	picto.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tete.add_child(picto)
	tete.add_child(C.label("ATTAQUE" if j == 0 else "DÉFENSE", 19, Charte.IVOIRE_2, true, 700))
	var rang := C.h(8)
	rang.alignment = BoxContainer.ALIGNMENT_CENTER
	rang.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.add_child(rang)
	D.place(rang, Rect2(0, 46, rectangle.size.x, 56))
	var ancre: Array = [null]
	var ouvrir := (func(): menu(app, ancre[0], "PlaybookMenu_%s_%s" % [id, cle], options, choisi, func(valeur: String): Rules._choose(app, cle, valeur, id))) if disponible else Callable()
	var choix := Styles.pilule(libelle(options, applique), Styles.couleur(cle, applique), Styles.picto(cle, applique), 25, 54, false, ouvrir, "Playbook_%s_%s" % [id, cle], 18)
	choix.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	choix.tooltip_text = description(options, applique)
	ancre[0] = choix
	rang.add_child(choix)
	var chevron := Chevron.new()
	chevron.custom_minimum_size = Vector2(C.px(18), C.px(18))
	chevron.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chevron.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rang.add_child(chevron)
	# Repère : « Plan principal » (suit le choix général) ; consigne locale : un clic revient au plan principal.
	var bas := C.h(0)
	bas.alignment = BoxContainer.ALIGNMENT_CENTER
	bas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.add_child(bas)
	D.place(bas, Rect2(0, 108, rectangle.size.x, hauteur_tag))
	var etat: Control
	var nom := "PlaybookEtat_%s_%s" % [id, cle]
	if choisi == "inherit":
		etat = _etiquette("Plan principal", Charte.IVOIRE_2, Color(Charte.IVOIRE, .07))
	else:
		var retour := (func(): Rules._choose(app, cle, "inherit", id)) if disponible else Callable()
		var bouton := Styles.pilule("≠ Plan principal" if applique != principal else "Consigne locale", Charte.DORE, "", 18, hauteur_tag, false, retour, nom, 14)
		bouton.tooltip_text = "Revenir au plan principal"
		etat = bouton
	etat.name = nom
	etat.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bas.add_child(etat)

static func _etiquette(texte: String, encre: Color, fond: Color) -> PanelContainer:
	var cadre := PanelContainer.new()
	var style := C.box(fond, Color.TRANSPARENT, Charte.RAYON_PILULE, 0)
	Charte.sans_ombre(style)
	style.content_margin_left = C.px(14)
	style.content_margin_right = C.px(14)
	style.content_margin_top = C.px(2)
	style.content_margin_bottom = C.px(2)
	cadre.add_theme_stylebox_override("panel", style)
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.set_meta("immersive_style_applied", true)
	cadre.add_child(C.label(texte.to_upper(), 18, encre, true, 700))
	return cadre

## Liste des choix sous la pastille : l'option cochée est la consigne actuelle ; un clic l'applique.
static func menu(app: Control, ancre: Control, nom: String, options: Array, choisi: String, appliquer: Callable) -> void:
	if ancre == null or not ancre.is_inside_tree() or app.waiting: return
	var liste := PopupMenu.new()
	liste.name = nom
	liste.add_theme_stylebox_override("panel", C.box(C.PANEL, C.LINE, 5, 10))
	liste.add_theme_font_override("font", C.BOLD)
	liste.add_theme_font_size_override("font_size", C.font_px(25))
	liste.add_theme_color_override("font_color", Charte.IVOIRE)
	liste.add_theme_color_override("font_hover_color", Charte.IVOIRE)
	liste.add_theme_constant_override("v_separation", C.px(12))
	for k in options.size():
		var option: Dictionary = options[k]
		liste.add_radio_check_item(str(option.label), k)
		liste.set_item_checked(k, str(option.id) == choisi)
		if str(option.id) != "inherit": liste.set_item_tooltip(k, str(option.get("description", "")))
	liste.id_pressed.connect(func(k: int):
		if k >= 0 and k < options.size() and str(options[k].id) != choisi: appliquer.call(str(options[k].id)))
	liste.popup_hide.connect(liste.queue_free)
	ancre.add_child(liste)
	var taille := ancre.get_global_transform_with_canvas().get_scale() * ancre.size
	liste.position = Vector2i(ancre.get_screen_position() + Vector2(0, taille.y + 4))
	liste.min_size = Vector2i(int(maxf(taille.x, C.px(280))), 0)
	liste.popup()

## Choix du plan principal (hors zones) : mêmes commande et valeurs que l'écran Consignes.
static func choisir_principal(app: Control, data: Dictionary, cle: String, valeur: String) -> void:
	var general: Dictionary = data.get("general", {})
	if str(general.get(cle, "")) == valeur: return
	var envoi := {"attack": str(general.get("attack", "equilibre")), "defense": str(general.get("defence", "equilibre"))}
	envoi["attack" if cle == "attack" else "defense"] = valeur
	app._command("set_tactics", envoi)

static func _palettes(app: Control, page: Control, data: Dictionary, disponible: bool, haut: float) -> void:
	var general: Dictionary = data.get("general", {})
	var x := 0.0
	for j in 2:
		var cle: String = ["attack", "defence"][j]
		var largeur: float = [1076.0, 886.0][j]
		var panneau := D.panel(page, Rect2(x, haut, largeur, PALETTE_H), "", "", "", "PlaybookPalette_" + cle)
		x += largeur + 18.0
		var picto := C.icon("ball" if j == 0 else "shield", 28, Charte.DORE)
		panneau.add_child(picto)
		D.place(picto, Rect2(26, 31, 28, 28))
		D.text(panneau, 66, 56, "STYLES D’ATTAQUE" if j == 0 else "STYLES DE DÉFENSE", 31, Charte.IVOIRE, 800, largeur - 90)
		var rang := C.h(14)
		rang.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panneau.add_child(rang)
		D.place(rang, Rect2(26, 90, largeur - 52, 60))
		for option: Dictionary in data.get(["attackOptions", "defenceOptions"][j], []):
			var valeur := str(option.id)
			if valeur == "inherit": continue
			var retenu := str(general.get(cle, "")) == valeur
			var action := (func(): choisir_principal(app, data, cle, valeur)) if disponible else Callable()
			var pastille := Styles.pilule(str(option.label), Styles.couleur(cle, valeur), Styles.picto(cle, valeur), 25, 54, retenu, action, "PlaybookMain_%s_%s" % [cle, valeur], 16)
			pastille.tooltip_text = str(option.get("description", ""))
			pastille.set_meta("retenu", retenu)
			pastille.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			rang.add_child(pastille)
	# Écart au plan principal : seule lecture que le jeu mesure ici (aucun avis chiffré du staff).
	var ecart := differences(data)
	var tuile := D.panel(page, Rect2(x, haut, LARGEUR - x, PALETTE_H), "", "", "", "PlaybookDifferences")
	var teinte := Charte.DORE if ecart > 0 else Charte.VERT_CLAIR
	var chiffre := D.text(tuile, (LARGEUR - x) / 2.0, 100, ("≠ %d" % ecart) if ecart > 0 else "=", 84, teinte, 800, LARGEUR - x - 20, HORIZONTAL_ALIGNMENT_CENTER)
	chiffre.name = "PlaybookDifferencesCount"
	D.text(tuile, (LARGEUR - x) / 2.0, 148, ("ZONES" if ecart > 1 else "ZONE") if ecart > 0 else "PLAN PRINCIPAL", 24, Charte.IVOIRE_2, 700, LARGEUR - x - 20, HORIZONTAL_ALIGNMENT_CENTER)

static func libelle(options: Array, id: String) -> String:
	for option: Dictionary in options:
		if str(option.id) == id: return str(option.label)
	return "—"

static func description(options: Array, id: String) -> String:
	for option: Dictionary in options:
		if str(option.id) == id: return str(option.get("description", ""))
	return ""
