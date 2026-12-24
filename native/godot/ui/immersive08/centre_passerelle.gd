extends RefCounted
## Centre de formation › onglet Passerelle pro, « disposition 2 » (choix 35 de Léo, 07/12/2026 : grand escalier +
## registre à droite ; maquette captures/melanges-20261207/centre-passerelle-v2-2). À gauche, l'escalier : quatre marches
## de temps de jeu, les visages posés sur leur marche, une branche en pointillés vers le quai des prêts. À droite, le
## registre : les mêmes jeunes groupés par marche, du haut de l'escalier vers le bas, puis les prêts en cours.
## Marches tirées des vraies données (rien d'inventé) : Titulaire (XV de la feuille), Remplaçant (banc de la feuille),
## Hors groupe, Prêtable (moteur : seniors[].loanEligible). Minutes et matchs : squad[].minutes / appearances (saison).
## Un clic sur un visage ou une ligne choisit le jeune ; sa ligne s'ouvre (poste, âge, rôle au contrat, Prêter, Fiche).
## Un clic sur une marche ou une case du quai ne garde que ce groupe dans le registre (filtre ; second clic : tout).
const V = preload("res://ui/immersive08/centre_visuel.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/carnet_skin.gd")
const Charte = preload("res://ui/charte.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const Role = preload("res://ui/role_contrat.gd")
const Listes = preload("res://ui/immersive08/listes_joueurs.gd")
const Ferme = preload("res://ui/ferme.gd")

## Couleurs franches de la maquette (une par marche) ; les prêts en violet.
const VERT := Color("4fd08a")
const BLEU := Color("5aaef0")
const JAUNE := Color("e8c34f")
const ORANGE := Color("f39a3d")
const VIOLET := Color("ad8ff7")
const OR := Color("d7aa5a")
const OR_NOM := Color("f0cf62")
const PAN := Color("0b1517")
const ENCRE := Color("0b1517")

## Marches de bas en haut : [clé, libellé, icône, couleur].
const MARCHES := [["P", "Prêtable", "bus", ORANGE], ["B", "Hors groupe", "hourglass", JAUNE], ["R", "Remplaçant", "renew", BLEU], ["T", "Titulaire", "star", VERT]]
const PRETS_MAX := 3  # moteur : trois prêts en cours au plus (espoirs-parcours-v78-v81.js, loan)

## Gabarit de l'escalier (unités de la maquette), mis à l'échelle du panneau.
const EW := 1060.0
const EH := 820.0
const SOL := 650.0
const DX := 66.0
const DY := 86.0
const MW := 232.0
const MONTEE := 116.0
const H0 := 96.0
const VISAGE := 58.0
const PAS := 72.0
const VISIBLES := 15

const L_REGISTRE := 700.0
const ECART := 16.0

# --- Données ---------------------------------------------------------------------------------------------------------

## Jeunes pros (mêmes jeunes que l'ancienne page : 23 ans et moins ou prêtables), complétés par leur ligne d'effectif
## (lettres, visage, minutes, statut de la feuille) et rangés sur leur marche.
static func jeunes(ctx: Dictionary) -> Array:
	var effectif := {}
	for p: Variant in ctx.app.model.get("squad", []):
		if p is Dictionary: effectif[str(p.get("id", ""))] = p
	var liste: Array = []
	for s: Dictionary in ctx.data.get("seniors", []):
		if not (int(s.age) <= 23 or s.get("loanEligible", false)): continue
		var p: Dictionary = (effectif.get(str(s.id), {}) as Dictionary).duplicate()
		p.merge(s, true)
		p.marche = marche(p)
		liste.append(p)
	return liste

static func marche(p: Dictionary) -> String:
	var statut := str(p.get("status", ""))
	if statut == "Titulaire": return "T"
	if statut == "Remplaçant": return "R"
	if p.get("loanEligible", false): return "P"
	return "B"

static func _def(cle: String) -> Array:
	for m: Array in MARCHES:
		if m[0] == cle: return m
	return MARCHES[1]

static func _minutes(p: Dictionary) -> int:
	return int(p.get("minutes", 0)) if p.get("minutes") != null else 0

## Plus de minutes d'abord, puis le nom (ordre stable).
static func _par_minutes(a: Dictionary, b: Dictionary) -> bool:
	if _minutes(a) != _minutes(b): return _minutes(a) > _minutes(b)
	return V.nom_avant(a, b)

static func _cle(p: Dictionary, k: String) -> Variant:
	match k:
		"nom": return str(p.get("name", ""))
		"niv": return V.valeur(p, "rating")
		"pot": return V.valeur(p, "potential")
		"min": return _minutes(p)
		"mj": return int(p.get("appearances", 0)) if p.get("appearances") != null else 0
	return null

static func choisir(ctx: Dictionary, id: String) -> void:
	ctx.state.pro_choisi = "" if str(ctx.state.get("pro_choisi", "")) == id else id
	(ctx.reconstruire as Callable).call()

static func filtrer(ctx: Dictionary, valeur: String) -> void:
	ctx.state.marche_pro = "" if str(ctx.state.get("marche_pro", "")) == valeur else valeur
	(ctx.reconstruire as Callable).call()

static func preter(ctx: Dictionary, id: String) -> void:
	load("res://ui/immersive08/centre_onglets.gd")._fenetre_pret(ctx, id)

# --- Page ------------------------------------------------------------------------------------------------------------

static func construire(ctx: Dictionary, zone: Rect2) -> void:
	var tous := jeunes(ctx)
	tous.sort_custom(_par_minutes)
	var prets: Array = ctx.data.get("loans", [])
	var hotes := {}
	for cl: Dictionary in ctx.data.get("loanClubs", []): hotes[int(cl.id)] = str(cl.name)
	var choisi := str(ctx.state.get("pro_choisi", ""))
	if not tous.any(func(p: Dictionary): return str(p.get("id", "")) == choisi): choisi = ""
	var xr := V.LARGEUR - L_REGISTRE
	var gauche := D.panel(ctx.racine, Rect2(0, zone.position.y, xr - ECART, zone.size.y), "", "", "", "PasserelleEscalier")
	_escalier(ctx, gauche, Vector2(xr - ECART, zone.size.y), tous, prets, choisi)
	var droite := D.panel(ctx.racine, Rect2(xr, zone.position.y, L_REGISTRE, zone.size.y), "", "", "", "PasserelleRegistre")
	_registre(ctx, droite, Vector2(L_REGISTRE, zone.size.y), tous, prets, hotes, choisi)

# --- L'escalier ------------------------------------------------------------------------------------------------------

## Fond dessiné de l'escalier (marches, sol, branche et quai des prêts), en unités de la maquette.
class Dessin extends Control:
	var k := 1.0
	var formes: Array = []
	func _draw() -> void:
		var e := k * C.density
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(e, e))
		for f: Array in formes:
			match str(f[0]):
				"poly":
					var pts: PackedVector2Array = f[1]
					var cols: PackedColorArray = f[2]
					draw_polygon(pts, cols)
					# Bords nets : contour lissé de la même couleur.
					var boucle := pts.duplicate()
					boucle.append(pts[0])
					var cb := PackedColorArray()
					for i in boucle.size(): cb.append(cols[i % pts.size()] if cols.size() == pts.size() else cols[0])
					draw_polyline_colors(boucle, cb, 1.0, true)
				"trait": draw_polyline(f[1], f[2], f[3], true)
				"tirets":
					var pts: PackedVector2Array = f[1]
					for i in pts.size() - 1: _tirets(pts[i], pts[i + 1], f[2], f[3], f[4], f[5])
				"ellipse":
					var c: Vector2 = f[1]
					var r: Vector2 = f[2]
					var col: Color = f[3]
					for j in 6:
						var t := 1.0 - j / 6.0
						draw_colored_polygon(_ovale(c, r * t), Color(col, col.a * .22))
	func _tirets(a: Vector2, b: Vector2, col: Color, w: float, plein: float, vide: float) -> void:
		var l := a.distance_to(b)
		var d := (b - a) / maxf(l, .001)
		var x := 0.0
		while x < l:
			draw_line(a + d * x, a + d * minf(x + plein, l), col, w, true)
			x += plein + vide
	static func _ovale(c: Vector2, r: Vector2) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in 40: pts.append(c + Vector2(cos(TAU * i / 40.0) * r.x, sin(TAU * i / 40.0) * r.y))
		return pts

