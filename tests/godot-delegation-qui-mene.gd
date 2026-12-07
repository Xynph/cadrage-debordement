extends SceneTree
## « Qui mène le match ? » (maquette avant-match-delegation C) : deux visages (Moi, Gabi), le survol montre ce qu'on
## recevra sans rien envoyer au moteur, « Annuler » revient à l'avant-match, un clic sur « Moi » donne le coup d'envoi ;
## la page tient sans défilement à 1280 × 720, 1920 × 1080 et 2560 × 1440. Godot réel + worker réel, carrière Monde.
## (La délégation par « Gabi » est jouée jusqu'au bout par godot-delegue-composition et godot-retouches-coherence.)
## Captures (hors CI) : CD_DELEGATION_CAPTURES=<dossier> sous un affichage réel. Imprime DELEGATION_QUI {checks, failures}.
const Flow = preload("helpers/contextual_flow.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func settle(frames := 8) -> void:
	if DisplayServer.get_name() != "headless": await create_timer(.4).timeout
	for frame in frames: await process_frame

func wait_engine() -> void:
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func noeud(nom: String) -> Control:
	return app.find_child(nom, true, false) as Control

func capture(id: String) -> void:
	var dossier := OS.get_environment("CD_DELEGATION_CAPTURES")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	await create_timer(.8).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dossier.path_join("%s-%dx%d.png" % [id, root.size.x, root.size.y]))

func ouvrir() -> bool:
	app._navigate("Match"); await settle(12)
	await wait_engine()
	var bouton := noeud("MatchOpenDelegation") as Button
	if noeud("MatchDelegationPage") == null:
		check(bouton != null and bouton.is_visible_in_tree() and not bouton.disabled, "« Déléguer le match » actif : " + (bouton.tooltip_text if bouton != null else "absent"))
		if bouton == null or bouton.disabled: return false
		bouton.pressed.emit(); await settle(16)
	check(noeud("MatchDelegationPage") != null, "La page « Qui mène le match ? » s'ouvre")
	return noeud("MatchDelegationPage") != null

## Tout est à l'écran, sans défilement ni débordement.
func tient(taille: Vector2i) -> void:
	var page := noeud("MatchDelegationPage")
	var cadre := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	# La liste de la feuille de match porte son propre menu (fenêtre) : lui seul peut défiler.
	var defilements := page.find_children("*", "ScrollContainer", true, false).filter(func(s: Node): return (s as Control).is_visible_in_tree() and (s as Control).get_window() == root)
	check(defilements.is_empty(), "%s : aucun défilement %s" % [taille, defilements])
	for nom in ["MatchPageBack", "MatchPrematchDate", "MatchDelegationHome", "MatchDelegationAway", "MatchDelegationInfos", "MatchPageTitle",
			"MatchDelegationPastilles", "MatchDelegationMoi", "MatchDelegationConfirm", "MatchDelegationApercu", "FeuilleMode", "MatchDelegationCancel", "MatchOpenHelp"]:
		var bloc := noeud(nom)
		check(bloc != null and bloc.is_visible_in_tree(), "%s : %s visible" % [taille, nom])
		if bloc != null: check(cadre.grow(1.0).encloses(bloc.get_global_rect()), "%s : %s dans l'écran (%s)" % [taille, nom, bloc.get_global_rect()])
	var apercu := noeud("MatchDelegationApercu")
	for nom in ["MatchDelegationAvec", "FeuilleMode", "MatchDelegationDefinitif"]:
		check(apercu.get_global_rect().grow(1.0).encloses(noeud(nom).get_global_rect()), "%s : %s dans l'aperçu" % [taille, nom])
	var avant: Control = app.match_screen.find_child("MatchOpening", true, false)
	check(avant.overflows().is_empty(), "%s : rien ne déborde %s" % [taille, avant.overflows()])

## L'aperçu dit ce qu'on recevra : aucun chiffre d'effet ni résultat.
func sans_effet() -> void:
	for label: Node in noeud("MatchDelegationApercu").find_children("*", "Label", true, false):
		var texte := (label as Label).text
		if not (label as Label).is_visible_in_tree(): continue
		check(not texte.contains("%") and not texte.contains("+") and not texte.contains("▲") and not texte.contains("▼"), "Aperçu sans effet chiffré : " + texte)

