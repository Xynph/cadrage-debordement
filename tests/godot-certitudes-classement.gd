extends SceneTree
## Certitudes de classement dans le vrai écran Compétitions (competition_classement.gd) : le mot envoyé par le moteur
## (« Qualifié », « Maintenu », « Non qualifié », « Relégué ») s'écrit dans une pastille à droite du nom, avec son liseré ;
## aucune pastille sans certitude ; « Éliminé » et toute phrase explicative absents ; texte ≥ 11 px réels, pastille dans
## la ligne, sans toucher le nom ni la colonne « J », à 1280×720, 1920×1080 et 2560×1440. Classement synthétique.
const C = preload("res://ui/immersive08/components.gd")
const Competition = preload("res://ui/immersive08/competition_canvas.gd")
class ReadingApp extends Control:
	var model: Dictionary = {}
	var accent := Color("cc4d57")
	var management_ui: Dictionary = {}
	var table_division := "accession"
	var catalogue: Array = []
	var route := "Classements"
	func _navigate(destination: String, _remember: bool = true) -> void: route = destination
	func _render(_keep: bool = true) -> void: pass
	func _command(_id: String, _payload: Dictionary = {}) -> void: pass
var failures: Array[String] = []
var checks := 0

func check(value: bool, description: String) -> void:
	checks += 1
	if not value:
		failures.append(description)
		if failures.size() <= 20: printerr("FAIL: ", description)

func _initialize() -> void: call_deferred("run")

func league_fixture(mots: Dictionary) -> Dictionary:
	var rows: Array = []
	var noms := ["Valence Romans Drôme XV", "Colomiers Aussonnelle XV", "Nice Riviera XV", "Aurillac Cantal XV", "Dax Adour XV", "Béziers Orb XV"]
	for i in 16:
		var rank := i + 1
		rows.append({"id": 400 + i, "name": noms[i % noms.size()] + (" " + str(i) if i >= noms.size() else ""), "rank": rank, "standingsOpen": true, "played": 28, "won": 20 - i,
			"drawn": 0, "lost": 8 + i, "pf": 800 - i * 10, "pa": 500 + i * 10, "bonus": 4, "points": 95 - i * 4, "form": ["V", "D", "V"], "zone": null, "certitude": mots.get(rank, null)})
	return {"id": "accession", "name": "Accession", "phase": "league", "rows": rows, "zones": [], "zoneNote": null, "zoneShortNote": null, "zoneScope": "league"}

func run() -> void:
	var mots := {1: "Qualifié", 2: "Qualifié", 7: "Maintenu", 12: "Maintenu", 13: "Non qualifié", 16: "Relégué"}
	var league := league_fixture(mots)
	for taille in [Vector2(1280, 720), Vector2(1920, 1080), Vector2(2560, 1440)]:
		C.configure(taille.y, taille.x)
		await screen(league, mots, taille)
	var sans := league_fixture({})
	C.configure(720.0, 1280.0)
	await screen(sans, {}, Vector2(1280, 720))
	C.configure(1440, 2560)
	print("CERTITUDES CLASSEMENT : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	quit(0 if failures.is_empty() else 1)

func screen(league: Dictionary, mots: Dictionary, taille: Vector2) -> void:
	var app := ReadingApp.new()
	app.model = {"club": league.rows[11].duplicate(), "meta": {"mode": "world", "leagueId": league.id, "season": 1}, "league": league.rows, "leagues": [league]}
	root.add_child(app)
	var canvas := Control.new()
	app.add_child(canvas)
	Competition.build(app, canvas)
	await process_frame
	var where := " (%dx%d)" % [taille.x, taille.y]
	var rows := canvas.find_children("StandingsRow_*", "Button", true, false)
	check(rows.size() == league.rows.size(), "Toutes les lignes présentes" + where)
	var pastilles := 0
	for i in mini(rows.size(), league.rows.size()):
		var row: Button = rows[i]
		var pastille: Control = row.find_child("CertitudePastille", true, false)
		var rank := i + 1
		if mots.has(rank):
			pastilles += 1
			var texte: Label = row.find_child("CertitudeTexte", true, false)
			check(pastille != null and texte != null and texte.text == mots[rank], "Mot « %s » au rang %d%s" % [mots[rank], rank, where])
			if pastille == null or texte == null: continue
			var bande := row.get_global_rect()
			var p := pastille.get_global_rect()
			check(p.position.y >= bande.position.y and p.end.y <= bande.end.y and p.position.x >= bande.position.x, "Pastille dans la ligne au rang %d%s" % [rank, where])
			check(texte.get_theme_font("font").get_string_size(texte.text, HORIZONTAL_ALIGNMENT_LEFT, -1, texte.get_theme_font_size("font_size")).x <= p.size.x, "Mot entier dans la pastille au rang %d%s" % [rank, where])
			check(texte.get_theme_font_size("font_size") >= 11, "Texte de la pastille ≥ 11 px (%d) au rang %d%s" % [texte.get_theme_font_size("font_size"), rank, where])
			var nom: Label = null
			for l: Label in row.find_children("*", "Label", true, false):
				if l.text == str(league.rows[i].name): nom = l
			check(nom != null and nom.get_global_rect().end.x <= p.position.x + 1, "Nom sans toucher la pastille au rang %d%s" % [rank, where])
			var colonne_j: Control = null
			for l: Label in row.find_children("*", "Label", true, false):
				if l.name == "StandingCount_played": colonne_j = l
			check(colonne_j != null and p.end.x <= colonne_j.get_global_rect().position.x + 1, "Pastille avant la colonne J au rang %d%s" % [rank, where])
			check(row.accessibility_name.contains(str(mots[rank])), "Certitude annoncée au rang %d%s" % [rank, where])
			check(row.find_child("StandingsZoneEdge", true, false) != null, "Liseré au rang %d%s" % [rank, where])
		else:
			check(pastille == null, "Aucune pastille au rang %d%s" % [rank, where])
	check(pastilles == mots.size(), "Autant de pastilles que de certitudes" + where)
	for l: Label in canvas.find_children("*", "Label", true, false):
		check(not l.text.to_lower().contains("éliminé") and not l.text.contains("mathématiquement"), "Aucun « Éliminé » ni phrase explicative : " + l.text + where)
	app.queue_free()
	await process_frame
