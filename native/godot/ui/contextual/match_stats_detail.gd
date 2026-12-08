extends RefCounted
## PROTOTYPE (phase 1, « statistiques en direct plus parlantes ») : fenêtre des statistiques de match ouverte par-dessus
## le match, en trois présentations (CD_VARIANTE_STATS = a, b ou c). Les CHIFFRES SONT DE DÉMONSTRATION ; seuls les noms
## des joueurs et les couleurs viennent du match. Plan des vraies données : temp/rl27-stats-plan.md.
## Coordonnées en unités du gabarit (2248 × 1230).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")

const NOM := "MatchStatsDetail"
const LARGEUR := 2080.0
const HAUTEUR := 1150.0
const ONGLETS := [["melee", "Mêlée"], ["touche", "Touche"], ["pied", "Jeu au pied"], ["rucks", "Rucks"]]
## Encres du fond anthracite (match_menu_joueur.gd, PAL).
const ENCRE := Color("f2ecdc")
const ENCRE2 := Color("b9c0c4")
const ENCRE3 := Color("9aa2a7")
const CASE := Color("22272a")
const CASE2 := Color("2e3438")
const FILET := Color(1, 1, 1, .10)
const VERT := Color("7fbf7a")
const ROUGE := Color("e0614c")
const BLEU := Color("55a6ee")
const OR := Color("e8b64c")
const HERBE := Color("1f5236")
const HERBE2 := Color("245c3d")
const CRAIE := Color(1, 1, 1, .45)
## Issue d'un coup de pied : couleur et mot.
const ISSUES := {"repris": [VERT, "Repris"], "5022": [OR, "50:22"], "touche": [BLEU, "Touche"], "rendu": [ROUGE, "Rendu"]}

## Dessin des formes (coordonnées du gabarit).
class Toile extends Control:
	var ops: Array = []
	func _draw() -> void:
		var k: float = preload("res://ui/immersive08/components.gd").density
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
		for o: Array in ops:
			match str(o[0]):
				"rect": draw_rect(o[1], o[2])
				"cadre": draw_rect(o[1], o[2], false, o[3], true)
				"boite":
					var s := StyleBoxFlat.new()
					s.bg_color = o[2]
					s.set_corner_radius_all(int(o[3]))
					s.anti_aliasing = true
					draw_style_box(s, o[1])
				"ligne": draw_line(o[1], o[2], o[3], o[4], true)
				"tirets": draw_dashed_line(o[1], o[2], o[3], o[4], 10.0, true, true)
				"rond": draw_circle(o[1], o[2], o[3], true, -1.0, true)
				"anneau": draw_arc(o[1], o[2], o[4], o[5], 48, o[3], o[6], true)
				"forme": draw_colored_polygon(o[1], o[2])
				"courbe": draw_polyline(o[1], o[2], o[3], true)

static func _toile(parent: Node, zone: Rect2) -> Toile:
	var t := Toile.new()
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	D.place(t, zone)
	return t

