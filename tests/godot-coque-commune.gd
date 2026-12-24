extends SceneTree
# Coque commune (charte §7.1, design/ux/coque-commune.md), carrière Monde réelle :
#   - rail : ordre exact des entrées, aucun numéro, chaque entrée et chaque action du pied ouvre son écran ;
#   - barre haute : chaque morceau du fil d'Ariane est cliquable, Menu, date, Précédent / Suivant ;
#   - jamais de petite fenêtre : Ctrl+K met le focus dans le champ (aucune Window), Entrée ouvre l'écran Recherche,
#     Réglages et Sauvegarder n'ouvrent aucune Window (le menu Échap reste une fenêtre, exception de Léo) ;
#   - un seul aplat or dans la coque (Continuer) ; recomposition sans chevauchement à 1280, 1920 et 2560 ;
#   - ombre portée (choix de Léo du 20/11/2026) : sur chaque écran du rail, tout fond plein de panneau, carte ou tuile
#     porte l'ombre des jetons (noir 50 %, 4 px, sans décalage) ; pilules, boutons, champs, cases et lignes n'en ont pas ;
#   - tenue de la barre, du rail et du lecteur de 1280×720 à 2560×1440, noms très longs compris (helpers/coque_tenue.gd).
const Flow = preload("helpers/contextual_flow.gd")
const Tenue = preload("helpers/coque_tenue.gd")
const Charte = preload("res://ui/charte.gd")
const C = preload("res://ui/immersive08/components.gd")
const ORDRE := ["Bureau", "Réception", "Effectif", "Tactique", "Recrutement", "Suivi", "Club", "Finances", "Compétitions", "Formation"]
const DESTINATIONS := {"Bureau":"Bureau", "Réception":"Réception", "Effectif":"Effectif", "Tactique":"Composition", "Recrutement":"Recrutement", "Suivi":"Suivi",
	"Club":"Club", "Finances":"Finances", "Compétitions":"Classements", "Formation":"Formation", "Sélections":"Sélections"}
var app: Control
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: " + message)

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

func key(code: int, ctrl := false) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.ctrl_pressed = ctrl
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame
	await settle()

func named(id: String) -> Node:
	return app.root_content.find_child(id, true, false) if is_instance_valid(app.root_content) else null

func press(id: String) -> bool:
	var button := named(id) as BaseButton
	check(button != null and button.is_visible_in_tree() and not button.disabled, "Bouton « %s » visible et actif" % id)
	if button == null or button.disabled: return false
	button.pressed.emit()
	await settle()
	return true

func visible_windows() -> Array:
	return app.find_children("*", "Window", true, false).filter(func(w: Window): return w.visible and not w.is_queued_for_deletion())

func close_gabi() -> void:
	var coach: Variant = app.get("coach")
	if not is_instance_valid(coach): return
	if coach.has_method("fermer_bulle"): coach.fermer_bulle()
	if coach.get("expanded") == true and coach.has_method("close"): coach.close()

func finish() -> void:
	print("COQUE COMMUNE : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	if app != null: app.bridge.stop()
	quit(0 if failures.is_empty() else 1)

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
	app._navigate("Bureau")
	await settle()
	# Captures (CD_COQUE_CAPTURES) : la tenue de la coque seule.
	if not OS.get_environment("CD_COQUE_CAPTURES").is_empty():
		await Tenue.new(app, check).passer(self)
		finish()
		return
	await rail()
	await footer()
	await breadcrumb()
	await search()
	await top_actions()
	await polish()
	await gold_once()
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]:
		await layout(size)
	await Tenue.new(app, check).passer(self)
	finish()

