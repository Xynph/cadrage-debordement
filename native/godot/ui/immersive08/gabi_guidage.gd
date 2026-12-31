extends Control
## Premiers pas : Gabi montre le pas MAINTENANT (choix de Léo du 01/12, option 2). Gabi vit dans le creux du rail
## (il suit le joueur d'un écran à l'autre), parle dans une bulle de BD à UNE seule queue tournée vers lui (numéro du
## pas + un mot) ; la cible est entourée et une flèche courte se pose juste à côté d'elle, sans assombrir ni
## traverser l'écran (audit du 28/12). Retiré pendant un entretien. Quand le pas est fait, il réagit (geste d'approbation existant, pastille FAIT) puis montre le pas suivant.
## Jamais bloquant : le calque laisse passer tous les clics (la cible reste cliquable à travers le spot) ; un clic
## ailleurs ou Échap lève le spot pour ce pas sur cet écran. Absent pendant une scène obligatoire, le direct, la visite de Gabi ;
## absent aussi tant qu'une petite fenêtre ou une boîte est ouverte ; masqué avec les premiers pas (« Masquer » du Bureau,
## pastille « Premiers pas » des Réglages, qui le remet aussi) ou quand Gabi est désactivé.
## Au Bureau (choix du 08/12, maquette B) : Gabi en grand, bulle crème et boutons (gabi_scene_bureau.gd) ; « Plus tard »,
## Échap ou un clic ailleurs le rangent jusqu'au lendemain du jeu, au pas suivant ou à un clic sur Gabi en pied.
## Données : guide/gabi_premiers_pas.gd seulement (objectifs, courant, faits).