## Silhouette d'un jeune posé sur sa marche : ombre, buste de la couleur de la marche, halo doré s'il est choisi.
class Corps extends Control:
	var k := 1.0
	var s := 58.0
	var teinte := Color.WHITE
	var choisi := false
	func _draw() -> void:
		var e := k * C.density
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(e, e))
		var bw := s * 1.18
		var bh := s * .64
		var haut := s * .76
		var h := haut + bh
		for j in 4:
			var t := 1.0 - j / 5.0
			draw_colored_polygon(Dessin._ovale(Vector2(bw / 2.0, h - 1.0), Vector2(bw * .44, 6.0) * t + Vector2(2, 1)), Color(0, 0, 0, .14))
		var pts := PackedVector2Array([Vector2(bw * .5 - s * .36, haut), Vector2(bw * .5 + s * .36, haut)])
		pts.append_array(_courbe(Vector2(bw * .5 + s * .36, haut), Vector2(bw - 2, haut + 2), Vector2(bw - 1, haut + bh * .62)))
		pts.append_array([Vector2(bw - 1, h), Vector2(1, h), Vector2(1, haut + bh * .62)])
		pts.append_array(_courbe(Vector2(1, haut + bh * .62), Vector2(2, haut + 2), Vector2(bw * .5 - s * .36, haut)))
		draw_colored_polygon(pts, PAN.lerp(teinte, .55))
		var boucle := pts.duplicate()
		boucle.append(pts[0])
		draw_polyline(boucle, teinte, 2.2, true)
		if choisi:
			var c := Vector2(bw / 2.0, s / 2.0)
			draw_arc(c, s / 2.0 + 9.0, 0, TAU, 64, Color(OR, .18), 8.0, true)
			draw_arc(c, s / 2.0 + 5.0, 0, TAU, 64, Color(OR, .4), 4.0, true)
			draw_arc(c, s / 2.0 + 2.0, 0, TAU, 64, OR, 4.0, true)
			draw_colored_polygon(PackedVector2Array([Vector2(bw / 2.0 - 7, -12), Vector2(bw / 2.0 + 7, -12), Vector2(bw / 2.0, -5)]), OR)
	static func _courbe(a: Vector2, c: Vector2, b: Vector2) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in range(1, 11):
			var t := i / 10.0
			pts.append(a.lerp(c, t).lerp(c.lerp(b, t), t))
		return pts

static func _poly(pts: Array, cols: Array) -> Array:
	return ["poly", PackedVector2Array(pts), PackedColorArray(cols)]

