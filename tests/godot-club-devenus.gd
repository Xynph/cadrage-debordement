extends SceneTree
## Club › Histoire › Anciens et recrues (maquette C, 07/12/2026) : Godot réel + worker réel, carrière Monde.
## 1. Partie préparée par tests/godot-club-devenus.cjs (club 29, deux saisons) : saisons, arrivés, partis, Niveau en lettre,
##    clic vers la fiche, filtre de saison.  2. Carrière neuve : rien encore, page propre.  3. Page chargée (modèle posé par
##    le test, noms inventés) : tous les cas.  4. Sans donnée du moteur : pas de sous-onglet.
## À 1280×720, 1920×1080 et 2560×1440 : tout tient, aucun texte coupé, seule la liste défile.
## CD_DEVENUS_CAPTURES=<dossier> (hors --headless) : captures du vrai jeu.
const Flow = preload("helpers/contextual_flow.gd")
const Club = preload("res://ui/immersive08/club_canvas.gd")
const Records = preload("res://ui/immersive08/histoire_records.gd")
const Devenus = preload("res://ui/immersive08/histoire_devenus.gd")
const EntityLink = preload("res://ui/entity_link.gd")
const Dossier = preload("res://ui/dossier_adverse.gd")
const Notation = preload("res://ui/notation_staff.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]
var app: Control
var checks := 0
var failures: Array[String] = []
var captures: Array[String] = []
var sortie := OS.get_environment("CD_DEVENUS_CAPTURES")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)
func settle(n: int = 10) -> void:
	for frame in n: await process_frame
func attendre() -> void:
	var until := Time.get_ticks_msec() + 60000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
func command(id: String, payload: Dictionary = {}) -> bool:
	var accepted: bool = app._command(id, payload)
	await attendre()
	var ok: bool = accepted and not app.waiting and app.bridge.last_response_ok
	check(ok, "Préparation · " + id + " · " + str(app.last_error))
	return ok
func found(id: String) -> Control: return app.root_content.find_child(id, true, false) as Control
func taille(t: Vector2i) -> void:
	root.size = t
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(t)
	await settle(6)
func page() -> void:
	app.management_ui.erase("competition_page")
	app.management_ui[Club.KEY] = "history"
	app.management_ui[Records.KEY] = "devenus"
	app._navigate("Club"); await settle()
func capture(nom: String) -> void:
	if sortie.is_empty() or DisplayServer.get_name() == "headless": return
	await settle(40)
	if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
	var guidage: Node = app.get_node_or_null("GabiGuidage")
	if guidage != null: guidage.free()
	await settle(12)
	await RenderingServer.frame_post_draw
	var fichier := sortie.path_join(nom + ".png")
	check(root.get_texture().get_image().save_png(fichier) == OK, "Capture " + nom)
	captures.append(fichier)

func encre(l: Label) -> Rect2:
	var w := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
	var zone := l.get_global_rect()
	if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER: zone.position.x += (zone.size.x - w) / 2.0
	elif l.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT: zone.position.x += zone.size.x - w
	zone.size.x = w
	return zone

func dans_liste(n: Node, racine: Node) -> bool:
	var p := n.get_parent()
	while p != null and p != racine:
		if p is ScrollContainer: return true
		p = p.get_parent()
	return false

func dans_menu(n: Node) -> bool:
	var p := n.get_parent()
	while p != null:
		if p is Window and p != root: return true
		p = p.get_parent()
	return false

