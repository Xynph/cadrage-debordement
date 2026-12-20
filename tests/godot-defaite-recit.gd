extends SceneTree
## Une défaite laisse une histoire (godot-defaite-recit.cjs) : vraie carrière Monde, le récit écrit par le moteur s'affiche (A) dans la
## fiche du courrier et (C) dans Club › Histoire › Souvenirs, à 1280×720, 1920×1080 et 2560×1440 : rien de coupé, texte ≥ 11 px,
## pas de bulle, un clic mène à l'écran dit.
const Flow = preload("helpers/contextual_flow.gd")
const Souvenirs = preload("res://ui/immersive08/histoire_souvenirs.gd")
const Records = preload("res://ui/immersive08/histoire_records.gd")
var app: Control
var checks := 0
var failures := 0
var etat := "normal"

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

func Souvenirs_donnees() -> Array:
	return load("res://ui/immersive08/recit_defaite.gd").souvenirs(app.model)

func _courrier() -> Dictionary:
	var trouve := {}
	for mail: Dictionary in app.model.get("clubLife", {}).get("clubMail", {}).get("mails", []):
		if str(mail.get("type", "")) == "defaite_recit": trouve = mail
	return trouve

func _noeud(nom: String) -> Control:
	return app.root_content.find_child(nom, true, false) as Control

func _capturer(nom: String) -> void:
	var dossier := OS.get_environment("CD_RECIT_CAPTURES")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	await _settle()
	root.get_texture().get_image().save_png("%s/%s.png" % [dossier, nom])

func _lisible(ou: String, racine: Node) -> void:
	var ecran := Rect2(Vector2.ZERO, Vector2(root.size))
	for etiquette: Label in racine.find_children("*", "Label", true, false):
		if not etiquette.is_visible_in_tree() or etiquette.text.is_empty(): continue
		_check(etiquette.get_theme_font_size("font_size") >= 11, "%s : texte sous 11 px (%s)" % [ou, etiquette.text])
		_check(etiquette.tooltip_text.is_empty(), "%s : bulle au survol (%s)" % [ou, etiquette.text])
		if etiquette.get_theme_font("font") != null and not etiquette.autowrap_mode != TextServer.AUTOWRAP_OFF:
			var police := etiquette.get_theme_font("font")
			var largeur := police.get_string_size(etiquette.text, HORIZONTAL_ALIGNMENT_LEFT, -1, etiquette.get_theme_font_size("font_size")).x
			_check(largeur <= etiquette.size.x + 1.5, "%s : ligne coupée (%s)" % [ou, etiquette.text])
		_check(ecran.grow(2.0).encloses(etiquette.get_global_rect()), "%s : texte hors écran (%s)" % [ou, etiquette.text])

func _courrier_ecran(taille: Vector2i) -> void:
	var mail := _courrier()
	var ou := "%dx%d courrier" % [taille.x, taille.y]
	app._navigate("Réception", false)
	await _settle()
	if not mail.is_empty():
		app._reset_reception(str(mail.id))
		app._render()
		await _settle()
		var fiche := _noeud("InboxRecit")
		_check(fiche != null and fiche.is_visible_in_tree(), ou + " : la fiche du récit remplace la lettre")
		if fiche != null:
			_lisible(ou, fiche)
			for nom: String in ["RecitBulle", "RecitSouvenir", "RecitFiche", "RecitBoutonHistoire", "RecitBoutonFiche"]:
				var n := _noeud(nom)
				_check(n != null and fiche.get_global_rect().grow(2.0).encloses(n.get_global_rect()), "%s : %s dans la fiche" % [ou, nom])
			var vue := _noeud("InboxReadingScroll")
			var bouton := _noeud("RecitBoutonFiche")
			_check(vue == null or bouton == null or vue.get_global_rect().grow(2.0).encloses(bouton.get_global_rect()), ou + " : bouton « Sa fiche » visible sans défiler")
	await _capturer("A-courrier-%s-%d" % [etat, taille.y])

func _histoire_ecran(taille: Vector2i) -> void:
	var ou := "%dx%d souvenirs" % [taille.x, taille.y]
	if Souvenirs_donnees().is_empty():
		var cles: Array = Records.onglets(app).map(func(o: Array) -> String: return str(o[0]))
		_check(not cles.has("souvenirs"), ou + " : onglet masqué tant qu'il n'y a aucun souvenir")
		return
	Souvenirs.viser(app)
	app._navigate("Club", false)
	app._render()
	await _settle()
	var page := _noeud("ClubSouvenirs")
	_check(page != null and page.is_visible_in_tree(), ou + " : la page des souvenirs est affichée")
	if page != null:
		_lisible(ou, page)
		var n: int = Souvenirs_donnees().size()
		var lignes := page.find_children("SouvenirLigne*", "Panel", true, false)
		_check(lignes.size() == mini(n, Souvenirs.LIGNES_MAX), "%s : une ligne par souvenir (%d / %d)" % [ou, lignes.size(), n])
	await _capturer("C-memoire-%s-%d" % [etat, taille.y])

func _run() -> void:
	etat = OS.get_environment("CD_RECIT_ETAT") if not OS.get_environment("CD_RECIT_ETAT").is_empty() else "normal"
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
	var attendu := {"vide": 0, "normal": 1, "plein": 5}[etat] as int
	var mails := 0
	for m: Dictionary in app.model.get("clubLife", {}).get("clubMail", {}).get("mails", []):
		if str(m.get("type", "")) == "defaite_recit": mails += 1
	_check(mails == attendu, "%d récit(s) dans la boîte, %d attendus" % [mails, attendu])
	for taille: Vector2i in [Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(1280, 720)]:
		root.size = taille
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
		await _settle()
		await _courrier_ecran(taille)
		await _histoire_ecran(taille)
	print("RECIT %d controles, %d echec%s" % [checks, failures, "s" if failures > 1 else ""])
	if is_instance_valid(app.bridge): app.bridge.stop()
	quit(1 if failures > 0 else 0)
