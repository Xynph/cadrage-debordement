extends SceneTree
## Compétitions › Phases finales : vrai écran sur de vrais modèles du moteur (tests/godot-phases.cjs les prépare).
## CD_PHASES_CAPTURES=<dossier> : captures phases-<état>-<compétition>-<largeur>.png.
const Canvas = preload("res://ui/immersive08/competition_canvas.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]
const FORMATS := {"elite": [2, 2, 1], "accession": [2, 2, 1], "nationale": [2, 2, 1], "champ": [2, 2, 1], "srp": [2, 2, 1],
	"jlo-d1": [2, 2, 1], "jlo-d2": [], "prem": [2, 1], "urc": [4, 2, 1], "champions": [8, 4, 2, 1], "challenge": [8, 4, 2, 1]}
## Compétitions capturées aux trois tailles (6 qualifiés, 4, 8, 16, sans tableau).
const MONTREES := ["champ", "elite", "prem", "urc", "champions", "jlo-d1", "jlo-d2"]
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_PHASES_CAPTURES")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)
func settle(frames := 8) -> void:
	for frame in frames: await process_frame
func found(id: String) -> Control: return app.root_content.find_child(id, true, false) as Control
## Un camp sans club n'a pas de donnée : set_meta(null) ne pose rien.
func club_de(noeud: Node) -> Variant: return noeud.get_meta("club_id") if noeud.has_meta("club_id") else null

func taille(v: Vector2i) -> void:
	root.mode = Window.MODE_WINDOWED
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		root.borderless = true
	root.size = v
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_size(v)
		await create_timer(0.4).timeout
	await settle(6)
	app._render(false)
	await settle(12)

func ouvrir(competition: String) -> void:
	app._clear_dialogs()
	if not app.management_ui.get("competition") is Dictionary: app.management_ui.competition = {}
	app.management_ui.erase("competition_page")
	app.management_ui.competition.tab = "playoffs"
	app.management_ui.competition.club_league = str(app.model.meta.get("leagueId", ""))
	app.table_division = competition
	app.route = "Classements"
	app._render(false)
	await settle(14)

func ligue(id: String) -> Dictionary:
	for division: Dictionary in app.model.leagues:
		if division.id == id: return division
	return {}

func coupes(racine: Node) -> Array:
	var sortie: Array = []
	for n: Node in racine.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text.is_empty() or l.autowrap_mode != TextServer.AUTOWRAP_OFF: continue
		# Les noms longs et les infobulles gardent leurs points de suspension : seuls chiffres et titres comptent.
		if not (str(l.name).begins_with("PlayoffValue") or str(l.name).begins_with("PlayoffStage") or str(l.name).begins_with("PlayoffWait") or str(l.name).begins_with("PlayoffTiebreak") or str(l.name) in ["PlayoffBasis", "CardTitle"]): continue
		if l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x + 2.0: sortie.append(l.text)
	return sortie

func capture(nom: String) -> void:
	if captures.is_empty(): return
	if is_instance_valid(app.coach):
		if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
		app.coach.close()
	await settle(16)
	await create_timer(0.8).timeout
	var image := root.get_texture().get_image()
	if image != null: image.save_png(captures.path_join("phases-%s-%d.png" % [nom, image.get_width()]))

## Ce que le tableau du moteur dit doit se lire à l'écran, camp par camp.
func verifier(etat: String, id: String) -> void:
	var division := ligue(id)
	var tableau: Dictionary = division.bracket
	var contexte := "%s %s" % [etat, id]
	check(found("CompetitionPlayoffsPanel") != null and found("CompetitionPlace") != null and found("CompetitionCalendarPreview") != null, contexte + " : panneau et colonne de droite")
	check(tableau.stages.map(func(t: Dictionary): return t.matches.size()) == FORMATS[id], contexte + " : forme %s" % str(FORMATS[id]))
	var faux: Array = []
	for k in tableau.stages.size():
		for i in tableau.stages[k].matches.size():
			var m: Dictionary = tableau.stages[k].matches[i]
			var carte := found("PlayoffMatch_%d_%d" % [k, i])
			if carte == null or bool(carte.get_meta("projete")) != (m.get("fixtureId") == null): faux.append("carte %d.%d" % [k, i])
			for j in 2:
				var camp: Dictionary = m.sides[j]
				var ligne := found("PlayoffSide_%d_%d_%d" % [k, i, j])
				if ligne == null or club_de(ligne) != camp.get("clubId"): faux.append("camp %d.%d.%d" % [k, i, j])
				elif camp.get("clubId") == null:
					if found("PlayoffWait_%d_%d_%d" % [k, i, j]) == null: faux.append("attente %d.%d.%d" % [k, i, j])
				else:
					if found("PlayoffClubLink_%d_%d_%d" % [k, i, j]) == null: faux.append("lien club %d.%d.%d" % [k, i, j])
					if bool(ligne.get_meta("notre")) != (camp.clubId == app.model.club.id): faux.append("notre %d.%d.%d" % [k, i, j])
				if m.get("played", false):
					var valeur := found("PlayoffValue_%d_%d_%d" % [k, i, j]) as Label
					if valeur == null or valeur.text != str(int(m.score[j])) or (found("PlayoffFixture_%d_%d_%d" % [k, i, j]) != null) != Canvas.target_available(app, "fixture", m.fixtureId): faux.append("score %d.%d.%d" % [k, i, j])
	check(faux.is_empty(), contexte + " : arbre conforme au moteur (%s)" % str(faux.slice(0, 6)))
	for index in tableau.ties.size(): check(found("PlayoffTie_%d" % index) != null, contexte + " : barrage %d" % index)
	if not tableau.stages.is_empty() or tableau.get("champion") != null:
		var champion := found("PlayoffChampion")
		check(champion != null and club_de(champion) == tableau.get("champion"), contexte + " : champion au bout")
		if tableau.get("champion") != null: check(found("PlayoffChampionName") != null and found("PlayoffChampionLink") != null, contexte + " : nom du champion cliquable")
	check(found("PlayoffLadder") != null and found("PlayoffPlace_1") != null, contexte + " : règle des places")
	check(found("StandingsDivisionMenu") != null, contexte + " : choix de la compétition")

## Géométrie aux trois tailles : pas de défilement, affiches séparées, dans le panneau et au-dessus de la règle.
func mesurer(etat: String, id: String) -> void:
	var contexte := "%s %s %d" % [etat, id, root.size.x]
	var barre: VScrollBar = app.body_scroll.get_v_scroll_bar()
	check(not barre.visible, contexte + " : sans défilement (%d > %d)" % [barre.max_value, barre.page])
	var panneau := found("CompetitionPlayoffsPanel").get_global_rect()
	var regle := found("PlayoffLadder").get_global_rect()
	var cartes: Array = app.root_content.find_children("PlayoffMatch_*", "Panel", true, false) + app.root_content.find_children("PlayoffTie_*", "Panel", true, false)
	var champion := found("PlayoffChampion")
	if champion != null: cartes.append(champion)
	var defauts: Array = []
	for a in cartes.size():
		var ra: Rect2 = (cartes[a] as Control).get_global_rect()
		if not panneau.grow(1.0).encloses(ra) or ra.end.y > regle.position.y + 1.0: defauts.append("hors cadre " + str(cartes[a].name))
		for b in range(a + 1, cartes.size()):
			if ra.grow(-1.0).intersects((cartes[b] as Control).get_global_rect()): defauts.append("%s sur %s" % [cartes[a].name, cartes[b].name])
	check(defauts.is_empty(), contexte + " : cartes sans chevauchement (%s)" % str(defauts.slice(0, 5)))
	var places: Array = app.root_content.find_children("PlayoffPlace_*", "Panel", true, false) + app.root_content.find_children("PlayoffMark_*", "Panel", true, false)
	check(places.all(func(n: Node): return (n as Control).get_global_rect().end.x <= panneau.end.x + 1.0), contexte + " : règle dans le panneau")
	check(coupes(found("CompetitionPlayoffsPanel")).is_empty(), contexte + " : aucun texte coupé (%s)" % str(coupes(found("CompetitionPlayoffsPanel")).slice(0, 5)))

## Tableau joué de bout en bout, fabriqué à partir de la forme publiée (quand la saison entière n'est pas jouée).
func jouer(division: Dictionary) -> void:
	var tableau: Dictionary = division.bracket
	var seeds: Array = division.rows.slice(0, int(tableau.count)).map(func(r: Dictionary): return r.id)
	for k in tableau.stages.size():
		for i in tableau.stages[k].matches.size():
			var m: Dictionary = tableau.stages[k].matches[i]
			for camp: Dictionary in m.sides:
				if k == 0 or camp.get("from") == null: camp.clubId = seeds[int(camp.seed) - 1]
				else:
					camp.clubId = tableau.stages[k - 1].matches[int(camp.from)].winner
					camp.seed = float(seeds.find(camp.clubId) + 1)
			m.fixtureId = "essai:%d:%d" % [k, i]
			m.played = true
			m.score = [24.0, 17.0]
			m.winner = m.sides[0].clubId
	tableau.basis = "done"
	tableau.seeds = seeds
	tableau.champion = tableau.stages[-1].matches[0].winner

func etat_de(nom: String, chemin: String) -> void:
	app.model = JSON.parse_string(FileAccess.get_file_as_string(chemin))
	var montrees: Array = MONTREES + [str(app.model.meta.leagueId)] if nom != "ouverture" else ["champ", "champions", str(app.model.meta.leagueId)]
	for id: String in FORMATS:
		await ouvrir(id)
		verifier(nom, id)
	for taille_voulue: Vector2i in TAILLES:
		await taille(taille_voulue)
		for id: String in montrees:
			await ouvrir(id)
			mesurer(nom, id)
			await capture("%s-%s" % [nom, id])

## Renomme un club partout dans le modèle posé (nom long d'un seul mot).
func renommer(valeur: Variant, id: Variant, nom: String) -> void:
	if valeur is Array:
		for v: Variant in valeur: renommer(v, id, nom)
	elif valeur is Dictionary:
		if typeof(valeur.get("id")) == typeof(id) and valeur.get("id") == id and valeur.has("name"):
			valeur.name = nom
			if valeur.get("presentation") is Dictionary: valeur.presentation.name = nom
		for v: Variant in valeur.values(): renommer(v, id, nom)

func entier(label: Label) -> bool:
	return label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x <= label.size.x + 1.0

## Nom long lisible en entier, départage écrit, champion nommé sans tableau.
func defauts_signales(chemin: String) -> void:
	for joue: bool in [false, true]:
		app.model = JSON.parse_string(FileAccess.get_file_as_string(chemin))
		var coupe := ligue("champions")
		jouer(coupe)
		if not joue:
			# Huitièmes projetés : clubs et points du jour, rien de joué.
			coupe.bracket.basis = "projected"
			coupe.bracket.champion = null
			for row: Dictionary in coupe.rows: row.points = 57.0
			for k in coupe.bracket.stages.size():
				for m: Dictionary in coupe.bracket.stages[k].matches:
					m.played = false
					m.fixtureId = null
					m.winner = null
					m.score = null
					if k > 0:
						for camp: Dictionary in m.sides: camp.clubId = null
		var premier: Variant = coupe.bracket.stages[0].matches[0].sides[0].get("clubId")
		check(premier != null, "Nom long : un club à la première affiche")
		renommer(app.model, premier, "Clermont-Ferrand Volcans XV")
		if joue:
			for place: Array in [[0, 0], [1, 1], [3, 0]]: coupe.bracket.stages[place[0]].matches[place[1]].score = [20.0, 20.0]
		for taille_voulue: Vector2i in TAILLES:
			await taille(taille_voulue)
			await ouvrir("champions")
			var contexte := "champions %s %d" % ["joué" if joue else "projeté", root.size.x]
			var vus := 0
			for label: Label in app.root_content.find_children("PlayoffClub_*", "Label", true, false):
				if not label.text.begins_with("Clermont"): continue
				vus += 1
				check(label.text.begins_with("Clermont-Ferrand") and entier(label), contexte + " : nom entier (%s « %s »)" % [label.name, label.text])
			var attendus := 0
			for tour: Dictionary in coupe.bracket.stages:
				for m: Dictionary in tour.matches: attendus += m.sides.filter(func(c: Dictionary): return c.get("clubId") == premier).size()
			# Le jeu a aussi son propre club de ce nom : au moins les affiches du club renommé.
			check(vus >= attendus and attendus >= (4 if joue else 1), contexte + " : nom long à chaque affiche (%d, %d attendus)" % [vus, attendus])
			if joue:
				var champion := found("PlayoffChampionName") as Label
				check(champion.text.begins_with("Clermont-Ferrand") and entier(champion), contexte + " : champion entier")
				var mentions: Array = app.root_content.find_children("PlayoffTiebreak_*", "Label", true, false)
				var noms: Array = mentions.map(func(n: Node): return str(n.name))
				noms.sort()
				check(noms == ["PlayoffTiebreak_0_0", "PlayoffTiebreak_1_1", "PlayoffTiebreak_3_0"], contexte + " : départage sur les seules affiches à égalité (%s)" % str(noms))
				check(mentions.all(func(n: Node): return (n as Label).text == "après départage" and entier(n as Label)), contexte + " : mention « après départage » entière")
				mesurer("départage", "champions")
				await capture("departage-champions")
			else: await capture("nomlong-champions")
	app.model = JSON.parse_string(FileAccess.get_file_as_string(chemin))
	var d2 := ligue("jlo-d2")
	d2.bracket.champion = d2.rows[0].id
	# Barrage à égalité sur l'ensemble des deux manches : le vainqueur est au départage.
	var lien: Dictionary = d2.bracket.ties[0]
	lien.home.clubId = d2.rows[0].id
	lien.away.clubId = d2.rows[1].id
	lien.winner = lien.home.clubId
	lien.legs = [{"fixtureId": "essai:a", "homeId": lien.home.clubId, "date": null, "score": [20.0, 13.0]}, {"fixtureId": "essai:b", "homeId": lien.away.clubId, "date": null, "score": [17.0, 10.0]}]
	d2.bracket.basis = "done"
	for taille_voulue: Vector2i in TAILLES:
		await taille(taille_voulue)
		await ouvrir("jlo-d2")
		var nom := found("PlayoffChampionName") as Label
		check(nom != null and club_de(found("PlayoffChampion")) == d2.rows[0].id and found("PlayoffChampionLink") != null, "jlo-d2 %d : champion nommé" % root.size.x)
		if nom != null: mesurer("champion", "jlo-d2")
		var score := found("PlayoffTieScore_0") as Label
		check(score.text.ends_with("après départage") and entier(score), "jlo-d2 %d : départage écrit sur le barrage (%s)" % [root.size.x, score.text])
		await capture("champion-jlo-d2")

func run() -> void:
	var fichiers: Dictionary = JSON.parse_string(OS.get_environment("CD_PHASES_MODELES"))
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 60000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	if app.coach.profile != null: app.coach.profile.data.enabled = false
	app.coach.close()
	app.model = JSON.parse_string(FileAccess.get_file_as_string(fichiers.projete))
	app.route = "Classements"
	await taille(TAILLES[0])

	await etat_de("ouverture", fichiers.ouverture)
	app.model = JSON.parse_string(FileAccess.get_file_as_string(fichiers.ouverture))
	await ouvrir("champ")
	check((found("PlayoffBasis") as Label).text == "Avant J1" and found("PlayoffMark_0") == null, "Avant la 1re journée : aucun écart annoncé")

	await etat_de("projete", fichiers.projete)
	app.model = JSON.parse_string(FileAccess.get_file_as_string(fichiers.projete))
	var mienne := str(app.model.meta.leagueId)
	await ouvrir(mienne)
	check((found("PlayoffBasis") as Label).text.begins_with("Après J") and found("PlayoffOwnClub") != null and found("PlayoffMark_0") != null, "Tableau projeté : journée, notre club et écarts")
	var places: Array = app.root_content.find_children("PlayoffPlace_*", "Panel", true, false)
	check(places.size() == ligue(mienne).rows.size() and places.filter(func(n: Node): return bool(n.get_meta("notre"))).size() == 1, "Une case par place, la nôtre en avant")
	if fichiers.has("fin"):
		await etat_de("coupes", fichiers.coupes)
		await etat_de("fin", fichiers.fin)
	else:
		for id: String in ["champ", "champions", "urc", "prem"]:
			app.model = JSON.parse_string(FileAccess.get_file_as_string(fichiers.projete))
			jouer(ligue(id))
			for taille_voulue: Vector2i in TAILLES:
				await taille(taille_voulue)
				await ouvrir(id)
				verifier("joué", id)
				mesurer("joué", id)
	await defauts_signales(fichiers.projete)
	# En dernier : la fiche interroge le moteur, qui n'a pas de carrière derrière le modèle posé.
	app.model = JSON.parse_string(FileAccess.get_file_as_string(fichiers.projete))
	await ouvrir(str(app.model.meta.leagueId))
	var lien := app.root_content.find_children("PlayoffClubLink_*", "Button", true, false)[0] as Button
	lien.pressed.emit()
	await settle(16)
	check(found("CompetitionPlayoffsPanel") == null, "Clic sur un club de l'arbre : sa fiche")
	print("PHASES_FINALES %d controles, %d echec(s)" % [checks, failures.size()])
	quit(1 if not failures.is_empty() else 0)