func tient(cle: String) -> void:
	var racine := found("ClubFormer")
	var fenetre := Rect2(Vector2.ZERO, Vector2(root.size)).grow(1)
	check(racine != null and racine.is_visible_in_tree(), cle + " : affiché")
	if racine == null: return
	check(fenetre.encloses(racine.get_global_rect()), "%s : tout dans la fenêtre (%s pour %s)" % [cle, racine.get_global_rect(), root.size])
	for s: Node in racine.find_children("*", "ScrollContainer", true, false):
		# La liste du filtre (PopupMenu) a son propre défilement, hors de la page.
		if not dans_menu(s): check(str(s.name) == "ClubFormerList", cle + " : seule la liste défile (%s)" % s.name)
	var coupes: Array[String] = []
	var dehors: Array[String] = []
	for n: Node in racine.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text.strip_edges().is_empty(): continue
		var zone := encre(l)
		if zone.size.x > l.size.x + 1.0: coupes.append("%s « %s » %d/%d" % [l.name, l.text, zone.size.x, l.size.x])
		if not dans_liste(l, racine) and not fenetre.encloses(zone): dehors.append(l.text)
		elif zone.position.x < -1 or zone.end.x > root.size.x + 1: dehors.append(l.text)
	check(coupes.is_empty(), "%s : %d texte(s) coupé(s) %s" % [cle, coupes.size(), ", ".join(coupes.slice(0, 8))])
	check(dehors.is_empty(), "%s : %d texte(s) hors fenêtre %s" % [cle, dehors.size(), ", ".join(dehors.slice(0, 8))])
	# Textes d'une tuile : dedans, et jamais sur la pastille de Niveau.
	for t: Node in racine.find_children("ClubFormer*", "Panel", true, false):
		if not t.has_meta("joueur"): continue
		var cadre := (t as Control).get_global_rect().grow(2)
		var note := t.find_child("ClubFormerLevel", true, false) as Control
		for nom: String in ["ClubFormerName", "ClubFormerPlayed", "ClubFormerCost", "ClubFormerWhere"]:
			var l := t.find_child(nom, true, false) as Label
			if l == null: continue
			var zone := encre(l)
			check(zone.position.x >= cadre.position.x and zone.end.x <= cadre.end.x, "%s : %s « %s » dans sa tuile" % [cle, nom, l.text])
			if note != null: check(zone.end.x <= note.get_global_rect().position.x + 1, "%s : « %s » ne touche pas le Niveau" % [cle, l.text])
	# En-tête : titres, légende et filtre ne se chevauchent pas.
	var table := found("ClubFormerTable")
	var tetes: Array = []
	for n: Node in table.get_children():
		if n is ScrollContainer: continue
		var c := n as Control
		if c is Label: tetes.append([encre(c), (c as Label).text])
		elif str(c.name).begins_with("ClubFormerLegend_") or str(c.name) == "ClubFormerFilter": tetes.append([c.get_global_rect(), str(c.name)])
	if found("ClubFormerEmpty") == null:
		for i in tetes.size():
			for j in range(i + 1, tetes.size()):
				check(not (tetes[i][0] as Rect2).grow(-1).intersects((tetes[j][0] as Rect2).grow(-1)), "%s : en-tête « %s » et « %s » séparés" % [cle, tetes[i][1], tetes[j][1]])

## Page conforme au modèle.
func contenu(cle: String, filtre: String = "") -> void:
	var data: Dictionary = app.model.get("devenusClub", {})
	var saisons: Array = data.get("saisons", []).filter(func(s: Dictionary) -> bool: return filtre.is_empty() or str(s.saison) == filtre)
	check(app.root_content.find_children("ClubFormerSeason_*", "Panel", true, false).size() == saisons.size(), "%s : %d saison(s)" % [cle, saisons.size()])
	check((found("ClubFormerFilter") != null) == (data.get("saisons", []).size() > 1), cle + " : filtre seulement à partir de deux saisons")
	for i in saisons.size():
		var s: Dictionary = saisons[i]
		var rangee := found("ClubFormerSeason_%d" % i)
		if rangee == null: continue
		check(str(rangee.get_meta("saison")) == str(s.saison), "%s : saison %s à sa place" % [cle, s.saison])
		var solde := rangee.find_child("ClubFormerBalance", true, false) as Label
		check(solde != null and (solde.text == "–") == (s.get("solde") == null), "%s : solde de %s" % [cle, s.saison])
		for cote: Array in [["In", s.arrives], ["Out", s.partis]]:
			var joueurs: Array = cote[1]
			check((rangee.find_child("ClubFormerNone" + cote[0], true, false) != null) == joueurs.is_empty(), "%s : %s %s « – » si personne" % [cle, s.saison, cote[0]])
			for j in joueurs.size():
				var l: Dictionary = joueurs[j]
				var id := "ClubFormer%s_%d_%d" % [cote[0], i, j]
				var tuile := found(id)
				check(tuile != null and str(tuile.get_meta("joueur")) == str(l.id), "%s : %s" % [cle, id])
				if tuile == null: continue
				check(str(tuile.get_meta("verdict")) == (str(l.verdict) if l.get("verdict") != null else ""), "%s : verdict %s" % [cle, id])
				var retraite: bool = cote[0] == "Out" and bool(l.ou.retraite)
				var note := tuile.find_child("ClubFormerLevel", true, false)
				if retraite: check(note == null and (tuile.find_child("ClubFormerWhere", true, false) as Label).text == "Retraite", "%s : retraité sans Niveau (%s)" % [cle, id])
				elif note != null: check(str(note.get_meta("lettre")) in Notation.LETTRES, "%s : Niveau en lettre (%s)" % [cle, id])
				else: check(tuile.find_child("ClubFormerNoLevel", true, false) != null, "%s : Niveau inconnu = « – » (%s)" % [cle, id])
				for n: Node in tuile.find_children("*", "Label", true, false):
					check(not (n as Label).text.is_valid_int(), "%s : aucun Niveau chiffré (%s)" % [cle, id])
				var existe: bool = EntityLink.available(app, "player", l.id) or (not retraite and Dossier.disponible(app, str(l.id)))
				check((tuile.find_child(id + "_lien", true, false) != null) == existe, "%s : cliquable ssi le joueur existe (%s)" % [cle, id])

