extends RefCounted
## « Continuer » (ou ACTION À FAIRE) pressé alors que la décision attendue est DÉJÀ à l'écran (courrier ouvert avec ses réponses,
## « La reprise » ouverte sur son choix) : rien de neuf à ouvrir, donc le bloc de la décision s'allume brièvement. Aucun texte,
## aucun son, aucun focus (Espace répondrait à la place du manager) ; les clics passent au travers.
## Variantes (choix de Léo, captures dans prompts/NUIT-20261211/choix/continuer-signe/) : "cadre" (retenue, la plus sobre :
## cadre doré qui s'allume deux fois puis s'éteint, 1,3 s), "voile" (voile doré léger), "trait" (barre dorée sur le bord gauche).
## Mouvement réduit : le signe reste fixe 1,3 s, sans clignoter.

const Charte = preload("res://ui/charte.gd")
const Entree = preload("res://ui/entree_page.gd")
const NOM := "SigneDecision"
const DUREE := 1.3

static var variante := "cadre"

## Pose le signe sur le premier nœud nommé `motif` (motif de find_child) une fois l'écran rebâti (au plus une demi-seconde).
static func signaler_plus_tard(app: Control, motif: String) -> void:
	_quand_pret.call_deferred(app, motif, 30)

static func _quand_pret(app: Control, motif: String, essais: int) -> void:
	if not is_instance_valid(app) or not app.is_inside_tree(): return
	var cible := _visible(app, motif)
	if cible == null:
		if essais > 0: app.get_tree().process_frame.connect(_quand_pret.bind(app, motif, essais - 1), CONNECT_ONE_SHOT)
		return
	signaler(app, cible, motif)

static func _visible(app: Control, motif: String) -> Control:
	for noeud: Node in app.find_children(motif, "Control", true, false):
		var c := noeud as Control
		if c.is_visible_in_tree() and not c.is_queued_for_deletion(): return c
	return null

## Allume le signe sur `cible` (ramenée dans la vue si elle défile). Rend le signe posé. Le signe est posé sur l'application,
## pas dans l'écran : si l'écran se rebâtit pendant le signe, il retrouve le nouveau bloc par `motif`.
static func signaler(app: Control, cible: Control, motif: String = "") -> Control:
	var ancien := app.get_node_or_null(NOM)
	if ancien != null:
		app.remove_child(ancien)
		ancien.queue_free()
	var parent := cible.get_parent()
	while parent != null and not parent is ScrollContainer: parent = parent.get_parent()
	if parent != null: (parent as ScrollContainer).ensure_control_visible(cible)
	var signe := Signe.new()
	signe.name = NOM
	signe.app = app
	signe.cible = cible
	signe.motif = motif
	signe.variante = variante
	app.add_child(signe)
	if Entree.mouvement_reduit(app):
		signe.get_tree().create_timer(DUREE).timeout.connect(signe.queue_free)
		return signe
	signe.modulate.a = 0.0
	var t := signe.create_tween()
	t.tween_property(signe, "modulate:a", 1.0, 0.12)
	t.tween_property(signe, "modulate:a", 0.25, 0.22).set_trans(Tween.TRANS_SINE)
	t.tween_property(signe, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE)
	t.tween_interval(0.36)
	t.tween_property(signe, "modulate:a", 0.0, 0.38).set_trans(Tween.TRANS_SINE)
	t.tween_callback(signe.queue_free)
	return signe


## Calque posé au-dessus de tout (top_level, enfant de l'application), qui suit la place et l'échelle du bloc.
class Signe extends Control:
	var app: Control
	var cible: Control
	var motif := ""
	var variante := "cadre"

	func _ready() -> void:
		top_level = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		focus_mode = Control.FOCUS_NONE
		_suivre()

	func _process(_delta: float) -> void:
		_suivre()

	func _suivre() -> void:
		if not is_instance_valid(cible) or cible.is_queued_for_deletion() or not cible.is_visible_in_tree():
			cible = _retrouver()
			if cible == null:
				queue_free()
				return
		var t := cible.get_global_transform()
		global_position = t.origin
		scale = t.get_scale()
		if size != cible.size:
			size = cible.size
			queue_redraw()

	func _retrouver() -> Control:
		if motif.is_empty() or not is_instance_valid(app): return null
		for noeud: Node in app.find_children(motif, "Control", true, false):
			var c := noeud as Control
			if c != self and c.is_visible_in_tree() and not c.is_queued_for_deletion(): return c
		return null

	func _draw() -> void:
		# Un peu au-delà du bloc (jamais sur son texte), coins arrondis ; épaisseurs en pixels de l'écran, quelle que soit l'échelle.
		var e := 1.0 / maxf(0.01, scale.x)
		var r := Rect2(Vector2.ZERO, size).grow(6.0 * e)
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(int(round(12.0 * e)))
		style.anti_aliasing = true
		match variante:
			"voile":
				style.bg_color = Color(Charte.DORE, 0.14)
				style.border_color = Color(Charte.DORE, 0.8)
				style.set_border_width_all(maxi(1, int(round(2.0 * e))))
				draw_style_box(style, r)
			"trait":
				draw_rect(Rect2(r.position.x, r.position.y, 6.0 * e, r.size.y), Charte.DORE)
			_:
				style.bg_color = Color(Charte.DORE, 0.0)
				style.border_color = Charte.DORE
				style.set_border_width_all(maxi(1, int(round(3.0 * e))))
				draw_style_box(style, r)