func rail() -> void:
	var entries: Array = app.root_content.find_children("Nav_*", "Button", true, false)
	var captions: Array = entries.map(func(b: Button): return b.text)
	var expected: Array = ORDRE + (["Sélections"] if app.model.get("international") is Dictionary else [])
	check(captions == expected, "Rail dans l'ordre exact : " + ", ".join(captions))
	var rail_node: Control = named("ImmersiveSidebar")
	for button: Button in rail_node.find_children("*", "Button", true, false):
		var text := button.text.strip_edges()
		check(text.is_empty() or not text.substr(0, 1).is_valid_int(), "Aucun numéro devant « %s »" % text)
	check(entries.size() >= 9 and entries[2].tooltip_text.contains("touche 3"), "La touche 3 est dite dans l'infobulle d'Effectif")
	check(named("Nav_Entraînement") == null, "Entraînement est rangé sous Tactique (plus d'entrée dans le rail)")
	for caption: String in expected:
		var destination: String = DESTINATIONS[caption]
		if app.route == destination: app._navigate("Finances" if destination != "Finances" else "Bureau"); await settle()
		close_gabi()
		if not await press("Nav_" + caption): continue
		check(app.route == destination, "Rail « %s » ouvre %s (%s)" % [caption, destination, app.route])
		ombres(destination)
		var active := named("Nav_" + caption) as Button
		# Charte finale §7.1 : entrée active = pilule aplat crème, texte et icône PANNEAU (plus de filet incliné).
		var active_style := active.get_theme_stylebox("normal") as StyleBoxFlat if active != null else null
		check(active != null and active.has_meta("rail_actif") and active_style != null and active_style.bg_color.is_equal_approx(Charte.IVOIRE) and active_style.corner_radius_top_left * 2 >= int(active.size.y) and active.get_theme_color("font_color").is_equal_approx(Charte.PANNEAU) and active.find_child("RailIcon", true, false) != null, "Entrée « %s » marquée active (pilule crème, texte PANNEAU)" % caption)
	check(named("Nav_Presse") == null, "Plus d'entrée Presse dans le rail : la revue de presse est un onglet de Compétitions (accord de Léo via le directeur, 30/11)")
	app._navigate("Composition"); await settle()
	check(await press("TacticsTab4") and app.route == "Composition" and int(app.management_ui.get("tactique_onglet", 0)) == 4 and named("TacticsTabTitle") != null, "Tactique → onglet Entraînement (même page)")
	check((named("Nav_Tactique") as Button).has_meta("rail_actif"), "Entraînement garde Tactique active dans le rail")
	app._navigate("Bureau"); await settle()
	check(await press("ImmersiveClubHeader") and app.route == "Club", "En-tête du club : fiche du club (%s)" % app.route)
	var context := named("ImmersiveClubContext") as Label
	check(context != null and str(context.get_meta("context_complet", "")) == app.Immersive.club_context(app.model) and not context.text.is_empty(), "« Division · rang » lu dans les données du club (%s)" % (context.text if context != null else "?"))
	var rank: String = app.Immersive.P.rank_ordinal(app.model.club)
	var rail_end := (named("ImmersiveSidebar") as Control).get_global_rect().end.x
	for id: String in ["ImmersiveClubName", "ImmersiveClubContext"]:
		var label := named(id) as Label
		check(label != null and label.get_global_rect().end.x <= rail_end - 4.0 and label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x <= label.size.x * label.get_line_count() + 1.0, "%s tient dans le rail (%s)" % [id, str(label.get_global_rect()) if label != null else "?"])
	if context != null and rank != "—": check(context.text.ends_with("· " + rank) and context.get_line_count() <= 3, "Le rang n'est jamais perdu (%s, %d ligne(s))" % [context.text, context.get_line_count()])
	# Même calcul partout : deux lignes, puis 12 px, puis la division raccourcie sans perdre « · rang ».
	var long_name := "Division d'accession régionale du grand sud-ouest atlantique et pyrénéen · 12e"
	var fitted: Array = app.Immersive.fit_context(long_name, "12e", app.Immersive.RAIL_WIDTH - 117.0)
	check(str(fitted[0]).ends_with("· 12e") and int(fitted[2]) <= 2, "Division très longue : rang gardé (%s)" % str(fitted[0]))

