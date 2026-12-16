extends Control
## Curseur dessiné (filtres de la Base des joueurs, recherche du recruteur) : une poignée, ou deux pour une fourchette.
## Souris : cliquer ou tirer. Clavier : gauche / droite bougent la poignée de droite, Maj + gauche / droite celle de
## gauche. `change` part au relâchement et à chaque touche ; `glisse` pendant qu'on tire.
signal change(bas: float, haut: float)
signal glisse(bas: float, haut: float)

const Charte = preload("res://ui/charte.gd")

var mini := 0.0
var maxi_ := 100.0
var pas := 1.0
var bas := 0.0
var haut := 100.0
var double := false
var _tire := -1

func regler(minimum: float, maximum: float, saut: float, valeur_haute: float, valeur_basse: float = NAN) -> void:
	mini = minimum
	maxi_ = maximum
	pas = saut
	double = not is_nan(valeur_basse)
	bas = clampf(valeur_basse, mini, maxi_) if double else mini
	haut = clampf(valeur_haute, bas, maxi_)
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	queue_redraw()

func _rayon() -> float:
	return maxf(6.0, size.y * .28)

func _x(v: float) -> float:
	var r := _rayon()
	return r + (size.x - 2.0 * r) * (v - mini) / maxf(1.0, maxi_ - mini)

func _valeur(x: float) -> float:
	var r := _rayon()
	var v := mini + (x - r) / maxf(1.0, size.x - 2.0 * r) * (maxi_ - mini)
	return clampf(mini + roundf((v - mini) / pas) * pas, mini, maxi_)

func _draw() -> void:
	var y := size.y / 2.0
	var trait_ := maxf(3.0, size.y * .1)
	draw_line(Vector2(_x(mini), y), Vector2(_x(maxi_), y), Charte.PANNEAU_3, trait_, true)
	draw_line(Vector2(_x(bas), y), Vector2(_x(haut), y), Charte.IVOIRE, trait_, true)
	if double: draw_circle(Vector2(_x(bas), y), _rayon(), Charte.IVOIRE, true, -1.0, true)
	draw_circle(Vector2(_x(haut), y), _rayon(), Charte.IVOIRE, true, -1.0, true)
	if has_focus(): draw_arc(Vector2(_x(haut), y), _rayon() + 3.0, 0, TAU, 32, Charte.IVOIRE, 2.0, true)

func _poser(poignee: int, v: float) -> void:
	if poignee == 0: bas = minf(v, haut)
	else: haut = maxf(v, bas)
	queue_redraw()
	glisse.emit(bas, haut)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			grab_focus()
			_tire = 0 if double and absf(event.position.x - _x(bas)) < absf(event.position.x - _x(haut)) else 1
			_poser(_tire, _valeur(event.position.x))
		elif _tire >= 0:
			_tire = -1
			change.emit(bas, haut)
		accept_event()
	elif event is InputEventMouseMotion and _tire >= 0:
		_poser(_tire, _valeur(event.position.x))
		accept_event()
	elif event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_right", true):
		var sens := 1.0 if event.is_action_pressed("ui_right", true) else -1.0
		var poignee := 0 if double and event is InputEventKey and event.shift_pressed else 1
		_poser(poignee, clampf((bas if poignee == 0 else haut) + sens * pas, mini, maxi_))
		accept_event()
		change.emit(bas, haut)

func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_FOCUS_ENTER or quoi == NOTIFICATION_FOCUS_EXIT or quoi == NOTIFICATION_RESIZED: queue_redraw()
