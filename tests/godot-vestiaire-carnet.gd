extends SceneTree
## Vestiaire › Engagements et historique, « Carnet du coach » (choix B de Léo, 07/12/2026) : compteurs, parole tenue,
## engagements (rôles et promesses de temps de jeu) triables, journal avec la suite en ▲ / ▼ ; état vide propre ;
## rien ne déborde ni n'est coupé à 1280 × 720, 1920 × 1080 et 2560 × 1440.
const Carnet = preload("res://ui/immersive08/locker_carnet.gd")
const C = preload("res://ui/immersive08/components.gd")
var checks := 0
var failures: Array[String] = []

class Navigation extends Node:
	var opened: Array = []
	func nouvelle_navigation() -> void: pass
	func entity_available(target: Dictionary) -> bool: return str(target.get("kind", "")) == "player"
	func open_entity(target: Dictionary, _source: Window = null) -> bool:
		opened.append(target.duplicate(true))
		return true

class Host extends Control:
	var model: Dictionary = {}
	var management_ui: Dictionary = {}
	var navigation_controller: Node
	var waiting := false
	var canvas: Control
	func _command(_name: String, _payload: Dictionary) -> void: pass
	func _navigate(_route: String) -> void: pass
	func _render() -> void:
		if is_instance_valid(canvas): remove_child(canvas); canvas.queue_free()
		canvas = Control.new()
		canvas.name = "ImmersiveLockerRoom"
		add_child(canvas)
		canvas.size = Vector2(2248, 1244) * C.density
		Carnet.build(self, canvas, model.clubLife.relationships)

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)
func settle() -> void:
	for frame in 4: await process_frame

func sample() -> Dictionary:
	var squad: Array = []
	var players: Array = []
	for i in 12:
		var id := "p%d" % i
		squad.append({"id": id, "name": "Maximilien VANDERMEULEN%d" % i, "pos": "Troisième ligne aile", "portraitIndex": i})
		players.append({"id": id, "pos": "Centre", "score": 60, "minutes": 100 + i * 10, "promiseHistory": []})
	players[3].promiseHistory = [{"status": "promise", "season": 1, "round": 1, "minutes": 0, "target": "titulaire"}, {"status": "kept", "season": 1, "round": 4, "minutes": 170, "target": "titulaire"}]
	players[4].promiseHistory = [{"status": "promise", "season": 1, "round": 2, "minutes": 0, "target": "cadre"}]
	players[4].promise = {"target": "cadre", "minutes": 70, "completed": 1}
	players[5].promiseHistory = [{"status": "promise", "season": 1, "round": 0, "minutes": 0, "target": "rotation"}, {"status": "broken", "season": 1, "round": 3, "minutes": 20, "target": "rotation"}]
	var commitments: Array = []
	for i in 9: commitments.append({"playerId": "p%d" % (i % 12), "status": ["open", "honored", "broken", "expired"][i % 4], "target": 60, "baseline": 90, "originWeek": i, "dueWeek": i + 2})
	var history: Array = []
	for i in 10: history.append({"playerId": "p%d" % i, "season": 1, "week": 9 - i, "title": "Un joueur doute de sa place, longue décision du vestiaire", "kind": ["tension", "contrat", "leadership"][i % 3], "choice": ["ecouter", "cadrer", "responsabiliser"][i % 3]})
	return {"squad": squad, "clubLife": {"relationships": {"players": players, "commitments": commitments, "history": history,
		"promiseOptions": [{"id": "rotation", "minutes": 80}, {"id": "titulaire", "minutes": 160}, {"id": "cadre", "minutes": 200}]}}}

func effet_chiffre(texte: String) -> bool:
	for i in texte.length() - 1:
		if texte[i] in ["+", "−", "-"] and texte[i + 1].is_valid_int(): return true
	return false

func geometrie(host: Host, taille: Vector2i, etat: String) -> void:
	var ecran := Rect2(Vector2.ZERO, Vector2(taille))
	for c: Control in host.canvas.find_children("*", "Control", true, false):
		if c.is_visible_in_tree() and c.size.x > 0: check(ecran.grow(1).encloses(c.get_global_rect()), "Dans l'écran %s %s : %s %s" % [etat, taille, c.name, c.get_global_rect()])
	for l: Label in host.canvas.find_children("*", "Label", true, false):
		if not l.is_visible_in_tree() or l.text.is_empty() or l.autowrap_mode != TextServer.AUTOWRAP_OFF or l.size.x <= 0: continue
		var largeur := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
		check(largeur <= l.size.x + 2, "Texte entier %s %s : « %s » (%d > %d)" % [etat, taille, l.text, largeur, l.size.x])