static func _escalier(ctx: Dictionary, panneau: Control, taille: Vector2, tous: Array, prets: Array, choisi: String) -> void:
	var k := minf((taille.x - 40.0) / EW, (taille.y - 28.0) / EH)
	var o := Vector2((taille.x - EW * k) / 2.0, (taille.y - EH * k) / 2.0)
	var dessin := Dessin.new()
	dessin.name = "PasserelleDessin"
	dessin.k = k
	dessin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panneau.add_child(dessin)
	D.place(dessin, Rect2(o, Vector2(EW, EH) * k))
	var f: Array = dessin.formes
	var x0 := EW - 4.0 * MW - 4.0
	f.append(["ellipse", Vector2(x0 + 470, SOL + 6), Vector2(560, 20), Color(0, 0, 0, .5)])
	f.append(_poly([Vector2(0, SOL), Vector2(EW, SOL), Vector2(EW, SOL + 1.5), Vector2(0, SOL + 1.5)], [Color(Charte.IVOIRE, .10)]))
	var total_max := 1
	var par_marche := {}
	for m: Array in MARCHES:
		var ps := tous.filter(func(p: Dictionary): return p.marche == m[0])
		par_marche[m[0]] = ps
		total_max = maxi(total_max, ps.reduce(func(a: int, p: Dictionary): return a + _minutes(p), 0))
	var gens: Array = []  # [pieds, joueur, couleur, cx, s]
	var x := x0
	var filtre := str(ctx.state.get("marche_pro", ""))
	for i in MARCHES.size():
		var m: Array = MARCHES[i]
		var c: Color = m[3]
		var h := H0 + i * MONTEE
		var hp := H0 + (i - 1) * MONTEE if i > 0 else 0.0
		var y := SOL - h
		f.append(_poly([Vector2(x, SOL - hp), Vector2(x, y), Vector2(x - DX, y - DY), Vector2(x - DX, SOL - hp - DY)], [PAN.lerp(c, .62)]))
		var cy := (y + SOL - hp) / 2.0 - DY / 2.0 + 5.0
		var cx := x - DX / 2.0
		f.append(["trait", PackedVector2Array([Vector2(cx - 11, cy + 6), Vector2(cx, cy - 6), Vector2(cx + 11, cy + 6)]), c.lerp(Color.WHITE, .75), 4.0])
		f.append(_poly([Vector2(x, y), Vector2(x + MW, y), Vector2(x + MW - DX, y - DY), Vector2(x - DX, y - DY)], [c, c, PAN.lerp(c, .72), PAN.lerp(c, .72)]))
		f.append(_poly([Vector2(x, y), Vector2(x + MW, y), Vector2(x + MW - 5, y - 5), Vector2(x - 4, y - 5)], [c.lerp(Color.WHITE, .45)]))
		f.append(_poly([Vector2(x, y), Vector2(x + MW, y), Vector2(x + MW, SOL), Vector2(x, SOL)], [PAN.lerp(c, .46), PAN.lerp(c, .46), PAN.lerp(c, .18), PAN.lerp(c, .18)]))
		f.append(_poly([Vector2(x, y), Vector2(x + MW, y), Vector2(x + MW, y + 4), Vector2(x, y + 4)], [c]))
		if i < 3: f.append(_poly([Vector2(x + MW - 1, y), Vector2(x + MW + 1, y), Vector2(x + MW + 1, SOL), Vector2(x + MW - 1, SOL)], [Color(0, 0, 0, .35)]))
		var ps: Array = par_marche[m[0]]
		var mn: int = ps.reduce(func(a: int, p: Dictionary): return a + _minutes(p), 0)
		# Face avant : nom de la marche, effectif, minutes et jauge ; un clic ne garde que cette marche dans le registre.
		var face := V.zone_cliquable(panneau, Rect2(o + Vector2(x, y + 4) * k, Vector2(MW, h - 4) * k), func(): filtrer(ctx, str(m[0])), "PasserelleMarche_" + str(m[0]), str(m[1]), 0)
		if filtre == m[0]: face.add_theme_stylebox_override("normal", V.plat(Color(Charte.IVOIRE, .1), c, 2, 0))
		V.icone(panneau, Rect2(o + Vector2(x + 14, y + 16) * k, Vector2(24, 24) * k), str(m[2]), c)
		var nom := V.chiffre(panneau, o.x + (x + 46) * k, o.y + (y + 38) * k, str(m[1]).to_upper(), roundi(24 * k), c)
		nom.name = "PasserelleMarcheNom_" + str(m[0])
		var n := V.chiffre(panneau, o.x + (x + 14) * k, o.y + (y + 84) * k, str(ps.size()), roundi(40 * k), Charte.IVOIRE)
		n.name = "PasserelleMarcheCompte_" + str(m[0])
		var ln := V.largeur(str(ps.size()), roundi(40 * k), false, 800) / k
		V.icone(panneau, Rect2(o + Vector2(x + 22 + ln, y + 63) * k, Vector2(19, 19) * k), "ball", Charte.IVOIRE_2)
		V.chiffre(panneau, o.x + (x + 46 + ln) * k, o.y + (y + 81) * k, G.n(mn), roundi(22 * k), Charte.IVOIRE)
		var bx := maxf(130.0, 54.0 + ln + V.largeur(G.n(mn), roundi(22 * k), false, 800) / k + 10.0)
		var bl := MW - 14.0 - bx
		if bl > 24.0:
			f.append(_poly([Vector2(x + bx, y + 69), Vector2(x + bx + bl, y + 69), Vector2(x + bx + bl, y + 77), Vector2(x + bx, y + 77)], [Color(Charte.IVOIRE, .10)]))
			var part := bl * float(mn) / float(total_max)
			if part > 1.0: f.append(_poly([Vector2(x + bx, y + 69), Vector2(x + bx + part, y + 69), Vector2(x + bx + part, y + 77), Vector2(x + bx, y + 77)], [c]))
		# Jeunes posés sur la marche : un à trois rangs, le rang du fond d'abord (profondeur).
		var montres := ps.slice(0, VISIBLES)
		var nb := montres.size()
		if nb > 0:
			var rangs := 1 if nb <= 2 else (2 if nb <= 8 else 3)
			var par := ceili(nb / float(rangs))
			var pas := minf(PAS, (MW - 14.0) / float(par))
			var s := minf(VISAGE, pas * .86)
			var ts: Array = [.45] if rangs == 1 else ([.84, .16] if rangs == 2 else [.9, .5, .1])
			for r in rangs:
				var rang := montres.slice(r * par, mini(nb, (r + 1) * par))
				var pieds: float = y - DY * float(ts[r])
				var x1: float = x - DX * float(ts[r]) + MW / 2.0 - pas * (rang.size() - 1) / 2.0
				for j in rang.size(): gens.append([pieds, rang[j], c, x1 + j * pas, s])
		if ps.size() > VISIBLES:
			V.chiffre(panneau, o.x + (x + MW - 14) * k, o.y + (y + 38) * k, "+%d" % (ps.size() - VISIBLES), roundi(22 * k), Charte.IVOIRE, 80 * k, HORIZONTAL_ALIGNMENT_RIGHT)
		x += MW
	gens.sort_custom(func(a: Array, b: Array): return float(a[0]) < float(b[0]))
	var capitaine := str(ctx.app.model.get("captain", ""))
	for g: Array in gens: _personne(ctx, panneau, o, k, g[1], g[2], float(g[3]), float(g[0]) + 2.0, float(g[4]), str(g[1].get("id", "")) == choisi, capitaine, taille.x)
	_quai(ctx, panneau, o, k, f, x0, par_marche["P"].size(), prets.size())
	# Titre et places pro (en haut à gauche, au-dessus des marches basses).
	V.icone(panneau, Rect2(o + Vector2(0, 2) * k, Vector2(28, 28) * k), "arrow", OR)
	var titre := V.chiffre(panneau, o.x + 38 * k, o.y + 28 * k, "L'ESCALIER", roundi(30 * k), Charte.IVOIRE)
	titre.add_theme_font_override("font", Charte.TITRE_FICHE)
	var xt := 38.0 + V.largeur("L'ESCALIER", roundi(30 * k), false, 800) / k + 22.0
	V.chiffre(panneau, o.x + xt * k, o.y + 29 * k, str(tous.size()), roundi(32 * k), VERT).name = "PasserelleJeunesPros"
	xt += V.largeur(str(tous.size()), roundi(32 * k), false, 800) / k + 8.0
	V.chiffre(panneau, o.x + xt * k, o.y + 27 * k, "JEUNES PROS", roundi(20 * k), Charte.IVOIRE_2)
	xt += V.largeur("JEUNES PROS", roundi(20 * k), false, 800) / k + 24.0
	V.icone(panneau, Rect2(o + Vector2(xt, 9) * k, Vector2(19, 19) * k), "ball", Charte.IVOIRE_2)
	V.chiffre(panneau, o.x + (xt + 26) * k, o.y + 27 * k, "MINUTES ÉQ. 1RE", roundi(20 * k), Charte.IVOIRE_2)
	var places := int(ctx.data.get("places", 0))
	V.icone(panneau, Rect2(o + Vector2(0, 58) * k, Vector2(22, 22) * k), "person", VERT)
	V.chiffre(panneau, o.x + 31 * k, o.y + 79 * k, "PLACES PRO", roundi(21 * k), Charte.IVOIRE)
	var xp := 31.0 + V.largeur("PLACES PRO", roundi(21 * k), false, 800) / k + 10.0
	V.chiffre(panneau, o.x + xp * k, o.y + 82 * k, str(places), roundi(32 * k), VERT).name = "PasserellePlaces"
	xp += V.largeur(str(places), roundi(32 * k), false, 800) / k + 14.0
	for i in mini(places, 10):
		var rond := D.rect(panneau, Rect2(o + Vector2(xp + i * 47, 51) * k, Vector2(38, 38) * k), Charte.PANNEAU_3, 999, Color(Charte.IVOIRE, .12))
		rond.name = "PasserellePlace%d" % i
		V.icone(rond, Rect2(Vector2(8, 8) * k, Vector2(22, 22) * k), "person", Color(Charte.IVOIRE_3, .7))

