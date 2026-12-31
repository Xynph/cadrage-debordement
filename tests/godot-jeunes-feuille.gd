extends SceneTree
## Feuille incomplète (moteur Node réel) : Composition → « Faire monter les jeunes » ; renforts en second choix.
const Cover = preload("res://ui/lineup_cover.gd")
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1
	if not value: failures.append(message); printerr("FAIL: ", message)

func wait_model() -> void:
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	check(not app.waiting and not app.model.is_empty(), "Moteur réel disponible")

func settle(n: int = 20) -> void:
	for i in n: await process_frame

func capture(nom: String) -> void:
	var prefixe := OS.get_environment("CD_ESPOIR_CAPTURE")
	if prefixe.is_empty() or DisplayServer.get_name() == "headless": return
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		DisplayServer.window_set_size(taille)
		root.size = taille
		await settle(40)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%sjeunes-feuille-%s-%d.png" % [prefixe, nom, taille.y])

func bouton(nom: String) -> Button:
	return app.root_content.find_child(nom, true, false) as Button

func ouvrir(nom: String) -> void:
	app._command("import", {"text": FileAccess.get_file_as_string(OS.get_environment("CD_JEUNES_DOSSIER").path_join(nom + ".json"))}); await wait_model()
	app.management_ui.erase("composition_page")
	app._navigate("Composition"); await settle()

func page(nom: String) -> void:
	var lien := bouton("LineupYouthLien")
	check(lien != null and lien.is_visible_in_tree(), nom + " : « Faire monter les jeunes » sur la Composition")
	for id: String in ["LineupYouthLien", "LineupCallEspoirLien"]:
		var commande := bouton(id)
		check(commande == null or commande.get_global_rect().end.x <= root.get_visible_rect().size.x, nom + " : " + id + " entier à l'écran")
	await capture(nom + "-composition")
	if lien == null: return
	lien.pressed.emit(); await settle()
	var texte := app.root_content.find_child("LineupYouthDetail", true, false) as Label
	check(texte != null and "niveau" in texte.text and "sans contrat ni salaire" in texte.text, nom + " : les jeunes sont nommés avec leur niveau")
	var monter := bouton("LineupCoverYouth")
	check(monter != null and monter.is_visible_in_tree() and not monter.disabled, nom + " : bouton principal")
	await capture(nom + "-page")
	# Le numéro est celui de la place sur la feuille ; un renfort dit quel jeune il remplace, avec poste et niveau.
	var devis: Dictionary = Cover.data(app)
	var mieux := app.root_content.find_child("LineupCoverDetail", true, false) as Label
	for j: Dictionary in Cover.jeunes(devis):
		check(texte != null and ("n° %d · %s," % [int(j.slot) + 1, j.name]) in texte.text, nom + " : %s à sa place n° %d" % [j.name, int(j.slot) + 1])
		for c: Dictionary in Cover.renforts(devis):
			if int(c.slot) != int(j.slot) + 1: continue
			var debut := "n° %d · %s, %s, niveau " % [int(c.slot), c.name, str(c.get("poste", "?")).to_lower()]
			check(mieux != null and debut in mieux.text and ("à la place de %s" % j.name) in mieux.text, nom + " : le renfort dit qui il remplace (%s)" % (mieux.text if mieux != null else ""))
	var corps := app.root_content.find_child("CompositionSubpageBody", true, false) as Control
	if corps != null and monter != null:
		check(corps.get_global_rect().position.y + corps.get_combined_minimum_size().y <= monter.get_global_rect().position.y, nom + " : le texte ne passe pas sous les boutons")

func run() -> void:
	create_timer(380.0).timeout.connect(func():
		printerr("FAIL: délai dépassé")
		quit(1))
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await wait_model(); app.timer.stop()

	await ouvrir("seuls")
	var devis: Dictionary = Cover.data(app)
	var jeunes := Cover.jeunes(devis)
	check(jeunes.size() == 2 and Cover.renforts(devis).is_empty(), "Deux jeunes, aucun renfort meilleur")
	await page("seuls")
	check(bouton("LineupCoverConfirm") == null, "Aucun renfort proposé quand aucun n'est meilleur")
	var masse := int(app.model.finance.wage)
	if bouton("LineupCoverYouth") != null:
		bouton("LineupCoverYouth").pressed.emit(); await settle(3); await wait_model()
		check(app.model.selection.valid, "La feuille est complète avec les jeunes")
		for j: Dictionary in jeunes:
			check(app.model.selection.slots[int(j.slot)].playerId == j.id, "Le jeune prend la place n° %d" % int(j.number))
		check(int(app.model.finance.wage) == masse, "Aucun salaire ajouté")

	await ouvrir("mieux")
	devis = Cover.data(app).duplicate(true)
	await page("mieux")
	var second := bouton("LineupCoverConfirm")
	var renforts := Cover.renforts(devis)
	check(second != null and second.text.begins_with("Signer les renforts · +"), "Second choix : les renforts et leur coût")
	var detail := app.root_content.find_child("LineupCoverDetail", true, false) as Label
	check(detail != null and renforts.size() == 1 and str(renforts[0].name) in detail.text, "Le renfort est nommé")
	if second != null and renforts.size() == 1:
		second.pressed.emit(); await settle(3); await wait_model()
		check(app.model.selection.valid, "Feuille complète : un renfort et un jeune")
		check(app.model.selection.slots[int(renforts[0].slot) - 1].playerId == renforts[0].id, "Le renfort prend sa place")

	print("JEUNES_FEUILLE ", checks, " controles, ", failures.size(), " echec", "s" if failures.size() > 1 else "")
	app.closing = true
	app.bridge.stop()
	quit(1 if failures.size() > 0 else 0)
