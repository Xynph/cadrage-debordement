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
		var plein := host.model.duplicate(true)
		host.model.clubLife.relationships = {"players": [], "commitments": [], "history": []}
		host._render(); await settle()
		geometrie(host, taille, "vide")
		check(host.canvas.find_children("LockerCarnetVide", "", true, false).size() == 2, "Vide : icône dans les deux listes")
		check(host.find_child("LockerCarnetJoueur_0", true, false) == null, "Vide : aucune ligne")
		host.model = plein
	host._render(); await settle()
	# Compteurs : 3 tenus (2 rôles + 1 promesse), 4 en cours (3 rôles + 1 promesse), 3 rompus (2 rôles + 1 promesse).
	var lignes := Carnet.engagements(host.model.clubLife.relationships)
	check(lignes.size() == 12, "Engagements : 9 rôles + 3 promesses (%d)" % lignes.size())
	check(Carnet.compte(lignes, "honored") == 3 and Carnet.compte(lignes, "open") == 4 and Carnet.compte(lignes, "broken") == 3, "Compteurs")
	check(texte(host, "LockerCarnetParole").contains("Correcte") or "Correcte" in str(host.canvas.find_children("*", "Label", true, false).map(func(l): return l.text)), "Parole tenue : 3/6 = Correcte")
	# En cours en tête, puis les plus récents ; huit lignes au plus.
	check(texte(host, "LockerCarnetEtat_0").contains("EN COURS"), "En cours en tête")
	check(host.find_child("LockerCarnetJoueur_7", true, false) != null and host.find_child("LockerCarnetJoueur_8", true, false) == null, "Huit lignes")
	# Promesse de temps de jeu lue en minutes (options du moteur), jamais l'identifiant.
	var promesses: Array = []
	for i in 8: promesses.append(texte(host, "LockerCarnetPromesse_%d" % i))
	check("200 MIN · 3 MATCHS" in promesses, "Promesse en cours lue en minutes : %s" % [promesses])
	# Tri par état (clic sur l'en-tête), puis retour à l'ordre par défaut.
	var tri := host.find_child("LockerCarnetTri_etat", true, false) as Button
	check(tri != null, "En-tête État triable")
	tri.pressed.emit(); await settle()
	check(host.management_ui.get(Carnet.TRI) == "etat" and texte(host, "LockerCarnetEtat_5").contains("TENU") and texte(host, "LockerCarnetEtat_7").contains("ROMPU"), "Tri par état")
	(host.find_child("LockerCarnetTri_etat", true, false) as Button).pressed.emit(); await settle()
	check(host.management_ui.get(Carnet.TRI) == "", "Second clic : ordre par défaut")
	# Journal : suite en ▲ / ▼ (sans chiffre), joueur lié à sa fiche.
	check(texte(host, "LockerCarnetSuite_1").contains("▼ satisf.") and texte(host, "LockerCarnetSuite_1").contains("▲ conf."), "Suite de « Rappeler les exigences »")
	for i in 8: check(not effet_chiffre(texte(host, "LockerCarnetSuite_%d" % i)), "Journal sans chiffre d'effet")
	var lien := host.find_child("LockerCarnetJournalJoueur_0", true, false) as Button
	check(lien != null and lien.get_meta("entity_id", "") == "p0", "Journal → fiche du joueur")
	var engage := host.find_child("LockerCarnetJoueur_0", true, false) as Button
	check(engage != null and str(engage.get_meta("entity_id", "")) != "", "Engagement → fiche du joueur")
	print("VESTIAIRE_CARNET checks=%d failures=%d" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
