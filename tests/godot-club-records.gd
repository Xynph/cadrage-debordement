extends SceneTree
## Club › Histoire › Records (option C, 07/12/2026) : Godot réel + worker réel, carrière Monde.
## Barre des sous-onglets « Saisons | Records » ; à 1280×720, 1920×1080 et 2560×1440, les deux pages tiennent dans la
## fenêtre sans texte coupé. Club au passé inconnu (29) : « – » à l'arrivée. Club riche (35) : gris avant toi, onze
## lignes, noms cliquables seulement pour un joueur présent dans le jeu ; après un match, rose avec toi et clic sur un nom.
## CD_RECORDS_CAPTURES=<dossier> (hors --headless) : captures du vrai jeu.
const Flow = preload("helpers/contextual_flow.gd")
const Club = preload("res://ui/immersive08/club_canvas.gd")
const Records = preload("res://ui/immersive08/histoire_records.gd")
const EntityLink = preload("res://ui/entity_link.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]
var app: Control
var checks := 0
var failures: Array[String] = []
var captures: Array[String] = []
var sortie := OS.get_environment("CD_RECORDS_CAPTURES")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)
func settle(n: int = 10) -> void:
	for frame in n: await process_frame
func command(id: String, payload: Dictionary = {}) -> bool:
	var accepted: bool = app._command(id, payload)
	var until := Time.get_ticks_msec() + 60000
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	var ok: bool = accepted and not app.waiting and app.bridge.last_response_ok
	check(ok, "Préparation · " + id + " · " + str(app.last_error))
	await settle(); return ok
func found(id: String) -> Control: return app.root_content.find_child(id, true, false) as Control
func taille(t: Vector2i) -> void:
	root.size = t
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(t)
	await settle(4)
func page(sous: String) -> void:
	app.management_ui.erase("competition_page")
	app.management_ui[Club.KEY] = "history"
	app.management_ui[Records.KEY] = sous
	app._navigate("Club"); await settle()
func windows() -> Array:
	return app.find_children("*", "Window", true, false).filter(func(w: Node) -> bool: return (w as Window).visible)
func capture(nom: String) -> void:
	if sortie.is_empty() or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var fichier := sortie.path_join(nom + ".png")
	check(root.get_texture().get_image().save_png(fichier) == OK, "Capture " + nom)
	captures.append(fichier)

## Tout le contenu tient dans la fenêtre, aucun texte coupé, aucun défilement.
func tient(racine: Control, cle: String) -> void:
	var fenetre := Rect2(Vector2.ZERO, Vector2(root.size)).grow(1)
	check(racine != null and racine.is_visible_in_tree(), cle + " : page affichée")
	if racine == null: return
	check(fenetre.encloses(racine.get_global_rect()), "%s : page entière dans la fenêtre (%s pour %s)" % [cle, racine.get_global_rect(), root.size])
	check(racine.find_children("*", "ScrollContainer", true, false).is_empty(), cle + " : aucun défilement")
	var coupes: Array[String] = []
	var dehors: Array[String] = []
	for n: Node in racine.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text.strip_edges().is_empty(): continue
		var police := l.get_theme_font("font")
		var w := police.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
		if w > l.size.x + 1.0: coupes.append("%s « %s » %d/%d" % [l.name, l.text, w, l.size.x])
		var zone := l.get_global_rect()
		zone.size.x = minf(zone.size.x, w)
		if not fenetre.encloses(zone): dehors.append(l.text)
	check(coupes.is_empty(), "%s : %d texte(s) coupé(s) %s" % [cle, coupes.size(), ", ".join(coupes.slice(0, 8))])
	check(dehors.is_empty(), "%s : %d texte(s) hors fenêtre %s" % [cle, dehors.size(), ", ".join(dehors.slice(0, 8))])

func barre(cle: String) -> void:
	var rail := app.root_content.find_child("ClubHistorySubTabs", true, false) as Control
	var dernier := app.root_content.find_child("ClubTab_history", true, false) as Control
	check(rail != null and found("ClubHistorySub_saisons") != null and found("ClubHistorySub_records") != null, cle + " : sous-onglets Saisons et Records")
	if rail != null and dernier != null:
		check(dernier.get_global_rect().end.x < rail.get_global_rect().position.x, cle + " : sous-onglets à droite des onglets du club, sans chevauchement")
		check(Rect2(Vector2.ZERO, Vector2(root.size)).grow(1).encloses(rail.get_global_rect()), cle + " : sous-onglets dans la fenêtre")

