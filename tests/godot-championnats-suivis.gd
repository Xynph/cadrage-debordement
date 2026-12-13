extends SceneTree
## Championnats suivis dans le vrai jeu (profil préparé par tests/godot-championnats-suivis.cjs) :
## fenêtre de choix avec la « Vitesse de jeu estimée » en 5 étoiles aux couleurs d'état du
## carnet, mise à jour en direct, bouton « Choix automatique selon ton PC », puis classement
## d'un championnat en consultation (bandeau « CONSULTATION »). Captures 1920×1080.
const LeagueDetail = preload("res://ui/league_detail_view.gd")
const G = preload("res://ui/carnet_skin.gd")
const C = preload("res://ui/immersive08/components.gd")
var app: Control
var sortie := OS.get_environment("CD_SUIVIS_OUTPUT")
var echecs: Array[String] = []
var controles := 0
var mesures: Dictionary = {}

func _initialize() -> void: call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs.append(message)
		printerr("FAIL: ", message)

func poser(images := 6) -> void:
	for i in images: await process_frame

func attendre_moteur() -> void:
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	verifier(not app.waiting and app.bridge.last_response_ok, "réponse du vrai moteur : " + str(app.last_error))
	await poser(10)

func capture(nom: String) -> void:
	await poser(14)
	if DisplayServer.get_name() == "headless" or sortie.is_empty(): return
	verifier(root.get_texture().get_image().save_png(sortie.path_join(nom + ".png")) == OK, "capture " + nom)

func jauge(conteneur: Node, cas: String, suivis: Array, attente: bool = false) -> void:
	var bloc := conteneur.find_child("LeagueDetailGauge", true, false)
	verifier(bloc != null, cas + " : jauge visible")
	if bloc == null: return
	var etoiles := bloc.find_child("LeagueDetailStars", true, false) as Control
	verifier(etoiles != null and etoiles.get_child_count() == 5, cas + " : 5 étoiles")
	if etoiles == null: return
	var n := int(etoiles.get_meta("stars", -1))
	var couts: Dictionary = LeagueDetail.benchmark(app).get("costs", {})
	var attendu := 0 if attente else int(LeagueDetail.estimate(couts, suivis).get("stars", -1))
	verifier(n == attendu, cas + " : cran attendu %d, affiché %d" % [attendu, n])
	verifier(n == 0 if attente else n >= 1 and n <= 5, cas + " : étoiles allumées (%d)" % n)
	var pleines := 0
	var couleurs := [G.GOOD, G.GOLD, G.ALERT, C.MINT, C.GOLD, C.ALERT]
	for e: Node in etoiles.get_children():
		var etoile := e as Label
		if etoile.text == "★":
			pleines += 1
			var teinte := etoile.get_theme_color("font_color")
			verifier(teinte in couleurs, cas + " : couleur d'état du thème (%s)" % teinte.to_html())
		else:
			verifier(etoile.text == "☆", cas + " : étoile vide")
			verifier(etoile.get_theme_color("font_color") in [G.LINE, Color(C.MUTED, .55)], cas + " : étoile grisée")
	verifier(pleines == n, cas + " : %d étoiles pleines affichées pour %d" % [pleines, n])
	var textes: Array[String] = []
	for label: Node in bloc.find_children("*", "Label", true, false):
		if label.get_parent() != etoiles: textes.append((label as Label).text)
	verifier(textes in [["VITESSE DE JEU ESTIMÉE"], ["Vitesse de jeu estimée"], ["Vitesse estimée"]], cas + " : seul le titre accompagne les étoiles")
	verifier(etoiles.tooltip_text.is_empty(), cas + " : aucune phrase au survol de la jauge")
	mesures[cas] = {"etoiles": n}

func variantes_jauge(suivis: Array, attente: bool) -> void:
	for variante: Array in [["claire", false, false], ["sombre", true, false], ["compacte", true, true]]:
		var conteneur := VBoxContainer.new()
		LeagueDetail.gauge(conteneur, app, suivis, variante[1], variante[2])
		jauge(conteneur, variante[0] + ("-attente" if attente else "-mesuree"), suivis, attente)
		conteneur.free()

func cochees(dialogue: Node) -> Array:
	var ids: Array = []
	for c: Node in dialogue.find_children("LeagueDetail_*", "CheckBox", true, false):
		if (c as CheckBox).button_pressed: ids.append(str(c.name).trim_prefix("LeagueDetail_"))
	return ids

