extends SceneTree
## Bande « Reprise » du Bureau (« où en étais-je ? ») : présente dans la coque, entière aux trois
## tailles, sans texte sous 11 px réels, Bureau sans défilement, un seul aplat doré (celui du Bureau), profil intact.
## Lecture du résumé sur une carrière jouée (copie du profil) : chronométrée, dernier match juste, courrier à traiter = celui du Bureau,
## champ optionnel du défi du conseil, profil identique octet pour octet ; carrière neuve : pas de bande.
## Phases : « normal » (carrière existante rouverte), « plein » (blessés et offre ajoutés au modèle affiché), « vide » (carrière neuve).
## CD_CARTE_CAPTURES=<dossier> : captures `<etat>-<L>x<H>.png`.
const Charte = preload("res://ui/charte.gd")
const Ligne = preload("res://ui/immersive08/office_precedemment.gd")
const Carte = preload("res://ui/immersive08/carte_reprise.gd")
const ContextualFlow = preload("helpers/contextual_flow.gd")
const TAILLES := [Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(1280, 720)]
var app: Control
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	if OS.get_environment("CD_GODOT_DATA_DIR").is_empty():
		quit(2)
		return
	call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		printerr("FAIL: ", message)

func settle() -> void:
	for frame in 10: await process_frame

func wait_model(id: String) -> void:
	var deadline := Time.get_ticks_msec() + 30000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline: await process_frame
	app.timer.stop()
	check(not app.waiting and not app.model.is_empty() and app.bridge.last_response_ok, "Réponse du vrai moteur " + id)
	await settle()

func profil_octets() -> PackedByteArray:
	var base := OS.get_environment("CD_GODOT_DATA_DIR")
	for chemin: String in [base.path_join("donnees.json"), base.path_join("PrototypeGodot").path_join("donnees.json")]:
		if FileAccess.file_exists(chemin): return FileAccess.get_file_as_bytes(chemin)
	return PackedByteArray()

func page() -> Control:
	return app.find_child("ImmersiveOffice", true, false) as Control

func bureau() -> void:
	app.management_ui.erase("fiche_joueur")
	app._navigate("Bureau")
	await settle()
	if is_instance_valid(app.coach) and app.coach.has_method("close") and app.coach.expanded: app.coach.close()
	if is_instance_valid(app.coach): app.coach.fermer_bulle()
	await settle()

func capture(etat: String, taille: Vector2i) -> void:
	var dossier := OS.get_environment("CD_CARTE_CAPTURES")
	if dossier.is_empty(): return
	var sous := dossier
	DirAccess.make_dir_recursive_absolute(sous)
	await RenderingServer.frame_post_draw
	var image := root.get_viewport().get_texture().get_image()
	if image != null: image.save_png("%s/%s-%dx%d.png" % [sous, etat, taille.x, taille.y])

func bande() -> Control:
	return page().find_child("OfficeReprise", true, false) as Control if page() != null else null

func controles(nom: String) -> void:
	await bureau()
	var b := bande()
	check(b != null, "%s : la bande est affichée" % nom)
	if b == null: return
	var rect := b.get_global_rect()
	var vue: Rect2 = app.body_scroll.get_global_rect().grow(1.0)
	check(vue.encloses(rect), "%s : bande dans la zone du Bureau" % nom)
	var barre: VScrollBar = app.body_scroll.get_v_scroll_bar()
	check(barre.max_value - barre.page <= 1.0, "%s : le Bureau tient sans défiler (%.0f / %.0f)" % [nom, barre.max_value, barre.page])
	var defauts: Array[String] = []
	var nb := 0
	for n: Node in b.find_children("*", "Label", true, false):
		var t := n as Label
		# Les initiales d'un écusson appartiennent à l'écusson du jeu : seuls les textes de la bande comptent.
		if t.text.strip_edges().is_empty() or t.get_parent() != b: continue
		nb += 1
		var px := t.get_theme_font_size("font_size") * t.get_global_transform_with_canvas().get_scale().y
		if px < 10.9: defauts.append("« %s » %.1f px" % [t.text, px])
		if not rect.grow(1.0).encloses(t.get_global_rect()): defauts.append("« %s » hors de la bande" % t.text)
	check(nb >= 2, "%s : la bande porte du texte (%d)" % [nom, nb])
	check(defauts.is_empty(), "%s : rien de coupé ni sous 11 px %s" % [nom, str(defauts.slice(0, 5))])
	for n: Node in b.find_children("*", "Panel", true, false):
		var sb := (n as Panel).get_theme_stylebox("panel")
		if sb is StyleBoxFlat: check(not (sb as StyleBoxFlat).bg_color.is_equal_approx(Charte.DORE), "%s : aucun aplat doré dans la bande" % nom)
	for id: String in ["OfficeJournal", "OfficeXv", "OfficeStandings"]:
		var bloc := page().find_child(id, true, false) as Control
		check(bloc != null and bloc.get_global_rect().position.y >= rect.end.y - 1.0 and vue.encloses(bloc.get_global_rect()), "%s : %s sous la bande et entier" % [nom, id])

