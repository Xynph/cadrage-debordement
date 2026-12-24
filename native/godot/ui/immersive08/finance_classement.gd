extends RefCounted
## Finances > Classement (maquette validée le 07/12/2026 : liste A + nuage B). À gauche les clubs du championnat (écusson,
## santé, propriétaire, puissance estimée en fourchette avec le repère « nous », trois saisons) ; à droite la carte des
## puissances (masse salariale × trésorerie estimées). Liste et carte sont liées : le survol montre, un clic choisit, un
## second clic (ou la flèche, le nom, l'écusson) ouvre la fiche du club. Aucun montant : les positions et les fourchettes
## viennent de `estimation` (native/engine/club-finance-health.cjs), déjà bruitées par le moteur.
const LF = preload("res://ui/libelles_finance.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const P = preload("res://ui/immersive08/projection.gd")
const U = preload("res://ui/immersive08/club_ui.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Link = preload("res://ui/entity_link.gd")
const Brique = preload("res://ui/immersive08/finance_briques.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const Health = preload("res://ui/immersive08/finance_health.gd")

const SELECTION := "finance_clubs_selection"
const ETATS := [["riche", "Riche"], ["saine", "Saine"], ["correcte", "Correcte"], ["fragile", "Fragile"]]
const TEINTES := {"riche": Charte.REPOS, "saine": Charte.GAIN, "correcte": Charte.MORAL, "fragile": Charte.PERTE}

## Écusson à deux initiales claires, qui tiennent dans le bouclier et restent à toutes les tailles (maquette 1280).
static func ecusson(club: Dictionary, largeur: int) -> Control:
	var blason := G.crest(club, largeur, 6.0)
	blason.custom_minimum_size = Vector2.ZERO
	blason.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for enfant in blason.get_children():
		if not enfant is Label: continue
		var initiales := enfant as Label
		initiales.text = initiales.text.substr(0, 2)
		initiales.add_theme_font_override("font", Charte.TITRE_GRAS)
		initiales.add_theme_font_size_override("font_size", maxi(C.plancher, roundi(largeur * .34)))
		initiales.add_theme_color_override("font_color", Color.WHITE)
		initiales.add_theme_color_override("font_outline_color", Color(0, 0, 0, .75))
		initiales.add_theme_constant_override("outline_size", maxi(2, roundi(largeur * .09)))
	return blason

static func teinte(club: Dictionary) -> Color:
	return TEINTES.get(str(club.get("etiquette", "")), Charte.IVOIRE_2)

static func _boite(fond: Color, rayon: float, bord: Color = Color.TRANSPARENT, epaisseur: float = 0.0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fond
	style.set_corner_radius_all(C.px(rayon))
	if epaisseur > 0.0:
		style.border_color = bord
		style.set_border_width_all(maxi(1, C.px(epaisseur)))
	return style

## Liaison liste ↔ carte : le club montré est celui sous la souris (ou au focus clavier), sinon le club choisi.
class Liaison extends RefCounted:
	var app: Control
	var clubs: Array = []
	var choisi := -1
	var survol := -1
	var fonds := {}
	var carte: Control
	var cartouche: Button

	func montre() -> int:
		return survol if survol >= 0 else choisi

	func survoler(id: int) -> void:
		if survol == id: return
		survol = id
		peindre()

	## Un clic choisit ; sur le club déjà choisi, il ouvre sa fiche.
	func cliquer(id: int) -> void:
		if id == choisi:
			ouvrir(id)
			return
		choisi = id
		app.management_ui[SELECTION] = id
		peindre()

	func ouvrir(id: int) -> void:
		app.management_ui[SELECTION] = id
		app.navigation_controller.open_entity({"kind": "club", "id": str(id)})

	func club(id: int) -> Dictionary:
		for c: Dictionary in clubs:
			if int(c.get("id", -1)) == id: return c
		return {}

	func peindre() -> void:
		for id: int in fonds:
			var fond: Panel = fonds[id]
			var own := bool(club(id).get("own", false))
			var couleur := Color(Charte.DORE, .14) if own else Color.TRANSPARENT
			var bord := 0.0
			if id == choisi:
				couleur = Color(Charte.IVOIRE, .13)
				bord = 2.0
			if id == survol: couleur = Color(Charte.IVOIRE, .17)
			var style := StyleBoxFlat.new()
			style.bg_color = couleur
			style.set_corner_radius_all(C.px(12))
			if bord > 0.0:
				style.border_color = Charte.IVOIRE
				style.set_border_width_all(maxi(1, C.px(bord * 1.5)))
			fond.add_theme_stylebox_override("panel", style)
		if is_instance_valid(carte): carte.montrer(montre(), choisi)
		if is_instance_valid(cartouche):
			var c := club(montre())
			cartouche.text = G.club_name(c).to_upper()
			var police: Font = cartouche.get_theme_font("font")
			var utile := police.get_string_size(cartouche.text, HORIZONTAL_ALIGNMENT_LEFT, -1, cartouche.get_theme_font_size("font_size")).x + C.px(84)
			var droite: float = cartouche.get_meta("droite")
			cartouche.size.x = minf(utile, cartouche.get_meta("libre"))
			cartouche.position.x = droite - cartouche.size.x
			for ancien in cartouche.get_children():
				cartouche.remove_child(ancien)
				ancien.queue_free()
			var cote := cartouche.size.y * .86
			var blason: Control = load("res://ui/immersive08/finance_classement.gd").ecusson(c, int(cote))
			cartouche.add_child(blason)
			blason.position = Vector2(C.px(10), (cartouche.size.y - cote) / 2.0)
			blason.size = Vector2(cote, cote)

## Propriétaire en icône : couronne (mécène), immeuble (groupe actionnaire), groupe (association).
class Proprietaire extends Control:
	var type := ""

	func _draw() -> void:
		var s := minf(size.x, size.y)
		var trait_px := maxf(1.2, s * .085)
		var o := (size - Vector2(s, s)) / 2.0
		var pt := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * s
		if type == "mecene":
			var c := Charte.CONFIANCE
			draw_polyline(PackedVector2Array([pt.call(.14, .74), pt.call(.08, .28), pt.call(.32, .50), pt.call(.5, .20), pt.call(.68, .50), pt.call(.92, .28), pt.call(.86, .74), pt.call(.14, .74)]), c, trait_px, true)
			draw_line(pt.call(.16, .88), pt.call(.84, .88), c, trait_px, true)
		elif type == "entreprise":
			var c := Pieces.ORANGE
			draw_rect(Rect2(pt.call(.22, .10), Vector2(.56, .80) * s), c, false, trait_px)
			for y: float in [.30, .50, .70]:
				draw_line(pt.call(.36, y), pt.call(.64, y), c, trait_px)
		elif type == "association":
			var c := Charte.REPOS
			draw_arc(pt.call(.34, .32), s * .15, 0, TAU, 20, c, trait_px, true)
			draw_arc(pt.call(.72, .40), s * .11, 0, TAU, 20, c, trait_px, true)
			draw_arc(pt.call(.34, .88), s * .27, PI, TAU, 20, c, trait_px, true)
			draw_arc(pt.call(.73, .84), s * .19, PI * 1.35, TAU, 20, c, trait_px, true)

## Trois saisons closes (vide en pointillés tant qu'elles ne sont pas jouées) puis l'état du jour.
## Bénéfice : point plein ; équilibre : petit point ; perte : anneau (la forme porte le signe, pas la couleur seule).
class Saisons extends Control:
	var resultats: Array = []
	var etat := Color.WHITE

	func _draw() -> void:
		var pas := size.x / 4.0
		var rayon := minf(pas * .34, size.y * .5)
		var y := size.y / 2.0
		for i in 3:
			var centre := Vector2(pas * (i + .5), y)
			var rang := i - (3 - resultats.size())
			if rang < 0:
				for k in 6: draw_arc(centre, rayon, TAU * k / 6.0, TAU * k / 6.0 + TAU / 11.0, 5, Color(Charte.IVOIRE, .34), maxf(1.0, rayon * .22), true)
				continue
			var v := float(resultats[rang])
			if absf(v) < 250000.0: draw_circle(centre, rayon * .6, Charte.MORAL)
			elif v > 0.0: draw_circle(centre, rayon, Charte.GAIN)
			else: draw_arc(centre, rayon * .78, 0, TAU, 24, Charte.PERTE, maxf(1.5, rayon * .42), true)
		draw_circle(Vector2(pas * 3.5, y), rayon, etat)

## La carte : quatre zones, un écusson par club, repères en pointillés sur le club montré, noms là où ils ne se gênent pas.
class Carte extends Control:
	var liaison: Liaison
	var points := {}          ## id -> Button
	var centres := {}         ## id -> Vector2 (px)
	var montre := -1
	var choisi := -1
	var tous_les_noms := true
	var calque: Control   ## les noms, dessinés par-dessus les écussons
	var mots: Array = []        ## mots des quatre zones : texte, couleur, base, zone
	var etiquettes: Array = []  ## noms posés : id, texte, corps, zone
	var traits: Array = []      ## pointillés du club montré [début, fin], coupés devant les noms

	func diametre(id: int) -> float:
		var c := liaison.club(id)
		return float(C.px(66 if id == montre or bool(c.get("own", false)) else 52))

	## Positions à l'écran, écartées pour que deux écussons ne se recouvrent pas, sans changer de zone.
	func placer() -> void:
		var origine := {}
		for c: Dictionary in liaison.clubs:
			var e: Variant = c.get("estimation")
			if not e is Dictionary: continue
			var id := int(c.id)
			centres[id] = Vector2((.08 + .84 * float(e.x)) * size.x, (.89 - .78 * float(e.y)) * size.y)
			origine[id] = centres[id]
		var ecart := float(C.px(56))
		var ids: Array = centres.keys()
		for tour in 60:
			var bouge := false
			for i in ids.size():
				for j in range(i + 1, ids.size()):
					var a: Vector2 = centres[ids[i]]
					var b: Vector2 = centres[ids[j]]
					var d := a.distance_to(b)
					if d >= ecart: continue
					var sens := (a - b) / d if d > .01 else Vector2.RIGHT.rotated(float(i + j))
					centres[ids[i]] = a + sens * (ecart - d) * .5
					centres[ids[j]] = b - sens * (ecart - d) * .5
					bouge = true
			var marge := float(C.px(34))
			for id: int in ids:
				var p: Vector2 = centres[id]
				var o: Vector2 = origine[id]
				p.x = clampf(p.x, marge, size.x * .5 if o.x < size.x * .5 else size.x - marge)
				if o.x >= size.x * .5: p.x = maxf(p.x, size.x * .5)
				p.y = clampf(p.y, marge, size.y - marge)
				centres[id] = p
			if not bouge: break

	func montrer(id: int, retenu: int) -> void:
		montre = id
		choisi = retenu
		for cle: int in points:
			var point: Button = points[cle]
			var d := diametre(cle)
			point.position = (centres[cle] as Vector2) - Vector2(d, d) / 2.0
			point.size = Vector2(d, d)
			var c := liaison.club(cle)
			var own := bool(c.get("own", false))
			var bord: Color = Charte.DORE if own else load("res://ui/immersive08/finance_classement.gd").teinte(c)
			var style := StyleBoxFlat.new()
			style.bg_color = Charte.NOIR_PANNEAU
			style.set_corner_radius_all(int(d))
			style.border_color = Charte.IVOIRE if cle == montre and not own else bord
			style.set_border_width_all(maxi(2, C.px(7 if cle == montre or own else 5)))
			if cle == montre or own:
				style.shadow_color = Color(Charte.DORE if own else Charte.IVOIRE, .38)
				style.shadow_size = C.px(14)
			for etat in ["normal", "hover", "pressed", "hover_pressed"]: point.add_theme_stylebox_override(etat, style)
			var blason: Control = point.get_child(0)
			var cote := d * .9
			blason.position = Vector2(d - cote, d - cote) / 2.0
			blason.size = Vector2(cote, cote)
			point.z_index = 2 if cle == montre else 1 if own else 0
		disposer()
		queue_redraw()
		if is_instance_valid(calque): calque.queue_redraw()

	## Les zones disent la taille du budget (masse salariale en largeur, trésorerie en hauteur), jamais la santé.
	## Puis les noms, puis les pointillés qui les contournent.
	func disposer() -> void:
		var police: Font = Charte.TITRE_GRAS
		var corps := C.font_px(26)
		var marge := float(C.px(16))
		mots.clear()
		for z: Array in [["ÉCONOMES", Charte.MORAL, false, false], ["GROS BUDGETS", Charte.GAIN, true, false],
				["PETITS BUDGETS", Charte.PERTE, false, true], ["DÉPENSIERS", Pieces.ORANGE, true, true]]:
			var large := police.get_string_size(z[0], HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x
			var base := Vector2(size.x - large - marge if z[2] else marge, size.y - marge if z[3] else marge + police.get_ascent(corps))
			mots.append({"texte": z[0], "couleur": z[1], "base": base, "zone": Rect2(base - Vector2(0, police.get_ascent(corps)), Vector2(large, police.get_height(corps)))})
		_placer_noms()
		traits.clear()
		if centres.has(montre):
			var p: Vector2 = centres[montre]
			traits.append_array(_couper(Vector2(0, p.y), p))
			traits.append_array(_couper(p, Vector2(p.x, size.y)))

	## Morceaux d'un trait horizontal ou vertical (début avant fin) qui ne passent sur aucun mot.
	func _couper(debut: Vector2, fin: Vector2) -> Array:
		var axe := 0 if is_equal_approx(debut.y, fin.y) else 1
		var morceaux := [[debut, fin]]
		for mot: Dictionary in mots + etiquettes:
			var r: Rect2 = (mot.zone as Rect2).grow(C.px(5))
			var suite := []
			for m: Array in morceaux:
				var a: Vector2 = m[0]
				var b: Vector2 = m[1]
				if a[1 - axe] < r.position[1 - axe] or a[1 - axe] > r.end[1 - axe] or r.end[axe] <= a[axe] or r.position[axe] >= b[axe]:
					suite.append(m)
					continue
				if r.position[axe] > a[axe]:
					var coupe := a
					coupe[axe] = r.position[axe]
					suite.append([a, coupe])
				if r.end[axe] < b[axe]:
					var reprise := a
					reprise[axe] = r.end[axe]
					suite.append([reprise, b])
			morceaux = suite
		return morceaux

	func _draw() -> void:
		var moitie := size / 2.0
		var coins := [Vector2.ZERO, Vector2(moitie.x, 0), Vector2(0, moitie.y), moitie]
		for i in mots.size():
			var mot: Dictionary = mots[i]
			draw_rect(Rect2(coins[i], moitie), Color(mot.couleur, .08))
			draw_string(Charte.TITRE_GRAS, mot.base, mot.texte, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(26), mot.couleur)
		var axe := Color(Charte.IVOIRE, .3)
		draw_line(Vector2(0, 0), Vector2(0, size.y), axe, maxf(1.0, C.px(3)))
		draw_line(Vector2(0, size.y), size, axe, maxf(1.0, C.px(3)))
		for t: Array in traits:
			draw_dashed_line(t[0], t[1], Color(Charte.IVOIRE, .45), maxf(1.0, C.px(2.5)), maxf(4.0, C.px(10)))

	## Noms : le club montré et le nôtre d'abord, puis les autres s'il reste une place libre autour de leur écusson.
	func _placer_noms() -> void:
		etiquettes.clear()
		var pris: Array[Rect2] = []
		for mot: Dictionary in mots: pris.append(mot.zone)
		for id: int in centres:
			var d := diametre(id)
			pris.append(Rect2((centres[id] as Vector2) - Vector2(d, d) / 2.0, Vector2(d, d)))
		var ordre: Array = centres.keys()
		var rang := func(id: int) -> int: return 0 if id == montre else 1 if bool(liaison.club(id).get("own", false)) else 2
		ordre.sort_custom(func(a: int, b: int): return rang.call(a) < rang.call(b))
		var police: Font = Charte.TITRE_GRAS
		for id: int in ordre:
			var prioritaire: bool = rang.call(id) < 2
			if not prioritaire and not tous_les_noms: continue
			var club := liaison.club(id)
			var texte := G.club_name(club).to_upper()
			var corps := C.font_px(21 if prioritaire else 19)
			var boite := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps) + Vector2(C.px(14), C.px(4))
			boite.y = police.get_height(corps) + C.px(4)
			var p: Vector2 = centres[id]
			var r := diametre(id) / 2.0 + C.px(6)
			var places := [p + Vector2(-boite.x / 2.0, r), p + Vector2(-boite.x / 2.0, -r - boite.y), p + Vector2(r, -boite.y / 2.0), p + Vector2(-r - boite.x, -boite.y / 2.0),
				p + Vector2(r * .6, r * .5), p + Vector2(-r * .6 - boite.x, r * .5), p + Vector2(r * .6, -r * .5 - boite.y), p + Vector2(-r * .6 - boite.x, -r * .5 - boite.y)]
			var retenu: Variant = null
			for coin: Vector2 in places:
				var zone := Rect2(coin, boite)
				if Rect2(Vector2.ZERO, size).encloses(zone) and not pris.any(func(autre: Rect2): return autre.intersects(zone)):
					retenu = zone
					break
			if retenu == null:
				if not prioritaire: continue
				# Aucune place libre : celle qui en recouvre le moins.
				var moindre := INF
				for coin: Vector2 in places:
					var essai := Rect2(coin.clamp(Vector2.ZERO, size - boite), boite)
					var gene := 0.0
					for autre: Rect2 in pris: gene += autre.intersection(essai).get_area()
					if gene < moindre:
						moindre = gene
						retenu = essai
			var zone: Rect2 = retenu
			pris.append(zone)
			etiquettes.append({"id": id, "texte": texte, "corps": corps, "zone": zone})

	func noms(toile: Control) -> void:
		var police: Font = Charte.TITRE_GRAS
		for e: Dictionary in etiquettes:
			var zone: Rect2 = e.zone
			var encre := Charte.IVOIRE
			if int(e.id) == montre:
				toile.draw_style_box(load("res://ui/immersive08/finance_classement.gd")._boite(Charte.IVOIRE, 8), zone)
				encre = Charte.NOIR_PANNEAU
			elif bool(liaison.club(int(e.id)).get("own", false)): encre = Charte.DORE
			toile.draw_string(police, zone.position + Vector2(C.px(7), C.px(2) + police.get_ascent(int(e.corps))), e.texte, HORIZONTAL_ALIGNMENT_LEFT, -1, int(e.corps), encre)

# ---------------------------------------------------------------------------------------------------------------

static func construire(app: Control, canvas: Control, zone: Rect2, accounts: Dictionary) -> void:
	var clubs: Array = accounts.get("clubs", [])
	if clubs.is_empty():
		# Carrière sans comptes de clubs (ancienne sauvegarde) : l'état seul.
		var vide := Brique._panneau(canvas, zone, "Santé financière", "FinanceClubsHealth")
		U.icon(vide, "lock", Vector2(zone.size.x / 2.0 - 40, zone.size.y / 2.0 - 90), Charte.IVOIRE_3, 80)
		Brique._titre(vide, zone.size.x / 2.0, zone.size.y / 2.0 + 40, "COMPTES NON SUIVIS", 32, Charte.IVOIRE_2, zone.size.x - 60, HORIZONTAL_ALIGNMENT_CENTER).name = "FinanceClubsEmpty"
		return
	var liaison := Liaison.new()
	liaison.app = app
	liaison.clubs = clubs
	var own := -1
	for c: Dictionary in clubs:
		if bool(c.get("own", false)): own = int(c.id)
	liaison.choisi = int(app.management_ui.get(SELECTION, own))
	if liaison.club(liaison.choisi).is_empty(): liaison.choisi = own if own >= 0 else int(clubs[0].id)
	var estime := clubs.any(func(c: Dictionary): return c.get("estimation") is Dictionary)
	var gauche := zone.size.x if not estime else roundf(zone.size.x * (.57 if zone.size.x >= 2000.0 else .595))
	_liste(app, canvas, Rect2(zone.position, Vector2(gauche, zone.size.y)), liaison)
	if estime: _carte(app, canvas, Rect2(zone.position.x + gauche + 16, zone.position.y, zone.size.x - gauche - 16, zone.size.y), liaison)
	liaison.peindre()

static func _liste(app: Control, canvas: Control, zone: Rect2, liaison: Liaison) -> void:
	var largeur := zone.size.x
	var etroit := Brique._etroit()
	var panel := Brique._panneau(canvas, zone, "", "FinanceClubsHealth")
	# Les rappels de signaux ne retiennent pas la liaison : le panneau la garde en vie.
	panel.set_meta("liaison", liaison)
	U.icon(panel, "trophy", Vector2(18, 18), Charte.DORE, 28)
	# Compteurs par état, à droite du titre ; un clic choisit le premier club de cet état.
	var x := largeur - 18.0
	for i in range(ETATS.size() - 1, -1, -1):
		var etat: Array = ETATS[i]
		var membres := liaison.clubs.filter(func(c: Dictionary): return str(c.get("etiquette", "")) == etat[0])
		if membres.is_empty(): continue
		var texte := "%s · %d" % [str(etat[1]).to_upper(), membres.size()]
		var large := Pieces.largeur_titre(texte, 18) + 22.0
		x -= large
		var premier := int(membres[0].id)
		_pastille(panel, Rect2(x, 16, large, 32), texte, TEINTES[etat[0]], 18)
		var bouton := _zone_nue(panel, Rect2(x, 16, large, 32), "FinanceClubsCount_" + str(etat[0]), str(etat[1]))
		bouton.pressed.connect(func():
			if liaison.choisi != premier: liaison.cliquer(premier))
		x -= 8.0
	var titre := "SANTÉ FINANCIÈRE"
	var complet := titre + " · " + P.league_name(app.model).to_upper()
	if Pieces.largeur_titre(complet, 28) <= x - 70.0: titre = complet
	Brique._titre(panel, 56, 42, titre, 28, Charte.IVOIRE, x - 62.0).name = "CardTitle"

	# Colonnes, de droite à gauche.
	var large_liste := largeur >= 1150.0 and not etroit
	var x_fleche := largeur - 52.0
	var w_saisons := 0.0 if etroit else 112.0
	var x_saisons := x_fleche - w_saisons - 6.0
	var w_puissance := 250.0 if large_liste else 180.0
	var x_puissance := x_saisons - w_puissance - (20.0 if w_saisons > 0.0 else 8.0)
	var w_proprio := 224.0 if large_liste else 34.0
	var x_proprio := x_puissance - w_proprio - 18.0
	var w_sante := 138.0
	var x_sante := x_proprio - w_sante - 12.0
	var x_nom := 122.0
	var entete := func(px: float, texte: String, w: float): Brique._etiquette(panel, px, 84, texte, w)
	entete.call(30.0, "#", 30.0)
	entete.call(x_nom, "Club", 200.0)
	entete.call(x_sante, "Santé", w_sante)
	if large_liste: entete.call(x_proprio, "Propriétaire", w_proprio)
	var nous: Variant = null
	for c: Dictionary in liaison.clubs:
		if bool(c.get("own", false)) and c.get("estimation") is Dictionary: nous = float(c.estimation.puissance[0])
	if liaison.clubs.any(func(c: Dictionary): return c.get("estimation") is Dictionary):
		entete.call(x_puissance, "Puissance" if etroit else "Puissance est." if not large_liste else "Puissance estimée", w_puissance - 70.0)
		if nous != null:
			D.line(panel, Vector2(x_puissance + w_puissance - 66, 70), Vector2(x_puissance + w_puissance - 66, 88), Charte.DORE, 3)
			D.text(panel, x_puissance + w_puissance, 84, "NOUS", 15, Charte.DORE, 600, 58, HORIZONTAL_ALIGNMENT_RIGHT)
	if w_saisons > 0.0: entete.call(x_saisons + 8.0, "3 saisons", w_saisons)

	var haut := 96.0
	var pas := minf(66.0, (zone.size.y - haut - 8.0) / maxf(1.0, liaison.clubs.size()))
	var cote := minf(50.0, pas - 6.0)
	for i in liaison.clubs.size():
		var club: Dictionary = liaison.clubs[i]
		var id := int(club.get("id", -1))
		var mien := bool(club.get("own", false))
		var y := haut + i * pas
		D.line(panel, Vector2(16, y), Vector2(largeur - 16, y), Charte.FILET)
		var ligne := _zone_nue(panel, Rect2(12, y + 1, largeur - 24, pas - 2), "FinanceClubRow%d" % i, G.club_name(club))
		ligne.set_meta("club_id", id)
		ligne.tooltip_text = ""
		load("res://ui/survol_ligne.gd").rayer_ligne(ligne, i)
		var fond := Panel.new()
		fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ligne.add_child(fond)
		liaison.fonds[id] = fond
		ligne.pressed.connect(liaison.cliquer.bind(id))
		var h := pas - 2.0
		var milieu := h / 2.0
		var base := milieu + 8.0
		if mien: D.line(ligne, Vector2(0, 3), Vector2(0, h - 3), Charte.DORE, 5)
		D.text(ligne, 32, base + 1, str(i + 1), 24, Charte.DORE if mien else Charte.IVOIRE_2, 700, 36, HORIZONTAL_ALIGNMENT_CENTER)
		_blason(ligne, club, Rect2(52, milieu - cote / 2.0, cote, cote))
		var ecusson := _zone_nue(ligne, Rect2(52, milieu - cote / 2.0, cote, cote), "FinanceClubCrest%d" % i, "Fiche · " + G.club_name(club))
		ecusson.pressed.connect(liaison.ouvrir.bind(id))
		Brique._bloc(ligne, Rect2(104, milieu - cote * .34, 6, cote * .68), Color(str(G.identity(club).get("color", club.get("color", "#b94850")))))
		var nom_x := x_nom - 12.0
		var nom_max := x_sante - 12.0 - nom_x - 8.0
		var nom := G.club_name(club)
		var large_nom := minf(nom_max, C.font(700).get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(21))).x / C.density + 12.0)
		var lien := _nom(app, ligne, Rect2(nom_x - 4, milieu - 16, large_nom, 32), id, nom, "FinanceClubName%d" % i, liaison)
		if mien and nom_max - large_nom >= 68.0:
			var pastille := _pastille(ligne, Rect2(nom_x + large_nom, milieu - 14, 62, 28), "NOUS", Charte.DORE, 16)
			pastille.name = "FinanceClubOwn"
		var sante := _pastille(ligne, Rect2(x_sante - 12, milieu - 15, w_sante, 30), str(club.get("libelle", "—")).to_upper(), teinte(club), 17)
		sante.name = "FinanceClubHealth%d" % i
		var proprio: Variant = club.get("proprietaire")
		if proprio is Dictionary:
			var icone := Proprietaire.new()
			icone.name = "FinanceClubOwner%d" % i
			icone.type = str(proprio.get("type", ""))
			icone.tooltip_text = str(proprio.get("libelle", ""))
			icone.mouse_filter = Control.MOUSE_FILTER_PASS
			ligne.add_child(icone)
			D.place(icone, Rect2(x_proprio - 12, milieu - 15, 30, 30))
			if large_liste: Brique._texte(ligne, x_proprio + 28, base - 1, str(proprio.get("libelle", "")), 20, Charte.IVOIRE, w_proprio - 40)
		var estimation: Variant = club.get("estimation")
		if estimation is Dictionary:
			var rail := D.rect(ligne, Rect2(x_puissance - 12, milieu - 7, w_puissance, 14), Charte.PANNEAU_3, 7)
			rail.name = "FinanceClubPower%d" % i
			var bas := float(estimation.puissance[0])
			var haut_p := float(estimation.puissance[1])
			var long := maxf(18.0, (haut_p - bas) * w_puissance)
			var debut := clampf((bas + haut_p) / 2.0 * w_puissance - long / 2.0, 0.0, w_puissance - long)
			D.rect(rail, Rect2(debut, 0, long, 14), teinte(club), 7)
			if nous != null:
				var repere := clampf(float(nous) * w_puissance, 2.0, w_puissance - 2.0)
				D.line(rail, Vector2(repere - 1.5, -7), Vector2(repere - 1.5, 21), Charte.DORE, 3)
		if w_saisons > 0.0:
			var saisons := Saisons.new()
			saisons.name = "FinanceClubCurve%d" % i
			saisons.etat = teinte(club)
			for point: Variant in club.get("courbe", []):
				if point is Dictionary: saisons.resultats.append(float(point.get("resultat", 0)))
			saisons.tooltip_text = Health.reading(club)
			saisons.mouse_filter = Control.MOUSE_FILTER_PASS
			ligne.add_child(saisons)
			D.place(saisons, Rect2(x_saisons - 12, milieu - 9, w_saisons, 18))
		var fleche := _zone_nue(ligne, Rect2(x_fleche - 12, milieu - 18, 36, 36), "FinanceClubSheet%d" % i, "Fiche · " + G.club_name(club))
		U.icon(fleche, "arrow", Vector2(7, 7), Charte.IVOIRE_2, 22)
		fleche.pressed.connect(liaison.ouvrir.bind(id))
		for souris: Control in [ligne, ecusson, lien, fleche]:
			souris.mouse_entered.connect(liaison.survoler.bind(id))
			souris.mouse_exited.connect(func():
				if is_instance_valid(ligne) and not ligne.get_global_rect().has_point(ligne.get_global_mouse_position()): liaison.survoler(-1))
		ligne.focus_entered.connect(liaison.survoler.bind(id))
		ligne.focus_exited.connect(liaison.survoler.bind(-1))

static func _carte(app: Control, canvas: Control, zone: Rect2, liaison: Liaison) -> void:
	var panel := Brique._panneau(canvas, zone, "", "FinanceClubsMap")
	U.icon(panel, "target", Vector2(18, 18), Charte.DORE, 28)
	var titre := "CARTE DES PUISSANCES"
	Brique._titre(panel, 56, 42, titre, 28, Charte.IVOIRE, zone.size.x - 74).name = "CardTitle"
	var libre := zone.size.x - 56.0 - Pieces.largeur_titre(titre, 28) - 40.0
	if libre >= 250.0:
		var cartouche := _zone_nue(panel, Rect2(zone.size.x - 18 - libre, 14, libre, 36), "FinanceClubsFocus", "Fiche du club")
		for etat in ["normal", "hover", "pressed", "hover_pressed"]:
			var pilule := _boite(Color.TRANSPARENT if etat == "normal" else Charte.PANNEAU_2, 18, Charte.IVOIRE, 2)
			pilule.content_margin_right = C.px(18)
			cartouche.add_theme_stylebox_override(etat, pilule)
		cartouche.add_theme_font_override("font", Charte.TITRE_GRAS)
		cartouche.add_theme_font_size_override("font_size", C.font_px(19))
		cartouche.clip_text = true
		cartouche.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		cartouche.pressed.connect(func(): liaison.ouvrir(liaison.montre()))
		cartouche.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cartouche.set_meta("droite", float(C.px(zone.size.x - 18)))
		cartouche.set_meta("libre", float(C.px(libre)))
		liaison.cartouche = cartouche
	var plot := Rect2(56, 66, zone.size.x - 74, zone.size.y - 118)
	var carte := Carte.new()
	carte.name = "FinanceClubsPlot"
	carte.liaison = liaison
	carte.tous_les_noms = not Brique._etroit()
	panel.add_child(carte)
	D.place(carte, plot)
	liaison.carte = carte
	carte.placer()
	var calque := Control.new()
	calque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	calque.z_index = 3
	carte.add_child(calque)
	D.place(calque, Rect2(Vector2.ZERO, plot.size))
	calque.draw.connect(carte.noms.bind(calque))
	carte.calque = calque
	for i in liaison.clubs.size():
		var club: Dictionary = liaison.clubs[i]
		var id := int(club.get("id", -1))
		if not carte.centres.has(id): continue
		var point := Button.new()
		point.name = "FinanceClubPoint%d" % i
		point.focus_mode = Control.FOCUS_ALL
		point.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		point.accessibility_name = G.club_name(club)
		point.tooltip_text = G.club_name(club)
		point.add_theme_stylebox_override("focus", _boite(Color.TRANSPARENT, 60, Charte.IVOIRE, 3))
		point.set_meta("club_id", id)
		carte.add_child(point)
		var blason := ecusson(club, C.px(47))
		point.add_child(blason)
		point.pressed.connect(liaison.cliquer.bind(id))
		point.mouse_entered.connect(liaison.survoler.bind(id))
		point.mouse_exited.connect(liaison.survoler.bind(-1))
		carte.points[id] = point
	Brique._etiquette(panel, plot.position.x + plot.size.x / 2.0, zone.size.y - 20, LF.libelle("salaires_joueurs") + " estimés →", plot.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	var vertical := Brique._etiquette(panel, 0, 20, "Trésorerie estimée →", plot.size.y, HORIZONTAL_ALIGNMENT_LEFT)
	vertical.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical.rotation = -PI / 2.0
	vertical.position = Vector2(C.px(30) - vertical.size.y / 2.0, C.px(plot.position.y + plot.size.y))

## Nom cliquable : comme Link.name_link, mais la sélection est retenue avant que l'historique ne photographie l'écran,
## pour que « retour » la rende.
static func _nom(app: Control, parent: Node, rectangle: Rect2, id: int, nom: String, node: String, liaison: Liaison) -> Control:
	if not Link.available(app, "club", str(id)):
		return Link.name_link(app, parent, rectangle, "club", str(id), nom, 21, Charte.IVOIRE, node)
	var lien := Link.styled_button(parent, rectangle, nom, 21, Charte.IVOIRE, node)
	lien.tooltip_text = "Ouvrir · " + nom
	lien.accessibility_name = "Ouvrir · " + nom
	lien.set_meta("entity_kind", "club")
	lien.set_meta("entity_id", str(id))
	lien.pressed.connect(liaison.ouvrir.bind(id))
	return lien

static func _pastille(parent: Node, rectangle: Rect2, texte: String, couleur: Color, corps: int) -> Panel:
	var boite := D.rect(parent, rectangle, Color(couleur, .17), int(rectangle.size.y / 2.0))
	var label := D.text(boite, rectangle.size.x / 2.0, rectangle.size.y / 2.0 + corps * .36, texte, corps, couleur, 700, rectangle.size.x - 8, HORIZONTAL_ALIGNMENT_CENTER)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return boite

static func _blason(parent: Node, club: Dictionary, rectangle: Rect2) -> void:
	var blason := ecusson(club, C.px(rectangle.size.x))
	parent.add_child(blason)
	D.place(blason, rectangle)

## Bouton sans dessin (contour au focus clavier seulement).
static func _zone_nue(parent: Node, rectangle: Rect2, id: String, libelle: String) -> Button:
	var zone := Button.new()
	zone.name = id
	zone.focus_mode = Control.FOCUS_ALL
	zone.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	zone.accessibility_name = libelle
	zone.tooltip_text = libelle
	for etat in ["normal", "hover", "pressed", "hover_pressed", "disabled"]: zone.add_theme_stylebox_override(etat, StyleBoxEmpty.new())
	zone.add_theme_stylebox_override("focus", _boite(Color.TRANSPARENT, 12, Color(Charte.IVOIRE, .55), 2))
	parent.add_child(zone)
	D.place(zone, rectangle)
	return zone
