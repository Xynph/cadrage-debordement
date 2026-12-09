extends SceneTree
## Tirage au sort en cérémonie (maquettes A et C du 08/12/2026), vrai jeu, carrière Monde : le worker sert bien
## `model.tirages` ; le courrier du tirage ouvre la cérémonie (« Voir le tirage »), « Boule suivante » pose une boule,
## « Tout tirer » déroule le reste, le fil d'Ariane (Réception) ramène au courrier ; la page tient sans défilement aux
## trois tailles. Coupe : vraie carrière en début de saison 2 (CD_TIRAGE_SAUVEGARDE), rien d'injecté ; Mondial 2031 :
## CD_TIRAGE_FIXTURE (native/engine/tirages-projection.cjs). CD_TIRAGE_CAPTURES=<dossier> : tirage-<nom>-<largeur>.png.
const Flow = preload("helpers/contextual_flow.gd")
const Tirage = preload("res://ui/immersive08/tirage_ceremonie.gd")
const Reception = preload("res://ui/immersive08/reception_canvas.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_TIRAGE_CAPTURES")
var fixture: Dictionary = {}

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func settle(frames := 8) -> void:
	for frame in frames: await process_frame

func command(id: String, payload: Dictionary = {}) -> bool:
	check(app._command(id, payload), "Commande acceptée · " + id)
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle(4)
	return app.bridge.last_response_ok

func found(id: String) -> Control: return app.find_child(id, true, false) as Control

func taille(v: Vector2i) -> void:
	root.mode = Window.MODE_WINDOWED
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		root.borderless = true
	# Le jeu peut encore régler sa fenêtre juste après le démarrage : taille reposée jusqu'à ce qu'elle tienne.
	for essai in 6:
		root.size = v
		if DisplayServer.get_name() != "headless":
			DisplayServer.window_set_size(v)
			await create_timer(0.5).timeout
		await settle(8)
		if root.size == v: break
	check(root.size == v, "Fenêtre à %dx%d (obtenu %s)" % [v.x, v.y, root.size])

func capture(nom: String) -> void:
	if captures.is_empty(): return
	if is_instance_valid(app.coach): app.coach.close()
	await settle(20)
	await create_timer(1.0).timeout
	var image := root.get_texture().get_image()
	check(image != null, "Capture lisible : " + nom)
	if image != null:
		var fichier := captures.path_join("tirage-%s-%d.png" % [nom, root.size.x])
		check(image.save_png(fichier) == OK, "Capture enregistrée : " + fichier)
		print("CAPTURE ", nom, " ", root.size)

## Mondial 2031 posé sur le modèle (servi par le moteur à partir du 14/11/2027 seulement) ; la coupe reste celle du jeu.
func injecter_mondial() -> void:
	var t: Dictionary = app.model.get("tirages", {}).duplicate(true) if app.model.get("tirages") is Dictionary else {}
	t["mondial"] = (fixture.get("mondial", []) as Array).duplicate(true)
	app.model["tirages"] = t

func bouton(id: String) -> Button:
	var b := found(id) as Button
	check(b != null and b.is_visible_in_tree(), "Bouton présent : " + id)
	return b

func cliquer(id: String, frames := 10) -> void:
	var b := bouton(id)
	if b == null: return
	check(not b.disabled, "Bouton actif : " + id)
	b.pressed.emit()
	await settle(frames)

func ouvrir_courrier(id: String) -> void:
	app._clear_dialogs()
	if is_instance_valid(app.coach): app.coach.close()
	app._reset_reception(id)
	app._navigate("Réception", false)
	await settle(10)
	app._render()
	await settle(14)

func valeur(tuile: String) -> String:
	var t := found(tuile)
	var l := t.find_child("Valeur", true, false) as Label if t != null else null
	return l.text if l != null else ""

func sans_defilement(v: Vector2i) -> void:
	var page := found("TirageCeremonie")
	check(page != null, "%d : page du tirage" % v.x)
	if page == null: return
	check(root.size == v, "%d : contrôle fait à la bonne taille (%s)" % [v.x, root.size])
	var defile := app.body_scroll as ScrollContainer
	check(defile == null or page.get_combined_minimum_size().y <= defile.size.y + 1.5, "%d : sans défilement vertical (%d > %d)" % [v.x, page.get_combined_minimum_size().y, defile.size.y if defile else 0])
	check(defile == null or page.size.x <= defile.size.x + 1.5, "%d : dans la largeur (%d > %d)" % [v.x, page.size.x, defile.size.x if defile else 0])
	for nom: String in ["TirageBouleSuivante", "TirageToutTirer"]:
		var b := found(nom) as Control
		if b != null: check(b.get_global_rect().end.y <= root.size.y + 1 and b.get_global_rect().end.x <= root.size.x + 1, "%d : %s visible" % [v.x, nom])