const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const PremiersPas = preload("res://guide/gabi_premiers_pas.gd")
const GabiPortrait = preload("res://guide/coach_portrait.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const Scene = preload("res://ui/immersive08/gabi_scene_bureau.gd")

const MOTS := {"conseil": "Conseil", "amicaux": "Amicaux", "stage": "Stage", "composition": "XV", "recrutement": "Recrues"}
## Durée de la réaction « FAIT » avant de montrer le pas suivant (secondes).
const REACTION := 3.0
const NOM := "GabiGuidage"

var coach: Control
var liste: Array = []
var courant: Dictionary = {}
var index := -1
## Nom du contrôle montré (vide : rien à montrer sur cet écran) et son cadre à l'écran.
var nom_cible := ""
var cible := Rect2()
var cible_rail := false
## Spot levé par un clic ailleurs ou Échap, jusqu'au pas suivant.
var spot_leve := false
var reaction := 0.0
var zone := Rect2()
var disque := Rect2()
var bulle := Rect2()
var _cle_spot := ""
var _faits := -1
var _relayout := 0.0
var _cadre: Panel
var _portrait: TextureRect
var scene: Control
## Gabi est en grand au Bureau.
var grand := false
## Pas et jour du jeu pour lesquels « Plus tard » a été choisi (le temps de la séance, rien n'est enregistré).
var _remis := ""

## Appelé après chaque rendu (coach_bureau.observer_premiers_pas) : crée le calque au besoin puis le met à jour.
static func maj(coach_: Control) -> void:
	var app: Control = coach_.app
	if not is_instance_valid(app): return
	var calque: Control = app.get_node_or_null(NOM)
	if calque == null:
		calque = load("res://ui/immersive08/gabi_guidage.gd").new()
		calque.name = NOM
		calque.coach = coach_
		app.add_child(calque)
	calque.call_deferred("actualiser")

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 30
	# La fenêtre TRAITEMENT s'ouvre ou se ferme : Gabi se retire ou revient tout de suite, sans attendre _process.
	var app: Control = coach.app if is_instance_valid(coach) else null
	if is_instance_valid(app) and "continue_progress" in app and is_instance_valid(app.continue_progress):
		app.continue_progress.visibility_changed.connect(func() -> void: call_deferred("actualiser"))
	_cadre = Panel.new()
	_cadre.name = "GabiGuidagePortrait"
	_cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var rond := StyleBoxFlat.new()
	rond.bg_color = Charte.VERT_FRANC
	rond.set_corner_radius_all(999)
	rond.anti_aliasing = true
	_cadre.add_theme_stylebox_override("panel", rond)
	add_child(_cadre)
	_portrait = GabiPortrait.new()
	_portrait.name = "GabiGuidageVisage"
	_portrait.framing = "medaillon"
	_cadre.add_child(_portrait)
	scene = Scene.new()
	scene.installer()
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scene.visible = false
	scene.allons_y.connect(_suivre)
	scene.plus_tard.connect(remettre_a_plus_tard)
	add_child(scene)
	get_viewport().size_changed.connect(actualiser)

func _cle_remise() -> String:
	var meta: Dictionary = coach.app.model.get("meta", {})
	var pas: Dictionary = PremiersPas.courant(PremiersPas.objectifs(coach.app.model, coach.profile.data))
	return str(pas.get("cle", "")) + "|" + str(meta.get("calendarToday", ""))

func remis() -> bool:
	return not _remis.is_empty() and _remis == _cle_remise()

func remettre_a_plus_tard() -> void:
	_remis = _cle_remise()
	actualiser()

## Clic sur Gabi en pied après « Plus tard » : il revient.
func reprendre() -> void:
	_remis = ""
	spot_leve = false
	actualiser()

func _suivre() -> void:
	var action: Dictionary = courant.get("action", {})
	if not action.is_empty(): coach._suivre_premier_pas(action)

## Le guide se montre : premiers pas en cours, Gabi activé, pas de direct, de scène obligatoire ni de visite.
func actif() -> bool:
	var app: Control = coach.app
	if not is_instance_valid(app) or coach.profile == null or not bool(coach.profile.data.get("enabled", true)): return false
	if not coach.premiers_pas_visibles() or remis(): return false
	if not app._live().is_empty() or coach.expanded: return false
	if aide_du_courrier_ouverte(): return false
	var vestiaire := app.get_node_or_null("GabiVestiaire")
	if vestiaire != null and not vestiaire.is_queued_for_deletion(): return false
	if "contextual_director" in app and is_instance_valid(app.contextual_director) and app.contextual_director.active(): return false
	# Entretien à l'écran : le menu ne répond pas, le pas attend la fin.
	var entretien := app.find_child("ConversationEchange", true, false) as Control
	if entretien != null and entretien.is_visible_in_tree(): return false
	# Fenêtre TRAITEMENT de Continuer à l'écran : Gabi se retire et revient sur le même pas à sa fermeture.
	if "continue_progress" in app and is_instance_valid(app.continue_progress) and app.continue_progress.visible: return false
	# Une petite fenêtre (liste des pas comprise) ou une boîte de dialogue ouverte : Gabi se retire le temps qu'elle se ferme.
	if PetiteFenetre.ouverte(get_tree()) != null: return false
	for enfant: Node in app.get_children():
		if enfant is Window and (enfant as Window).visible: return false
	return true

## L'explication du courrier (« Messages ») est à l'écran : la flèche vers « Club » attend qu'elle soit fermée,
## deux Gabi ne montrent pas deux boutons à la fois (décision de Léo, 31/12/2026).
func aide_du_courrier_ouverte() -> bool:
	var bulle_aide: Variant = coach.get("_bulle")
	var contenu: Variant = coach.get("_contenu")
	return is_instance_valid(bulle_aide) and (bulle_aide as Control).visible and contenu is Dictionary and contenu.get("genre") == "accueil" and str(contenu.get("route", "")) == "Réception"

func actualiser() -> void:
	if not is_instance_valid(coach): return
	_relayout = 0.0
	visible = actif()
	_figure_bureau()
	if not visible:
		grand = false
		scene.visible = false
		return
	liste = PremiersPas.objectifs(coach.app.model, coach.profile.data)
	courant = PremiersPas.courant(liste)
	index = -1
	for i in liste.size():
		if str(liste[i].cle) == str(courant.get("cle", "")): index = i
	var faits := PremiersPas.faits(liste)
	if _faits >= 0 and faits > _faits:
		reaction = REACTION
	_faits = faits
	# Spot levé (clic ailleurs, Échap) pour ce pas sur cet écran : un nouveau pas ou un autre écran le rallume.
	var ecran := str(courant.get("cle", "")) + "|" + str(coach.app.route)
	if ecran != _cle_spot:
		_cle_spot = ecran
		spot_leve = false
	_disposer()

## Un seul Gabi au Bureau : celui en pied ne revient que lorsque le guide est rangé ou fini.
func _figure_bureau() -> void:
	var figure: Variant = coach.get("_bureau_figure")
	if is_instance_valid(figure): (figure as Control).visible = not coach.premiers_pas_visibles() or remis()

func _rect(noeud: Control) -> Rect2:
	var t := noeud.get_global_transform_with_canvas()
	return Rect2(t * Vector2.ZERO, t.basis_xform(noeud.size))

func _trouver(nom: String) -> Control:
	if nom.is_empty(): return null
	var noeud := coach.app.find_child(nom, true, false) as Control
	return noeud if noeud != null and noeud.is_visible_in_tree() else null

## Cibles du pas sur l'écran ouvert, par ordre de préférence (la première visible gagne) : l'élément qui fait le pas,
## sinon le bouton qui y mène sur cet écran, sinon l'entrée du rail ; vide sur l'écran d'arrivée d'un pas qui se coche
## à l'ouverture (Club, Recrutement). Amicaux et stage se choisissent sur la sous-page « La reprise » de la Préparation :
## là, ce sont leurs options ; sur la Préparation sans sous-page, le lien « La reprise ».
static func noms_de_cible(cle: String, route: String) -> Array:
	match cle:
		"conseil": return [] if route == "Club" else ["Nav_Club"]
		"amicaux", "stage":
			if route == "Bureau": return ["GabiPremiersPasAction"]
			if route == "Préparation": return ["RepriseDecisionOptions_" + cle, "RepriseOnglet_" + cle, "PreparationReprise", "Nav_Bureau"]
			return ["Nav_Bureau"]
		"composition": return ["LineupAutomatic"] if route == "Composition" else ["Nav_Tactique"]
		"recrutement": return [] if route == "Recrutement" else ["Nav_Recrutement"]
	return []

## Première cible visible de la liste (vide : rien à montrer sur cet écran).
func _premiere_cible(noms: Array) -> String:
	for nom: Variant in noms:
		if _trouver(str(nom)) != null: return str(nom)
	return ""

## Cible sous le pli (1280 × 720 surtout) : on fait défiler jusqu'à elle, une fois par pas et par écran (le joueur
## reste libre de défiler ensuite).
var _defile := ""
func _defiler_vers(noeud: Control) -> void:
	# Une page reconstruite (fenêtre redimensionnée, nouveau rendu) est un nouvel écran : nouveau nœud, nouvelle clé.
	var cle := "%s|%d|%s" % [_cle_spot, noeud.get_instance_id(), str(get_viewport_rect().size)]
	if cle == _defile: return
	var r := _rect(noeud)
	if r.size.y < 1.0: return  # pas encore posée : on réessaie au passage suivant
	_defile = cle
	var marge := maxf(8.0, 16.0 * C.density)
	var parent := noeud.get_parent()
	while parent != null and parent != coach.app:
		if parent is ScrollContainer:
			var defilement := parent as ScrollContainer
			var vue := _rect(defilement)
			var delta := 0.0
			if r.end.y > vue.end.y - marge: delta = r.end.y - vue.end.y + marge
			if r.position.y - delta < vue.position.y + marge: delta = r.position.y - vue.position.y - marge
			if absf(delta) >= 1.0:
				var echelle := maxf(.01, defilement.get_global_transform_with_canvas().get_scale().y)
				var avant := defilement.scroll_vertical
				defilement.scroll_vertical += roundi(delta / echelle)
				r.position.y -= (defilement.scroll_vertical - avant) * echelle
		parent = parent.get_parent()

## Partie visible de la cible : coupée par les zones qui défilent autour d'elle (le spot n'entoure rien de caché).
func _visible(noeud: Control) -> Rect2:
	var r := _rect(noeud)
	var parent := noeud.get_parent()
	while parent != null and parent != coach.app and r.size.x > 0.0:
		if parent is ScrollContainer: r = r.intersection(_rect(parent as Control))
		parent = parent.get_parent()
	return r

func _disposer() -> void:
	var k := C.density
	nom_cible = "" if reaction > 0.0 else _premiere_cible(noms_de_cible(str(courant.get("cle", "")), str(coach.app.route)))
	var noeud := _trouver(nom_cible)
	cible_rail = noeud != null and str(noeud.name).begins_with("Nav_")
	if noeud != null and not cible_rail: _defiler_vers(noeud)
	cible = _visible(noeud) if noeud != null else Rect2()
	# Zone de Gabi : le creux du rail entre les entrées et le pied (Carrière, Réglages, Sauvegarder).
	var sections := _trouver("ImmersiveSidebarSections")
	var dock := _trouver("ImmersiveSidebarDock")
	zone = Rect2()
	if sections != null and dock != null:
		var s := _rect(sections)
		var d := _rect(dock)
		zone = Rect2(s.position.x, s.end.y + 10.0 * k, s.size.x, d.position.y - s.end.y - 20.0 * k)
		# Le lecteur de musique (#1939) occupe le bas du creux, juste au-dessus du pied : Gabi s'arrête au-dessus de lui.
		var lecteur := _trouver("LecteurMusique")
		if lecteur != null and lecteur.is_visible_in_tree():
			var l := _rect(lecteur)
			if l.position.y < zone.end.y: zone.size.y = maxf(0.0, l.position.y - 10.0 * k - zone.position.y)
	disque = Rect2()
	bulle = Rect2()
	if zone.size.y >= 90.0 * k and zone.size.x >= 60.0:
		var diametre := clampf(minf(zone.size.x * .52, zone.size.y * .5), 48.0, 150.0 * k + 30.0)
		var h := maxf(40.0, 76.0 * k)
		# Creux court (petit écran, lecteur de musique au-dessus du pied) : le visage rétrécit pour que la bulle reste dans le creux
		# au lieu de recouvrir les entrées du menu.
		diametre = minf(diametre, maxf(32.0, zone.size.y - h - maxf(16.0, 30.0 * k)))
		disque = Rect2(zone.position.x + 22.0 * k, zone.end.y - diametre, diametre, diametre)
		bulle = Rect2(zone.position.x + 16.0 * k, disque.position.y - h - maxf(16.0, 30.0 * k), minf(_largeur_bulle(k, h), zone.size.x - 24.0 * k), h)
	_cadre.visible = disque.size.x > 8.0
	_cadre.position = disque.position
	_cadre.size = disque.size
	_portrait.position = Vector2.ZERO
	_portrait.size = disque.size
	_disposer_scene()
	# Une autre bulle de Gabi (aide de l'écran) ne se pose jamais sur la cible.
	if not grand and cible.size.x > 0.0 and "_bulle" in coach and is_instance_valid(coach._bulle) and coach._bulle.visible and coach._bulle.get_global_rect().intersects(cible): coach.fermer_bulle()
	queue_redraw()

func _disposer_scene() -> void:
	grand = false
	if str(coach.app.route) == "Bureau" and reaction <= 0.0 and cible.size.x > 0.0 and not spot_leve:
		var sections := _trouver("ImmersiveSidebarSections")
		var etats := liste.map(func(o: Dictionary) -> String: return "fait" if o.fait else ("ici" if o.cle == courant.get("cle") else "apres"))
		grand = scene.disposer(str(courant.get("cle", "")), cible, _rect(sections).end.x if sections != null else 0.0, etats)
	scene.visible = grand
	if not grand: return
	_cadre.visible = false
	disque = Rect2()
	bulle = Rect2()
	# La scène est la seule à parler, et ses boutons passent devant l'écran reconstruit.
	if "_bulle" in coach and is_instance_valid(coach._bulle) and coach._bulle.visible: coach._bulle.visible = false
	if get_index() != coach.app.get_child_count() - 1: coach.app.move_child(self, -1)

func spot_visible() -> bool:
	return visible and not spot_leve and cible.size.x > 0.0

## Échap, en dernier recours (main.gd, juste avant le menu de la carrière) : ce qui est ouvert passe d'abord (petite
## fenêtre, boîte, champ de saisie, sous-page) ; ensuite seulement il lève le spot ; l'Échap suivant ouvre le menu.
## Vrai si Échap a servi à lever le spot.
func lever_spot() -> bool:
	# État relu à l'instant (une boîte a pu s'ouvrir depuis le dernier passage de _process).
	if not spot_visible() or not actif(): return false
	if grand: remettre_a_plus_tard()
	else:
		spot_leve = true; queue_redraw()
	return true

## Un clic hors de la cible lève le spot (le clic passe quand même). Échap qui ferme Gabi (sa bulle ouverte ou son
## aide en grand, gérées par coach_bulle) lève le spot du même coup, sans retenir la touche.
func _input(event: InputEvent) -> void:
	if not spot_visible(): return
	if grand:
		if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT] and actif():
			# Dans la bulle ou sur Gabi : à eux. Sur la cible : le clic passe. Ailleurs : « Plus tard », le clic passe.
			if not (scene.bulle.has_point(event.position) or scene.figure.has_point(event.position) or cible.grow(12.0).has_point(event.position)):
				remettre_a_plus_tard()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if coach.expanded or ("_bulle" in coach and is_instance_valid(coach._bulle) and coach._bulle.visible):
			spot_leve = true; queue_redraw()
	elif event is InputEventMouseButton and event.pressed and actif() and not cible.grow(12.0).has_point(event.position):
		spot_leve = true; queue_redraw()

