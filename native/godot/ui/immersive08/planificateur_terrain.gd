extends RefCounted
## Planificateur : le XV sur le terrain, à chaque poste la profondeur en visages (maquette du 07/12/2026).
## Un bloc par poste : pilule (numéros, nom, profondeur), puis les joueurs dans l'ordre (titulaires en plus grand),
## les places vides (moins de 4 joueurs sûrs) et, après un trait rouge, les départs de la saison affichée.
## Clic sur le bloc : le poste est choisi ; clic sur un nom : fiche complète ; clic sur une place vide : recrutement.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const Charte = preload("res://ui/charte.gd")
const Notation = preload("res://ui/notation_staff.gd")
const PersonName = preload("res://ui/person_name.gd")
const Plan = preload("res://ui/immersive08/planificateur.gd")
const RetourTuile = preload("res://ui/retour_tuile.gd")

## Rangées du terrain (indices de Plan.POSTES) : 1re ligne ; 3e ligne aile, 2e ligne, n° 8 ; charnière ; trois-quarts.
const RANGEES := [[0, 1, 2], [4, 3, 5], [6, 7], [9, 8, 10]]
const PLACES_MIN := 4
const PLACES_MAX := 5

## Mesures en unités du gabarit ; `etroit` (fenêtre sous 1600 px) : plus grandes, le texte ne descendant pas sous 12 px.
static func mesures(etroit: bool) -> Dictionary:
	if etroit:
		return {"titre": 40.0, "t_titre": 24, "rond": 31.0, "tit": 96.0, "autre": 80.0, "place": 126.0, "t_nom": 24, "nom": 31.0, "puce": 40.0, "lettre": 32.0, "t_signe": 21, "ecart": 4.0, "entre_ronds": 7.0}
	return {"titre": 38.0, "t_titre": 23, "rond": 29.0, "tit": 86.0, "autre": 69.0, "place": 98.0, "t_nom": 18, "nom": 26.0, "puce": 34.0, "lettre": 28.0, "t_signe": 18, "ecart": 7.0, "entre_ronds": 4.0}

static func construire(page: Control, app: Control, liste_ordres: Array, doubles: Dictionary, choisi: int, decalage: int, saison: int, zone: Rect2, etroit: bool) -> void:
	_pelouse(page, zone)
	var m := mesures(etroit)
	var haut_bloc: float = m.titre + m.ecart + m.tit + m.ecart + m.nom + 4.0 + m.puce + 14.0
	var hr := zone.size.y / 4.0
	for rang in RANGEES.size():
		var postes: Array = RANGEES[rang]
		var blocs: Array = []
		for i: int in postes: blocs.append(_preparer(app, liste_ordres[i], i, decalage, m))
		_ajuster(app, blocs, decalage, zone.size.x - 8.0 * float(postes.size() + 1), m)
		var colonne := zone.size.x / 3.0 - 10.0
		var largeurs: Array = blocs.map(func(b: Dictionary) -> float: return maxf(float(b.largeur), minf(colonne, 520.0 if not etroit else colonne)))
		var total := 0.0
		for l: float in largeurs: total += l
		# Trop serré : les blocs reprennent leur largeur utile.
		if total > zone.size.x - 8.0:
			largeurs = blocs.map(func(b: Dictionary) -> float: return float(b.largeur))
			total = 0.0
			for l: float in largeurs: total += l
		var vide := maxf(0.0, zone.size.x - total)
		var pas := vide / float(postes.size() + 1)
		var x := zone.position.x + pas
		if postes.size() == 2:
			pas = minf(124.0, vide)
			x = zone.position.x + (vide - pas) / 2.0
		var y := zone.position.y + rang * hr + (hr - haut_bloc) / 2.0
		for k in blocs.size():
			_bloc(page, app, blocs[k], doubles, int(postes[k]) == choisi, decalage, saison, Rect2(x, y, float(largeurs[k]), haut_bloc), m)
			x += float(largeurs[k]) + pas