## Journal : les pastilles restent dans leur ligne (ni filet ni titre suivant dessus), le (i) loin du visage.
func journal(host: Host, taille: Vector2i) -> void:
	for i in 8:
		var suite := host.find_child("LockerCarnetSuite_%d" % i, true, false) as Control
		var suivant := host.find_child("LockerCarnetJournalNom_%d" % (i + 1), true, false) as Control
		if suite == null: break
		check(suite.size.y + .5 >= suite.get_combined_minimum_size().y, "Pastilles dans leur cadre %s ligne %d" % [taille, i])
		if suivant != null: check(suite.get_global_rect().end.y <= suivant.get_global_rect().position.y + 1, "Pastilles %d sous le titre suivant %s (%s / %s)" % [i, taille, suite.get_global_rect(), suivant.get_global_rect()])
		var lien := host.find_child("LockerCarnetJournalJoueur_%d" % i, true, false) as Control
		if lien == null: continue
		var r := lien.get_global_rect()
		var visage := Vector2(r.end.x - 28 * C.density, r.get_center().y)
		for info: Control in lien.find_children("CarteJoueurInfo*", "Control", true, false):
			check(not info.get_global_rect().has_point(visage), "Clic au centre du visage %d %s : pas le (i)" % [i, taille])

## Rien d'écrit encore : les joueurs à qui promettre (le moins content d'abord), les voix du groupe, un clic ouvre le joueur.
func debut(host: Host, taille: Vector2i) -> void:
	var joueurs: Array = []
	for i in 12: joueurs.append({"id": "p%d" % i, "pos": "Centre", "score": 80 - i, "promiseAvailable": i != 11, "promiseHistory": [], "personality": {"trait": "Loyal", "leadership": 50 + i}})
	host.model.clubLife.relationships = {"players": joueurs, "commitments": [], "history": [], "leaderId": "p3",
		"event": {"playerId": "p7", "kind": "contrat", "title": "Une échéance contractuelle pèse sur le groupe", "key": "1:1", "choices": []}}
	host._render(); await settle()
	geometrie(host, taille, "début")
	check(host.find_children("LockerCarnetCompteur_*", "", true, false).is_empty(), "Début : pas de compteurs à zéro")
	var premiers: Array = []
	for i in 3: premiers.append(str(host.find_child("LockerDebutJoueur_%d" % i, true, false).get_meta("player_id")) if host.find_child("LockerDebutJoueur_%d" % i, true, false) != null else "")
	check(premiers == ["p7", "p10", "p9"], "Début : celui qui attend une décision, puis les moins contents à qui promettre (%s)" % [premiers])
	check(host.find_child("LockerDebutVoix_0", true, false) != null and str(host.find_child("LockerDebutVoix_0", true, false).get_meta("player_id")) == "p11", "Début : la plus forte voix du groupe en tête")
	(host.find_child("LockerDebutPromettre_1", true, false) as Button).pressed.emit(); await settle()
	check(host.management_ui.get("immersive08_locker_tab") == "people" and host.management_ui.relationships.playerId == "p10", "« Promettre » : ouvre le joueur dans Entretiens et duos")
	host.management_ui = {}

func texte(host: Host, nom: String) -> String:
	var n := host.find_child(nom, true, false)
	if n == null: return ""
	var morceaux: Array = []
	for l: Label in n.find_children("*", "Label", true, false): morceaux.append(l.text)
	return " ".join(morceaux)