func _largeur_bulle(k: float, h: float) -> float:
	var police := maxi(C.plancher + 2, C.px(30))
	var mot := "FAIT" if reaction > 0.0 else str(MOTS.get(courant.get("cle", ""), ""))
	return h * .7 + 12.0 * k + C.BOLD.get_string_size(mot, HORIZONTAL_ALIGNMENT_LEFT, -1, police).x + 26.0 * k + h * .4

func _process(delta: float) -> void:
	# Coach détruit (fermeture du jeu) : le calque n'a plus rien à montrer.
	if not is_instance_valid(coach): return
	if reaction > 0.0:
		reaction -= delta
		if reaction <= 0.0: reaction = 0.0; actualiser(); return
	_relayout -= delta
	if _relayout <= 0.0:
		_relayout = .3
		if visible != actif(): actualiser()
		elif visible: _disposer()

func _draw() -> void:
	if liste.is_empty(): return
	var k := C.density
	if grand:
		_dessiner_cible()
		return
	if spot_visible(): _dessiner_spot(k)
	if disque.size.x > 0.0: draw_circle(disque.get_center(), disque.size.x / 2.0 + maxf(2.0, 4.0 * k), Charte.MORAL if reaction <= 0.0 else Charte.CONDITION, true, -1.0, true)
	if bulle.size.x > 0.0: _dessiner_bulle(k)
	if spot_visible(): _dessiner_fleche(k)

