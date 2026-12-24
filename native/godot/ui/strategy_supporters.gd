extends RefCounted
## Club › Direction › Stratégie · Supporters « Le stade vu d'en haut » (maquette B choisie par Léo le 08/12/2026), sans
## défilement : à gauche le stade (une place dessinée = une part de la capacité, colorée par groupe de supporters, les
## places vides en gris) et la billetterie ; à droite les six groupes en lignes façon Effectif et les neuf actions en
## trois colonnes. Lecture seule de `clubStrategy.fans` : le jeu ne connaît pas de places par tribune, la place d'un groupe
## autour du terrain est un simple dessin (aucun nom ni chiffre de tribune). Les décisions passent par les rappels de
## strategy_view.gd, appliquées au clic.
const C = preload("res://ui/immersive08/components.gd")
const Ferme = preload("res://ui/ferme.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/carnet_skin.gd")
const Tuile = preload("res://ui/tuile_choix.gd")
const LienZone = preload("res://ui/lien_zone.gd")
const Visuel = preload("res://ui/strategy_visuals.gd")
const Groupes = preload("res://ui/supporters_camembert.gd")
const Billetterie = preload("res://ui/billetterie_vue.gd")

## Libellés courts des lignes et de la légende (le libellé entier reste en info-bulle et dans la fenêtre du groupe).
const NOMS := {"amateurs": "Clubs amateurs et écoles"}
const LEGENDE := {"abonnes": "Abonnés", "occasionnels": "Occasionnels", "familles": "Familles", "amateurs": "Clubs",
	"connectes": "Jeunes", "partenaires": "Partenaires"}
const ATTENTES := {"Des jeunes du centre en équipe première": "Des jeunes en équipe première"}
## Les trois familles d'actions : [titre, clé des données, commande, pictogramme, couleur].
const FAMILLES := [
	["Faire venir", "campaigns", "club_fans_campaign", "people", Color("5b9bd5")],
	["Tisser des liens", "community", "club_fans_community", "heart", Color("e58ab0")],
	["Accueillir au stade", "services", "club_fans_service", "home", Color("4fb3a9")],
]

