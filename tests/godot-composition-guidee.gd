extends SceneTree
## La Composition ne perd plus personne (moteur Node réel, trois carrières préparées par godot-composition-guidee.cjs).
const Selection = preload("res://ui/immersive08/tactics_selection.gd")
const Flow = preload("helpers/contextual_flow.gd")
const Rebours = preload("res://ui/rebours_match.gd")
const P = preload("res://ui/immersive08/projection.gd")
const G = preload("res://ui/game_skin.gd")
const C = preload("res://ui/immersive08/components.gd")
const TAILLES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1
	if not value: failures.append(message); printerr("FAIL: ", message)

func wait_model() -> void:
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	check(not app.waiting and not app.model.is_empty(), "Moteur réel disponible")

func settle(n: int = 12) -> void:
	for i in n: await process_frame

func named(nom: String) -> Control:
	return app.root_content.find_child(nom, true, false) as Control

func ecrit(nom: String) -> String:
	var l := named(nom) as Label
	return l.text if l != null else ""

func fermer_bulle() -> void:
	if is_instance_valid(app.coach) and app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()

func appuyer(nom: String) -> void:
	var b := named(nom) as Button
	check(b != null and b.is_visible_in_tree() and not b.disabled, "Bouton présent et actif : " + nom)
	if b != null: b.pressed.emit()
	await settle(4); await wait_model(); await settle()

func ouvrir(nom: String) -> void:
	app._command("import", {"text": FileAccess.get_file_as_string(OS.get_environment("CD_GUIDEE_DOSSIER").path_join(nom + ".json"))}); await wait_model()
	for cle: String in ["composition_page", "tactics_reading", "candidates_reading"]: app.management_ui.erase(cle)
	app.selected_slot = 0
	app._navigate("Composition"); await settle()
	fermer_bulle(); await settle(4)

func tailler(taille: Vector2i) -> void:
	DisplayServer.window_set_size(taille)
	root.size = taille
	await settle(30)

func capture(nom: String) -> void:
	var dossier := OS.get_environment("CD_GUIDEE_CAPTURE")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	for taille: Vector2i in TAILLES:
		await tailler(taille)
		fermer_bulle(); await settle(20)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(dossier.path_join("%s-%d.jpg" % [nom, taille.y]), 0.92)
	await tailler(Vector2i(1920, 1080))

func joueurs() -> int:
	return app.model.selection.slots.filter(func(s: Dictionary): return s.get("playerId") != null).size()

func entier(racine: Control, nom: String) -> void:
	if racine == null: return
	for l: Label in racine.find_children("*", "Label", true, false):
		if not l.is_visible_in_tree(): continue
		var voulu := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
		check(voulu <= l.size.x + 1.0, "%s : texte entier (%s)" % [nom, l.text])

## Le match annoncé est celui de la barre et du Bureau : l'amical, pas la 1re journée.
func bon_match() -> void:
	var rencontre := Rebours.rencontre(app.model)
	check(str(rencontre.get("competitionId", "")) == "amical", "Un amical est le prochain match")
	var officiel := P.next_fixture(app.model)
	check(str(officiel.get("date", "")) != str(rencontre.get("date", "")), "La 1re journée vient après")
	for cote: Array in [["home", "TacticsFixtureHome"], ["away", "TacticsFixtureAway"]]:
		var nom := named(cote[1]).find_child("Nom", true, false) as Label if named(cote[1]) != null else null
		check(nom != null and nom.text == G.club_name(rencontre[cote[0]]).to_upper(), "Bandeau : %s de l'amical" % cote[0])
	check(ecrit("TacticsFixtureCompetitionTexte") == str(rencontre.label), "Bandeau : « %s »" % str(rencontre.label))
	var rapport: Dictionary = load("res://ui/immersive08/tactics_impact.gd").rapport(app)
	var nous: Variant = app.model.club.id
	var eux: Dictionary = rencontre.away if rencontre.home.id == nous else rencontre.home
	check(rapport.is_empty() or int(rapport.opponent.id) == int(eux.id), "Face à… : jamais les duels d'un autre adversaire")