func _contour(r: Rect2, rayon: float, couleur: Color, epaisseur: float) -> void:
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.set_border_width_all(roundi(epaisseur))
	style.border_color = couleur
	style.set_corner_radius_all(roundi(rayon))
	style.anti_aliasing = true
	draw_style_box(style, r)

## Scène au Bureau : voile franc, cible entourée de doré.
func _dessiner_cible() -> void:
	var s := size.y / 1080.0
	var trou := cible.grow(8.0 * s)
	_voile(trou, Color(0, 0, 0, .58))
	var rayon := trou.size.y / 2.0
	_contour(trou.grow(8.0 * s), rayon + 8.0 * s, Color(Charte.DORE, .35), maxf(3.0, 8.0 * s))
	_contour(trou, rayon, Charte.DORE, maxf(2.0, 4.0 * s))

func _voile(trou: Rect2, couleur: Color) -> void:
	var s := size
	draw_rect(Rect2(0, 0, s.x, trou.position.y), couleur)
	draw_rect(Rect2(0, trou.end.y, s.x, s.y - trou.end.y), couleur)
	draw_rect(Rect2(0, trou.position.y, trou.position.x, trou.size.y), couleur)
	draw_rect(Rect2(trou.end.x, trou.position.y, s.x - trou.end.x, trou.size.y), couleur)

