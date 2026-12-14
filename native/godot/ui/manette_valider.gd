extends RefCounted
# Manette : A valide comme Entrée, B revient comme Échap. Un appui = un événement clavier (pas de répétition),
# envoyé une seule fois par l'appui réel ; la croix directionnelle reste gérée par le moteur (ui_up/down/left/right).
const BOUTONS := {JOY_BUTTON_A: KEY_ENTER, JOY_BUTTON_B: KEY_ESCAPE}

## Les fenêtres de dialogue, menus et listes sont intégrées à la fenêtre racine, qui reçoit tous les événements : on
## écoute seulement `window_input` de la racine (une seconde écoute dans un dialogue doublerait l'Entrée).
static func installer(arbre: SceneTree) -> void:
	if not arbre.root.window_input.is_connected(traduire): arbre.root.window_input.connect(traduire)
	# Le focus à la croix et au stick (manette_focus.gd) s'écoute après la traduction de A et B.
	(load("res://ui/manette_focus.gd") as GDScript).installer(arbre)

## Vrai si l'événement de manette a été pris et rejoué en touche.
static func traduire(event: InputEvent) -> bool:
	var bouton := event as InputEventJoypadButton
	if bouton == null or not BOUTONS.has(bouton.button_index): return false
	var touche := InputEventKey.new()
	touche.keycode = BOUTONS[bouton.button_index]
	touche.physical_keycode = touche.keycode
	touche.pressed = bouton.pressed
	Input.parse_input_event(touche)
	return true