## Plan du stade : quatre côtés autour du terrain. `choisir(id)` : id d'un groupe, ou "vide".
class Plan extends Control:
	const LARGEUR := 760.0
	const HAUTEUR := 442.0
	const TERRAIN := Rect2(94, 92, 572, 258)
	## Ordre de remplissage : [groupe, côtés préférés (0 haut, 1 bas, 2 gauche, 3 droite), depuis le centre].
	const PLACEMENT := [["partenaires", [0, 1, 2, 3], true], ["amateurs", [2, 0, 1, 3], false], ["familles", [3, 1, 0, 2], false],
		["connectes", [1, 0, 3, 2], true], ["occasionnels", [1, 3, 2, 0], false], ["abonnes", [0, 1, 2, 3], false]]
	var sieges: Array = []   ## [{zone: Rect2 en repère du plan, id: String}]
	var bulles: Dictionary = {}
	var survol := ""
	var allume := ""
	var centre: Control
	var choisir: Callable
	var echelle := Vector2.ONE
	var origine := Vector2.ZERO

	## `groupes` : [{id, places}] ; `textes` : info-bulle par id (et "vide").
	func _init(groupes: Array = [], textes: Dictionary = {}, milieu: Control = null, action: Callable = Callable()) -> void:
		bulles = textes
		choisir = action
		mouse_filter = Control.MOUSE_FILTER_STOP
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		custom_minimum_size.y = C.px(260)
		var cotes: Array = [_cote(94, 0, 16, 3, Vector2(32, 22)), _cote(94, 364, 16, 3, Vector2(32, 22)),
			_cote(0, 95, 3, 9, Vector2(22, 24)), _cote(686, 95, 3, 9, Vector2(22, 24))]
		var reste := {}
		for g: Dictionary in groupes: reste[str(g.id)] = int(g.places)
		var ordre: Array = PLACEMENT.duplicate()
		for id: String in reste:
			if ordre.filter(func(p: Array): return p[0] == id).is_empty(): ordre.append([id, [0, 1, 2, 3], false])
		for regle: Array in ordre:
			var id: String = regle[0]
			for cote: int in regle[1]:
				if int(reste.get(id, 0)) <= 0: break
				var libres: Array = (cotes[cote] as Array).filter(func(i: int): return sieges[i].id == "vide")
				if regle[2]:
					libres.sort_custom(func(a: int, b: int):
						var da := absf(sieges[a].zone.get_center().x - TERRAIN.get_center().x)
						var db := absf(sieges[b].zone.get_center().x - TERRAIN.get_center().x)
						return a < b if is_equal_approx(da, db) else da < db)
				for i: int in libres:
					if int(reste.get(id, 0)) <= 0: break
					sieges[i].id = id
					reste[id] -= 1
		if milieu != null:
			centre = milieu
			add_child(centre)
			centre.minimum_size_changed.connect(_placer)
		resized.connect(_placer)

	## Ajoute les places d'un côté (colonne par colonne sur les côtés étroits) et renvoie leurs indices.
	func _cote(x: float, y: float, colonnes: int, rangs: int, place: Vector2) -> Array:
		var indices: Array = []
		for r in rangs:
			for c in colonnes:
				indices.append(sieges.size())
				sieges.append({"zone": Rect2(x + c * (place.x + 4), y + r * (place.y + 4), place.x, place.y), "id": "vide"})
		return indices

	func _ready() -> void: _placer.call_deferred()

	func _echelle() -> void:
		var kx := size.x / LARGEUR
		var ky := size.y / HAUTEUR
		kx = minf(kx, ky * 1.45)
		ky = minf(ky, kx * 1.2)
		echelle = Vector2(kx, ky)
		origine = (size - Vector2(LARGEUR, HAUTEUR) * echelle) / 2.0

	func _zone(r: Rect2) -> Rect2:
		return Rect2(origine + r.position * echelle, r.size * echelle)

	func _placer() -> void:
		_echelle()
		if centre != null:
			var taille := centre.get_combined_minimum_size()
			centre.size = taille
			centre.position = (_zone(TERRAIN).get_center() - taille / 2.0).round()
		queue_redraw()

	## Place d'un groupe sous le point (id), "vide", ou "" hors des places.
	func _sous(point: Vector2) -> String:
		for s: Dictionary in sieges:
			if _zone(s.zone).grow(2.0).has_point(point): return s.id
		return ""

	## Centre à l'écran de la première place d'un groupe (tests : clic réel).
	func centre_place(id: String) -> Vector2:
		_echelle()
		for s: Dictionary in sieges:
			if s.id == id: return _zone(s.zone).get_center()
		return Vector2(-1, -1)

	func compte(id: String) -> int:
		return sieges.filter(func(s: Dictionary): return s.id == id).size()

	func montrer(id: String) -> void:
		allume = id
		queue_redraw()

	func _gui_input(evenement: InputEvent) -> void:
		if evenement is InputEventMouseMotion:
			var id := _sous(evenement.position)
			if id != survol:
				survol = id
				tooltip_text = str(bulles.get(id, ""))
				mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not id.is_empty() else Control.CURSOR_ARROW
				queue_redraw()
		elif evenement is InputEventMouseButton and evenement.button_index == MOUSE_BUTTON_LEFT and evenement.pressed:
			var id := _sous(evenement.position)
			if not id.is_empty() and choisir.is_valid():
				accept_event()
				choisir.call(id)

	func _notification(quoi: int) -> void:
		if quoi == NOTIFICATION_MOUSE_EXIT and not survol.is_empty():
			survol = ""
			queue_redraw()

	func _draw() -> void:
		_echelle()
		var pelouse := _zone(TERRAIN)
		draw_rect(pelouse, Color("1e5a3a"))
		for i in 7:
			draw_rect(Rect2(pelouse.position.x + pelouse.size.x * i / 7.0, pelouse.position.y, pelouse.size.x / 14.0, pelouse.size.y), Color("22663f"))
		var blanc := Color(1, 1, 1, .55)
		var epais := maxf(1.0, 2.0 * echelle.y)
		var jeu := pelouse.grow_individual(-18 * echelle.x, -12 * echelle.y, -18 * echelle.x, -12 * echelle.y)
		draw_rect(jeu, blanc, false, epais)
		for part: float in [.06, .16, .5, .84, .94]:
			var x: float = jeu.position.x + jeu.size.x * part
			draw_line(Vector2(x, jeu.position.y), Vector2(x, jeu.end.y), blanc, epais)
		for x: float in [jeu.position.x + 4 * echelle.x, jeu.end.x - 8 * echelle.x]:
			draw_rect(Rect2(x, jeu.get_center().y - 14 * echelle.y, 4 * echelle.x, 28 * echelle.y), Color(1, 1, 1, .8))
		var vise := allume if not allume.is_empty() else survol
		var boite := StyleBoxFlat.new()
		boite.set_corner_radius_all(maxi(2, int(3 * echelle.y)))
		for s: Dictionary in sieges:
			var teinte: Color = Color(Charte.CREME, .10) if s.id == "vide" else Groupes.couleur(s.id)
			if not vise.is_empty() and vise != "vide":
				if s.id == vise: teinte = teinte.lightened(.18)
				elif s.id != "vide": teinte = teinte.darkened(.55)
			elif vise == "vide" and s.id == "vide": teinte = Color(Charte.CREME, .24)
			boite.bg_color = teinte
			draw_style_box(boite, _zone(s.zone))