func ecran(nom: String) -> void:
	for t: Vector2i in TAILLES:
		await taille(t)
		var cle := "%s %dx%d" % [nom, t.x, t.y]
		await page()
		check(found("ClubHistorySub_devenus") != null and found("ClubHistoryVisual") == null and found("ClubRecords") == null and found("ClubLegends") == null, cle + " : sous-onglet seul affiché")
		var rail := found("ClubHistorySubTabs")
		var dernier := found("ClubTab_history")
		check(rail != null and dernier != null and dernier.get_global_rect().end.x < rail.get_global_rect().position.x, cle + " : sous-onglets sans chevauchement")
		tient(cle)
		contenu(cle)
		if t != Vector2i(2560, 1440): await capture("%s-%d" % [nom, t.x])

func presser(b: BaseButton, label: String) -> bool:
	check(b != null and b.is_visible_in_tree() and not b.disabled, "Cliquable · " + label)
	if b == null: return false
	b.pressed.emit(); await settle()
	return true

## Page chargée, noms inventés : longs noms, huit saisons, saisons à sept arrivées, tous les cas de départ.
func charge() -> Dictionary:
	var noms := ["Maximilien-Alexandre VANDERSCHELDEN", "Callum HARDWICKE", "Teun OBRECHTSEN", "Niko SARVILAHTI", "Dario KELMINSKI", "Bram HOLLANDERSEN", "Arno BELTZ", "Jonas WEIR"]
	var verdicts := ["bonnePioche", "correct", "rate", null]
	var squad: Array = app.model.get("squad", [])
	var autres: Array = app.model.get("market", [])
	var saisons: Array = []
	for s in 8:
		var arrives: Array = []
		for j in [1, 7, 2, 0, 3, 2, 1, 4][s]:
			var ici: bool = j % 2 == 0 and j < squad.size()
			arrives.append({"id": str(squad[j].id) if ici else "parti:%d:%d" % [s, j], "nom": noms[(s + j) % noms.size()], "poste": "Troisième ligne aile", "age": 24,
				"semaine": j + 1, "montant": [220000, 0, 0, null, 1250000][j % 5], "origine": ["transfert", "libre", "formation", null, "transfert"][j % 5],
				"niveauArrivee": 66, "niveau": 70 if j != 3 else null, "auClub": ici, "tempsJeu": 100 - j * 13 if j != 3 else null, "verdict": verdicts[j % 4]})
		var partis: Array = []
		for j in [0, 2, 5, 1, 0, 3, 1, 2][s]:
			var cas: int = (s + int(j)) % 5
			var autre: Dictionary = autres[j] if j < autres.size() else {}
			partis.append({"id": str(autre.get("id", "x")) if cas == 0 else "x:%d:%d" % [s, j], "nom": noms[(s + j + 3) % noms.size()], "poste": "Demi d’ouverture", "age": 30,
				"semaine": j + 1, "montant": 90000 if cas == 0 else null, "motif": ["vente", "finContrat", "retraite", "depart", "vente"][cas], "niveauDepart": 68, "destinationDepart": 5,
				"ou": {"club": {"id": 5, "nom": "Kestrel Bay Rugby Football Club"} if cas == 0 else null, "libre": cas == 1, "retraite": cas == 2, "revenu": cas == 4},
				"niveauActuel": {"valeur": 71, "estime": true} if cas in [0, 1] else null,
				"verdict": ["regrette", "correct", null, "rate", "bonnePioche"][cas]})
		saisons.append({"saison": "%d-%02d" % [2033 - s, 34 - s], "enCours": s == 0, "solde": [-180000, 70000, 0, null, -1420000, 265000, null, 12000000][s], "arrives": arrives, "partis": partis})
	return {"club": int(app.model.club.id), "saison": "2033-34", "debut": "2026-27", "compteurs": {}, "saisons": saisons}

func lien_de(racine: Control) -> Button:
	if racine == null: return null
	for n: Node in racine.find_children("*_lien", "Button", true, false): return n as Button
	return null