## Contrôle central de l'ombre portée sur l'écran affiché (1920 × 1080). Un fond plein dont le rayon atteint celui d'une
## carte (12, mis à l'échelle de la coque : C.px) sans aller jusqu'à la pilule (rayon ≥ demi-côté) est un panneau, une carte
## ou une tuile : il porte exactement l'ombre des jetons. Tout autre fond (pilule, case, ligne, contour seul) n'en a aucune.
func ombres(ecran: String) -> void:
	var seuil := C.px(Charte.RAYON_CARTE)
	var tuiles := 0
	var sans: Array[String] = []
	var en_trop: Array[String] = []
	var rognees: Array[String] = []
	var plats: Array[String] = []
	for c: Control in app.root_content.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree() or c.get_viewport() != app.get_viewport() or _dans_un_masque(c): continue
		for etat: String in ["panel", "normal", "hover", "pressed", "disabled"]:
			if not c.has_theme_stylebox_override(etat) and not (etat == "panel" and c is PanelContainer): continue
			var s := c.get_theme_stylebox(etat) as StyleBoxFlat
			if s == null: continue
			var r := maxi(maxi(s.corner_radius_top_left, s.corner_radius_top_right), maxi(s.corner_radius_bottom_left, s.corner_radius_bottom_right))
			var pilule := r >= Charte.RAYON_PILULE or float(r) * 2.0 >= minf(c.size.x, c.size.y) - 1.0
			# Voile de survol : bouton transparent posé sur une tuile déjà ombrée (« …Lien », tuiles cliquables). Son survol
			# éclaircit la tuile, ce n'est pas une carte : il ne porte aucune ombre (sinon elle doublerait celle de la tuile).
			if etat in ["hover", "pressed"] and _voile(c) and s.bg_color.a < 0.5:
				if s.shadow_size > 0: en_trop.append("%s.%s (voile ombré)" % [c.name, etat])
				continue
			if s.draw_center and s.bg_color.a > 0.0 and r >= seuil and not pilule:
				tuiles += 1
				var calque := c.get_parent().get_node_or_null(NodePath(str(c.name) + "Ombre")) as Control if c.get_parent() != null else null
				var portee := calque != null and Charte.porte_ombre(calque.get_theme_stylebox("panel"))
				if not Charte.porte_ombre(s) and not (etat == "panel" and c.clip_contents and portee): sans.append("%s.%s (r %d)" % [c.name, etat, r])
			elif s.shadow_size > 0 and (pilule or not s.draw_center or s.bg_color.a <= 0.0 or not Charte.porte_ombre(s) or (r < seuil and etat != "panel" and not s.has_meta(Charte.CARTE_CONCENTRIQUE))):
				en_trop.append("%s.%s (r %d)" % [c.name, etat, r])
			# Colonne, bandeau ou carte à angles droits posé sur le fond (Réception, Presse, fenêtre Équipe, Club) : Léo veut
			# l'ombre sur toutes les tuiles ; un grand fond plein sans ombre (ni calque d'ombre frère) est un oubli.
			if etat == "panel" and r < seuil and s.draw_center and s.bg_color.a > 0.0 and c.size.x >= 150.0 and c.size.y >= 60.0 and not Charte.porte_ombre(s):
				var frere := c.get_parent().get_node_or_null(NodePath(str(c.name) + "Ombre")) as Control if c.get_parent() != null else null
				if frere == null or not Charte.porte_ombre(frere.get_theme_stylebox("panel")): plats.append("%s (%dx%d)" % [c.name, int(c.size.x), int(c.size.y)])
			if etat in ["panel", "normal"] and Charte.porte_ombre(s):
				# Panneau ombré par son rôle malgré un petit rayon (Finances : panneaux à 6) : compté avec les tuiles.
				if etat == "panel" and r < seuil: tuiles += 1
				var raison := _ombre_rognee(c)
				if not raison.is_empty(): rognees.append("%s (%s)" % [c.name, raison])
	check(tuiles > 0, "%s : au moins un panneau ou une tuile" % ecran)
	check(plats.is_empty(), "%s : aucun grand panneau à angles droits sans ombre (%d : %s)" % [ecran, plats.size(), str(plats.slice(0, 8))])
	check(sans.is_empty(), "%s : chaque panneau, carte ou tuile porte l'ombre des jetons (%d sans : %s)" % [ecran, sans.size(), str(sans.slice(0, 8))])
	check(en_trop.is_empty(), "%s : aucune ombre sur pilules, boutons, cases ni lignes (%s)" % [ecran, str(en_trop.slice(0, 8))])
	check(rognees.is_empty(), "%s : aucune ombre rognée (%d : %s)" % [ecran, rognees.size(), str(rognees.slice(0, 8))])

## Bouton sans fond au repos (normal vide ou transparent) : son survol n'est qu'un voile sur ce qu'il recouvre.
func _voile(c: Control) -> bool:
	if not (c is Button): return false
	var repos := c.get_theme_stylebox("normal")
	if repos == null or repos is StyleBoxEmpty: return true
	var plat := repos as StyleBoxFlat
	return plat != null and (not plat.draw_center or plat.bg_color.a <= 0.0) and plat.shadow_size == 0

## Section d'un panneau qui masque ses enfants à sa forme (clip_children) : elle ne peut pas porter d'ombre au dehors,
## c'est le panneau qui la porte.
func _dans_un_masque(c: Control) -> bool:
	var p := c.get_parent()
	while p is CanvasItem and p != app.root_content:
		if (p as CanvasItem).clip_children != CanvasItem.CLIP_CHILDREN_DISABLED: return true
		p = p.get_parent()
	return false

## Ombre d'un contrôle entièrement visible coupée : par son propre rognage (clip_contents rogne aussi le fond qu'il
## dessine) ou par un parent qui rogne à moins de OMBRE_TAILLE de son bord. Vide si l'ombre se voit en entier.
func _ombre_rognee(c: Control) -> String:
	if c.clip_contents: return "rogne son contenu"
	var boite := c.get_global_rect()
	var ombre := boite.grow(Charte.OMBRE_TAILLE - 0.5)
	var p := c.get_parent()
	while p is Control:
		var parent := p as Control
		if parent.clip_contents:
			var cadre := parent.get_global_rect()
			if cadre.encloses(boite) and not cadre.encloses(ombre): return "rognée par %s" % parent.name
			if not cadre.encloses(boite): return ""
		p = parent.get_parent()
	return ""