func run() -> void:
	var host := Host.new()
	root.add_child(host)
	host.navigation_controller = Navigation.new(); host.add_child(host.navigation_controller)
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = taille
		host.size = Vector2(taille)
		C.configure(taille.y, taille.x)
		host.model = sample()
		host.management_ui = {}
		host._render(); await settle()
		geometrie(host, taille, "rempli")
		journal(host, taille)
		var plein := host.model.duplicate(true)
		host.model.clubLife.relationships = {"players": [], "commitments": [], "history": []}
		host._render(); await settle()
		geometrie(host, taille, "vide")
		check(host.canvas.find_children("LockerCarnetVide", "", true, false).size() == 2, "Vide : icône dans les deux listes")
		check(host.find_child("LockerCarnetJoueur_0", true, false) == null, "Vide : aucune ligne")
		await debut(host, taille)
		host.model = plein
	host._render(); await settle()
	# Compteurs : 3 tenus (2 rôles + 1 promesse), 4 en cours (3 rôles + 1 promesse), 3 rompus (2 rôles + 1 promesse).
	var lignes := Carnet.engagements(host.model.clubLife.relationships)
	check(lignes.size() == 12, "Engagements : 9 rôles + 3 promesses (%d)" % lignes.size())
	check(Carnet.compte(lignes, "honored") == 3 and Carnet.compte(lignes, "open") == 4 and Carnet.compte(lignes, "broken") == 3, "Compteurs")
	check(texte(host, "LockerCarnetParole").contains("Correcte") or "Correcte" in str(host.canvas.find_children("*", "Label", true, false).map(func(l): return l.text)), "Parole tenue : 3/6 = Correcte")
	# En cours en tête, puis les plus récents ; sept lignes et « +5 » (page suivante).
	check(texte(host, "LockerCarnetEtat_0").contains("EN COURS"), "En cours en tête")
	check(host.find_child("LockerCarnetJoueur_6", true, false) != null and host.find_child("LockerCarnetJoueur_7", true, false) == null, "Sept lignes")
	var plus := host.find_child("LockerCarnetPlus_engagements", true, false) as Button
	check(plus != null and plus.text == "+5", "« +5 » engagements cliquable")
	# Promesse de temps de jeu lue en minutes (options du moteur), jamais l'identifiant.
	var promesses: Array = []
	for i in 7: promesses.append(texte(host, "LockerCarnetPromesse_%d" % i))
	check("200 MIN · 3 MATCHS" in promesses, "Promesse en cours lue en minutes : %s" % [promesses])
	# Les promesses passées sont datées (semaine du moteur), jamais en numéro de journée « J5 ».
	var dates: Array = lignes.filter(func(l): return l.sorte == "temps").map(func(l): return str(l.le) + " " + str(l.echeance))
	check(not dates.is_empty() and dates.all(func(t): return not (str(t).begins_with("J") or " J" in str(t))), "Promesses de temps de jeu sans « J » : %s" % [dates])
	# Tri par état (clic sur l'en-tête), puis retour à l'ordre par défaut.
	var tri := host.find_child("LockerCarnetTri_etat", true, false) as Button
	check(tri != null, "En-tête État triable")
	tri.pressed.emit(); await settle()
	check(host.management_ui.get(Carnet.TRI) == "etat" and texte(host, "LockerCarnetEtat_6").contains("TENU"), "Tri par état")
	(host.find_child("LockerCarnetPlus_engagements", true, false) as Button).pressed.emit(); await settle()
	check(texte(host, "LockerCarnetEtat_0").contains("ROMPU") and (host.find_child("LockerCarnetPlus_engagements", true, false) as Button).text == "‹", "Page 2 des engagements")
	(host.find_child("LockerCarnetPlus_engagements", true, false) as Button).pressed.emit(); await settle()
	check(texte(host, "LockerCarnetEtat_0").contains("EN COURS"), "Retour à la première page")
	(host.find_child("LockerCarnetTri_etat", true, false) as Button).pressed.emit(); await settle()
	check(host.management_ui.get(Carnet.TRI) == "", "Second clic : ordre par défaut")
	# Journal : suite en ▲ / ▼ (sans chiffre), joueur lié à sa fiche.
	check(texte(host, "LockerCarnetSuite_1").contains("▼ satisf.") and texte(host, "LockerCarnetSuite_1").contains("▲ conf."), "Suite de « Rappeler les exigences »")
	for i in 6: check(not effet_chiffre(texte(host, "LockerCarnetSuite_%d" % i)), "Journal sans chiffre d'effet")
	var lien := host.find_child("LockerCarnetJournalJoueur_0", true, false) as Button
	check(lien != null and lien.get_meta("entity_id", "") == "p0", "Journal → fiche du joueur")
	var nom := host.find_child("LockerCarnetJournalNom_0", true, false) as Label
	check(nom != null and nom.text.length() > 2 and nom.is_visible_in_tree(), "Nom du joueur dans le journal : %s" % (nom.text if nom != null else "—"))
	# Journal : « +N » (page suivante) puis retour.
	var plus_journal := host.find_child("LockerCarnetPlus_journal", true, false) as Button
	check(plus_journal != null and plus_journal.text.begins_with("+"), "« +N » du journal")
	if plus_journal != null:
		plus_journal.pressed.emit(); await settle()
		lien = host.find_child("LockerCarnetJournalJoueur_0", true, false) as Button
		check(lien != null and lien.get_meta("entity_id", "") != "p0", "Journal page 2")
	var engage := host.find_child("LockerCarnetJoueur_0", true, false) as Button
	check(engage != null and str(engage.get_meta("entity_id", "")) != "", "Engagement → fiche du joueur")
	print("VESTIAIRE_CARNET checks=%d failures=%d" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
