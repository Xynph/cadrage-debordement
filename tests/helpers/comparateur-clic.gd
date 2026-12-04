extends RefCounted
## Comparateur : la case de droite doit être vide à l'ouverture, et le second joueur se choisit par de vrais clics
## souris (événements poussés dans la fenêtre : ni appel direct de fonction, ni signal émis à la main).

static func _pointer(tree: SceneTree, position: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = position
	motion.global_position = position
	# Un déplacement nul n'est pas un survol pour la liste déroulante : mouvement relatif comme une vraie souris.
	motion.relative = Vector2(0, 4)
	motion.velocity = Vector2(0, 240)
	tree.root.push_input(motion, true)
	await tree.process_frame

static func _press(tree: SceneTree, position: Vector2) -> void:
	for down: bool in [true, false]:
		var button := InputEventMouseButton.new()
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = down
		button.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		button.position = position
		button.global_position = position
		tree.root.push_input(button, true)
		await tree.process_frame

static func _frames(tree: SceneTree) -> void:
	for i in 8: await tree.process_frame

## À l'ouverture : A seul mémorisé et montré, case de droite « Choisir un joueur », rien d'une fiche B.
static func require_empty_slot(app: Control, check: Callable, left: String, label: String) -> void:
	check.call(app.management_ui.compare.size() == 1 and str(app.management_ui.compare[0]) == left, label + " : seul le joueur A est retenu à l'ouverture " + str(app.management_ui.compare))
	var slot := app.find_child("ComparateurVide1", true, false) as Button
	check.call(slot != null and slot.is_visible_in_tree() and slot.text == "Choisir un joueur →", label + " : case de droite « Choisir un joueur »")
	var selector := app.find_child("ComparateurJoueur1", true, false) as OptionButton
	check.call(selector != null and selector.selected == 0 and selector.get_item_text(0) == "Choisir un joueur" and str(selector.get_item_metadata(0)) == "", label + " : sélecteur de droite sur « Choisir un joueur »")
	check.call(app.find_child("ComparateurNom1", true, false) == null and app.find_child("ComparateurRetirer1", true, false) == null, label + " : aucune fiche B à l'ouverture")
	check.call(app.find_child("ComparateurNom0", true, false) != null and app.find_child("ComparateurVide0", true, false) == null, label + " : fiche A présente")

## Clic sur la case vide, puis clic sur la première ligne de la liste ouverte qui n'est pas A. Renvoie l'identifiant choisi.
static func click_second_player(app: Control, tree: SceneTree, check: Callable, left: String, label: String) -> String:
	var slot := app.find_child("ComparateurVide1", true, false) as Button
	var selector := app.find_child("ComparateurJoueur1", true, false) as OptionButton
	if slot == null or selector == null:
		check.call(false, label + " : case de droite à cliquer introuvable")
		return ""
	var center: Vector2 = slot.get_global_transform_with_canvas() * (slot.size / 2.0)
	await _pointer(tree, center)
	await _press(tree, center)
	await _frames(tree)
	var popup := selector.get_popup()
	check.call(popup.visible, label + " : le clic sur la case ouvre la liste des joueurs")
	if not popup.visible: return ""
	var chosen := ""
	var target := Vector2.ZERO
	for y in range(4, popup.size.y, 4):
		target = Vector2(popup.position) + Vector2(popup.size.x * 0.5, y)
		await _pointer(tree, target)
		var index := popup.get_focused_item()
		if index > 0 and not str(selector.get_item_metadata(index)) in ["", left]:
			chosen = str(selector.get_item_metadata(index))
			break
	if chosen.is_empty(): print("DIAG liste ", label, " : position=", popup.position, " taille=", popup.size, " intégrée=", popup.is_embedded(), " fenêtre=", tree.root.size, " visible=", tree.root.get_visible_rect().size, " lignes=", popup.item_count, " survol=", popup.get_focused_item())
	check.call(not chosen.is_empty(), label + " : un joueur survolé dans la liste")
	if chosen.is_empty(): return ""
	await _press(tree, target)
	await _frames(tree)
	check.call(app.management_ui.compare.size() == 2 and str(app.management_ui.compare[0]) == left and str(app.management_ui.compare[1]) == chosen, label + " : le clic place ce joueur à droite, A inchangé " + str(app.management_ui.compare))
	var after := app.find_child("ComparateurJoueur1", true, false) as OptionButton
	check.call(after != null and str(after.get_item_metadata(after.selected)) == chosen, label + " : sélecteur de droite lié au joueur cliqué")
	check.call(app.find_child("ComparateurVide1", true, false) == null and app.find_child("ComparateurNom1", true, false) != null, label + " : fiche B affichée, case vide disparue")
	return chosen
