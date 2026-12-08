extends Control
## Causerie, « les joueurs en cercle » (maquette B) : le sol du vestiaire, les quinze en rond (avants en haut,
## arrières en bas) et le manager au centre. Ce morceau ne fait que la géométrie et le dessin ; les visages et les
## commandes sont posés par locker_view.gd.
const Charte = preload("res://ui/charte.gd")

## Anneau d'un visage : la condition (arc proportionnel) avant la parole, la réaction (anneau plein) après.
class Anneau extends Control:
	var couleur := Color.TRANSPARENT
	var part := 0.0
	var epais := 4.0
	func _draw() -> void:
		var centre := size / 2.0
		var rayon := minf(size.x, size.y) / 2.0
		draw_circle(centre, rayon, Color("0b1517"), true, -1.0, true)
		draw_arc(centre, rayon - epais / 2.0, 0.0, TAU, 64, Color(Color("f2ecdc"), .12), epais, true)
		if part > 0.0: draw_arc(centre, rayon - epais / 2.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(part, 0.0, 1.0), 64, couleur, epais, true)

## Numéro de maillot → bouton du joueur (méta « poser » : place ses morceaux pour un visage de diamètre donné).
var joueurs := {}
var centre: Control
var echelle := 1.0
var _g: Dictionary = {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(placer)
	placer.call_deferred()

## Places du cercle pour une zone donnée : le plus grand visage pour lequel aucun joueur n'en recouvre un autre.
## `larges` (numéro → largeur du nom) : un long patronyme élargit sa place, le cercle s'étire alors en largeur
## avant que les visages ne rapetissent.
static func geometrie(zone: Vector2, s: float, larges: Dictionary = {}) -> Dictionary:
	var nom_h := maxi(26, roundi(30.0 * s))
	var resultat := {}
	var d := roundi(78.0 * s)
	while d >= 28:
		var w := float(maxi(d + 14, maxi(78, roundi(116.0 * s))))
		var plus_large := w
		for n: int in larges: plus_large = maxf(plus_large, float(larges[n]))
		var h := float(d + nom_h)
		var haut := 7.0
		var ry := maxf(10.0, (zone.y - haut - h) / 1.98)
		var milieu := Vector2(zone.x / 2.0, haut + .98 * ry + d / 2.0)
		var libre := false
		for etirement: float in ([1.45, 1.7, 1.95, 2.2] if plus_large > w else [1.45]):
			var rx := maxf(10.0, minf((zone.x - plus_large) / 2.0 - 2.0, ry * etirement))
			var places := {}
			for n in range(1, 16):
				var angle := deg_to_rad(190.0 + (n - 1) * 160.0 / 7.0 if n <= 8 else 170.0 - (n - 9) * 160.0 / 6.0)
				var point := milieu + Vector2(rx * cos(angle), ry * sin(angle))
				var large := maxf(w, float(larges.get(n, 0.0)))
				places[n] = Rect2(roundf(point.x - large / 2.0), roundf(point.y - d / 2.0), large, h)
			resultat = {"d": d, "nom_h": nom_h, "milieu": milieu, "rx": rx, "ry": ry, "places": places}
			libre = true
			for a in range(1, 16):
				for b in range(a + 1, 16):
					if (places[a] as Rect2).intersects((places[b] as Rect2).grow(-1)): libre = false
			if libre: break
		if libre: break
		d -= 1
	return resultat

func placer() -> void:
	if size.x < 10.0 or size.y < 10.0: return
	var larges := {}
	for n: int in joueurs:
		if is_instance_valid(joueurs[n]): larges[n] = joueurs[n].get_meta("large", 0.0)
	_g = geometrie(size, echelle, larges)
	for n: int in joueurs:
		var node: Control = joueurs[n]
		if not is_instance_valid(node) or not _g.places.has(n): continue
		var place: Rect2 = _g.places[n]
		node.position = place.position
		node.size = place.size
		(node.get_meta("poser") as Callable).call(float(_g.d), place.size.x, float(_g.nom_h))
	placer_centre()
	queue_redraw()

func placer_centre() -> void:
	if not is_instance_valid(centre) or _g.is_empty(): return
	centre.size = centre.get_combined_minimum_size()
	centre.position = ((_g.milieu as Vector2) - centre.size / 2.0).round()

func _draw() -> void:
	if _g.is_empty(): return
	var milieu: Vector2 = _g.milieu
	var rx: float = _g.rx
	var ry: float = _g.ry
	for i in 8:
		var k := 1.28 - i * .13
		var points := PackedVector2Array()
		for p in 72:
			var angle := TAU * p / 72.0
			points.append(milieu + Vector2(rx * k * cos(angle), ry * k * sin(angle)))
		draw_colored_polygon(points, Color(Charte.VERT_FRANC, .05))
	for p in 120:
		if p % 2 == 1: continue
		var a := TAU * p / 120.0
		var b := TAU * (p + 1) / 120.0
		draw_line(milieu + Vector2(rx * cos(a), ry * sin(a)), milieu + Vector2(rx * cos(b), ry * sin(b)), Color(Charte.CREME, .12), maxf(1.0, 2.0 * echelle), true)