## Répartit `places` entre les groupes selon leur part (plus forts restes) ; chaque groupe présent garde une place.
static func repartir(segments: Array, places: int) -> Array:
	var total := 0.0
	for s: Dictionary in segments: total += maxf(0.0, float(s.share))
	var sorties: Array = []
	var restes: Array = []
	var donnees := 0
	for s: Dictionary in segments:
		var exact := places * maxf(0.0, float(s.share)) / maxf(1.0, total)
		sorties.append({"id": str(s.id), "places": int(floor(exact))})
		donnees += int(floor(exact))
		restes.append([exact - floor(exact), sorties.size() - 1])
	restes.sort_custom(func(a: Array, b: Array): return a[1] < b[1] if is_equal_approx(a[0], b[0]) else a[0] > b[0])
	for i in mini(maxi(0, places - donnees), restes.size()): sorties[restes[i][1]].places += 1
	if places >= sorties.size():
		for g: Dictionary in sorties:
			if int(g.places) > 0: continue
			var gros := 0
			for i in sorties.size():
				if int(sorties[i].places) > int(sorties[gros].places): gros = i
			if int(sorties[gros].places) > 1:
				sorties[gros].places -= 1
				g.places = 1
	return sorties

static func _milliers(valeur: Variant) -> String:
	return G.euros(valeur).replace("€", "").strip_edges()

## Panneau de la charte ; renvoie la colonne de contenu.
static func _panneau(parent: Node, nom: String, haut: bool = false, espace: int = 8) -> VBoxContainer:
	var cadre := PanelContainer.new()
	cadre.name = nom
	C.fill(cadre, haut)
	cadre.add_theme_stylebox_override("panel", C.box(Charte.PANNEAU, Color.TRANSPARENT, Charte.RAYON_PANNEAU, 18))
	parent.add_child(cadre)
	var colonne := C.v(espace)
	cadre.add_child(colonne)
	return colonne

static func _tete(colonne: Container, icone: String, titre: String) -> HBoxContainer:
	var tete := C.h(10)
	colonne.add_child(tete)
	var image := Visuel.picto(icone, 28, Charte.IVOIRE_2)
	tete.add_child(image)
	var mot := C.label(titre.to_upper(), 30, Charte.IVOIRE, true, 700)
	mot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tete.add_child(mot)
	return tete

static func _vide() -> Control:
	var espace := Control.new()
	espace.mouse_filter = Control.MOUSE_FILTER_IGNORE
	espace.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return espace

static func _lien(texte: String, nom: String, action: Callable) -> Button:
	var b := Button.new()
	b.name = nom
	b.text = texte
	C.style_bouton_lien(b, 20, true)
	b.custom_minimum_size.y = maxf(28.0, float(C.px(40)))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.set_meta("style_charte", true)
	b.set_meta("immersive_style_applied", true)
	b.pressed.connect(action)
	return b

