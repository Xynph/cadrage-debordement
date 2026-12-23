extends SceneTree
## Compétitions › Statistiques (choix de Léo du 07/12/2026 : maquettes A, B, C en sous-onglets). Godot réel + worker réel,
## carrière Monde.
## 1. Première journée (rien joué) : trois sous-onglets sans erreur, états pauvres (pastilles), sans défilement.
## 2. Après deux matchs : JOUEURS (trois classements, valeurs = projection du moteur, ton club surligné, colonne au choix,
##    familles), CLUBS (nuage, paires d'axes, chiffres clés avec rang), SAISON (trajectoire = rang officiel, barres contre la
##    moyenne, liste triable, « Mon club ») ; aucun défilement, aucun texte coupé, aux trois tailles ; clic sur un de nos
##    joueurs → sa fiche.
## CD_STATS_CAPTURES=<dossier> : captures stats-<vue>-<largeur>.png.
const Flow = preload("helpers/contextual_flow.gd")
const Stats = preload("res://ui/immersive08/competition_statistiques.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_STATS_CAPTURES")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)
func settle(frames := 8) -> void:
	for frame in frames: await process_frame
func wait_worker(limit_ms := 90000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
func found(id: String) -> Control: return app.find_child(id, true, false) as Control
func press(id: String) -> bool:
	var control := found(id) as Button
	check(control != null and control.is_visible_in_tree() and not control.disabled, "Bouton présent · " + id)
	if control == null: return false
	control.pressed.emit()
	await settle(12)
	return true

func coupes(racine: Node) -> Array:
	var sortie: Array = []
	if racine == null: return sortie
	for n: Node in racine.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text.is_empty() or l.autowrap_mode != TextServer.AUTOWRAP_OFF: continue
		if l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x + 1.5: sortie.append(l.text)
	for n: Node in racine.find_children("Stats*", "Button", true, false):
		var b := n as Button
		if not b.is_visible_in_tree() or b.text.is_empty(): continue
		var marge := b.get_theme_stylebox("normal").get_minimum_size().x if b.get_theme_stylebox("normal") != null else 0.0
		if b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x + marge > b.size.x + 1.5: sortie.append(b.text)
	return sortie

func sans_defilement(contexte: String) -> void:
	if not is_instance_valid(app.body) or not is_instance_valid(app.body_scroll):
		check(false, contexte + " : page absente")
		return
	check(app.body.get_combined_minimum_size().y <= app.body_scroll.size.y + 1.0, contexte + " : page sans défilement (%d > %d)" % [app.body.get_combined_minimum_size().y, app.body_scroll.size.y])

func capture(nom: String) -> void:
	if captures.is_empty(): return
	if is_instance_valid(app.coach):
		if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
		app.coach.close()
	await settle(20)
	await create_timer(1.2).timeout
	var image := root.get_texture().get_image()
	if image != null: image.save_png(captures.path_join("stats-%s-%d.png" % [nom, image.get_width()]))

func taille(v: Vector2i) -> void:
	root.mode = Window.MODE_WINDOWED
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		root.borderless = true
	root.size = v
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_size(v)
		await create_timer(0.5).timeout
	await settle(6)
	app._render(false)
	await settle(16)

## Ouvre Compétitions › Statistiques sur la vue voulue et attend la projection du moteur.
func ouvrir(vue: String) -> void:
	app._clear_dialogs()
	app.management_ui.erase("competition_page")
	if not app.management_ui.get("competition") is Dictionary: app.management_ui.competition = {}
	app.management_ui.competition.tab = "stats"
	app.management_ui.competition.stats_vue = vue
	app._navigate("Classements")
	await settle(12)
	await wait_worker()
	await settle(12)

func stats() -> Dictionary:
	var s: Variant = app.model.get("competitionStats")
	return s if s is Dictionary else {}

func controle_page(contexte: String, racine_id: String) -> void:
	sans_defilement(contexte)
	var page := found("CarnetStandings")
	check(coupes(page).is_empty(), contexte + " : aucun texte coupé (%s)" % str(coupes(page).slice(0, 6)))
	check(found(racine_id) != null, contexte + " : bloc " + racine_id)

# ---------------------------------------------------------------- 1. première journée

func premiere_journee() -> void:
	await ouvrir("joueurs")
	var st := stats()
	check(not st.is_empty() and bool(st.get("disponible", false)) and int(st.get("jouees", -1)) == 0, "Première journée : projection reçue, rien joué (%s)" % str(st.get("jouees")))
	check(found("StatsVue_joueurs") != null and found("StatsVue_clubs") != null and found("StatsVue_saison") != null, "Trois sous-onglets")
	check(found("StatsVide") != null, "Première journée : pastille d'état pauvre")
	controle_page("J0 joueurs", "StatsClassements")
	await press("StatsVue_clubs")
	controle_page("J0 clubs", "StatsNuage")
	await press("StatsVue_saison")
	controle_page("J0 saison", "StatsTrajectoire")
	var trace := app.find_child("StatsTrajectoireTrace", true, false) as Line2D
	check(trace != null and trace.get_point_count() == 0,"J0 : courbe posée sans point")

# ---------------------------------------------------------------- 2. après deux matchs

func joueurs() -> void:
	var st := stats()
	var liste: Array = st.get("joueurs", [])
	check(liste.size() >= 50, "Joueurs mesurés : %d" % liste.size())
	var etat: Dictionary = app.management_ui.competition
	for i in 3:
		var cle := str(etat.stats_colonnes[i])
		var attendu := Stats.classement_joueurs(liste, cle, Stats._minimum_matchs(st))
		var premiere := found("StatsJoueur_%d_0" % i)
		check(premiere != null and not attendu.is_empty(), "Colonne %d (%s) : première ligne" % [i, cle])
		if premiere == null or attendu.is_empty(): continue
		var valeur := premiere.find_child("StatsValeur", true, false) as Label
		check(valeur != null and valeur.text == Stats.texte_joueur(cle, attendu[0][1]), "Colonne %d : valeur du premier = moteur (%s / %s)" % [i, valeur.text if valeur else "?", Stats.texte_joueur(cle, attendu[0][1])])
		var lignes := app.find_children("StatsJoueur_%d_*" % i, "Button", true, false)
		check(lignes.size() >= mini(8, attendu.size()) - 1, "Colonne %d : %d lignes" % [i, lignes.size()])
	# Ton club surligné : toute ligne d'un joueur du club porte la marque.
	var nous: Array = app.find_children("StatsJoueur*", "Button", true, false).filter(func(b: Node) -> bool: return bool(b.get_meta("nous", false)))
	check(nous.all(func(b: Node) -> bool: return b.find_child("StatsNous", false, false) != null), "Nos joueurs surlignés (%d)" % nous.size())
	# Changer la statistique d'une colonne (menu) puis une famille.
	var menu := app.find_child("StatsMenuColonne_1", true, false) as PopupMenu
	check(menu != null and menu.item_count >= 15, "Menu de colonne : toutes les mesures (%d)" % (menu.item_count if menu else 0))
	if menu != null:
		var index := -1
		for k in menu.item_count:
			if menu.get_item_text(k) == "Franchissements": index = menu.get_item_id(k)
		menu.id_pressed.emit(index)
		await settle(16)
		check(str(app.management_ui.competition.stats_colonnes[1]) == "franchissements" and str(found("StatsColonneChoix_1").get_meta("statistique")) == "franchissements", "Un clic : la colonne passe aux franchissements")
	await press("StatsFamille_defense")
	check(app.management_ui.competition.stats_colonnes == ["plaquages", "recuperations", "plaquagesManques"], "Famille Défense : trois colonnes")
	await press("StatsFamille_attaque")

func clubs() -> void:
	await press("StatsVue_clubs")
	var st := stats()
	var nuage := app.find_children("StatsNuageClub_*", "Button", true, false)
	check(nuage.size() == st.get("clubs", []).size(), "Nuage : un blason par club (%d / %d)" % [nuage.size(), st.get("clubs", []).size()])
	check(found("StatsNuageNous") != null, "Nuage : ton club cerclé d'or")
	var noms := app.find_children("StatsNuageNom_*", "Label", true, false)
	check(noms.size() * 2 >= nuage.size(), "Nuage : noms à côté des blasons (%d / %d)" % [noms.size(), nuage.size()])
	check(noms.any(func(l: Node) -> bool: return (l as Label).get_theme_color("font_color").is_equal_approx(Stats.Charte.OR)), "Nuage : nom de ton club en or")
	var chevauchements := 0
	for a: Node in noms:
		for b: Node in nuage:
			if (a as Control).get_global_rect().grow(-2).intersects((b as Control).get_global_rect().grow(-2)): chevauchements += 1
	check(chevauchements == 0, "Nuage : aucun nom sur un blason (%d)" % chevauchements)
	for i in Stats.PAIRES.size():
		await press("StatsPaire_%d" % i)
		check(found("StatsNuage") != null and int(app.management_ui.competition.stats_paire) == i, "Paire d'axes %d" % i)
	await press("StatsPaire_0")
	var pour := found("StatsChiffre_pour")
	var r := Stats.rang_club(st.clubs, app.model.club.id, "pour", 1)
	check(pour != null and int(pour.get_meta("rang")) == int(r.rang) and int(r.rang) >= 1, "Chiffres clés : rang des points marqués (%s)" % str(r.rang))
	check(found("StatsTop_points_0") != null, "Meilleurs joueurs")

## Deux clubs presque superposés : aucun nom ne se pose sur le blason du voisin.
class PageFactice extends RefCounted:
	var identities := {1: {"id": 1, "name": "Alpha XV"}, 2: {"id": 2, "name": "Bravo XV"}}
	var own := {}

func nuage_superpose() -> void:
	var toile := Control.new()
	root.add_child(toile)
	var centres: Array[Vector2] = [Vector2(300, 200), Vector2(306, 212)]
	var blasons: Array[Control] = []
	for centre: Vector2 in centres:
		blasons.append(Stats.D.rect(toile, Rect2(centre - Vector2(20, 20), Vector2(40, 40)), Color.WHITE))
	var points: Array = [[{"id": 1}, 300.0, 200.0], [{"id": 2}, 306.0, 212.0]]
	Stats._etiquettes_nuage(PageFactice.new(), toile, Rect2(0, 0, 600, 400), points, func(x: float, y: float) -> Vector2: return Vector2(x, y), 40.0)
	await settle(4)
	var noms := toile.find_children("StatsNuageNom_*", "Label", true, false)
	check(noms.size() == 2, "Nuage superposé : deux noms (%d)" % noms.size())
	for l: Control in noms:
		var voisin: Control = blasons[1] if str(l.name) == "StatsNuageNom_1" else blasons[0]
		check(not l.get_global_rect().grow(-2).intersects(voisin.get_global_rect().grow(-2)), "Nuage superposé : %s hors du blason voisin" % l.name)
	toile.queue_free()

func saison() -> void:
	await press("StatsVue_saison")
	var st := stats()
	var t: Array = st.get("trajectoires", {}).get(str(int(app.model.club.id)), [])
	var row: Dictionary = {}
	for l: Dictionary in app.model.leagues:
		for c: Dictionary in l.get("rows", []):
			if c.id == app.model.club.id and str(l.id) == str(st.league): row = c
	check(not t.is_empty() and int(t[-1]) == int(row.get("rank", -1)), "Trajectoire : dernier rang = classement officiel (%s / %s)" % [str(t), str(row.get("rank"))])
	check(found("StatsDomaine_pour") != null and found("StatsDomaine_pour").find_child("StatsMoyenne", true, false) != null, "Barres par domaine avec la moyenne de la ligue")
	await press("StatsTri_plaquages")
	var premiere := found("StatsListe_0")
	var attendu := Stats.classement_joueurs(st.joueurs, "plaquages", 1)
	check(premiere != null and (premiere.find_child("StatsValeur", true, false) as Label).text == Stats.texte_joueur("plaquages", attendu[0][1]), "Liste triée par plaquages")
	await press("StatsMonClub")
	var lignes := app.find_children("StatsListe_*", "Button", true, false)
	check(not lignes.is_empty() and lignes.all(func(b: Node) -> bool: return bool(b.get_meta("nous", false))), "« Mon club » : seulement nos joueurs (%d)" % lignes.size())
	# Clic sur un de nos joueurs : sa fiche.
	var clic: Button = lignes[0] if not lignes.is_empty() else null
	if clic != null:
		clic.pressed.emit()
		await settle(20)
		check(app.route == "Effectif" and str(app.selected_player) != "", "Clic sur un de nos joueurs : sa fiche (%s)" % app.route)
	await ouvrir("saison")
	await press("StatsMonClub")

## Clic réel (événements souris) au centre d'un contrôle : vérifie que rien ne le recouvre.
func clic_reel(c: Control) -> void:
	var centre := c.get_global_rect().get_center()
	var survol := InputEventMouseMotion.new()
	survol.position = centre
	survol.global_position = centre
	root.push_input(survol)
	await settle(2)
	var dessus := root.gui_get_hovered_control()
	if dessus != c and (dessus == null or not c.is_ancestor_of(dessus)):
		check(false, "Clic réel : %s recouvert par %s" % [c.name, str(dessus.name) if dessus != null else "rien"])
	for enfonce in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = enfonce
		e.position = centre
		e.global_position = centre
		root.push_input(e)
		await settle(2)
	await settle(12)

## Jour sans match : le bandeau des Clubs reprend le repli de la colonne de droite.
func jour_sans_match() -> void:
	await ouvrir("clubs")
	var page := found("CarnetStandings")
	var sans := page != null and (page.get("next_fixture") is Dictionary) and (page.get("next_fixture") as Dictionary).is_empty()
	var textes := app.find_children("*", "Label", true, false).map(func(l: Node) -> String: return (l as Label).text)
	check(not textes.has("AUCUN MATCH PROGRAMMÉ"), "Clubs hors jour de match : pas de « aucun match programmé »")
	if sans:
		var titre := app.find_child("StatsBandeauProchainTitre", true, false) as Label
		check(titre != null and not titre.text.is_empty(), "Clubs hors jour de match : prochain rendez-vous (%s)" % (titre.text if titre != null else "absent"))
	else:
		print("jour sans match : rencontre déjà annoncée ce jour-là")

## Choix au menu des compétitions (vrai clic) puis coupe d'Europe à poules : statistiques remplies.
func menu_et_coupe() -> void:
	await ouvrir("joueurs")
	var bouton := found("StandingsDivisionMenu") as Button
	check(bouton != null, "Menu des compétitions")
	if bouton == null: return
	await clic_reel(bouton)
	var liste := found("StandingsDivisionList")
	check(liste != null and liste.visible, "Menu ouvert par un vrai clic")
	var item: Button = null
	for cup in ["champions", "challenge"]:
		item = found("StandingsDivision_" + cup) as Button
		if item != null: break
	check(item != null, "Coupe d'Europe proposée au menu")
	if item == null: return
	var voulu := str(item.name).trim_prefix("StandingsDivision_")
	await clic_reel(item)
	check(str(app.get("table_division")) == voulu, "Vrai clic sur la coupe : reçu par le menu (%s)" % str(app.get("table_division")))
	var st := stats()
	for essai in 8:
		await settle(6)
		await wait_worker()
		st = stats()
		if str(st.get("league", "")) == voulu: break
	check(str(st.get("league", "")) == voulu, "Clic sur la coupe au menu : elle s'affiche (%s)" % str(st.get("league")))
	check(bool(st.get("disponible", false)) and bool(st.get("coupe", false)) and st.get("clubs", []).size() >= 18, "Coupe : statistiques disponibles (%d clubs)" % st.get("clubs", []).size())
	check(int(st.get("journees", 0)) >= 4, "Coupe : journées de poule (%d)" % int(st.get("journees", 0)))
	controle_page("coupe joueurs", "StatsClassements")
	await press("StatsVue_clubs")
	controle_page("coupe clubs", "StatsNuage")
	await press("StatsVue_saison")
	controle_page("coupe saison", "StatsTrajectoire")
	await capture("coupe")
	# Retour au championnat du club pour la suite.
	app.management_ui.erase("competition_page")
	app.management_ui.competition = {}
	await ouvrir("joueurs")

func tailles() -> void:
	for t: Vector2i in TAILLES:
		await taille(t)
		for v: Array in [["joueurs", "StatsClassements"], ["clubs", "StatsNuage"], ["saison", "StatsGrandeListe"]]:
			await ouvrir(str(v[0]))
			controle_page("%s %d" % [v[0], t.x], str(v[1]))
			await capture(str(v[0]))

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 60000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	check(await Flow.command_wait(app, self, check, "new_career", {"mode": "world-champ", "club": 0, "start": "premiers-clubs"}), "Carrière Monde créée")
	await wait_worker()
	await Flow.settle_club_meetings(app, self, check)
	await wait_worker()
	if is_instance_valid(app.coach): app.coach.close()
	if not captures.is_empty() and app.coach.profile != null: app.coach.profile.data.enabled = false
	await premiere_journee()
	for m in 2:
		check(await Flow.play_to_result(app, self, check), "Match %d joué" % (m + 1))
	await jour_sans_match()
	check(await Flow.prepare_match_day(app, self, check), "Jour du match suivant")
	await ouvrir("joueurs")
	check(int(stats().get("jouees", 0)) >= 2, "Deux journées jouées (%s)" % str(stats().get("jouees")))
	await joueurs()
	await clubs()
	await nuage_superpose()
	await saison()
	await menu_et_coupe()
	if not captures.is_empty(): await taille(TAILLES[0])
	await tailles()
	print("STATS_TABLEAUX %d controles, %d echec(s)" % [checks, failures.size()])
	quit(1 if not failures.is_empty() else 0)
