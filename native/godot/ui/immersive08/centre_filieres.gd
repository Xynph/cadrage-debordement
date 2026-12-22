extends RefCounted
## Centre de formation › onglet « Filières » (choix 51 = C « La carte du monde » de Léo, 07/12/2026 :
## captures/audit-esthetique-20261207/maquettes/centre-filieres/C.html). À gauche la même carte en points, déplaçable,
## que l'onglet Centres (carte_points.gd) : une carte par région du recrutement (visages, lettres de potentiel) et les
## clubs formateurs en blasons. À droite la région choisie : observation de la région, jeunes (le jeune choisi montre
## ses actions), clubs formateurs (partenariat), compteurs. En 1280 × 720 le panneau de droite se replie.
## Un clic choisit et valide ; les dépenses gardent leur confirmation (V.envoyer). Un jeune jamais observé n'a pas de
## lettre : le jeu ne donne aucune estimation avant la première observation.
const V = preload("res://ui/immersive08/centre_visuel.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/carnet_skin.gd")
const Charte = preload("res://ui/charte.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const CartePoints = preload("res://ui/carte_points.gd")
const Identite = preload("res://ui/player_identity.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Centres = preload("res://ui/immersive08/centre_centres.gd")
const Fenetre = preload("res://ui/immersive08/fenetre_visuelle.gd")
const Ferme = preload("res://ui/ferme.gd")

const L_PANNEAU := 716.0
const L_REPLIE := 84.0
const SESSIONS_REGION := 3   # observations de région par saison (moteur : discover)
const PARTENAIRES_MAX := 8   # moteur : partner
const FAMILLES := ["S", "A", "B", "C", "D", "E"]

## Régions : [drapeaux, couleur, lon, lat, positions préférées de la carte [angle°, distance]].
const REGIONS := {
	"France": [["fr"], R.VERT, 2.0, 46.5, [[200, 70], [225, 90], [180, 80]]],
	"Îles Britanniques": [["gb-eng", "gb-wls", "ie"], R.TURQUOISE, -4.0, 54.5, [[150, 55], [180, 60], [120, 70]]],
	"Europe": [["it", "ge", "pt"], R.BLEU, 20.0, 45.0, [[40, 70], [60, 90], [10, 90]]],
	"Afrique australe": [["za"], R.VIOLET, 24.0, -29.0, [[0, 110], [20, 90], [340, 110]]],
	"Océanie": [["nz", "au", "fj"], R.ORANGE, 160.0, -31.0, [[100, 90], [135, 100], [180, 120]]],
	"Japon": [["jp"], R.ROUGE, 138.0, 36.0, [[95, 60], [150, 80], [45, 60]]],
}
## Places des clubs formateurs de la carrière Monde (identifiant du moteur) : [lon, lat, couleur, couleur 2].
const CLUBS := {
	"feeder-0": [0.2, 43.6, "2a3f86", "d8323b"], "feeder-1": [-0.6, 47.6, "8a1f2d", "f2ecdc"], "feeder-2": [4.6, 44.8, "1d6b47", "f2ecdc"],
	"feeder-3": [-3.6, 51.6, "b3232f", "1d3b2a"], "feeder-4": [-1.6, 53.9, "f2ecdc", "2a3f86"], "feeder-5": [-7.6, 53.2, "1d6b47", "f0b53a"],
	"feeder-6": [-8.4, 40.6, "1d4f8a", "f2ecdc"], "feeder-7": [44.8, 41.8, "8a1f2d", "f2ecdc"], "feeder-8": [12.2, 45.2, "2a6f9e", "f0b53a"],
	"feeder-9": [19.2, -33.4, "0f6b4f", "f0b53a"], "feeder-10": [28.6, -25.8, "27408b", "f0b53a"],
	"feeder-11": [177.8, -17.8, "2a6f9e", "f2ecdc"], "feeder-12": [172.0, -43.5, "c0252f", "1b1f2a"], "feeder-13": [151.5, -26.5, "17737f", "f09a3a"],
	"feeder-14": [135.4, 34.6, "27408b", "d8323b"], "feeder-15": [140.2, 36.2, "c0252f", "f2ecdc"],
}
const FILTRES := [["", "Tous", Charte.IVOIRE], ["zero", "À observer", Charte.INTENSIF], ["suivis", "Observés", Charte.REPOS], ["essai", "Essai fait", Charte.GAIN]]
## Tris : [valeur, libellé, sens naturel décroissant]. La flèche inverse le sens.
const TRIS := [["suivi", "Suivi", true], ["pot", "Potentiel", true], ["age", "Âge", false], ["poste", "Poste", false], ["nom", "Nom", false], ["club", "Club", false], ["essai", "Essai", true]]
const TOUTES := "*"   # « Toutes régions » : tous les jeunes dans le panneau

# --- Mesures ------------------------------------------------------------------------------------------------------------
## Hauteur (unités) d'une ligne de texte de taille `s`, plancher de 12 px compris.
static func _fh(s: float) -> float: return maxf(s, 12.0 / C.density) * 1.25
static func _etroit() -> bool: return C.density < .6

static func _region(nom: String, rang: int) -> Array:
	if REGIONS.has(nom): return REGIONS[nom]
	return [["fr"], V.COULEURS[rang % V.COULEURS.size()], -2.0 + rang * 22.0, 20.0, []]

static func _garde(p: Dictionary, f: String) -> bool:
	match f:
		"zero": return int(p.scouted) == 0
		"suivis": return int(p.scouted) > 0 and not p.trial
		"essai": return bool(p.trial)
	return true

## Rang de la lettre de potentiel estimée par le staff ; -1 tant que le jeune n'a pas été observé.
static func _lettre(p: Dictionary) -> int:
	if int(p.scouted) < 1: return -1
	return int(Notation.lettre_champ(p, "potential", false).haut)

static func construire(ctx: Dictionary, zone: Rect2) -> void:
	var data: Dictionary = ctx.data
	var tous: Array = data.get("prospects", [])
	var regions: Array = data.get("regions", []).duplicate()
	if regions.is_empty():
		for p: Dictionary in tous:
			if not regions.has(str(p.region)): regions.append(str(p.region))
	var filtre := str(ctx.state.get("filtre_prospects", ""))
	var choisie := str(ctx.state.get("region", ""))
	if choisie != TOUTES and not regions.has(choisie):
		choisie = _region_du_club(str(data.get("homeUnion", "FR")), regions)
	var st := {"ctx": ctx, "data": data, "tous": tous, "regions": regions, "filtre": filtre, "choisie": choisie, "verrou": data.get("locked", false),
		"watch": V.cout(ctx, "watch", 500), "trial": V.cout(ctx, "trial", 1000), "recruit": V.cout(ctx, "recruit", 8000),
		"discover": V.cout(ctx, "discover", 3000), "partner": V.cout(ctx, "partner", 2000)}
	var replie: bool = _etroit() and bool(ctx.state.get("filieres_replie", false))
	var l_droite := L_REPLIE if replie else L_PANNEAU
	var l_carte := V.LARGEUR - l_droite - 18.0
	var gauche := D.rect(ctx.racine, Rect2(0, zone.position.y, l_carte, zone.size.y), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	gauche.name = "FilieresCartePanneau"
	var y_haut := 14.0 + C.reach(40.0) + 10.0
	var h_bas := maxf(48.0, _fh(17) + 18.0)
	var y_bas := zone.size.y - h_bas - 8.0
	_filtres(st, gauche, l_carte)
	D.line(gauche, Vector2(16, y_bas), Vector2(l_carte - 16, y_bas), Charte.FILET)
	_legende(gauche, y_bas + 4.0, h_bas, l_carte)
	_carte(st, gauche, Rect2(16, y_haut, l_carte - 32, y_bas - y_haut - 8.0))
	var rz := Rect2(l_carte + 18.0, zone.position.y, l_droite, zone.size.y)
	if replie: _languette(st, rz)
	else: _panneau(st, rz)

static func _region_du_club(union: String, regions: Array) -> String:
	var zone: String = {"FR": "France", "GB": "Îles Britanniques", "IE": "Îles Britanniques", "IT": "Europe", "GE": "Europe", "PT": "Europe", "ZA": "Afrique australe", "NZ": "Océanie", "AU": "Océanie", "FJ": "Océanie", "JP": "Japon"}.get(union, "")
	if regions.has(zone): return zone
	return str(regions[0]) if not regions.is_empty() else ""

static func _choisir_region(st: Dictionary, region: String, club: String = "") -> void:
	var ctx: Dictionary = st.ctx
	ctx.state.region = region
	ctx.state.filiere_club = club
	ctx.state.filieres_voler = true
	ctx.state.filieres_replie = false
	ctx.state.erase("filiere_jeune")
	if ctx.state.get("scroll") is Dictionary: (ctx.state.scroll as Dictionary).erase("filieres")
	(ctx.reconstruire as Callable).call()

# --- Filtres, prix et légende --------------------------------------------------------------------------------------------
static func _filtres(st: Dictionary, parent: Control, largeur: float) -> void:
	var ctx: Dictionary = st.ctx
	var defs: Array = []
	for f: Array in FILTRES:
		var id := str(f[0])
		defs.append([id, f[1], f[2], G.n((st.tous as Array).filter(func(p: Dictionary): return _garde(p, id)).size())])
	var rangee := V.pilules(parent, 16, 14, defs, st.filtre, func(v: Variant):
		ctx.state.filtre_prospects = str(v)
		ctx.state.erase("filiere_jeune")
		(ctx.reconstruire as Callable).call(), "FilieresFiltre", C.reach(40.0))
	var toutes: bool = st.choisie == TOUTES
	V.pilule(parent, 16 + rangee.x, 14, "Toutes régions", Charte.IVOIRE, toutes, func():
		_choisir_region(st, _region_du_club(str(st.data.get("homeUnion", "FR")), st.regions) if toutes else TOUTES), "FilieresToutes", "", true, C.reach(40.0))
	# Prix d'un partenariat avec un club formateur et d'une observation de région.
	var base := 14.0 + C.reach(40.0) / 2.0 + 7.0
	var x := largeur - 16.0
	for e: Array in [["globe", "RÉGION", V.euros(st.discover), "FilieresPrixRegion"], ["flag", "CLUB", V.euros(st.partner), "FilieresPrixClub"]]:
		var lp := R.largeur(e[2], 18, 800)
		x -= lp
		D.text(parent, x, base, e[2], 18, Charte.INTENSIF, 800, lp + 4).name = e[3]
		var ln := R.largeur(e[1], 17, 700)
		x -= ln + 10.0
		D.text(parent, x, base, e[1], 17, Charte.IVOIRE_2, 700, ln + 4)
		x -= 30.0
		V.icone(parent, Rect2(x, base - 17, 22, 22), e[0], Charte.IVOIRE_2)
		x -= 22.0

static func _legende(parent: Control, y: float, h: float, largeur: float) -> void:
	var base := y + h / 2.0 + 7.0
	var x := 20.0
	var rond := D.rect(parent, Rect2(x, y + h / 2.0 - 12, 24, 24), Charte.PANNEAU_3, Charte.RAYON_PILULE, V.MINUTES)
	(rond.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(2, C.px(3)))
	x += 34.0
	var l := R.largeur("OBSERVÉ", 17, 700)
	D.text(parent, x, base, "OBSERVÉ", 17, Charte.IVOIRE_2, 700, l + 4)
	x += l + 30.0
	var lb := _cote_blason(30, 20)
	_blason(parent, Rect2(x, y + h / 2.0 - lb * .54, lb, lb * 1.08), "feeder-0", "Club formateur")
	x += lb + 10.0
	l = R.largeur("CLUB FORMATEUR", 17, 700)
	D.text(parent, x, base, "CLUB FORMATEUR", 17, Charte.IVOIRE_2, 700, l + 4)
	var cote := _cote_lettre()
	var xd := largeur - 20.0 - FAMILLES.size() * (cote + 10.0) + 10.0
	for f: String in FAMILLES:
		Notation.pastille(parent, xd, y + h / 2.0, Notation.LETTRES.find(f), cote)
		xd += cote + 10.0

static func _cote_lettre() -> float: return maxf(28.0, 18.0 / C.density)

## Visage rond ; observé : anneau bleu posé PAR-DESSUS l'image (la bordure du cadre serait recouverte par le portrait).
static func _visage(parent: Control, zone: Rect2, p: Dictionary, autour: Color) -> void:
	V.portrait(parent, zone, p, autour, true)
	if int(p.scouted) < 1: return
	var anneau := D.rect(parent, zone, Color.TRANSPARENT, Charte.RAYON_PILULE, V.MINUTES)
	anneau.name = "FilieresAnneau"
	var s := anneau.get_theme_stylebox("panel") as StyleBoxFlat
	s.set_border_width_all(maxi(2, C.px(4)))
	s.draw_center = false

## Largeur d'un écusson (unités) : au moins `px` pixels affichés, pour rester lisible en 1280 × 720.
static func _cote_blason(unites: float, px: float) -> float: return maxf(unites, px / C.density)

static func _blason(parent: Control, zone: Rect2, club_id: String, nom: String) -> Control:
	var c: Array = CLUBS.get(club_id, [0, 0, "556070", "f2ecdc"])
	var sigle := ""
	for m: String in nom.split(" ", false):
		if sigle.length() < 3: sigle += m[0]
	var b: Control = G.crest({"id": club_id, "name": nom, "abbr": sigle.to_upper(), "color": "#" + str(c[2]), "color2": "#" + str(c[3])}, C.px(zone.size.x))
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(b)
	D.place(b, zone)
	return b

# --- Carte ----------------------------------------------------------------------------------------------------------------
static func _carte(st: Dictionary, parent: Control, zone: Rect2) -> void:
	var ctx: Dictionary = st.ctx
	var fond := D.rect(parent, zone, CartePoints.FOND, 14)
	fond.name = "FilieresCarteFond"
	var carte: CartePoints = CartePoints.creer(parent, zone, {
		"nom": "FilieresCarte", "pas": 13.0, "rayon": 3.6,
		"vue": func(c) -> Dictionary:
			return c.cadre([Vector2(-28, 64), Vector2(180, -46)], {"l": 30.0, "r": 30.0, "t": 20.0, "b": 20.0}),
	}) as CartePoints
	var taille := "%dx%d" % [int(zone.size.x), int(zone.size.y)]
	var memoire: Variant = ctx.state.get("filieres_cam")
	if memoire is Dictionary and str(memoire.get("taille", "")) == taille: carte.placer_camera(memoire.cam)
	# La région choisie d'abord (priorité de placement de sa carte), puis les autres.
	var ordre: Array = [st.choisie]
	for r: Variant in st.regions:
		if str(r) != st.choisie: ordre.append(str(r))
	for region: String in ordre:
		if region.is_empty() or region == TOUTES: continue
		var def := _region(region, (st.regions as Array).find(region))
		var on: bool = region == st.choisie
		var couleur: Color = def[1]
		var r := 15.0
		var ancre := D.rect(carte.calque, Rect2(0, 0, r * 2, r * 2), Color(couleur, .28), Charte.RAYON_PILULE)
		ancre.name = "FilieresAncre_" + region.validate_node_name()
		D.rect(ancre, Rect2(r - 8, r - 8, 16, 16), couleur, Charte.RAYON_PILULE)
		var etiquette := _etiquette(st, carte.calque, region, def, on)
		carte.repere(region, float(def[2]), float(def[3]), ancre, etiquette, {"couleur": couleur, "rayon": r, "bord": true, "pref": def[4], "au_bord": func(dedans: bool): etiquette.modulate.a = 1.0 if dedans else .8})
	var clubs := {}
	for f: Dictionary in st.data.get("feeders", []):
		var id := str(f.id)
		if not CLUBS.has(id): continue
		var ancre := Control.new()
		ancre.name = "FilieresBlason_" + id.validate_node_name()
		carte.calque.add_child(ancre)
		var lb := _cote_blason(32, 22)
		D.place(ancre, Rect2(0, 0, lb, lb * 1.12))
		_blason(ancre, Rect2(0, 0, lb, lb * 1.12), id, str(f.name))
		clubs["club:" + id] = str(f.region)
		carte.repere("club:" + id, float(CLUBS[id][0]), float(CLUBS[id][1]), ancre, null, {"rayon": lb / 2.0})
	carte.peinte.connect(func(): ctx.state.filieres_cam = {"taille": taille, "cam": carte.cam.duplicate()})
	carte.clic.connect(func(id: String):
		if clubs.has(id): _choisir_region(st, str(clubs[id]), id.trim_prefix("club:"))
		elif not id.is_empty(): _choisir_region(st, id))
	if ctx.state.get("filieres_voler", false) and st.choisie != TOUTES:
		ctx.state.erase("filieres_voler")
		var def := _region(st.choisie, (st.regions as Array).find(st.choisie))
		var p: Vector2 = carte.pos(float(def[2]), float(def[3]))
		if p.x < carte.largeur() * .08 or p.x > carte.largeur() * .92 or p.y < carte.hauteur() * .1 or p.y > carte.hauteur() * .9:
			carte.voler_vers(carte.camera_sur(float(def[2]), float(def[3])))

## Carte d'une région : nom, nombre de jeunes, visages (cerclés de bleu s'ils sont observés), lettres estimées.
static func _etiquette(st: Dictionary, parent: Control, region: String, def: Array, on: bool) -> Panel:
	var couleur: Color = def[1]
	var liste := _liste(st, region)
	var nom := region.to_upper()
	var nb := G.n(liste.size())
	var visage := 40.0
	var pas := 30.0
	var montres := mini(liste.size(), 6)
	var w_visages := visage + maxf(0, montres - 1) * pas
	var w_titre := R.largeur(nom, 22, 800) + 22.0 + R.largeur(nb, 30, 800)
	var comptes := {}
	var inconnus := 0
	for p: Dictionary in liste:
		var i := _lettre(p)
		if i < 0: inconnus += 1
		else:
			var f := str(Notation.LETTRES[i])[0]
			comptes[f] = int(comptes.get(f, 0)) + 1
	var compact := _etroit()
	var cote := _cote_lettre()
	var w_lettres := 0.0
	for f: String in FAMILLES:
		if comptes.has(f): w_lettres += (R.largeur(f + " " + str(comptes[f]), 19, 800) + 14.0) if compact else (cote + 6.0 + R.largeur(str(comptes[f]), 19, 800) + 12.0)
	if inconnus > 0: w_lettres += R.largeur(str(inconnus), 19, 800) + 34.0
	var w := maxf(maxf(w_titre, w_visages), w_lettres) + 28.0
	var h_titre := _fh(24)
	var h_lettres := maxf(_fh(19), 0.0 if compact else cote)
	var h := 10.0 + h_titre + 6.0 + visage + 8.0 + h_lettres + 10.0
	var carte := D.rect(parent, Rect2(0, 0, w, h), couleur if on else Color(Charte.NOIR_PANNEAU, .95), Charte.RAYON_CARTE, couleur)
	carte.name = "FilieresRegion_" + region.validate_node_name()
	(carte.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(1, C.px(2)))
	var encre := Charte.NOIR_PANNEAU if on else Charte.IVOIRE
	var base := 10.0 + h_titre * .8
	D.text(carte, 14, base, nom, 22, Charte.NOIR_PANNEAU if on else couleur, 800, R.largeur(nom, 22, 800) + 6)
	D.text(carte, w - 14, base + 2, nb, 30, encre, 800, R.largeur(nb, 30, 800) + 6, HORIZONTAL_ALIGNMENT_RIGHT)
	var y := 10.0 + h_titre + 6.0
	var reste := liste.size() > 6
	for i in montres:
		var x := 14.0 + i * pas
		if reste and i == montres - 1:
			var plus := D.rect(carte, Rect2(x, y, visage, visage), Charte.PANNEAU_3, Charte.RAYON_PILULE)
			D.text(plus, visage / 2.0, visage / 2.0 + 7, "+%d" % (liste.size() - 5), 17, Charte.IVOIRE, 800, visage, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			var p: Dictionary = liste[i]
			_visage(carte, Rect2(x, y, visage, visage), p, Charte.NOIR_PANNEAU)
	y += visage + 8.0
	var xl := 14.0
	var cy := y + h_lettres / 2.0
	for f: String in FAMILLES:
		if not comptes.has(f): continue
		var i: int = Notation.LETTRES.find(f)
		if compact:
			var t := f + " " + str(comptes[f])
			var lt := R.largeur(t, 19, 800)
			D.text(carte, xl, cy + 7, t, 19, encre if on else Notation.couleur(i).lightened(.15), 800, lt + 4)
			xl += lt + 14.0
		else:
			Notation.pastille(carte, xl, cy, i, cote)
			xl += cote + 6.0
			var n := str(comptes[f])
			D.text(carte, xl, cy + 7, n, 19, encre, 800, R.largeur(n, 19, 800) + 4)
			xl += R.largeur(n, 19, 800) + 12.0
	if inconnus > 0:
		var o := D.rect(carte, Rect2(xl, cy - 10, 20, 20), Color.TRANSPARENT, Charte.RAYON_PILULE, encre if on else Charte.IVOIRE_3)
		(o.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(1, C.px(2)))
		D.text(carte, xl + 26, cy + 7, str(inconnus), 19, encre if on else Charte.IVOIRE_2, 800, R.largeur(str(inconnus), 19, 800) + 4)
	return carte

static func _sens(state: Dictionary, tri: String) -> bool:
	var naturel := false
	for t: Array in TRIS:
		if t[0] == tri: naturel = t[2]
	return naturel != bool(state.get("filiere_inverse", false))

static func _cle(p: Dictionary, tri: String) -> Variant:
	match tri:
		"suivi": return int(p.scouted) * 100 + _lettre(p)
		"pot": return _lettre(p)
		"age": return int(p.age)
		"poste": return str(p.pos)
		"club": return str(p.clubName)
		"essai": return 1 if p.trial else 0
	return str(p.name)

## Jeunes d'une région (ou de toutes) sous le filtre choisi, dans l'ordre du tri choisi.
static func _liste(st: Dictionary, region: String) -> Array:
	var l: Array = (st.tous as Array).filter(func(p: Dictionary): return (region == TOUTES or str(p.region) == region) and _garde(p, st.filtre))
	var state: Dictionary = (st.ctx as Dictionary).state
	var tri := str(state.get("filiere_tri", "suivi"))
	var desc := _sens(state, tri)
	l.sort_custom(func(a: Dictionary, b: Dictionary):
		var va: Variant = _cle(a, tri)
		var vb: Variant = _cle(b, tri)
		if va != vb: return (va > vb) if desc else (va < vb)
		if str(a.name) != str(b.name): return str(a.name) < str(b.name)
		return str(a.id) < str(b.id))
	return l

## Choix du critère de tri en petite fenêtre : un clic choisit.
static func _fenetre_tri(ctx: Dictionary) -> void:
	var fond := Fenetre.ouvrir(ctx.page, "FilieresTriFenetre", "TRIER PAR", "rating", 900.0, 230.0)
	var defs: Array = []
	for t: Array in TRIS: defs.append([t[0], t[1], Charte.IVOIRE])
	V.pilules(fond, 30, 90, defs, str(ctx.state.get("filiere_tri", "suivi")), func(v: Variant):
		Fenetre.fermer(ctx.page, "FilieresTriFenetre")
		ctx.state.filiere_tri = str(v)
		ctx.state.filiere_inverse = false
		ctx.state.erase("filiere_jeune")
		(ctx.reconstruire as Callable).call(), "FilieresTriPar", C.reach(44.0), 19, 840.0)

# --- Panneau de la région ----------------------------------------------------------------------------------------------
static func _languette(st: Dictionary, zone: Rect2) -> void:
	var ctx: Dictionary = st.ctx
	var couleur: Color = Charte.IVOIRE if st.choisie == TOUTES else _region(st.choisie, (st.regions as Array).find(st.choisie))[1]
	var b := V.zone_cliquable(ctx.racine, zone, func():
		ctx.state.filieres_replie = false
		(ctx.reconstruire as Callable).call(), "FilieresDeplier", "Ouvrir la liste des jeunes", Charte.RAYON_PANNEAU)
	b.add_theme_stylebox_override("normal", V.plat(couleur, Color.TRANSPARENT, 0, Charte.RAYON_PANNEAU))
	D.text(b, zone.size.x / 2.0, 48, "‹", 40, Charte.NOIR_PANNEAU, 800, zone.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	D.text(b, zone.size.x / 2.0, 100, G.n(_liste(st, st.choisie).size()), 34, Charte.NOIR_PANNEAU, 800, zone.size.x, HORIZONTAL_ALIGNMENT_CENTER)

static func _panneau(st: Dictionary, zone: Rect2) -> void:
	var ctx: Dictionary = st.ctx
	var data: Dictionary = st.data
	var region: String = st.choisie
	var toutes := region == TOUTES
	var def: Array = [[], Charte.IVOIRE, 0.0, 0.0, []] if toutes else _region(region, (st.regions as Array).find(region))
	var couleur: Color = def[1]
	var w := zone.size.x
	var p := D.rect(ctx.racine, zone, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	p.name = "FilieresPanneau"
	var liste := _liste(st, region)
	# Bandeau de la région.
	var h_tete := maxf(72.0, C.reach(40.0) + 20.0)
	var tete := D.rect(p, Rect2(0, 0, w, h_tete), couleur, Charte.RAYON_PANNEAU)
	tete.name = "FilieresTete"
	D.rect(tete, Rect2(0, h_tete - 20, w, 20), couleur)
	var x := 20.0
	for f: String in def[0]:
		Centres._drapeau(tete, Rect2(x, h_tete / 2.0 - 12, 36, 24), f)
		x += 44.0
	var nom := "TOUTES RÉGIONS" if toutes else region.to_upper()
	var titre := D.text(tete, x + 4, h_tete / 2.0 + 12, nom, 34, Charte.NOIR_PANNEAU, 800, R.largeur(nom, 34, 800) + 8)
	titre.add_theme_font_override("font", Charte.TITRE_FICHE)
	titre.size.x = Charte.TITRE_FICHE.get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, titre.get_theme_font_size("font_size")).x + C.px(8)
	var droite := w - 20.0
	if _etroit():
		var plier := V.zone_cliquable(tete, Rect2(w - 14 - C.reach(48.0), (h_tete - C.reach(40.0)) / 2.0, C.reach(48.0), C.reach(40.0)), func():
			ctx.state.filieres_replie = true
			(ctx.reconstruire as Callable).call(), "FilieresReplier", "Replier la liste", 10)
		D.text(plier, C.reach(48.0) / 2.0, C.reach(40.0) / 2.0 + 12, "›", 36, Charte.NOIR_PANNEAU, 800, C.reach(48.0), HORIZONTAL_ALIGNMENT_CENTER)
		droite = w - 24.0 - C.reach(48.0)
	V.chiffre(tete, droite, h_tete / 2.0 + 17, G.n(liste.size()), 46, Charte.NOIR_PANNEAU, 90, HORIZONTAL_ALIGNMENT_RIGHT)
	# Observer la région (3 fois par saison) et tri (critère, puis flèche du sens).
	var y := h_tete + 8.0
	var base := y + C.reach(40.0) / 2.0 + 7.0
	if not toutes:
		var faites := int(data.get("regionScouts", 0))
		var possible: bool = not st.verrou and faites < SESSIONS_REGION and not (data.get("regionDone", []) as Array).has(region)
		var libelle := "Observer" if _etroit() else "Observer la région"
		var rang := (st.regions as Array).find(region)
		var l := V.pilule(p, 16, y, libelle, couleur, false, func(): V.envoyer(ctx, "academy_discover", {"region": region}, st.discover, "Observer la région · " + region), "FilieresDetecter%d" % rang, "", possible, C.reach(40.0))
		# Région déjà observée ou trois observations faites : le mot à la place de la pilule (verrou : dit en tête d'écran).
		if not possible and not st.verrou: Ferme.si(p.find_child("FilieresDetecter%d" % rang, false, false) as BaseButton, true, "deja_fait" if (data.get("regionDone", []) as Array).has(region) else "quota")
		var prix := V.euros(st.discover)
		D.text(p, 16 + l + 10, base, prix, 19, Charte.INTENSIF if possible else Charte.IVOIRE_3, 800, R.largeur(prix, 19, 800) + 6)
		V.crans(p, 16 + l + 10 + R.largeur(prix, 19, 800) + 12.0, base - 11, faites, SESSIONS_REGION, couleur, 16, 8)
	var tri := str(ctx.state.get("filiere_tri", "suivi"))
	var libelle_tri := ""
	for t: Array in TRIS:
		if t[0] == tri: libelle_tri = t[1]
	var l_sens := C.reach(44.0)
	var sens := V.zone_cliquable(p, Rect2(w - 12 - l_sens, y, l_sens, C.reach(40.0)), func():
		ctx.state.filiere_inverse = not bool(ctx.state.get("filiere_inverse", false))
		ctx.state.erase("filiere_jeune")
		(ctx.reconstruire as Callable).call(), "FilieresTriSens", "Inverser le tri", Charte.RAYON_PILULE)
	sens.add_theme_stylebox_override("normal", V.plat(Color.TRANSPARENT, Charte.FILET, 1, Charte.RAYON_PILULE))
	D.text(sens, l_sens / 2.0, C.reach(40.0) / 2.0 + 8, "↓" if _sens(ctx.state, tri) else "↑", 22, Charte.IVOIRE, 800, l_sens, HORIZONTAL_ALIGNMENT_CENTER)
	var lt := ("" if _etroit() else "Tri : ") + libelle_tri
	V.pilule(p, w - 18 - l_sens - V.largeur(lt, 19) - 36.0, y, lt, Charte.IVOIRE, false, func(): _fenetre_tri(ctx), "FilieresTri", "", true, C.reach(40.0))
	y += C.reach(40.0) + 10.0
	D.line(p, Vector2(0, y), Vector2(w, y), Charte.FILET)
	# Bas : compteurs ; au-dessus : clubs formateurs de la région ; le reste : les jeunes.
	var h_compte := maxf(40.0, _fh(26))
	var h_bas := 2 * h_compte + 20.0
	var y_bas := zone.size.y - h_bas
	D.line(p, Vector2(0, y_bas), Vector2(w, y_bas), Charte.FILET)
	_compteurs(st, p, y_bas + 10.0, h_compte, w)
	var clubs: Array = data.get("feeders", []).filter(func(f: Dictionary): return str(f.region) == region)
	var h_club := C.reach(38.0)
	var h_titre := _fh(18) + 10.0
	var y_clubs := y_bas - h_titre - clubs.size() * h_club - 8.0
	if toutes: y_clubs = y_bas
	else:
		D.line(p, Vector2(0, y_clubs), Vector2(w, y_clubs), Charte.FILET)
		_clubs(st, p, y_clubs, h_titre, h_club, w, clubs)
	_jeunes(st, p, Rect2(0, y + 2, w, y_clubs - y - 4), liste)

static func _jeunes(st: Dictionary, parent: Control, zone: Rect2, liste: Array) -> void:
	var ctx: Dictionary = st.ctx
	var defile := ScrollContainer.new()
	defile.name = "FilieresListe"
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defile.follow_focus = true
	parent.add_child(defile)
	D.place(defile, zone)
	var lignes := VBoxContainer.new()
	lignes.name = "FilieresLignes"
	lignes.add_theme_constant_override("separation", 0)
	lignes.custom_minimum_size.x = C.px(zone.size.x - 14)
	defile.add_child(lignes)
	var choisi := str(ctx.state.get("filiere_jeune", ""))
	if not liste.any(func(p: Dictionary): return str(p.id) == choisi):
		choisi = str(liste[0].id) if not liste.is_empty() else ""
	for p: Dictionary in liste: _ligne(st, lignes, zone.size.x - 14, p, str(p.id) == choisi)
	if liste.is_empty():
		var vide := Control.new()
		vide.custom_minimum_size = Vector2(C.px(zone.size.x - 14), C.px(80))
		lignes.add_child(vide)
		V.chiffre(vide, 20, 56, "0", 40, Charte.IVOIRE_3, 200)
	var memoire: Dictionary = ctx.state.scroll
	defile.get_v_scroll_bar().value_changed.connect(func(v: float): memoire.filieres = int(v))
	V.restaurer_defilement(defile, int(memoire.get("filieres", 0)))

## Un jeune : visage, nom, drapeau, poste, âge, blason de son club, observations, essai, lettre estimée. Le jeune
## choisi montre ses actions (l'étape suivante en aplat).
static func _ligne(st: Dictionary, parent: VBoxContainer, w: float, p: Dictionary, choisi: bool) -> void:
	var ctx: Dictionary = st.ctx
	var id := str(p.id)
	# Trois lignes (nom ; poste et âge ; club formateur) ; en 1280 deux lignes, le club au survol de son écusson.
	var h := maxf(68.0, _fh(20) + _fh(17) + (0.0 if _etroit() else _fh(16)) + 12.0)
	var ligne := Control.new()
	ligne.name = "FilieresRang_" + id.validate_node_name()
	ligne.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(ligne)
	var fond := D.rect(ligne, Rect2(0, 0, w, h), Color(Charte.INTENSIF, .13) if choisi else Color.TRANSPARENT)
	var b := V.zone_cliquable(ligne, Rect2(0, 0, w, h), func():
		ctx.state.filiere_jeune = id
		(ctx.reconstruire as Callable).call(), "FilieresJeune_" + id.validate_node_name(), str(p.name), 6)
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.set_meta("element", p)
	_visage(b, Rect2(14, (h - 50) / 2.0, 50, 50), p, Charte.FILET)
	var cote := maxf(40.0, _cote_lettre())
	var x_lettre := w - 12.0 - cote
	var i := _lettre(p)
	if i >= 0:
		Notation.pastille(b, x_lettre, h / 2.0, i, cote, "FilieresLettre")
	else:
		var o := D.rect(b, Rect2(x_lettre, h / 2.0 - cote / 2.0, cote, cote), Color.TRANSPARENT, Charte.RAYON_PILULE, Charte.FILET)
		o.name = "FilieresSansLettre"
		(o.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(1, C.px(2)))
	var x_crans := x_lettre - 14.0 - 3 * 23.0
	V.crans(b, x_crans, h / 2.0 - 4, int(p.scouted), 3, V.MINUTES, 18, 8)
	V.icone(b, Rect2(x_crans - 30, h / 2.0 - 12, 24, 24), "search", V.MINUTES if int(p.scouted) > 0 else Charte.IVOIRE_3)
	var x_droite := x_crans - 36.0
	if p.trial:
		x_droite -= 28.0
		V.icone(b, Rect2(x_droite, h / 2.0 - 12, 24, 24), "check", V.PROGRES).name = "FilieresEssaiFait"
		x_droite -= 6.0
	var club := str(p.get("clubName", ""))
	var trois := not _etroit()
	var base := (h - _fh(20) - _fh(17) - (_fh(16) if trois else 0.0)) / 2.0 + _fh(20) * .78
	V.texte(b, 78, base, str(p.name), 20, Charte.IVOIRE, x_droite - 82)
	var base2 := base + _fh(17)
	Centres._drapeau(b, Rect2(78, base2 - 15, 24, 16), str(p.union).to_lower())
	var detail := "%s · %s ans" % [p.pos, G.n(p.age)]
	var ld := minf(V.largeur(detail, 17), x_droite - 150)
	V.texte(b, 110, base2, detail, 17, Charte.IVOIRE_2, ld + 4)
	var lb := _cote_blason(24, 19)
	var coin := Vector2(78, base2 + _fh(16) - lb * .86) if trois else Vector2(110 + ld + 12, base2 - lb * .8)
	_blason(b, Rect2(coin.x, coin.y, lb, lb * 1.1), str(p.get("clubId", "")), club)
	if trois: V.texte(b, coin.x + lb + 8, base2 + _fh(16), club, 16, Charte.IVOIRE_2, x_droite - coin.x - lb - 12).name = "FilieresClubJeune"
	var survol := Control.new()
	survol.name = "FilieresClubSurvol"
	survol.mouse_filter = Control.MOUSE_FILTER_PASS
	survol.tooltip_text = club
	b.add_child(survol)
	D.place(survol, Rect2(coin.x - 4, coin.y - 4, lb + 8, lb * 1.1 + 8))
	var total := h
	if choisi:
		var data: Dictionary = st.data
		var a: bool = not st.verrou
		var watch: int = st.watch
		var trial: int = st.trial
		var recruit: int = st.recruit
		var defs: Array = [["watch", "Observer", V.MINUTES, V.euros(watch), a and int(p.scouted) < 3], ["trial", "Essai", V.PROGRES, V.euros(trial), a and not p.trial and int(p.scouted) > 0]]
		if str(p.union) != str(data.get("homeUnion", "FR")): defs.append(["clearance", "Autorisation", V.COHESION, "", a and int(p.age) >= 18 and p.trial and not p.get("clearanceRecorded", false)])
		defs.append(["recruit", "Projet", V.DEPENSE, V.euros(recruit), a and int(p.scouted) >= 2 and p.trial and int(p.age) >= 16])
		var suite: Array = load("res://ui/immersive08/centre_onglets.gd")._suite_prospect(p, watch, trial, recruit)
		var courant := ""
		for d: Array in defs:
			if d[0] == suite[0] and d[4]: courant = str(d[0])
		var taille := V.pilules(ligne, 14, h + 2, defs, courant, func(v: Variant): load("res://ui/immersive08/centre_onglets.gd")._action_prospect(ctx, id, str(v), watch, trial, recruit), "FilieresAction", C.reach(38.0), 17, w - 20)
		load("res://ui/immersive08/centre_onglets.gd")._fermer_prospect(ctx, ligne, p)
		total = h + taille.y + 14.0
		D.place(fond, Rect2(0, 0, w, total))
		D.rect(ligne, Rect2(0, 0, 5, total), Charte.INTENSIF)
	D.line(ligne, Vector2(0, total - 1), Vector2(w, total - 1), Charte.FILET)
	ligne.custom_minimum_size = Vector2(C.px(w), C.px(total))

## Clubs formateurs de la région : clic = partenariat (prix affiché).
static func _clubs(st: Dictionary, parent: Control, y: float, h_titre: float, h_club: float, w: float, clubs: Array) -> void:
	var ctx: Dictionary = st.ctx
	var partenaires: Array = st.data.get("partners", [])
	D.text(parent, 18, y + h_titre - 8, "CLUBS FORMATEURS · %d" % clubs.size(), 18, Charte.IVOIRE_3, 700, w - 36)
	# Huit partenaires : plus de partenariat possible, dit une fois à côté du titre (verrou : dit en tête d'écran).
	var complet: bool = not st.verrou and partenaires.size() >= PARTENAIRES_MAX and clubs.any(func(c: Dictionary): return not partenaires.has(str(c.id)))
	if complet: Ferme.etiquette(parent, Rect2(18 + R.largeur("CLUBS FORMATEURS · %d" % clubs.size(), 18, 700) + 16, y, 0, h_titre), "complet", "FilieresPartenairesComplets")
	for i in clubs.size():
		var f: Dictionary = clubs[i]
		var id := str(f.id)
		var nom := str(f.name)
		var ok := partenaires.has(id)
		var ferme: bool = ok or st.verrou or partenaires.size() >= PARTENAIRES_MAX
		var prix: int = st.partner
		var b := V.zone_cliquable(parent, Rect2(8, y + h_titre + i * h_club, w - 16, h_club), func():
			load("res://ui/immersive08/centre_onglets.gd")._partenariat(ctx, id, nom, ferme, prix), "FilieresFormateur_" + id.validate_node_name(), nom, 6)
		b.custom_minimum_size = Vector2.ZERO   # hauteur déjà portée à la cible minimale
		b.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
		Ferme.si(b, ferme and not ok, "complet" if complet else Ferme.periode(ctx.app), "", Ferme.ECRAN)
		if str(ctx.state.get("filiere_club", "")) == id: b.add_theme_stylebox_override("normal", V.plat(Charte.PANNEAU_2, Color.TRANSPARENT, 0, 6))
		var lb := minf(_cote_blason(32, 21), h_club - 6.0)
		_blason(b, Rect2(8, (h_club - lb * 1.1) / 2.0, lb, lb * 1.1), id, nom)
		var droite := "Partenaire" if ok else V.euros(prix)
		var ld := R.largeur(droite, 18, 800)
		V.texte(b, w - 28, h_club / 2.0 + 7, droite, 18, V.PROGRES if ok else (V.DEPENSE if not ferme else Charte.IVOIRE_3), ld + 6, HORIZONTAL_ALIGNMENT_RIGHT, 800, false)
		if ok: V.icone(b, Rect2(w - 28 - ld - 30, (h_club - 22) / 2.0, 22, 22), "check", V.PROGRES)
		V.texte(b, 18 + lb, h_club / 2.0 + 7, nom, 18, Charte.IVOIRE, w - 18 - lb - ld - 80)

static func _compteurs(st: Dictionary, parent: Control, y: float, h: float, w: float) -> void:
	var tous: Array = st.tous
	var vus := tous.filter(func(p: Dictionary): return _garde(p, "suivis")).size()
	var essais := tous.filter(func(p: Dictionary): return bool(p.trial)).size()
	var cases := [
		["search", "OBSERVÉS", "%d / %d" % [vus, tous.size()], V.MINUTES, "FilieresObserves"],
		["check", "ESSAIS", G.n(essais), V.PROGRES, "FilieresEssais"],
		["flag", "PARTENAIRES", "%d / %d" % [(st.data.get("partners", []) as Array).size(), PARTENAIRES_MAX], V.COHESION, "FilieresPartenaires"],
		["money", "TRÉSORERIE", V.euros(st.data.get("cash", 0)), V.DEPENSE, "FilieresTresorerie"],
	]
	var wc := (w - 36.0) / 2.0
	for i in cases.size():
		var c: Array = cases[i]
		var x := 18.0 + (i % 2) * (wc + 12.0)
		var cy := y + floori(i / 2.0) * h
		V.icone(parent, Rect2(x, cy + h / 2.0 - 11, 22, 22), c[0], c[3])
		var lv := R.largeur(c[2], 26, 800)
		var v := V.chiffre(parent, x + wc - 12, cy + h / 2.0 + 9, c[2], 26, c[3], lv + 8, HORIZONTAL_ALIGNMENT_RIGHT)
		v.name = c[4]
		D.text(parent, x + 32, cy + h / 2.0 + 6, c[1], 16, Charte.IVOIRE_2, 700, wc - 52 - lv)