static func _pelouse(page: Control, zone: Rect2) -> void:
	var pelouse := D.rect(page, zone, Color("1d5a3f"), 22)
	pelouse.name = "PlanTerrainPanneau"
	var bande := zone.size.y / 9.0
	for k in [1, 3, 5, 7]:
		D.rect(pelouse, Rect2(0, bande * k, zone.size.x, bande), Color("1a5239"))
	var trait_craie := Color(Charte.CREME, .2)
	for f: float in [.25, .5, .75]:
		D.line(pelouse, Vector2(0, zone.size.y * f), Vector2(zone.size.x, zone.size.y * f), trait_craie if f == .5 else Color(trait_craie, .11), 2)
	var bord := D.rect(page, zone, Color.TRANSPARENT, 22, Color(Charte.CREME, .22))
	bord.name = "PlanTerrainBord"

## Contenu d'un bloc : combien de visages, de places vides et de départs, et sa largeur utile.
static func _preparer(app: Control, o: Dictionary, i: int, decalage: int, m: Dictionary) -> Dictionary:
	var prof: int = Plan.profondeur(o)
	var partants: int = (o.partis as Array).size()
	var actifs := mini((o.liste as Array).size(), PLACES_MIN if partants > 0 else PLACES_MAX)
	var trous := maxi(0, PLACES_MIN - actifs) if prof < PLACES_MIN else 0
	var bloc := {"o": o, "i": i, "actifs": actifs, "trous": trous, "partis": mini(partants, maxi(1, PLACES_MAX - actifs - trous)) if partants > 0 else 0}
	_mesurer(app, bloc, decalage, m)
	return bloc

static func _mesurer(app: Control, bloc: Dictionary, decalage: int, m: Dictionary) -> void:
	var o: Dictionary = bloc.o
	var places: Array = []
	bloc.noms = _noms(bloc)
	for k in int(bloc.actifs):
		var item: Dictionary = o.liste[k]
		places.append(maxf(float(m.place), maxf(_largeur_nom(_nom_de(bloc, item.e.p), m) + 8.0, _largeur_puce(app, item, bloc.i, decalage, m) + 6.0)))
	for k in int(bloc.trous): places.append(float(m.place))
	for k in int(bloc.partis):
		var d: Dictionary = o.partis[k]
		var puce := float(m.lettre) + R.largeur(_motif_court(d.d), m.t_signe, 800) + 20.0
		places.append(maxf(float(m.place), maxf(_largeur_nom(_nom_de(bloc, d.d.p), m) + 8.0, puce + 4.0)))
	var total := 12.0 if int(bloc.partis) > 0 else 0.0
	for l: float in places: total += l
	bloc.places = places
	bloc.largeur = maxf(total, _largeur_titre(o, int(bloc.i), m)) + 6.0

## Rangée trop large (noms longs) : on retire des remplaçants au bloc le plus large, jamais on ne coupe un nom.
static func _ajuster(app: Control, blocs: Array, decalage: int, disponible: float, m: Dictionary) -> void:
	while true:
		var total := 0.0
		var cible := -1
		for k in blocs.size():
			total += float(blocs[k].largeur)
			if int(blocs[k].actifs) > int(blocs[k].o.titulaires) and (cible < 0 or float(blocs[k].largeur) > float(blocs[cible].largeur)): cible = k
		if total <= disponible or cible < 0: return
		blocs[cible].actifs = int(blocs[cible].actifs) - 1
		_mesurer(app, blocs[cible], decalage, m)

## Nom affiché de chaque joueur du bloc : nom de famille ; initiale devant quand deux le partagent.
static func _noms(bloc: Dictionary) -> Dictionary:
	var joueurs: Array = []
	for k in int(bloc.actifs): joueurs.append(bloc.o.liste[k].e.p)
	for k in int(bloc.partis): joueurs.append(bloc.o.partis[k].d.p)
	var compte := {}
	for p: Dictionary in joueurs: compte[Plan.nom_court(p)] = int(compte.get(Plan.nom_court(p), 0)) + 1
	var noms := {}
	for p: Dictionary in joueurs:
		var court := Plan.nom_court(p)
		noms[str(p.get("id", ""))] = PersonName.initial_and_surname(str(p.get("name", ""))).to_upper() if int(compte[court]) > 1 else court
	return noms

