extends RefCounted
## Fenêtre des statistiques détaillées du match, tout sur une page (présentation B, choix de Léo) : mêlée côté par
## côté, jeu au pied sur le terrain, touche par sauteur, rucks par zone et fautes au ruck. Ouverte par-dessus le match
## 2D (lien « Stats » de la barre), le match continue derrière et les chiffres suivent l'image.
##
## Chiffres : uniquement les faits du journal du moteur déjà montrés par le terrain 2D (`_montre().events`, voir
## match_etat_montre.gd). Deux répartitions seulement sont déduites, sans tirage et sans rien renvoyer au moteur :
## le côté de la mêlée (gauche / droite) d'une pénalité de mêlée et le sauteur d'une touche, d'après les notes du match
## des joueurs concernés ; leurs totaux sont ceux du journal. Coordonnées en unités du gabarit (2248 × 1230).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")

const NOM := "MatchStatsDetail"
const LARGEUR := 2080.0
const HAUTEUR := 1150.0
## Encres du fond anthracite (match_menu_joueur.gd, PAL).
const ENCRE := Color("f2ecdc")
const ENCRE2 := Color("b9c0c4")
const ENCRE3 := Color("9aa2a7")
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
## Fautes au ruck : `detail` de la pénalité (dist/arbitrage.js) et libellé.
const FAUTES_RUCK := [["ruck-offside", "Hors-jeu"], ["ruck-side-entry", "Entrée sur le côté"], ["ruck-hands", "Mains au sol"],
	["holding", "Ballon tenu"], ["not-release", "Non libéré"], ["sealing", "Couché sur le ballon"]]
## Sorties en touche jouées au pied (`cause` du fait « touch ») ; « carry-touch » (porteur poussé) n'en est pas une.
const TOUCHES_AU_PIED := ["direct-touch", "indirect-touch", "penalty-touch", "period-end"]
## Sauteurs (numéro → poids de départ) : les deux deuxièmes lignes d'abord, puis les troisièmes lignes.
const SAUTEURS := {4: 1.0, 5: 1.0, 6: 0.55, 7: 0.3, 8: 0.35}
## Faits sans effet sur une phase de conquête en cours (lus entre l'annonce et son issue).
const NEUTRES := ["sub", "tactic", "advantage", "card", "break"]

# --- Relevé (faits du journal → chiffres) ---------------------------------------------------------------------------

## Abscisse vue de notre côté : notre en-but à 0, le leur à 100 (le camp 0 du moteur attaque vers 100).
static func _x(v: Variant, nous: int) -> float:
	var x := clampf(float(v), 0.0, 100.0)
	return x if nous == 0 else 100.0 - x

static func _zone(x: float) -> int:
	return 0 if x < 22.0 else 1 if x < 50.0 else 2 if x < 78.0 else 3

static func _point(s: Dictionary, cle: String) -> float:
	var p: Variant = s.get(cle)
	return float((p as Dictionary).get("x", 50.0)) if p is Dictionary else 50.0