func ecran(nom: String) -> void:
	for t: Vector2i in TAILLES:
		await taille(t)
		var cle := "%s %dx%d" % [nom, t.x, t.y]
		await page("saisons")
		barre(cle + " Saisons")
		check(found("ClubRecords") == null, cle + " : Saisons sans la page Records")
		tient(found("ClubHistoryVisual"), cle + " Saisons")
		await capture("%s-saisons-%dx%d" % [nom, t.x, t.y])
		await page("records")
		barre(cle + " Records")
		check(found("ClubHistoryVisual") == null, cle + " : Records sans la frise")
		tient(found("ClubRecords"), cle + " Records")
		lignes(cle)
		await capture("%s-records-%dx%d" % [nom, t.x, t.y])
	await taille(Vector2i(1920, 1080))

## Onze lignes conformes au modèle : inconnu = « – », couleur selon l'état, nom cliquable ssi le joueur existe.
func lignes(cle: String) -> void:
	var data: Dictionary = app.model.get("recordsClub", {}) if app.model.get("recordsClub") is Dictionary else {}
	var records: Array = data.get("records", [])
	check(records.size() == 11, cle + " : onze records dans le modèle (%d)" % records.size())
	for r: Dictionary in records:
		var id := str(r.id)
		check(found("ClubRecordRow_" + id) != null, cle + " : ligne " + id)
		for colonne: String in ["arrivee", "aujourdhui"]:
			var carte := found("ClubRecord_%s_%s" % [id, colonne])
			var tenant: Variant = r.get(colonne)
			if carte == null: check(false, "%s : carte %s %s" % [cle, id, colonne]); continue
			if not tenant is Dictionary:
				check(carte.find_child("ClubRecordUnknown", true, false) != null, "%s : %s %s inconnu = « – »" % [cle, id, colonne])
				continue
			var attendu := "avecToi" if colonne == "aujourdhui" and str(r.get("etat")) == "avecToi" else "avant"
			check(str(carte.get_meta("etat", "")) == attendu, "%s : %s %s %s" % [cle, id, colonne, attendu])
			if id in ["largeVictoire", "affluence"] and not tenant.get("adversaire") is Dictionary:
				check(bool(carte.get_meta("sans_adversaire", false)) and carte.find_child("ClubRecordName_*", true, false) == null and carte.find_children("*", "TextureRect", true, false).is_empty(), "%s : %s %s sans adversaire = ni nom ni blason" % [cle, id, colonne])
			if str(r.get("groupe")) == "joueurs" and tenant.get("id") != null:
				var lien := carte.find_child("ClubRecordName_%s_%s" % [id, colonne], true, false)
				check((lien is Button) == EntityLink.available(app, "player", tenant.id), "%s : nom %s %s cliquable ssi le joueur existe" % [cle, id, colonne])
		var approche: Variant = r.get("approche")
		check((found("ClubRecordChaser_" + id) != null) == (approche is Dictionary), "%s : qui s'en approche %s" % [cle, id])

func cliquer(nom: String, attendu: Callable, label: String) -> void:
	var b := found(nom) as BaseButton
	check(b != null and b.is_visible_in_tree() and not b.disabled, "Cliquable · " + label)
	if b == null: return
	b.pressed.emit(); await settle()
	var until := Time.get_ticks_msec() + 20000
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	await settle()
	check(bool(attendu.call()), "%s -> destination attendue (route %s)" % [label, app.route])
	check(windows().is_empty(), label + " : aucune fenêtre")

## Très longs noms (inventés) à 1280×720 : prénom abrégé ou deux lignes, jamais de coupure.
func noms_longs() -> void:
	var avant: Dictionary = app.model.recordsClub.duplicate(true)
	var longs := ["Maximilien-Alexandre VANDERSCHRICKEL-MONTAUBRIAC", "Barthélemy DE LA ROCHEFOUCAULDIÈRE", "Christopher VAN DER WESTHUIZENBERG"]
	var i := 0
	for r: Dictionary in app.model.recordsClub.records:
		if r.get("approche") is Dictionary and str(r.groupe) == "joueurs":
			r.approche.nom = longs[i % longs.size()]
			i += 1
	check(i > 0, "Noms longs : au moins un « qui s'en approche »")
	for t: Vector2i in TAILLES:
		await taille(t)
		await page("records")
		tient(found("ClubRecords"), "noms longs %dx%d" % [t.x, t.y])
		await capture("noms-longs-records-%dx%d" % [t.x, t.y])
	app.model.recordsClub = avant
	await taille(Vector2i(1920, 1080))