## Un jeune sur sa marche : buste dessiné, visage rond cerclé de la couleur de la marche, lettre de niveau, étoile du
## capitaine, étiquette dorée du nom s'il est choisi. Tout le personnage est cliquable.
static func _personne(ctx: Dictionary, panneau: Control, o: Vector2, k: float, p: Dictionary, c: Color, cx: float, pieds: float, s: float, est_choisi: bool, capitaine: String, l_panneau: float) -> void:
	var bw := s * 1.18
	var h := s * .76 + s * .64
	var corps := Corps.new()
	corps.name = "PasserelleJeune_" + str(p.get("id", "")).validate_node_name()
	corps.k = k
	corps.s = s
	corps.teinte = c
	corps.choisi = est_choisi
	corps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panneau.add_child(corps)
	D.place(corps, Rect2(o + Vector2(cx - bw / 2.0, pieds - h) * k, Vector2(bw, h) * k))
	V.portrait(corps, Rect2(Vector2((bw - s) / 2.0, 0) * k, Vector2(s, s) * k), p, c, true)
	# Cercle de la couleur de la marche par-dessus la photo (la photo détourée recouvre le bord du cadre).
	var cercle := D.rect(corps, Rect2(Vector2((bw - s) / 2.0, 0) * k, Vector2(s, s) * k), Color.TRANSPARENT, 999, c)
	(cercle.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(2, C.px(3)))
	cercle.name = "PasserelleCercle"
	var lettre := V.niveau_txt(p)
	var th := s * .42 * k
	var taille := roundi(th * .78)
	var lw := maxf(th, V.largeur(lettre, taille, false, 800) + 8.0)
	var puce := D.rect(corps, Rect2((bw / 2.0 + s * .34) * k - lw / 2.0, s * .6 * k, lw, th), V.couleur_champ(p, "rating"), 6)
	V.chiffre(puce, lw / 2.0, th / 2.0 + taille * .36, lettre, taille, ENCRE, lw + 20.0, HORIZONTAL_ALIGNMENT_CENTER)
	if not capitaine.is_empty() and str(p.get("id", "")) == capitaine:
		V.icone(corps, Rect2(Vector2(bw / 2.0 + s * .2, -11) * k, Vector2(26, 26) * k), "star", OR)
	if est_choisi:
		var nom := str(p.get("name", ""))
		var tt := roundi(21 * k)
		var tw := minf(V.largeur(nom, tt, false, 800) + 26.0 * k, l_panneau - 16.0)
		# Étiquette gardée dans le panneau (noms longs, visages au bord de l'escalier).
		var gauche_corps := o.x + (cx - bw / 2.0) * k
		var tx := clampf(gauche_corps + bw * k / 2.0 - tw / 2.0, 8.0, l_panneau - 8.0 - tw) - gauche_corps
		var tag := D.rect(corps, Rect2(tx, -12.0 * k - 30.0 * k, tw, 30.0 * k), OR, 999)
		tag.name = "PasserelleEtiquette"
		V.chiffre(tag, tw / 2.0, 15.0 * k + tt * .36, nom, tt, ENCRE, tw + 20.0, HORIZONTAL_ALIGNMENT_CENTER)
	var b := Button.new()
	b.name = "PasserelleVisage_" + str(p.get("id", "")).validate_node_name()
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.accessibility_name = str(p.get("name", ""))
	b.set_meta("marche", str(p.get("marche", "")))
	b.tooltip_text = str(p.get("name", ""))
	for etat: String in ["normal", "hover", "pressed", "disabled"]: b.add_theme_stylebox_override(etat, StyleBoxEmpty.new())
	b.add_theme_stylebox_override("focus", V.plat(Color.TRANSPARENT, Charte.IVOIRE, 2, 12))
	corps.add_child(b)
	D.place(b, Rect2(Vector2.ZERO, Vector2(bw, h) * k))
	var id := str(p.get("id", ""))
	b.pressed.connect(func(): choisir(ctx, id))