## La cible est entourée, sans voile : le reste de l'écran garde ses couleurs.
func _dessiner_spot(k: float) -> void:
	var trou := cible.grow(maxf(6.0, 12.0 * k))
	_contour(trou, trou.size.y / 2.0 if cible_rail else maxf(8.0, 14.0 * k), Color(Charte.CREME, .85), maxf(2.0, 3.0 * k))

## Flèche courte, posée à côté de la cible : à sa droite pour une entrée du menu, sinon dessous (dessus en bas d'écran).
## Rien ne traverse l'écran.
func fleche() -> PackedVector2Array:
	var k := C.density
	var trou := cible.grow(maxf(6.0, 12.0 * k) + maxf(3.0, 5.0 * k))
	var longueur := maxf(34.0, 80.0 * k)
	var arrivee := Vector2(trou.get_center().x, trou.end.y)
	var sens := Vector2.DOWN
	if cible_rail:
		# Au menu, la flèche tient dans la ligne, à droite du mot : elle ne mord pas sur la page.
		longueur = maxf(24.0, 40.0 * k)
		arrivee = Vector2(cible.end.x - longueur - maxf(6.0, 8.0 * k), cible.get_center().y)
		sens = Vector2.RIGHT
	elif arrivee.y + longueur > size.y:
		arrivee.y = trou.position.y
		sens = Vector2.UP
	return PackedVector2Array([arrivee + sens * longueur, arrivee])