func run() -> void:
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	check(app._command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"}), "Carrière créée")
	await wait_engine()
	check(await Flow.prepare_match_day(app, self, check), "Jour de match atteint")
	# Feuille préparée : la délégation n'est ouverte qu'avec 23 joueurs.
	if not app.model.selection.get("valid", false):
		app._command("auto_lineup")
		await wait_engine()
	for taille: Vector2i in TAILLES:
		root.size = taille
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
		app._navigate("Bureau"); await settle(12)
		if not await ouvrir(): return finir()
		var envoyee := str(app.last_command)
		var moi := noeud("MatchDelegationMoi") as Button
		var gabi := noeud("MatchDelegationConfirm") as Button
		var avec := noeud("MatchDelegationAvec") as Label
		check(gabi.text == "CONFIER" and moi.text == "JE DIRIGE", "Pilules « Je dirige » et « Confier »")
		check(avec.text == "AVEC GABI" and noeud("MatchDelegationAvecGabi").visible, "Au repos : ce qu'on reçoit avec Gabi")
		tient(taille)
		sans_effet()
		await capture("delegation")
		moi.mouse_entered.emit(); await settle(4)
		check(avec.text == "AVEC TOI" and noeud("MatchDelegationAvecMoi").visible and not noeud("MatchDelegationAvecGabi").visible, "Survol de « Moi »")
		check(noeud("MatchDelegationDefinitif").modulate.a == 0.0, "Pas de cadenas quand on dirige")
		tient(taille)
		sans_effet()
		await capture("delegation-moi")
		gabi.mouse_entered.emit(); await settle(4)
		check(avec.text == "AVEC GABI" and noeud("MatchDelegationDefinitif").modulate.a == 1.0, "Survol de « Gabi » : cadenas")
		check(str(app.last_command) == envoyee and app._live().is_empty(), "Le survol n'envoie rien au moteur")
		(noeud("MatchDelegationCancel") as Button).pressed.emit(); await settle(12)
		check(noeud("MatchDelegationPage") == null and noeud("MatchPrematchTiles") != null, "« Annuler » ramène à l'avant-match")
	# Un clic sur « Moi » : le coup d'envoi, en direct, sans délégation.
	if not await ouvrir(): return finir()
	(noeud("MatchDelegationMoi") as Button).pressed.emit()
	await wait_engine()
	check(app.model.get("live") is Dictionary and not app.model.live.is_empty() and not app.model.live.get("finished", false), "« Moi » : match en direct (%s)" % str(app.last_command))
	check(str(app.last_command) != "delegate" and str(app.management_ui.get("avant_page", "")).is_empty(), "« Moi » : rien n'est délégué")
	await feuille_incomplete()
	finir()

## Feuille incomplète (pilier manquant, partie préparée par le moteur) : le choix « espoir ou à 22 » tient sur la page ;
## « Moi » mène à la page « Feuille incomplète », comme le coup d'envoi.
func feuille_incomplete() -> void:
	app.queued_action = {}
	app._command("import", {"text": FileAccess.get_file_as_string(OS.get_environment("CD_DELEGATION_SAUVEGARDE"))})
	await wait_engine()
	check(app.model.get("selection", {}).get("reducedBench") != null and app._live().is_empty(), "Partie à 22 importée")
	for taille: Vector2i in TAILLES:
		root.size = taille
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
		app._navigate("Bureau"); await settle(12)
		if not await ouvrir(): return
		tient(taille)
		var apercu := noeud("MatchDelegationApercu")
		var blocs: Array = apercu.find_children("FeuilleChoix_*", "CheckBox", true, false)
		blocs.append(noeud("MatchDelegationReduced"))
		check(blocs.size() >= 2, "%s : les choix de la feuille incomplète sont proposés" % taille)
		for bloc: Control in blocs:
			check(bloc.is_visible_in_tree() and apercu.get_global_rect().grow(1.0).encloses(bloc.get_global_rect()), "%s : %s dans l'aperçu" % [taille, bloc.name])
		await capture("delegation-a22")
	(noeud("MatchDelegationMoi") as Button).pressed.emit(); await settle(16)
	check(noeud("FeuilleIncompletePage") != null and app._live().is_empty(), "« Moi » avec une feuille incomplète : la page « Feuille incomplète »")

func finir() -> void:
	print("DELEGATION_QUI ", JSON.stringify({"checks": checks, "failures": failures}))
	app.closing = true
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
