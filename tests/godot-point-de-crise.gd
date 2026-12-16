extends SceneTree
## Point de crise (godot-point-de-crise.cjs) : une vraie carrière Monde en série de défaites. Le courrier de Gabi s'affiche
## en fiche dans la Réception, tient à l'écran en 720p, 1080p et 1440p, et chaque bouton fait ce qu'il dit.
const Flow = preload("helpers/contextual_flow.gd")
var app: Control
var checks := 0
var failures := 0

func _initialize() -> void: call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", message)

func _settle() -> void:
	for frame in 6: await process_frame
	if DisplayServer.get_name() != "headless":
		await create_timer(.4).timeout
		await RenderingServer.frame_post_draw

func _attendre() -> void:
	var until := Time.get_ticks_msec() + 120000
	await process_frame
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await _settle()

func _courrier() -> Dictionary:
	for mail: Dictionary in app.model.get("clubLife", {}).get("clubMail", {}).get("mails", []):
		if str(mail.get("type", "")) == "point_crise": return mail
	return {}

func _action(id: String) -> Dictionary:
	var crise: Variant = _courrier().get("crise")
	for a: Dictionary in (crise.get("actions", []) if crise is Dictionary else []):
		if str(a.get("id", "")) == id: return a
	return {}

func _ouvrir(id: String) -> void:
	app._navigate("Réception", false)
	await _settle()
	app._reset_reception(id)
	app._render()
	await _settle()

func _noeud(nom: String) -> Control:
	return app.root_content.find_child(nom, true, false) as Control

func _capturer(nom: String) -> void:
	var dossier := OS.get_environment("CD_CRISE_CAPTURES")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	await _settle()
	root.get_texture().get_image().save_png("%s/%s.png" % [dossier, nom])

func _verifier_ecran(taille: Vector2i, id: String) -> void:
	root.size = taille
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
	await _settle()
	await _ouvrir(id)
	var ou := "%dx%d" % [taille.x, taille.y]
	var fiche := _noeud("InboxCrise")
	_check(fiche != null and fiche.is_visible_in_tree(), ou + " : la fiche du point de crise remplace la lettre")
	if fiche == null: return
	var ecran := Rect2(Vector2.ZERO, Vector2(taille))
	var crise: Dictionary = _courrier().crise
	for a: Dictionary in crise.actions:
		var bouton := _noeud("CriseBouton_" + str(a.id))
		var vue := _noeud("InboxReadingScroll")
		var rangee := _noeud("CriseLigne_" + str(a.id))
		_check(bouton != null and vue != null and vue.get_global_rect().grow(1.0).encloses(bouton.get_global_rect()), "%s : bouton %s visible sans défiler" % [ou, a.id])
		_check(bouton != null and rangee != null and rangee.get_global_rect().grow(1.0).encloses(bouton.get_global_rect()), "%s : bouton %s dans sa ligne %s / %s" % [ou, a.id, str(bouton.get_global_rect()), str(rangee.get_global_rect())])
		_check(bouton != null and ecran.encloses(bouton.get_global_rect()), "%s : bouton %s entier à l'écran %s" % [ou, a.id, str(bouton.get_global_rect()) if bouton != null else "absent"])
	for indicateur: Dictionary in crise.indicateurs:
		var boite := _noeud("CriseIndic_" + str(indicateur.id))
		_check(boite != null and ecran.encloses(boite.get_global_rect()), "%s : chiffre %s à l'écran" % [ou, indicateur.id])
	var replique := _noeud("CriseReplique") as Label
	_check(replique != null and replique.text == str(crise.gabi) and replique.get_visible_line_count() >= replique.get_line_count(), ou + " : réplique de Gabi entière")
	for etiquette: Label in fiche.find_children("*", "Label", true, false):
		_check(etiquette.get_theme_font_size("font_size") >= 11, "%s : texte sous 11 px (%s)" % [ou, etiquette.text])
		_check(etiquette.tooltip_text.is_empty(), "%s : bulle au survol (%s)" % [ou, etiquette.text])
	for etiquette: Label in fiche.find_children("CriseTexte_*", "Label", true, false):
		var police := etiquette.get_theme_font("font")
		var largeur := police.get_string_size(etiquette.text, HORIZONTAL_ALIGNMENT_LEFT, -1, etiquette.get_theme_font_size("font_size")).x
		_check(largeur <= etiquette.size.x + 1.0, "%s : ligne coupée (%s)" % [ou, etiquette.text])
	await _capturer("point-de-crise-%d" % taille.y)

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await _settle()
	await Flow.settle_club_meetings(app, self, _check)
	if is_instance_valid(app.coach):
		if app.coach.profile != null: app.coach.profile.data.enabled = false
		app.coach.close()
	app._clear_dialogs()
	var mail := _courrier()
	_check(not mail.is_empty(), "le courrier « point de crise » est dans la boîte")
	_check(app.model.get("clubLife", {}).get("clubMail", {}).get("pointCrise") is Dictionary, "la série en cours est signalée à Gabi")
	if mail.is_empty():
		print("POINT_CRISE %d controles, %d echecs" % [checks, failures])
		quit(1)
		return
	var id := str(mail.id)
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]:
		await _verifier_ecran(taille, id)
	# Chaque ligne libre : un clic, et elle passe à « fait ».
	for ligne: String in ["entrainement", "plan", "xv"]:
		if str(_action(ligne).get("etat", "")) != "libre": continue
		await _ouvrir(id)
		var bouton := _noeud("CriseBouton_" + ligne) as Button
		_check(bouton != null and not bouton.disabled, ligne + " : bouton actif")
		if bouton == null or bouton.disabled: continue
		bouton.pressed.emit()
		await _attendre()
		_check(str(_action(ligne).get("etat", "")) == "fait", "%s : fait après le clic (%s)" % [ligne, str(_action(ligne))])
		await _ouvrir(id)
		var fait := _noeud("CriseBouton_" + ligne) as Button
		_check(fait != null and fait.disabled and fait.text == "✓ Fait", ligne + " : la ligne affiche « ✓ Fait »")
	await _ouvrir(id)
	await _capturer("point-de-crise-apres-1080")
	if str(_action("vestiaire").get("etat", "")) == "libre":
		var reunir := _noeud("CriseBouton_vestiaire") as Button
		_check(reunir != null and not reunir.disabled, "vestiaire : bouton actif")
		if reunir != null:
			reunir.pressed.emit()
			await _attendre()
			var groupe: Variant = app.model.get("clubLife", {}).get("conversationsGroupe", {}).get("courante")
			_check(groupe is Dictionary and not bool(groupe.get("fini", false)), "vestiaire : la réunion du groupe est ouverte")
			await _capturer("point-de-crise-vestiaire-1080")
	print("POINT_CRISE %d controles, %d echec%s" % [checks, failures, "s" if failures > 1 else ""])
	if is_instance_valid(app.bridge): app.bridge.stop()
	quit(1 if failures > 0 else 0)