## Branche des prêts : pointillés de la première marche vers un quai plus bas, trois cases (prêtables, en prêt, retour)
## et les crans des prêts en cours (trois au plus).
static func _quai(ctx: Dictionary, panneau: Control, o: Vector2, k: float, f: Array, x0: float, pretables: int, en_pret: int) -> void:
	var qd := 50.0
	var qdx := 50.0
	var qx := x0 - qdx - 6.0
	var qy := SOL + 150.0
	var qw := 720.0
	var qh := 16.0
	var ax := x0 + 30.0
	f.append(["tirets", PackedVector2Array([Vector2(ax, SOL + 8), Vector2(ax, qy - qd - 8)]), VIOLET, 3.5, 8.0, 7.0])
	f.append(["trait", PackedVector2Array([Vector2(ax - 10, qy - qd - 20), Vector2(ax, qy - qd - 8), Vector2(ax + 10, qy - qd - 20)]), VIOLET, 3.5])
	V.icone(panneau, Rect2(o + Vector2(ax + 12, SOL + 26) * k, Vector2(24, 24) * k), "bus", VIOLET)
	var dessus := [Vector2(qx + qdx, qy), Vector2(qx + qdx + qw, qy), Vector2(qx + qw, qy - qd), Vector2(qx, qy - qd)]
	f.append(_poly(dessus, [Color(VIOLET, .24)]))
	f.append(["tirets", PackedVector2Array(dessus + [dessus[0]]), VIOLET, 1.8, 6.0, 5.0])
	var devant := [Vector2(qx + qdx, qy), Vector2(qx + qdx + qw, qy), Vector2(qx + qdx + qw, qy + qh), Vector2(qx + qdx, qy + qh)]
	f.append(_poly(devant, [Color(VIOLET, .12)]))
	f.append(["tirets", PackedVector2Array(devant + [devant[0]]), VIOLET, 1.8, 6.0, 5.0])
	var sy := qy - qd * .45
	var filtre := str(ctx.state.get("marche_pro", ""))
	var cases := [["Prêtables", pretables, "P"], ["En prêt", en_pret, "prets"], ["Retour", en_pret, ""]]
	for j in cases.size():
		var cs: Array = cases[j]
		var gx := qx + qdx * .55 + 190.0 + j * 100.0 - 50.0
		var top := sy - 84.0
		var t := roundi(17 * k)
		V.chiffre(panneau, o.x + (gx + 50) * k, o.y + (top + 16) * k, str(cs[0]).to_upper(), t, Charte.IVOIRE_2, 140 * k, HORIZONTAL_ALIGNMENT_CENTER).name = "PasserelleQuaiLibelle%d" % j
		var choisie: bool = not str(cs[2]).is_empty() and filtre == cs[2]
		var rond := D.rect(panneau, Rect2(o + Vector2(gx + 25, top + 23) * k, Vector2(50, 50) * k), Color(VIOLET, .3 if choisie else .08), 999, Color(VIOLET, .65))
		(rond.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(1, C.px(2 * k)))
		V.chiffre(rond, 25 * k, 25 * k + roundi(26 * k) * .36, str(cs[1]), roundi(26 * k), Color("c3abff"), 50 * k, HORIZONTAL_ALIGNMENT_CENTER).name = "PasserelleQuai%d" % j
		if not str(cs[2]).is_empty():
			var cle := str(cs[2])
			V.zone_cliquable(panneau, Rect2(o + Vector2(gx + 5, top - 4) * k, Vector2(90, 82) * k), func(): filtrer(ctx, cle), "PasserelleQuaiFiltre_" + cle, str(cs[0]), 12)
	var px := qx + qdx * .55 + 190.0 + 300.0 - 30.0
	var py := sy - 122.0
	V.icone(panneau, Rect2(o + Vector2(px, py + 2) * k, Vector2(22, 22) * k), "bus", VIOLET)
	V.chiffre(panneau, o.x + (px + 30) * k, o.y + (py + 23) * k, "PRÊTS", roundi(24 * k), Color("c3abff"))
	for i in PRETS_MAX:
		D.rect(panneau, Rect2(o + Vector2(px + i * 46, py + 38) * k, Vector2(40, 12) * k), VIOLET if i < en_pret else Color(Charte.IVOIRE, .09), 3)
	V.chiffre(panneau, o.x + (px + PRETS_MAX * 46 + 6) * k, o.y + (py + 52) * k, "%d / %d" % [en_pret, PRETS_MAX], roundi(19 * k), Charte.IVOIRE_2).name = "PasserellePretsCompte"