func footer() -> void:
	app._navigate("Bureau"); await settle()
	check(await press("ImmersiveSidebarAction0") and app.route == "Carrière", "Pied : Carrière")
	check(await press("ImmersiveSidebarAction1") and app.route == "Réglages", "Pied : Réglages ouvre l'écran Réglages")
	check(visible_windows().is_empty(), "Réglages : aucune fenêtre")
	check(named("PreferencesPage") != null and named("ReglagesBandes") != null, "Écran Réglages : commandes des paramètres dans la coque")
	var renders: int = app.screen_renders
	var line := named("ImmersiveSaveLine") as Button
	check(line != null and (line.text.begins_with("Sauvegardé") or line.text.begins_with("Pas encore")), "Ligne de sauvegarde au pied du rail (%s)" % (line.text if line != null else "?"))
	var save := named("ImmersiveSidebarAction2") as Button
	check(save != null and save.find_child("Touche_CtrlS", true, false) != null, "Sauvegarder montre « Ctrl S »")
	save.pressed.emit()
	check(app.last_command == "save", "Sauvegarder envoie la sauvegarde directement")
	check(visible_windows().is_empty(), "Sauvegarder : aucune fenêtre")
	await settle()
	line = named("ImmersiveSaveLine") as Button
	check(line != null and line.text.begins_with("Sauvegardé"), "Après la sauvegarde : « Sauvegardé <date> » (%s)" % (line.text if line != null else "?"))
	check(app.route == "Réglages" and app.screen_renders >= renders, "La sauvegarde ne quitte pas l'écran")

func breadcrumb() -> void:
	app._navigate("Calendrier"); await settle()
	var crumbs: Array = []
	for i in 3:
		var crumb := named("ImmersiveCrumb%d" % i) as Button
		if crumb != null: crumbs.append(crumb.text)
	check(crumbs.size() == 3 and crumbs[1] == "Compétitions" and crumbs[2] == "Calendrier", "Fil d'Ariane « Club / Compétitions / Calendrier » (%s)" % " / ".join(crumbs))
	check(await press("ImmersiveCrumb0") and app.route == "Club", "Fil : le club ouvre sa fiche (%s)" % app.route)
	app._navigate("Calendrier"); await settle()
	check(await press("ImmersiveCrumb1") and app.route == "Classements", "Fil : la section ouvre sa page racine (%s)" % app.route)
	app._navigate("Calendrier"); await settle()
	var renders: int = app.screen_renders
	check(await press("ImmersiveCrumb2") and app.route == "Calendrier" and app.screen_renders > renders, "Fil : la sous-page se rouvre")
	app._navigate("Effectif"); await settle()
	var player: Dictionary = app.model.squad[0]
	app.navigation_controller.open_entity({"kind":"player", "id":str(player.id)}); await settle()
	check((named("ImmersiveCrumb2") as Button).text.begins_with("Fiche joueur"), "Fil sur la fiche joueur")
	check(await press("ImmersiveCrumb1") and app.route == "Effectif" and not app.get_meta("immersive08_full_player", false), "Fil : « Effectif » quitte la fiche joueur")

func search() -> void:
	app._navigate("Bureau"); await settle()
	await key(KEY_K, true)
	var field := named("ImmersiveSearch") as LineEdit
	check(field != null and app.get_viewport().gui_get_focus_owner() == field, "Ctrl+K : focus dans le champ de la barre haute")
	check(visible_windows().is_empty() and app.get_node_or_null("NavigationPalette") == null, "Ctrl+K : aucune fenêtre")
	await key(KEY_ESCAPE)
	check(app.get_viewport().gui_get_focus_owner() != field and visible_windows().is_empty(), "Échap dans le champ vide : rend le focus, sans ouvrir le menu")
	await key(KEY_F, true)
	check(app.get_viewport().gui_get_focus_owner() == named("ImmersiveSearch") and visible_windows().is_empty(), "Ctrl+F : même champ, aucune fenêtre")
	var player: Dictionary = app.model.squad[0]
	var query := str(player.name).split(" ")[-1]
	field = named("ImmersiveSearch") as LineEdit
	field.text = query
	field.text_submitted.emit(query)
	await settle()
	check(app.route == "Recherche" and visible_windows().is_empty(), "Entrée : écran Recherche dans la coque (%s)" % app.route)
	var result := named("SearchResult0") as Button
	check(result != null, "Recherche « %s » : au moins un résultat" % query)
	var target := ""
	for button: Button in app.root_content.find_children("SearchResult*", "Button", true, false):
		if str(button.get_meta("search_candidate", {}).get("id", "")) == str(player.id): result = button
	if result != null:
		target = str(result.get_meta("search_candidate", {}).get("route", ""))
		result.pressed.emit(); await settle()
		check(app.route == target and app.route != "Recherche", "Résultat cliquable : %s (%s)" % [target, app.route])
	check(await press("NavigationBack") and app.route == "Recherche", "Précédent revient aux résultats (%s)" % app.route)
	check((named("ImmersiveSearch") as LineEdit).text == query, "Le champ garde la recherche")
	check(await press("NavigationForward") and app.route == target, "Suivant rouvre le résultat (%s)" % app.route)
	app._navigate("Bureau"); await settle()