func run() -> void:
	if not sortie.is_empty(): DirAccess.make_dir_recursive_absolute(sortie)
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate(); root.add_child(app)
	app.coach.speech.set_muted(true)
	await attendre()
	# 1. Partie préparée : deux saisons d'arrivées et de départs.
	var data: Variant = app.model.get("devenusClub")
	check(data is Dictionary and data.get("saisons", []).size() >= 2, "Partie préparée : saisons fournies par le moteur")
	if not data is Dictionary: finish(); return
	if not await Flow.settle_club_meetings(app, self, check): finish(); return
	app.coach.close()
	await ecran("remplie")
	await taille(Vector2i(1920, 1080))
	app.management_ui[Records.KEY] = "saisons"
	app._navigate("Club"); await settle()
	await presser(found("ClubHistorySub_devenus") as BaseButton, "Sous-onglet Anciens et recrues")
	check(app.route == "Club" and found("ClubFormer") != null, "Sous-onglet ouvert au clic")
	# Filtre : une saison seule, puis toutes.
	var vieille := str(app.model.devenusClub.saisons[1].saison)
	var menu := app.root_content.find_child("ClubFormerSeasons", true, false) as PopupMenu
	check(menu != null and menu.item_count == app.model.devenusClub.saisons.size() + 1, "Filtre : toutes les saisons proposées")
	await presser(found("ClubFormerFilter") as BaseButton, "Filtre de saison")
	if menu != null:
		check(menu.visible, "La liste des saisons s’ouvre")
		menu.hide()
		menu.id_pressed.emit(2); await settle()
		contenu("filtre", vieille)
		tient("filtre")
		menu = app.root_content.find_child("ClubFormerSeasons", true, false) as PopupMenu
		menu.id_pressed.emit(0); await settle()
		contenu("toutes")
	# Parti jouant ailleurs : cliquable, son dossier s'ouvre.
	var ailleurs := ""
	var tuiles: Array = app.root_content.find_children("ClubFormerOut_*", "Panel", true, false)
	for t: Node in tuiles:
		var pid := str(t.get_meta("joueur"))
		if not EntityLink.available(app, "player", pid) and Dossier.disponible(app, pid): ailleurs = str(t.name); break
	check(not ailleurs.is_empty(), "Au moins un parti jouant dans un autre club")
	if not ailleurs.is_empty():
		await capture("partis-cliquables")
		await presser(found(ailleurs + "_lien") as BaseButton, "Tuile d’un parti")
		await attendre()
		check(app.route == "Recrutement", "Le parti ouvre son dossier (route %s)" % app.route)
		await capture("dossier-parti")
		await page()
	var lien := lien_de(found("ClubFormer"))
	check(lien != null, "Au moins un joueur cliquable")
	if lien != null:
		await presser(lien, "Tuile d’un joueur")
		check(app.route != "Club", "La tuile ouvre la fiche (route %s)" % app.route)
	# 2. Carrière neuve : rien encore.
	if not await command("new_career", {"mode": "world-champ", "club": 29}): finish(); return
	if not await Flow.settle_club_meetings(app, self, check): finish(); return
	app.coach.close()
	app.management_ui.erase(Devenus.FILTRE)
	var neuf: Dictionary = app.model.get("devenusClub", {})
	check(neuf.get("saisons", []).size() == 1 and neuf.saisons[0].arrives.is_empty() and neuf.saisons[0].partis.is_empty(), "Carrière neuve : rien d’inventé")
	await ecran("neuve")
	# 3. Page chargée.
	app.model["devenusClub"] = charge()
	await ecran("charge")
	await taille(Vector2i(1280, 720))
	await page()
	var liste := found("ClubFormerList") as ScrollContainer
	if liste != null:
		liste.scroll_vertical = 100000
		await capture("charge-bas-1280")
	# Aucune saison enregistrée : « – » seul.
	app.model["devenusClub"] = {"club": int(app.model.club.id), "saison": "2026-27", "debut": null, "compteurs": {}, "saisons": []}
	await page()
	check(found("ClubFormerEmpty") != null, "Rien d’enregistré : « – »")
	tient("vide 1280")
	# 4. Sans donnée du moteur : le sous-onglet n'apparaît pas.
	app.model.erase("devenusClub")
	await page()
	check(found("ClubHistorySub_devenus") == null and found("ClubFormer") == null and found("ClubHistoryVisual") != null, "Sans données : Saisons, sans le sous-onglet")
	finish()

func finish() -> void:
	print("CLUB DEVENUS ", JSON.stringify({"checks": checks, "failures": failures.slice(0, 40), "captures": captures.size()}))
	print("CLUB DEVENUS : %d contrôles, %d échec(s)" % [checks, failures.size()])
	if app != null: app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