## Chiffres du match d'après les faits `events` (déjà bornés à l'image). `nous` : camp du moteur du club dirigé ;
## `notes` : [[15 notes de notre XV], [15 notes du leur]] (numéro − 1), pour les deux répartitions déduites.
## Camps du résultat : 0 = nous, 1 = eux.
static func releve(events: Array, nous: int, notes: Array) -> Dictionary:
	var r := {"melee": {"total": [[0, 0], [0, 0]], "pen": [0, 0], "liste": []},
		"touche": {"total": [[0, 0], [0, 0]], "lanceur": [[0, 0, 0], [0, 0, 0]]},
		"pied": [], "rucks": {"contacts": [[0, 0, 0, 0], [0, 0, 0, 0]], "grattes": [[0, 0, 0, 0], [0, 0, 0, 0]], "fautes": []}}
	var fautes := {}
	for f: Array in FAUTES_RUCK: fautes[f[0]] = [0, 0]
	var sauts: Array = []
	var attente := {}
	for e: Variant in events:
		if not e is Dictionary or not (e as Dictionary).get("scene") is Dictionary: continue
		var s: Dictionary = e.scene
		var kind := str(s.get("kind", ""))
		var type := str(e.get("type", ""))
		var t := int(s.get("team", -1))
		var k := 0 if t == nous else 1
		var minute := int(e.get("min", 0))
		# Annonce d'une mêlée ou d'une touche : son issue est le fait suivant.
		if kind in ["scrum", "lineout"] and type == "setup":
			attente = {"kind": kind, "k": k, "x": _x(_point(s, "from"), nous), "min": minute}
			continue
		# Mêlée non disputée : gagnée par l'équipe qui introduit (après son annonce, ou seule).
		if kind == "scrum" and type == "play":
			var x := float(attente.get("x", _x(_point(s, "from"), nous))) if str(attente.get("kind", "")) == "scrum" else _x(_point(s, "from"), nous)
			_melee(r, k, x, "gagnee", minute)
			attente = {}
			continue
		if not attente.is_empty():
			var issue := ""
			if kind == "setpiece-win": issue = "gagnee"
			elif kind == "setpiece-loss": issue = "pas_droit" if str(s.get("detail", "")) == "not-straight" else "volee"
			elif type == "penalty" or kind == "penalty": issue = "pen_nous" if k == 0 else "pen_eux"
			elif kind == "message" and str(s.get("loi", "")) == "coup-franc": issue = "coup_franc"
			if not issue.is_empty():
				var a := int(attente.k)
				if str(attente.kind) == "scrum": _melee(r, a, float(attente.x), issue, int(attente.min))
				else:
					r.touche.total[a][0] += 1
					r.touche.lanceur[a][1] += 1
					match issue:
						"gagnee":
							r.touche.total[a][1] += 1
							r.touche.lanceur[a][0] += 1
							sauts.append([a, 1])
						"volee":
							sauts.append([a, 2])
							sauts.append([1 - a, 3])
						"pas_droit": r.touche.lanceur[a][2] += 1
				attente = {}
			elif not kind in NEUTRES and kind != "message": attente = {}
			elif kind == "message" and not str(s.get("loi", "")).is_empty(): attente = {}
		match kind:
			"kick":
				var repris := s.get("possession") != null and int(s.possession) == t
				r.pied.append([k, 0, _x(_point(s, "from"), nous), _x(_point(s, "to"), nous), "repris" if repris else "rendu"])
			"touch":
				var cause := str(s.get("cause", ""))
				if cause == "50-22" or cause in TOUCHES_AU_PIED:
					r.pied.append([k, 0, _x(_point(s, "from"), nous), _x(_point(s, "to"), nous), "5022" if cause == "50-22" else "touche"])
			"carry": r.rucks.contacts[k][_zone(_x(_point(s, "to"), nous))] += 1
			"turnover": r.rucks.grattes[k][_zone(_x(_point(s, "from"), nous))] += 1
			"penalty":
				var detail := str(s.get("detail", ""))
				# Pénalité pour `k` : la faute est de l'autre camp.
				if fautes.has(detail): fautes[detail][1 - k] += 1
	for f: Array in FAUTES_RUCK: r.rucks.fautes.append([f[1], fautes[f[0]][0], fautes[f[0]][1]])
	# Côté de la mêlée : notre 1 face à leur 3 à gauche, notre 3 face à leur 1 à droite. Une pénalité pour nous va du
	# côté où notre pilier domine le plus (notes du match), une pénalité contre du côté où il est dominé.
	var n_nous: Array = notes[0] if notes.size() > 0 else []
	var n_eux: Array = notes[1] if notes.size() > 1 else []
	var ecart_g := _note(n_nous, 0) - _note(n_eux, 2)
	var ecart_d := _note(n_nous, 2) - _note(n_eux, 0)
	var pour := _repartir(int(r.melee.pen[0]), [maxf(.2, 1.0 + ecart_g), maxf(.2, 1.0 + ecart_d)])
	var contre := _repartir(int(r.melee.pen[1]), [maxf(.2, 1.0 - ecart_g), maxf(.2, 1.0 - ecart_d)])
	r.melee["gauche"] = [pour[0], contre[0]]
	r.melee["droite"] = [pour[1], contre[1]]
	# Sauteurs : chaque ballon de touche (pris, perdu, contré) va, dans l'ordre du match, au sauteur le plus en retard
	# sur sa part (poids du poste × note du match).
	var sauteurs: Array = [[], []]
	for camp in 2:
		var nums: Array = SAUTEURS.keys()
		var poids: Array = []
		for num: int in nums: poids.append(float(SAUTEURS[num]) * pow(maxf(1.0, _note(notes[camp] if notes.size() > camp else [], num - 1)) / 6.5, 2.0))
		var compte: Array = []
		for num: int in nums: compte.append([num, 0, 0, 0])
		var parts: Array = []
		for num: int in nums: parts.append(0)
		for saut: Array in sauts:
			if int(saut[0]) != camp: continue
			var j := _suivant(poids, parts)
			parts[j] += 1
			compte[j][int(saut[1])] += 1
		sauteurs[camp] = compte
	r.touche["sauteurs"] = sauteurs
	return r