func top_actions() -> void:
	app._navigate("Effectif"); await settle()
	# Date : calendrier d’entraînement (premier onglet, 08/12/2026 ; il remplace l’onglet « Mois »).
	check(await press("ImmersiveCalendarDate") and app.route == "Préparation" and int(app.management_ui.get("immersive_training", {}).get("tab", -1)) == 0 and named("TrainingCalendar") != null, "Date : calendrier d’entraînement")
	var date := named("ImmersiveDateText") as Label
	check(date != null and not date.text.is_empty() and not date.text.contains("JANV.") and date.text == date.text.to_lower(), "Date en minuscules, format « mar. 17 nov. » (%s)" % (date.text if date != null else "?"))
	var back := named("NavigationBack") as Button
	check(back != null and back.tooltip_text == "Page précédente · Alt+←", "Infobulle « Page précédente · Alt+← »")
	check(await press("ImmersiveMenu"), "Menu de la barre haute")
	var pause := app.get_node_or_null("ImmersivePauseMenu") as Window
	check(pause != null and pause.visible, "Menu : le menu pause (fenêtre, exception de Léo)")
	if pause != null: pause.hide(); pause.queue_free()
	await settle()
	var continuer := named("ImmersiveContinue") as Button
	var hint := continuer.get_node_or_null("ContinueHint") as Label if continuer != null else null
	check(hint != null and not hint.text.is_empty(), "Continuer écrit « Espace » ou ce qui l'arrête (%s)" % (hint.text if hint != null else "?"))
	var next_day := named("ImmersiveNextDay") as Button
	if next_day != null: check(next_day.get_theme_color("font_color").is_equal_approx(app.Immersive.C.MUTED), "« +1 j » en texte discret, jamais en or")
	check(named("GabiF1") != null and named("GabiBandeau") != null, "Médaillon de Gabi et touche F1 dans la barre")

