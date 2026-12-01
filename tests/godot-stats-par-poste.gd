extends SceneTree
# Carrière Monde, vraie navigation et feuilles projetées contrôlées pour distinguer les dénominateurs.
const Flow = preload("helpers/contextual_flow.gd")
const Roster = preload("res://ui/immersive08/squad_canvas.gd")

var app: Control
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", message)

func settle(frames := 8) -> void:
	for frame in frames: await process_frame

func idle() -> void:
	var deadline := Time.get_ticks_msec() + 120000
	while app.waiting and Time.get_ticks_msec() < deadline: await process_frame
	app.timer.stop()
	await settle()

func finish() -> void:
	print("STATS PAR POSTE : ", checks, " contrôles ; ", failures, " échec(s)")
	if app != null: app.bridge.stop()
	quit(0 if failures == 0 else 1)

func match_row(competition: String, minutes: int, tries: int, metres: Variant, tackles: int, missed: Variant) -> Dictionary:
	return {
		"competitionId": competition, "competition": "Championnat" if competition == "league" else "Coupe",
		"minutes": minutes, "essais": tries, "metres": metres, "plaquages": tackles,
		"plaquagesManques": missed, "adversaire": "Adversaire", "note": 6.5,
	}

func label_text(node: Node, child: String) -> String:
	if node == null: return ""
	var label := node.find_child(child, true, false) as Label
	return label.text if label != null else ""

func row(panel: Node, player: Dictionary) -> Control:
	return panel.find_child("PosteStats_" + str(player.id).validate_node_name(), true, false) as Control