## L'onglet entier. `rappels` : appliquer(commande, données, engage), public(), territoire(), prereglages(colonne).
static func construire(app: Control, page: Container, data: Dictionary, locked: bool, rappels: Dictionary) -> void:
	var f: Dictionary = data.fans
	var profil: Dictionary = f.get("supporters", {})
	var public: Callable = rappels.public
	# La page prend toute la hauteur de la zone : rien ne défile.
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	(page.get_parent() as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
	var corps := C.h(20)
	corps.name = "SupportersStadeEcran"
	C.fill(corps, true)
	page.add_child(corps)
	var gauche := C.v(18)
	C.fill(gauche, true, 1.15)
	corps.add_child(gauche)
	var droite := C.v(18)
	C.fill(droite, true, 1.0)
	corps.add_child(droite)
	var plan := _stade(app, gauche, f, profil, rappels)
	var billets := _panneau(gauche, "SupportersBilletterie", false, 4)
	if f.has("ticketing"):
		var envoyer := func(commande: String, donnees: Dictionary): rappels.appliquer.call(commande, donnees, false)
		Billetterie.construire(billets, f, locked, envoyer, func(): app._navigate("Staff"))
	else:
		rappels.prereglages.call(billets)
	_groupes(app, droite, f, profil, public, plan)
	_actions(app, droite, data, locked, rappels)

static func _stade(app: Control, parent: Container, f: Dictionary, profil: Dictionary, rappels: Dictionary) -> Plan:
	var public: Callable = rappels.public
	var carte := _panneau(parent, "SupportersTribunes", true, 8)
	var identite := G.identity(app.model.club)
	var stade := str(identite.get("stadium", "")).strip_edges()
	var tete := _tete(carte, "home", "")
	var titre: Label = tete.get_child(1)
	titre.text = (stade if not stade.is_empty() else "Le stade").to_upper()
	titre.clip_text = true
	titre.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	C.fill(titre)
	var segments: Array = profil.get("segments", [])
	var legende := C.h(12)
	tete.add_child(legende)
	for s: Dictionary in segments:
		var puce := C.h(5)
		puce.add_child(Groupes.carre(str(s.id), 14))
		var mot := C.label(str(LEGENDE.get(str(s.id), s.label)), 17, Charte.IVOIRE, true, 600)
		mot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		puce.add_child(mot)
		legende.add_child(puce)
	var t: Dictionary = f.get("ticketing", {})
	var estime := f.has("ticketing")
	var capacite: Variant = t.get("capacity", f.get("capacity"))
	var affluence := int(t.get("expectedAttendance", f.get("expectedAttendance", 0)))
	var foule := int(profil.get("crowd", affluence))
	var total := 150
	var occupees := total if capacite == null else clampi(roundi(float(total) * foule / maxf(1.0, maxf(float(capacite), float(foule)))), 0, total)
	var bulles := {}
	for s: Dictionary in segments: bulles[str(s.id)] = "%s · ≈ %s" % [str(s.label), _milliers(s.get("count", 0))]
	var abonnes := int(t.get("subscribersPresent", f.get("subscribers", 0)))
	var vendus := int(t.get("ticketsSold", maxi(0, affluence - abonnes)))
	var vides := maxi(0, int(capacite) - affluence) if capacite != null else 0
	if capacite != null: bulles["vide"] = "Places vides · ≈ %s" % _milliers(vides)
	# Au centre de la pelouse : l'affluence du prochain match à domicile, un clic ouvre « Le public ».
	var milieu := C.v(0)
	var chiffre := C.label(("≈ " if estime else "") + _milliers(affluence), 84, Charte.CREME, true, 800)
	chiffre.name = "SupportersAffluence"
	chiffre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	milieu.add_child(chiffre)
	var sous := C.label(("SPECTATEURS ESTIMÉS" if estime else "SPECTATEURS PRÉVUS") + ("" if capacite == null else " / " + _milliers(capacite)), 21, Color(Charte.CREME, .85), true, 700)
	sous.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	milieu.add_child(sous)
	LienZone.relier(milieu, "DirectionLien_Affluence", "Le public", public)
	var plan := Plan.new(repartir(segments, occupees), bulles, milieu, func(id: String):
		if id == "vide": public.call()
		else: Groupes.fenetre_groupe(app, profil, id, public))
	plan.name = "BilletterieStade"
	carte.add_child(plan)
	var pied := C.h(22)
	carte.add_child(pied)
	var gens := Groupes._petit_chiffre(Billetterie.ICONE_ABONNES, ("≈ " if estime else "") + _milliers(abonnes), "ABONNÉS")
	pied.add_child(LienZone.relier(gens, "DirectionLien_Abonnes", "Le public", public))
	if estime: pied.add_child(Groupes._petit_chiffre("money", "≈ " + _milliers(vendus), "BILLETS"))
	if capacite != null: pied.add_child(Groupes._petit_chiffre("people", ("≈ " if estime else "") + _milliers(vides), "PLACES VIDES"))
	pied.add_child(_vide())
	pied.add_child(_lien("Le public →", "SupportersLePublic", public))
	pied.add_child(_lien("Territoire →", "SupportersTerritoire", rappels.territoire))
	return plan

static func _groupes(app: Control, parent: Container, f: Dictionary, profil: Dictionary, public: Callable, plan: Plan) -> void:
	var carte := _panneau(parent, "SupportersGroupes", false, 2)
	var tete := _tete(carte, "people", "Les groupes")
	tete.add_child(_vide())
	# Humeur unique des supporters (sur 100) et son sens sur le public ; les deux ouvrent « Le public ».
	var mood: Variant = profil.get("mood", f.get("humeur"))
	var ton: Array = Groupes.reaction(mood)
	var note := C.h(8)
	var valeur := C.label("—" if mood == null else str(int(mood)), 38, ton[1], true, 800)
	valeur.name = "SupportersHumeurValeur"
	note.add_child(valeur)
	var mot := C.label(str(ton[0]).to_upper(), 17, Charte.IVOIRE_2, true, 700)
	mot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	note.add_child(mot)
	tete.add_child(LienZone.relier(note, "SupportersHumeur", "Le public", public))
	var sens := int(f.get("humeurPublic", 0))
	var fleche := C.h(8)
	fleche.add_child(C.label("▲" if sens > 0 else "▼" if sens < 0 else "=", 30, Billetterie.teinte_humeur(sens), true, 800))
	var legende := C.label("PUBLIC", 17, Charte.IVOIRE_2, true, 700)
	legende.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fleche.add_child(legende)
	tete.add_child(LienZone.relier(fleche, "DirectionLien_Humeur", "Le public", public))
	for s: Dictionary in profil.get("segments", []):
		var id := str(s.id)
		var attente := Groupes._attente(profil, id)
		var texte := str(attente.get("label", "—"))
		var part := Groupes._texte("%d %%" % int(s.share), 24, Groupes.couleur(id), 700)
		part.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var voeu := C.h(8)
		# 1280 × 720 : l'icône de l'attente laisse la place au texte (adaptation notée sur la maquette).
		if not C.dense(): voeu.add_child(C.icon(Groupes.ICONES.get(str(attente.get("kind", "")), "target"), 24, Groupes.couleur(id)))
		voeu.add_child(Groupes._texte(str(ATTENTES.get(texte, texte)), 19, Charte.IVOIRE, 500))
		var niveau := int(attente.get("importance", 0))
		# 1280 × 720 : l'attente (sans icône) cède un peu de largeur au nom, entier au plancher de 12 px.
		var ligne := Groupes.ligne("SupportersGroupe_" + id, [[Groupes.carre(id, 16), 18], [Groupes._texte(str(NOMS.get(id, s.label)).to_upper(), 21, Charte.IVOIRE, 700), 0],
			[part, 60], [voeu, 314 if C.dense() else 330], [Groupes.Importance.new(niveau, 70), 72], [Groupes.pastille_reaction(attente.get("reaction")), 150]],
			func(): Groupes.fenetre_groupe(app, profil, id, public), C.reach(54))
		ligne.tooltip_text = "%s · %s · %s" % [str(s.label), texte, Groupes.IMPORTANCE[clampi(niveau, 0, 4)]]
		ligne.mouse_entered.connect(func(): plan.montrer(id))
		ligne.mouse_exited.connect(func(): plan.montrer(""))
		carte.add_child(ligne)

static func _actions(app: Control, parent: Container, data: Dictionary, locked: bool, rappels: Dictionary) -> void:
	var f: Dictionary = data.fans
	var carte := _panneau(parent, "SupportersActions", true, 8)
	var tete := _tete(carte, "star", "Agir sur le public")
	tete.add_child(Tuile.info("Dépenses prévues, sans nouvelle recette automatique."))
	var colonnes := C.h(12)
	C.fill(colonnes, true)
	carte.add_child(colonnes)
	for famille: Array in FAMILLES:
		var colonne := C.v(8)
		C.fill(colonne, true)
		colonnes.add_child(colonne)
		var titre := C.h(8)
		colonne.add_child(titre)
		titre.add_child(Visuel.picto(str(famille[3]), 22, famille[4]))
		var mot := Groupes._texte(str(famille[0]).to_upper(), 21, famille[4], 700)
		titre.add_child(mot)
		for option: Dictionary in f.get(famille[1], []):
			colonne.add_child(_action(app, data, locked, famille, option, rappels))

## Une action : carte entière cliquable (comme sa pilule), coût lisible avant le clic ; « Engagé » ou fonds trop courts à
## la place de la pilule.
static func _action(app: Control, data: Dictionary, locked: bool, famille: Array, option: Dictionary, rappels: Dictionary) -> Button:
	var id := str(option.id)
	var couleur: Color = famille[4]
	var utilisee := bool(option.used)
	var court: bool = not utilisee and float(data.finance.cash) < float(option.cost)
	var carte := Button.new()
	carte.name = "StrategieOffre_%s_%s" % [famille[1], id]
	for etat: String in ["normal", "pressed", "disabled", "hover", "hover_pressed"]:
		var style := C.box(Charte.PANNEAU_3 if etat.begins_with("hover") else Charte.PANNEAU_2, Color.TRANSPARENT, Charte.RAYON_CARTE, 0)
		style.border_color = couleur
		style.border_width_left = maxi(3, C.px(5))
		carte.add_theme_stylebox_override(etat, Charte.sans_ombre(style))
	var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_CARTE, 0)
	focus.set_border_width_all(2)
	carte.add_theme_stylebox_override("focus", Charte.sans_ombre(focus))
	carte.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	carte.tooltip_text = str(option.label)
	carte.custom_minimum_size.y = maxf(50.0, float(C.px(94)))
	C.fill(carte, true)
	var contenu := C.v(2)
	contenu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contenu.alignment = BoxContainer.ALIGNMENT_CENTER
	contenu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	contenu.offset_left = C.px(16)
	contenu.offset_right = -C.px(10)
	carte.add_child(contenu)
	contenu.add_child(Groupes._texte(str(option.label), 23, Charte.IVOIRE, 700))
	var bas := C.h(6)
	bas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contenu.add_child(bas)
	var gratuit := int(option.cost) == 0
	var cout := C.label("Gratuit" if gratuit else G.euros(option.cost), 23, Visuel.ORANGE if court else Visuel.VERT if gratuit else Charte.IVOIRE, true, 700)
	cout.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cout.size_flags_vertical = Control.SIZE_FILL
	bas.add_child(cout)
	bas.add_child(_vide())
	var pilule: Button = null
	if utilisee:
		bas.add_child(Tuile.pastille("Engagé", Charte.V, "check"))
	elif court:
		var manque := Tuile.pastille("Trop cher", Visuel.ORANGE, "warning")
		bas.add_child(LienZone.relier(manque, "DirectionLien_%s_%s" % [famille[1], id], "Finances", func(): app._navigate("Finances")))
	else:
		var commande: String = famille[2]
		pilule = Tuile.pilule("Choisir", commande + "_" + id, not locked, "", func(): rappels.appliquer.call(commande, {"key": id, "confirmed": true}, true))
		Ferme.si(pilule, locked and not app.waiting, Ferme.periode(app), "", Ferme.ECRAN)
		Ferme.occupe(pilule, locked)
		bas.add_child(pilule)
	carte.pressed.connect(func():
		if pilule != null:
			if not pilule.disabled: pilule.pressed.emit()
		elif court: app._navigate("Finances")
		else: rappels.public.call())
	Tuile.proteger(carte)
	return carte