## Relectures croisées du 19/11/2026 (art, UX, accessibilité) : médaillon, Réglages, Espace, Continuer, journée,
## « division · rang », une seule ligne de sauvegarde, Précédent / Suivant impossibles.
func polish() -> void:
	# 1. Médaillon de Gabi : ovale tracé, sans pastille, F1 avec lui, cibles ≥ 28 px réels, nom accessible.
	app._navigate("Effectif"); await settle(); close_gabi()
	var zone := named("GabiBandeau") as Control
	var face := zone.find_child("GabiMedaillon", true, false) as Control if zone != null else null
	var help := named("GabiF1") as Button
	check(face != null and bool(face.get("ovale")) and absf(zone.size.x / zone.size.y - 1.5) < .05, "Médaillon de Gabi ovale 3:2 (%s)" % (str(zone.size) if zone != null else "?"))
	check(zone != null and zone.get_global_rect().size.y >= 28.0 and help != null and help.is_visible_in_tree() and minf(help.get_global_rect().size.x, help.get_global_rect().size.y) >= 28.0, "Médaillon et « F1 » : cibles d'au moins 28 px")
	check(zone != null and zone.accessibility_name.begins_with("Gabi") and not zone.tooltip_text.is_empty(), "Médaillon : nom accessible et infobulle (%s)" % (zone.accessibility_name if zone != null else "?"))
	app._navigate("Bureau"); await settle(); close_gabi()
	zone = named("GabiBandeau") as Control
	help = named("GabiF1") as Button
	var shown: bool = zone != null and zone.is_visible_in_tree() and not zone.get_meta("masque", false)
	check(help != null and help.is_visible_in_tree() == shown, "« F1 » s'affiche avec le médaillon, jamais seul (médaillon %s)" % ("visible" if shown else "masqué"))
	# 2. Réglages en carrière : l'écran de la coque, par le rail, par settings() et par le menu pause.
	app.settings(); await settle()
	check(app.route == "Réglages" and visible_windows().is_empty(), "settings() en carrière : écran Réglages, aucune fenêtre")
	app._navigate("Bureau"); await settle()
	app.pause_menu(); await settle()
	var pause := app.get_node_or_null("ImmersivePauseMenu") as AcceptDialog
	if pause != null:
		pause.custom_action.emit("settings"); await settle()
	check(app.route == "Réglages" and visible_windows().is_empty(), "Menu pause → Paramètres : écran Réglages, aucune fenêtre")
	# 3. Espace = Continuer seulement : plus de rappel « Espace : message suivant » en Réception.
	app._navigate("Réception"); await settle()
	check(named("InboxSpaceHint") == null, "Réception : plus de rappel Espace")
	check(not str(load("res://ui/raccourcis_clavier.gd").TABLE[0][2]).contains("message"), "Table des raccourcis : Espace = Continuer")
	# 4. Continuer : « Espace » au repos, « ! » + raison si quelque chose l'arrête ; jamais inerte, jamais « … ».
	app._navigate("Effectif"); await settle()
	var continuer := named("ImmersiveContinue") as Button
	var hint := continuer.get_node_or_null("ContinueHint") as Label
	var block: String = app.continue_block()
	check(hint != null and hint.text == ("Espace" if block.is_empty() else "! " + block), "Continuer : « %s » (arrêt : « %s »)" % [hint.text if hint != null else "?", block])
	check(not continuer.disabled, "Continuer jamais désactivé dans la coque")
	var due: Variant = app.model.get("meta", {}).get("decisionsDue")
	app.model.meta.decisionsDue = [{"id":"qa-coque"}]
	app._update_live_bar()
	block = app.continue_block()
	check(hint.text == ("Espace" if block.is_empty() else "! " + block) and block.length() <= 22, "Continuer bloqué : « ! » + raison courte (%s)" % hint.text)
	check((continuer.get_node_or_null("ContinueLabel") as Label).text == "LA REPRISE  →" and block.is_empty(), "Décision attendue : le bouton nomme « La reprise », sans pastille redondante")
	for label: Label in [hint, continuer.get_node_or_null("ContinueLabel") as Label]:
		check(label.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING and label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x <= label.size.x + 1.0, "Continuer : « %s » entier" % label.text)
	# Pastille d'état : seulement quand rien ne nomme l'écran (avance refusée, déjà sur le calendrier).
	app.model.meta.decisionsDue = []
	var cadence: Variant = app.model.meta.get("calendarCadence")
	app._navigate("Calendrier"); await settle()
	app.model.meta.calendarCadence = {"matchReady": false, "canAdvance": false}
	app._update_live_bar()
	continuer = named("ImmersiveContinue") as Button
	hint = continuer.get_node_or_null("ContinueHint") as Label
	block = app.continue_block()
	check(block == "Avance indisponible" and hint.text == "! " + block and block.length() <= 22, "Continuer bloqué sur le calendrier : « ! » + raison courte (%s)" % hint.text)
	for label: Label in [hint, continuer.get_node_or_null("ContinueLabel") as Label]:
		check(label.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING and label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x <= label.size.x + 1.0, "Continuer : « %s » entier" % label.text)
	if cadence == null: app.model.meta.erase("calendarCadence")
	else: app.model.meta.calendarCadence = cadence
	app._navigate("Effectif"); await settle()
	if due == null: app.model.meta.erase("decisionsDue")
	else: app.model.meta.decisionsDue = due
	app._update_live_bar()
	# 5. Date + journée quand la donnée existe.
	var caption: Array = app.Immersive.date_caption(app.model)
	var round_label := named("ImmersiveRound") as Label
	var label_text := str(app.Immersive.P.next_fixture(app.model).get("label", "")) + " " + str(app.model.meta.get("roundLabel", ""))
	if label_text.to_lower().contains("journée"): check(str(caption[1]).begins_with("J") and round_label != null and round_label.text == "· " + str(caption[1]), "Journée affichée à côté de la date (%s)" % (round_label.text if round_label != null else "?"))
	# 6. Fil d'Ariane : la page n'est jamais coupée tant que le plancher de 12 px suffit.
	var last := named("ImmersiveCrumb2") as Button
	if last != null: check(last.get_theme_font("font").get_string_size(last.text, HORIZONTAL_ALIGNMENT_LEFT, -1, last.get_theme_font_size("font_size")).x <= last.size.x, "Fil : « %s » entier" % last.text)
	# 7. Une seule ligne de sauvegarde : celle du rail ; le pied de page ne la répète pas.
	var status := named("ImmersiveSaveStatus") as Label
	check(status != null and not status.text.begins_with("Sauvegarde automatique") and named("ImmersiveSaveLine") != null, "Une seule ligne de sauvegarde (pied : « %s »)" % (status.text if status != null else "?"))
	# 8. Précédent / Suivant impossibles : même grisé, forme barrée, état dit en toutes lettres.
	app.navigation_controller.reset()
	app._navigate("Finances"); await settle()
	for id: String in ["NavigationBack", "NavigationForward"]:
		var arrow := named(id) as Button
		check(arrow != null and arrow.disabled and arrow.tooltip_text.begins_with("Pas de page") and arrow.accessibility_name == arrow.tooltip_text, "%s impossible : désactivé et dit (%s)" % [id, arrow.tooltip_text if arrow != null else "?"])
		var picto := arrow.find_child("Picto_*", true, false) if arrow != null else null
		check(picto != null and picto.get("source") == arrow and (arrow.get_theme_stylebox("disabled") as StyleBoxFlat).border_color.is_equal_approx(app.Immersive.C.LINE), "%s : flèche barrée et contour grisé" % id)
	app._navigate("Effectif"); await settle()
	check(not (named("NavigationBack") as Button).disabled and (named("NavigationForward") as Button).disabled, "Après un écran : Précédent actif, Suivant toujours grisé")

