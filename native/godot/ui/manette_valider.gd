extends RefCounted
# Manette : A valide comme Entrée, B revient comme Échap. Un appui = un événement clavier (pas de répétition),
# envoyé une seule fois par l'appui réel ; la croix directionnelle reste gérée par le moteur (ui_up/down/left/right).
const BOUTONS := {JOY_BUTTON_A: KEY_ENTER, JOY_BUTTON_B: KEY_ESCAPE}

## Toutes les fenêtres (racine, boîtes de dialogue, menus, listes déroulantes) reçoivent leurs événements chacune de
## leur côté : on écoute `window_input` de chacune, pas seulement `_input` de la scène principale.
static func installer(arbre: SceneTree) -> void:
	_accrocher(arbre.root)
	if not arbre.node_added.is_connected(_noeud_ajoute): arbre.node_added.connect(_noeud_ajoute)

static func _noeud_ajoute(n: Node) -> void:
	if n is Window: _accrocher(n)

static func _accrocher(fenetre: Window) -> void:
	if not fenetre.window_input.is_connected(traduire): fenetre.window_input.connect(traduire)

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