func carriere(club: int) -> bool:
	if not await command("new_career", {"mode": "world-champ", "club": club}): return false
	# Réunion d'arrivée avec la direction réglée : la page Club redevient visible.
	if not await Flow.settle_club_meetings(app, self, check): return false
	app.coach.close()
	return true

func jouer() -> bool:
	if not await Flow.settle_club_meetings(app, self, check): return false
	if not await Flow.prepare_match_day(app, self, check): return false
	await command("auto_lineup")
	# Rendez-vous tombé pendant la préparation (point médical…) : réglé avant le coup d'envoi.
	if not await Flow.settle_club_meetings(app, self, check): return false
	await command("begin_match")
	await Flow.skip_talk(app, self, "pre", check)
	await command("delegate")
	if app.model.get("clubLife", {}).get("matchTalks", {}).get("scene") is Dictionary:
		await Flow.skip_talk(app, self, "post", check)
	elif app.model.get("live") is Dictionary: await command("finish_round")
	if not await Flow.settle_club_meetings(app, self, check): return false
	return await Flow.finish_match_week(app, self, check, int(app.model.meta.week))

func run() -> void:
	if not sortie.is_empty(): DirAccess.make_dir_recursive_absolute(sortie)
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate(); root.add_child(app)
	app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 30000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	# 1. Club au passé inconnu, carrière neuve : tout « – » à l'arrivée.
	if not await carriere(29): finish(); return
	var inconnu: Array = app.model.get("recordsClub", {}).get("records", [])
	check(not inconnu.is_empty() and inconnu.all(func(r: Dictionary) -> bool: return r.get("arrivee") == null), "Club 29 : aucun record connu avant la carrière")
	await ecran("inconnu")
	# Sous-onglets au clic : Records puis retour aux Saisons, sur la même page Club.
	await page("saisons")
	await cliquer("ClubHistorySub_records", func() -> bool: return app.route == "Club" and found("ClubRecords") != null, "Sous-onglet Records")
	await cliquer("ClubHistorySub_saisons", func() -> bool: return app.route == "Club" and found("ClubHistoryVisual") != null, "Sous-onglet Saisons")
	# 2. Club riche, carrière neuve : records d'avant carrière en gris.
	if not await carriere(35): finish(); return
	var riche: Array = app.model.get("recordsClub", {}).get("records", [])
	check(riche.filter(func(r: Dictionary) -> bool: return r.get("arrivee") is Dictionary).size() >= 5, "Club 35 : records connus avant la carrière")
	await ecran("riche-neuf")
	# 3. Club riche après un match : rose avec toi, clic sur un nom de joueur de l'effectif.
	if not await jouer(): finish(); return
	await ecran("riche-match")
	await noms_longs()
	await page("records")
	var noms: Array = app.root_content.find_children("ClubRecordChaserName_*", "Button", true, false)
	noms.append_array(app.root_content.find_children("ClubRecordName_*", "Button", true, false).filter(func(b: Node) -> bool: return str(b.get_meta("entity_kind", "")) == "player"))
	check(not noms.is_empty(), "Au moins un nom de joueur cliquable")
	if not noms.is_empty():
		var nom := str(noms[0].name)
		await cliquer(nom, func() -> bool: return app.route != "Club", "Nom " + nom)
		await capture("riche-match-fiche-joueur")
	# 4. Vétéran du club 1 : sa marque de matchs reste grise, compteur accordé.
	if not await carriere(1): finish(); return
	if not await jouer(): finish(); return
	await ecran("veteran")
	var releve: Dictionary = app.model.recordsClub
	var matchs: Dictionary = releve.records[0]
	check(matchs.arrivee == null and str(matchs.etat) == "avant", "Club 1 : marque de matchs d'avant la carrière en gris")
	var n := int(releve.compteurs.tombes)
	check(str(releve.libelleTombes) == "%d %s avec toi" % [n, "tombés" if n > 1 else "tombé"], "Compteur accordé : " + str(releve.libelleTombes))
	finish()

func finish() -> void:
	print("CLUB RECORDS ", JSON.stringify({"checks": checks, "failures": failures, "captures": captures.size()}))
	print("CLUB RECORDS : %d contrôles, %d échec(s)" % [checks, failures.size()])
	if app != null: app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