static func _nom_de(bloc: Dictionary, p: Dictionary) -> String:
	return str(bloc.noms.get(str(p.get("id", "")), Plan.nom_court(p)))

static func _largeur_nom(texte: String, m: Dictionary) -> float:
	return R.largeur(texte, m.t_nom, 700) + 12.0

static func _largeur_puce(app: Control, item: Dictionary, i: int, decalage: int, m: Dictionary) -> float:
	var lettre: Dictionary = Plan.lettre_poste(app.model, item.e.p, Plan.POSTES[i].n, float(item.note), int(item.niveau))
	var l: float = Notation.largeur_note(lettre, m.lettre) + 6.0
	if decalage > 0:
		var s: Array = Plan.sens(app.model, item, Plan.POSTES[i].n)
		if not str(s[0]).is_empty(): l += _largeur_sens(str(s[0]), m) + 3.0
	return l

static func _largeur_sens(signe: String, m: Dictionary) -> float:
	return maxf(float(m.lettre), R.largeur(signe, m.t_signe, 800) + 12.0)

static func _motif_court(d: Dictionary) -> String:
	return "Vendu" if d.vente else str(G.contract_year(d.fin))

static func _largeur_titre(o: Dictionary, i: int, m: Dictionary) -> float:
	var numeros: Array = Plan.POSTES[i].n
	return 4.0 + numeros.size() * (float(m.rond) + float(m.entre_ronds)) + 4.0 + R.largeur(str(Plan.POSTES[i].nom).to_upper(), m.t_titre, 800) + 10.0 + 34.0 + 6.0 + R.largeur(str(Plan.profondeur(o)), 26, 800) + 14.0

## Barres de profondeur (5 crans) à la couleur de la profondeur ; renvoie la largeur posée.
static func barres(parent: Control, x: float, bas: float, n: int, couleur: Color, hauteur: float, nom: String) -> float:
	var fond := Control.new()
	fond.name = nom
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(fond)
	D.place(fond, Rect2(x, bas - hauteur, 33, hauteur))
	for k in 5:
		var h := hauteur * (.36 + .16 * float(k))
		D.rect(fond, Rect2(k * 7.0, hauteur - h, 5, h), couleur if k < n else Color(Charte.CREME, .16), 2)
	return 33.0

static func _bloc(page: Control, app: Control, bloc: Dictionary, doubles: Dictionary, actif: bool, decalage: int, saison: int, r: Rect2, m: Dictionary) -> void:
	var i: int = bloc.i
	var o: Dictionary = bloc.o
	var carte := D.rect(page, r, Color(Plan.FOND_PUCE, .45) if actif else Color.TRANSPARENT, 22, Charte.DORE if actif else Color.TRANSPARENT)
	carte.name = "PlanCarte_%d" % i
	if actif:
		var style := carte.get_theme_stylebox("panel") as StyleBoxFlat
		style.set_border_width_all(maxi(2, C.px(3.5)))
		style.shadow_color = Color(Charte.DORE, .35)
		style.shadow_size = C.px(22)
		carte.set_meta("immersive_style_applied", true)
	var ouvrir := Plan._bouton(carte, Rect2(Vector2.ZERO, r.size), Plan.choisir_poste.bind(app, i), "PlanPosteOuvrir_%d" % i, "", 22)
	ouvrir.accessibility_name = "%s · liste du poste" % Plan.POSTES[i].nom
	_contour_survol(ouvrir)
	_titre(carte, o, i, r.size.x, m)
	var total := 12.0 if int(bloc.partis) > 0 else 0.0
	for l: float in bloc.places: total += l
	var x := (r.size.x - total) / 2.0
	var y: float = 8.0 + m.titre + m.ecart
	var n := 0
	for k in int(bloc.actifs):
		_joueur(carte, app, o.liste[k], _nom_de(bloc, o.liste[k].e.p), k, i, doubles, decalage, Rect2(x, y, float(bloc.places[n]), r.size.y - y), m)
		x += float(bloc.places[n])
		n += 1
	for k in int(bloc.trous):
		_trou(carte, app, o, i, decalage, saison, k, Rect2(x, y, float(bloc.places[n]), r.size.y - y), m)
		x += float(bloc.places[n])
		n += 1
	if int(bloc.partis) > 0:
		D.rect(carte, Rect2(x + 5, y + m.tit * .12, 3, m.tit * .9), Color(Plan.ROUGE_FRANC, .55), 2).name = "PlanTraitDeparts_%d" % i
		x += 12.0
		for k in int(bloc.partis):
			var reste: int = (o.partis as Array).size() - int(bloc.partis) if k == int(bloc.partis) - 1 else 0
			_parti(carte, app, o.partis[k], _nom_de(bloc, o.partis[k].d.p), i, Rect2(x, y, float(bloc.places[n]), r.size.y - y), m, reste)
			x += float(bloc.places[n])
			n += 1