func _dessiner_fleche(k: float) -> void:
	var points := fleche()
	var arrivee := points[1]
	var dir := (arrivee - points[0]).normalized()
	var pointe := maxf(12.0, 24.0 * k)
	var epaisseur := maxf(3.0, 6.0 * k)
	draw_line(points[0], arrivee - dir * pointe * .5, Color(0, 0, 0, .5), epaisseur + 3.0, true)
	draw_line(points[0], arrivee - dir * pointe * .5, Charte.CREME, epaisseur, true)
	draw_colored_polygon(PackedVector2Array([arrivee, arrivee - dir * pointe + dir.orthogonal() * pointe * .6, arrivee - dir * pointe - dir.orthogonal() * pointe * .6]), Charte.CREME)

## Bout de la queue : à hauteur de la bouche de Gabi (le disque du guide), juste à droite de son visage.
func bout_de_queue(k: float) -> Vector2:
	return Vector2(disque.end.x + maxf(6.0, 10.0 * k), disque.position.y + _portrait.au_coin_de_la_bouche(1.0).y)

## Bulle de BD : coins ronds, une seule queue (vers la bouche de Gabi, en dessous), ombre de la charte ; numéro du pas + un mot,
## ou ✓ FAIT pendant la réaction.
func _dessiner_bulle(k: float) -> void:
	var r := bulle
	var rayon := r.size.y * .42
	var base_l := .36 * r.size.y
	var pointe := bout_de_queue(k)
	var x := clampf(pointe.x + 8.0 * k, r.position.x + rayon + base_l / 2.0, r.end.x - rayon - base_l / 2.0)
	var queue := PackedVector2Array([Vector2(x - base_l / 2.0, r.end.y - 4.0), pointe, Vector2(x + base_l / 2.0, r.end.y - 4.0)])
	var forme: PackedVector2Array = Geometry2D.merge_polygons(_rectangle_rond(r, rayon), queue)[0]
	for i in 3:
		var ombre := Geometry2D.offset_polygon(forme, 1.5 + i * 1.5 * maxf(k, .6))
		if not ombre.is_empty(): draw_colored_polygon(ombre[0], Color(0, 0, 0, .16))
	draw_colored_polygon(forme, Charte.CREME)
	var fait := reaction > 0.0
	var police := maxi(C.plancher + 2, C.px(30))
	var d := r.size.y * .62
	var c := Vector2(r.position.x + r.size.y * .2 + d / 2.0, r.get_center().y)
	draw_circle(c, d / 2.0, Charte.CONDITION if fait else Charte.MORAL, true, -1.0, true)
	if fait: _coche(c, d * .5, Charte.PANNEAU, maxf(2.0, 5.0 * k))
	else: _texte_centre(c, str(index + 1), police, Charte.CREME)
	var mot := "FAIT" if fait else str(MOTS.get(courant.get("cle", ""), ""))
	draw_string(C.BOLD, Vector2(c.x + d / 2.0 + 12.0 * k, _ligne_de_base(c.y, police)), mot, HORIZONTAL_ALIGNMENT_LEFT, -1, police, Color("2f7a3a") if fait else Charte.ENCRE)

## Coche dessinée (pas de glyphe : la police de titres n'en a pas).
func _coche(c: Vector2, l: float, couleur: Color, epaisseur: float) -> void:
	draw_polyline(PackedVector2Array([c + Vector2(-l * .5, 0), c + Vector2(-l * .12, l * .38), c + Vector2(l * .55, -l * .4)]), couleur, epaisseur, true)

func _rectangle_rond(r: Rect2, rayon: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var coins := [[r.position + Vector2(rayon, rayon), PI], [Vector2(r.end.x - rayon, r.position.y + rayon), PI * 1.5], [r.end - Vector2(rayon, rayon), 0.0], [Vector2(r.position.x + rayon, r.end.y - rayon), PI * .5]]
	for coin: Array in coins:
		for i in 9:
			var a: float = coin[1] + PI * .5 * i / 8.0
			points.append(coin[0] + Vector2(cos(a), sin(a)) * rayon)
	return points

func _ligne_de_base(y: float, police: int) -> float:
	return y + C.BOLD.get_ascent(police) / 2.0 - C.BOLD.get_descent(police) / 2.0

func _texte_centre(c: Vector2, texte: String, police: int, couleur: Color) -> void:
	var w := C.BOLD.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, police).x
	draw_string(C.BOLD, Vector2(c.x - w / 2.0, _ligne_de_base(c.y, police)), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, police, couleur)