func current_rows(panel: Node) -> Node:
	return panel.find_child("PosteStatsLignes", true, false)

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	await idle()
	app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	await idle()
	check(app.bridge.last_response_ok, "Création Monde : " + app.last_error)
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach): app.coach.close()
	var groups := {}
	for candidate: Dictionary in app.model.get("squad", []):
		var key := str(Roster.primary_numbers(candidate))
		if key != "[]":
			if not groups.has(key): groups[key] = []
			groups[key].append(candidate)
	var players: Array = []
	var outside: Dictionary = {}
	for key: String in groups:
		if groups[key].size() >= 3 and players.is_empty(): players = groups[key]
	for key: String in groups:
		if not players.is_empty() and key != str(Roster.primary_numbers(players[0])):
			outside = groups[key][0]
			break
	check(players.size() >= 3 and not outside.is_empty(), "La carrière fournit trois coéquipiers de même poste et un autre poste")
	if players.size() < 3 or outside.is_empty(): return finish()
	var player: Dictionary = players[0]
	var peer_a: Dictionary = players[1]
	var peer_b: Dictionary = players[2]
	var records := {}
	records[player.id] = {"historique": [
		match_row("league", 40, 1, 21, 2, 1), match_row("league", 80, 2, 75, 4, 2),
		match_row("league", 20, 0, 700, 70, null),
		match_row("cup", 80, 1, 35, 3, 0), match_row("cup", 80, 0, 45, 2, 0),
	]}
	records[peer_a.id] = {"historique": [match_row("league", 80, 1, 40, 5, 0), match_row("league", 80, 0, 40, 2, 1), match_row("cup", 80, 0, 50, 3, 0)]}
	records[peer_b.id] = {"historique": [match_row("league", 80, 0, 40, 3, 1), match_row("cup", 80, 0, 60, 2, 0), match_row("cup", 60, 0, 10, 2, 0)]}
	records[outside.id] = {"historique": [match_row("league", 80, 23, 100, 19, 0), match_row("cup", 80, 20, 80, 10, 0)]}
	var cups: Array = records[player.id].historique
	cups.append(match_row("", 80, 90, 900, 90, 0))
	app.model.clubLife.matchNotes = {"joueurs": records}
	app._navigate("Effectif")
	check(app.navigation_controller.open_entity({"kind":"player", "id":str(player.id)}), "Ouverture de la fiche depuis l'effectif")
	await settle()
	var tab := app.find_child("FullPlayerTab2", true, false) as Button
	check(tab != null, "Onglet Performances existant")
	if tab == null: return finish()
	tab.pressed.emit()
	await settle()
	var panel := app.find_child("PlayerPosteStats", true, false) as Panel
	check(panel != null, "Performances par poste dans l'entrée existante")
	if panel == null: return finish()
	var choice := panel.find_child("PosteStatsCompetition", true, false) as OptionButton
	check(choice != null and choice.item_count == 2, "Compétitions connues seulement")
	if choice == null or choice.item_count != 2: return finish()
	check(choice.get_item_text(choice.selected) == "Championnat", "Dernière compétition du joueur sélectionnée par défaut")
	check("POSTE PRINCIPAL ACTUEL" in label_text(panel, "PosteStatsPerimetre"), "Périmètre du poste affiché")
	var info := row(panel, player)
	check(info != null, "Ligne du joueur consulté")
	if info == null: return finish()
	check(label_text(info, "PosteStatsMinutes") == "140′", "Les minutes restent le total des matchs de cette compétition")
	check(label_text(info, "PosteStatsEssais") == "1,7", "Essais par 80, somme des essais rapportée aux minutes")
	check(label_text(info, "PosteStatsMetres") == "64 · 120′", "Mètres sur la feuille homogène, minutes couvertes visibles")
	check(label_text(info, "PosteStatsPlaquages") == "6/9 · 120′", "Les deux moitiés du ratio viennent des mêmes lignes")
	check(row(panel, outside) == null, "Un autre poste principal est exclu")
	check(row(panel, peer_a) != null and row(panel, peer_b) != null and row(panel, peer_a).get_index() < row(panel, peer_b).get_index(), "Championnat : 160 minutes avant 80")
	check(app.find_child("PlayerMatchHistoryRows", true, false) != null, "L'historique reste disponible")

	choice.select(1)
	choice.item_selected.emit(1)
	await settle()
	check(current_rows(panel).get_child_count() == 3, "Le filtre remplace les lignes, sans anciennes entrées")
	check(row(panel, peer_b) != null and row(panel, peer_a) != null and row(panel, peer_b).get_index() < row(panel, peer_a).get_index(), "Coupe : 140 minutes avant 80")
	check(label_text(row(panel, player), "PosteStatsEssais") == "0,5", "Essais de coupe seulement")

	records[player.id].historique = [match_row("cup", 20, 1, 11, 0, 0)]
	app._render()
	await settle()
	panel = app.find_child("PlayerPosteStats", true, false) as Panel
	info = row(panel, player)
	check("ÉCHANTILLON INSUFFISANT" in label_text(panel, "PosteStatsEtat"), "Échantillon insuffisant visible")
	check(label_text(info, "PosteStatsEssais") == "1 total", "Petit volume affiché sans extrapolation")
	check(label_text(info, "PosteStatsPlaquages") == "0/0", "Aucune tentative comptée reste une donnée disponible")
	check(row(panel, peer_a) == null and row(panel, peer_b) == null, "Pas de comparaison sur 20 minutes")

	root.size = Vector2i(1280, 720)
	await settle(20)
	app._render()
	await settle()
	panel = app.find_child("PlayerPosteStats", true, false) as Panel
	choice = panel.find_child("PosteStatsCompetition", true, false) as OptionButton
	var entete: Label
	for child: Node in panel.get_children():
		if child is Label and child.text == "PLAQ. RÉUSSIS / TENTÉS": entete = child
	var status := panel.find_child("PosteStatsEtat", true, false) as Label
	var rect := choice.get_global_rect()
	check(entete != null and not rect.intersects(entete.get_global_rect()), "720p : le filtre ne recouvre pas l’en-tête des plaquages")
	check(status != null and not rect.intersects(status.get_global_rect()), "720p : l’état de l’échantillon reste dégagé")

	records[player.id].historique = [match_row("cup", 80, 0, 700, 70, null)]
	app._render()
	await settle()
	panel = app.find_child("PlayerPosteStats", true, false) as Panel
	info = row(panel, player)
	check(label_text(info, "PosteStatsEssais") == "0", "Zéro essai enregistré reste zéro")
	check(label_text(info, "PosteStatsMetres") == "—" and label_text(info, "PosteStatsPlaquages") == "—", "Ancienne feuille : séries non comparables, données absentes")
	records[player.id].historique = []
	app._render()
	await settle()
	panel = app.find_child("PlayerPosteStats", true, false) as Panel
	check("AUCUNE FEUILLE" in label_text(panel, "PosteStatsEtat"), "Aucun historique exploitable")
	finish()