# --- Le registre -----------------------------------------------------------------------------------------------------

const COLONNES := [
	{"k": "nom", "t": "JOUEUR", "x": 8.0, "w": 340.0, "a": HORIZONTAL_ALIGNMENT_LEFT, "desc": false},
	{"k": "niv", "t": "NIV.", "x": 352.0, "w": 44.0, "a": HORIZONTAL_ALIGNMENT_CENTER},
	{"k": "pot", "t": "POT.", "x": 400.0, "w": 44.0, "a": HORIZONTAL_ALIGNMENT_CENTER},
	{"k": "min", "t": "MIN. ÉQ. 1RE", "x": 452.0, "w": 150.0, "a": HORIZONTAL_ALIGNMENT_RIGHT},
	{"k": "mj", "t": "MJ", "x": 606.0, "w": 44.0, "a": HORIZONTAL_ALIGNMENT_CENTER},
]
const H_LIGNE := 44.0

static func _ax(col: Dictionary) -> float:
	var a: int = col.a
	return float(col.x) + (float(col.w) if a == HORIZONTAL_ALIGNMENT_RIGHT else (float(col.w) / 2.0 if a == HORIZONTAL_ALIGNMENT_CENTER else 0.0))

static func _registre(ctx: Dictionary, panneau: Control, taille: Vector2, tous: Array, prets: Array, hotes: Dictionary, choisi: String) -> void:
	var largeur := taille.x - 32.0 - 14.0
	var tri: Variant = ctx.state.get("tri_PasserelleRegistre")
	if not tri is Array or (tri as Array).size() < 2: tri = ["min", true]
	# En-têtes de colonnes triables (comme les listes de l'Effectif).
	var entete := Control.new()
	entete.name = "PasserelleRegistreEntete"
	entete.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panneau.add_child(entete)
	D.place(entete, Rect2(16, 4, largeur, 36))
	for col: Dictionary in COLONNES:
		var k := str(col.k)
		var a: HorizontalAlignment = col.a
		var legende := D.text(entete, _ax(col), 26, str(col.t), 17, Charte.IVOIRE_3, 700, col.w + (60.0 if a == HORIZONTAL_ALIGNMENT_LEFT else 0.0), a)
		legende.name = "PasserelleColonne_" + k
		var b := Button.new()
		b.name = "PasserelleTri_" + k
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		entete.add_child(b)
		var lt := R.largeur(str(col.t) + " ▼", 17, 700) + 26.0
		var x0: float = col.x - 13.0 if a == HORIZONTAL_ALIGNMENT_LEFT else (col.x + col.w - lt + 13.0 if a == HORIZONTAL_ALIGNMENT_RIGHT else col.x + col.w / 2.0 - lt / 2.0)
		D.place(b, C.reach_rect(Rect2(x0, 1, lt, 34)))
		entete.move_child(b, legende.get_index())
		var actif: bool = str(tri[0]) == k
		Listes.styler_entete(b, legende, actif, actif and bool(tri[1]), str(col.t))
		b.pressed.connect(func():
			var desc: bool = (not bool(tri[1])) if actif else bool(col.get("desc", true))
			ctx.state["tri_PasserelleRegistre"] = [k, desc]
			(ctx.reconstruire as Callable).call())
	D.rect(panneau, Rect2(16, 40, largeur + 14.0, 1), Charte.FILET)
	var tries := tous.duplicate()
	var cle_tri := str(tri[0])
	var desc := bool(tri[1])
	tries.sort_custom(func(x: Dictionary, y: Dictionary):
		var vx: Variant = _cle(x, cle_tri)
		var vy: Variant = _cle(y, cle_tri)
		if vx == vy: return V.nom_avant(x, y)
		return (vx > vy) if desc else (vx < vy))
	var defile := ScrollContainer.new()
	defile.name = "PasserelleRegistreDefile"
	defile.follow_focus = true
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panneau.add_child(defile)
	D.place(defile, Rect2(16, 42, largeur + 14.0, taille.y - 46))
	var lignes := VBoxContainer.new()
	lignes.name = "PasserelleRegistreLignes"
	lignes.add_theme_constant_override("separation", 0)
	lignes.custom_minimum_size.x = C.px(largeur)
	defile.add_child(lignes)
	var memoire: Dictionary = ctx.state.scroll
	var cle_def := "%s/%s" % [ctx.onglet, "PasserelleRegistre"]
	defile.get_v_scroll_bar().value_changed.connect(func(v: float): memoire[cle_def] = int(v))
	var filtre := str(ctx.state.get("marche_pro", ""))
	var ouverte: Control = null
	var max_min := 1
	for p: Dictionary in tous: max_min = maxi(max_min, _minutes(p))
	for i in range(MARCHES.size() - 1, -1, -1):
		var m: Array = MARCHES[i]
		if not filtre.is_empty() and filtre != m[0]: continue
		var ps := tries.filter(func(p: Dictionary): return p.marche == m[0])
		if ps.is_empty() and filtre != m[0]: continue  # groupe vide : pas d'en-tête (le registre tient sans défiler)
		_groupe(ctx, lignes, largeur, str(m[0]), str(m[1]), str(m[2]), m[3], ps.size(), str(ps.reduce(func(a: int, p: Dictionary): return a + _minutes(p), 0)), filtre == m[0])
		for p: Dictionary in ps:
			var l := _ligne(ctx, lignes, largeur, p, m[3], max_min, str(p.get("id", "")) == choisi)
			if str(p.get("id", "")) == choisi: ouverte = l
	if filtre.is_empty() or filtre == "prets":
		if not prets.is_empty() or filtre == "prets":
			_groupe(ctx, lignes, largeur, "prets", "En prêt", "bus", VIOLET, prets.size(), "", filtre == "prets")
			for pr: Dictionary in prets: _ligne_pret(lignes, largeur, pr, str(hotes.get(int(pr.get("to", -1)), "")))
	# Jeune choisi : sa ligne ouverte est toujours amenée à l'écran (sinon, position de défilement gardée).
	if ouverte == null: V.restaurer_defilement(defile, int(memoire.get(cle_def, 0)))
	else: _montrer(defile, ouverte)