static func _melee(r: Dictionary, k: int, x: float, issue: String, minute: int) -> void:
	r.melee.total[k][0] += 1
	if issue == "gagnee": r.melee.total[k][1] += 1
	if issue == "pen_nous": r.melee.pen[0] += 1
	if issue == "pen_eux": r.melee.pen[1] += 1
	r.melee.liste.append([x, k, issue, minute])

static func _note(notes: Array, i: int) -> float:
	return float(notes[i]) if i < notes.size() and (notes[i] is float or notes[i] is int) else 6.0

## Répartit `n` unités selon `poids` (méthode des plus forts quotients, égalité : le premier) : stable et sans tirage.
static func _repartir(n: int, poids: Array) -> Array:
	var parts: Array = []
	for p: Variant in poids: parts.append(0)
	for u in n: parts[_suivant(poids, parts)] += 1
	return parts

## Rang qui reçoit l'unité suivante : le plus fort quotient poids / (parts + 1), le premier à égalité.
static func _suivant(poids: Array, parts: Array) -> int:
	var meilleur := 0
	for j in poids.size():
		if float(poids[j]) / (parts[j] + 1.0) > float(poids[meilleur]) / (parts[meilleur] + 1.0): meilleur = j
	return meilleur

## Empreinte de ce que la fenêtre montre : elle se redessine quand l'image avance.
static func signature(montre: Dictionary) -> String:
	var events: Array = montre.get("events", []) if montre.get("events") is Array else []
	var direct: Dictionary = montre.get("direct", {}) if montre.get("direct") is Dictionary else {}
	return "%d|%s|%s" % [events.size(), str(direct.get("horlogeMontree", "")), str(montre.get("lineup", []).size())]

# --- Dessin ----------------------------------------------------------------------------------------------------------

## Dessin des formes (coordonnées du gabarit).
class Toile extends Control:
	var ops: Array = []
	func _draw() -> void:
		var k: float = preload("res://ui/immersive08/components.gd").density
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
		for o: Array in ops:
			match str(o[0]):
				"rect": draw_rect(o[1], o[2])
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

## Nom d'un joueur : un clic ouvre (ou referme) sa mini-fiche, comme ailleurs en match. `zone` : rectangle du nom.
static func _nom_cliquable(corps: Control, d: Dictionary, camp: int, rang: int, zone: Rect2) -> void:
	var ids: Array = d.ids[camp]
	var id := str(ids[rang]) if rang < ids.size() else ""
	var clic: Callable = d.get("clic", Callable())
	if id.is_empty() or not clic.is_valid(): return
	var b := Button.new()
	b.name = NOM + "Nom_%d_%d" % [camp, rang + 1]
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for etat: String in ["normal", "focus", "hover", "pressed"]: b.add_theme_stylebox_override(etat, StyleBoxEmpty.new())
	b.accessibility_name = str(d.noms[camp][rang])
	b.set_meta("player_id", id)
	b.pressed.connect(func(): clic.call(id, "squad" if camp == 0 else "adverse", b))
	corps.add_child(b)
	D.place(b, zone)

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

## Pose la fenêtre dans le panneau `fond` (données : `donnees`).
static func construire(fond: Panel, d: Dictionary) -> void:
	var corps := Control.new()
	corps.name = NOM + "Corps"
	corps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.add_child(corps)
	D.place(corps, Rect2(0, 0, LARGEUR, HAUTEUR))
	_entete(corps, d)
	_page(corps, d)
	fond.set_meta("stats", d)

