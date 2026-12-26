extends SceneTree
## Vestiaire › Cette semaine, « Le tableau du groupe » (choix A de Léo, 08/12/2026), dans le vrai jeu et sur une vraie
## carrière Monde : aucune flèche d'effet avant d'agir (avis de l'adjoint), filtres, fiche, menu ⋯, Discuter, décision.
const ContextualFlow = preload("helpers/contextual_flow.gd")
const Semaine = preload("res://ui/immersive08/locker_semaine.gd")
const Conversations = preload("res://ui/conversation_panneau.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_VESTIAIRE_CAPTURES")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)
func settle(frames := 8) -> void:
	for frame in frames: await process_frame
func wait_worker(limit_ms := 240000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
func found(id: String) -> Control: return app.find_child(id, true, false) as Control
func rel() -> Dictionary: return app.model.clubLife.relationships
func lignes() -> Array: return app.find_children("LockerLigne_*", "Control", true, false)
func presser(id: String) -> bool:
	var b := found(id) as Button
	check(b != null and b.is_visible_in_tree() and not b.disabled, "Cliquable · " + id)
	if b == null or b.disabled: return false
	b.pressed.emit()
	await settle()
	await wait_worker()
	return true

func ouvrir(onglet := "week") -> void:
	await ContextualFlow.settle_club_meetings(app, self, check)
	await wait_worker()
	app._clear_dialogs()
	app.management_ui["immersive08_locker_tab"] = onglet
	app._navigate("Vestiaire")
	await settle(12)

func taille(t: Vector2i) -> void:
	if not captures.is_empty():
		root.mode = Window.MODE_WINDOWED
		root.borderless = true
		DisplayServer.window_set_size(t)
	root.size = t
	await settle(10)
	await create_timer(0.5).timeout
	app._render()
	await settle(12)

func capture(nom: String) -> void:
	if captures.is_empty(): return
	if is_instance_valid(app.coach):
		if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
		app.coach.close()
	await settle(20)
	await create_timer(2.0).timeout
	var image := root.get_texture().get_image()
	if image != null: image.save_png(captures.path_join("%s-%d.png" % [nom, root.size.x]))

## Rien hors de l'écran (la liste défile : seules ses lignes dépassent, vers le bas), textes entiers.
func geometrie(t: Vector2i) -> void:
	var page := found("ImmersiveLockerRoom")
	var ecran := Rect2(Vector2.ZERO, app.get_viewport_rect().size)
	var defile := found("LockerGroupeDefile") as ScrollContainer
	check(page != null and defile != null, "Page et liste présentes %s" % t)
	if page == null or defile == null: return
	check(ecran.grow(2).encloses(defile.get_global_rect()), "Liste dans l'écran %s : %s" % [t, defile.get_global_rect()])
	for b: Control in page.find_children("*", "Button", true, false):
		if not b.is_visible_in_tree() or defile.is_ancestor_of(b): continue
		check(ecran.grow(2).encloses(b.get_global_rect()), "Dans l'écran %s : %s %s" % [t, b.name, b.get_global_rect()])
	for b: Control in defile.find_children("*", "Button", true, false):
		var r := b.get_global_rect()
		check(r.position.x >= defile.get_global_rect().position.x - 1 and r.end.x <= defile.get_global_rect().end.x - 6, "Dans la largeur de la liste %s : %s" % [t, b.name])
	for b: Button in page.find_children("*", "Button", true, false):
		if not b.is_visible_in_tree() or b.text.is_empty(): continue
		var largeur := b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
		var icone := float(b.get_theme_constant("icon_max_width")) if b.icon != null else 0.0
		var marges := b.get_theme_stylebox("normal").get_minimum_size().x
		check(largeur + icone + marges <= b.size.x + 2, "Bouton entier %s : « %s » %d > %d" % [t, b.text, largeur + icone + marges, b.size.x])
	var coupes: Array = []
	for l: Label in page.find_children("*", "Label", true, false):
		if not l.is_visible_in_tree() or l.text.is_empty() or l.autowrap_mode != TextServer.AUTOWRAP_OFF or l.size.x <= 0 or l.get_parent() is Container: continue
		var largeur := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
		if largeur > l.size.x + 2: coupes.append("%s (%d>%d)" % [l.text, largeur, l.size.x])
	check(coupes.is_empty(), "Textes entiers %s : %s" % [t, str(coupes.slice(0, 8))])

## Aucune flèche ni effet chiffré dans la décision ; un avis de staff par réponse.
func sans_effets() -> void:
	var carte := found("LockerWeeklyEvent")
	check(carte != null, "Carte de la décision")
	if carte == null: return
	var textes: Array = []
	for l: Label in carte.find_children("*", "Label", true, false): textes.append(l.text)
	for c: Control in carte.find_children("*", "Control", true, false):
		if not c.tooltip_text.is_empty(): textes.append(c.tooltip_text)
		if c is Button: textes.append((c as Button).text)
	var chiffre := RegEx.create_from_string("[+−]\\s*\\d|(?i)satisf|▲|▼")
	for texte: String in textes: check(chiffre.search(texte) == null, "Aucun effet annoncé : « %s »" % texte)
	for choix: String in ["ecouter", "cadrer", "responsabiliser"]:
		var mot := found("LockerAvisMot_" + choix) as Label
		check(mot != null and not mot.text.is_empty() and mot.text.split(" ").size() <= 3, "Avis du staff en trois mots au plus : " + choix)

## Texte de la pastille d'état en tête de page.
func etat() -> String:
	var puce := found("LockerStage")
	if puce == null: return ""
	return (puce.find_children("*", "Label", true, false)[0] as Label).text

## Pourquoi le moral bouge : une phrase entière à côté du titre « Le groupe », sans chiffre ni recouvrement.
func raison_moral(t: Vector2i) -> void:
	var cause: Variant = rel().get("moraleCause")
	check(cause is Dictionary and not str(cause.get("texte", "")).is_empty(), "Raison du moral donnée par le moteur")
	var phrase := found("LockerMoralRaison") as Label
	check(phrase != null, "Raison du moral affichée %s" % t)
	if phrase == null or not cause is Dictionary: return
	check(phrase.text == str(cause.texte) and RegEx.create_from_string("\\d").search(phrase.text) == null, "Phrase du moteur, sans chiffre : " + phrase.text)
	var police := phrase.get_theme_font("font")
	var corps := phrase.get_theme_font_size("font_size")
	# La plus longue des phrases du moteur tient aussi.
	for texte: String in [phrase.text, "Le groupe tient mieux que ses résultats. Sans victoires, l’élan retombera."]:
		check(police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x <= phrase.size.x + 1, "Phrase entière %s : %s" % [t, texte])
	for voisin: Label in found("LockerGroup").find_children("*", "Label", false, false):
		if voisin != phrase and voisin.is_visible_in_tree():
			var zone := voisin.get_global_rect()
			var large := voisin.get_theme_font("font").get_string_size(voisin.text, HORIZONTAL_ALIGNMENT_LEFT, -1, voisin.get_theme_font_size("font_size")).x * zone.size.x / maxf(voisin.size.x, 1.0)
			if voisin.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT: zone.position.x = zone.end.x - minf(large, zone.size.x)
			zone.size.x = minf(large, zone.size.x)
			check(not zone.intersects(phrase.get_global_rect()), "Raison du moral sans recouvrement %s : %s" % [t, voisin.text])

## Un joueur dont un courrier attend est dans « Veulent te voir », avec son sujet.
func courriers() -> void:
	var lettres: Array = Conversations.donnees(app.model).get("courriers", [])
	check(not lettres.is_empty(), "Un courrier de joueur en attente")
	if not await presser("LockerFiltre_voir"): return
	for c: Dictionary in lettres:
		var id := str(c.playerId).validate_node_name()
		check(found("LockerLigne_" + id) != null, "Auteur du courrier dans « Veulent te voir » : " + id)
		var puce := found("LockerSujet_" + id)
		var attendu := str(Conversations.TITRES.get(str(c.sujet), "À voir")).to_upper()
		check(puce != null and (puce.find_children("*", "Label", true, false)[0] as Label).text == attendu, "Sujet du courrier : " + attendu)
	await presser("LockerFiltre_tous")

## Boutons de filtre et de ligne : au moins 24 px à l'écran.
func hauteurs(t: Vector2i) -> void:
	var echelle: float = app.get_viewport().get_final_transform().get_scale().y
	var boutons: Array = []
	for motif: String in ["LockerFiltre_*", "LockerDiscuter_*", "LockerMenu_*", "LockerOpenSquad"]:
		boutons.append_array(app.find_children(motif, "Button", true, false))
	check(boutons.size() > 10, "Boutons de la liste trouvés %s" % t)
	var petits: Array = boutons.filter(func(b: Button): return b.get_global_rect().size.y * echelle < 23.9)
	check(petits.is_empty(), "Boutons d'au moins 24 px %s : %s" % [t, "" if petits.is_empty() else str(petits[0].name) + " " + str(petits[0].get_global_rect().size.y * echelle)])

## Un seul (i) dans la carte de décision, celui du relais présent, la barre d'humeur compte tout le monde, un même sujet
## ouvre la même chose.
func details(t: Vector2i) -> void:
	check(found("LockerWeeklyEvent").find_children("CarteJoueurInfo_*", "Control", true, false).size() == 1, "Un seul (i) dans la décision %s" % t)
	var relais := found("LockerLeaderInfo")
	check(relais != null and found("LockerMetric4").get_global_rect().grow(1).encloses(relais.get_global_rect()), "(i) du relais dans sa carte %s" % t)
	var carte := found("LockerMood")
	var total := 0
	for bloc: Control in carte.find_children("LockerMoodPart*", "Control", true, false):
		total += int((bloc.find_children("*", "Label", true, false)[0] as Label).text)
		check(carte.get_global_rect().grow(1).encloses(bloc.get_global_rect()) and bloc.size.x >= bloc.size.y * .8, "Segment d'humeur entier %s : %s" % [t, bloc.name])
	check(total == rel().players.size(), "Barre d'humeur : %d / %d" % [total, rel().players.size()])
	var genres := {}
	for p: Dictionary in rel().players:
		var s := Semaine.sujet(app, rel(), p)
		if s.is_empty(): continue
		check(genres.get(s[0], s[2]) == s[2], "Même sujet, même action : %s" % s[0])
		genres[s[0]] = s[2]

## La séance de la semaine passée : la décision est fermée, la raison est dite, rien ne se recouvre.
func apres_seance(export: String) -> void:
	await taille(Vector2i(1920, 1080))
	check(app._command("import", {"text": FileAccess.get_file_as_string(export)}), "Carrière de test réimportée")
	await wait_worker()
	await ContextualFlow.settle_club_meetings(app, self, check)
	app.coach.close()
	app._command("train", {"mode": "normal"})
	await wait_worker()
	check(bool(app.model.meta.trained), "Séance de la semaine faite")
	check(rel().get("event") is Dictionary and not rel().event.get("available", true), "Décision fermée par le moteur")
	for t: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		await taille(t)
		await ouvrir()
		await capture("vestiaire-semaine-apres-seance")
		check(etat() == "DÉCISION FERMÉE", "En-tête après la séance %s : %s" % [t, etat()])
		var puce := found("LockerUnavailable")
		check(puce != null, "Raison affichée %s" % t)
		if puce == null: continue
		var mot := (puce.find_children("*", "Label", true, false)[0] as Label).text
		check(mot == "SÉANCE DÉJÀ FAITE", "Raison en trois mots : " + mot)
		for b: Button in found("LockerWeeklyEvent").find_children("*", "Button", true, false):
			check(not b.get_global_rect().intersects(puce.get_global_rect()), "La raison ne recouvre rien %s : %s" % [t, b.name])
		var ecouter := found("LockerDecision_ecouter") as Button
		check(ecouter != null and ecouter.disabled, "Réponses fermées %s" % t)
		geometrie(t)

## Entretien demandé par la Réception (invitation du fil) : le joueur veut te voir, avec son sujet ; lecture seule (modèle de
## l'interface seulement, rien n'est envoyé au moteur).
func invitation_reception() -> void:
	var autre := ""
	var deja := Semaine.a_voir(app, rel()).map(func(e): return str(e.id))
	for p: Dictionary in rel().players:
		if not str(p.id) in deja and not Semaine._identite(app, str(p.id)).get("name", "").is_empty():
			autre = str(p.id)
			break
	check(not autre.is_empty(), "Un joueur qui ne demande rien")
	if autre.is_empty(): return
	var conv: Dictionary = app.model.clubLife.conversations
	var avant: Array = conv.get("invitations", []).duplicate(true)
	conv["invitations"] = avant + [{"invitation": "invitation-test", "playerId": autre, "sujet": "temps_jeu", "titre": "Temps de jeu"}]
	check(Semaine.a_voir(app, rel()).any(func(e): return str(e.id) == autre), "Invité par la Réception : dans « Veulent te voir »")
	check(str(Semaine.sujet(app, rel(), Semaine._suivi(rel(), autre))[0]) == "Temps de jeu", "Invité par la Réception : son sujet")
	app.management_ui["locker_semaine_filtre"] = "voir"
	app._render()
	await settle(12)
	check(found("LockerLigne_" + autre.validate_node_name()) != null, "Invité par la Réception : sa ligne dans le filtre « Veulent te voir »")
	var bouton := found("LockerDiscuter_" + autre.validate_node_name()) as Button
	check(bouton != null and bouton.text == "Discuter", "Invité par la Réception : « Discuter » (pas « Vu cette sem. »)")
	conv["invitations"] = avant
	app.management_ui["locker_semaine_filtre"] = "tous"
	app._render()
	await settle(12)

## Ancienne carrière sans suivi du vestiaire : l'écran se rend, « Activer le suivi » à la place de l'état, rien de coupé.
func sans_suivi() -> void:
	var vie: Dictionary = app.model.clubLife
	var gardee: Variant = vie.get("relationships")
	vie["relationships"] = {"active": false, "available": true, "context": {}}
	await ouvrir()
	check(found("VestiaireSemaine") != null, "Sans suivi : l'écran se rend")
	var activer := found("ActivateRelationships") as Button
	check(activer != null and activer.is_visible_in_tree() and not activer.disabled, "Sans suivi : « Activer le suivi » proposé")
	check(found("LockerStage") == null and lignes().is_empty(), "Sans suivi : ni état ni ligne de joueur")
	check(found("LockerMetric0") != null and found("LockerMetric4") != null, "Sans suivi : les cinq chiffres sont là")
	check(found("LockerGroupeVide") != null, "Sans suivi : groupe vide")
	for tab: String in ["LockerTab_people", "LockerTab_history", "LockerTab_week"]:
		await presser(tab)
	check(found("VestiaireSemaine") != null, "Sans suivi : retour sur Cette semaine")
	vie["relationships"] = gardee
	await ouvrir()

func filtres() -> void:
	var data := rel()
	var a_voir := Semaine.a_voir(app, data)
	for f: Array in Semaine.FILTRES:
		var cle: String = f[0]
		var attendu := Semaine.joueurs(app, data, a_voir, cle)
		if not await presser("LockerFiltre_" + cle): continue
		check(lignes().size() == attendu.size(), "Filtre %s : %d lignes / %d" % [cle, lignes().size(), attendu.size()])
		if cle == "blesses":
			check(not attendu.is_empty() and attendu.all(func(p): return int(p.get("injury", 0)) > 0), "Blessés : seulement les blessés")
		if cle == "mecontents":
			check(not attendu.is_empty() and attendu.all(func(p): return float(p.score) < 45), "Mécontents : sous 45")
	await presser("LockerFiltre_tous")
	check(lignes().size() == data.players.size(), "Tous : tout le groupe")

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	var export := OS.get_environment("CD_VESTIAIRE_EXPORT")
	check(app._command("import", {"text": FileAccess.get_file_as_string(export)}), "Carrière de test importée")
	await wait_worker()
	await ContextualFlow.settle_club_meetings(app, self, check)
	app.coach.close()
	if not rel().get("active", false):
		await ouvrir()
		await presser("ActivateRelationships")
	var data := rel()
	check(data.get("event") is Dictionary and bool(data.event.get("available", false)), "Une décision de la semaine à prendre")
	if not captures.is_empty():
		await ouvrir()
		await create_timer(3.0).timeout

	var tailles: Array[Vector2i] = [Vector2i(2560, 1440), Vector2i(1280, 720), Vector2i(1920, 1080)]
	# CD_VESTIAIRE_TAILLES=1280,3840 : largeurs voulues (16:9), prises en compte seulement pour les captures.
	var voulues := OS.get_environment("CD_VESTIAIRE_TAILLES")
	if not captures.is_empty() and not voulues.is_empty():
		tailles.clear()
		for w in voulues.split(",", false):
			tailles.append(Vector2i(int(w), int(w) * 9 / 16))
	for t: Vector2i in tailles:
		await taille(t)
		await ouvrir()
		await capture("vestiaire-semaine")
		geometrie(t)
		raison_moral(t)
		sans_effets()
		hauteurs(t)
		details(t)
		check(etat() == "DÉCISIONS OUVERTES", "En-tête : décisions ouvertes %s" % t)
		check(lignes().size() == rel().players.size(), "Une ligne par joueur %s" % t)
		var replie := t.x == 1280
		check((app.find_children("LockerContrat_*", "Label", true, false).is_empty()) == replie, "Colonne Au contrat %s" % t)
		check((app.find_children("LockerSujet_*", "Control", true, false).is_empty()) == replie, "Colonne Sujet %s" % t)

	await filtres()
	await courriers()

	# Nom -> fiche complète, puis retour.
	var id := str(Semaine.joueurs(app, rel(), Semaine.a_voir(app, rel()), "tous")[1].id)
	if await presser("LockerJoueur_" + id.validate_node_name()):
		check(app.route == "Effectif" and app.selected_player == id, "Ligne -> fiche du joueur")
	await ouvrir()

	# Menu ⋯ : la promesse de temps de jeu est réellement faite.
	var promis := ""
	for p: Dictionary in rel().players:
		if p.get("promiseAvailable", false): promis = str(p.id); break
	check(not promis.is_empty(), "Un joueur à qui promettre")
	if await presser("LockerMenu_" + promis.validate_node_name()):
		check(found("LockerMenuFenetre") != null and found("LockerMenuFiche") != null and found("LockerMenuContrat") != null and found("LockerMenuDuo") != null, "Menu : fiche, contrat, duo")
		await capture("vestiaire-semaine-menu")
		await presser("Promise_rotation")
		check(found("LockerMenuFenetre") == null, "Menu refermé après le clic")
		check(Semaine._suivi(rel(), promis).get("promise") is Dictionary, "Promesse réelle")
		check(Semaine.promesses_en_cours(rel()) >= 1, "Promesses en cours comptées")

	# Discuter : le panneau de conversation, mené jusqu'au bout.
	await ouvrir()
	var parle := ""
	for p: Dictionary in rel().players:
		var b := found("LockerDiscuter_" + str(p.id).validate_node_name()) as Button
		if b != null and not b.disabled and b.text == "Discuter": parle = str(p.id); break
	check(not parle.is_empty(), "Un joueur avec qui discuter")
	if await presser("LockerDiscuter_" + parle.validate_node_name()):
		check(found("ConversationEcran") != null, "Discuter -> panneau de conversation")
		for i in 8:
			if found("ConversationFermer") != null: break
			var libres: Array = app.find_children("ConversationPhrase_*", "Button", true, false).filter(func(b: Button): return not b.disabled)
			if libres.is_empty():
				await settle(20)
				continue
			(libres[0] as Button).pressed.emit()
			await settle(); await wait_worker()
		if await presser("ConversationFermer"):
			await ouvrir()
			var apres := found("LockerDiscuter_" + parle.validate_node_name()) as Button
			check(apres != null and apres.text == "Vu cette sem.", "Après l'entretien : « Vu cette sem. »")

	# Décision de la semaine : un clic, appliquée.
	await ouvrir()
	check(rel().get("event") is Dictionary, "Décision encore ouverte")
	var avant: int = rel().history.size()
	if await presser("LockerDecision_ecouter"):
		check(rel().get("event") == null and rel().history.size() == avant + 1 and str(rel().history[0].choice) == "ecouter", "Décision appliquée au moteur")
		check(found("LockerDecisionTaken") != null and found("LockerDecision_ecouter") == null, "Écran : décision prise")
		check(Semaine.decision_prise(rel()), "État « décision prise »")
		check(etat() == "DÉCISION PRISE", "En-tête après la décision : " + etat())
		await capture("vestiaire-semaine-decidee")
	await presser("LockerPromise")
	check(found("RelationshipPortraitsWindow") != null, "Promettre… -> choix du joueur")
	if found("RelationshipPortraitsWindow") != null:
		var vignettes := found("RelationshipPortraitsWindow").find_children("RelationshipPortrait_*", "PanelContainer", true, false)
		check(vignettes.size() == rel().players.size(), "Promettre… : tout l'effectif, %d / %d" % [vignettes.size(), rel().players.size()])
		var ecran := Rect2(Vector2.ZERO, app.get_viewport_rect().size).grow(2)
		check(vignettes.all(func(v: Control): return ecran.encloses(v.get_global_rect())), "Promettre… : fenêtre dans l'écran")
		await capture("vestiaire-semaine-promettre")
		found("RelationshipPortraitsWindow").queue_free()
		await settle()
	await ouvrir()
	await presser("LockerHistoryAction")
	check(found("VestiaireCarnet") != null, "Promesses -> Engagements et historique")
	await presser("LockerTab_people")
	check(found("VestiaireLiens") != null, "Onglet Entretiens et duos intact")
	await presser("LockerTab_week")
	check(found("VestiaireSemaine") != null, "Retour sur Cette semaine")
	await invitation_reception()
	await sans_suivi()
	await apres_seance(export)
	print("VESTIAIRE_SEMAINE checks=%d failures=%d" % [checks, failures.size()])
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