static func _montrer(defile: ScrollContainer, ligne: Control) -> void:
	(func():
		if not is_instance_valid(defile) or not defile.is_inside_tree(): return
		var arbre := defile.get_tree()
		for i in 2:
			await arbre.process_frame
			if not is_instance_valid(defile) or not is_instance_valid(ligne) or not defile.is_inside_tree(): return
		defile.ensure_control_visible(ligne)).call_deferred()

## Titre de groupe : pictogramme, marche, effectif, minutes cumulées, filet de la couleur (fond teinté si filtré).
static func _groupe(_ctx: Dictionary, lignes: VBoxContainer, largeur: float, cle: String, titre: String, icone_id: String, c: Color, n: int, minutes: String, actif: bool) -> void:
	var g := Control.new()
	g.name = "PasserelleGroupe_" + cle
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.custom_minimum_size = Vector2(C.px(largeur), C.px(26))
	lignes.add_child(g)
	if actif: D.rect(g, Rect2(0, 0, largeur, 24), Color(c, .14), 6)
	V.icone(g, Rect2(8, 3, 19, 19), icone_id, c)
	var t := V.chiffre(g, 36, 21, titre.to_upper(), 21, c)
	t.name = "PasserelleGroupeTitre_" + cle
	V.chiffre(g, 36 + V.largeur(titre.to_upper(), 21, false, 800) + 10, 22, str(n), 22, Charte.IVOIRE).name = "PasserelleGroupeCompte_" + cle
	if not minutes.is_empty():
		var lm := V.largeur(minutes, 18, false, 700)
		V.texte(g, largeur - 8, 20, minutes, 18, Charte.IVOIRE_2, lm + 40, HORIZONTAL_ALIGNMENT_RIGHT, 700, false)
		V.icone(g, Rect2(largeur - 8 - lm - 24, 5, 16, 16), "ball", Charte.IVOIRE_2)
	D.rect(g, Rect2(0, 24, largeur, 2), c)

