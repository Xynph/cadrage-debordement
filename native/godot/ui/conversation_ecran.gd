extends Control
## Calque plein écran de la conversation (conversation_panneau.gd) : suit le modèle du moteur à chaque image et AVALE la
## souris et le clavier, puisque l'entretien est une scène obligatoire (aucun raccourci, aucune navigation, pas de menu
## pause) ; seuls Tab, flèches, Entrée et Espace restent pour les pilules et le bouton. Échap ferme, mais seulement une
## fois l'entretien fini. Ajouté en dernier enfant de la coque : il reçoit les touches avant ses gestionnaires.
const Panneau = "res://ui/conversation_panneau.gd"
var app: Control
var signature := ""
const CHIFFRES := [KEY_1, KEY_2, KEY_3, KEY_4]
const CHIFFRES_PAVE := [KEY_KP_1, KEY_KP_2, KEY_KP_3, KEY_KP_4]
const LIBRES := [KEY_TAB, KEY_BACKTAB, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 100
	# Espace passe aux pilules (LIBRES) : sans cela, il atteignait « Continuer » resté ciblé derrière le panneau.
	preload("res://ui/petite_fenetre.gd").rendre_muet(self)

func _process(_delta: float) -> void:
	if is_instance_valid(app): load(Panneau).surveiller(self)

func _input(event: InputEvent) -> void:
	var touche := event as InputEventKey
	if touche == null or not touche.pressed: return
	var fenetre := get_viewport()  # avant la fermeture : le calque quitte l'arbre
	var code: int = touche.keycode if touche.keycode != 0 else touche.physical_keycode
	if code == KEY_ESCAPE:
		var c: Dictionary = load(Panneau).actuelle(app)
		if bool(c.get("fini", false)): load(Panneau).fermer(app)
		fenetre.set_input_as_handled()
	elif not touche.echo and not touche.ctrl_pressed and not touche.alt_pressed and (code in CHIFFRES or code in CHIFFRES_PAVE):
		# 1 à 4 : la réponse de ce rang, comme un clic (le fil, maquette A).
		load(Panneau).choisir(app, (CHIFFRES.find(code) if code in CHIFFRES else CHIFFRES_PAVE.find(code)) + 1)
		fenetre.set_input_as_handled()
	elif not (code in LIBRES) or touche.ctrl_pressed or touche.alt_pressed:
		fenetre.set_input_as_handled()

func _unhandled_key_input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