func feuille_vide() -> void:
	await ouvrir("vide")
	await bon_match()
	check(joueurs() == 0 and named("TacticsChoixVide") != null, "Feuille vide : deux choix, rien de rempli")
	check(ecrit("TacticsValidityTexte") == "Feuille vide", "Pastille « Feuille vide » (%s)" % ecrit("TacticsValidityTexte"))
	var gabi := named("TacticsChoixGabi")
	var seul := named("TacticsChoixSeul")
	check(gabi != null and seul != null and gabi.global_position.y < seul.global_position.y, "« Gabi propose » avant « Je compose moi-même »")
	for taille: Vector2i in TAILLES:
		await tailler(taille)
		entier(named("TacticsChoixCarte"), "Choix %d" % taille.y)
		var carte := named("TacticsChoixCarte")
		check(carte != null and named("TacticsPitch").get_global_rect().encloses(carte.get_global_rect()), "%d : la carte tient sur le terrain" % taille.y)
		var echelle := named("TacticsEchelle")
		check(echelle != null, "%d : échelle des lettres présente" % taille.y)
		if echelle != null:
			entier(echelle, "Échelle %d" % taille.y)
			var titre := named("TacticsPitchTitle") as Label
			var fin := titre.global_position.x + titre.get_theme_font("font").get_string_size(titre.text, HORIZONTAL_ALIGNMENT_LEFT, -1, titre.get_theme_font_size("font_size")).x
			check(fin < echelle.global_position.x and echelle.get_global_rect().end.x <= named("TacticsPitch").get_global_rect().end.x + 1, "%d : échelle entre le titre et le bord du terrain" % taille.y)
			check(not ecrit("TacticsEchelleRepere").is_empty(), "%d : ce que vaut un B" % taille.y)
	await tailler(Vector2i(1920, 1080))
	await capture("vide")
	# « Je compose moi-même » : rien n'est rempli, les candidats du n° 1, et le choix ne revient pas pour ce match.
	await appuyer("TacticsChoixSeul")
	check(joueurs() == 0 and str(app.last_command) != "auto_lineup", "Je compose : aucun joueur posé à ma place")
	check(named("TacticsChoixVide") == null and app.selected_slot == 0 and named("TacticsCandidateRows") != null, "Je compose : candidats du n° 1")
	refus()
	await capture("je-compose")
	app._navigate("Effectif"); await settle()
	app._navigate("Composition"); await settle()
	check(named("TacticsChoixVide") == null, "Le choix ne revient pas pour ce match")
	# « Gabi propose, je corrige » : la proposition existante, au clic seulement.
	app.management_ui.erase("tactics_reading")
	app._render(); await settle()
	await appuyer("TacticsChoixGabi")
	check(str(app.last_command) == "auto_lineup" and joueurs() == 23 and named("TacticsChoixVide") == null, "Gabi propose : vingt-trois noms (%d)" % joueurs())
	check(ecrit("TacticsValidityTexte") == "Valide", "La proposition est valide")
	await capture("gabi-propose")

## Aux n° 1, 2, 3, le refus dit le métier ; partout ailleurs, un joueur en état de jouer peut dépanner.
func refus() -> void:
	var vus := 0
	for ligne in named("TacticsCandidateRows").get_children():
		if not ligne is Button or bool(ligne.get_meta("eligible", true)): continue
		var id := str(ligne.get_meta("player_id", ""))
		var person := Selection.player(app.model, id)
		if float(person.get("injury", 0)) > 0: continue
		var statut := (ligne.find_child("TacticsCandidateStatus", true, false) as Label).text
		if not (statut.begins_with("Pas formé") or statut.begins_with("Seulement")): continue
		vus += 1
		check(not Selection.eligible(app, id, 0) and not Selection.forme_premiere_ligne(app.model, person, 1), "Refus vrai pour %s (%s)" % [person.name, statut])
	check(vus > 10, "Refus écrits en mots du club (%d)" % vus)
	entier(named("TacticsCandidatesSeparateur"), "Séparateur")
	check(ecrit("TacticsCandidatesRaison").contains("SEULS LES JOUEURS FORMÉS"), "La raison est dite une fois au-dessus de la liste")
	for index in range(3, 15):
		for person: Dictionary in app.model.squad:
			if float(person.get("injury", 0)) > 0 or float(person.get("suspension", 0) if person.get("suspension") != null else 0) > 0 or Selection.eligible(app, str(person.id), index): continue
			check(load("res://ui/immersive08/tactics_candidats.gd").raison_refus(app, person, index) == "Absent ce jour-là", "n° %d : %s est absent" % [index + 1, person.name])