static func _texte(parent: Node, x: float, y: float, valeur: Variant, taille: int, couleur: Color = ENCRE, poids: int = 600, largeur: float = 0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := D.text(parent, x, y, valeur, taille, couleur, poids, largeur, align)
	l.tooltip_text = ""
	return l

static func _gros(parent: Node, x: float, y: float, valeur: Variant, taille: int, couleur: Color = ENCRE, largeur: float = 0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := _texte(parent, x, y, valeur, taille, couleur, 800, largeur, align)
	l.add_theme_font_override("font", Charte.TITRE_EXTRA)
	return l

static func _centre(parent: Node, x: float, y: float, valeur: Variant, taille: int, couleur: Color = ENCRE, poids: int = 700, largeur: float = 200) -> Label:
	return _texte(parent, x, y, valeur, taille, couleur, poids, largeur, HORIZONTAL_ALIGNMENT_CENTER)

static func _encre_sur(c: Color) -> Color:
	return Color("14181a") if c.get_luminance() > 0.55 else Color.WHITE

static func _bouton(parent: Node, zone: Rect2, id: String, libelle: String, action: Callable) -> Button:
	var b := Button.new()
	b.name = id
	b.flat = true
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var survol := StyleBoxFlat.new()
	survol.bg_color = Color(1, 1, 1, .07)
	survol.set_corner_radius_all(C.px(12))
	for etat: String in ["normal", "focus"]: b.add_theme_stylebox_override(etat, StyleBoxEmpty.new())
	for etat: String in ["hover", "pressed"]: b.add_theme_stylebox_override(etat, survol)
	b.accessibility_name = libelle
	b.pressed.connect(action)
	parent.add_child(b)
	D.place(b, zone)
	return b

## Maillot rond d'un joueur : disque à la couleur du club, numéro.
static func _pion(toile: Toile, parent: Node, centre: Vector2, rayon: float, teinte: Color, numero: int) -> void:
	toile.ops.append(["rond", centre + Vector2(0, 4), rayon, Color(0, 0, 0, .35)])
	toile.ops.append(["rond", centre, rayon, teinte])
	toile.ops.append(["anneau", centre, rayon, Color(1, 1, 1, .8), 0.0, TAU, 2.5])
	var taille := int(rayon * 1.05)
	_gros(parent, centre.x, centre.y + taille * 0.36, str(numero), taille, _encre_sur(teinte), rayon * 2.2, HORIZONTAL_ALIGNMENT_CENTER)

static func nom_court(complet: String) -> String:
	var mots := complet.split(" ", false)
	return " ".join(mots.slice(1)) if mots.size() > 1 else complet

# --- Données ---------------------------------------------------------------------------------------------------------

## Noms et couleurs du match ; chiffres de démonstration (plausibles à la mi-temps).
static func donnees(live: Dictionary, nous: int, teintes: Array, clubs: Array, minute: String) -> Dictionary:
	var noms: Array = [[], []]
	var xv: Array = live.get("lineup", []) if live.get("lineup") is Array else []
	var direct: Dictionary = live.get("direct", {}) if live.get("direct") is Dictionary else {}
	var eux: Array = direct.get("adversaire", []) if direct.get("adversaire") is Array else []
	for n in 15:
		var a: Dictionary = xv[n] if n < xv.size() and xv[n] is Dictionary else {}
		var b: Dictionary = eux[n] if n < eux.size() and eux[n] is Dictionary else {}
		noms[0].append(nom_court(str(a.get("name", "N° %d" % (n + 1)))))
		noms[1].append(nom_court(str(b.get("nom", "N° %d" % (n + 1)))))
	return {"noms": noms, "teintes": teintes, "clubs": clubs, "minute": minute,
		# Mêlée : [introductions, gagnées] ; côté : pénalités [pour nous, pour eux] à gauche (notre 1) et à droite (notre 3).
		"melee": {"total": [[6, 5], [5, 4]], "gauche": [2, 0], "droite": [1, 1], "axe": [0, 0],
			# [x (0 = notre ligne), camp qui introduit, issue, minute]
			"liste": [[31.0, 0, "gagnee", 4], [58.0, 1, "pen_nous", 9], [72.0, 0, "gagnee", 14], [24.0, 1, "gagnee", 18], [46.0, 0, "pen_nous", 22],
				[83.0, 0, "gagnee", 27], [40.0, 1, "volee", 29], [64.0, 1, "gagnee", 33], [18.0, 0, "pen_eux", 35], [52.0, 1, "pen_nous", 37], [90.0, 0, "gagnee", 39]]},
		# Touche : lanceur [réussis, lancers, pas droit] ; sauteurs [numéro, prises, perdues, contres], du devant au fond.
		"touche": {"total": [[9, 7], [8, 6]],
			"lanceur": [[7, 9, 1], [6, 8, 0]],
			"sauteurs": [[[4, 3, 0, 1], [5, 3, 1, 0], [6, 1, 0, 0], [7, 0, 0, 0], [8, 0, 1, 0]],
				[[4, 2, 1, 0], [5, 2, 0, 1], [6, 2, 0, 0], [7, 0, 1, 0], [8, 0, 0, 0]]],
			"liste": [[12.0, 0, true], [35.0, 0, true], [61.0, 1, true], [78.0, 0, false], [66.0, 0, true], [44.0, 1, false], [27.0, 1, true], [88.0, 0, true],
				[55.0, 0, true], [30.0, 1, true], [71.0, 0, false], [16.0, 1, true], [81.0, 0, true], [49.0, 1, true], [38.0, 0, true], [59.0, 1, false], [73.0, 1, true]]},
		# Pied : [camp, numéro, départ, arrivée, issue]
		"pied": [[0, 10, 28.0, 68.0, "touche"], [0, 10, 12.0, 49.0, "touche"], [0, 10, 44.0, 83.0, "5022"], [0, 10, 52.0, 88.0, "rendu"], [0, 10, 66.0, 96.0, "repris"],
			[0, 9, 35.0, 57.0, "repris"], [0, 9, 22.0, 45.0, "rendu"], [0, 9, 41.0, 63.0, "rendu"],
			[0, 15, 18.0, 66.0, "rendu"], [0, 15, 9.0, 51.0, "touche"],
			[1, 10, 76.0, 33.0, "touche"], [1, 10, 61.0, 24.0, "rendu"], [1, 10, 49.0, 9.0, "rendu"], [1, 10, 88.0, 55.0, "touche"],
			[1, 9, 63.0, 41.0, "repris"], [1, 9, 54.0, 36.0, "rendu"],
			[1, 15, 91.0, 47.0, "rendu"], [1, 15, 72.0, 21.0, "rendu"], [1, 15, 83.0, 39.0, "touche"]],
		# Rucks : points de contact par zone (de notre ligne à la leur), ballons grattés, fautes par cause, soutiens.
		"rucks": {"contacts": [[9, 22, 31, 14], [6, 18, 26, 11]], "grattes": [[2, 3, 1, 0], [0, 2, 2, 1]],
			"fautes": [["Hors-jeu", 1, 2], ["Entrée sur le côté", 2, 1], ["Mains au sol", 0, 2], ["Non libéré", 2, 1], ["Plaqueur resté", 1, 0]],
			"soutiens": [[19, 17, 21, 18, 16, 24, 28, 22, 6, 4, 3, 9, 11, 2, 5], [17, 15, 18, 20, 14, 22, 25, 19, 5, 3, 4, 10, 8, 3, 4]],
			"voleurs": [{7: 3, 2: 2, 12: 1}, {6: 2, 7: 2, 13: 1}],
			"fautifs": [{1: 1, 5: 2, 6: 2, 12: 1}, {3: 1, 4: 2, 7: 2, 11: 1}]}}

# --- Entrée ----------------------------------------------------------------------------------------------------------

static func construire(fond: Panel, d: Dictionary, variante: String, onglet: String) -> void:
	var corps := Control.new()
	corps.name = NOM + "Corps"
	corps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.add_child(corps)
	D.place(corps, Rect2(0, 0, LARGEUR, HAUTEUR))
	_dessiner(fond, corps, d, variante, onglet if not onglet.is_empty() else "melee")

static func _redessiner(fond: Panel, ancien: Control, d: Dictionary, variante: String, etat: String) -> void:
	var corps := Control.new()
	corps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.add_child(corps)
	D.place(corps, Rect2(0, 0, LARGEUR, HAUTEUR))
	fond.remove_child(ancien)
	ancien.queue_free()
	corps.name = NOM + "Corps"
	_dessiner(fond, corps, d, variante, etat)

static func _dessiner(fond: Panel, corps: Control, d: Dictionary, variante: String, etat: String) -> void:
	_entete(corps, d)
	match variante:
		"b": _page_unique(corps, d)
		"c": _liste(fond, corps, d, etat)
		_: _onglets(fond, corps, d, etat if etat in ["melee", "touche", "pied", "rucks"] else "melee")

static func _entete(corps: Control, d: Dictionary) -> void:
	var titre := _gros(corps, 36, 64, "STATISTIQUES", 44)
	titre.name = NOM + "TitreTexte"
	var t := _toile(corps, Rect2(0, 0, LARGEUR, 100))
	t.ops.append(["boite", Rect2(300, 28, 92, 44), CASE2, 22])
	_centre(corps, 346, 60, str(d.minute), 28, ENCRE, 800, 90)
	var x := LARGEUR - 120.0
	for k in [1, 0]:
		var nom := str(d.clubs[k])
		var large := Charte.TITRE_EXTRA.get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x * 0.32 + 6.0
		x -= large
		_gros(corps, x, 62, nom, 32, ENCRE)
		x -= 40.0
		t.ops.append(["boite", Rect2(x, 36, 28, 28), d.teintes[k], 6])
		x -= 44.0

## Terrain vu de dessus, couché : notre en-but à gauche. Renvoie la fonction x (0..100) → unités.
static func _terrain(t: Toile, parent: Node, zone: Rect2, reperes: bool = true) -> Callable:
	var en_but := zone.size.x * 0.045
	var x0 := zone.position.x + en_but
	var w := zone.size.x - 2.0 * en_but
	var px := func(x: float) -> float: return x0 + w * x / 100.0
	t.ops.append(["boite", zone, Color("17402a"), 14])
	for i in 10: t.ops.append(["rect", Rect2(x0 + w * i / 10.0, zone.position.y, w / 10.0, zone.size.y), HERBE if i % 2 == 0 else HERBE2])
	for x: float in [0.0, 22.0, 50.0, 78.0, 100.0]:
		t.ops.append(["ligne", Vector2(px.call(x), zone.position.y), Vector2(px.call(x), zone.end.y), CRAIE, 3.0 if x in [0.0, 50.0, 100.0] else 2.0])
	for x: float in [40.0, 60.0]: t.ops.append(["tirets", Vector2(px.call(x), zone.position.y), Vector2(px.call(x), zone.end.y), Color(1, 1, 1, .22), 2.0])
	if reperes:
		for r: Array in [[0.0, "EN-BUT"], [22.0, "22"], [50.0, "50"], [78.0, "22"], [100.0, "EN-BUT"]]:
			var x: float = px.call(float(r[0]))
			if float(r[0]) == 0.0: x -= en_but / 2.0
			if float(r[0]) == 100.0: x += en_but / 2.0
			_centre(parent, x, zone.end.y + 26, str(r[1]), 18, ENCRE3, 700, 100)
	return px

static func _croix(t: Toile, c: Vector2, r: float, couleur: Color, epaisseur: float = 4.0) -> void:
	t.ops.append(["ligne", c + Vector2(-r, -r), c + Vector2(r, r), couleur, epaisseur])
	t.ops.append(["ligne", c + Vector2(-r, r), c + Vector2(r, -r), couleur, epaisseur])

## Flèche courbe d'un coup de pied, du départ à l'arrivée (longueur réelle ; la hauteur n'est qu'un dessin).
static func _vol(t: Toile, de: Vector2, vers: Vector2, hauteur: float, couleur: Color, epaisseur: float = 5.0) -> void:
	var pts := PackedVector2Array()
	for i in 33:
		var u := i / 32.0
		pts.append(de.lerp(vers, u) + Vector2(0, -hauteur * 4.0 * u * (1.0 - u)))
	t.ops.append(["courbe", pts, couleur, epaisseur])
	t.ops.append(["rond", de, epaisseur * 1.1, couleur])
	var dir := (pts[32] - pts[28]).normalized()
	var n := Vector2(-dir.y, dir.x)
	t.ops.append(["forme", PackedVector2Array([vers + dir * 6.0, vers - dir * 14.0 + n * 10.0, vers - dir * 14.0 - n * 10.0]), couleur])

static func _legende(corps: Control, t: Toile, x: float, y: float, elements: Array) -> void:
	for e: Array in elements:
		match str(e[0]):
			"rond": t.ops.append(["rond", Vector2(x + 11, y - 8), 11.0, e[1]])
			"creux": t.ops.append(["anneau", Vector2(x + 11, y - 8), 10.0, e[1], 0.0, TAU, 4.0])
			"croix": _croix(t, Vector2(x + 11, y - 8), 8.0, e[1])
			"trait": t.ops.append(["boite", Rect2(x, y - 12, 26, 8), e[1], 4])
		_texte(corps, x + 36, y, str(e[2]), 22, ENCRE2, 700)
		x += 36.0 + Charte.TITRE_GRAS.get_string_size(str(e[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x * 0.22 + 44.0

## Repères des mêlées sur la longueur : nos introductions au-dessus, les leurs en dessous.
static func _marques_melee(t: Toile, corps: Control, d: Dictionary, px: Callable, haut: float, bas: float, rayon: float) -> void:
	for m: Array in d.melee.liste:
		var camp := int(m[1])
		var c := Vector2(px.call(float(m[0])), haut if camp == 0 else bas)
		var issue := str(m[2])
		match issue:
			"gagnee": t.ops.append(["rond", c, rayon, d.teintes[camp]])
			"volee": _croix(t, c, rayon * 0.8, ROUGE if camp == 0 else VERT, 6.0)
			_:
				t.ops.append(["rond", c, rayon, Color("14181a")])
				t.ops.append(["anneau", c, rayon, VERT if issue == "pen_nous" else ROUGE, 0.0, TAU, 6.0])
				_centre(corps, c.x, c.y + rayon * 0.5, "P", int(rayon * 1.4), VERT if issue == "pen_nous" else ROUGE, 800, 40)

## Premières lignes vues de dessus : nous en bas, eux en haut. `cx`, `cy` : point d'impact.
static func _face_a_face(t: Toile, corps: Control, d: Dictionary, cx: float, cy: float, e: float, noms_taille: int, pack: bool) -> void:
	var ecart := 190.0 * e
	var r := 56.0 * e
	if pack:
		for camp in 2:
			var sens := 1.0 if camp == 0 else -1.0
			for p: Array in [[4, -0.5, 1.0], [5, 0.5, 1.0], [6, -1.42, 1.08], [7, 1.42, 1.08], [8, 0.0, 1.85]]:
				var c := Vector2(cx + float(p[1]) * ecart * (1.0 if camp == 0 else -1.0), cy + sens * (r + 8.0 + float(p[2]) * 94.0 * e))
				t.ops.append(["rond", c, r * 0.62, Color(d.teintes[camp], .38)])
				_centre(corps, c.x, c.y + 9 * e, str(int(p[0])), int(26 * e), Color(1, 1, 1, .75), 800, 60)
	# Notre 1 à gauche face à leur 3 ; notre 3 à droite face à leur 1.
	for i in 3:
		var x := cx + (i - 1) * ecart
		var bas := Vector2(x, cy + r + 6.0)
		var haut := Vector2(x, cy - r - 6.0)
		_pion(t, corps, bas, r, d.teintes[0], i + 1)
		_pion(t, corps, haut, r, d.teintes[1], 3 - i)
	if pack:
		# Talonneurs au-dessus et au-dessous du pack ; les piliers sont nommés dans leur côté.
		for camp in 2: _plaque(t, corps, d, camp, 1, cx, cy + (276.0 if camp == 0 else -276.0) * e / 0.9, 230.0, noms_taille)
		return
	for i in 3:
		for camp in 2:
			var y := cy + (r * 2.0 + 40.0) * (1.0 if camp == 0 else -1.0)
			_plaque(t, corps, d, camp, i if camp == 0 else 2 - i, cx + (i - 1) * ecart, y, ecart - 12.0, noms_taille)

## Nom d'un joueur de première ligne, souligné à la couleur de son camp ; `cy` : milieu de la plaque.
static func _plaque(t: Toile, corps: Control, d: Dictionary, camp: int, rang: int, cx: float, cy: float, largeur: float, taille: int) -> void:
	var lh := taille + 16.0
	var y := cy - lh / 2.0
	t.ops.append(["boite", Rect2(cx - largeur / 2.0, y, largeur, lh), Color("14181a"), 10])
	t.ops.append(["boite", Rect2(cx - largeur / 2.0, y if camp == 1 else y + lh - 5, largeur, 5), d.teintes[camp], 2])
	_centre(corps, cx, y + taille + 4, str(d.noms[camp][rang]), taille, ENCRE, 800, largeur - 8)

## Un côté de la mêlée : les pénalités obtenues par chaque camp et la flèche du camp qui a le dessus.
static func _cote_melee(t: Toile, corps: Control, d: Dictionary, x: float, cy: float, pen: Array, titre: String, e: float) -> void:
	var nous := int(pen[0])
	var eux := int(pen[1])
	_centre(corps, x, cy - 248 * e, titre, int(30 * e), ENCRE2, 800, 340 * e)
	var camp := 0 if nous > eux else (1 if eux > nous else -1)
	if camp >= 0:
		var s := -1.0 if camp == 0 else 1.0
		var c := Vector2(x, cy)
		var pts := PackedVector2Array()
		for p: Vector2 in [Vector2(0, 150), Vector2(95, 40), Vector2(40, 40), Vector2(40, -120), Vector2(-40, -120), Vector2(-40, 40), Vector2(-95, 40)]:
			pts.append(c + Vector2(p.x, p.y * s) * e)
		t.ops.append(["forme", pts, Color(d.teintes[camp], .30)])
	_gros(corps, x, cy - 52 * e, str(eux), int(96 * e), d.teintes[1], 200 * e, HORIZONTAL_ALIGNMENT_CENTER)
	_centre(corps, x, cy + 10 * e, "PÉNALITÉS", int(22 * e), ENCRE2, 800, 220 * e)
	_gros(corps, x, cy + 112 * e, str(nous), int(96 * e), d.teintes[0], 200 * e, HORIZONTAL_ALIGNMENT_CENTER)

# --- A : quatre onglets, un grand schéma chacun ------------------------------------------------------------------------

static func _onglets(fond: Panel, corps: Control, d: Dictionary, onglet: String) -> void:
	var t := _toile(corps, Rect2(0, 0, LARGEUR, HAUTEUR))
	var largeur := (LARGEUR - 72.0 - 3 * 14.0) / 4.0
	var resumes := {"melee": "%d/%d" % [d.melee.total[0][1], d.melee.total[0][0]], "touche": "%d/%d" % [d.touche.total[0][1], d.touche.total[0][0]],
		"pied": str((d.pied as Array).filter(func(k: Array) -> bool: return int(k[0]) == 0).size()), "rucks": str(_somme(d.rucks.contacts[0]))}
	var autres := {"melee": "%d/%d" % [d.melee.total[1][1], d.melee.total[1][0]], "touche": "%d/%d" % [d.touche.total[1][1], d.touche.total[1][0]],
		"pied": str((d.pied as Array).filter(func(k: Array) -> bool: return int(k[0]) == 1).size()), "rucks": str(_somme(d.rucks.contacts[1]))}
	for i in ONGLETS.size():
		var id: String = ONGLETS[i][0]
		var x := 36.0 + i * (largeur + 14.0)
		var choisi := id == onglet
		t.ops.append(["boite", Rect2(x, 100, largeur, 88), Color("f2ecdc") if choisi else CASE, 14])
		var encre := Color("14181a") if choisi else ENCRE
		_gros(corps, x + 24, 158, str(ONGLETS[i][1]).to_upper(), 36, encre)
		_gros(corps, x + largeur - 118, 158, str(resumes[id]), 40, encre, 130, HORIZONTAL_ALIGNMENT_RIGHT)
		_gros(corps, x + largeur - 22, 158, str(autres[id]), 28, Color(encre, .55), 90, HORIZONTAL_ALIGNMENT_RIGHT)
		t.ops.append(["boite", Rect2(x + 24, 174, largeur - 48, 6), d.teintes[0] if choisi else Color(d.teintes[0], .45), 3])
		_bouton(corps, Rect2(x, 100, largeur, 88), NOM + "Onglet_" + id, str(ONGLETS[i][1]), func(): _redessiner(fond, corps, d, "a", id))
	var s := _toile(corps, Rect2(0, 0, LARGEUR, HAUTEUR))
	match onglet:
		"melee": _a_melee(s, corps, d)
		"touche": _a_touche(s, corps, d)
		"pied": _a_pied(s, corps, d)
		"rucks": _a_rucks(s, corps, d)

static func _somme(a: Array) -> int:
	var s := 0
	for v: Variant in a: s += int(v)
	return s

static func _a_melee(t: Toile, corps: Control, d: Dictionary) -> void:
	var cx := LARGEUR / 2.0
	var cy := 530.0
	_face_a_face(t, corps, d, cx, cy, 0.9, 28, true)
	for cote in 2:
		var x := 480.0 if cote == 0 else LARGEUR - 480.0
		_cote_melee(t, corps, d, x, cy, d.melee.gauche if cote == 0 else d.melee.droite, "CÔTÉ GAUCHE" if cote == 0 else "CÔTÉ DROIT", 1.0)
		# Notre 1 face à leur 3 à gauche, notre 3 face à leur 1 à droite.
		var rang := 0 if cote == 0 else 2
		_plaque(t, corps, d, 1, 2 - rang, x, cy - 190.0, 300.0, 30)
		_plaque(t, corps, d, 0, rang, x, cy + 190.0, 300.0, 30)
	for camp in 2:
		var x := 130.0 if camp == 0 else LARGEUR - 130.0
		_gros(corps, x, cy + 10, "%d/%d" % [d.melee.total[camp][1], d.melee.total[camp][0]], 82, d.teintes[camp], 240, HORIZONTAL_ALIGNMENT_CENTER)
		_centre(corps, x, cy + 52, "GAGNÉES", 22, ENCRE2, 800, 240)
	var zone := Rect2(36, 862, LARGEUR - 72, 200)
	var px := _terrain(t, corps, zone)
	_marques_melee(t, corps, d, px, zone.position.y + 56, zone.end.y - 56, 23.0)
	_legende(corps, t, 40, 1122, [["rond", d.teintes[0], str(d.clubs[0])], ["rond", d.teintes[1], str(d.clubs[1])], ["creux", VERT, "Pénalité pour nous"], ["creux", ROUGE, "Pénalité contre"], ["croix", ROUGE, "Volée"]])

## Ballons d'un sauteur : pleins verts (pris), rouges (perdus), or (contrés chez eux).
static func _ballons(t: Toile, cx: float, y: float, prises: int, perdues: int, contres: int, r: float) -> void:
	var liste: Array = []
	for i in prises: liste.append(VERT)
	for i in contres: liste.append(OR)
	for i in perdues: liste.append(ROUGE)
	var x := cx - (liste.size() - 1) * (r * 2.4) / 2.0
	for c: Color in liste:
		var pts := PackedVector2Array()
		for i in 24:
			var a := TAU * i / 24.0
			pts.append(Vector2(x + cos(a) * r, y + sin(a) * r * 1.35))
		t.ops.append(["forme", pts, c])
		x += r * 2.4

## Un alignement : la ligne de touche à gauche, le lanceur, puis les sauteurs du devant au fond.
static func _alignement(t: Toile, corps: Control, d: Dictionary, camp: int, y: float, hauteur: float, x_ligne: float, pas: float) -> void:
	var teinte: Color = d.teintes[camp]
	t.ops.append(["boite", Rect2(36, y, LARGEUR - 72, hauteur), HERBE if camp == 0 else HERBE2, 16])
	t.ops.append(["ligne", Vector2(x_ligne, y), Vector2(x_ligne, y + hauteur), Color(1, 1, 1, .9), 6.0])
	for m: Array in [[0.5, "5 m"], [5.5, "15 m"]]:
		var x := x_ligne + pas * float(m[0])
		t.ops.append(["tirets", Vector2(x, y), Vector2(x, y + hauteur), CRAIE, 3.0])
		_texte(corps, x + 8, y + 26, str(m[1]), 18, Color(1, 1, 1, .7), 800)
	var cy := y + 100.0
	var l: Array = d.touche.lanceur[camp]
	var c := Vector2(x_ligne - 130, cy)
	t.ops.append(["anneau", c, 74.0, Color(0, 0, 0, .35), 0.0, TAU, 12.0])
	t.ops.append(["anneau", c, 74.0, VERT, -PI / 2.0, -PI / 2.0 + TAU * float(l[0]) / maxf(1.0, float(l[1])), 12.0])
	_pion(t, corps, c, 52.0, teinte, 2)
	_centre(corps, c.x, y + 214, str(d.noms[camp][1]), 28, ENCRE, 800, 250)
	if int(l[2]) > 0: _centre(corps, c.x, y + 250, "%d pas droit" % l[2], 22, ROUGE.lightened(.25), 800, 270)
	var i := 0
	for s: Array in d.touche.sauteurs[camp]:
		var num := int(s[0])
		var p := Vector2(x_ligne + pas * (1.0 + i), cy)
		var actif := int(s[1]) + int(s[2]) + int(s[3]) > 0
		_pion(t, corps, p, 52.0, teinte if actif else teinte.darkened(.45), num)
		_centre(corps, p.x, y + 190, str(d.noms[camp][num - 1]), 28, ENCRE if actif else ENCRE3, 800, pas - 12)
		if actif: _ballons(t, p.x, y + 232, int(s[1]), int(s[2]), int(s[3]), 12.0)
		i += 1
	_gros(corps, LARGEUR - 150, y + 130, "%d/%d" % [d.touche.total[camp][1], d.touche.total[camp][0]], 84, teinte.lightened(.25), 220, HORIZONTAL_ALIGNMENT_CENTER)
	_centre(corps, LARGEUR - 150, y + 176, str(d.clubs[camp]).to_upper(), 20, ENCRE, 800, 220)

static func _a_touche(t: Toile, corps: Control, d: Dictionary) -> void:
	_alignement(t, corps, d, 0, 214, 270, 390, 232)
	_alignement(t, corps, d, 1, 500, 270, 390, 232)
	var zone := Rect2(36, 800, LARGEUR - 72, 262)
	var px := _terrain(t, corps, zone)
	var rangs := [0, 0]
	for m: Array in d.touche.liste:
		var camp := int(m[1])
		var haut: bool = int(rangs[camp]) % 2 == 0
		var y := (zone.position.y + (38 if haut else 82)) if camp == 0 else (zone.end.y - (38 if haut else 82))
		rangs[camp] += 1
		var c := Vector2(px.call(float(m[0])), y)
		if bool(m[2]): t.ops.append(["rond", c, 19.0, d.teintes[camp]])
		else:
			t.ops.append(["rond", c, 19.0, Color("14181a")])
			_croix(t, c, 10.0, ROUGE if camp == 0 else VERT, 5.0)
	_legende(corps, t, 40, 1122, [["rond", d.teintes[0], str(d.clubs[0])], ["rond", d.teintes[1], str(d.clubs[1])], ["rond", VERT, "Prise"], ["rond", OR, "Contre"], ["rond", ROUGE, "Perdue"]])

static func _a_pied(t: Toile, corps: Control, d: Dictionary) -> void:
	var zone := Rect2(330, 212, 1500, 830)
	var px := _terrain(t, corps, zone)
	var couloir := zone.size.y / 6.0
	var i := 0
	for camp in 2:
		for num: int in [10, 9, 15]:
			var y := zone.position.y + i * couloir
			if i > 0: t.ops.append(["ligne", Vector2(36, y), Vector2(LARGEUR - 36, y), Color(1, 1, 1, .35 if i == 3 else .12), 5.0 if i == 3 else 2.0])
			var base := y + couloir - 24.0
			_pion(t, corps, Vector2(76, y + couloir / 2.0), 32.0, d.teintes[camp], num)
			_texte(corps, 122, y + couloir / 2.0 + 2, str(d.noms[camp][num - 1]), 28, ENCRE, 800, 200)
			_texte(corps, 122, y + couloir / 2.0 + 34, "◀" if camp == 1 else "▶", 22, d.teintes[camp].lightened(.2), 800)
			var coups: Array = (d.pied as Array).filter(func(k: Array) -> bool: return int(k[0]) == camp and int(k[1]) == num)
			var metres := 0.0
			var rang := 0
			for k: Array in coups:
				var de: float = k[2]
				var vers: float = k[3]
				metres += absf(vers - de)
				var h := 40.0 + (rang % 3) * 24.0
				_vol(t, Vector2(px.call(de), base - (rang % 2) * 10.0), Vector2(px.call(vers), base - (rang % 2) * 10.0), h, ISSUES[k[4]][0], 5.0)
				rang += 1
			_gros(corps, 1900, y + couloir / 2.0 + 16, str(coups.size()), 52, ENCRE, 90, HORIZONTAL_ALIGNMENT_CENTER)
			_gros(corps, LARGEUR - 40, y + couloir / 2.0 + 10, "%d m" % roundi(metres), 34, ENCRE2, 130, HORIZONTAL_ALIGNMENT_RIGHT)
			i += 1
	var leg: Array = []
	for cle: String in ISSUES: leg.append(["trait", ISSUES[cle][0], ISSUES[cle][1]])
	_legende(corps, t, 40, 1122, leg)

## Zones des rucks : colonnes miroir (nous au-dessus de l'axe, eux en dessous), ballons grattés en pastilles or.
static func _zones_rucks(t: Toile, corps: Control, d: Dictionary, zone: Rect2, e: float) -> void:
	var px := _terrain(t, corps, zone)
	var bornes := [0.0, 22.0, 50.0, 78.0, 100.0]
	var maxi := 1.0
	for camp in 2:
		for v: Variant in d.rucks.contacts[camp]: maxi = maxf(maxi, float(v))
	var axe := zone.position.y + zone.size.y / 2.0
	t.ops.append(["ligne", Vector2(zone.position.x, axe), Vector2(zone.end.x, axe), Color(0, 0, 0, .5), 4.0])
	var libre := zone.size.y / 2.0 - 78.0 * e
	for z in 4:
		var a: float = px.call(bornes[z])
		var b: float = px.call(bornes[z + 1])
		var cx := (a + b) / 2.0
		var large := minf(150.0 * e, (b - a) * 0.55)
		for camp in 2:
			var n := int(d.rucks.contacts[camp][z])
			var h := maxf(8.0, libre * n / maxi)
			var haut := axe - 4.0 - h if camp == 0 else axe + 4.0
			t.ops.append(["boite", Rect2(cx - large / 2.0, haut, large, h), d.teintes[camp], 8])
			_gros(corps, cx, haut - 10 if camp == 0 else haut + h + 46 * e, str(n), int(48 * e), ENCRE, 160, HORIZONTAL_ALIGNMENT_CENTER)
			var g := int(d.rucks.grattes[camp][z])
			for i in g:
				var p := Vector2(cx + large / 2.0 + 24 * e, (axe - 28 * e - i * 36 * e) if camp == 0 else (axe + 28 * e + i * 36 * e))
				t.ops.append(["rond", p, 15.0 * e, OR])
				_centre(corps, p.x, p.y + 7 * e, "↺", int(22 * e), Color("14181a"), 800, 40)

## Fautes au ruck en barres miroir : commises par nous à gauche, par eux à droite.
static func _fautes_rucks(t: Toile, corps: Control, d: Dictionary, x: float, y: float, w: float, pas: float, taille: int) -> void:
	var cx := x + w / 2.0
	var milieu := w * 0.34
	var unite := (w / 2.0 - milieu / 2.0 - 50.0) / 3.0
	var i := 0
	for f: Array in d.rucks.fautes:
		var yy := y + i * pas
		_centre(corps, cx, yy + taille * 0.85, str(f[0]), taille, ENCRE, 700, milieu)
		for camp in 2:
			var n := int(f[1 + camp])
			var l := unite * n
			var bx := cx - milieu / 2.0 - l if camp == 0 else cx + milieu / 2.0
			if n > 0: t.ops.append(["boite", Rect2(bx, yy, l, taille + 6), d.teintes[camp], 6])
			_gros(corps, bx - 28 if camp == 0 else bx + l + 28, yy + taille, str(n), taille + 6, ENCRE if n > 0 else ENCRE3, 44, HORIZONTAL_ALIGNMENT_CENTER)
		i += 1

static func _a_rucks(t: Toile, corps: Control, d: Dictionary) -> void:
	_zones_rucks(t, corps, d, Rect2(36, 212, 1320, 520), 1.0)
	# Soutiens : les six plus présents de chaque camp.
	var x := 1396.0
	for camp in 2:
		var y := 212.0 if camp == 0 else 520.0
		_gros(corps, x, y + 28, str(d.clubs[camp]).to_upper(), 24, d.teintes[camp].lightened(.3), 460)
		_texte(corps, LARGEUR - 36 - 150, y + 26, "SOUTIENS", 18, ENCRE3, 800)
		var ordre: Array = range(15)
		ordre.sort_custom(func(a: int, b: int) -> bool: return int(d.rucks.soutiens[camp][a]) > int(d.rucks.soutiens[camp][b]))
		for i in 5:
			var n: int = ordre[i]
			var yy := y + 46.0 + i * 48.0
			_gros(corps, x + 20, yy + 28, str(n + 1), 28, ENCRE2, 40, HORIZONTAL_ALIGNMENT_CENTER)
			_texte(corps, x + 52, yy + 28, str(d.noms[camp][n]), 26, ENCRE, 700, 240)
			var v := int(d.rucks.soutiens[camp][n])
			t.ops.append(["boite", Rect2(x + 300, yy + 8, 300, 22), CASE, 6])
			t.ops.append(["boite", Rect2(x + 300, yy + 8, 300 * v / 30.0, 22), d.teintes[camp], 6])
			_gros(corps, LARGEUR - 36, yy + 30, str(v), 30, ENCRE, 60, HORIZONTAL_ALIGNMENT_RIGHT)
	_centre(corps, 696, 800, "FAUTES AU RUCK", 24, ENCRE2, 800, 400)
	_fautes_rucks(t, corps, d, 36, 826, 1320, 50, 24)
	# Gratteurs.
	_gros(corps, x, 850, "BALLONS GRATTÉS", 24, OR, 400)
	for camp in 2:
		var i := 0
		for n: int in d.rucks.voleurs[camp]:
			var cx := x + 60.0 + i * 220.0
			var cy := 920.0 + camp * 128.0
			_pion(t, corps, Vector2(cx, cy), 32.0, d.teintes[camp], n)
			_gros(corps, cx + 44, cy + 14, "×%d" % d.rucks.voleurs[camp][n], 40, OR)
			_centre(corps, cx + 24, cy + 62, str(d.noms[camp][n - 1]), 22, ENCRE, 700, 200)
			i += 1

# --- B : tout sur une page, le terrain au centre ----------------------------------------------------------------------

static func _page_unique(corps: Control, d: Dictionary) -> void:
	var t := _toile(corps, Rect2(0, 0, LARGEUR, HAUTEUR))
	# Colonne gauche : la mêlée.
	_gros(corps, 36, 134, "MÊLÉE", 34)
	for camp in 2: _gros(corps, 460 + camp * 100, 134, "%d/%d" % [d.melee.total[camp][1], d.melee.total[camp][0]], 34, d.teintes[camp].lightened(.25), 100, HORIZONTAL_ALIGNMENT_RIGHT)
	_face_a_face(t, corps, d, 298, 340, 0.8, 24, false)
	for c: Array in [[155.0, "GAUCHE", d.melee.gauche], [441.0, "DROITE", d.melee.droite]]:
		_centre(corps, c[0], 540, str(c[1]), 22, ENCRE2, 800, 200)
		_gros(corps, c[0] - 56, 604, str(c[2][0]), 66, d.teintes[0].lightened(.25), 90, HORIZONTAL_ALIGNMENT_CENTER)
		_centre(corps, c[0], 592, "–", 36, ENCRE3, 800, 30)
		_gros(corps, c[0] + 56, 604, str(c[2][1]), 66, d.teintes[1].lightened(.15), 90, HORIZONTAL_ALIGNMENT_CENTER)
	_centre(corps, 298, 632, "PÉNALITÉS", 18, ENCRE3, 800, 200)
	t.ops.append(["ligne", Vector2(600, 108), Vector2(600, 1118), FILET, 2.0])
	# Colonne droite : la touche, de la ligne (en haut) vers le fond.
	var xt := LARGEUR - 560.0
	t.ops.append(["ligne", Vector2(xt - 24, 108), Vector2(xt - 24, 1118), FILET, 2.0])
	_gros(corps, xt, 134, "TOUCHE", 34)
	for camp in 2: _gros(corps, LARGEUR - 136 + camp * 100, 134, "%d/%d" % [d.touche.total[camp][1], d.touche.total[camp][0]], 34, d.teintes[camp].lightened(.25), 100, HORIZONTAL_ALIGNMENT_RIGHT)
	for camp in 2:
		var cx := xt + 130.0 + camp * 272.0
		t.ops.append(["boite", Rect2(cx - 128, 160, 256, 470), HERBE if camp == 0 else HERBE2, 14])
		t.ops.append(["ligne", Vector2(cx - 128, 244), Vector2(cx + 128, 244), Color.WHITE, 5.0])
		_pion(t, corps, Vector2(cx - 86, 206), 26.0, d.teintes[camp], 2)
		_texte(corps, cx - 52, 204, str(d.noms[camp][1]), 22, ENCRE, 800, 172)
		_texte(corps, cx - 52, 232, "%d/%d lancers" % [d.touche.lanceur[camp][0], d.touche.lanceur[camp][1]], 18, ENCRE2, 700, 172)
		var i := 0
		for s: Array in d.touche.sauteurs[camp]:
			var num := int(s[0])
			var y := 288.0 + i * 74.0
			var actif := int(s[1]) + int(s[2]) + int(s[3]) > 0
			_pion(t, corps, Vector2(cx - 92, y), 28.0, d.teintes[camp] if actif else (d.teintes[camp] as Color).darkened(.45), num)
			_texte(corps, cx - 54, y - 4, str(d.noms[camp][num - 1]), 22, ENCRE if actif else ENCRE3, 800, 176)
			if actif:
				var n := int(s[1]) + int(s[2]) + int(s[3])
				_ballons(t, cx - 54 + 8.0 + (n - 1) * 9.6, y + 20, int(s[1]), int(s[2]), int(s[3]), 8.0)
			i += 1
	_legende(corps, t, xt + 4, 668, [["rond", VERT, "Prise"], ["rond", OR, "Contre"], ["rond", ROUGE, "Perdue"]])
	# Centre : le jeu au pied sur le terrain.
	var largeur := xt - 24 - 600 - 48
	_gros(corps, 624, 134, "JEU AU PIED", 34)
	var leg: Array = []
	for cle: String in ISSUES: leg.append(["trait", ISSUES[cle][0], ISSUES[cle][1]])
	_legende(corps, t, 848, 132, leg)
	var zone := Rect2(624, 160, largeur, 486)
	var px := _terrain(t, corps, zone)
	var milieu := zone.position.y + zone.size.y / 2.0
	t.ops.append(["ligne", Vector2(zone.position.x, milieu), Vector2(zone.end.x, milieu), Color(0, 0, 0, .45), 4.0])
	for camp in 2:
		var haut := zone.position.y + camp * zone.size.y / 2.0
		t.ops.append(["boite", Rect2(zone.position.x + 10 if camp == 0 else zone.end.x - 190, haut + 10, 180, 34), d.teintes[camp], 17])
		_centre(corps, zone.position.x + 100 if camp == 0 else zone.end.x - 100, haut + 34, ("%s ▶" % d.clubs[0]) if camp == 0 else ("◀ %s" % d.clubs[1]), 19, _encre_sur(d.teintes[camp]), 800, 170)
		var rang := 0
		for k: Array in (d.pied as Array).filter(func(k: Array) -> bool: return int(k[0]) == camp):
			var y := haut + 86.0 + (rang % 5) * 36.0
			_vol(t, Vector2(px.call(float(k[2])), y), Vector2(px.call(float(k[3])), y), 30.0 + (rang % 3) * 10.0, ISSUES[k[4]][0], 4.0)
			rang += 1
	# Bas : rucks (zones puis fautes) et mêlées sur la longueur.
	t.ops.append(["ligne", Vector2(624, 694), Vector2(624 + largeur, 694), FILET, 2.0])
	_gros(corps, 624, 742, "RUCKS", 34)
	_zones_rucks(t, corps, d, Rect2(624, 766, largeur, 318), 0.7)
	_gros(corps, xt, 742, "FAUTES AU RUCK", 28)
	_fautes_rucks(t, corps, d, xt - 6, 776, 548, 54, 20)
	_gros(corps, 36, 700, "OÙ SE JOUENT LES MÊLÉES", 24, ENCRE2)
	# Terrain debout : leur en-but en haut, nos introductions à gauche, les leurs à droite.
	var m := Rect2(148, 726, 300, 380)
	t.ops.append(["boite", m, HERBE, 12])
	var py := func(x: float) -> float: return m.end.y - 16.0 - (m.size.y - 32.0) * x / 100.0
	for x: float in [0.0, 22.0, 50.0, 78.0, 100.0]:
		t.ops.append(["ligne", Vector2(m.position.x, py.call(x)), Vector2(m.end.x, py.call(x)), CRAIE, 2.0])
		if x > 0.0 and x < 100.0: _texte(corps, m.end.x + 10, py.call(x) + 7, "50" if x == 50.0 else "22", 18, ENCRE3, 800)
	for k: Array in d.melee.liste:
		var camp := int(k[1])
		var c := Vector2(m.position.x + (90.0 if camp == 0 else 210.0), py.call(float(k[0])))
		match str(k[2]):
			"gagnee": t.ops.append(["rond", c, 14.0, d.teintes[camp]])
			"volee": _croix(t, c, 11.0, ROUGE if camp == 0 else VERT, 5.0)
			_: t.ops.append(["anneau", c, 13.0, VERT if str(k[2]) == "pen_nous" else ROUGE, 0.0, TAU, 5.0])
	_legende(corps, t, 36, 1136, [["creux", VERT, "Pénalité pour"], ["creux", ROUGE, "contre"], ["croix", ROUGE, "Volée"]])
	_legende(corps, t, 624, 1136, [["rond", OR, "Ballon gratté"]])

# --- C : liste à la façon de l'Effectif, une ligne par joueur ----------------------------------------------------------

## État : « <camp>:<tri> » (camp 0 nous, 1 eux ; tri : num, melee, touche, pied, soutiens, grattes, fautes).
static func _liste(fond: Panel, corps: Control, d: Dictionary, etat: String) -> void:
	var camp := int(etat.get_slice(":", 0)) if etat.contains(":") else 0
	var tri := etat.get_slice(":", 1) if etat.contains(":") else "num"
	var t := _toile(corps, Rect2(0, 0, LARGEUR, HAUTEUR))
	var teinte: Color = d.teintes[camp]
	for k in 2:
		var x := 36.0 + k * 214.0
		var choisi := k == camp
		t.ops.append(["boite", Rect2(x, 104, 204, 76), Color("f2ecdc") if choisi else CASE, 14])
		t.ops.append(["boite", Rect2(x + 18, 124, 12, 36), d.teintes[k], 4])
		_gros(corps, x + 46, 154, str(d.clubs[k]).to_upper(), 30, Color("14181a") if choisi else ENCRE, 150)
		_bouton(corps, Rect2(x, 104, 204, 76), NOM + "Camp%d" % k, str(d.clubs[k]), func(): _redessiner(fond, corps, d, "c", "%d:%s" % [k, tri]))
	# Duel des deux clubs : une barre partagée par chiffre.
	var pieds := [0, 0]
	for k: Array in d.pied: pieds[int(k[0])] += 1
	var duels: Array = [["MÊLÉES", [d.melee.total[0][1], d.melee.total[1][1]], ["%d/%d" % [d.melee.total[0][1], d.melee.total[0][0]], "%d/%d" % [d.melee.total[1][1], d.melee.total[1][0]]]],
		["TOUCHES", [d.touche.total[0][1], d.touche.total[1][1]], ["%d/%d" % [d.touche.total[0][1], d.touche.total[0][0]], "%d/%d" % [d.touche.total[1][1], d.touche.total[1][0]]]],
		["COUPS DE PIED", pieds, [str(pieds[0]), str(pieds[1])]],
		["BALLONS GRATTÉS", [_somme(d.rucks.grattes[0]), _somme(d.rucks.grattes[1])], [str(_somme(d.rucks.grattes[0])), str(_somme(d.rucks.grattes[1]))]]]
	var w := (LARGEUR - 36 - 480 - 3 * 36) / 4.0
	for i in duels.size():
		var x := 480.0 + i * (w + 36.0)
		var v: Array = duels[i][1]
		_gros(corps, x, 134, str(duels[i][2][0]), 34, ENCRE, 100)
		_centre(corps, x + w / 2.0, 130, str(duels[i][0]), 19, ENCRE2, 800, w - 150)
		_gros(corps, x + w, 134, str(duels[i][2][1]), 34, ENCRE, 100, HORIZONTAL_ALIGNMENT_RIGHT)
		var part := float(v[0]) / maxf(1.0, float(v[0]) + float(v[1]))
		t.ops.append(["boite", Rect2(x, 150, w * part - 3, 18), d.teintes[0], 6])
		t.ops.append(["boite", Rect2(x + w * part + 3, 150, w * (1.0 - part) - 3, 18), d.teintes[1], 6])
	# Colonnes : [clé, titre, x, largeur].
	var colonnes: Array = [["num", "N°", 36.0, 80.0], ["nom", "JOUEUR", 124.0, 330.0], ["melee", "MÊLÉE · PÉN. +/−", 470.0, 250.0], ["touche", "TOUCHE", 740.0, 280.0],
		["pied", "JEU AU PIED", 1040.0, 440.0], ["soutiens", "SOUTIENS AU RUCK", 1500.0, 280.0], ["grattes", "GRATTÉS", 1790.0, 130.0], ["fautes", "FAUTES", 1920.0, 124.0]]
	t.ops.append(["boite", Rect2(36, 198, LARGEUR - 72, 44), Color("14181a"), 8])
	for c: Array in colonnes:
		var choisi := str(c[0]) == tri
		_texte(corps, float(c[2]) + 14, 228, str(c[1]) + (" ▼" if choisi and tri != "num" else ""), 19, OR if choisi else ENCRE2, 800, float(c[3]) - 16)
		if str(c[0]) != "nom":
			var cle := str(c[0])
			_bouton(corps, Rect2(c[2], 198, c[3], 44), NOM + "Tri_" + cle, str(c[1]), func(): _redessiner(fond, corps, d, "c", "%d:%s" % [camp, cle]))
	var gauche: Array = d.melee.gauche
	var droite: Array = d.melee.droite
	# Pénalités de mêlée imputées par première ligne (nous : 1 à gauche, 3 à droite ; eux : en miroir).
	var pen := {1: [gauche[0], gauche[1]] if camp == 0 else [droite[1], droite[0]], 3: [droite[0], droite[1]] if camp == 0 else [gauche[1], gauche[0]]}
	var sauteurs := {}
	for s: Array in d.touche.sauteurs[camp]: sauteurs[int(s[0])] = s
	var coups := {}
	for k: Array in d.pied:
		if int(k[0]) == camp:
			if not coups.has(int(k[1])): coups[int(k[1])] = []
			coups[int(k[1])].append(k)
	var valeur := func(n: int) -> float:
		match tri:
			"melee": return float(pen[n][0]) - float(pen[n][1]) + 100.0 if pen.has(n) else 0.0
			"touche": return float(d.touche.lanceur[camp][1]) if n == 2 else (float(sauteurs[n][1] + sauteurs[n][3]) if sauteurs.has(n) else -1.0)
			"pied": return float((coups.get(n, []) as Array).size())
			"soutiens": return float(d.rucks.soutiens[camp][n - 1])
			"grattes": return float(d.rucks.voleurs[camp].get(n, 0))
			"fautes": return float(d.rucks.fautifs[camp].get(n, 0))
		return float(-n)
	var ordre: Array = range(1, 16)
	ordre.sort_custom(func(a: int, b: int) -> bool:
		var va: float = valeur.call(a)
		var vb: float = valeur.call(b)
		return va > vb if va != vb else a < b)
	var r := _toile(corps, Rect2(0, 0, LARGEUR, HAUTEUR))
	var i := 0
	for n: int in ordre:
		var y := 248.0 + i * 57.0
		var cy := y + 27.0
		if i % 2 == 0: r.ops.append(["boite", Rect2(36, y, LARGEUR - 72, 54), Color(0, 0, 0, .22), 8])
		var zone := _bouton(corps, Rect2(36, y, LARGEUR - 72, 54), NOM + "Ligne%d" % n, str(d.noms[camp][n - 1]), func(): pass)
		zone.mouse_default_cursor_shape = Control.CURSOR_ARROW
		r.ops.append(["boite", Rect2(52, y + 9, 46, 38), teinte, 8])
		_gros(corps, 75, cy + 11, str(n), 28, _encre_sur(teinte), 46, HORIZONTAL_ALIGNMENT_CENTER)
		_texte(corps, 138, cy + 10, str(d.noms[camp][n - 1]), 30, ENCRE, 700, 320)
		# Mêlée : pastilles vertes (obtenues) et rouges (concédées) des piliers, total du pack sur le talonneur.
		if pen.has(n):
			var x := 484.0
			for k in int(pen[n][0]):
				r.ops.append(["rond", Vector2(x + 12, cy), 12.0, VERT])
				x += 30.0
			for k in int(pen[n][1]):
				r.ops.append(["rond", Vector2(x + 12, cy), 12.0, ROUGE])
				x += 30.0
			_texte(corps, 640, cy + 8, "gauche" if n == 1 else "droit", 20, ENCRE3, 700)
		if n == 2:
			var l: Array = d.touche.lanceur[camp]
			_jauge(r, corps, 754, cy, 160, float(l[0]) / maxf(1.0, float(l[1])), VERT)
			_gros(corps, 928, cy + 11, "%d/%d" % [l[0], l[1]], 28, ENCRE)
		elif sauteurs.has(n):
			var s: Array = sauteurs[n]
			var total := int(s[1]) + int(s[2]) + int(s[3])
			if total > 0: _ballons(r, 754.0 + 12.0 + (total - 1) * 13.2, cy, int(s[1]), int(s[2]), int(s[3]), 11.0)
		if coups.has(n):
			var mini := Rect2(1054, y + 5, 330, 44)
			r.ops.append(["boite", mini, HERBE, 6])
			for x: float in [22.0, 50.0, 78.0]: r.ops.append(["ligne", Vector2(mini.position.x + mini.size.x * x / 100.0, mini.position.y), Vector2(mini.position.x + mini.size.x * x / 100.0, mini.end.y), Color(1, 1, 1, .3), 2.0])
			var rang := 0
			var metres := 0.0
			for k: Array in coups[n]:
				var de: float = k[2] if camp == 0 else 100.0 - float(k[2])
				var vers: float = k[3] if camp == 0 else 100.0 - float(k[3])
				metres += absf(vers - de)
				var yy := mini.position.y + 7.0 + (rang % 5) * 7.6
				r.ops.append(["ligne", Vector2(mini.position.x + mini.size.x * de / 100.0, yy), Vector2(mini.position.x + mini.size.x * vers / 100.0, yy), ISSUES[k[4]][0], 4.5])
				r.ops.append(["rond", Vector2(mini.position.x + mini.size.x * vers / 100.0, yy), 5.0, ISSUES[k[4]][0]])
				rang += 1
			_gros(corps, 1398, cy + 11, "%d · %d m" % [(coups[n] as Array).size(), roundi(metres)], 26, ENCRE, 100)
		var v := int(d.rucks.soutiens[camp][n - 1])
		_jauge(r, corps, 1514, cy, 200, v / 30.0, teinte)
		_gros(corps, 1730, cy + 11, str(v), 28, ENCRE)
		var g := int(d.rucks.voleurs[camp].get(n, 0))
		for k in g: r.ops.append(["rond", Vector2(1816 + k * 30, cy), 12.0, OR])
		var f := int(d.rucks.fautifs[camp].get(n, 0))
		for k in f: r.ops.append(["boite", Rect2(1936 + k * 28, cy - 14, 20, 28), ROUGE, 4])
		i += 1
	var leg: Array = []
	for cle: String in ISSUES: leg.append(["trait", ISSUES[cle][0], ISSUES[cle][1]])
	_legende(corps, t, 1054, 1140, leg)
	_legende(corps, t, 470, 1140, [["rond", VERT, "Pris, obtenu"], ["rond", ROUGE, "Perdu, concédé"], ["rond", OR, "Contre, gratté"]])

static func _jauge(t: Toile, _corps: Control, x: float, cy: float, w: float, part: float, teinte: Color) -> void:
	t.ops.append(["boite", Rect2(x, cy - 9, w, 18), Color(1, 1, 1, .10), 9])
	t.ops.append(["boite", Rect2(x, cy - 9, maxf(18.0, w * clampf(part, 0.0, 1.0)), 18), teinte, 9])
