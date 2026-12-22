extends SceneTree
## Plancher de 12 px RÉELS (après l'échelle de la coque) sur les écrans principaux, aux trois tailles (1280 × 720,
## 1920 × 1080, 2560 × 1440) : Bureau, Réception, Effectif (vue d'ensemble et Contrats), Vestiaire, Composition,
## Recrutement (Base, Plan d'effectif, Meilleur XV), Transferts, Négociation, Club, Staff, Finances, Calendrier,
## Classements, Sélections, avant-match. Tout texte visible (étiquette, bouton, champ, texte riche) sous 12 px réels
## fait échouer la suite : la liste dit l'écran, la taille, le nœud et le texte. Carrière Monde réelle, vrai moteur.
const Flow = preload("helpers/contextual_flow.gd")
const PLANCHER := 11.95
var app: Control
var echecs: Array[String] = []
var controles := 0
var sortie := OS.get_environment("CD_PLANCHER_CAPTURES")

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs.append(message)
		printerr("FAIL: ", message)

func settle(frames := 6) -> void:
	for frame in frames: await process_frame
	var until := Time.get_ticks_msec() + 60000
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	for frame in 3: await process_frame

func wait_idle(limit_ms := 240000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func close_gabi() -> void:
	var coach: Variant = app.get("coach")
	if not is_instance_valid(coach): return
	if coach.has_method("fermer_bulle"): coach.fermer_bulle()
	if coach.get("expanded") == true and coach.has_method("close"): coach.close()

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	await wait_idle()
	await Flow.settle_club_meetings(app, self, check)
	close_gabi()
	var total := 0
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = taille
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
		await settle(8)
		await action_a_faire(taille)
		reception_pleine(taille)
		for ecran: String in ECRANS:
			total += await visiter(ecran, taille)
	print("PLANCHER 12 PX : ", ECRANS.size(), " écrans × 3 tailles, ", total, " textes sous 12 px réels")
	print("PLANCHER 12 PX : ", controles, " contrôles ; ", echecs.size(), " échec(s)")
	if app != null: app.bridge.stop()
	quit(0 if echecs.is_empty() else 1)

const ECRANS := ["Bureau", "Réception", "Effectif", "Contrats", "Vestiaire", "Composition", "Recrutement Base", "Recrutement Plan",
	"Recrutement XV", "Transferts", "Négociation", "Club", "Staff", "Finances", "Calendrier", "Classements", "Sélections", "Avant-match", "Préparation"]

func aller(ecran: String) -> bool:
	close_gabi()
	app.management_ui.roster.immersive_tab = 0
	app.management_ui.erase("recrutement_page")
	app.management_ui.market.immersive_tab = 0
	match ecran:
		"Contrats":
			app._navigate("Effectif"); await settle(3)
			app.management_ui.roster.immersive_tab = 2
			app._render(false)
		"Recrutement Base", "Recrutement Plan", "Recrutement XV":
			app._navigate("Recrutement"); await settle(3)
			var Onglets: Script = load("res://ui/immersive08/recrutement_onglets.gd")
			var onglet: int = {"Recrutement Base": Onglets.BASE, "Recrutement Plan": Onglets.PLAN, "Recrutement XV": Onglets.XV}[ecran]
			Onglets.aller(app, onglet, "")
		"Transferts":
			app._navigate("Recrutement"); await settle(3)
			load("res://ui/immersive08/transfert_kit.gd").ouvrir_liste(app, "tous")
		"Négociation":
			app._navigate("Recrutement"); await settle(3)
			var cible: Dictionary = {}
			for joueur: Variant in app.model.get("market", []):
				if joueur is Dictionary and bool(joueur.get("available", false)): cible = joueur; break
			if cible.is_empty(): return false
			app.SquadViews.contract(app, cible, true)
		"Avant-match": app._navigate("Match")
		"Sélections":
			if not app.model.get("international") is Dictionary: return false
			app._navigate("Sélections")
		_: app._navigate(ecran)
	await settle(8)
	close_gabi()
	await settle(2)
	return true

func visiter(ecran: String, taille: Vector2i) -> int:
	if not await aller(ecran): return 0
	var etiquette := "%s %dx%d" % [ecran, taille.x, taille.y]
	var petits: Array[String] = []
	var presents := 0
	for n: Node in app.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c.size.x < 1.0 or c.size.y < 1.0: continue
		var texte := ""
		var corps := 0
		if c is Label or c is Button:
			texte = str(c.get("text"))
			corps = c.get_theme_font_size("font_size")
		elif c is LineEdit:
			texte = str(c.get("text")) + str(c.get("placeholder_text"))
			corps = c.get_theme_font_size("font_size")
		elif c is RichTextLabel:
			texte = (c as RichTextLabel).get_parsed_text()
			corps = c.get_theme_font_size("normal_font_size")
		if texte.strip_edges().is_empty(): continue
		presents += 1
		var reel := float(corps) * absf(c.get_global_transform_with_canvas().get_scale().y)
		if reel < PLANCHER: petits.append("%s « %s » %.1f px" % [nom_lisible(c), texte.strip_edges().left(34), reel])
	if not sortie.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(sortie.path_join("%s-%dx%d.png" % [ecran.to_lower().replace(" ", "-").replace("é", "e").replace("è", "e"), taille.x, taille.y]))
	check(presents > 5, "%s : l'écran affiche du texte (%d)" % [etiquette, presents])
	petits = unique(petits)
	for ligne: String in petits: print("PLANCHER ", etiquette, " : ", ligne)
	check(petits.is_empty(), "%s : aucun texte sous 12 px réels (%d) %s" % [etiquette, petits.size(), str(petits.slice(0, 6))])
	return petits.size()

func unique(liste: Array[String]) -> Array[String]:
	var vu := {}
	var sortie: Array[String] = []
	for ligne: String in liste:
		if not vu.has(ligne): vu[ligne] = true; sortie.append(ligne)
	return sortie

## Nom du nœud, précédé de celui de son parent quand Godot l'a nommé automatiquement (« @Label@123 »).
func nom_lisible(c: Control) -> String:
	var nom := str(c.name)
	var parent := c.get_parent()
	var pas := 0
	while nom.begins_with("@") and parent != null and pas < 6:
		nom = str(parent.name) + "/" + nom
		parent = parent.get_parent()
		pas += 1
	return nom

## Bouton rouge « ACTION À FAIRE » avec deux actions : la pastille du nombre ne recouvre aucune lettre du libellé, et le
## libellé comme la pastille restent à 12 px réels au moins.
func action_a_faire(taille: Vector2i) -> void:
	var file: Array = []
	for index in 2: file.append({"id": "club-meeting:test:%d" % index, "kind": "board", "reason": "x", "completed": false})
	var avant: Variant = app.model.clubLife.clubMeetings.get("queue", [])
	app.model.clubLife.clubMeetings.scene = null
	app.model.clubLife.clubMeetings.queue = file
	for meta: String in ["barre_avance", "barre_avance_fin"]:
		if app.has_meta(meta): app.remove_meta(meta)
	app._navigate("Bureau")
	app._update_live_bar()
	await settle(8)
	close_gabi()
	await settle(2)
	var etiquette := "Action à faire %dx%d" % [taille.x, taille.y]
	var bouton := app.find_child("ImmersiveContinue", true, false) as Button
	var libelle := bouton.get_node_or_null("ContinueLabel") as Label if bouton != null else null
	var compte := bouton.get_node_or_null("ContinueCount") as Control if bouton != null else null
	var chiffre := compte.get_node_or_null("ContinueCountText") as Label if compte != null else null
	check(libelle != null and compte != null and chiffre != null, etiquette + " : libellé et pastille présents (route %s, bouton %s, texte %s)" % [app.route, str(bouton), libelle.text if libelle != null else "?"])
	if libelle != null and compte != null and chiffre != null:
		var echelle := absf(libelle.get_global_transform_with_canvas().get_scale().x)
		var police: Font = libelle.get_theme_font("font")
		var corps := libelle.get_theme_font_size("font_size")
		var largeur := police.get_string_size(libelle.text, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x * echelle
		var texte := Rect2(libelle.get_global_rect().position.x, libelle.get_global_rect().position.y, largeur, libelle.get_global_rect().size.y)
		check(not texte.intersects(compte.get_global_rect().grow(-1.0)), "%s : la pastille ne recouvre pas le libellé (texte %s, pastille %s)" % [etiquette, str(texte), str(compte.get_global_rect())])
		var indice := bouton.get_node_or_null("ContinueHint") as Label
		if indice != null: check(not compte.get_global_rect().intersects(indice.get_global_rect().grow(-1.0)), "%s : la pastille ne recouvre pas « Espace »" % etiquette)
		for n: Control in [libelle, chiffre]:
			var reel := float((n as Label).get_theme_font_size("font_size")) * absf(n.get_global_transform_with_canvas().get_scale().y)
			check(reel >= PLANCHER, "%s : « %s » à %.1f px réels" % [etiquette, (n as Label).text, reel])
	if not sortie.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(sortie.path_join("action-a-faire-%dx%d.png" % [taille.x, taille.y]))
	app.model.clubLife.clubMeetings.queue = avant
	app._update_live_bar()
	await settle(3)

## Réception pleine (jusqu'aux douze services, En attente, Favoris, Archives) : toutes les pastilles tiennent sur une seule rangée.
func reception_pleine(taille: Vector2i) -> void:
	var Liste: Script = load("res://ui/immersive08/reception_liste.gd")
	var Canvas: Script = load("res://ui/immersive08/reception_canvas.gd")
	var filtres: Array = [["À décider 12", "", 0, "", "", Color.WHITE, "", false, ""], ["À savoir 14", "", 0, "", "", Color.WHITE, "", false, ""], ["Non lus 26", "", 0, "", "", Color.WHITE, "mail", false, ""]]
	# 1920 × 1080 et plus : les douze services à la fois ; en 1280 × 720 (texte de 13 px sur une page de 1124 px), huit à la fois.
	var services: Array = Canvas.SERVICES if taille.x >= 1920 else Canvas.SERVICES.slice(0, 8)
	for service: String in services: filtres.append(["%s 12" % service, "", 0, "", "", Color.WHITE, "home", false, ""])
	filtres.append(["En attente 3", "", 0, "", "", Color.WHITE, "", false, ""])
	filtres.append(["Favoris 4", "", 0, "", "", Color.WHITE, "star", false, ""])
	filtres.append(["Archives 120", "", 0, "", "", Color.WHITE, "", false, ""])
	var niveau: int = Liste._niveau_compact(filtres)
	var largeur: float = Liste.largeur_rangee(filtres, niveau)
	check(largeur <= Canvas.PAGE.x - 16.0, "Réception pleine %dx%d : %d pastilles sur une seule rangée (%.0f / %.0f, niveau %d)" % [taille.x, taille.y, filtres.size(), largeur, Canvas.PAGE.x - 16.0, niveau])
