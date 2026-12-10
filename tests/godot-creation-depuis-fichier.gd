extends SceneTree
## « Nouvelle carrière » depuis la page d'un fichier de personnalisation (10/12/2026), Godot réel + moteur réel :
## - Accueil → Paramètres → import → installer → « Nouvelle carrière » : écran « Qui es-tu ? » (fichier pas encore actif) ;
## - même bouton, fichier déjà actif et fiche déjà remplie auparavant : de nouveau « Qui es-tu ? », fiche vide ;
## - création commencée → « Personnalisation » → « Nouvelle carrière » : on revient au club, la fiche est gardée ;
## - porte commune (Gabi) sans création en cours : le manager d'abord.
## Imprime une ligne CREATION_FICHIER {checks, failures}.
const Entry = preload("res://ui/entry_screens.gd")
const Identite = preload("res://ui/immersive08/creation_identite.gd")
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func calme() -> void:
	var until := Time.get_ticks_msec() + 180000
	var n := 0
	while n < 12 and Time.get_ticks_msec() < until:
		n = 0 if app.waiting or not app.queued_action.is_empty() else n + 1
		await process_frame
	app.timer.stop()
	for frame in 6: await process_frame

func press(control: Button, quoi: String) -> void:
	var utilisable := control != null and control.is_visible_in_tree() and not control.disabled
	check(utilisable, "Commande utilisable : " + quoi)
	if utilisable: control.pressed.emit()
	await calme()

func bouton(texte: String) -> Button:
	for b: Button in app.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text == texte: return b
	return null

func nomme(id: String) -> Button:
	return app.find_child(id, true, false) as Button

func manager_ouvert() -> bool:
	return app.route == "Création" and app.find_child("CreationIdentityTitle", true, false) != null and Identite.page(app) == "identite"

func page_des_fichiers() -> void:
	app._navigate("Accueil")
	await calme()
	await press(nomme("EntryPacks"), "Accueil : personnalisation")

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	await calme()
	check(not app.model.is_empty(), "Application prête")

	await page_des_fichiers()
	app.pack_manager.inspect(OS.get_environment("CD_CREATION_FICHIER_PACK"))
	await calme()
	await press(bouton("INSTALLER CE FICHIER"), "installer")
	check(app.pack_manager.selected_id("creation") == "base", "Installer ne change pas le fichier actif")
	await press(nomme("PackNewCareer"), "Nouvelle carrière (fichier à activer)")
	check(app.pack_manager.selected_id("creation") != "base", "Le fichier est activé")
	check(manager_ouvert(), "Fichier à activer : « Qui es-tu ? » d'abord (route %s, étape %s)" % [app.route, app.management_ui.get("creation_step", "(aucune)")])

	Identite.etat(app).prenom = "Camille"
	app.management_ui["creation_step"] = "club"
	app._render()
	await calme()
	await press(nomme("CreationManagePacks"), "Création : personnalisation")
	await press(nomme("PackNewCareer"), "Nouvelle carrière (reprise)")
	check(app.route == "Création" and str(app.management_ui.get("creation_step", "")) == "club" and str(Identite.etat(app).prenom) == "Camille", "Création commencée : on reprend au club, fiche gardée (étape %s)" % app.management_ui.get("creation_step", "(aucune)"))

	await page_des_fichiers()
	await press(nomme("PackNewCareer"), "Nouvelle carrière (fichier actif)")
	check(manager_ouvert() and str(Identite.etat(app).prenom).is_empty(), "Fichier actif depuis l'accueil : « Qui es-tu ? », fiche neuve (étape %s)" % app.management_ui.get("creation_step", "(aucune)"))

	app._navigate("Accueil")
	await calme()
	app.management_ui.erase("creation_step")
	app.management_ui.erase("creation_manager")
	Entry.ouvrir_creation(app)
	await calme()
	check(manager_ouvert(), "Sans création en cours : « Qui es-tu ? »")

	app.bridge.stop()
	print("CREATION_FICHIER ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)