## Redessine le contenu (l'image a avancé) ; la croix reste au-dessus.
static func actualiser(fond: Panel, d: Dictionary) -> void:
	var ancien := fond.get_node_or_null(NOM + "Corps")
	if ancien != null:
		fond.remove_child(ancien)
		ancien.queue_free()
	construire(fond, d)
	var croix := fond.find_child(NOM + "Fermer", false, false)
	if croix != null: fond.move_child(croix, -1)

## Données de la fenêtre : relevé du match montré, noms et identifiants des deux XV, couleurs, minute.
## `xv` : [[15 × {nom, id, note}], [15 × …]] (nous, eux) ; `clic(id, source, ancre)` : mini-fiche.
static func donnees(events: Array, nous: int, xv: Array, teintes: Array, clubs: Array, minute: String, clic: Callable = Callable()) -> Dictionary:
	var noms: Array = [[], []]
	var ids: Array = [[], []]
	var notes: Array = [[], []]
	for camp in 2:
		var liste: Array = xv[camp] if camp < xv.size() and xv[camp] is Array else []
		for n in 15:
			var j: Dictionary = liste[n] if n < liste.size() and liste[n] is Dictionary else {}
			noms[camp].append(nom_court(str(j.get("nom", ""))))
			ids[camp].append(str(j.get("id", "")))
			notes[camp].append(j.get("note"))
	var d := releve(events, nous, notes)
	d.merge({"noms": noms, "ids": ids, "teintes": teintes, "clubs": clubs, "minute": minute, "clic": clic}, true)
	return d

static func _entete(corps: Control, d: Dictionary) -> void:
	var titre := _gros(corps, 36, 64, "STATISTIQUES", 44)
	titre.name = NOM + "TitreTexte"
	var t := _toile(corps, Rect2(0, 0, LARGEUR, 100))
	t.ops.append(["boite", Rect2(300, 28, 92, 44), Color("2e3438"), 22])
	var minute := _centre(corps, 346, 60, str(d.minute), 28, ENCRE, 800, 90)
	minute.name = NOM + "Minute"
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
static func _terrain(t: Toile, parent: Node, zone: Rect2) -> Callable:
	var en_but := zone.size.x * 0.045
	var x0 := zone.position.x + en_but
	var w := zone.size.x - 2.0 * en_but
	var px := func(x: float) -> float: return x0 + w * x / 100.0
	t.ops.append(["boite", zone, Color("17402a"), 14])
	for i in 10: t.ops.append(["rect", Rect2(x0 + w * i / 10.0, zone.position.y, w / 10.0, zone.size.y), HERBE if i % 2 == 0 else HERBE2])
	for x: float in [0.0, 22.0, 50.0, 78.0, 100.0]:
		t.ops.append(["ligne", Vector2(px.call(x), zone.position.y), Vector2(px.call(x), zone.end.y), CRAIE, 3.0 if x in [0.0, 50.0, 100.0] else 2.0])
	for x: float in [40.0, 60.0]: t.ops.append(["tirets", Vector2(px.call(x), zone.position.y), Vector2(px.call(x), zone.end.y), Color(1, 1, 1, .22), 2.0])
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
	if dir == Vector2.ZERO: dir = Vector2.RIGHT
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

## Premières lignes vues de dessus : nous en bas, eux en haut (notre 1 face à leur 3 à gauche). `cx`, `cy` : impact.
static func _face_a_face(t: Toile, corps: Control, d: Dictionary, cx: float, cy: float, e: float, noms_taille: int) -> void:
	var ecart := 190.0 * e
	var r := 56.0 * e
	for i in 3:
		var x := cx + (i - 1) * ecart
		_pion(t, corps, Vector2(x, cy + r + 6.0), r, d.teintes[0], i + 1)
		_pion(t, corps, Vector2(x, cy - r - 6.0), r, d.teintes[1], 3 - i)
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
	_nom_cliquable(corps, d, camp, rang, Rect2(cx - largeur / 2.0, y, largeur, lh))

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