## Aplat or : Incline, ColorRect, fond de StyleBoxFlat et texte couleur or dans le rail et la barre haute.
func gold_once() -> void:
	app._navigate("Effectif"); await process_frame
	var found: Array[String] = []
	for zone_name in ["ImmersiveSidebar", "ImmersiveTopbar"]:
		var zone := named(zone_name) as Control
		for node: Node in [zone] + zone.find_children("*", "Control", true, false):
			if not (node as Control).is_visible_in_tree(): continue
			var colors: Array[Color] = []
			if node.has_method("_draw") and node.get("couleur") is Color: colors.append(node.get("couleur"))
			if node is ColorRect: colors.append((node as ColorRect).color)
			if node is Label: colors.append((node as Label).get_theme_color("font_color"))
			if node is Button:
				colors.append((node as Button).get_theme_color("font_color"))
				var style := (node as Button).get_theme_stylebox("normal") as StyleBoxFlat
				if style != null and style.draw_center: colors.append(style.bg_color)
			if node is Panel:
				var box := (node as Panel).get_theme_stylebox("panel") as StyleBoxFlat
				if box != null and box.draw_center: colors.append(box.bg_color)
			for color: Color in colors:
				if color.a > .5 and (color.is_equal_approx(Charte.OR) or color.is_equal_approx(Charte.OR_VIF)): found.append(str(node.name))
	check(found == ["ContinuePlate"], "Un seul aplat or dans la coque : Continuer (%s)" % ", ".join(found))