func fil() -> Array:
	var sortie: Array = []
	for n: Node in app.find_children("*", "Button", true, false):
		var b := n as Button
		if b.is_visible_in_tree() and str(b.name).begins_with("ImmersiveCrumb") and b.text in ["Réception", "Tirage"]: sortie.append(b)
	return sortie

## Courriers de la Réception (tels que le jeu les liste) qui ouvrent une cérémonie de coupe.
func courriers_coupe() -> Array:
	var sortie: Array = []
	for m: Dictionary in Reception._messages(app):
		var c: Dictionary = m.tirage if m.get("tirage") is Dictionary else (Tirage.pour_courrier(app.model, m.club_mail) if m.get("club_mail") is Dictionary else {})
		if not c.is_empty() and c.get("genre") == "europe": sortie.append({"id": str(m.id), "ceremonie": str(c.id)})
	return sortie

func europe(v: Vector2i) -> void:
	await taille(v)
	var liste := courriers_coupe()
	print("COURRIER tirage : ", liste)
	check(liste.size() == 1, "%d : un seul courrier de tirage de coupe dans la Réception (%d)" % [v.x, liste.size()])
	if liste.is_empty(): return
	var c: Dictionary = Tirage.par_id(app.model, str(liste[0].ceremonie))
	check(not c.is_empty() and bool(c.get("engage", false)), "%d : cérémonie de la coupe du club servie par le moteur" % v.x)
	var total := (c.get("boules", []) as Array).size()
	await ouvrir_courrier(str(liste[0].id))
	var ouvrir := bouton("InboxTirageOpen")
	check(ouvrir != null and (ouvrir.text == "Voir le tirage" or ouvrir.accessibility_name.contains("Voir le tirage")), "%d : « Voir le tirage » sur le courrier" % v.x)
	if ouvrir == null: return
	ouvrir.pressed.emit()
	await settle(16)
	check(found("TirageCeremonie") != null and found("TirageUrne") != null, "%d : cérémonie A ouverte depuis le courrier" % v.x)
	check(found("ImmersiveInbox") == null, "%d : la liste du courrier laisse la place" % v.x)
	check(fil().any(func(b: Button) -> bool: return b.text == "Tirage"), "%d : fil d'Ariane … / Réception / Tirage" % v.x)
	check(valeur("TirageBoule") == "0" and valeur("TirageRestant") == str(total), "%d : aucune boule au départ" % v.x)
	await cliquer("TirageBouleSuivante")
	var premiere: Dictionary = c.boules[0]
	check(valeur("TirageBoule") == "1" and valeur("TirageRestant") == str(total - 1), "%d : une boule tirée" % v.x)
	check(found("TiragePoule%s_%s" % [Tirage.lettre(int(premiere.poule)), Tirage.cle(premiere.equipe)]) != null, "%d : la 1re boule est dans sa poule" % v.x)
	check((found("TirageBoulePoule") as Label).text == "→ Poule " + Tirage.lettre(int(premiere.poule)), "%d : poule annoncée" % v.x)
	sans_defilement(v)
	# Jusqu'à la boule 13 (comme la maquette), puis « Tout tirer » à vitesse rapide : les boules tombent seules.
	for i in 12: await cliquer("TirageBouleSuivante", 2)
	check(valeur("TirageBoule") == "13", "%d : boule 13" % v.x)
	await capture("coupe")
	await cliquer("TirageVitesseBouton2", 4)
	await cliquer("TirageToutTirer", 2)
	await create_timer(0.8).timeout
	var pendant := int(valeur("TirageBoule"))
	check(pendant > 13 and pendant <= total, "%d : « Tout tirer » déroule boule par boule (%d)" % [v.x, pendant])
	if pendant < total: await cliquer("TirageToutTirer", 4)
	await settle(6)
	check(valeur("TirageBoule") == str(total) and valeur("TirageRestant") == "0", "%d : tout est tiré" % v.x)
	var poules: Array = c.poules
	for p in poules.size():
		var plein := (poules[p] as Array).size()
		check((found("TiragePoule%sCompte" % Tirage.lettre(p)) as Label).text == "%d/%d" % [plein, plein], "%d : poule %s complète" % [v.x, Tirage.lettre(p)])
	# La cérémonie rend exactement les poules du moteur.
	for p in poules.size():
		for equipe: Variant in poules[p]: check(found("TiragePoule%s_%s" % [Tirage.lettre(p), Tirage.cle(equipe)]) != null, "%d : %s en poule %s (moteur)" % [v.x, Tirage.cle(equipe), Tirage.lettre(p)])
	for b: Dictionary in c.boules: check(found("TiragePoule%s_%s" % [Tirage.lettre(int(b.poule)), Tirage.cle(b.equipe)]) != null, "%d : %s en poule %s" % [v.x, Tirage.cle(b.equipe), Tirage.lettre(int(b.poule))])
	check(valeur("TirageVotrePoule") != "—", "%d : notre poule affichée" % v.x)
	sans_defilement(v)
	await capture("coupe-fin")
	# Quitter : le fil d'Ariane « Réception » ramène au courrier.
	var retour: Array = fil().filter(func(b: Button) -> bool: return b.text == "Réception")
	check(not retour.is_empty(), "%d : lien Réception du fil d'Ariane" % v.x)
	if not retour.is_empty():
		(retour[0] as Button).pressed.emit()
		await settle(14)
		check(found("TirageCeremonie") == null and found("ImmersiveInbox") != null, "%d : retour à la Réception" % v.x)
		check(not app.management_ui.has("tirage"), "%d : la cérémonie est oubliée" % v.x)

