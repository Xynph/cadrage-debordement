extends SceneTree
## Veille du derby (godot-veille-derby-capture.cjs) : le courrier de Gabi ouvert à la Réception et l'écho « veille » au
## tableau des duels, pour chaque proposition (CD_VEILLE_VARIANTES : avant, A, B, C), aux trois tailles.
## Pour A (recommandée) : état « vide » (rival jamais rencontré : premier duel) et « plein » (cinq derniers duels,
## données d'affichage seulement, comme le « chargé » de godot-rivalites.gd).
const Flow = preload("helpers/contextual_flow.gd")
const Veille = preload("res://ui/immersive08/reception_veille.gd")
const TAILLES := {"720p": Vector2i(1280, 720), "1080p": Vector2i(1920, 1080), "1440p": Vector2i(2560, 1440)}
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_VEILLE_CAPTURES")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)
func settle(frames := 8) -> void:
	for frame in frames: await process_frame
func wait_worker(limit_ms := 120000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
func found(id: String) -> Control: return app.find_child(id, true, false) as Control

func taille(v: Vector2i) -> void:
	root.mode = Window.MODE_WINDOWED
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		root.borderless = true
	root.size = v
	root.content_scale_size = v
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_size(v)
		await create_timer(0.5).timeout
	await settle(6)
	app._render(false)
	await settle(16)

func capture(dossier: String, nom: String) -> void:
	if captures.is_empty() or DisplayServer.get_name() == "headless": return
	if is_instance_valid(app.coach):
		if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
		app.coach.close()
	await settle(16)
	await create_timer(1.0).timeout
	DirAccess.make_dir_recursive_absolute(captures.path_join(dossier))
	var image := root.get_texture().get_image()
	check(image != null and image.get_size() == root.size, "Capture %s/%s : taille %s" % [dossier, nom, str(image.get_size()) if image != null else "-"])
	check(image != null and image.save_png(captures.path_join(dossier).path_join(nom + ".png")) == OK, "Capture %s/%s" % [dossier, nom])

func veilles() -> Array:
	var out: Array = []
	for mail: Dictionary in app.model.get("clubLife", {}).get("clubMail", {}).get("mails", []):
		if str(mail.get("type", "")) == "veille_derby": out.append(mail)
	return out

func courrier(passe: bool) -> Dictionary:
	for mail: Dictionary in veilles():
		if (mail.get("vars", {}) as Dictionary).has("dernierPour") == passe: return mail
	return {}

func ouvrir(mail: Dictionary) -> void:
	app._clear_dialogs()
	app._reset_reception(str(mail.id))
	app._navigate("Réception", false)
	await settle(8)
	app._render()
	await settle(12)

func rivalites(mail: Dictionary) -> void:
	app._clear_dialogs()
	var own := int(app.model.club.id)
	var opp := int(mail.club)
	app.management_ui["rivalry"] = {"selected_pair": "%d:%d" % [mini(own, opp), maxi(own, opp)]}
	app._navigate("Rivalités")
	await settle(14)

## Plus petit corps de texte visible sous `racine`, en pixels de fenêtre.
func plus_petit(racine: Node) -> float:
	var mini := 99.0
	if racine == null: return mini
	for n: Node in racine.find_children("*", "Label", true, false):
		var l := n as Label
		if l.is_visible_in_tree() and not l.text.strip_edges().is_empty():
			mini = minf(mini, l.get_theme_font_size("font_size") * l.get_global_transform().get_scale().x)
	return mini

func controle_courrier(v: String, nom: String, cle: String) -> void:
	var bloc := found("InboxVeille" + v)
	if v == "avant":
		check(found("InboxMessageText") != null, nom + " : lettre actuelle")
		return
	check(bloc != null and bloc.is_visible_in_tree(), nom + " : bloc de la variante")
	if bloc == null: return
	var seuil := 11.0 if cle == "720p" else 13.0
	var p := plus_petit(bloc)
	check(p >= seuil, nom + " : texte ≥ %d px (%.1f)" % [seuil, p])
	var bulles := bloc.find_children("*", "Control", true, false).filter(func(c: Control): return not c.tooltip_text.is_empty())
	check(bulles.is_empty(), nom + " : aucune bulle au survol (%d)" % bulles.size())
	var lecture := found("InboxReadingScroll")
	check(lecture != null and lecture.get_global_rect().grow(2).encloses(bloc.get_global_rect()), nom + " : bloc entier sans défiler (%s dans %s)" % [bloc.get_global_rect(), lecture.get_global_rect() if lecture != null else Rect2()])
	var zone: Rect2 = app.body_scroll.get_global_rect().grow(2)
	check(zone.encloses(bloc.get_global_rect()), nom + " : bloc dans l'écran (%s dans %s)" % [bloc.get_global_rect(), zone])

func variante(v: String, avec: Dictionary) -> void:
	OS.set_environment("CD_VEILLE_VARIANTE", "" if v == "avant" else v)
	check(Veille.variante() == ("" if v == "avant" else v), "Variante lue · " + v)
	for cle: String in ["1080p", "1440p", "720p"]:
		await taille(TAILLES[cle])
		await ouvrir(avec)
		controle_courrier(v, "%s courrier %s" % [v, cle], cle)
		await capture(v, "courrier-" + cle)
		await rivalites(avec)
		var echo := {"A": "RivalryRowNext*Demain", "B": "RivalryVeilleLisere", "C": "RivalryVeillePoint"}
		if echo.has(v): check(not app.find_children(echo[v], "", true, false).is_empty(), "%s duels %s : écho de la veille" % [v, cle])
		await capture(v, "duels-" + cle)

## Clic direct : le bandeau mène au tableau des duels, l'écusson adverse à sa fiche.
func clics(avec: Dictionary) -> void:
	OS.set_environment("CD_VEILLE_VARIANTE", "A")
	await ouvrir(avec)
	var lien := found("VeilleBandeauLien") as Button
	check(lien != null, "A : bandeau cliquable")
	if lien != null:
		lien.pressed.emit()
		await settle(14)
		check(app.route == "Rivalités", "A : le bandeau ouvre les Rivalités (%s)" % app.route)
	await ouvrir(avec)
	var eux := found("VeilleEcussonEuxLien") as Button
	if eux != null:
		eux.pressed.emit()
		await wait_worker()
		check(app.route == app.Immersive.ClubSheet.ROUTE, "A : l'écusson ouvre la fiche du club (%s)" % app.route)

func run() -> void:
	root.size = Vector2i(1920, 1080)
	create_timer(1300.0).timeout.connect(func():
		printerr("FAIL: parcours non terminé")
		quit(1))
	var scene: PackedScene = load("res://main.tscn")
	app = scene.instantiate()
	if app.get_script() == null or not (app.get_script() as GDScript).can_instantiate():
		printerr("FAIL: le jeu ne compile pas")
		quit(1)
		return
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	await wait_worker()
	# Le jeu remplit l'écran de lui-même (plein écran) : on garde la taille demandée pour les captures.
	for forced: Signal in [root.size_changed, root.focus_entered]:
		if forced.is_connected(app._keep_filled_display): forced.disconnect(app._keep_filled_display)
	await Flow.settle_club_meetings(app, self, check)
	await wait_worker()
	if is_instance_valid(app.coach):
		app.coach.close()
		if app.coach.profile != null: app.coach.profile.data.enabled = false
	var avec := courrier(true)
	var sans := courrier(false)
	check(not avec.is_empty() and not sans.is_empty(), "Deux courriers de veille (%d)" % veilles().size())
	if avec.is_empty():
		print("VEILLE %d controles, %d echec(s)" % [checks, failures.size()])
		quit(1)
		return
	print("VEILLE courrier " + JSON.stringify(avec.get("vars", {})))
	var paire := Veille.duel(app, avec.club)
	check(paire.get("veille", false) == true, "Projection : la paire porte veille:true (%s)" % str(paire.keys()))
	for v: String in OS.get_environment("CD_VEILLE_VARIANTES").split(",", false):
		await variante(v.strip_edges(), avec)
	# Variante recommandée : vide (premier duel) et plein (cinq derniers duels, affichage seulement).
	OS.set_environment("CD_VEILLE_VARIANTE", "A")
	for cle: String in ["1080p", "720p"]:
		await taille(TAILLES[cle])
		if not sans.is_empty():
			await ouvrir(sans)
			controle_courrier("A", "A vide " + cle, cle)
			check(found("VeillePremier") != null and found("VeillePastille0") == null, "A vide %s : premier duel, sans pastilles" % cle)
			await capture("A", "etat-vide-" + cle)
	var garde: Dictionary = app.model.duplicate(true)
	for mail: Dictionary in veilles():
		if mail.id == avec.id:
			mail.vars.cinq = "VDVNV"
			mail.vars.bilanV = 6
			mail.vars.bilanN = 1
			mail.vars.bilanD = 3
	for cle: String in ["1080p", "720p"]:
		await taille(TAILLES[cle])
		await ouvrir(avec)
		check(found("VeillePastille4") != null, "A plein %s : cinq pastilles" % cle)
		controle_courrier("A", "A plein " + cle, cle)
		await capture("A", "etat-plein-" + cle)
	app.model = garde
	await clics(avec)
	print("VEILLE %d controles, %d echec(s)" % [checks, failures.size()])
	quit(1 if not failures.is_empty() else 0)
