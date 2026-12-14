extends SceneTree
## Ligne « Précédemment » du Bureau (proposition A de Léo, 14/12/2026) : une seule ligne au-dessus de la rangée d'accès,
## à la reprise d'une carrière, jamais sur une carrière neuve, partie au premier « Continuer » ; 1280×720, 1920×1080 et
## 2560×1440 sans rien de coupé ni sous 12 px réels, sans bulle ni doré plein ; les courriers mènent à la Réception.
## Phase « creer » : carrière neuve, puis modèles joués posés sur l'interface. Phase « recharger » : même profil rouvert.
## CD_PREC_MODELE=<json> : modèle joué par le moteur Node ; CD_PREC_CAPTURES=<dossier> : captures (affichage réel).
const Charte = preload("res://ui/charte.gd")
const ContextualFlow = preload("helpers/contextual_flow.gd")
const Ligne = preload("res://ui/immersive08/office_precedemment.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]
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

func page() -> Control:
	return app.find_child("ImmersiveOffice", true, false) as Control

func bureau() -> void:
	app.management_ui.erase("fiche_joueur")
	app._navigate("Bureau")
	await settle()
	if is_instance_valid(app.coach) and app.coach.has_method("close") and app.coach.expanded: app.coach.close()
	if is_instance_valid(app.coach): app.coach.fermer_bulle()
	await settle()

func capture(nom: String) -> void:
	var dossier := OS.get_environment("CD_PREC_CAPTURES")
	if dossier.is_empty(): return
	DirAccess.make_dir_recursive_absolute(dossier)
	await RenderingServer.frame_post_draw
	var image := root.get_viewport().get_texture().get_image()
	if image != null: image.save_png("%s/%s.png" % [dossier, nom])

func ligne() -> Control:
	return page().find_child("OfficePrecedemment", true, false) as Control if page() != null else null

func controles(nom: String) -> void:
	await bureau()
	var l := ligne()
	print("PRECEDEMMENT ", nom, " ligne=", l != null)
	check(l != null, "%s : la ligne est affichée" % nom)
	if l == null: return
	var rect := l.get_global_rect()
	var acces := page().find_child("OfficeAcces", true, false) as Control
	var journal := page().find_child("OfficeJournal", true, false) as Control
	check(acces != null and rect.end.y <= acces.get_global_rect().position.y + 1.0, "%s : la ligne est au-dessus de la rangée d'accès" % nom)
	check(journal != null and rect.end.y <= journal.get_global_rect().position.y + 1.0, "%s : la ligne ne recouvre aucun bloc" % nom)
	var vue: Rect2 = app.body_scroll.get_global_rect().grow(1.0)
	check(vue.encloses(rect), "%s : ligne dans la zone du Bureau" % nom)
	var barre: VScrollBar = app.body_scroll.get_v_scroll_bar()
	check(barre.max_value - barre.page <= 1.0, "%s : le Bureau tient sans défiler (%.0f / %.0f)" % [nom, barre.max_value, barre.page])
	# Rien de coupé, rien sous 12 px réels, tout dans la ligne.
	var defauts: Array[String] = []
	var nb_textes := 0
	for n: Node in l.find_children("*", "Label", true, false):
		var t := n as Label
		if t.text.strip_edges().is_empty(): continue
		nb_textes += 1
		var px := t.get_theme_font_size("font_size") * t.get_global_transform_with_canvas().get_scale().y
		if px < 11.9: defauts.append("« %s » %.1f px" % [t.text, px])
		if not rect.grow(1.0).encloses(t.get_global_rect()): defauts.append("« %s » hors de la ligne %s / %s" % [t.text, t.get_global_rect(), rect])
		var police: Font = t.get_theme_font("font")
		if police.get_string_size(t.text, HORIZONTAL_ALIGNMENT_LEFT, -1, t.get_theme_font_size("font_size")).x > t.size.x + 1.0: defauts.append("« %s » coupé" % t.text)
	check(nb_textes >= 2, "%s : la ligne porte du texte (%d)" % [nom, nb_textes])
	check(defauts.is_empty(), "%s : textes de 12 px réels au moins, rien de coupé %s" % [nom, str(defauts.slice(0, 5))])
	# Pas de bulle, pas de phrase explicative, un seul aplat doré par écran : aucun aplat doré dans la ligne.
	for b: Node in l.find_children("*", "Button", true, false): check((b as Button).tooltip_text.is_empty(), "%s : pas de bulle au survol" % nom)
	for n: Node in l.find_children("*", "ColorRect", true, false): check(not (n as ColorRect).color.is_equal_approx(Charte.DORE), "%s : aucun aplat doré dans la ligne" % nom)
	for n: Node in l.find_children("*", "Panel", true, false):
		var sb := (n as Panel).get_theme_stylebox("panel")
		if sb is StyleBoxFlat: check(not (sb as StyleBoxFlat).bg_color.is_equal_approx(Charte.DORE), "%s : aucun aplat doré dans la ligne" % nom)
	# Le reste du Bureau reste lisible : colonnes, classement et infirmerie gardent leur place sous la ligne.
	for id: String in ["OfficeJournal", "OfficeXv", "OfficeStandings", "OfficeCalendar", "OfficeFixture"]:
		var bloc := page().find_child(id, true, false) as Control
		check(bloc != null and bloc.get_global_rect().position.y >= rect.end.y - 1.0 and vue.encloses(bloc.get_global_rect()), "%s : %s sous la ligne et entier" % [nom, id])

func par_tailles(nom: String) -> void:
	for taille: Vector2i in TAILLES:
		root.size = taille
		await settle()
		await controles("%s %dx%d" % [nom, taille.x, taille.y])
		await capture("%s-%dx%d" % [nom.replace(" ", "-"), taille.x, taille.y])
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
	print("PRECEDEMMENT : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	app.bridge.stop()
	app.queue_free()
	await settle()
	quit(0 if failures.is_empty() else 1)

func run() -> void:
	await ouvrir_app()
	if OS.get_environment("CD_PREC_PHASE") == "recharger": await recharger()
	else: await creer()
	await fin()

## Phase 2 : le profil existant (carrière neuve de la phase 1) est rouvert : la ligne est armée au chargement, mais une
## carrière toute neuve n'a rien à dire : aucune ligne.
func recharger() -> void:
	check(app._has_career(), "Rechargement : la carrière existante est reprise")
	check(app.has_meta(Ligne.META_ARMEE), "Rechargement : la ligne est armée au chargement")
	await bureau()
	check(ligne() == null, "Rechargement d'une carrière toute neuve : rien du tout à l'écran")

func creer() -> void:
	check(app._command("new_career", {"club": 29, "mode": "world-champ"}), "Commande publique new_career")
	await wait_model("new_career")
	await ContextualFlow.settle_club_meetings(app, self, check)
	check(not app.has_meta(Ligne.META_ARMEE), "Nouvelle carrière : la ligne n'est pas armée")
	await bureau()
	check(ligne() == null and not app.model.has("precedemment"), "Carrière neuve : rien du tout")
	var reel: Dictionary = app.model
	var chemin := OS.get_environment("CD_PREC_MODELE")
	check(not chemin.is_empty() and FileAccess.file_exists(chemin), "Modèle joué fourni")
	var joue: Variant = JSON.parse_string(FileAccess.get_file_as_string(chemin))
	if not joue is Dictionary: return
	# Carrière rechargée : ligne armée, modèle joué par le vrai moteur.
	app.model = joue
	Ligne.armer(app, false)
	await bureau()
	check(ligne() == null, "Ligne non armée : rien (elle n'apparaît qu'à la reprise)")
	Ligne.armer(app, true)
	await par_tailles("reprise")
	# Les courriers à traiter mènent à la Réception ; la ligne ne bloque rien.
	var p: Dictionary = joue.precedemment
	var avec_courriers := not (p.get("attente", []) as Array).is_empty()
	if avec_courriers:
		var bouton := ligne().find_child("OfficePrecedemmentOuvrir", true, false) as Button
		check(bouton != null, "Courriers à traiter : entrée vers la Réception")
		if bouton != null: bouton.pressed.emit()
		await settle()
		check(app.route == "Réception", "Les courriers à traiter mènent à la Réception (%s)" % app.route)
		await bureau()
	# Variantes d'affichage : défaite, nul, courriers nombreux, rien que des courriers, rien que le résultat.
	var base: Dictionary = (p.duplicate(true))
	var variantes := {
		"defaite": {"dernier": {"issue": "defaite", "resultat": "Défaite", "adversaire": "Clermont-Ferrand Volcans XV", "score": "10 – 12", "competition": "Élite française · J12", "essaisTexte": "1 essai à 2"}, "attente": [{"type": "courrier", "n": 8, "texte": "8 courriers à traiter"}]},
		"nul-un-courrier": {"dernier": {"issue": "nul", "resultat": "Match nul", "adversaire": "Montpellier Garrigues Hérault XV", "score": "15 – 15", "competition": "Élite française · J3", "essaisTexte": "2 essais à 2"}, "attente": [{"type": "courrier", "n": 1, "texte": "1 courrier à traiter"}]},
		"courriers-seuls": {"dernier": null, "attente": [{"type": "courrier", "n": 27, "texte": "27 courriers à traiter"}]},
		"resultat-seul": {"attente": []},
	}
	for nom: String in variantes:
		var v: Dictionary = base.duplicate(true)
		for k: String in variantes[nom]: v[k] = variantes[nom][k]
		var copie: Dictionary = joue.duplicate(true)
		copie.precedemment = v
		app.model = copie
		await par_tailles(nom)
	# Premier « Continuer » : la ligne s'efface (Ligne retirée par continue_payload), l'état de la carrière n'est pas touché.
	app.model = joue
	Ligne.armer(app, true)
	await bureau()
	check(ligne() != null, "Avant « Continuer » : la ligne est là")
	var avant := JSON.stringify(joue)
	app._continue_payload(str((joue.meta as Dictionary).get("calendarToday", "")))
	check(not app.has_meta(Ligne.META_ARMEE), "Premier « Continuer » : la ligne est retirée")
	await bureau()
	check(ligne() == null, "Après « Continuer » : plus de ligne")
	check(JSON.stringify(app.model) == avant, "Le modèle de la carrière n'est pas modifié par la ligne")
	app.model = reel