func mondial(v: Vector2i) -> void:
	await taille(v)
	injecter_mondial()
	var c: Dictionary = fixture.mondial[0]
	var id := "tirage:" + str(c.id)
	await ouvrir_courrier(id)
	var ouvrir := bouton("InboxTirageOpen")
	if ouvrir == null: return
	ouvrir.pressed.emit()
	await settle(16)
	check(found("TirageBandes") != null, "%d : cérémonie C ouverte depuis le courrier du Mondial" % v.x)
	await cliquer("TirageBouleSuivante")
	check(valeur("TirageBoule") == "1", "%d : Mondial, une boule" % v.x)
	check(found("TiragePouleA_" + str(c.hote)) != null, "%d : l'hôte d'abord, en poule A" % v.x)
	for i in 13: await cliquer("TirageBouleSuivante", 2)
	check(valeur("TirageBoule") == "14", "%d : Mondial, boule 14" % v.x)
	sans_defilement(v)
	await capture("mondial")
	await cliquer("TirageToutTirer", 2)
	await cliquer("TirageToutTirer", 6)
	check(valeur("TirageBoule") == "24", "%d : Mondial tout tiré" % v.x)
	for p in 6: check((found("TiragePoule%sCompte" % Tirage.lettre(p)) as Label).text == "4/4", "%d : Mondial poule %s complète" % [v.x, Tirage.lettre(p)])
	sans_defilement(v)
	await capture("mondial-fin")
	app._navigate("Bureau")
	await settle(10)
	check(not app.management_ui.has("tirage"), "%d : changer d'écran ferme la cérémonie" % v.x)

func run() -> void:
	var texte := FileAccess.get_file_as_string(OS.get_environment("CD_TIRAGE_FIXTURE"))
	var lu: Variant = JSON.parse_string(texte)
	fixture = lu if lu is Dictionary else {}
	check(not fixture.is_empty(), "Cérémonies du module moteur lues")
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 90000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await command("new_career", {"mode": "world-champ", "club": int(OS.get_environment("CD_TIRAGE_CLUB")), "start": "veille"})
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach):
		if app.coach.profile != null: app.coach.profile.data.enabled = false
		app.coach.close()
	# Le worker sert la section, vide en saison 1 (poules du registre, connues d'avance) et avant le Mondial 2031.
	var servie: Variant = app.model.get("tirages")
	check(servie is Dictionary and servie.get("europe") is Array and servie.get("mondial") is Array, "Le moteur sert model.tirages")
	if servie is Dictionary: check((servie.europe as Array).is_empty() and (servie.mondial as Array).is_empty(), "Saison 1 : aucune cérémonie (poules connues d'avance)")
	check(Tirage.courriers(app.model).is_empty(), "Saison 1 : aucun courrier de tirage")
	# Début de la saison 2 d'une vraie carrière (graine 7, club 0), jouée par le vrai moteur : sauvegarde importée.
	await command("import", {"text": FileAccess.get_file_as_string(OS.get_environment("CD_TIRAGE_SAUVEGARDE"))})
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach): app.coach.close()
	var europe_jeu: Array = app.model.get("tirages", {}).get("europe", []) if app.model.get("tirages") is Dictionary else []
	check(not europe_jeu.is_empty(), "Saison 2 importée : le moteur sert le tirage des coupes")
	check(JSON.stringify(europe_jeu) == JSON.stringify(fixture.get("europe", [])), "Saison 2 : même cérémonie que le worker Node")
	if not fixture.is_empty():
		for v: Vector2i in TAILLES:
			await europe(v)
			await mondial(v)
	print("TIRAGE_CEREMONIE %d controles, %d echec(s)" % [checks, failures.size()])
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
