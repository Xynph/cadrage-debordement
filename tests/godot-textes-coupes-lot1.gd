extends SceneTree
## Textes coupés en 1280×720 (lot 1, 14/12/2026) : sélecteur du comparateur (nom · poste en entier dans la liste ouverte) et
## carte adversaire d'avant-match (« joueurs à surveiller » : le poste seul pour le titulaire probable, déjà dit par la pastille « Probable »).
const Canvas = preload("res://ui/immersive08/comparateur_canvas.gd")
const AvantMatch = preload("res://ui/immersive08/match_avant.gd")
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func settle(n := 6) -> void:
	for i in n: await process_frame

func run() -> void:
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = taille
		await settle()
		await selecteur(taille.x)
		await carte_adverse(taille.x)
	print("TEXTES COUPÉS LOT 1 : %d contrôles ; %d échecs" % [checks, failures.size()])
	quit(1 if not failures.is_empty() else 0)

func selecteur(largeur: int) -> void:
	var reserve: Array = [
		{"id": "a", "name": "Alasdair MCCULLOCH", "pos": "Numéro 8"},
		{"id": "b", "name": "Alasdair MCCULLOCH", "pos": "Troisième ligne aile"},
		{"id": "c", "name": "Jo Li", "pos": "Talonneur"}]
	var hote := Control.new()
	root.add_child(hote)
	var choix: OptionButton = Canvas._selecteur(Control.new(), 0, reserve[0], reserve, ["a", "b", "c"])
	hote.add_child(choix)
	choix.position = Vector2(300, 100)
	choix.size = Vector2(93, 40)
	await settle()
	var liste := choix.get_popup()
	choix.show_popup()
	await settle(8)
	var police := liste.get_theme_font("font")
	var corps := liste.get_theme_font_size("font_size")
	for k in liste.item_count:
		var w := police.get_string_size(liste.get_item_text(k), HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x
		check(w + 8.0 <= liste.size.x, "%d : liste du sélecteur, « %s » entier (%.0f px de texte pour %d px)" % [largeur, liste.get_item_text(k), w, liste.size.x])
	liste.hide()
	hote.queue_free()
	await settle(2)

func carte_adverse(largeur: int) -> void:
	var ecran = AvantMatch.new()
	root.add_child(ecran)
	var data := {"planAdverse": {}, "aSurveiller": {"joueurs": [
		{"id": "x", "name": "Léo Test", "numero": 9, "poste": "Demi de mêlée", "categorie": "probable", "role": "titulaire probable", "chiffre": null, "detail": null},
		{"id": "y", "name": "Max Test", "numero": 10, "poste": "Ouvreur", "categorie": "buteur", "role": "buteur", "chiffre": "62 pts", "detail": "x"}]}}
	var colonne = ecran._adversaire({}, {"home": {}, "away": {}}, data, 0)
	root.add_child(colonne)
	await settle()
	var textes: Array[String] = []
	for l: Label in colonne.find_children("*", "Label", true, false): textes.append(l.text)
	var tout := " | ".join(textes).to_lower()
	check(not tout.contains("titulaire probable"), "%d : carte adversaire sans « titulaire probable » (%s)" % [largeur, tout.left(200)])
	check(tout.contains("demi de mêlée"), "%d : le poste du joueur probable reste affiché" % largeur)
	check(tout.contains("buteur"), "%d : le rôle des autres joueurs à surveiller reste affiché" % largeur)
	colonne.queue_free()
	ecran.queue_free()