## Zones des rucks : colonnes miroir (nous au-dessus de l'axe, eux en dessous), ballons récupérés en pastilles or.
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
			var chiffre := _gros(corps, cx, haut - 10 if camp == 0 else haut + h + 46 * e, str(n), int(48 * e), ENCRE, 160, HORIZONTAL_ALIGNMENT_CENTER)
			chiffre.name = NOM + "Ruck_%d_%d" % [camp, z]
			var g := int(d.rucks.grattes[camp][z])
			# Au-delà de quatre, une pastille portant le nombre.
			for i in mini(g, 4):
				var p := Vector2(cx + large / 2.0 + 24 * e, (axe - 28 * e - i * 36 * e) if camp == 0 else (axe + 28 * e + i * 36 * e))
				t.ops.append(["rond", p, 15.0 * e, OR])
				_centre(corps, p.x, p.y + 7 * e, str(g) if g > 4 and i == 3 else "↺", int(22 * e), Color("14181a"), 800, 40)

## Fautes au ruck en barres miroir : commises par nous à gauche, par eux à droite.
static func _fautes_rucks(t: Toile, corps: Control, d: Dictionary, x: float, y: float, w: float, pas: float, taille: int) -> void:
	var cx := x + w / 2.0
	var milieu := w * 0.40
	var maxi := 3.0
	for f: Array in d.rucks.fautes: maxi = maxf(maxi, maxf(float(f[1]), float(f[2])))
	var unite := (w / 2.0 - milieu / 2.0 - 50.0) / maxi
	var i := 0
	for f: Array in d.rucks.fautes:
		var yy := y + i * pas
		_centre(corps, cx, yy + taille * 0.85, str(f[0]), taille, ENCRE, 700, milieu)
		for camp in 2:
			var n := int(f[1 + camp])
			var l := unite * n
			var bx := cx - milieu / 2.0 - l if camp == 0 else cx + milieu / 2.0
			if n > 0: t.ops.append(["boite", Rect2(bx, yy, l, taille + 6), d.teintes[camp], 6])
			var chiffre := _gros(corps, bx - 28 if camp == 0 else bx + l + 28, yy + taille, str(n), taille + 6, ENCRE if n > 0 else ENCRE3, 44, HORIZONTAL_ALIGNMENT_CENTER)
			chiffre.name = NOM + "Faute_%d_%d" % [i, camp]
		i += 1

