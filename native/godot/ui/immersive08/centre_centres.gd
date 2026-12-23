extends RefCounted
## Centre de formation › onglet « Centres » (choix 47 de Léo, maquette validée le 07/12/2026 :
## captures/melanges-20261207/centre-centres.html). À gauche la carte du monde en points, déplaçable (carte_points.gd),
## une pastille par pays du rugby ; sous la carte les candidats des centres observés et la bande des chiffres. À droite
## le registre : un bandeau par pays, la liste du pays choisi ouverte (un nombre entier de lignes, le reste défile).
## Un clic choisit et valide : pays (carte ou bandeau) = sa liste s'ouvre et la carte l'amène en vue ; centre à observer
## = observation (prix affiché) ; centre observé = ses candidats en petite fenêtre ; candidat = recrutement.
## La maquette avait aussi « Conseillés », une réputation A-D et l'année du dernier pro par centre : le jeu ne les a
## pas, ils sont retirés (la barre de chaque pays montre sa répartition par division).
const V = preload("res://ui/immersive08/centre_visuel.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/carnet_skin.gd")
const Charte = preload("res://ui/charte.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const CartePoints = preload("res://ui/carte_points.gd")
const Identite = preload("res://ui/player_identity.gd")
const Ferme = preload("res://ui/ferme.gd")

const L_CARTE := 1300.0
const X_REG := 1318.0
const LIGNE_DESSIN := 42.0
const BANDEAU_DESSIN := 48.0

## Hauteurs des lignes et bandeaux cliquables : au moins 24 px affichés en 1280 × 720 (C.reach).
static func _ligne_h() -> float: return C.reach(LIGNE_DESSIN)
static func _bandeau_h() -> float: return C.reach(BANDEAU_DESSIN)

## Pays ou groupes du registre : [id, nom, drapeaux, pays teintés sur la carte, couleur, lon, lat].
const GROUPES := [
	["fr", "France", ["fr"], ["fr"], R.VERT, 2.3, 46.4],
	["en", "Angleterre", ["gb-eng"], ["en"], R.TURQUOISE, -1.2, 52.4],
	["ce", "Irlande · Écosse · Galles", ["ie", "gb-sct", "gb-wls"], ["ie", "sc", "wa"], R.TURQUOISE, -8.0, 53.4],
	["eu", "Italie · Géorgie", ["it", "ge"], ["it", "ge"], R.BLEU, 12.4, 42.8],
	["za", "Afrique du Sud", ["za"], ["za"], R.VIOLET, 25.0, -29.0],
	["jp", "Japon", ["jp"], ["jp"], R.ROUGE, 138.0, 36.0],
	["au", "Australie", ["au"], ["au"], R.ORANGE, 149.0, -30.0],
	["nz", "Nouvelle-Zélande", ["nz"], ["nz"], R.ORANGE, 173.0, -41.0],
	["fj", "Fidji", ["fj"], [], R.ORANGE, 178.0, -17.8],
]
## Divisions (championnat du club du centre) : [libellé, couleur].
const DIVISIONS := [["Élite", Charte.DORE], ["Accession", Color("7cc0f5")], ["Fédérale", Charte.GRIS_VERT]]
const NIVEAU := {"elite": 0, "prem": 0, "urc": 0, "srp": 0, "jlo-d1": 0, "accession": 1, "champ": 1, "jlo-d2": 1, "guest": 1, "nationale": 2}

static func groupe_de(c: Dictionary) -> String:
	var pays := str(c.get("country", ""))
	match pays:
		"FR": return "fr"
		"GB": return "en" if str(c.get("league", "")) in ["prem", "champ"] else "ce"
		"IE": return "ce"
		"IT", "GE", "PT": return "eu"
		"ZA": return "za"
		"JP": return "jp"
		"AU": return "au"
		"NZ": return "nz"
		"FJ": return "fj"
	return ""

static func niveau(c: Dictionary) -> int:
	return int(NIVEAU.get(str(c.get("league", "")), 1))

## Taille de police qui fait tenir `texte` dans `largeur` (unités du gabarit), sans descendre sous `mini`.
static func _taille(texte: String, taille: int, largeur: float, corps: bool = true, poids: int = 600, mini: int = 14) -> int:
	var t := taille
	while t > mini and V.largeur(texte, t, corps, poids) + 4.0 > largeur: t -= 1
	return t

## Meilleur candidat d'un centre observé (tri par potentiel tel que le club le connaît), sinon {}.
static func _meilleur(c: Dictionary) -> Dictionary:
	var m := {}
	for p: Dictionary in c.get("candidates", []):
		if m.is_empty() or V.valeur(p, "potential") > V.valeur(m, "potential"): m = p
	return m

static func _def(id: String) -> Array:
	for g: Array in GROUPES:
		if g[0] == id: return g
	return ["", "Autres", [], [], Charte.IVOIRE_2, 0.0, 0.0]

static func construire(ctx: Dictionary, zone: Rect2) -> void:
	var data: Dictionary = ctx.data
	var world: bool = data.get("world", false)
	var tous: Array = data.get("centers", [])
	var centres: Array = tous.filter(func(c: Dictionary): return not c.get("own", false) and (not world or c.scouted or c.count > 15))
	var filtre := str(ctx.state.get("filtre_centres", ""))
	var div := int(ctx.state.get("centres_div", 0))
	var passe := func(c: Dictionary) -> bool:
		if filtre == "vus" and not c.scouted: return false
		if filtre == "avoir" and c.scouted: return false
		return div == 0 or niveau(c) == div - 1
	# Pays ouvert : celui choisi, sinon celui du club, sinon le premier.
	var par_groupe := {}
	for c: Dictionary in centres:
		var g := groupe_de(c)
		if not par_groupe.has(g): par_groupe[g] = []
		(par_groupe[g] as Array).append(c)
	var ordre: Array = []
	for g: Array in GROUPES:
		if par_groupe.has(g[0]): ordre.append(g[0])
	if par_groupe.has(""): ordre.append("")
	ordre.sort_custom(func(a: String, b: String): return (par_groupe[a] as Array).size() > (par_groupe[b] as Array).size())
	var ouvert := str(ctx.state.get("centres_groupe", "~"))
	if not par_groupe.has(ouvert):
		ouvert = ""
		for c: Dictionary in tous:
			if c.get("own", false): ouvert = groupe_de(c)
		if not par_groupe.has(ouvert) and not ordre.is_empty(): ouvert = ordre[0]
	var tri: Array = ctx.state.get("centres_tri", ["", false])
	var st := {"ctx": ctx, "tri": tri, "centres": centres, "par_groupe": par_groupe, "ordre": ordre, "ouvert": ouvert, "passe": passe, "verrou": data.get("locked", false), "observe": V.cout(ctx, "centerScout", 1200)}
	var y0 := zone.position.y
	var gauche := D.rect(ctx.racine, Rect2(0, y0, L_CARTE, zone.size.y), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	gauche.name = "CentresCartePanneau"
	var droite := D.rect(ctx.racine, Rect2(X_REG, y0, V.LARGEUR - X_REG, zone.size.y), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	droite.name = "CentresRegistre"
	_filtres(st, gauche)
	var candidats := _candidats(centres)
	var bas := zone.size.y - 16.0
	var h_strip := 56.0
	var y_strip := bas - h_strip
	D.line(gauche, Vector2(16, y_strip - 10), Vector2(L_CARTE - 16, y_strip - 10), Charte.FILET)
	_bande(st, gauche, y_strip, h_strip, candidats)
	var y_fin_carte := y_strip - 22.0
	if not candidats.is_empty():
		var h_cand := 40.0 + PAS_CARTE + H_CARTE + 4.0
		y_fin_carte -= h_cand + 10.0
		_grille_candidats(st, gauche, Rect2(16, y_fin_carte + 10.0, L_CARTE - 32, h_cand), candidats)
	_carte(st, gauche, Rect2(16, 68, L_CARTE - 32, y_fin_carte - 68))
	_registre(st, droite)

# --- Filtres ------------------------------------------------------------------------------------------------------------
static func _filtres(st: Dictionary, parent: Control) -> void:
	var ctx: Dictionary = st.ctx
	var centres: Array = st.centres
	var vus := centres.filter(func(c: Dictionary): return c.scouted).size()
	var filtre := str(ctx.state.get("filtre_centres", ""))
	var l := V.pilules(parent, 16, 14, [["", "Tous", Charte.IVOIRE, G.n(centres.size())], ["vus", "Observés", R.BLEU, G.n(vus)], ["avoir", "À observer", R.VERT, G.n(centres.size() - vus)]], filtre, func(v: Variant):
		ctx.state.filtre_centres = str(v)
		(ctx.reconstruire as Callable).call(), "CentresFiltre")
	var div := int(ctx.state.get("centres_div", 0))
	var libelle := "Division" if div == 0 else str(DIVISIONS[div - 1][0])
	V.pilule(parent, 16 + l.x + 8, 14, libelle, Charte.IVOIRE if div == 0 else DIVISIONS[div - 1][1], div != 0, func():
		ctx.state.centres_div = (div + 1) % 4
		(ctx.reconstruire as Callable).call(), "CentresFiltre_division")
	# Légende des divisions, à droite.
	var x := L_CARTE - 16.0
	for i in range(DIVISIONS.size() - 1, -1, -1):
		var t := str(DIVISIONS[i][0])
		var w := R.largeur(t, 17, 700)
		x -= w
		D.text(parent, x, 41, t, 17, Charte.IVOIRE_2, 700, w + 4)
		x -= 24.0
		D.rect(parent, Rect2(x, 29, 18, 10), DIVISIONS[i][1], Charte.RAYON_PILULE)
		x -= 16.0

# --- Carte --------------------------------------------------------------------------------------------------------------
static func _carte(st: Dictionary, parent: Control, zone: Rect2) -> void:
	var ctx: Dictionary = st.ctx
	var fond := D.rect(parent, zone, CartePoints.FOND, 14)
	fond.name = "CentresCarteFond"
	var positions: Array = []
	for id: String in st.ordre:
		var g := _def(id)
		if not str(g[0]).is_empty(): positions.append(Vector2(float(g[5]), float(g[6])))
	var marges := {"l": 220.0, "r": 80.0, "t": 80.0, "b": 70.0}
	var carte: CartePoints = CartePoints.creer(parent, zone, {
		"nom": "CentresCarte", "pas": 12.7, "rayon": 3.6, "mini": Vector2(234, 110),
		"teintes_fn": func() -> Dictionary:
			var t := {}
			for id: String in st.ordre:
				var g := _def(id)
				for code: String in g[3]: t[code] = Color(g[4], 1.0 if id == st.ouvert else .5)
			return t,
		"vue": func(c) -> Dictionary:
			var v: Dictionary = c.cadre(positions, marges)
			var k := maxf(v.k, c.hauteur() / (CartePoints.my(80) - CartePoints.my(-57)) * 1.09)
			return {"k": k, "x": v.x + (marges.l - marges.r) / 2.0 / v.k - (marges.l - marges.r) / 2.0 / k, "y": v.y},
	}) as CartePoints
	var memoire: Variant = ctx.state.get("centres_cam")
	if memoire is Dictionary: carte.placer_camera(memoire)
	carte.peinte.connect(func(): ctx.state.centres_cam = carte.cam.duplicate())
	carte.clic.connect(func(id: String):
		if not id.is_empty(): _choisir(st, id))
	# Pays choisi d'abord (priorité de placement de son étiquette), puis les autres.
	var ids: Array = [st.ouvert]
	for id: String in st.ordre:
		if id != st.ouvert: ids.append(id)
	for id: String in ids:
		if id.is_empty(): continue
		var g := _def(id)
		var liste := _liste(st, id)
		var on: bool = id == st.ouvert
		var couleur: Color = g[4]
		var r := clampf(8.0 + (st.par_groupe[id] as Array).size() * .36, 11.0, 26.0)
		var ancre := D.rect(carte.calque, Rect2(0, 0, r * 2, r * 2), couleur if on else Color(Charte.NOIR_PANNEAU, .55), Charte.RAYON_PILULE, couleur)
		ancre.name = "CentresAncre_" + id
		(ancre.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(2, C.px(3)))
		if on:
			(ancre.get_theme_stylebox("panel") as StyleBoxFlat).shadow_color = Color(couleur, .45)
			(ancre.get_theme_stylebox("panel") as StyleBoxFlat).shadow_size = C.px(12)
		D.rect(ancre, Rect2(r - 4, r - 4, 8, 8), Charte.NOIR_PANNEAU if on else couleur, Charte.RAYON_PILULE)
		var etiquette := _etiquette(carte.calque, g, liste, on)
		carte.repere(id, float(g[5]), float(g[6]), ancre, etiquette, {"couleur": couleur, "rayon": r, "bord": true, "au_bord": func(dedans: bool): etiquette.modulate.a = 1.0 if dedans else .8})
	# Le pays choisi hors de vue (ou trop près du bord) : la carte l'y amène.
	if not st.ouvert.is_empty():
		var g := _def(st.ouvert)
		if not str(g[0]).is_empty() and ctx.state.get("centres_voler", false):
			ctx.state.erase("centres_voler")
			var p: Vector2 = carte.pos(float(g[5]), float(g[6]))
			if p.x < carte.largeur() * .12 or p.x > carte.largeur() * .88 or p.y < carte.hauteur() * .14 or p.y > carte.hauteur() * .86:
				carte.voler_vers(carte.camera_sur(float(g[5]), float(g[6])))

## Étiquette d'un pays : drapeaux, nom (sauf groupe de plusieurs pays non choisi), nombre de centres, barre des divisions.
static func _etiquette(parent: Control, g: Array, liste: Array, on: bool) -> Panel:
	var couleur: Color = g[4]
	var nom := str(g[1]).to_upper()
	var montrer_nom: bool = on or (g[2] as Array).size() == 1
	var nb := G.n(liste.size())
	var w := 14.0 + (g[2] as Array).size() * 34.0 + (R.largeur(nom, 21, 800) + 10.0 if montrer_nom else 0.0) + R.largeur(nb, 26, 800) + 12.0 + 74.0 + 14.0
	var p := D.rect(parent, Rect2(0, 0, w, 42), couleur if on else Color(Charte.NOIR_PANNEAU, .95), Charte.RAYON_PILULE, couleur)
	p.name = "CentresEtiquette_" + str(g[0])
	(p.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(1, C.px(2)))
	var x := 12.0
	for f: String in g[2]:
		_drapeau(p, Rect2(x, 11, 30, 20), f)
		x += 34.0
	var encre := Charte.NOIR_PANNEAU if on else couleur
	if montrer_nom:
		D.text(p, x + 2, 29, nom, 21, encre, 800, R.largeur(nom, 21, 800) + 6)
		x += R.largeur(nom, 21, 800) + 10.0
	D.text(p, x + 2, 31, nb, 26, Charte.NOIR_PANNEAU if on else Charte.IVOIRE, 800, R.largeur(nb, 26, 800) + 6)
	x += R.largeur(nb, 26, 800) + 12.0
	_barre_divisions(p, Rect2(x, 17, 70, 8), liste)
	return p

static func _drapeau(parent: Control, zone: Rect2, code: String) -> void:
	var tex := Identite.flag_texture(code)
	if tex == null: return
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	D.place(t, zone)

## Barre de répartition par division (Élite, Accession, Fédérale).
static func _barre_divisions(parent: Control, zone: Rect2, liste: Array) -> void:
	var n := [0, 0, 0]
	for c: Dictionary in liste: n[niveau(c)] += 1
	var total := liste.size()
	if total == 0:
		D.rect(parent, zone, Charte.PANNEAU_3, Charte.RAYON_PILULE)
		return
	var x := zone.position.x
	for i in 3:
		if n[i] == 0: continue
		var w: float = zone.size.x * float(n[i]) / total
		D.rect(parent, Rect2(x, zone.position.y, maxf(4.0, w - 3.0), zone.size.y), DIVISIONS[i][1], Charte.RAYON_PILULE)
		x += w

## Clé de tri d'une colonne du registre (clic sur l'en-tête ; second clic = sens inverse).
static func _cle(c: Dictionary, k: String) -> Variant:
	match k:
		"nom": return str(c.name).to_lower()
		"div": return niveau(c)
		"jeunes": return int(c.count)
		"pot":
			var m := _meilleur(c)
			return V.valeur(m, "potential") if not m.is_empty() else -1.0
		"vu": return 1 if c.scouted else 0
	return 0

static func _liste(st: Dictionary, id: String) -> Array:
	var l: Array = (st.par_groupe.get(id, []) as Array).filter(st.passe)
	var tri: Array = st.tri
	l.sort_custom(func(a: Dictionary, b: Dictionary):
		if not str(tri[0]).is_empty():
			var ka: Variant = _cle(a, tri[0])
			var kb: Variant = _cle(b, tri[0])
			if ka != kb: return ka > kb if tri[1] else ka < kb
		if niveau(a) != niveau(b): return niveau(a) < niveau(b)
		if int(a.count) != int(b.count): return int(a.count) > int(b.count)
		return str(a.name) < str(b.name))
	return l

static func _trier(st: Dictionary, k: String) -> void:
	var ctx: Dictionary = st.ctx
	var tri: Array = st.tri
	# Premier clic : du plus grand au plus petit (de A à Z pour le nom) ; même colonne = sens inverse.
	ctx.state.centres_tri = [k, not tri[1]] if tri[0] == k else [k, k != "nom" and k != "div"]
	if ctx.state.get("scroll") is Dictionary: (ctx.state.scroll as Dictionary).erase("centres")
	(ctx.reconstruire as Callable).call()

static func _choisir(st: Dictionary, id: String) -> void:
	var ctx: Dictionary = st.ctx
	ctx.state.centres_groupe = id
	ctx.state.centres_voler = true
	if ctx.state.get("scroll") is Dictionary: (ctx.state.scroll as Dictionary).erase("centres")
	(ctx.reconstruire as Callable).call()

# --- Registre -----------------------------------------------------------------------------------------------------------
const VISAGES := 3
## Cartes des candidats sous la carte : hauteur (deux lignes de texte, même au plancher de 1280) et pas vertical.
const H_CARTE := 64.0
const PAS_CARTE := 70.0

## Colonnes du registre, calculées de droite à gauche sur les largeurs réelles des textes (police plancher comprise en
## 1280 × 720) : action, observé, meilleur potentiel, visages des candidats (masqués en petite fenêtre), jeunes, division.
static func _cols(st: Dictionary, largeur: float) -> Dictionary:
	var k := {}
	var droite := largeur - 10.0
	k.act_w = maxf(R.largeur(V.euros(st.observe), 17, 700) + 30.0, R.largeur("88", 19, 800) + 36.0)
	k.act = droite - k.act_w
	k.vu = k.act - 34.0
	k.pot_w = maxf(R.largeur("POT. ▾", 16, 700), R.largeur("88", 21, 800)) + 8.0
	k.pot = k.vu - 14.0 - k.pot_w
	k.visages = k.pot - 10.0 - (0.0 if C.dense() else VISAGES * 30.0)
	k.jeunes_n = R.largeur("88", 21, 800) + 6.0
	k.jeunes = k.visages - 12.0 - k.jeunes_n - 64.0
	var div_w := 0.0
	for d: Array in DIVISIONS: div_w = maxf(div_w, R.largeur(str(d[0]).to_upper(), 15) + 26.0)
	k.div_w = maxf(div_w, R.largeur("DIVISION ▾", 16, 700) + 8.0)
	k.div = k.jeunes - 12.0 - k.div_w
	k.nom = 16.0
	k.nom_w = k.div - 12.0 - (k.nom + 40.0)
	return k

static func _registre(st: Dictionary, panneau: Panel) -> void:
	var ctx: Dictionary = st.ctx
	var w := panneau.size.x / C.density
	var h := panneau.size.y / C.density
	var tri: Array = st.tri
	var k0 := _cols(st, w - 28)
	st.cols = k0
	# En-têtes cliquables : tri de la liste ouverte (flèche sur la colonne active).
	for e: Array in [["nom", "CENTRE", k0.nom + 20, k0.nom_w], ["div", "DIVISION", k0.div + 14, k0.div_w], ["jeunes", "JEUNES", k0.jeunes + 14, k0.jeunes_n + 64.0], ["pot", "POT.", k0.pot + 14, k0.pot_w], ["vu", "", k0.vu + 14, 28.0]]:
		var k: String = e[0]
		var actif: bool = tri[0] == k
		var encre := Charte.IVOIRE if actif else Charte.IVOIRE_3
		var titre := str(e[1]) + ((" ▾" if tri[1] else " ▴") if actif else "")
		var zt := V.zone_cliquable(panneau, Rect2(e[2] - 6, 12, e[3] + 6, 34), func(): _trier(st, k), "CentresTri_" + k, "Trier", 6)
		(zt.get_theme_stylebox("normal") as StyleBoxFlat).bg_color = Color.TRANSPARENT
		if k == "vu":
			V.icone(zt, Rect2(6, 7, 20, 20), "check", encre)
		else:
			D.text(zt, 6, 24, titre, 16, encre, 700, e[3] - 6).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var y := 50.0
	var nb_bandeaux: int = st.ordre.size()
	var reste := h - 14.0 - y - nb_bandeaux * (_bandeau_h() + 6.0)
	for id: String in st.ordre:
		var g := _def(id)
		var liste := _liste(st, id)
		var on: bool = id == st.ouvert
		var bandeau := _bandeau(st, panneau, Rect2(14, y, w - 28, _bandeau_h()), g, liste, on, id)
		y += _bandeau_h() + 6.0
		if not on: continue
		var n := mini(liste.size(), floori(reste / _ligne_h()))
		if n <= 0: continue
		var defile := ScrollContainer.new()
		defile.name = "CentresListe"
		defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		defile.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		defile.mouse_filter = Control.MOUSE_FILTER_PASS
		panneau.add_child(defile)
		D.place(defile, Rect2(14, y - 3.0, w - 28, n * _ligne_h()))
		var contenu := Control.new()
		contenu.name = "CentresLignes"
		contenu.mouse_filter = Control.MOUSE_FILTER_PASS
		contenu.custom_minimum_size = Vector2(w - 28, liste.size() * _ligne_h()) * C.density
		defile.add_child(contenu)
		for i in liste.size(): _ligne(st, contenu, Rect2(0, i * _ligne_h(), w - 28, _ligne_h()), liste[i], g[4])
		var suite := D.text(bandeau, w - 28 - 200, 31, "", 18, Charte.NOIR_PANNEAU, 800, 70, HORIZONTAL_ALIGNMENT_RIGHT)
		suite.name = "CentresSuite"
		var maj := func(_v: float = 0.0):
			if not is_instance_valid(suite): return
			var r := roundi((defile.get_v_scroll_bar().max_value - defile.scroll_vertical - defile.size.y) / (_ligne_h() * C.density))
			suite.text = "▾ %d" % r if r > 0 else ""
		defile.get_v_scroll_bar().value_changed.connect(maj)
		defile.get_v_scroll_bar().changed.connect(maj)
		maj.call_deferred()
		if ctx.state.get("scroll") is Dictionary and (ctx.state.scroll as Dictionary).has("centres"):
			V.restaurer_defilement(defile, int(ctx.state.scroll.centres))
		defile.get_v_scroll_bar().value_changed.connect(func(v: float):
			if ctx.state.get("scroll") is Dictionary: ctx.state.scroll.centres = int(v))
		_par_lignes(defile)
		y += n * _ligne_h() + 2.0

## La molette (et la barre) s'arrêtent toujours sur une ligne entière, dans le sens du mouvement.
static func _par_lignes(defile: ScrollContainer) -> void:
	var barre := defile.get_v_scroll_bar()
	var memo := {"avant": barre.value}
	barre.value_changed.connect(func(v: float):
		var pas := _ligne_h() * C.density
		if pas <= 0.0: return
		var rang := ceilf(v / pas - .02) if v > float(memo.avant) else floorf(v / pas + .02)
		var cible := minf(roundf(rang * pas), barre.max_value - barre.page)
		memo.avant = cible
		if absf(cible - v) > .5: barre.value = cible)

## Bandeau d'un pays : liseré, drapeaux, nom, nombre, barre des divisions, observés / total, chevron. Clic = ouvrir.
static func _bandeau(st: Dictionary, parent: Control, zone: Rect2, g: Array, liste: Array, on: bool, id: String) -> Control:
	var couleur: Color = g[4]
	var fond := D.rect(parent, zone, couleur if on else Color(couleur, .11), 11)
	fond.name = "CentresPays_" + (id if not id.is_empty() else "autres")
	if not on: D.rect(fond, Rect2(0, 9, 5, zone.size.y - 18), couleur, 3)
	var x := 16.0
	for f: String in g[2]:
		_drapeau(fond, Rect2(x, 14, 30, 20), f)
		x += 36.0
	var encre := Charte.NOIR_PANNEAU if on else couleur
	var nom := str(g[1]).to_upper()
	D.text(fond, x + 2, 33, nom, 23, encre, 800, R.largeur(nom, 23, 800) + 6)
	x += R.largeur(nom, 23, 800) + 14.0
	var nb := G.n(liste.size())
	D.text(fond, x, 34, nb, 26, Charte.NOIR_PANNEAU if on else Charte.IVOIRE, 800, R.largeur(nb, 26, 800) + 6)
	x += R.largeur(nb, 26, 800) + 14.0
	var lb := minf(150.0, zone.size.x - x - 260.0)
	if on: D.rect(fond, Rect2(x - 5, 15, lb + 8, 19), Color(Charte.NOIR_PANNEAU, .82), Charte.RAYON_PILULE)  # lisible sur la couleur du pays
	_barre_divisions(fond, Rect2(x, 20, lb, 9), liste)
	var tous: Array = st.par_groupe.get(id, [])
	var vus := tous.filter(func(c: Dictionary): return c.scouted).size()
	var dr := "%d / %d" % [vus, tous.size()]
	var lr := R.largeur(dr, 18, 700)
	V.icone(fond, Rect2(zone.size.x - 44 - lr - 28, 14, 20, 20), "check", Charte.NOIR_PANNEAU if on else Charte.IVOIRE_2)
	D.text(fond, zone.size.x - 44 - lr, 31, dr, 18, Charte.NOIR_PANNEAU if on else Charte.IVOIRE_2, 700, lr + 6)
	D.text(fond, zone.size.x - 32, 31, "▴" if on else "▾", 20, Charte.NOIR_PANNEAU if on else Charte.IVOIRE_2, 800, 20)
	if not on: V.zone_cliquable(fond, Rect2(0, 0, zone.size.x, zone.size.y), func(): _choisir(st, id), "CentresPays_%sOuvrir" % (id if not id.is_empty() else "autres"), str(g[1]), 11)
	return fond

## Ligne d'un centre : blason, nom, division, jeunes, observé, action. Clic = observer (prix affiché) ou ses candidats.
static func _ligne(st: Dictionary, parent: Control, zone: Rect2, c: Dictionary, couleur: Color) -> void:
	var ctx: Dictionary = st.ctx
	var observe: int = st.observe
	var action := func():
		if st.verrou: return
		if c.scouted: _fenetre_candidats(ctx, c)
		else: V.envoyer(ctx, "academy_center_scout", {"centerId": str(c.id)}, observe, "Observer " + str(c.name))
	var b := V.zone_cliquable(parent, zone, action, "CentreLigne_" + str(c.id).validate_node_name(), str(c.name), 8)
	b.custom_minimum_size = Vector2.ZERO  # hauteur déjà portée à la cible minimale (_ligne_h) : pas d'arrondi qui décale la liste
	b.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	Ferme.si(b, st.verrou, Ferme.periode(ctx.app), "", Ferme.ECRAN)
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	var h := zone.size.y
	var base := h / 2.0 + 7.0
	var blason: Control = G.crest({"id": c.get("clubId"), "name": str(c.name), "abbr": str(c.get("abbr", "")), "color": str(c.get("color", "#556070")), "color2": str(c.get("color2", "#f2ecdc"))}, C.px(28))
	blason.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(blason)
	var k: Dictionary = st.cols
	D.place(blason, Rect2(k.nom, (h - 28) / 2.0, 28, 28))
	var t := _taille(str(c.name), 20, k.nom_w, true, 600, 15)
	var nom := D.text(b, k.nom + 40, base, str(c.name), t, Charte.IVOIRE, 600, k.nom_w, HORIZONTAL_ALIGNMENT_LEFT, true)
	nom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dv: Array = DIVISIONS[niveau(c)]
	var past := R.pastille(b, k.div, base - 1, str(dv[0]).to_upper(), dv[1], "", "", 15)
	past.mouse_filter = Control.MOUSE_FILTER_IGNORE
	D.text(b, k.jeunes, base + 1, G.n(c.count), 21, Charte.IVOIRE, 800, k.jeunes_n).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var xb: float = k.jeunes + k.jeunes_n
	D.rect(b, Rect2(xb, h / 2.0 - 3, 60, 6), Charte.PANNEAU_3, Charte.RAYON_PILULE).mouse_filter = Control.MOUSE_FILTER_IGNORE
	D.rect(b, Rect2(xb, h / 2.0 - 3, maxf(6.0, 60.0 * clampf(float(c.count) / 60.0, 0, 1)), 6), R.BLEU, Charte.RAYON_PILULE).mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Centre observé : visages de ses meilleurs candidats et meilleur potentiel (tel que le club le connaît).
	var m := _meilleur(c)
	if c.scouted and not C.dense():
		var cands: Array = (c.get("candidates", []) as Array).duplicate()
		cands.sort_custom(func(a: Dictionary, z: Dictionary): return V.valeur(a, "potential") > V.valeur(z, "potential"))
		for i in mini(cands.size(), VISAGES):
			V.portrait(b, Rect2(k.visages + i * 30.0, (h - 28) / 2.0, 28, 28), cands[i], V.couleur_champ(cands[i], "potential"), true).mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not m.is_empty():
		V.chiffre(b, k.pot + k.pot_w, base + 1, V.potentiel_txt(m), 21, V.couleur_champ(m, "potential"), k.pot_w, HORIZONTAL_ALIGNMENT_RIGHT).mouse_filter = Control.MOUSE_FILTER_IGNORE
	elif c.scouted:
		D.text(b, k.pot + k.pot_w, base, "—", 20, Charte.IVOIRE_3, 700, k.pot_w, HORIZONTAL_ALIGNMENT_RIGHT).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vu := V.icone(b, Rect2(k.vu, (h - 20) / 2.0, 20, 20), "check", R.BLEU if c.scouted else Charte.IVOIRE)
	if not c.scouted: vu.modulate.a = .22  # l'encre des icônes ignore l'alpha : voile par modulate
	var droite := zone.size.x - 10.0
	if c.scouted:
		var n := G.n((c.get("candidates", []) as Array).size())
		var ln := R.largeur(n, 19, 800)
		V.icone(b, Rect2(droite - ln - 30, (h - 22) / 2.0, 22, 22), "people", R.BLEU)
		D.text(b, droite - ln - 2, base, n, 19, R.BLEU, 800, ln + 4).mouse_filter = Control.MOUSE_FILTER_IGNORE
	else:
		var prix := V.euros(observe)
		var lp := R.largeur(prix, 17, 700)
		V.icone(b, Rect2(droite - lp - 26, (h - 18) / 2.0, 18, 18), "search", Charte.DORE)
		D.text(b, droite - lp - 2, base, prix, 17, Charte.DORE, 700, lp + 4).mouse_filter = Control.MOUSE_FILTER_IGNORE

static func _fenetre_candidats(ctx: Dictionary, c: Dictionary) -> void:
	_fenetre_liste_candidats(ctx, str(c.name), c.get("candidates", []), false)

## Petite fenêtre des candidats : une ligne par joueur (visage, nom, poste, centre si besoin, potentiel, prix), colonnes
## mesurées sur les textes réels : rien n'est coupé, même en 1280 × 720. Clic sur une ligne = recrutement (prix confirmé).
static func _fenetre_liste_candidats(ctx: Dictionary, titre: String, candidats: Array, avec_centre: bool) -> void:
	var nom_f := "CentresCandidatsFenetre"
	var t := 20
	var l_nom := 0.0
	var l_centre := 0.0
	var l_pos := 0.0
	var l_pot := 0.0
	var l_prix := 0.0
	for p: Dictionary in candidats:
		l_nom = maxf(l_nom, V.largeur(str(p.name), t, true, 600))
		if avec_centre: l_centre = maxf(l_centre, V.largeur(str(p.get("centre", "")), 18, true, 600))
		l_pos = maxf(l_pos, R.largeur(str(p.get("pos", "")), 18, 700))
		l_pot = maxf(l_pot, R.largeur(V.potentiel_txt(p), 22, 800) + 6.0)
		l_prix = maxf(l_prix, R.largeur(V.euros(p.get("fee", 0)), 18, 700))
	var ecart := 28.0
	var interieur := 56.0 + l_nom + ecart + (l_centre + ecart if avec_centre else 0.0) + l_pos + ecart + l_pot + ecart + l_prix + 16.0
	var L := clampf(interieur + 66.0, 760.0, V.LARGEUR - 80.0)
	var H := 860.0
	var fond := V.Fenetre.ouvrir(ctx.page, nom_f, titre.to_upper(), "people", L, H)
	var defile := ScrollContainer.new()
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	fond.add_child(defile)
	D.place(defile, Rect2(24, 80, L - 48, H - 104))
	var lignes := VBoxContainer.new()
	lignes.add_theme_constant_override("separation", C.px(2))
	lignes.custom_minimum_size.x = C.px(L - 66)
	defile.add_child(lignes)
	var lw := L - 66.0
	for i in candidats.size():
		var p: Dictionary = candidats[i]
		var ligne := Button.new()
		ligne.name = "%sLigne%d" % [nom_f, i]
		ligne.custom_minimum_size = Vector2(C.px(lw), C.px(C.reach(V.LIGNE + 6.0)))
		load("res://ui/survol_ligne.gd").appliquer(ligne, false, Color.TRANSPARENT, ctx.app.accent)
		ligne.accessibility_name = "Recruter " + str(p.name)
		lignes.add_child(ligne)
		var hl := C.reach(V.LIGNE + 6.0)
		var base := hl / 2.0 + 7.0
		var pt := V.couleur_champ(p, "potential")
		V.portrait(ligne, Rect2(8, (hl - 36) / 2.0, 36, 36), p, pt, true).mouse_filter = Control.MOUSE_FILTER_IGNORE
		var x := 56.0
		D.text(ligne, x, base, str(p.name), t, Charte.IVOIRE, 600, l_nom + 4, HORIZONTAL_ALIGNMENT_LEFT, true).name = "CandidatNom"
		x += l_nom + ecart
		if avec_centre:
			D.text(ligne, x, base, str(p.get("centre", "")), 18, Charte.IVOIRE_2, 600, l_centre + 4, HORIZONTAL_ALIGNMENT_LEFT, true).name = "CandidatCentre"
			x += l_centre + ecart
		D.text(ligne, x, base, str(p.get("pos", "")), 18, R.BLEU, 700, l_pos + 4).name = "CandidatPoste"
		var xd := lw - 16.0
		D.text(ligne, xd, base, V.euros(p.get("fee", 0)), 18, V.DEPENSE, 700, l_prix + 4, HORIZONTAL_ALIGNMENT_RIGHT).name = "CandidatPrix"
		xd -= l_prix + ecart
		V.chiffre(ligne, xd, base + 1, V.potentiel_txt(p), 22, pt, l_pot + 4, HORIZONTAL_ALIGNMENT_RIGHT).name = "CandidatPotentiel"
		for n: Node in ligne.get_children():
			if n is Control: (n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		ligne.pressed.connect(func():
			V.Fenetre.fermer(ctx.page, nom_f)
			_recruter(ctx, p))

# --- Candidats et bande des chiffres -----------------------------------------------------------------------------------
static func _candidats(centres: Array) -> Array:
	var l: Array = []
	for c: Dictionary in centres:
		if not c.scouted: continue
		for p: Dictionary in c.get("candidates", []):
			var q := p.duplicate()
			q.centre = str(c.name)
			l.append(q)
	l.sort_custom(func(a: Dictionary, b: Dictionary): return V.valeur(a, "potential") > V.valeur(b, "potential"))
	return l

static func _recruter(ctx: Dictionary, p: Dictionary) -> void:
	var fee := int(p.get("fee", 0))
	V.envoyer(ctx, "academy_recruit", {"playerId": str(p.id), "offer": fee}, fee, "Recruter " + str(p.name))

## Candidats des centres observés : cartes visage, nom, prix, potentiel ; clic = recrutement. Au-delà de 8 : « + n ».
static func _grille_candidats(st: Dictionary, parent: Control, zone: Rect2, candidats: Array) -> void:
	var ctx: Dictionary = st.ctx
	V.icone(parent, Rect2(zone.position.x, zone.position.y + 6, 22, 22), "people", R.BLEU)
	D.text(parent, zone.position.x + 32, zone.position.y + 25, "CANDIDATS", 21, Charte.IVOIRE, 800, 200)
	D.text(parent, zone.position.x + 32 + R.largeur("CANDIDATS", 21, 800) + 10, zone.position.y + 26, G.n(candidats.size()), 23, R.BLEU, 800, 80)
	var cw := (zone.size.x - 3 * 8.0) / 4.0
	var montres := mini(candidats.size(), 8)
	for i in montres:
		var x := zone.position.x + (i % 4) * (cw + 8.0)
		var y := zone.position.y + 40.0 + floori(i / 4.0) * PAS_CARTE
		if i == 7 and candidats.size() > 8:
			var plus := V.zone_cliquable(parent, Rect2(x, y, cw, H_CARTE), func(): _fenetre_tous(ctx, candidats), "CentresCandidatsTous", "Tous les candidats", 10)
			(plus.get_theme_stylebox("normal") as StyleBoxFlat).bg_color = Charte.PANNEAU_2
			D.text(plus, cw / 2.0, H_CARTE / 2.0 + 9.0, "+ %d" % (candidats.size() - 7), 24, Charte.IVOIRE, 800, cw - 20, HORIZONTAL_ALIGNMENT_CENTER).mouse_filter = Control.MOUSE_FILTER_IGNORE
			break
		var p: Dictionary = candidats[i]
		var pt := V.couleur_champ(p, "potential")
		var b := V.zone_cliquable(parent, Rect2(x, y, cw, H_CARTE), func(): _recruter(ctx, p), "CentresCandidat%d" % i, "Recruter " + str(p.name), 10)
		(b.get_theme_stylebox("normal") as StyleBoxFlat).bg_color = Charte.PANNEAU_2
		# Petite fenêtre (1280) : sans visage, la place va au nom (police déjà au plancher).
		var xt := 12.0 if C.dense() else 54.0
		if not C.dense(): V.portrait(b, Rect2(6, (H_CARTE - 40) / 2.0, 40, 40), p, pt, true)
		# Deux lignes : le nom en entier, puis le poste et le prix ; le potentiel à droite.
		var pot := V.potentiel_txt(p)
		var lpot := R.largeur(pot, 26, 800) + 6.0
		var wn := cw - xt - lpot - 22.0
		var nom := D.text(b, xt, 27, str(p.name), _taille(str(p.name), 19, wn, true, 600, 14), Charte.IVOIRE, 600, wn, HORIZONTAL_ALIGNMENT_LEFT, true)
		nom.name = "CentresCandidatNom"
		nom.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var prix := V.euros(p.get("fee", 0))
		var lprix := R.largeur(prix, 15, 700)
		var poste := D.text(b, xt, 52, str(p.get("pos", "")), 15, R.BLEU, 700, wn - lprix - 10)
		poste.name = "CentresCandidatPoste"
		poste.mouse_filter = Control.MOUSE_FILTER_IGNORE
		D.text(b, xt + wn, 52, prix, 15, V.DEPENSE, 700, lprix + 4, HORIZONTAL_ALIGNMENT_RIGHT).mouse_filter = Control.MOUSE_FILTER_IGNORE
		V.chiffre(b, cw - 10, H_CARTE / 2.0 + 10.0, pot, 26, pt, lpot + 4, HORIZONTAL_ALIGNMENT_RIGHT).mouse_filter = Control.MOUSE_FILTER_IGNORE

static func _fenetre_tous(ctx: Dictionary, candidats: Array) -> void:
	_fenetre_liste_candidats(ctx, "Candidats", candidats, true)

## Bande du bas : candidats (visages ou silhouettes), prix d'une observation, centres observés, enveloppe.
static func _bande(st: Dictionary, parent: Control, y: float, h: float, candidats: Array) -> void:
	var ctx: Dictionary = st.ctx
	var centres: Array = st.centres
	var base := y + h / 2.0 + 10.0
	var x := 16.0
	if candidats.is_empty():
		V.icone(parent, Rect2(x, y + (h - 24) / 2.0, 24, 24), "people", Charte.IVOIRE_2)
		D.text(parent, x + 34, base - 1, "CANDIDATS", 21, Charte.IVOIRE, 800, 200)
		x += 34 + R.largeur("CANDIDATS", 21, 800) + 10
		D.text(parent, x, base, "0", 28, Charte.IVOIRE_3, 800, 40)
		x += 34.0
		for i in 3:
			var o := D.rect(parent, Rect2(x + i * 46.0, y + (h - 38) / 2.0, 38, 38), Charte.PANNEAU_3, Charte.RAYON_PILULE, Charte.FILET)
			V.icone(o, Rect2(9, 9, 20, 20), "person", Charte.IVOIRE_3)
	# À droite : prix d'une observation, observés / total, enveloppe.
	var vus := centres.filter(func(c: Dictionary): return c.scouted).size()
	var morceaux := [
		["search", V.euros(st.observe), Charte.DORE, "", "CentresPrixObservation"],
		["check", G.n(vus), R.BLEU, "/ %d" % centres.size(), "CentresObserves"],
		["money", V.euros(ctx.data.get("recruitBudget", 0)), Charte.DORE, "", "CentresEnveloppe"],
	]
	var xd := L_CARTE - 16.0
	for i in range(morceaux.size() - 1, -1, -1):
		var m: Array = morceaux[i]
		if not str(m[3]).is_empty():
			var ls := R.largeur(m[3], 20, 700)
			xd -= ls
			D.text(parent, xd, base - 2, m[3], 20, Charte.IVOIRE_3, 700, ls + 4)
			xd -= 8.0
		var lv := R.largeur(m[1], 32, 800)
		xd -= lv
		var v := V.chiffre(parent, xd, base + 1, m[1], 32, m[2], lv + 4)
		v.name = m[4]
		xd -= 32.0
		V.icone(parent, Rect2(xd, y + (h - 24) / 2.0, 24, 24), m[0], m[2])
		xd -= 26.0