## Ligne d'un jeune : visage, nom (carte au survol), lettres du staff, minutes en équipe 1re (barre), matchs joués.
## Choisi : la ligne s'ouvre sur une deuxième rangée (poste, âge, rôle au contrat, Prêter, Fiche).
static func _ligne(ctx: Dictionary, lignes: VBoxContainer, largeur: float, p: Dictionary, c: Color, max_min: int, est_choisi: bool) -> Control:
	var hl := C.reach(H_LIGNE)
	var h2 := maxf(hl, C.reach(36.0))  # deuxième rangée : boutons entiers (cible d'au moins 24 px comprise)
	var h := hl + (h2 if est_choisi else 0.0)
	var id := str(p.get("id", ""))
	var ligne := Button.new()
	ligne.name = "PasserelleLigne_" + id.validate_node_name()
	ligne.set_meta("element", p)
	ligne.custom_minimum_size = Vector2(C.px(largeur), C.px(h))
	ligne.clip_contents = true
	ligne.focus_mode = Control.FOCUS_ALL
	load("res://ui/survol_ligne.gd").appliquer(ligne, false, Color.TRANSPARENT, ctx.app.accent)
	lignes.add_child(ligne)
	if est_choisi:
		D.rect(ligne, Rect2(0, 0, largeur, h), Color(OR, .2))
		D.rect(ligne, Rect2(0, 0, 4, h), OR)
	var filet := D.rect(ligne, Rect2(0, h - 1, largeur, 1), Charte.FILET)
	filet.name = "PasserelleFilet"
	var base := hl / 2.0 + 7.0
	V.cellule_joueur(ctx, ligne, 8, hl, base, p, 340, "squad")
	if est_choisi:
		var nom := ligne.find_child("CentreNom", false, false) as Label
		if nom != null: nom.add_theme_color_override("font_color", OR_NOM)
	for col: Dictionary in COLONNES:
		var x := _ax(col)
		match str(col.k):
			"niv": V.texte(ligne, x, base, V.niveau_txt(p), 21, V.couleur_champ(p, "rating"), col.w, col.a, 700, false)
			"pot": V.texte(ligne, x, base, V.potentiel_txt(p), 21, V.couleur_champ(p, "potential"), col.w, col.a, 700, false)
			"min":
				var mn := _minutes(p)
				var rail := Rect2(col.x, hl / 2.0 - 4, 88, 8)
				D.rect(ligne, rail, Charte.PANNEAU_3, Charte.RAYON_PILULE)
				if mn > 0: D.rect(ligne, Rect2(rail.position, Vector2(maxf(8.0, rail.size.x * float(mn) / float(max_min)), 8)), c, Charte.RAYON_PILULE)
				V.texte(ligne, x, base, G.n(mn), 19, Charte.IVOIRE if mn > 0 else Charte.IVOIRE_3, 60, HORIZONTAL_ALIGNMENT_RIGHT, 700, false).name = "PasserelleMinutes"
			"mj": V.texte(ligne, x, base, G.n(_cle(p, "mj")), 19, Charte.IVOIRE_2, col.w, col.a, 700, false)
	if est_choisi:
		var b2 := hl + h2 / 2.0 + 7.0
		var info := "%s · %s ans" % [str(p.get("pos", "—")), G.n(p.get("age", "—"))]
		var t := V.texte(ligne, 50, b2, info, 18, Charte.IVOIRE_2, 0, HORIZONTAL_ALIGNMENT_LEFT, 600)
		t.name = "PasserelleInfo"
		var xi := 50.0 + t.size.x / C.density + 12.0
		var droite := largeur - 8.0
		var actions: Array = [["Fiche", Charte.IVOIRE, func(): V.ouvrir_fiche(ctx, id), "PasserelleFiche"]]
		if p.get("loanEligible", false) and not ctx.data.get("locked", false): actions.push_front(["Prêter", ORANGE, func(): preter(ctx, id), "PasserellePreter"])
		for i in range(actions.size() - 1, -1, -1):
			var a: Array = actions[i]
			var l := V.largeur(str(a[0]), 17) + 36.0 + (18.0 if a[1] != Charte.IVOIRE else 0.0)
			droite -= l
			V.pilule(ligne, droite, hl + (h2 - C.reach(36.0)) / 2.0, str(a[0]), a[1], false, a[2], str(a[3]), "", true, 36.0, 17)
		# Pas de « Prêter » : le mot de la raison à sa place (Centre verrouillé : dit en tête d'écran).
		if not p.get("loanEligible", false) and not p.get("pret", false) and not ctx.data.get("locked", false):
			var motif := "trop_age" if int(p.get("age", 0)) > 23 else "non_pretable"
			droite -= R.largeur(Ferme.mot(motif), 18, 700) + 44.0
			Ferme.etiquette(ligne, Rect2(droite, hl, 0, h2), motif, "PasserellePreterFerme")
			droite -= 8.0
			droite -= 8.0
		# Rôle au contrat : seulement s'il tient avant les boutons (jamais dessous).
		var role := Role.role(p)
		var mot := "Contrat " + Role.libelle(role).to_lower()
		if not role.is_empty() and xi + R.largeur(mot, 16) + 30.0 <= droite: R.pastille(ligne, xi, b2, mot, Role.couleur(role), "", "PasserelleRole", 16)
	ligne.pressed.connect(func(): choisir(ctx, id))
	return ligne

## Ligne d'un prêt en cours : pictogramme, nom, club d'accueil.
static func _ligne_pret(lignes: VBoxContainer, largeur: float, pr: Dictionary, hote: String) -> void:
	var ligne := Control.new()
	ligne.name = "PasserellePret_" + str(pr.get("id", "")).validate_node_name()
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.custom_minimum_size = Vector2(C.px(largeur), C.px(H_LIGNE))
	lignes.add_child(ligne)
	D.rect(ligne, Rect2(0, H_LIGNE - 1, largeur, 1), Charte.FILET)
	var base := H_LIGNE / 2.0 + 7.0
	V.icone(ligne, Rect2(12, H_LIGNE / 2.0 - 11, 22, 22), "bus", VIOLET)
	V.texte(ligne, 50, base, str(pr.get("name", "")), 20, Charte.IVOIRE, 260)
	if not hote.is_empty(): V.texte(ligne, 312, base, "→ " + hote, 18, Color("c3abff"), largeur - 320, HORIZONTAL_ALIGNMENT_LEFT, 700, false).name = "PasserelleHote"
