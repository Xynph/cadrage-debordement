extends Node
## Transitions de l'Effectif (29/12/2026) : les jauges du panneau GROUPE se remplissent à l'arrivée, puis vont de
## l'ancienne valeur à la nouvelle. Le menu « Filtres & tri » s'ouvre par le composant commun des fenêtres
## (ui/fenetre_douce.gd). Le changement d'onglet reste net : sa transition viendra plus tard.
## Jamais bloquant : la page est posée et cliquable d'emblée, seul le dessin bouge ; un clic, la molette ou une touche
## amène tout à l'état final et agit normalement. « Mouvement réduit » : rien ne bouge. Ni son, ni effet au survol.
const EntreePage = preload("res://ui/entree_page.gd")

const JAUGE := 0.22
const MENU := 0.16
const META_VUE := &"effectif_mouvement_vue"

## Suites et captures lancées avec --script : page posée d'emblée, sauf demande.
static var forcer := false

var duree := JAUGE
var appliquer: Callable
## Attend ce feu vert (au plus 0,6 s) : la jauge part quand son panneau est visible.
var pret: Callable
var _attente := 0.0
var _temps := 0.0
var _images := 0

static func actif(app: Node) -> bool:
	return not EntreePage.mouvement_reduit(app) and (forcer or not EntreePage.sous_script())

## Appelé une fois la page construite, avant son entrée dans l'arbre et avant EntreePage.animer.
static func poser(page: Control, app: Control) -> void:
	var avant: Dictionary = app.get_meta(META_VUE, {})
	var arrivee := str(app.get_meta(EntreePage.META_ROUTE, "")) != "Effectif"
	var jauges: Dictionary = avant.get("jauges", {}).duplicate()
	var anime := actif(app)
	for barre: Control in page.find_children("PanneauJaugeRemplie_*", "Control", true, false):
		var cle := str(barre.name)
		var ancienne := 0.0 if arrivee else float(jauges.get(cle, barre.size.x))
		jauges[cle] = barre.size.x
		if anime and not is_equal_approx(ancienne, barre.size.x): _jauge(page, barre, ancienne)
	app.set_meta(META_VUE, {"jauges": jauges})

static func _lancer(page: Control, nom: String, temps: float, action: Callable, feu := Callable()) -> void:
	var m: Node = load("res://ui/immersive08/mouvement_effectif.gd").new()
	m.name = nom
	m.duree = temps
	m.appliquer = action
	m.pret = feu
	action.call(0.0)
	page.add_child(m)

static func _jauge(page: Control, barre: Control, depart: float) -> void:
	var fin := barre.size.x
	var panneau := barre.get_parent() as Control
	_lancer(page, "MouvementJauge_" + str(barre.name).get_slice("_", 1), JAUGE,
		func(t: float): if is_instance_valid(barre): barre.size.x = lerpf(maxf(depart, minf(barre.size.y, fin)), fin, t),
		func() -> bool: return not is_instance_valid(panneau) or panneau.modulate.a >= .5)

## Ouverture en fondu du menu « Filtres & tri » ; il se ferme net, comme avant. Le fond devient opaque d'abord, les lignes
## suivent : jamais de texte du tableau visible à travers.
static func menu(app: Control, liste: PopupMenu) -> void:
	if not actif(app): return
	var fonds: Array[CanvasItem] = []
	var lignes: Array[CanvasItem] = []
	for n in liste.get_children(true):
		if not n is CanvasItem: continue
		fonds.append(n)
		for m in n.get_children(true): if m is CanvasItem: lignes.append(m)
	preload("res://ui/fenetre_douce.gd").entrer(liste, func(visible: float):
		for f in fonds: if is_instance_valid(f): f.modulate.a = minf(1.0, 3.0 * visible)
		for l in lignes: if is_instance_valid(l): l.modulate.a = visible, MENU)

func _process(delta: float) -> void:
	# Les deux premiers temps portent la construction et le premier dessin de la page : comptés, ils avaleraient le mouvement.
	if _images < 2:
		_images += 1
		return
	if _temps == 0.0 and pret.is_valid() and _attente < .6 and not pret.call():
		_attente += delta
		return
	_temps += delta
	if _temps >= duree: terminer()
	else: appliquer.call(1.0 - pow(1.0 - _temps / duree, 3.0))

func terminer() -> void:
	set_process(false)
	set_process_input(false)
	appliquer.call(1.0)
	queue_free()

## Sans consommer l'événement : le clic agit aussi.
func _input(evenement: InputEvent) -> void:
	if (evenement is InputEventMouseButton or evenement is InputEventKey) and evenement.is_pressed(): terminer()
