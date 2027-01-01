extends SceneTree
## Feuille incomplète (moteur Node réel) : Composition → « Faire monter les jeunes » ; renforts en second choix.
const Cover = preload("res://ui/lineup_cover.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var gabarit_jeune := {}
var gabarit_renfort := {}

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
	check(texte != null and "sans contrat ni salaire" in texte.text, nom + " : la phrase des jeunes")
	var monter := bouton("LineupCoverYouth")
	check(monter != null and monter.is_visible_in_tree() and not monter.disabled, nom + " : bouton principal")
	await capture(nom + "-page")
	await capture_v2("reel-" + nom)
	controler_lignes(nom, Cover.data(app))
	var corps := app.root_content.find_child("CompositionSubpageBody", true, false) as Control
	if corps != null and monter != null:
		check(corps.get_global_rect().position.y + corps.get_combined_minimum_size().y <= monter.get_global_rect().position.y, nom + " : le texte ne passe pas sous les boutons")

func ecrit(id: String) -> String:
	var l := app.root_content.find_child(id, true, false) as Label
	return l.text if l != null else ""

## Une carte par place vide : numéro de la place, jeune et niveau ; en face, le renfort et le jeune qu'il remplace.
func controler_lignes(nom: String, devis: Dictionary) -> void:
	var attendus := 0
	for j: Dictionary in Cover.jeunes(devis):
		var n := int(j.slot) + 1
		attendus += 1
		check(app.root_content.find_child("LineupRow%d" % n, true, false) != null and ecrit("LineupYouthName%d" % n) == str(j.name), nom + " : %s à sa place n° %d" % [j.name, n])
		check(app.root_content.find_child("LineupYouthLevel%d" % n, true, false) != null, nom + " : niveau de " + str(j.name))
		var en_face := ecrit("LineupRenfortName%d" % n)
		for c: Dictionary in Cover.renforts(devis):
			if str(c.get("remplaceId", "")) != str(j.id): continue
			# La flèche dit le remplacement : le renfort est sur la ligne du jeune, sans phrase en plus.
			check(en_face == str(c.name) and app.root_content.find_child("LineupRenfortReplace%d" % n, true, false) == null, nom + " : le renfort en face du jeune qu'il remplace")
			check(app.root_content.find_child("LineupRenfortLevel%d" % n, true, false) != null, nom + " : niveau du renfort")
		if Cover.renforts(devis).is_empty(): check(en_face.is_empty(), nom + " : rien en face sans renfort")
	for c: Dictionary in Cover.renforts(devis):
		if not c.has("remplaceId"): attendus += 1
	var cartes: Array = app.root_content.find_children("LineupRow*", "Panel", true, false).filter(func(k): return not str(k.name).begins_with("LineupRowNumber"))
	check(cartes.size() == attendus, nom + " : une carte par place (%d/%d)" % [cartes.size(), attendus])
	for k: Control in cartes:
		for l: Label in k.find_children("*", "Label", true, false):
			check(l.get_global_rect().end.x <= k.get_global_rect().end.x + 1.0, nom + " : texte dans sa carte (" + l.text + ")")
			if l.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING:
				var voulu := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
				check(voulu <= l.size.x + 1.0, nom + " : texte entier (" + l.text + ")")
	var annuler := bouton("LineupCoverCancel")
	check(annuler != null and annuler.get_global_rect().end.y <= root.get_visible_rect().size.y and annuler.get_global_rect().end.x <= root.get_visible_rect().size.x, nom + " : les boutons tiennent à l'écran")

## Noms, âges, postes et visages inventés pour que les images de mise en page ne répètent pas le même joueur.
const GABARIT := [["Hugo Lacaze", 19, "Talonneur"], ["Mathis Ferrand", 18, "Deuxième ligne"], ["Noa Delpech", 20, "Troisième ligne"],
	["Enzo Vidal", 19, "Demi de mêlée"], ["Tom Arrieta", 18, "Centre"], ["Sacha Roumieu", 19, "Ailier"],
	["Bastien Orsal", 27, ""], ["Peni Tuilagi Vunisa", 29, ""], ["Quentin Maurel", 31, ""]]

func varier(joueur: Dictionary, profil: Array) -> void:
	joueur.name = profil[0]
	joueur.age = profil[1]
	if not str(profil[2]).is_empty(): joueur.pos = profil[2]
	joueur.portraitIndex = GABARIT.find(profil) * 3 + 1
	joueur.erase("appearanceId")

## Images d'une page remplie de 1 à 6 places (devis recopié : dessin seul, aucune commande).
func gabarit(places: int, avec: bool) -> void:
	var cover: Dictionary = app.model.selection.coverage
	var jeune: Dictionary = gabarit_jeune
	cover.jeunes = []
	cover.complement = {"contracts": [], "totalWeeklySalary": 0}
	for i in places:
		var j := jeune.duplicate(true)
		j.slot = 17 + i
		j.id = "%s-%d" % [jeune.id, i]
		varier(j, GABARIT[i])
		cover.jeunes.append(j)
		if avec and i % 2 == 0:
			var c := gabarit_renfort.duplicate(true)
			c.slot = 18 + i
			c.id = "%s-%d" % [c.id, i]
			varier(c, GABARIT[6 + i / 2])
			c.poste = j.pos
			c.remplaceId = j.id
			c.remplaceNom = j.name
			cover.complement.contracts.append(c)
			cover.complement.totalWeeklySalary += int(c.salary)
	app.management_ui.erase("composition_page")
	app._navigate("Composition"); await settle()
	var lien := bouton("LineupYouthLien")
	if lien == null:
		check(false, "gabarit %d : lien" % places)
		return
	lien.pressed.emit(); await settle()
	var nom := "%d-%s" % [places, "avec" if avec else "sans"]
	controler_lignes(nom, cover)
	await capture_v2(nom)

func capture_v2(nom: String) -> void:
	var prefixe := OS.get_environment("CD_ESPOIR_CAPTURE")
	if prefixe.is_empty() or DisplayServer.get_name() == "headless": return
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		DisplayServer.window_set_size(taille)
		root.size = taille
		await settle(40)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%sfeuille-v2-%s-%d.jpg" % [prefixe, nom, taille.y], 0.92)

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
	check(not renforts.is_empty() and not Cover.jeunes(devis).is_empty(), "Un renfort en face d'un jeune")
	if not renforts.is_empty():
		gabarit_jeune = Cover.jeunes(devis)[0].duplicate(true)
		gabarit_renfort = renforts[0].duplicate(true)
		for places in [1, 4, 6]:
			await gabarit(places, false)
			await gabarit(places, true)
		# Les images ont réécrit le devis affiché : on rend le vrai avant de signer.
		app.model.selection.coverage = devis.duplicate(true)
		app.management_ui.erase("composition_page")
		app._navigate("Composition"); await settle()
		await page("mieux")
		second = bouton("LineupCoverConfirm")
	if second != null and not renforts.is_empty():
		second.pressed.emit(); await settle(3); await wait_model()
		check(app.model.selection.valid, "Feuille complète : un renfort et un jeune")
		check(app.model.selection.slots[int(renforts[0].slot) - 1].playerId == renforts[0].id, "Le renfort prend sa place")

	print("JEUNES_FEUILLE ", checks, " controles, ", failures.size(), " echec", "s" if failures.size() > 1 else "")
	app.closing = true
	app.bridge.stop()
	quit(1 if failures.size() > 0 else 0)
