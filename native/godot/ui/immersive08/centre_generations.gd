extends RefCounted
## Centre de formation, onglet « Générations » : la rivière (choix 52 = C de Léo, 07/12/2026). Chaque génération est un
## ruban qui coule du Centre au contrat pro, à l'équipe première puis à la sélection ; les départs se jettent dans un
## bassin gris. À droite, la génération choisie. Tout vient du moteur (`generations`, `promotions`, `riviere`) : une
## saison dont un chiffre n'est plus connu affiche « – », jamais une estimation.
const V = preload("res://ui/immersive08/centre_visuel.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/carnet_skin.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const Charte = preload("res://ui/charte.gd")
const Fenetre = preload("res://ui/immersive08/fenetre_visuelle.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Fleches = preload("res://ui/fleches_progression.gd")
const Bassin = preload("res://ui/immersive08/bassin_recrutement.gd")

const L_RIVIERE := 1672.0
const X_PANNEAU := 1690.0
## Abscisses des quatre étapes (bord gauche des nœuds), en unités du panneau de la rivière.
const ETAPES_X := [330.0, 790.0, 1160.0, 1500.0]
const ETAPES := [["Centre", "school"], ["Contrat pro", "folder"], ["Équipe 1re", "ball"], ["Sélection", "star"]]
const NOEUD := 20.0
const HAUT := 140.0
const COURANTE := Color("f39a3d")
const PASSEES := [Color("ee7fb0"), Color("ad8ff7"), Color("5aaef0"), Color("3cc7b4"), Color("4fd08a"), Color("e8c34a")]
const GRIS := Color("8d9a95")
## Générations dessinées au plus en même temps (la fenêtre suit la génération choisie).
const VISIBLES := 7
const FENETRE := "GenerationsFenetre"

## Rubans (courbes en S) et nœuds, dessinés d'un bloc ; coordonnées en unités du panneau.
class Dessin extends Control:
	var rubans: Array = []  # [x0, y0, h0, x1, y1, h1, couleur]
	var noeuds: Array = []  # [rect, couleur, pointille]
	var traits: Array = []  # [depuis, vers, couleur]
	var unite := 1.0

	func _draw() -> void:
		for r: Array in rubans:
			var haut := PackedVector2Array()
			var bas := PackedVector2Array()
			for i in 33:
				var t := i / 32.0
				var m: float = (r[0] + r[3]) / 2.0
				var x := bezier_interpolate(r[0], m, m, r[3], t)
				var s := t * t * (3.0 - 2.0 * t)
				var y := lerpf(r[1], r[4], s)
				var h := maxf(2.5, lerpf(r[2], r[5], s))
				haut.append(Vector2(x, y) * unite)
				bas.append(Vector2(x, y + h) * unite)
			var teinte: Color = r[6]
			for i in 32:
				draw_colored_polygon(PackedVector2Array([haut[i], haut[i + 1], bas[i + 1], bas[i]]), teinte)
			var bord := Color(teinte, teinte.a * .5)
			draw_polyline(haut, bord, 1.0, true)
			draw_polyline(bas, bord, 1.0, true)
		for t: Array in traits:
			draw_dashed_line(t[0] * unite, t[1] * unite, t[2], 1.5, 5.0, true, true)
		for n: Array in noeuds:
			var zone := Rect2((n[0] as Rect2).position * unite, (n[0] as Rect2).size * unite)
			if n[2]:
				var a := zone.position
				var b := zone.end
				for seg: Array in [[a, Vector2(b.x, a.y)], [Vector2(b.x, a.y), b], [b, Vector2(a.x, b.y)], [Vector2(a.x, b.y), a]]:
					draw_dashed_line(seg[0], seg[1], n[1], 1.5, 4.0, true, true)
			else:
				var s := StyleBoxFlat.new()
				s.bg_color = n[1]
				s.set_corner_radius_all(int(minf(4.0 * unite, minf(zone.size.x, zone.size.y) / 2.0)))
				draw_style_box(s, zone)

# --- Données --------------------------------------------------------------------------------------------------------

static func saison_courante(data: Dictionary) -> int:
	return int(data.get("context", {}).get("season", 0))

## Les générations, de la plus ancienne à la saison en cours. `partis`, `total`, `promus` valent null quand le jeu ne les
## connaît pas à coup sûr.
static func generations(data: Dictionary) -> Array:
	var courante := saison_courante(data)
	var riviere: Dictionary = data.get("riviere", {})
	var promus := {}
	for e: Dictionary in riviere.get("promus", []): promus[int(e.season)] = e.joueurs
	var partis := {}
	for e: Dictionary in riviere.get("partis", []): partis[int(e.season)] = e.joueurs
	var totaux := {}
	for e: Dictionary in riviere.get("totaux", []): totaux[int(e.season)] = int(e.total)
	var archives: Array = data.get("generations", []).duplicate()
	archives.sort_custom(func(a: Dictionary, b: Dictionary): return int(a.season) < int(b.season))
	var liste: Array = []
	for a: Dictionary in archives:
		var s := int(a.season)
		if s >= courante: continue
		var pros := int(a.get("graduates", 0))
		var connus: Variant = promus.get(s, [] if pros == 0 else null)
		liste.append({"saison": s, "courante": false, "pros": pros, "promus": connus, "partis": partis.get(s),
			"reputation": int(a.get("reputation", 0)), "espoirs": a.get("players", []), "total": totaux.get(s)})
	var ceux: Array = promus.get(courante, [])
	liste.append({"saison": courante, "courante": true, "pros": maxi(ceux.size(), data.get("promotions", []).size()), "promus": ceux, "partis": null if (partis.get(courante, []) as Array).is_empty() else partis[courante],
		"reputation": int(data.get("reputation", 0)), "espoirs": data.get("players", []), "total": data.get("players", []).size()})
	for i in liste.size():
		var g: Dictionary = liste[i]
		g.libelle = G.season_label(g.saison)
		g.couleur = COURANTE if g.courante else PASSEES[posmod(int(g.saison) - 1, PASSEES.size())]
		# Un passé pro introuvable n'a pas de minutes : le compte de la génération n'est plus sûr.
		g.premiere = null if g.promus == null or (g.promus as Array).any(func(j: Dictionary): return j.get("minutes", 0) == null) else (g.promus as Array).filter(func(j: Dictionary): return float(j.minutes) > 0).size()
		g.selection = null if g.promus == null else (g.promus as Array).filter(func(j: Dictionary): return int(j.get("selections", 0)) > 0).size()
		g.sortis = null if g.partis == null else int(g.pros) + (g.partis as Array).size()
	return liste

static func _choix(ctx: Dictionary, liste: Array) -> int:
	var voulu: Variant = ctx.state.get("riviere_saison")
	if voulu != null:
		for i in liste.size():
			if int(liste[i].saison) == int(voulu): return i
	if int(liste[-1].pros) > 0: return liste.size() - 1
	for i in range(liste.size() - 2, -1, -1):
		if int(liste[i].pros) > 0: return i
	return liste.size() - 1

static func _choisir(ctx: Dictionary, saison: int) -> Callable:
	return func():
		ctx.state.riviere_saison = saison
		(ctx.reconstruire as Callable).call()

static func _effectif(ctx: Dictionary, id: String) -> Dictionary:
	for p: Variant in ctx.app.model.get("squad", []):
		if p is Dictionary and str(p.get("id", "")) == id: return p
	return {}

static func _club(ctx: Dictionary, id: Variant) -> Dictionary:
	if id == null: return {}
	for liste: Array in [ctx.app.model.get("league", []), ctx.app.model.get("meta", {}).get("catalogue", [])]:
		for c: Variant in liste:
			if c is Dictionary and c.has("id") and int(c.id) == int(id): return c
	return {}

static func _nombre(v: Variant) -> String:
	return "–" if v == null else G.n(v)

## Taille minimale d'une police en unités du gabarit (plancher de 12 px à la densité réelle).
static func _t(taille: float) -> float:
	return maxf(taille, ceilf(float(C.plancher) / C.density))

static func _chiffre(parent: Node, x: float, base: float, valeur: String, taille: int, couleur: Color, large: float = 0.0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := V.chiffre(parent, x, base, valeur, taille, couleur, large if large > 0 else _large(valeur, taille) + 6.0, align)
	return l

static func _large(valeur: String, taille: int) -> float:
	return Charte.TITRE_EXTRA.get_string_size(valeur, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(taille))).x / C.density

# --- Écran ----------------------------------------------------------------------------------------------------------

static func poser(ctx: Dictionary, zone: Rect2) -> void:
	var liste := generations(ctx.data)
	var choix := _choix(ctx, liste)
	_riviere(ctx, Rect2(0, zone.position.y, L_RIVIERE, zone.size.y), liste, choix)
	_panneau(ctx, Rect2(X_PANNEAU, zone.position.y, V.LARGEUR - X_PANNEAU, zone.size.y), liste, choix)
	Bassin.rouvrir(ctx)

## Échelle (unités par jeune) pour que les nœuds d'une colonne tiennent dans `place`, avec une hauteur minimale.
static func _echelle(valeurs: Array, place: float, mini_h: float, ecart: float, maxi_k: float) -> float:
	var k := maxi_k
	for essai in 80:
		var total := -ecart
		for v: Variant in valeurs: total += maxf(mini_h, float(v) * k) + ecart
		if total <= place: break
		k *= .93
	return k

static func _riviere(ctx: Dictionary, zone: Rect2, liste: Array, choix: int) -> void:
	var data: Dictionary = ctx.data
	var p := V.panneau(ctx.racine, zone, "La rivière des générations", "trophy", "GenerationsFrise")
	# En-tête : pros formés sur les saisons gardées et réputation du centre.
	var formes := 0
	for g: Dictionary in liste: formes += int(g.pros)
	var x := zone.size.x - 22.0
	for paire: Array in [[G.n(data.get("reputation", 0)), "RÉPUTATION", V.REPUTATION, "GenerationsReputation"], [G.n(formes), "PROS FORMÉS", V.PROGRES, "GenerationsFormes"]]:
		var l := R.largeur(paire[1], 18) + 4.0
		x -= l
		V.texte(p, x, 41, paire[1], 18, Charte.IVOIRE_2, l, HORIZONTAL_ALIGNMENT_LEFT, 700, false)
		x -= _large(paire[0], 28) + 14.0
		_chiffre(p, x, 43, paire[0], 28, paire[2]).name = paire[3]
		x -= 28.0
	for i in ETAPES.size():
		var titre := str(ETAPES[i][0]).to_upper()
		var l := R.largeur(titre, 20) + 32.0
		var cx: float = ETAPES_X[i] + NOEUD / 2.0
		var x0 := minf(cx - l / 2.0, zone.size.x - l - 14.0)
		V.icone(p, Rect2(x0, 86, 22, 22), ETAPES[i][1], Charte.IVOIRE_2)
		V.texte(p, x0 + 30, 105, titre, 20, Charte.IVOIRE_2, l, HORIZONTAL_ALIGNMENT_LEFT, 700, false)
	var dessin := Dessin.new()
	dessin.name = "GenerationsDessin"
	dessin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(dessin)
	D.place(dessin, Rect2(0, 0, zone.size.x, zone.size.y))
	dessin.unite = C.density

	var debut := clampi(choix - VISIBLES / 2, 0, maxi(0, liste.size() - VISIBLES))
	var vus: Array = liste.slice(debut, debut + VISIBLES)
	var choisie: Dictionary = liste[choix]
	var bas := zone.size.y - 24.0
	var place := bas - HAUT
	var ligne := _t(26) + 8.0
	# Colonne du Centre : la saison en cours montre tout le centre, une saison passée ceux qui l'ont quitté.
	var tailles: Array = []
	for g: Dictionary in vus:
		tailles.append((g.espoirs as Array).size() + int(g.pros) if g.courante else int(g.pros) + (0 if g.partis == null else (g.partis as Array).size()))
	var k := _echelle(tailles, place, ligne, 14.0, 11.0)
	var places := maxi(0, int(data.get("places", 0)))
	var departs := 0
	var inconnus := false
	for g: Dictionary in vus:
		if g.partis != null: departs += (g.partis as Array).size()
		elif not g.courante: inconnus = true
	# Colonnes suivantes : pros empilés depuis le haut, puis les places libres et le bassin des départs.
	var y := HAUT
	var colonnes: Array = [{}, {}, {}, {}]
	# Une seule génération : le chemin à venir se pose plus bas et plus large, la rivière occupe le panneau.
	var seule := liste.size() == 1
	var depart := HAUT + (place * .2 if seule else 0.0)
	var fins := [HAUT, depart, depart, depart]
	for i in vus.size():
		var g: Dictionary = vus[i]
		var h := maxf(ligne, float(tailles[i]) * k)
		colonnes[0][g.saison] = [y, h]
		y += h + 14.0
	var k_pro := k
	var somme_pros := 0
	for g: Dictionary in vus: somme_pros += int(g.pros)
	# La partie haute (pros) garde au plus 60 % de la hauteur.
	if somme_pros > 0: k_pro = minf(k, place * .5 / somme_pros)
	for etape in [1, 2, 3]:
		for g: Dictionary in vus:
			var v: Variant = g.pros if etape == 1 else (g.premiere if etape == 2 else g.selection)
			if v == null or int(v) <= 0: continue
			var h := maxf(10.0, float(v) * k_pro)
			var haut_libre: float = fins[etape]
			colonnes[etape][g.saison] = [haut_libre, h, int(v)]
			fins[etape] = haut_libre + maxf(h, ligne - 8.0) + 10.0
	var courante: Dictionary = liste[-1]
	var libre := {}
	if courante in vus:
		var h := clampf(places * k, ligne, place * .16)
		if seule: h = place * .22
		libre = {"y": fins[1] + 12.0, "h": h}
		fins[1] = libre.y + h
	var y_partis: float = fins[1] + maxf(48.0, ligne + 16.0)
	var k_partis := 0.0 if departs == 0 else minf(k, maxf(10.0, bas - y_partis) / departs)
	var py := y_partis
	# Rubans.
	for g: Dictionary in vus:
		var s: int = g.saison
		var vif: bool = s == int(choisie.saison)
		var teinte: Color = g.couleur
		var alpha := .82 if vif else .38
		var n0: Array = colonnes[0][s]
		var pris := 0.0
		if colonnes[1].has(s):
			var n1: Array = colonnes[1][s]
			pris = minf(n0[1], maxf(8.0, float(g.pros) * k))
			dessin.rubans.append([ETAPES_X[0] + NOEUD, n0[0], pris, ETAPES_X[1], n1[0], n1[1], Color(teinte, alpha)])
		if g.courante and not libre.is_empty() and places > 0:
			var h := clampf(libre.h if seule else places * k, 12.0, maxf(12.0, n0[1] - pris))
			dessin.rubans.append([ETAPES_X[0] + NOEUD, n0[0] + pris, h, ETAPES_X[1], libre.y, libre.h, Color(teinte, .34 if vif else .24)])
		if g.partis != null and not (g.partis as Array).is_empty():
			var total := (g.partis as Array).size()
			var h0 := minf(total * k, maxf(4.0, n0[1] - pris))
			dessin.rubans.append([ETAPES_X[0] + NOEUD, n0[0] + pris, h0, ETAPES_X[1], py, total * k_partis, Color(GRIS, .34 if vif else .15)])
			py += total * k_partis
		for etape in [2, 3]:
			if not colonnes[etape].has(s) or not colonnes[etape - 1].has(s): continue
			var a: Array = colonnes[etape - 1][s]
			var b: Array = colonnes[etape][s]
			dessin.rubans.append([ETAPES_X[etape - 1] + NOEUD, a[0], minf(a[1], b[1]), ETAPES_X[etape], b[0], b[1], Color(teinte, alpha)])
	# Étapes encore vides : un repère pointillé, sans chiffre (la suite du chemin).
	for etape in [2, 3]:
		if (colonnes[etape] as Dictionary).is_empty():
			var h := maxf(36.0, libre.get("h", 36.0))
			dessin.noeuds.append([Rect2(ETAPES_X[etape], depart, NOEUD, h), Color(Charte.IVOIRE_3, .55), true])
			# La suite du chemin, en pointillé.
			if seule: dessin.traits.append([Vector2(ETAPES_X[etape - 1] + NOEUD + (170.0 if etape == 2 else 8.0), depart + h / 2.0), Vector2(ETAPES_X[etape] - 8.0, depart + h / 2.0), Color(Charte.IVOIRE_3, .45)])
	if (colonnes[1] as Dictionary).is_empty() and libre.is_empty():
		dessin.noeuds.append([Rect2(ETAPES_X[1], depart, NOEUD, 36.0), Color(Charte.IVOIRE_3, .55), true])
	# Nœuds, chiffres et noms de saison (clic = cette génération).
	for i in vus.size():
		var g: Dictionary = vus[i]
		var s: int = g.saison
		var teinte: Color = g.couleur
		var vif: bool = s == int(choisie.saison)
		var n0: Array = colonnes[0][s]
		dessin.noeuds.append([Rect2(ETAPES_X[0], n0[0], NOEUD, n0[1]), teinte, false])
		var valeur := G.n((g.espoirs as Array).size()) if g.courante else _nombre(g.sortis)
		var taille := 32 if vif else 26
		var milieu: float = n0[0] + n0[1] / 2.0 + _t(taille) * .34
		var lv := _large(valeur, taille)
		var ls := _large(str(g.libelle), taille)
		var droite: float = ETAPES_X[0] - 18.0
		_chiffre(p, droite - lv, milieu, valeur, taille, Charte.IVOIRE)
		_chiffre(p, droite - lv - 14.0 - ls, milieu, g.libelle, taille, teinte)
		var cible := C.reach(maxf(36.0, minf(n0[1], 96.0)))
		var b := V.zone_cliquable(p, Rect2(droite - lv - ls - 30.0, n0[0] + n0[1] / 2.0 - cible / 2.0, lv + ls + 30.0 + 18.0 + NOEUD, cible), _choisir(ctx, s), "GenerationsSaison%d" % liste.find(g), "Génération %s" % g.libelle, 8)
		b.set_meta("saison", s)
		for etape in [1, 2, 3]:
			if not colonnes[etape].has(s): continue
			var n: Array = colonnes[etape][s]
			dessin.noeuds.append([Rect2(ETAPES_X[etape], n[0], NOEUD, n[1]), teinte, false])
			var hp := _t(24) + 8.0
			D.rect(p, Rect2(ETAPES_X[etape] + NOEUD + 4.0, n[0] + n[1] / 2.0 - hp / 2.0, _large(G.n(n[2]), 24) + 14.0, hp), Color(Charte.PANNEAU, .94), 999)
			var t := _chiffre(p, ETAPES_X[etape] + NOEUD + 11.0, n[0] + n[1] / 2.0 + _t(24) * .34, G.n(n[2]), 24, Charte.IVOIRE)
			t.name = "GenerationsCompte_%d_%d" % [s, etape]
			V.zone_cliquable(p, Rect2(ETAPES_X[etape] - 4.0, n[0] + n[1] / 2.0 - C.reach(36.0) / 2.0, NOEUD + 60.0, C.reach(36.0)), _choisir(ctx, s), "GenerationsNoeud_%d_%d" % [s, etape], "%s %s" % [g.libelle, ETAPES[etape][0]], 8)
	if not libre.is_empty():
		dessin.noeuds.append([Rect2(ETAPES_X[1], libre.y, NOEUD, libre.h), COURANTE, true])
		var texte_places := "%d place%s" % [places, "s" if places > 1 else ""]
		var l := _large(texte_places, 24)
		_chiffre(p, ETAPES_X[1] + NOEUD + 10.0, libre.y + libre.h / 2.0 + _t(24) * .34, texte_places, 24, COURANTE).name = "GenerationsPlaces"
		V.zone_cliquable(p, Rect2(ETAPES_X[1] - 4.0, libre.y + libre.h / 2.0 - C.reach(36.0) / 2.0, l + NOEUD + 22.0, C.reach(36.0)), V.aller(ctx, "Passerelle pro"), "GenerationsPlacesLien", texte_places, 8)
	if departs > 0 or inconnus:
		var h := departs * k_partis if departs > 0 else ligne
		dessin.noeuds.append([Rect2(ETAPES_X[1], y_partis, NOEUD, h), Color("6f7c78"), departs == 0])
		var cy := minf(y_partis + h / 2.0, bas - _t(34) - 4.0)
		V.texte(p, ETAPES_X[1] + NOEUD + 12.0, cy - 4.0, "PARTIS", 20, GRIS, 200, HORIZONTAL_ALIGNMENT_LEFT, 700, false)
		_chiffre(p, ETAPES_X[1] + NOEUD + 12.0, cy + _t(34), _nombre(null if inconnus else departs), 34, Charte.IVOIRE).name = "GenerationsPartisTotal"
	_bulle(ctx, p, dessin, colonnes, libre, choisie, fins)
	dessin.queue_redraw()

## Visages de la génération choisie, accrochés à son ruban : ses passés pro, ou pour la saison en cours sans pro les
## meilleurs potentiels du centre.
static func _bulle(ctx: Dictionary, p: Control, dessin: Dessin, colonnes: Array, libre: Dictionary, choisie: Dictionary, fins: Array) -> void:
	var s: int = choisie.saison
	var gens := _vedettes(ctx, choisie)
	if gens.is_empty(): return
	var ancre := Vector2.ZERO
	for etape in [2, 1]:
		if colonnes[etape].has(s):
			var n: Array = colonnes[etape][s]
			ancre = Vector2(ETAPES_X[etape] + NOEUD + (52.0 if etape == 1 else 46.0), n[0] + n[1] / 2.0)
			break
	if ancre == Vector2.ZERO:
		if not choisie.courante or libre.is_empty(): return
		ancre = Vector2(ETAPES_X[1] + NOEUD + 22.0 + _large("%d places" % int(ctx.data.get("places", 0)), 24), libre.y + libre.h / 2.0)
	var montres := gens.slice(0, 4)
	var cote := 66.0
	var pas := cote + 22.0
	var pastille := _t(26)
	var large := montres.size() * pas + 14.0
	var haut := cote + pastille + 34.0
	var x := ETAPES_X[2] + 60.0
	var y := minf(maxf(fins[2], fins[3]) + 46.0, p.size.y / C.density - haut - 30.0)
	if (colonnes[2] as Dictionary).is_empty() and not libre.is_empty() and choisie.courante: y = minf(libre.y + libre.h + 40.0, p.size.y / C.density - haut - 30.0)
	y = maxf(y, ancre.y + 40.0)
	var cadre := D.rect(p, Rect2(x, y, large, haut), Color(Charte.PANNEAU, .97), 16, choisie.couleur)
	cadre.name = "GenerationsBulle"
	dessin.traits.append([ancre, Vector2(x + 20.0, y), choisie.couleur])
	for i in montres.size():
		var j: Dictionary = montres[i]
		var cx := 18.0 + i * pas
		V.portrait(cadre, Rect2(cx, 12, cote, cote), j.fiche, choisie.couleur, true)
		_note(cadre, cx + cote / 2.0, 12 + cote + 8 + pastille / 2.0, j.fiche, "rating", pastille)
		if (j.clic as Callable).is_valid(): V.zone_cliquable(cadre, Rect2(cx - 6, 8, cote + 12, haut - 14), j.clic, "GenerationsVisage%d" % i, str(j.fiche.get("name", "")), 12)

## Pastille de la lettre du staff (jamais le chiffre) ; rien pour un joueur parti du club.
static func _note(parent: Control, cx: float, cy: float, p: Dictionary, champ: String, taille: float) -> void:
	if not p.has("id") or p.get("parti", false): return
	var l: Dictionary = Notation.lettre_champ(p, champ, true)
	if champ == "rating": Notation.pastille_note(parent, cx - Notation.largeur_note(l, taille) / 2.0, cy, l, taille, "GenerationsNiveau_" + str(p.id).validate_node_name())
	else: Notation.pastille(parent, cx - taille / 2.0, cy, int(l.bas), taille, "GenerationsPotentiel_" + str(p.id).validate_node_name())

## Une fiche complète existe (effectif, marché ou convoqué) : sinon le joueur n'est pas présenté comme cliquable.
static func _ouvrable(ctx: Dictionary, id: String) -> bool:
	return ctx.app.navigation_controller.entity_available({"kind": "player", "id": id})

## Les joueurs mis en avant pour une génération : {fiche, clic, minutes, sous, club}.
static func _vedettes(ctx: Dictionary, g: Dictionary) -> Array:
	var data: Dictionary = ctx.data
	var gens: Array = []
	if g.promus != null:
		for j: Dictionary in g.promus:
			var id := str(j.id)
			var chez_nous := _effectif(ctx, id)
			var fiche := chez_nous if not chez_nous.is_empty() else {"id": id, "name": j.name, "pos": j.pos, "parti": true}
			var club := {} if not chez_nous.is_empty() else _club(ctx, j.get("clubId"))
			var sous := str(fiche.get("pos", ""))
			if not chez_nous.is_empty(): sous += " · %s ans" % G.n(chez_nous.get("age", 0))
			elif not club.is_empty(): sous = G.club_name(club)
			var clic := (func(): V.ouvrir_fiche(ctx, id)) if _ouvrable(ctx, id) else Callable()
			var joues: Variant = j.get("minutes", 0)
			gens.append({"fiche": fiche, "clic": clic, "minutes": null if joues == null else int(joues), "sous": sous, "club": club, "ordre": -1 if joues == null else int(joues)})
		gens.sort_custom(func(a: Dictionary, b: Dictionary): return a.ordre > b.ordre if a.ordre != b.ordre else str(a.fiche.name) < str(b.fiche.name))
	if gens.is_empty() and g.courante:
		var meilleurs: Array = data.get("players", []).duplicate()
		meilleurs.sort_custom(V.par_potentiel)
		for j: Dictionary in meilleurs.slice(0, 3):
			var id := str(j.id)
			gens.append({"fiche": j, "clic": func(): V.fenetre_parcours(ctx, id), "minutes": int(j.get("minutes", 0)), "sous": "%s · %s ans" % [j.pos, G.n(j.age)], "club": {}, "espoir": true})
	return gens

# --- La génération choisie -------------------------------------------------------------------------------------------

static func _panneau(ctx: Dictionary, zone: Rect2, liste: Array, choix: int) -> void:
	var g: Dictionary = liste[choix]
	var teinte: Color = g.couleur
	var p := D.panel(ctx.racine, zone, "", "", "", "GenerationsPanneau")
	var L := zone.size.x
	var tete := D.rect(p, Rect2(0, 0, L, 76), teinte, 14)
	D.rect(tete, Rect2(0, 44, L, 32), teinte)
	var t := _chiffre(tete, 22, 54, g.libelle, 44, Charte.ENCRE)
	t.name = "GenerationsTitre"
	if g.courante:
		var l := R.largeur("EN COURS", 20) + 28.0
		var past := D.rect(tete, Rect2(L - l - 18, 76 / 2.0 - 20, l, 40), Charte.ENCRE, 999)
		V.texte(past, 14, 20 + _t(20) * .36, "EN COURS", 20, teinte, l, HORIZONTAL_ALIGNMENT_LEFT, 700, false)
	# Les quatre chiffres du chemin.
	var flux := [[G.n((g.espoirs as Array).size()) if g.courante else _nombre(g.sortis), "AU CENTRE" if g.courante else "SORTIS", Charte.IVOIRE, "Centre"],
		[G.n(g.pros), "PROS", V.PROGRES, "Pros"], [_nombre(g.premiere), "ÉQ. 1RE", Charte.MORAL, "Premiere"], [_nombre(g.selection), "SÉLECTION", Charte.DORE, "Selection"]]
	var w := (L - 16.0) / 4.0
	for i in flux.size():
		var cx := 8.0 + w * i + w / 2.0
		_chiffre(p, cx, 126, flux[i][0], 44, flux[i][2], w, HORIZONTAL_ALIGNMENT_CENTER).name = "GenerationsFlux" + str(flux[i][3])
		V.texte(p, cx, 126 + _t(18) + 4.0, flux[i][1], 18, Charte.IVOIRE_3, w, HORIZONTAL_ALIGNMENT_CENTER, 700, false)
	var y := 134.0 + _t(18) + 12.0
	D.rect(p, Rect2(0, y, L, 2), Charte.FILET)
	# Pied d'abord (sa hauteur fixe la place des joueurs) : réputation, départs, liste complète, saisons.
	var saisons := liste.size()
	var par_ligne := 4
	var h_puce := C.reach(40.0)
	var h_puces := ceili(saisons / float(par_ligne)) * (h_puce + 8.0) + 10.0
	var puces_y := zone.size.y - h_puces - 6.0
	var bouton_h := C.reach(52.0)
	var bouton_y := puces_y - bouton_h - 10.0
	var partis_h := (0.0 if g.courante else 54.0) if g.partis == null else (54.0 if (g.partis as Array).is_empty() else 108.0)
	# Recruteurs des jeunes (bassin_recrutement.gd) : ligne du bassin visé au-dessus de la liste ; rien dans une carrière d'avant.
	var tuile_h := Bassin.hauteur_tuile() if Bassin.actif(ctx.app) else 0.0
	if tuile_h > 0.0: Bassin.tuile(ctx, p, Rect2(14, bouton_y - tuile_h, L - 28, tuile_h - 10.0))
	var partis_y := bouton_y - tuile_h - partis_h - 8.0
	var rep_y := partis_y - 58.0
	_joueurs(ctx, p, Rect2(0, y + 2, L, rep_y - y - 4), g)
	D.rect(p, Rect2(0, rep_y, L, 2), Charte.FILET)
	V.texte(p, 22, rep_y + 37, "RÉPUTATION", 19, Charte.IVOIRE_2, 170, HORIZONTAL_ALIGNMENT_LEFT, 700, false)
	var rail := Rect2(196, rep_y + 25, L - 196 - 90, 10)
	D.rect(p, rail, Charte.PANNEAU_3, 5)
	if int(g.reputation) > 0: D.rect(p, Rect2(rail.position, Vector2(maxf(10.0, rail.size.x * clampf(float(g.reputation) / 100.0, 0, 1)), 10)), V.REPUTATION, 5)
	_chiffre(p, L - 22, rep_y + 42, G.n(g.reputation), 32, V.REPUTATION, 60, HORIZONTAL_ALIGNMENT_RIGHT)
	if partis_h > 0: _partis(ctx, p, Rect2(0, partis_y, L, partis_h), g.partis)
	var saison: int = g.saison
	var n := (g.espoirs as Array).size()
	var ouvrir := V.zone_cliquable(p, Rect2(14, bouton_y, L - 28, bouton_h), func(): fenetre(ctx, saison), "GenerationsOuvrirListe", "Les Espoirs de %s" % g.libelle, 12)
	ouvrir.add_theme_stylebox_override("normal", V.plat(Charte.PANNEAU_2, Charte.FILET, 1, 12))
	V.icone(ouvrir, Rect2(20, bouton_h / 2.0 - 13, 26, 26), "people", teinte)
	# La liste d'une saison passée s'arrête à 35 jeunes : son compte n'est donné qu'avec le total du centre.
	var libelle := "Les Espoirs"
	if g.total != null: libelle = "Les %d Espoirs" % int(g.total) if n >= int(g.total) else "%d des %d Espoirs" % [n, int(g.total)]
	V.texte(ouvrir, 60, bouton_h / 2.0 + _t(21) * .36, libelle, 21, Charte.IVOIRE, L - 160)
	V.icone(ouvrir, Rect2(L - 28 - 44, bouton_h / 2.0 - 12, 24, 24), "arrow", Charte.IVOIRE_2)
	ouvrir.disabled = n == 0
	D.rect(p, Rect2(0, puces_y - 4, L, 2), Charte.FILET)
	var wp := (L - 28.0 - 8.0 * (par_ligne - 1)) / par_ligne
	for i in saisons:
		var s: Dictionary = liste[i]
		var vif := i == choix
		var b := V.zone_cliquable(p, Rect2(14 + (i % par_ligne) * (wp + 8.0), puces_y + 8 + (i / par_ligne) * (h_puce + 8.0), wp, h_puce), _choisir(ctx, int(s.saison)), "GenerationsPuce%d" % i, str(s.libelle), 999)
		b.add_theme_stylebox_override("normal", V.plat(s.couleur if vif else Color.TRANSPARENT, s.couleur, 0 if vif else 2, Charte.RAYON_PILULE))
		V.texte(b, wp / 2.0, h_puce / 2.0 + _t(20) * .36, str(s.libelle), 20, Charte.ENCRE if vif else s.couleur, wp, HORIZONTAL_ALIGNMENT_CENTER, 700, false)

static func _joueurs(ctx: Dictionary, p: Control, zone: Rect2, g: Dictionary) -> void:
	var gens := _vedettes(ctx, g)
	if gens.is_empty(): return
	var y := zone.position.y
	var L := zone.size.x
	if gens[0].get("espoir", false):
		V.texte(p, 22, y + _t(18) + 12.0, "MEILLEURS POTENTIELS", 18, Charte.IVOIRE_3, L - 40, HORIZONTAL_ALIGNMENT_LEFT, 700, false)
		y += _t(18) + 20.0
	var h_min := maxf(104.0, _t(20) + _t(17) * 2.0 + 30.0)
	var n := clampi(int((zone.end.y - y) / h_min), 1, gens.size())
	var reste := gens.size() - n
	if reste > 0 and n > 1 and (zone.end.y - y) - n * h_min < C.reach(40.0):
		n -= 1
		reste += 1
	var h := minf(124.0, (zone.end.y - y - (C.reach(40.0) if reste > 0 else 0.0)) / n)
	for i in n:
		var j: Dictionary = gens[i]
		var f: Dictionary = j.fiche
		var cliquable := (j.clic as Callable).is_valid()
		var ligne: Control = Button.new() if cliquable else Control.new()
		ligne.name = "GenerationsPro%d" % i
		if cliquable:
			ligne.accessibility_name = str(f.get("name", ""))
			ligne.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			load("res://ui/survol_ligne.gd").appliquer(ligne, false, Color.TRANSPARENT, ctx.app.accent)
			(ligne as Button).pressed.connect(j.clic)
		p.add_child(ligne)
		D.place(ligne, Rect2(0, y + i * h, L, h))
		V.portrait(ligne, Rect2(18, h / 2.0 - 34, 68, 68), f, g.couleur, true)
		var droite := L - 18.0
		var pastille := _t(30)
		if not f.get("parti", false):
			for paire: Array in [["potential", "POT."], ["rating", "NIV."]]:
				_note(ligne, droite - pastille / 2.0, h / 2.0 + 10.0, f, paire[0], pastille)
				V.texte(ligne, droite - pastille / 2.0, h / 2.0 - pastille / 2.0 + 2.0, paire[1], 17, Charte.IVOIRE_3, 70, HORIZONTAL_ALIGNMENT_CENTER, 700, false)
				droite -= pastille + 18.0
		elif not (j.club as Dictionary).is_empty():
			var blason: Control = G.crest(j.club, C.px(46))
			ligne.add_child(blason)
			D.place(blason, Rect2(droite - 46, h / 2.0 - 23, 46, 46))
			droite -= 60.0
		var x := 100.0
		var largeur := droite - x - 4.0
		var haut := h / 2.0 - (_t(20) + _t(17) + _t(17) + 8.0) / 2.0
		var nom := V.texte(ligne, x, haut + _t(20) * .9, str(f.get("name", "")), 20, Charte.IVOIRE, largeur)
		nom.name = "GenerationsNom%d" % i
		V.texte(ligne, x, haut + _t(20) + _t(17) * .9 + 4.0, str(j.sous), 17, Charte.IVOIRE_2, largeur, HORIZONTAL_ALIGNMENT_LEFT, 500)
		var y_min := haut + _t(20) + _t(17) * 2.0 + 6.0
		var texte_min := "– min" if j.minutes == null else "%s min" % V.mille(j.minutes)
		var lm := V.largeur(texte_min, 17) + 4.0
		var rail := Rect2(x, y_min - 9.0, maxf(40.0, minf(110.0, largeur - lm - 12.0)), 8)
		D.rect(ligne, rail, Charte.PANNEAU_3, 4)
		if j.minutes != null and int(j.minutes) > 0: D.rect(ligne, Rect2(rail.position, Vector2(maxf(8.0, rail.size.x * clampf(float(j.minutes) / 800.0, 0, 1)), 8)), g.couleur, 4)
		V.texte(ligne, rail.end.x + 10.0, y_min, texte_min, 17, Charte.IVOIRE_2, lm, HORIZONTAL_ALIGNMENT_LEFT, 500)
		D.rect(ligne, Rect2(0, h - 2, L, 2), Charte.FILET)
	if reste > 0:
		var saison: int = g.saison
		var plus := V.zone_cliquable(p, Rect2(14, y + n * h, L - 28, C.reach(40.0)), func(): fenetre(ctx, saison, true), "GenerationsPlus", "Les autres passés pro", 8)
		V.texte(plus, (L - 28) / 2.0, C.reach(40.0) / 2.0 + _t(20) * .36, "+ %d" % reste, 20, g.couleur, 120, HORIZONTAL_ALIGNMENT_CENTER, 800, false)

## Départs : blasons des clubs rejoints (clic = fiche du club) puis silhouettes sans club.
static func _partis(ctx: Dictionary, p: Control, zone: Rect2, partis: Variant) -> void:
	D.rect(p, Rect2(0, zone.position.y, zone.size.x, 2), Charte.FILET)
	if partis == null:
		_chiffre(p, 22, zone.position.y + 40, "– partis", 28, Charte.IVOIRE_2).name = "GenerationsPartis"
		return
	var titre := "%d parti%s" % [partis.size(), "s" if partis.size() > 1 else ""]
	_chiffre(p, 22, zone.position.y + 40, titre, 28, Charte.IVOIRE).name = "GenerationsPartis"
	if partis.is_empty(): return
	var clubs: Array = []
	var sans := 0
	for j: Dictionary in partis:
		var c := _club(ctx, j.get("clubId"))
		if c.is_empty(): sans += 1
		else: clubs.append(c)
	var x := 22.0
	var y := zone.position.y + 54.0
	var max_blasons := 6 if sans > 0 else 9
	for i in mini(clubs.size(), max_blasons):
		var club: Dictionary = clubs[i]
		var id := str(int(club.id))
		var b := V.zone_cliquable(p, Rect2(x - 4, y - 4, 46, C.reach(46.0)), func(): ctx.app.navigation_controller.open_entity({"kind": "club", "id": id}), "GenerationsClub%d" % i, G.club_name(club), 8)
		var blason: Control = G.crest(club, C.px(38))
		b.add_child(blason)
		D.place(blason, Rect2(4, 4, 38, 38))
		x += 48.0
	if clubs.size() > max_blasons:
		_chiffre(p, x, y + 28, "+%d" % (clubs.size() - max_blasons), 24, Charte.IVOIRE_2)
		x += 52.0
	if sans > 0:
		x += 10.0 if not clubs.is_empty() else 0.0
		var rond := D.rect(p, Rect2(x, y, 38, 38), Charte.PANNEAU_3, 999)
		V.icone(rond, Rect2(8, 8, 22, 22), "people", Charte.IVOIRE_3)
		_chiffre(p, x + 48, y + 29, G.n(sans), 26, Charte.IVOIRE_2).name = "GenerationsSansClub"

# --- Petite fenêtre : tous les Espoirs d'une génération (colonnes et tris de l'ancienne liste) -----------------------

static func fenetre(ctx: Dictionary, saison: int, pros: bool = false) -> void:
	var data: Dictionary = ctx.data
	var g: Dictionary = {}
	for e: Dictionary in generations(data):
		if int(e.saison) == saison: g = e
	if g.is_empty(): return
	var L := 1660.0
	var H := 1020.0
	var fond := Fenetre.ouvrir(ctx.page, FENETRE, ("Passés pro · " if pros else "Les Espoirs · ") + str(g.libelle), "people", L, H)
	var local := ctx.duplicate()
	local.racine = fond
	local.reconstruire = func(): fenetre(ctx, saison, pros)
	var joueurs: Array = g.espoirs
	if pros: joueurs = _vedettes(ctx, g).map(func(v: Dictionary): return v.fiche.merged({"minutes": v.minutes}, true))
	var colonnes := [
		{"k": "nom", "t": "JOUEUR", "x": 16.0, "w": 460.0, "tri": true, "desc": false},
		{"k": "poste", "t": "POSTE", "x": 500.0, "w": 250.0, "tri": true, "desc": false},
		{"k": "age", "t": "ÂGE", "x": 770.0, "w": 60.0, "a": HORIZONTAL_ALIGNMENT_RIGHT, "tri": true},
		{"k": "niv", "t": "NIV.", "x": 860.0, "w": 80.0, "a": HORIZONTAL_ALIGNMENT_RIGHT, "tri": true},
		{"k": "pot", "t": "POT.", "x": 970.0, "w": 90.0, "a": HORIZONTAL_ALIGNMENT_RIGHT, "tri": true},
		{"k": "min", "t": "MINUTES", "x": 1090.0, "w": 140.0, "a": HORIZONTAL_ALIGNMENT_RIGHT, "tri": true},
		{"k": "traj", "t": "TRAJECTOIRE", "x": 1290.0, "w": 300.0, "tri": true, "desc": false},
	]
	var cellule := func(ligne: Control, col: Dictionary, p: Dictionary, h: float, base: float):
		var x: float = col.ax
		var w: float = col.w
		var a: HorizontalAlignment = col.get("a", HORIZONTAL_ALIGNMENT_LEFT)
		var parti: bool = p.get("parti", false)
		match str(col.k):
			"nom": V.cellule_joueur(ctx, ligne, x, h, base, p, w, "academy" if not V.joueur(data, str(p.id)).is_empty() else "")
			"poste": V.texte(ligne, x, base, str(p.get("pos", "")), 19, Charte.IVOIRE, w, a, 500)
			"age": V.texte(ligne, x, base, G.n(p.age) if p.has("age") else "–", 19, Charte.IVOIRE_2, w, a, 500)
			"niv":
				var niv := V.texte(ligne, x, base, "–" if parti else V.niveau_txt(p), 21, Charte.IVOIRE_3 if parti else V.couleur_champ(p, "rating"), w, a, 700, false)
				var fleche: Dictionary = {} if parti else Fleches.donnees(ctx.app, p).get("niveau", {})
				if not fleche.is_empty(): Fleches.marquer(ctx.app, niv, int(fleche.cran), fleche.serie, "Niveau", "Niveau_" + str(p.id).replace(":", "_"))
			"pot": V.texte(ligne, x, base, "–" if parti else V.potentiel_txt(p), 21, Charte.IVOIRE_3 if parti else V.couleur_champ(p, "potential"), w, a, 700, false)
			"min": V.texte(ligne, x, base, "–" if p.get("minutes", 0) == null else V.mille(p.get("minutes", 0)), 19, V.MINUTES, w, a, 700, false)
			"traj":
				if p.has("path") or p.has("strategy"):
					var t := V.trajectoire(str(p.get("path", p.get("strategy", "equilibre"))))
					R.pastille(ligne, x, base, str(t[1]), t[3], str(t[2]), "", 18)
	var cle := func(p: Dictionary, k: String) -> Variant:
		match k:
			"nom": return str(p.name)
			"poste": return str(p.get("pos", ""))
			"age": return int(p.get("age", 0))
			"niv": return null if p.get("parti", false) else V.valeur(p, "rating")
			"pot": return null if p.get("parti", false) else V.valeur(p, "potential")
			"min": return null if p.get("minutes", 0) == null else int(p.get("minutes", 0))
			"traj": return str(p.get("path", p.get("strategy", "")))
		return null
	var au_clic := func(p: Dictionary, _l: Control):
		var pid := str(p.id)
		Fenetre.fermer(ctx.page, FENETRE)
		if not V.joueur(data, pid).is_empty(): V.fenetre_parcours(ctx, pid)
		else: V.ouvrir_fiche(ctx, pid)
	V.liste(local, Rect2(24, 82, L - 48, H - 106), 0, colonnes, joueurs, cellule, cle, au_clic, func(p: Dictionary, _r: int): return "GenerationsJoueur_" + str(p.id).validate_node_name(), "GenerationsListe", [], ["pot", true])
	# Ligne sans fiche à ouvrir (parti du centre et introuvable) : ni survol ni clic.
	for e: Dictionary in joueurs:
		var pid := str(e.id)
		if not V.joueur(data, pid).is_empty() or _ouvrable(ctx, pid): continue
		var inerte := fond.find_child("GenerationsJoueur_" + pid.validate_node_name(), true, false) as Control
		if inerte != null:
			inerte.mouse_filter = Control.MOUSE_FILTER_IGNORE
			inerte.mouse_default_cursor_shape = Control.CURSOR_ARROW
			inerte.focus_mode = Control.FOCUS_NONE
