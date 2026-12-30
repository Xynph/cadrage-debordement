extends Control
## Signe « Gabi a un conseil » (choix de Léo du 30/12/2026) : petite bulle crème à trois points encre, posée près de sa tête
## sur le médaillon. Montré ou caché par coach_socle.gd (`_maj_signe`) ; le clic remonte à la zone de Gabi, qui ouvre le mot.
## Les points font une courte vague puis se reposent ; immobiles si les animations sont réduites.

const Charte = preload("res://ui/charte.gd")
## Une vague toutes les CYCLE secondes : chaque point monte puis redescend en SAUT secondes, DECALAGE après le précédent.
const CYCLE := 3.2
const SAUT := 0.45
const DECALAGE := 0.16
## Part de la hauteur prise par le corps ; le reste est la queue, tournée vers la tête.
const CORPS := 0.78

var reduced_motion := false:
	set(value):
		if value == reduced_motion: return
		reduced_motion = value
		_temps = 0.0
		_regler()
var _temps := 0.0

func _init() -> void:
	name = "GabiSigne"
	# Laisse passer vers la zone de Gabi : même clic, même survol, même infobulle.
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_NONE
	visible = false
	visibility_changed.connect(func() -> void: _temps = 0.0; _regler())
	resized.connect(queue_redraw)

func _ready() -> void:
	_regler()

func _regler() -> void:
	set_process(not reduced_motion and is_visible_in_tree())
	queue_redraw()

func _process(delta: float) -> void:
	var bougeait := _en_vague()
	_temps = fmod(_temps + delta, CYCLE)
	# Au repos entre deux vagues, rien n'est redessiné.
	if bougeait or _en_vague(): queue_redraw()

func _en_vague() -> bool:
	return _temps < SAUT + DECALAGE * 2.0

## Montée du point i (0 au repos, 1 en haut).
func saut(i: int) -> float:
	if reduced_motion: return 0.0
	return sin(clampf((_temps - i * DECALAGE) / SAUT, 0.0, 1.0) * PI)

func _draw() -> void:
	var corps := Vector2(size.x, size.y * CORPS)
	# Liseré sombre de la barre : la bulle se détache du visage et du cadre doré.
	_bulle(corps, maxf(1.0, size.y * 0.07), Charte.PANNEAU)
	_bulle(corps, 0.0, Charte.PAPIER)
	var rayon := corps.y * 0.12
	for i in 3:
		draw_circle(Vector2(corps.x * (0.27 + 0.23 * i), corps.y * (0.54 - 0.14 * saut(i))), rayon, Charte.ENCRE, true, -1.0, true)

func _bulle(corps: Vector2, marge: float, couleur: Color) -> void:
	var fond := StyleBoxFlat.new()
	fond.bg_color = couleur
	fond.set_corner_radius_all(ceili(corps.y * 0.5 + marge))
	fond.anti_aliasing = true
	draw_style_box(fond, Rect2(Vector2.ZERO, corps).grow(marge))
	draw_colored_polygon(PackedVector2Array([
		Vector2(corps.x * 0.56 - marge, corps.y * 0.86), Vector2(corps.x * 0.90 + marge, corps.y * 0.70),
		Vector2(corps.x * 0.96 + marge, size.y + marge * 0.5)]), couleur)
