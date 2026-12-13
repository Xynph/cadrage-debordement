extends RefCounted
## Petite carte accrochée à un contrôle (écusson → mini-carte club, chiffre → mini-courbe).
## Léo, 08/12/2026 : plus RIEN ne s'ouvre au survol. `lier` garde le branchement (méta) ; seul un appel explicite à
## `montrer` affiche la carte.
const C = preload("res://ui/immersive08/components.gd")
const NOM := "BulleSurvol"
const MARGE := 8.0

## Branche une bulle sur un contrôle. `fabrique` (sans argument) renvoie le Control de la bulle, construit à
## l'apparition (données lues à ce moment-là). L'info-bulle système est retirée : la bulle la remplace.
static func lier(controle: Control, cle: String, fabrique: Callable) -> void:
	if not is_instance_valid(controle) or not fabrique.is_valid(): return
	controle.tooltip_text = ""
	controle.set_meta("bulle_survol", cle)
	controle.set_meta("bulle_fabrique", fabrique)
	if controle.mouse_filter == Control.MOUSE_FILTER_IGNORE: controle.mouse_filter = Control.MOUSE_FILTER_PASS

## Contrôle plein écran qui porte l'interface (enfant direct de la racine) : la bulle y est ajoutée.
static func hote(controle: Node) -> Control:
	var n := controle
	while n != null and n.get_parent() != null and not n.get_parent() is Window: n = n.get_parent()
	return n as Control

static func actuelle(controle: Node) -> Control:
	var h := hote(controle) if is_instance_valid(controle) else null
	var bulle := h.get_node_or_null(NOM) as Control if h != null else null
	return bulle if bulle != null and not bulle.is_queued_for_deletion() else null

static func cacher(controle: Node) -> void:
	var bulle := actuelle(controle)
	if bulle == null: return
	bulle.hide()
	bulle.name = NOM + "Fermee"
	bulle.queue_free()

## Montre la bulle de `ancre` (appel explicite seulement).
static func montrer(ancre: Control) -> Control:
	cacher(ancre)
	if not is_instance_valid(ancre) or not ancre.is_inside_tree() or not ancre.has_meta("bulle_fabrique"): return null
	var fabrique: Callable = ancre.get_meta("bulle_fabrique")
	if not fabrique.is_valid(): return null
	var bulle: Variant = fabrique.call()
	if not bulle is Control: return null
	var h := hote(ancre)
	(bulle as Control).name = NOM
	(bulle as Control).set_meta("ancre", ancre)
	h.add_child(bulle)
	for n: Node in [bulle] + (bulle as Control).find_children("*", "Control", true, false): (n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	placer(bulle, ancre, h.get_viewport_rect().size)
	# L'info-bulle système d'un parent (ligne du classement…) masquerait la bulle : retirée le temps du survol.
	var n: Node = ancre.get_parent()
	while n != null and n != h:
		if n is Control and not (n as Control).tooltip_text.is_empty():
			n.set_meta("bulle_infobulle", (n as Control).tooltip_text)
			(n as Control).tooltip_text = ""
			# Référence faible : le parent peut être détruit avant la bulle (« Lambda capture was freed » sinon).
			var parent_faible: WeakRef = weakref(n)
			bulle.tree_exiting.connect(func():
				var parent_vivant := parent_faible.get_ref() as Control
				if parent_vivant != null: parent_vivant.tooltip_text = str(parent_vivant.get_meta("bulle_infobulle", "")))
		n = n.get_parent()
	return bulle

## Sous l'ancre (au-dessus s'il manque la place), alignée sur son bord gauche ; toujours entière dans l'écran.
static func placer(bulle: Control, ancre: Control, ecran: Vector2) -> void:
	bulle.size = bulle.custom_minimum_size
	var t := ancre.get_global_transform_with_canvas()
	var zone := Rect2(t.origin, ancre.size * t.get_scale())
	var taille := bulle.size
	var ecart := maxf(6.0, C.px(10))
	var y := zone.end.y + ecart
	if y + taille.y > ecran.y - MARGE: y = zone.position.y - taille.y - ecart
	var x := zone.position.x
	bulle.position = Vector2(clampf(x, MARGE, maxf(MARGE, ecran.x - taille.x - MARGE)), clampf(y, MARGE, maxf(MARGE, ecran.y - taille.y - MARGE)))
