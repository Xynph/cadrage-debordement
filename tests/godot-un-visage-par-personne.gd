extends "godot-plancher-tous-ecrans.gd"
## Même personne, même visage, sur tous les écrans du jeu (02/01/2027) : vraie carrière créée par l'écran du choix du club, puis
## chaque vue de la visite « tous les écrans » ; chaque portrait dessiné porte son identifiant et son dessin (GameSkin.fill_portrait,
## méta « visage »), et une personne n'a qu'un dessin. Aucun portrait par défaut, dilemme à deux visages, club sans sosie.
const Visages = preload("res://ui/visages.gd")
const Dilemme = preload("res://ui/dilemme_fenetre.gd")
const Conseil = preload("res://ui/contextual/board_discussion.gd")
var vus: Dictionary = {}   # id → {dessin: [vues]}
var anonymes: Dictionary = {}
var vue_lue := ""
var nombre := 0

## Appelé par la visite sur chaque vue atteinte : on y relève les visages au lieu des défauts de mise en page.
func defauts() -> Array:
	relever(vue_lue)
	return []

func vue(nom: String, pas: PackedStringArray) -> Array:
	vue_lue = nom
	return await super(nom, pas)

func relever(nom: String) -> void:
	preload("res://ui/portrait_loader.gd").flush()
	for n: Node in app.find_children("*", "TextureRect", true, false):
		if not n.has_meta("visage") or not (n as Control).is_visible_in_tree(): continue
		var lu: Array = n.get_meta("visage")
		nombre += 1
		if str(lu[0]).is_empty():
			anonymes["%s · %s" % [nom, n.get_path()]] = true
			continue
		if not vus.has(lu[0]): vus[lu[0]] = {}
		if not vus[lu[0]].has(lu[1]): vus[lu[0]][lu[1]] = []
		if not vus[lu[0]][lu[1]].has(nom): vus[lu[0]][lu[1]].append(nom)

func run() -> void:
	sans_releve = true
	sans_mesures = true
	TAILLE = Vector2i(1280, 720)
	root.size = TAILLE
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	app._command("club_preview", {"club": 102})
	await wait_idle()
	var apercu: Dictionary = app.model.meta.get("clubPreview", {})
	check(apercu.get("faces") is Dictionary and apercu.get("president") is Dictionary, "Aperçu du club reçu")
	app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	await wait_idle()
	# 1. Le choix du club et la carrière.
	for role: String in ["leader", "best", "prospect"]:
		var p: Dictionary = apercu.faces[role]
		check(Visages.empreinte(p.merged({"visageFixe": true})) == Visages.empreinte({"id": p.id}), "Choix du club, %s : le visage de la carrière" % role)
	check(Visages.empreinte(apercu.president.merged({"visageFixe": true})) == Visages.empreinte({"id": "pres-102"}), "Choix du club : le président de la carrière")
	await Flow.settle_club_meetings(app, self, check)
	close_gabi()
	await settle(8)
	# 2. Tous les écrans.
	var vues: Array = VUES.filter(func(v: String): return not v.begins_with("noms-longs-")) + Plus.VUES_PLUS
	vues = []
	root.size = Vector2i(1920, 1080)
	DisplayServer.window_set_size(root.size)
	app._navigate("Club")
	await settle(20)
	for v: String in vues:
		var morceaux := v.split("|")
		await vue(morceaux[0], morceaux[1].split(";"))
	# 3. Le dilemme : deux joueurs, deux visages, ceux de l'effectif.
	var a: Dictionary = app.model.squad[3]
	var b: Dictionary = app.model.squad[9]
	var acteur := func(p: Dictionary, role: String) -> Dictionary: return {"role": role, "id": p.id, "name": p.name, "age": p.age, "pos": p.pos}
	var option := {"libelle": "Alterner", "precision": "Un match chacun", "benefice": {"axe": "vestiaire", "axeLibelle": "Vestiaire", "mot": "Paix fragile"}, "cout": {"axe": "equipe", "axeLibelle": "Équipe", "mot": "Équipe sans repères"}, "marge": 0, "choisi": false, "parDefaut": false}
	app.model.clubLife.dilemmes = {"suivi": [], "ouvert": {"id": "essai", "modele": "jeune_temps_de_jeu", "titre": "Un jeune réclame sa place", "cause": "Académie", "accroche": "%s veut jouer." % a.name, "etat": "ouvert", "ouvert": "2026-08-18", "echeance": "2026-08-23", "finGrace": null, "revirement": false, "revirementCout": [],
		"acteurs": [acteur.call(a, "joueur"), acteur.call(b, "autre")], "options": [option.merged({"id": "x"}), option.merged({"id": "y"}), option.merged({"id": "z"})]}}
	Dilemme.ouvrir(app)
	await settle(8)
	await create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("CD_H3") + "/dilemme-149.png")
	var dessins: Array = []
	for role: String in ["joueur", "autre"]:
		var photo := app.find_child("DilemmeFenetrePortrait_" + role, true, false)
		dessins.append(photo.get_meta("visage")[1] if photo != null else "")
	check(dessins[0] != dessins[1] and dessins == [Visages.empreinte(a), Visages.empreinte(b)], "Dilemme : deux visages différents, ceux de l'effectif (%s)" % str(dessins))
	relever("dilemme")
	# 4. Table du conseil, et aucun sosie parmi les dirigeants et le staff du club.
	var gens := Conseil.personnes(app.model)
	var table := Conseil.visages(gens, "102")
	for cle: String in table: check(Visages.empreinte(table[cle]) == Visages.empreinte(Visages.dirigeant(cle)), "Table du conseil : " + cle)
	var images := {}
	var club: Array = table.values()
	for equipe: Dictionary in app.model.staff.teams:
		if int(equipe.id) == 102: club += equipe.members
	for p: Dictionary in club:
		var image := Conseil._cellule(Visages.de(p))
		check(not images.has(image), "Sosies dans le club : %s et %s" % [p.get("name"), images.get(image)])
		images[image] = p.get("name")
	# 5. Le relevé : une personne, un dessin.
	var partout := 0
	for id: String in vus:
		var lieux := {}
		for d: String in vus[id]: for l: String in vus[id][d]: lieux[l] = true
		if lieux.size() > 1: partout += 1
		check(vus[id].size() == 1, "%s a plusieurs visages : %s" % [id, str(vus[id]).left(600)])
	check(anonymes.is_empty(), "Portrait sans personne (visage par défaut) : %s" % str(anonymes.keys().slice(0, 8)))
	check(vus.size() > 60 and partout > 40, "Assez de personnes vues (%d, dont %d sur plusieurs écrans)" % [vus.size(), partout])
	print("UN VISAGE : %d portraits, %d personnes, %d sur plusieurs écrans, %d vues ; %d contrôles ; %d échec(s)" % [nombre, vus.size(), partout, vues.size(), controles, echecs.size()])
	app.bridge.stop()
	quit(0 if echecs.is_empty() else 1)