## Tout sur une page : la mêlée à gauche, le jeu au pied au centre, la touche à droite ; rucks et fautes dessous.
static func _page(corps: Control, d: Dictionary) -> void:
	var t := _toile(corps, Rect2(0, 0, LARGEUR, HAUTEUR))
	# Colonne gauche : la mêlée.
	_gros(corps, 36, 134, "MÊLÉE", 34)
	for camp in 2:
		var total := _gros(corps, 460 + camp * 100, 134, "%d/%d" % [d.melee.total[camp][1], d.melee.total[camp][0]], 34, d.teintes[camp].lightened(.25), 100, HORIZONTAL_ALIGNMENT_RIGHT)
		total.name = NOM + "Melee_%d" % camp
	_face_a_face(t, corps, d, 298, 340, 0.8, 24)
	for c: Array in [[155.0, "GAUCHE", d.melee.gauche], [441.0, "DROITE", d.melee.droite]]:
		_centre(corps, c[0], 540, str(c[1]), 22, ENCRE2, 800, 200)
		var pour := _gros(corps, c[0] - 56, 604, str(c[2][0]), 66, d.teintes[0].lightened(.25), 90, HORIZONTAL_ALIGNMENT_CENTER)
		pour.name = NOM + "Cote_%s_0" % str(c[1]).to_lower()
		_centre(corps, c[0], 592, "–", 36, ENCRE3, 800, 30)
		var contre := _gros(corps, c[0] + 56, 604, str(c[2][1]), 66, d.teintes[1].lightened(.15), 90, HORIZONTAL_ALIGNMENT_CENTER)
		contre.name = NOM + "Cote_%s_1" % str(c[1]).to_lower()
	_centre(corps, 298, 632, "PÉNALITÉS", 18, ENCRE3, 800, 200)
	t.ops.append(["ligne", Vector2(600, 108), Vector2(600, 1118), FILET, 2.0])
	# Colonne droite : la touche, de la ligne (en haut) vers le fond.
	var xt := LARGEUR - 560.0
	t.ops.append(["ligne", Vector2(xt - 24, 108), Vector2(xt - 24, 1118), FILET, 2.0])
	_gros(corps, xt, 134, "TOUCHE", 34)
	for camp in 2:
		var total := _gros(corps, LARGEUR - 136 + camp * 100, 134, "%d/%d" % [d.touche.total[camp][1], d.touche.total[camp][0]], 34, d.teintes[camp].lightened(.25), 100, HORIZONTAL_ALIGNMENT_RIGHT)
		total.name = NOM + "Touche_%d" % camp
	for camp in 2:
		var cx := xt + 130.0 + camp * 272.0
		t.ops.append(["boite", Rect2(cx - 128, 160, 256, 470), HERBE if camp == 0 else HERBE2, 14])
		t.ops.append(["ligne", Vector2(cx - 128, 244), Vector2(cx + 128, 244), Color.WHITE, 5.0])
		_pion(t, corps, Vector2(cx - 86, 206), 26.0, d.teintes[camp], 2)
		_texte(corps, cx - 52, 204, str(d.noms[camp][1]), 22, ENCRE, 800, 172)
		_nom_cliquable(corps, d, camp, 1, Rect2(cx - 54, 180, 176, 30))
		var lancers := _texte(corps, cx - 52, 232, "%d/%d lancers" % [d.touche.lanceur[camp][0], d.touche.lanceur[camp][1]], 18, ENCRE2, 700, 172)
		lancers.name = NOM + "Lancers_%d" % camp
		var i := 0
		for s: Array in d.touche.sauteurs[camp]:
			var num := int(s[0])
			var y := 288.0 + i * 74.0
			var actif := int(s[1]) + int(s[2]) + int(s[3]) > 0
			_pion(t, corps, Vector2(cx - 92, y), 28.0, d.teintes[camp] if actif else (d.teintes[camp] as Color).darkened(.45), num)
			_texte(corps, cx - 54, y - 4, str(d.noms[camp][num - 1]), 22, ENCRE if actif else ENCRE3, 800, 176)
			_nom_cliquable(corps, d, camp, num - 1, Rect2(cx - 56, y - 28, 180, 30))
			if actif:
				var n := int(s[1]) + int(s[2]) + int(s[3])
				# Au-delà de dix ballons, ils se resserrent pour rester dans la colonne.
				var r := 8.0 if n <= 9 else 72.0 / (n * 1.2)
				_ballons(t, cx - 54 + r + (n - 1) * r * 1.2, y + 20, int(s[1]), int(s[2]), int(s[3]), r)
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
		var nombre := _gros(corps, zone.position.x + 210 if camp == 0 else zone.end.x - 236, haut + 38, str(rang), 26, ENCRE, 40, HORIZONTAL_ALIGNMENT_CENTER)
		nombre.name = NOM + "Pied_%d" % camp
	# Bas : rucks (zones puis fautes) et mêlées sur la longueur.
	t.ops.append(["ligne", Vector2(624, 694), Vector2(624 + largeur, 694), FILET, 2.0])
	_gros(corps, 624, 742, "RUCKS", 34)
	_zones_rucks(t, corps, d, Rect2(624, 766, largeur, 318), 0.7)
	_gros(corps, xt, 742, "FAUTES AU RUCK", 28)
	_fautes_rucks(t, corps, d, xt - 6, 776, 548, 52, 20)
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
			"pen_nous", "pen_eux": t.ops.append(["anneau", c, 13.0, VERT if str(k[2]) == "pen_nous" else ROUGE, 0.0, TAU, 5.0])
			_: t.ops.append(["anneau", c, 13.0, ENCRE3, 0.0, TAU, 3.0])
	_legende(corps, t, 36, 1136, [["creux", VERT, "Pénalité pour"], ["creux", ROUGE, "contre"], ["croix", ROUGE, "Volée"]])
	_legende(corps, t, 624, 1136, [["rond", OR, "Ballon récupéré"]])