func manques() -> void:
	await ouvrir("manque")
	check(ecrit("TacticsValidityTexte") == "Il manque un talonneur", "Pastille : « %s »" % ecrit("TacticsValidityTexte"))
	check(named("TacticsChoixVide") == null, "Feuille entamée : pas de choix")
	check(bool(named("LineupSlot02").get_meta("a_revoir", false)) and not bool(named("LineupSlot01").get_meta("a_revoir", false)), "Le n° 2 est signalé sur le terrain, lui seul")
	await capture("manque")
	await appuyer("TacticsCorriger")
	check(app.selected_slot == 1 and named("TacticsCandidateRows") != null, "La pastille mène au n° 2")

	await ouvrir("blesses")
	check(ecrit("TacticsValidityTexte") == "2 blessés à remplacer", "Pastille : « %s »" % ecrit("TacticsValidityTexte"))
	check(ecrit("TacticsCountStartersTexte") == "XV 13/15" and ecrit("TacticsCountFrontRowTexte") == "1re ligne 5/6", "Les blessés ne comptent pas (%s, %s)" % [ecrit("TacticsCountStartersTexte"), ecrit("TacticsCountFrontRowTexte")])
	for slot in 15:
		check((named("TacticsRemplacer%02d" % (slot + 1)) != null) == (slot in [2, 9]), "n° %d : marque « À remplacer » juste" % (slot + 1))
	for taille: Vector2i in TAILLES:
		await tailler(taille)
		for n in ["03", "10"]:
			entier(named("TacticsRemplacer" + n), "À remplacer")
			var mot := named("TacticsRemplacer" + n)
			check(mot != null and named("LineupSlot" + n).get_global_rect().encloses(mot.get_global_rect()), "%d : « À remplacer » dans la carte %s" % [taille.y, n])
		var pastille := named("TacticsValidity")
		check(pastille != null and named("TacticsCountFrontRow").get_global_rect().end.x <= named("LineupAutomatic").global_position.x, "%d : la ligne des pastilles tient" % taille.y)
	await tailler(Vector2i(1920, 1080))
	await capture("blesses")
	await appuyer("TacticsCorriger")
	check(app.selected_slot == 2 and named("TacticsCandidateRows") != null, "La pastille mène au n° 3")
	await capture("blesses-candidats")
	await appuyer("LineupSlot10")
	check(app.selected_slot == 9 and named("TacticsCandidateRows") != null, "Un clic sur le blessé du terrain ouvre ses candidats")
	var lignes := named("TacticsCandidateRows")
	if lignes == null: return
	var blesse := str(Selection.slot(app.model, 9).playerId)
	var choix := ""
	for ligne in lignes.get_children():
		if not ligne is Button: continue
		if str(ligne.get_meta("player_id", "")) == blesse: check(not bool(ligne.get_meta("eligible", true)), "Le blessé en place n'est plus parmi ceux qui peuvent jouer")
		elif choix.is_empty() and bool(ligne.get_meta("eligible", false)) and Selection.source(app.model, str(ligne.get_meta("player_id", ""))) < 0: choix = ligne.name
	check(not choix.is_empty(), "Un remplaçant hors feuille")
	if choix.is_empty(): return
	await appuyer(choix)
	check(str(app.last_command) == "set_lineup" and app.bridge.last_response_ok and str(Selection.slot(app.model, 9).playerId) != blesse, "Changement accepté (%s, « %s », « %s », %s)" % [app.last_command, app.last_error, str(Selection.state(app).get("message", "")), choix])
	# Un blessé posé à la main peut ouvrir son point médical : il passe avant la feuille, comme pour le manager.
	await Flow.settle_club_meetings(app, self, check); await settle()
	if app.route != "Composition": app._navigate("Composition"); await settle()
	check(ecrit("TacticsValidityTexte") == "1 blessé à remplacer", "Après un changement : « %s »" % ecrit("TacticsValidityTexte"))

func run() -> void:
	create_timer(380.0).timeout.connect(func():
		printerr("FAIL: délai dépassé")
		quit(1))
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await wait_model(); app.timer.stop()
	await feuille_vide()
	await manques()
	print("COMPOSITION_GUIDEE ", checks, " controles, ", failures.size(), " echec", "s" if failures.size() > 1 else "")
	app.closing = true
	app.bridge.stop()
	quit(1 if failures.size() > 0 else 0)
