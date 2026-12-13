extends SceneTree
## Formation › « Suivi des jeunes » (formation_suivi.gd), carrière Monde, Godot réel + worker réel. Imprime une ligne
## FORMATION_SUIVI {checks, failures}. Captures (rendu graphique) : CD_FORMATION_SUIVI_CAPTURES=<dossier>.
const Flow = preload("helpers/contextual_flow.gd")
const Pages = preload("res://ui/immersive08/formation_pages.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var capture_dir := OS.get_environment("CD_FORMATION_SUIVI_CAPTURES")

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func settle(frames := 8) -> void:
	if DisplayServer.get_name() != "headless": await create_timer(.3).timeout
	for frame in frames: await process_frame
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw

func wait_engine() -> void:
	var until := Time.get_ticks_msec() + 240000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func node(id: String) -> Control:
	return app.root_content.find_child(id, true, false) as Control

func nodes(pattern: String) -> Array:
	return app.root_content.find_children(pattern, "Control", true, false)

func press(id: String) -> bool:
	var bouton := node(id) as Button
	if bouton == null or bouton.disabled: return false
	bouton.pressed.emit()
	await settle()
	return true

## Vraie touche Échap, par le même chemin que le clavier.
func echap() -> void:
	for appui in [true, false]:
		var touche := InputEventKey.new()
		touche.keycode = KEY_ESCAPE
		touche.physical_keycode = KEY_ESCAPE
		touche.pressed = appui
		root.push_input(touche)
		await process_frame
	await settle()

func youths() -> Array:
	return app.model.clubLife.youthDevelopment.players

func youth(id: String) -> Dictionary:
	for p: Dictionary in youths():
		if str(p.id) == id: return p
	return {}

func rows() -> Array:
	var lignes := nodes("YouthRow_*")
	lignes.sort_custom(func(a: Control, b: Control): return a.position.y < b.position.y)
	return lignes.map(func(l: Control): return youth(str(l.get_meta("player_id"))))

func windows() -> Array:
	return app.find_children("*", "Window", true, false).filter(func(w: Node) -> bool: return (w as Window).visible)

func count() -> int:
	return int((node("YouthSelectionCount") as Label).text)

func open_page() -> void:
	app._navigate("Formation", false)
	await settle()
	Pages.ouvrir(app, "suivi")
	await settle()

## Tout tient dans l'écran, sans défilement, et aucun texte n'est coupé.
func fits(tag: String) -> void:
	var page := node("FormationSubpage_suivi")
	check(page != null, "Page affichée · " + tag)
	if page == null: return
	var ecran := root.get_visible_rect().grow(1)
	check(not app.body_scroll.get_v_scroll_bar().visible, "Aucun défilement · " + tag)
	check(ecran.encloses(page.get_global_rect()), "Page entière dans l'écran · %s (%s dans %s)" % [tag, page.get_global_rect(), ecran])
	var coupes: Array[String] = []
	for l: Label in page.find_children("*", "Label", true, false):
		if not l.is_visible_in_tree() or l.text.is_empty() or l.autowrap_mode != TextServer.AUTOWRAP_OFF: continue
		var large := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
		if large > l.size.x + 1.5 or not ecran.encloses(l.get_global_rect()): coupes.append("%s (%d > %d)" % [l.text, ceili(large), floori(l.size.x)])
	check(coupes.is_empty(), "Aucun texte coupé · %s : %s" % [tag, ", ".join(coupes.slice(0, 6))])
	var zone := (node("YouthDevelopmentPanel") as Control).get_global_rect().grow(1)
	var dehors: Array[String] = []
	for b: Control in node("YouthDevelopmentPanel").find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not zone.encloses(b.get_global_rect()): dehors.append(str(b.name))
	check(dehors.is_empty(), "Commandes dans le panneau · %s : %s" % [tag, ", ".join(dehors)])
	# Les noms ne mordent pas sur l'échelle, les objectifs ne se chevauchent pas.
	for ligne: Control in nodes("YouthRow_*"):
		var nom := ligne.find_child("YouthName_*", false, false) as Control
		var echelle := ligne.find_child("YouthLevelRange", false, false) as Control
		if nom != null and echelle != null: check(nom.get_global_rect().end.x <= echelle.get_global_rect().position.x, "Nom avant l'échelle · " + tag)
	var precedent := Rect2()
	for b: Control in node("YouthDevelopmentPanel").find_children("YouthObjective_*", "Button", true, false) + node("YouthDevelopmentPanel").find_children("YouthShare_*", "Button", true, false):
		check(precedent.size == Vector2.ZERO or not precedent.grow(-1).intersects(b.get_global_rect()), "Barre sans chevauchement · %s · %s" % [tag, b.name])
		precedent = b.get_global_rect()

func shot(id: String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(capture_dir)
	check(root.get_texture().get_image().save_png(capture_dir.path_join(id + ".png")) == OK, "Capture " + id)

func resize(taille: Vector2i) -> void:
	root.size = taille
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
	await settle()
	app._render()
	await settle()

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	check(app._command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"}), "Carrière créée")
	await wait_engine()
	await Flow.settle_club_meetings(app, self, check)
	await resize(Vector2i(1920, 1080))
	await open_page()
	await liste_tri_filtres()
	await objectifs()
	await alerte_remise()
	await detail()
	# Une seule ligne affichée : le compteur s'écrit au singulier.
	var champ := node("YouthDevelopmentSearch") as LineEdit
	champ.text = str(youths()[0].name)
	champ.text_changed.emit(champ.text)
	await settle()
	check(rows().size() == 1 and (node("YouthTileCount") as Button).accessibility_name == "1 jeune", "Singulier : %s" % (node("YouthTileCount") as Button).accessibility_name)
	champ.text = ""
	champ.text_changed.emit("")
	await settle()
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]:
		await resize(taille)
		var tag := "%dx%d" % [taille.x, taille.y]
		fits(tag)
		shot("suivi-" + tag)
		var pastilles := nodes("YouthGoal_*")
		if not pastilles.is_empty():
			(pastilles[0] as Button).pressed.emit()
			await settle()
			var fenetre := node("YouthDetailPanel")
			check(fenetre != null and root.get_visible_rect().grow(1).encloses(fenetre.get_global_rect()), "Détail entier à l'écran · %s (%s)" % [tag, fenetre.get_global_rect() if fenetre != null else Rect2()])
			shot("suivi-detail-" + tag)
			await press("YouthDetailClose")
	app.bridge.stop()
	print("FORMATION_SUIVI ", JSON.stringify({"checks": checks, "failures": failures}))
	quit(0 if failures.is_empty() else 1)

func liste_tri_filtres() -> void:
	var total := youths().size()
	check(total > 14 and rows().size() == 14, "Quatorze jeunes par page (%d jeunes)" % total)
	check(node("YouthDevelopmentEnable") != null and node("YouthObjective_general") != null, "Suivi à démarrer : bouton et barre")
	check((node("YouthObjective_general") as Button).disabled, "Objectifs fermés tant que le suivi n'est pas démarré")
	fits("1920x1080 avant le suivi")
	shot("suivi-avant-demarrage-1920x1080")
	check(await press("YouthSort_age"), "Tri par âge")
	var ages := rows().map(func(p: Dictionary): return int(p.age))
	var croissants := ages.duplicate()
	croissants.sort()
	check(ages == croissants, "Les plus jeunes d'abord : %s" % str(ages))
	check(await press("YouthSort_minutes"), "Tri par minutes")
	var minutes := rows().map(func(p: Dictionary): return int(p.get("careerMinutes", 0)))
	var decroissantes := minutes.duplicate()
	decroissantes.sort()
	decroissantes.reverse()
	check(minutes == decroissantes, "Minutes décroissantes")
	check(await press("YouthSort_potentiel") and await press("YouthSort_progression"), "Tris potentiel et progression")
	var premier := str(rows()[0].id)
	check(await press("YouthDevelopmentNext") and str(rows()[0].id) != premier and str(node("YouthDevelopmentPage").get("text")).begins_with("2/"), "Page suivante")
	check(await press("YouthDevelopmentPrevious") and str(rows()[0].id) == premier, "Page précédente")
	check(await press("YouthStage_1") and rows().all(func(p: Dictionary): return p.stage == "academy"), "Filtre Académie")
	check(await press("YouthStage_2") and rows().all(func(p: Dictionary): return p.stage == "professional"), "Filtre Jeunes pros")
	check(await press("YouthReviewFilter") and rows().all(func(p: Dictionary): return str(p.review.status) in ["review", "context"]), "Filtre À revoir")
	check(await press("YouthStage_0"), "Filtre Tous")
	var recherche := node("YouthDevelopmentSearch") as LineEdit
	var cherche := str(youths()[0].name)
	recherche.text = cherche
	recherche.text_changed.emit(cherche)
	await settle()
	check(not rows().is_empty() and rows().all(func(p: Dictionary): return str(p.name) == cherche), "Recherche par nom")
	recherche.text = ""
	recherche.text_changed.emit("")
	await settle()
	check(await press("YouthSelectAll") and count() == total, "Tout cocher (%d)" % count())
	check(await press("YouthSelectAll") and count() == 0, "Tout décocher")

func objectifs() -> void:
	check(await press("YouthDevelopmentEnable"), "Démarrer le suivi d'un clic")
	await wait_engine()
	check(app.model.clubLife.youthDevelopment.enabled and windows().is_empty(), "Suivi actif, sans confirmation")
	check(node("YouthDevelopmentEnable") == null, "Le bouton de démarrage disparaît")
	# Trois jeunes du même poste de mêlée, cochés un à un.
	var piliers: Array = youths().filter(func(p: Dictionary): return p.get("focusOptions", []).any(func(o: Dictionary): return o.key == "scrum")).slice(0, 3)
	check(piliers.size() == 3, "Trois jeunes qui peuvent travailler la mêlée")
	var etat: Dictionary = app.management_ui.youth_development
	for p: Dictionary in piliers:
		var recherche := node("YouthDevelopmentSearch") as LineEdit
		recherche.text = str(p.name)
		recherche.text_changed.emit(str(p.name))
		await settle()
		check(await press("YouthSelect_" + str(p.id).validate_node_name()), "Cocher " + str(p.name))
	var champ := node("YouthDevelopmentSearch") as LineEdit
	champ.text = ""
	champ.text_changed.emit("")
	await settle()
	check(count() == 3 and etat.selection.size() == 3, "Trois jeunes cochés")
	var debut := Time.get_ticks_msec()
	check(await press("YouthObjective_scrum"), "Mêlée d'un clic")
	await wait_engine()
	print("LOT trois objectifs en %d ms" % (Time.get_ticks_msec() - debut))
	check(piliers.all(func(p: Dictionary): var j := youth(str(p.id)); return j.plan == "integration" and j.focus == "scrum"), "Mêlée 75/25 donnée aux trois")
	check(windows().is_empty(), "Aucune confirmation")
	check(node("YouthObjective_scrum").get_meta("allume") == true and node("YouthShare_integration").get_meta("active") == true, "Objectif et répartition allumés")
	shot("suivi-selection-1920x1080")
	fits("1920x1080 trois cochés")
	check(await press("YouthShare_specialist"), "Répartition 50/50")
	await wait_engine()
	check(piliers.all(func(p: Dictionary): var j := youth(str(p.id)); return j.plan == "specialist" and j.focus == "scrum"), "50/50, qualité gardée")
	check(await press("YouthObjective_general"), "Général d'un clic")
	await wait_engine()
	check(piliers.all(func(p: Dictionary): var j := youth(str(p.id)); return j.plan == "general" and j.focus == null), "Général donné aux trois")
	check(node("YouthShare_general").get_meta("active") == true, "100/0 allumé")
	# Tout le monde d'un coup : le lot part jeune par jeune, jusqu'au dernier.
	check(await press("YouthSelectAll") and count() == youths().size(), "Tout cocher pour un lot complet")
	debut = Time.get_ticks_msec()
	check(await press("YouthShare_integration"), "75/25 à tout le centre")
	await wait_engine()
	print("LOT %d objectifs en %d ms" % [youths().size(), Time.get_ticks_msec() - debut])
	var manques := youths().filter(func(p: Dictionary): return p.canPlan and p.plan != "integration")
	check(manques.is_empty(), "Les %d jeunes ont l'objectif (%d manquants)" % [youths().size(), manques.size()])
	check(await press("YouthSelectAll") and count() == 0, "Tout décocher après le lot")
	for p: Dictionary in piliers: etat.selection[str(p.id)] = true
	check(await press("YouthSort_progression"), "Liste redessinée")

## Un jeune qui a une progression ciblée en cours : « 100/0 » et « Général » préviennent avant le clic.
func alerte_remise() -> void:
	var etat: Dictionary = app.management_ui.youth_development
	var cible: Dictionary = youths().filter(func(p: Dictionary): return p.canPlan and p.activeFocus != null and p.activeFocus != "equilibre")[0]
	cible.current.focusedXP = 0.4
	etat.selection = {str(cible.id): true}
	check(await press("YouthSort_progression"), "Barre redessinée")
	for id in ["YouthShare_general", "YouthObjective_general"]:
		check(node(id).find_child("YouthPlanReset", false, false) != null and node(id).tooltip_text.contains("repart de zéro"), "Alerte avant remise à zéro · " + id)
	cible.current.focusedXP = 0.0
	check(await press("YouthSort_progression") and node("YouthShare_general").find_child("YouthPlanReset", false, false) == null, "Pas d'alerte sans progression ciblée")
	etat.selection = {}

func detail() -> void:
	var pastilles := nodes("YouthGoal_*")
	check(not pastilles.is_empty(), "Pastilles d'objectif")
	if pastilles.is_empty(): return
	(pastilles[0] as Button).pressed.emit()
	await settle()
	for id in ["YouthDetailPanel", "YouthReviewState", "YouthRecentReview", "YouthReviewAdvice"]:
		check(node(id) != null, "Détail du suivi : " + id)
	check(windows().is_empty(), "Détail dans la page, pas de fenêtre système")
	check(node("YouthProgressBlock") != null and node("YouthGeneralProgress") != null and str(node("YouthProgressShares").get("text")).contains("CIBLÉE"), "Détail : progression générale et ciblée")
	await echap()
	check(node("YouthDetail") == null and windows().is_empty() and node("FormationSubpage_suivi") != null, "Échap ferme le détail seul, sans menu de la carrière (%s)" % ", ".join(windows().map(func(w: Node): return str(w.name))))
	(nodes("YouthGoal_*")[0] as Button).pressed.emit()
	await settle()
	check(await press("YouthDetailClose") and node("YouthDetail") == null, "Détail refermé")
	var conseille: Array = youths().filter(func(p: Dictionary): return p.canPlan and p.review.recommendation.get("suggestedPlan") != null and p.review.recommendation.suggestedPlan != p.plan and p.review.recommendation.suggestedPlan in p.availablePlans)
	if conseille.is_empty(): return
	var cible: Dictionary = conseille[0]
	var recherche := node("YouthDevelopmentSearch") as LineEdit
	recherche.text = str(cible.name)
	recherche.text_changed.emit(str(cible.name))
	await settle()
	check(await press("YouthGoal_" + str(cible.id).validate_node_name()) and await press("YouthReviewApply"), "Objectif conseillé d'un clic")
	await wait_engine()
	check(youth(str(cible.id)).plan == cible.review.recommendation.suggestedPlan, "Objectif conseillé appliqué")
	var champ := node("YouthDevelopmentSearch") as LineEdit
	champ.text = ""
	champ.text_changed.emit("")
	await settle()