## La piste jouée au démarrage est tirée au hasard : le contrôle joue toujours le titre le PLUS LARGE de la liste (pire cas du
## lecteur de musique), pour que le plancher de 12 px réels soit vérifié à chaque passage et pas selon le hasard.
func jouer_titre_le_plus_large() -> void:
	var lecteur := named("LecteurMusique") as Control
	if lecteur == null: return
	var titre := lecteur.find_child("LecteurTitre", true, false) as Label
	var deck: Node = app.soundscape.music()
	var police: Font = titre.get_theme_font("font")
	var corps: int = int(titre.get_meta("corps_base", titre.get_theme_font_size("font_size")))
	var pire := ""
	var large := -1.0
	for piste: Dictionary in deck.tracks():
		var l := police.get_string_size(str(piste.title), HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x
		if l > large:
			large = l
			pire = str(piste.id)
	deck._current = pire
	deck.state_changed.emit()
	await settle()

## Rectangle réel à l'écran (position globale, taille mise à l'échelle du gabarit).
func reel(c: Control) -> Rect2:
	return Rect2(c.get_global_position(), c.size * c.get_global_transform().get_scale())

func layout(size: Vector2i) -> void:
	root.size = size
	app._render(false)
	await settle()
	await jouer_titre_le_plus_large()
	var label := "%dx%d" % [size.x, size.y]
	var topbar := named("ImmersiveTopbar") as Control
	var rail_node := named("ImmersiveSidebar") as Control
	check(topbar != null and rail_node != null, label + " : coque construite")
	if topbar == null or rail_node == null: return
	# 232 × 48 px à 1920 × 1080 (309 × 64 en référence 2560), à l'échelle du gabarit (densité × facteur de _fit_layout).
	var scale: float = app.Immersive.C.density * (named("ImmersiveLayout") as Control).scale.y
	check(absf(topbar.get_global_rect().size.y - 64.0 * scale) <= 1.5, "%s : barre haute de %.1f px (%.1f attendus)" % [label, topbar.get_global_rect().size.y, 64.0 * scale])
	check(absf(rail_node.get_global_rect().size.x - 309.0 * scale) <= 1.5, "%s : rail de %.1f px (%.1f attendus)" % [label, rail_node.get_global_rect().size.x, 309.0 * scale])
	if size == Vector2i(1920, 1080): check(absf(rail_node.get_global_rect().size.x - 232.0) <= 1.5 and absf(topbar.get_global_rect().size.y - 48.0) <= 1.5, "1920x1080 : rail 232 px, barre 48 px")
	# Éléments de la barre : aucun chevauchement, tous dans la fenêtre.
	var rects: Array = []
	for child: Node in topbar.get_children():
		if not child is Control or not (child as Control).is_visible_in_tree() or child is ColorRect: continue
		if child is Label and (child as Label).text == "/": continue
		var r := (child as Control).get_global_rect()
		if r.size.x < 2.0: continue
		check(r.end.x <= size.x + 1.0 and r.position.x >= rail_node.get_global_rect().end.x - 1.0, "%s : %s dans la barre" % [label, child.name])
		for other: Array in rects:
			check(not r.grow(-1.0).intersects((other[1] as Rect2).grow(-1.0)), "%s : %s ne chevauche pas %s" % [label, child.name, other[0]])
		rects.append([child.name, r])
	# Rail : les entrées ne passent pas sous le pied ; aucun texte sous 12 px réels.
	var dock := named("ImmersiveSidebarDock") as Control
	var sections := named("ImmersiveSidebarSections") as Control
	check(sections.get_global_rect().end.y <= dock.get_global_rect().position.y + 1.0, "%s : les entrées ne passent pas sous le pied du rail" % label)
	check(dock.get_global_rect().end.y <= size.y + 1.0, "%s : pied du rail dans la fenêtre" % label)
	for zone: Control in [rail_node, topbar]:
		for node: Control in zone.find_children("*", "Control", true, false):
			if not node.is_visible_in_tree() or not (node is Label or node is Button or node is LineEdit): continue
			var text: String = node.get("text") if node.get("text") is String else ""
			if text.is_empty() and not node is LineEdit: continue
			var pixels := float(node.get_theme_font_size("font_size")) * node.get_global_transform().get_scale().y
			check(pixels >= 11.9, "%s : « %s » à %.1f px réels (plancher 12)" % [label, text, pixels])
	# En-tête et pied du rail : entièrement dans le rail, aucun texte rogné (fenêtre 1280×720 comprise).
	var rail_rect := reel(rail_node)
	var header := named("ImmersiveClubHeader") as Control
	check(header != null and rail_rect.grow(1.0).encloses(reel(header)), "%s : en-tête du rail dans le rail" % label)
	check(rail_rect.grow(1.0).encloses(reel(dock)), "%s : pied du rail dans le rail (%s dans %s)" % [label, str(reel(dock)), str(rail_rect)])
	var context_label := named("ImmersiveClubContext") as Label
	if context_label != null:
		var rank_text: String = app.Immersive.P.rank_ordinal(app.model.club)
		check(rank_text == "—" or context_label.text.ends_with("· " + rank_text), "%s : le rang reste dans « %s »" % [label, context_label.text])
		if context_label.text != str(context_label.get_meta("context_complet", "")): check(context_label.tooltip_text == str(context_label.get_meta("context_complet", "")), "%s : texte complet en infobulle" % label)
	for zone_node: Control in [header, dock]:
		for node: Control in zone_node.find_children("*", "Control", true, false):
			if not node.is_visible_in_tree() or not (node is Label or node is Button): continue
			var text: String = node.get("text")
			if text.is_empty(): continue
			var font: Font = node.get_theme_font("font")
			var font_size: int = node.get_theme_font_size("font_size")
			var rect := reel(node)
			check(rail_rect.grow(1.0).encloses(rect), "%s : « %s » dans le rail (%s)" % [label, text, str(rect)])
			var lines: int = (node as Label).get_line_count() if node is Label else 1
			var wrapped: bool = node is Label and (node as Label).autowrap_mode != TextServer.AUTOWRAP_OFF
			var width_needed := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			var margin_x := 0.0
			if node is Button:
				var box := (node as Button).get_theme_stylebox("normal")
				margin_x = box.get_margin(SIDE_LEFT) + box.get_margin(SIDE_RIGHT)
			if not wrapped: check(width_needed + margin_x <= node.size.x + 1.0, "%s : « %s » entier (%.0f px pour %.0f)" % [label, text, width_needed + margin_x, rect.size.x])
			check(font.get_height(font_size) * lines <= node.size.y + 1.0, "%s : « %s » entier en hauteur (%.0f px pour %.0f)" % [label, text, font.get_height(font_size) * lines, node.size.y])
	var stripe_node := named("ImmersiveClubStripe") as Control
	for id: String in ["ImmersiveClubName", "ImmersiveClubContext"]:
		var texte := named(id) as Control
		if stripe_node != null and texte != null: check(reel(texte).end.y <=reel(stripe_node).position.y + 1.0, "%s : %s au-dessus du liseré du club" % [label, id])
	var key_chip := named("Touche_CtrlS")
	var save_button := named("ImmersiveSidebarAction2") as Control
	if key_chip != null and save_button != null: check(reel(save_button).grow(1.0).encloses(reel(key_chip as Control)), "%s : « Ctrl S » dans le bouton Sauvegarder" % label)
	var name_label := named("ImmersiveClubName") as Label
	check(name_label != null and name_label.get_line_count() <= 2 and name_label.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING, "%s : nom du club entier (%d ligne(s))" % [label, name_label.get_line_count() if name_label != null else -1])