func par_tailles(etat: String) -> void:
	for taille: Vector2i in TAILLES:
		root.size = taille
		await settle()
		await controles("%s %dx%d" % [etat, taille.x, taille.y])
		await capture(etat, taille)
	root.size = Vector2i(1920, 1080)
	await settle()

func ouvrir_app() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await wait_model("snapshot initial")
	var maximize := Callable(app, "_keep_filled_display")
	if root.size_changed.is_connected(maximize): root.size_changed.disconnect(maximize)
	if root.focus_entered.is_connected(maximize): root.focus_entered.disconnect(maximize)
	root.mode = Window.MODE_WINDOWED

func fin() -> void:
	print("CARTE-REPRISE-BUREAU : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	app.bridge.stop()
	app.queue_free()
	await settle()
	quit(0 if failures.is_empty() else 1)

func run() -> void:
	await ouvrir_app()
	if OS.get_environment("CD_BANDE_PHASE") == "normal": await normal()
	else: await vide()
	await fin()

func normal() -> void:
	check(app._has_career() and app.has_meta(Ligne.META_ARMEE), "Carrière existante reprise, ligne armée")
	var attendu: Variant = JSON.parse_string(OS.get_environment("CD_REPRISE_ATTENDU"))
	check(attendu is Dictionary, "Dernier résultat attendu fourni")
	var avant := profil_octets()
	check(avant.size() > 0, "Profil copié lisible")
	var debut := Time.get_ticks_usec()
	var r := Carte.resume(app)
	var mesure := (Time.get_ticks_usec() - debut) / 1000.0
	print("CARTE-REPRISE lecture du résumé : %.2f ms" % mesure)
	check(mesure < 50.0, "Lecture du résumé sous 50 ms (%.2f ms)" % mesure)
	if attendu is Dictionary: check(str(r.dernier.get("adversaire")) == str(attendu.adversaire) and str(r.dernier.get("score")) == str(attendu.score), "Dernier match = match joué (%s / %s)" % [str(r.dernier), str(attendu)])
	check(not r.prochain.is_empty() and not str(r.prochain.adversaire).is_empty(), "Prochain match nommé (%s)" % str(r.prochain))
	var ouvert: bool = int(app.model.club.get("rank", 0)) > 0 and load("res://ui/immersive08/projection.gd").standings_open(app.model.club)
	check(r.classement.is_empty() != ouvert, "Classement lu quand le classement est ouvert, absent sinon (%s)" % str(r.classement))
	var a_faire: int = load("res://ui/immersive08/office_bureau_socle.gd").messages_essentiels(app).a_faire.size()
	var courrier := 0
	for x: Dictionary in r.attente:
		if str(x.cle) == "courrier": courrier = int(x.n)
	check(courrier == a_faire, "Courrier à traiter = celui du Bureau (%d / %d)" % [courrier, a_faire])
	check(not "null" in Carte.attente_texte(r.attente).to_lower(), "Compteurs sans valeur absente")
	check(r.defi.is_empty(), "Sans défi du conseil dans le modèle : pas de ligne défi")
	var avec_defi: Dictionary = app.model.duplicate(true)
	avec_defi.meta["defiConseil"] = {"titre": "Défi A", "avancement": "2 sur 3"}
	var modele: Dictionary = app.model
	app.model = avec_defi
	check(Carte.resume(app).defi.get("titre") == "Défi A", "Défi du conseil : champ optionnel lu quand présent")
	app.model = modele
	await par_tailles("normal")
	# État plein : trois blessés et une offre à traiter ajoutés au modèle affiché (aucune écriture dans la carrière).
	var sauve: Dictionary = app.model
	var avec: Dictionary = app.model.duplicate(true)
	var n := 0
	for j: Variant in avec.get("squad", []):
		if j is Dictionary and n < 3 and not (j.get("injury") is float and j.injury > 0):
			j["injury"] = 14 + n * 9
			n += 1
	avec["clubLife"] = avec.get("clubLife", {})
	avec.clubLife["affairesTransferts"] = {"affaires": [{"id": "x1", "statut": "a_traiter"}]}
	app.model = avec
	await par_tailles("plein")
	app.model = sauve
	check(profil_octets() == avant, "Profil identique après la lecture et l'affichage (carrière non modifiée)")

func vide() -> void:
	check(app._command("new_career", {"club": 29, "mode": "world-champ"}), "Commande publique new_career")
	await wait_model("new_career")
	await ContextualFlow.settle_club_meetings(app, self, check)
	Ligne.armer(app, true, str(app.model.meta.calendarToday))
	var r := Carte.resume(app)
	print("CARTE-REPRISE-BUREAU vide : visible=", Ligne.visible(app), " resume=", JSON.stringify(r).substr(0, 400), " vide=", Carte.vide(r))
	check(r.dernier.is_empty(), "Carrière neuve : pas de dernier match")
	check(Carte.vide(r), "Carrière neuve : rien à résumer, donc pas de bande")
	for taille: Vector2i in TAILLES:
		root.size = taille
		await settle()
		await bureau()
		check(bande() == null, "vide %dx%d : aucune bande sur une carrière neuve" % [taille.x, taille.y])
		await capture("vide", taille)
	root.size = Vector2i(1920, 1080)
	await settle()