func executer() -> void:
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await attendre_moteur()
	if app.timer: app.timer.stop()
	var suivi: Dictionary = app.model.get("clubLife", {}).get("leagueDetail", {})
	verifier(bool(suivi.get("configured", false)), "réglage des championnats suivis présent")
	verifier(str(suivi.get("own", "")) == "elite", "championnat du club : élite")
	# Mesure de la machine (mise en cache dans le profil par le moteur).
	LeagueDetail.request_benchmark(app, true); await poser(4); await attendre_moteur()
	verifier(not LeagueDetail.benchmark(app).is_empty(), "banc d'essai reçu")
	app.settings(); await poser(10)
	var reglages := app.find_child("PreferencesLeagueSpeed", true, false)
	verifier(reglages != null, "jauge dans les Réglages")
	if reglages != null: jauge(reglages, "reglages", ["elite"])
	LeagueDetail.open_career(app); await poser(20)
	var dialogue := app.get_node_or_null("LeagueDetailDialog")
	verifier(dialogue != null, "fenêtre des championnats suivis")
	if dialogue == null:
		print("SUIVIS ", JSON.stringify({"controles": controles, "failures": echecs, "mesures": mesures}))
		quit(1)
		return
	var cases := dialogue.find_children("LeagueDetail_*", "CheckBox", true, false)
	verifier(cases.size() >= 9, "une case par championnat (%d)" % cases.size())
	var mien := dialogue.find_child("LeagueDetail_elite", true, false) as CheckBox
	verifier(mien != null and mien.disabled and mien.button_pressed, "championnat du club coché et verrouillé")
	var loin := 0
	for l: Node in dialogue.find_children("*", "Label", true, false):
		if (l as Label).text == "CONSULTATION": loin += 1
	verifier(loin >= 8, "championnats en consultation signalés (%d)" % loin)
	jauge(dialogue, "defaut", cochees(dialogue))
	for l: Node in dialogue.find_children("*", "Label", true, false):
		var texte := (l as Label).text
		verifier(not texte.contains("Ta machine") and not texte.contains("Estimation mesurée"), "aucun détail sur la machine")
	await capture("championnats-suivis-defaut")
	for b: Node in dialogue.find_children("*", "Button", true, false):
		if (b as Button).text == "Tout en détail": (b as Button).pressed.emit()
	await poser(10)
	jauge(dialogue, "tout", cochees(dialogue))
	verifier(cochees(dialogue).size() >= 9, "tout en détail : toutes les cases cochées")
	verifier(int(mesures.get("tout", {}).get("etoiles", 0)) <= int(mesures.get("defaut", {}).get("etoiles", 0)), "jauge mise à jour : jamais plus rapide avec plus de championnats")
	await capture("championnats-suivis-tout")
	var relancer := dialogue.find_child("LeagueDetailMeasure", true, false) as Button
	verifier(relancer != null, "commande pour mesurer à nouveau")
	var avant_mesure := cochees(dialogue)
	if relancer != null:
		var rangee := dialogue.find_child("LeagueDetailStars", true, false)
		relancer.pressed.emit()
		jauge(dialogue, "mesure-en-cours", avant_mesure, true)
		verifier(rangee != null and rangee == dialogue.find_child("LeagueDetailStars", true, false), "mêmes emplacements pendant la mesure")
		variantes_jauge(avant_mesure, true)
		await attendre_moteur()
		verifier(is_instance_valid(dialogue) and dialogue == app.get_node_or_null("LeagueDetailDialog"), "même fenêtre après la mesure")
		if not is_instance_valid(dialogue):
			quit(1)
			return
		verifier(cochees(dialogue) == avant_mesure, "choix en cours conservés après la mesure")
		jauge(dialogue, "mesure-terminee", avant_mesure)
		verifier(rangee != null and rangee == dialogue.find_child("LeagueDetailStars", true, false), "mêmes emplacements après la mesure")
		variantes_jauge(avant_mesure, false)
	# Choix automatique : mêmes championnats que le moteur (league-detail.cjs autoChoice) pour cette machine.
	var auto := dialogue.find_child("LeagueDetailAuto", true, false) as Button
	verifier(auto != null and not auto.disabled, "bouton « Choix automatique selon ton PC »")
	if auto: auto.pressed.emit()
	await poser(10)
	var costs: Dictionary = LeagueDetail.benchmark(app).get("costs", {})
	var attendu: Array = costs.get("auto", {}).get("elite", ["elite"])
	var obtenu := cochees(dialogue)
	obtenu.sort(); attendu = attendu.duplicate(); attendu.sort()
	verifier(obtenu == attendu, "choix automatique %s, moteur %s" % [obtenu, attendu])
	jauge(dialogue, "auto", cochees(dialogue))
	var cible := int(costs.get("autoTarget", 4))
	verifier(attendu.size() == 1 or int(mesures.get("auto", {}).get("etoiles", 0)) >= cible, "choix automatique : au moins %d étoiles ou le seul championnat du club" % cible)
	await capture("championnats-suivis-auto")
	(dialogue as Window).hide(); dialogue.queue_free(); await poser(6)
	# Classement d'un championnat suivi de loin : bandeau et légende des statistiques.
	app._navigate("Classements"); await poser(30)
	var onglet := app.find_child("StandingsDivision_prem", true, false) as Button
	verifier(onglet != null, "onglet de la PREM dans les classements")
	if onglet: onglet.pressed.emit()
	await poser(30)
	var bandeau := app.find_child("CompetitionFollowedFromAfar", true, false)
	verifier(bandeau != null, "bandeau « consultation » sur le classement de la PREM")
	await capture("championnats-suivis-classement-prem")
	var retour := app.find_child("StandingsDivision_elite", true, false) as Button
	if retour: retour.pressed.emit()
	await poser(30)
	verifier(app.find_child("CompetitionFollowedFromAfar", true, false) == null, "pas de bandeau sur le championnat du club")
	print("SUIVIS ", JSON.stringify({"affichage": DisplayServer.get_name(), "controles": controles, "failures": echecs, "mesures": mesures}))
	quit(0 if echecs.is_empty() else 1)