## Survol d'un bloc : le retour commun des tuiles, avec un contour clair (son voile seul se perd sur la pelouse).
static func _contour_survol(bouton: Button) -> void:
	var retour: Control = RetourTuile.brancher(bouton, bouton, float(C.px(22)))
	var bord := StyleBoxFlat.new()
	bord.draw_center = false
	bord.set_corner_radius_all(maxi(2, C.px(22)))
	bord.set_border_width_all(maxi(2, C.px(3.5)))
	retour.draw.connect(func():
		var force := float(retour.get("survol"))
		if force <= 0.001: return
		bord.border_color = Color(Charte.CREME, .8 * force)
		retour.draw_style_box(bord, Rect2(Vector2.ZERO, retour.size)))
	retour.set_meta("plan_contour", true)

static func _titre(carte: Control, o: Dictionary, i: int, largeur: float, m: Dictionary) -> void:
	var l := _largeur_titre(o, i, m)
	var pilule := D.rect(carte, Rect2((largeur - l) / 2.0, 8, l, m.titre), Plan.FOND_PUCE, 999)
	pilule.name = "PlanTitre_%d" % i
	var x := 4.0
	var centre: float = m.titre / 2.0
	for numero: int in Plan.POSTES[i].n:
		var rond := D.rect(pilule, Rect2(x, centre - m.rond / 2.0, m.rond, m.rond), Charte.CREME, 999)
		D.text(rond, m.rond / 2.0, m.rond / 2.0 + float(m.t_signe) * .36, str(numero), m.t_signe, Plan.FOND_PUCE, 800, m.rond + 4, HORIZONTAL_ALIGNMENT_CENTER)
		x += float(m.rond) + float(m.entre_ronds)
	x += 4.0
	var nom := str(Plan.POSTES[i].nom).to_upper()
	var ln := R.largeur(nom, m.t_titre, 800)
	D.text(pilule, x, centre + float(m.t_titre) * .36, nom, m.t_titre, Charte.IVOIRE, 800, ln + 4)
	x += ln + 10.0
	var prof: int = Plan.profondeur(o)
	var cp: Color = Plan.couleur_profondeur(prof, int(o.titulaires))
	x += barres(pilule, x, centre + 9, prof, cp, 18, "PlanCarteProfondeurBarres_%d" % i) + 6.0
	var chiffre := D.text(pilule, x, centre + 9.5, str(prof), 26, cp, 800, R.largeur(str(prof), 26, 800) + 4)
	chiffre.name = "PlanCarteProfondeur_%d" % i

## Visage rond (portrait du jeu), anneau de statut, estompé pour un départ.
static func visage(parent: Control, zone: Rect2, p: Dictionary, anneau: Color, parti: bool, nom: String) -> Control:
	var cadre := D.rect(parent, zone, Color("2b3d3a"), 999)
	cadre.name = nom
	cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var image: TextureRect = G.portrait_lazy(int(p.get("portraitIndex", 0)), C.px(zone.size.x), p)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.custom_minimum_size = Vector2.ZERO
	cadre.add_child(image)
	D.place(image, Rect2(-zone.size.x * .04, 0, zone.size.x * 1.08, zone.size.y * 1.12))
	if parti: cadre.modulate = Color(.7, .8, .76, .42)
	if anneau.a > 0.0:
		var bague := D.rect(parent, zone, Color.TRANSPARENT, 999, anneau)
		(bague.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(2, C.px(zone.size.x * .055)))
		bague.name = nom + "Anneau"
	return cadre

## Nom de famille en puce sombre : un clic ouvre la fiche complète, le survol ne montre rien.
static func _nom(carte: Control, p: Dictionary, texte: String, centre: float, y: float, m: Dictionary, couleur: Color, action: Callable, id: String, barre: bool) -> void:
	# Petite fenêtre : la zone de clic monte à la cible minimale, la puce et le nom restent à leur place.
	var l: float = C.reach(_largeur_nom(texte, m))
	var haut: float = C.reach(m.nom)
	var marge: float = (haut - float(m.nom)) / 2.0
	var bouton := Button.new()
	bouton.name = id
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.accessibility_name = "Fiche · " + str(p.get("name", ""))
	for etat: String in ["normal", "hover", "pressed", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(Plan.FOND_PUCE, .86) if etat != "hover" else Color("26383b")
		s.set_corner_radius_all(maxi(3, C.px(8)))
		s.expand_margin_top = -marge * C.density
		s.expand_margin_bottom = -marge * C.density
		if etat == "focus":
			s.draw_center = false
			s.border_color = Charte.IVOIRE
			s.set_border_width_all(1)
		bouton.add_theme_stylebox_override(etat, s)
	carte.add_child(bouton)
	D.place(bouton, Rect2(centre - l / 2.0, y - marge, l, haut))
	bouton.set_meta("cible_posee", true)
	bouton.pressed.connect(action)
	var etiquette := D.text(bouton, l / 2.0, haut / 2.0 + float(m.t_nom) * .36, texte, m.t_nom, couleur, 700, l, HORIZONTAL_ALIGNMENT_CENTER)
	etiquette.name = "PlanNomTexte"
	etiquette.tooltip_text = ""
	if barre:
		var lt := R.largeur(texte, m.t_nom, 700)
		D.line(bouton, Vector2((l - lt) / 2.0, haut / 2.0), Vector2((l + lt) / 2.0, haut / 2.0), couleur, 2).mouse_filter = Control.MOUSE_FILTER_IGNORE

static func _joueur(carte: Control, app: Control, item: Dictionary, affiche: String, rang: int, i: int, doubles: Dictionary, decalage: int, r: Rect2, m: Dictionary) -> void:
	var e: Dictionary = item.e
	var id := str(e.p.get("id", ""))
	var d: float = m.tit if rang < int(Plan.POSTES[i].n.size()) else m.autre
	var cx := r.position.x + r.size.x / 2.0
	var zone := Rect2(cx - d / 2.0, r.position.y + (float(m.tit) - d) / 2.0, d, d)
	visage(carte, zone, e.p, Plan.couleur_anneau(e), false, "PlanVisage_%d_%d" % [i, rang])
	# Titulaire à deux postes (pastille orange) et joueur qui dépanne.
	if doubles.has(id) and rang < int(Plan.POSTES[i].n.size()):
		var rond := D.rect(carte, Rect2(zone.end.x - 22, zone.position.y - 4, 28, 28), Plan.ORANGE_FRANC, 999)
		rond.name = "PlanCarteSigne_%d_%dDouble" % [i, rang]
		rond.mouse_filter = Control.MOUSE_FILTER_PASS
		rond.tooltip_text = "Titulaire aussi · " + Plan._noms_postes(doubles[id], i)
		D.text(rond, 14, 21, str((doubles[id] as Array).size()), 19, Plan.FOND_PUCE, 800, 28, HORIZONTAL_ALIGNMENT_CENTER)
	if bool(item.depanne):
		var l := R.largeur("DÉP", m.t_signe, 800) + 10.0
		var puce := D.rect(carte, Rect2(zone.position.x - 8, zone.end.y - 22, l, 25), Plan.FOND_PUCE, 999)
		puce.name = "PlanCarteDepanne_%d_%d" % [i, rang]
		puce.mouse_filter = Control.MOUSE_FILTER_PASS
		puce.tooltip_text = "Dépanne"
		D.text(puce, l / 2.0, 12.5 + float(m.t_signe) * .36, "DÉP", m.t_signe, Plan.ORANGE_FRANC, 800, l, HORIZONTAL_ALIGNMENT_CENTER)
	var y: float = r.position.y + m.tit + m.ecart
	_nom(carte, e.p, affiche, cx, y, m, Charte.IVOIRE, Plan.ouvrir_nom.bind(app, id, bool(e.espoir)), "PlanCarteNom_%d_%s" % [i, id.validate_node_name()], false)
	y += float(m.nom) + 4.0
	var lettre: Dictionary = Plan.lettre_poste(app.model, e.p, Plan.POSTES[i].n, float(item.note), int(item.niveau))
	var l := _largeur_puce(app, item, i, decalage, m)
	var puce_note := D.rect(carte, Rect2(cx - l / 2.0, y, l, m.puce), Color(Plan.FOND_PUCE, .86), 999)
	puce_note.name = "PlanPuce_%d_%d" % [i, rang]
	var dl: float = m.lettre
	Notation.pastille_note(puce_note, 3, float(m.puce) / 2.0, lettre, dl, "PlanCarteNote_%d" % rang)
	if decalage > 0:
		var s: Array = Plan.sens(app.model, item, Plan.POSTES[i].n)
		if not str(s[0]).is_empty():
			var x: float = 3.0 + Notation.largeur_note(lettre, dl) + 3.0
			var bulle := puce_sens(puce_note, Rect2(x, (float(m.puce) - dl) / 2.0, _largeur_sens(str(s[0]), m), dl), s, m.t_signe, ("PlanStable_%d" if str(s[0]) == "=" else "PlanCarteEcart_%d") % rang)
			bulle.tooltip_text = "Aujourd’hui · " + Notation.texte_note(Plan.lettre_poste(app.model, e.p, Plan.POSTES[i].n, float(item.actuelle), int(item.niveau)))
			bulle.mouse_filter = Control.MOUSE_FILTER_PASS

## Pastille du sens (▲▲ ▲ = ▼ ▼▼) ; renvoie le texte posé (nommé `nom`).
static func puce_sens(parent: Control, zone: Rect2, s: Array, taille: int, nom: String) -> Label:
	var fond := D.rect(parent, zone, Color(s[1], .18), 999)
	var t := D.text(fond, zone.size.x / 2.0, zone.size.y / 2.0 + float(taille) * .36, str(s[0]), taille, s[1], 800, zone.size.x + 6, HORIZONTAL_ALIGNMENT_CENTER)
	t.name = nom
	return t

static func _trou(carte: Control, app: Control, o: Dictionary, i: int, decalage: int, saison: int, k: int, r: Rect2, m: Dictionary) -> void:
	var d: float = float(m.autre) * .88
	var zone := Rect2(r.position.x + (r.size.x - d) / 2.0, r.position.y + (float(m.tit) - d) / 2.0, d, d)
	var rond := D.rect(carte, zone, Color(Plan.FOND_PUCE, .6), 999)
	rond.name = "PlanTrouFond_%d_%d" % [i, k]
	var contour := Control.new()
	contour.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rond.add_child(contour)
	contour.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	contour.draw.connect(func():
		var rayon := contour.size.x / 2.0 - 1.5
		for q in 14:
			contour.draw_arc(contour.size / 2.0, rayon, TAU * q / 14.0, TAU * (q + .58) / 14.0, 6, Plan.ROUGE_FRANC, maxf(1.5, C.px(3)), true))
	D.text(rond, d / 2.0, d / 2.0 + 13, "+", 36, Plan.ROUGE_FRANC, 800, d, HORIZONTAL_ALIGNMENT_CENTER).tooltip_text = ""
	var bouton := Plan._bouton(carte, zone, Plan.recruter.bind(app, o, i, decalage, saison), "PlanTrou_%d_%d" % [i, k], "Recrutement · " + str(Plan.POSTES[i].nom), 999)
	bouton.accessibility_name = bouton.tooltip_text

static func _parti(carte: Control, app: Control, d: Dictionary, affiche: String, i: int, r: Rect2, m: Dictionary, reste: int) -> void:
	var p: Dictionary = d.d.p
	var id := str(p.get("id", ""))
	var cote: float = m.autre
	var cx := r.position.x + r.size.x / 2.0
	var zone := Rect2(cx - cote / 2.0, r.position.y + (float(m.tit) - cote) / 2.0, cote, cote)
	visage(carte, zone, p, Color.TRANSPARENT, true, "PlanPartiVisage_%d_%s" % [i, id.validate_node_name()])
	croix(carte, Rect2(zone.end.x - 22, zone.end.y - 24, 26, 26))
	if reste > 0:
		var puce := D.rect(carte, Rect2(zone.end.x - 20, zone.position.y - 4, 34, 26), Plan.ROUGE_FRANC, 999)
		puce.name = "PlanPartisEnPlus_%d" % i
		D.text(puce, 17, 20, "+%d" % reste, 18, Plan.FOND_PUCE, 800, 34, HORIZONTAL_ALIGNMENT_CENTER)
	var y: float = r.position.y + m.tit + m.ecart
	_nom(carte, p, affiche, cx, y, m, Color("b9c4be"), Plan.ouvrir_nom.bind(app, id, false), "PlanCartePartiNom_%d_%s" % [i, id.validate_node_name()], true)
	y += float(m.nom) + 4.0
	var lettre: Dictionary = Plan.lettre_poste(app.model, p, d.numeros, float(d.note), int(d.niveau))
	var motif := _motif_court(d.d)
	var dl: float = m.lettre
	var lm := R.largeur(motif, m.t_signe, 800)
	var l: float = 3.0 + Notation.largeur_note(lettre, dl) + 6.0 + lm + 9.0
	var puce_note := D.rect(carte, Rect2(cx - l / 2.0, y, l, m.puce), Color(Plan.FOND_PUCE, .86), 999)
	Notation.pastille_note(puce_note, 3, float(m.puce) / 2.0, lettre, dl, "PlanCarteNotePartie")
	D.text(puce_note, 3.0 + Notation.largeur_note(lettre, dl) + 6.0, float(m.puce) / 2.0 + float(m.t_signe) * .36, motif, m.t_signe, Plan.ROUGE_FRANC, 800, lm + 4).name = "PlanCartePartiMotif"
	var bouton := R.cliquable(puce_note, Plan._fiche.bind(app, id, "contract"), "PlanCartePartiOuvrir_%d" % i, "Contrat · " + str(p.get("name", "")))
	bouton.accessibility_name = bouton.tooltip_text

## Croix rouge d'un départ.
static func croix(parent: Control, zone: Rect2) -> void:
	var rond := D.rect(parent, zone, Plan.ROUGE_FRANC, 999)
	rond.name = "PlanCroix"
	var a := zone.size.x * .31
	var b := zone.size.x * .69
	rond.draw.connect(func():
		var k := C.density
		var epais := maxf(1.5, 3.5 * k)
		rond.draw_line(Vector2(a, a) * k, Vector2(b, b) * k, Plan.FOND_PUCE, epais, true)
		rond.draw_line(Vector2(b, a) * k, Vector2(a, b) * k, Plan.FOND_PUCE, epais, true))
