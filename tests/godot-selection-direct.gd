extends SceneTree
# Match de la sélection joué avec les écrans du club (double poste, 11/12/2026), vrais clics, carrière préparée par
# tests/godot-selection-direct.cjs au jour double (le club joue un amical, le Japon une demi-finale). Variante « moi » :
# « Jouer » de la sélection grisé sans texte tant que le club n'a pas joué ; le club d'abord ; « Continuer » → feuille de la
# sélection (Niveau des convoqués, proposition du staff, glisser-déposer) ; « Jouer » → avant-match ; « Je dirige » → direct
# (pas de causerie) → « confier la fin » → après-match → Réception et compte rendu. Variante « staff » : « Le staff s'en
# charge » → confirmation → coup d’envoi délégué, après-match, compte rendu complet. Jamais de classement, rang, journée ni presse ; drapeaux des nations ;
# « TON ÉQUIPE » du côté de la nation dirigée ; aucune fiche de club demandée pour une nation.
# CD_SELECTION_DIRECT_CAPTURES=<dossier> (rendu graphique) : captures 1280×720 et 2560×1440.
const Flow = preload("helpers/contextual_flow.gd")
const G = preload("res://ui/game_skin.gd")
const Rebours = preload("res://ui/rebours_match.gd")
const Bilan = preload("res://ui/immersive08/avant_match_bilan.gd")
const Espoir = preload("res://ui/espoir_appel.gd")
var app: Control
var failures: Array[String] = []
var checks := 0
var variante := "moi"
## Commandes envoyées au moteur suivies image par image (bridge.sent_commands est tronqué à 256).
var _suivi := false
var _vu_id := 0
var fiches_club := 0
var bilan_du_club_pose := false

func _initialize() -> void: call_deferred("run")

func _process(_delta: float) -> bool:
	if app == null or not is_instance_valid(app) or app.bridge == null: return false
	var id := int(app.bridge._next_id)
	var envoyes: Array = app.bridge.sent_commands
	if _suivi and id > _vu_id:
		for commande: Variant in envoyes.slice(maxi(0, envoyes.size() - (id - _vu_id))):
			if str(commande) == "club_sheet":
				fiches_club += 1
				printerr("FAIL: fiche de club demandée pendant le match de la sélection")
	_vu_id = id
	return false

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: " + message)

func settle(frames := 10) -> void:
	for frame in frames: await process_frame

func wait_idle(limit_ms := 180000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	await settle()

func finish() -> void:
	print("SELECTION EN DIRECT (", variante, ") : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	if app != null:
		app.closing = true
		app.bridge.stop()
	quit(0 if failures.is_empty() else 1)

func degager() -> void:
	if is_instance_valid(app.coach): app.coach.close()
	var guidage := app.get_node_or_null("GabiGuidage")
	if guidage != null: guidage.queue_free()
	await settle(4)

func noeud(nom: String) -> Control:
	for n: Node in app.find_children(nom, "Control", true, false):
		if (n as Control).is_visible_in_tree() and not n.is_queued_for_deletion(): return n
	return null

func rect(n: Control) -> Rect2:
	var t := n.get_global_transform_with_canvas()
	return Rect2(t * Vector2.ZERO, t.basis_xform(n.size))

var _souris_avant := Vector2.ZERO
func souris(position: Vector2, masque := 0) -> void:
	var mouvement := InputEventMouseMotion.new()
	mouvement.position = position
	mouvement.global_position = position
	mouvement.relative = position - _souris_avant
	_souris_avant = position
	mouvement.button_mask = masque
	root.push_input(mouvement)
	await process_frame

func appui(position: Vector2, bas: bool) -> void:
	var clic := InputEventMouseButton.new()
	clic.button_index = MOUSE_BUTTON_LEFT
	clic.pressed = bas
	clic.button_mask = MOUSE_BUTTON_MASK_LEFT if bas else 0
	clic.position = position
	clic.global_position = position
	root.push_input(clic)
	await process_frame

## Vrai clic au centre du contrôle.
func cliquer_noeud(n: Control, nom: String) -> bool:
	check(n != null, "Contrôle présent : " + nom)
	if n == null: return false
	var point := rect(n).get_center()
	await souris(point)
	await appui(point, true)
	await appui(point, false)
	await settle()
	return true

func cliquer(nom: String) -> bool:
	return await cliquer_noeud(noeud(nom), nom)

## Vrai glisser-déposer : appui, déplacement par petits pas, relâche sur la cible ; attend la réponse du moteur.
func glisser(depart: Vector2, arrivee: Vector2) -> void:
	await souris(depart)
	await appui(depart, true)
	for etape in range(1, 16): await souris(depart.lerp(arrivee, etape / 15.0), MOUSE_BUTTON_MASK_LEFT)
	await souris(arrivee + Vector2(1, 1), MOUSE_BUTTON_MASK_LEFT)
	await settle(2)
	await appui(arrivee, false)
	await wait_idle()
	await settle()

func capture(nom: String) -> void:
	var dossier := OS.get_environment("CD_SELECTION_DIRECT_CAPTURES")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(dossier)
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440)]:
		DisplayServer.window_set_size(taille)
		root.size = taille
		for i in 30: await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		check(image.get_size() == taille and image.save_png(dossier.path_join("%s-%dx%d.png" % [nom, taille.x, taille.y])) == OK, "Capture %s %dx%d" % [nom, taille.x, taille.y])
	root.size = Vector2i(1920, 1080)
	DisplayServer.window_set_size(root.size)
	await settle(10)

func lettre_resultat(fixture: String) -> void:
	for cas: String in ["reel", "charge", "score-seul"]:
		for mail: Dictionary in app.model.international.mail:
			if str(mail.get("id", "")) != "result/" + fixture: continue
			print("DIAG resultat ", JSON.stringify(mail.get("resultat", {})).left(1800))
			if not mail.has("resultat"): continue
			if cas == "charge":
				var e: Array = mail.resultat.essais
				while e.size() < 12 and not e.is_empty():
					var x: Dictionary = (e[e.size() % 3 % e.size()] as Dictionary).duplicate()
					x.nation = mail.resultat.home if e.size() % 3 else mail.resultat.away
					e.append(x)
			elif cas == "score-seul": mail.resultat.compteRendu = false
		for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080)]:
			DisplayServer.window_set_size(taille)
			root.size = taille
			for i in 20: await process_frame
			app._reset_reception("international:result/" + fixture)
			app._navigate("Réception", false)
			app._render()
			await settle(20)
			await degager()
			if is_instance_valid(app.coach) and app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
			await create_timer(1.2).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OS.get_environment("CD_SELECTION_DIRECT_CAPTURES").path_join("resultat-%s-%dx%d.png" % [cas, taille.x, taille.y]))

## Tous les textes à l'écran.
func textes(sous: Node) -> Array[String]:
	var out: Array[String] = []
	for n: Node in sous.find_children("*", "Control", true, false):
		if not (n as Control).is_visible_in_tree(): continue
		if n is Label: out.append((n as Label).text)
		elif n is Button: out.append((n as Button).text)
	return out

func sans_classement(sous: Node, ecran: String) -> void:
	check(sous != null, ecran + " : écran présent")
	if sous == null: return
	var rang := RegEx.create_from_string("\\b(1er|\\d+e) · \\d+ pts?\\b|CLASSEMENT|JOURNÉE|\\bJ\\d+\\b|CONFÉRENCE|PRESSE")
	for texte: String in textes(sous):
		check(rang.search(texte.to_upper()) == null, "%s : ni classement, ni rang, ni journée, ni presse (%s)" % [ecran, texte])

## Aucun lien vers un écran du club, aucune ligne vide de sens (masquages de la sélection, 11/12/2026).
func sans_reste_du_club(sous: Node, ecran: String, noms: Array, phrases: Array) -> void:
	if sous == null: return
	for nom: String in noms:
		for n: Node in sous.find_children(nom, "Control", true, false):
			check(not (n as Control).is_visible_in_tree() or n.is_queued_for_deletion(), "%s : pas de %s (%s)" % [ecran, n.name, (n as Button).text if n is Button else ""])
	for texte: String in textes(sous):
		for phrase: String in phrases: check(not texte.contains(phrase), "%s : pas de « %s »" % [ecran, phrase])

## Bureau le jour de la sélection : adversaire = l'équipe d'en face de la nation dirigée, badge de la compétition internationale.
func bureau_selection() -> void:
	var CompetitionTag = load("res://ui/competition_tag.gd")
	var eux: Dictionary = app.model.next.get("home" if notre_cote() == 1 else "away", {})
	var adversaire := noeud("OfficeScheduledOpponent") as Label
	check(adversaire != null and adversaire.text == G.club_name(eux), "Bureau : adversaire de la sélection (%s)" % (adversaire.text if adversaire != null else "absent"))
	var tag: String = CompetitionTag.texte(str(app.model.next.international.get("competitionId", "")), app.model)
	var date := noeud("OfficeFixtureDate") as Label
	check(date != null and not tag.is_empty() and date.text.begins_with(tag), "Bureau : badge de la compétition internationale (%s / %s)" % [date.text if date != null else "absent", tag])
	var porte := noeud("OfficePreparationAction")
	if porte != null: check(textes(porte.get_parent()).any(func(t: String): return t == G.club_name(eux)), "Bureau : porte de l'avant-match vers l'adversaire de la sélection")

## Bureau le jour de la sélection, feuille faite : « Mon XV » montre le XV et le banc de la feuille de la sélection, et
## son lien « Composition → » ramène à cette feuille.
func bureau_xv() -> void:
	app._navigate("Bureau")
	await settle(10)
	await degager()
	check(noeud("OfficeXvPastille") == null, "Bureau : aucune place à remplacer dans « Mon XV »")
	var manquants: Array = []
	for n in range(1, 16):
		if noeud("OfficeXvVisage%d" % n) == null: manquants.append(n)
	for n in range(16, 24):
		if noeud("OfficeXvBanc%d" % n) == null: manquants.append(n)
	check(manquants.is_empty(), "Bureau : XV et banc de la feuille de la sélection (places vides : %s)" % str(manquants))
	await capture("selection-bureau")
	check(await cliquer("OfficeXvPorte"), "Bureau : lien « Composition → »")
	await settle(10)
	await degager()
	check(app.route == "Sélections" and str(app.management_ui.get("international_section", "")) == "sheet", "Bureau : « Composition → » ouvre la feuille de la sélection (%s)" % app.route)
	if noeud("NationalPlayMatch") == null: await ouvrir_feuille()

## Drapeaux des deux nations (international_view.nation_badge) à la place des écussons.
func drapeaux(sous: Node, ecran: String) -> void:
	var codes := {}
	for n: Node in sous.find_children("*", "TextureRect", true, false):
		var image := (n as TextureRect).texture
		if (n as Control).is_visible_in_tree() and image != null and image.resource_path.contains("res://art/flags/"): codes[image.resource_path] = true
	var attendus := {}
	for cote: String in ["home", "away"]:
		var code := str(app.model.next.get(cote, {}).get("flagCode", ""))
		if not code.is_empty(): attendus["res://art/flags/%s.svg" % code.to_lower()] = true
	check(not attendus.is_empty(), ecran + " : codes des drapeaux connus")
	for chemin: String in attendus: check(codes.has(chemin), "%s : drapeau %s (%s)" % [ecran, chemin, codes.keys()])

func causerie() -> Variant:
	return app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")

func apres() -> Control:
	var director: Node = app.contextual_director
	if not director.active() or director.kind != "live": return null
	var vue: Variant = director.view.get("apres_match")
	return vue if vue is Control and is_instance_valid(vue) and (vue as Control).is_visible_in_tree() else null

func passer_causerie() -> void:
	var nom := "TalkSkip" if noeud("TalkSkip") != null else "TalkContinue"
	if noeud(nom) == null: return
	await cliquer(nom)
	await wait_idle()

func attendre_apres(limite_ms := 300000) -> Control:
	var limite := Time.get_ticks_msec() + limite_ms
	while Time.get_ticks_msec() < limite:
		if apres() != null: return apres()
		if not app.waiting and causerie() is Dictionary: await passer_causerie()
		await settle(10)
	print("DIAG route=", app.route, " dernier=", app.last_command, " en direct=", app.model.get("live") is Dictionary, " erreur=", app.last_error)
	return null

func selection_du_jour() -> bool:
	return app.model.get("next") is Dictionary and str(app.model.next.get("competitionId", "")) == "selection"

## Côté de la nation dirigée dans la rencontre du jour (0 : domicile).
func notre_cote() -> int:
	var nation := str(app.model.international.get("nation", ""))
	return 1 if str(app.model.next.get("away", {}).get("nation", "")) == nation else 0

## Compte à rebours de la barre haute (écrans hors avant-match) : domicile ou extérieur de la nation dirigée, adversaire = l'autre
## nation (jamais calculés pour le club, dont les identifiants ne sont pas ceux de la rencontre).
func rebours_barre(ecran: String) -> void:
	var nous := notre_cote()
	var bouton := noeud("ImmersiveMatchCountdown") as Button
	check(bouton != null, "%s : compte à rebours dans la barre haute" % ecran)
	if bouton == null: return
	var rencontre: Dictionary = app.model.next
	var adverse := G.club_name(rencontre.get("home" if nous == 1 else "away", {}))
	var notre := G.club_name(rencontre.get("home" if nous == 0 else "away", {}))
	check(bouton.accessibility_name.contains(adverse) and not bouton.accessibility_name.contains(notre), "%s : le compte à rebours nomme l'adversaire (%s / attendu %s)" % [ecran, bouton.accessibility_name, adverse])
	check(bool(Rebours.prochain(app.model).get("domicile", false)) == (nous == 0), "%s : domicile ou extérieur de la nation dirigée (côté %d)" % [ecran, nous])
	var lieu := noeud("ReboursLieu")
	var mots := textes(lieu) if lieu != null else []
	if not mots.is_empty(): check(mots.has("DOM." if nous == 0 else "EXT."), "%s : pastille %s (%s)" % [ecran, "DOM." if nous == 0 else "EXT.", mots])

func ouvrir_feuille() -> void:
	app.navigation_controller.open_entity({"kind": "menu", "route": "Sélections", "section": "sheet"})
	await settle(10)
	await degager()

## Le club d'abord, en clics : bouton principal jusqu'à l'avant-match, « Je dirige », coup d'envoi, l'adjoint pour la fin,
## « Valider » ; l'infirmerie du club (blessé du match) se traverse comme un joueur : dossier du blessé lu dans l'effectif du
## club (jamais « JOUEUR PARTI »), un suivi choisi, « Continuer ». Puis « Continuer » mène à la sélection.
var infirmeries := 0
func jouer_le_club() -> bool:
	app._navigate("Bureau")
	await settle(10)
	# Feuille du club : la proposition du staff (comme « Proposer » à l'écran de composition).
	if not bool(app.model.get("selection", {}).get("valid", false)):
		if not await Flow.command_wait(app, self, check, "auto_lineup"): return false
	var valide := false
	for i in 160:
		await wait_idle()
		await degager()
		var salle: Variant = app.contextual_director.view if app.contextual_director.active() and app.contextual_director.kind == "medical" else null
		if salle is Control and is_instance_valid(salle):
			if not await infirmerie(salle as Control): return false
			continue
		if valide and not app.model.get("live") is Dictionary and apres() == null:
			await Flow.settle_mandatory_actions(app, self, check)
			await settle(20)
			await degager()
			if app.contextual_director.active() and app.contextual_director.kind == "medical": continue
			break
		if apres() != null:
			check(not selection_du_jour(), "Après-match du club avant la sélection")
			await cliquer_noeud(apres().find_child("ApresMatchValider", true, false), "ApresMatchValider (club)")
			valide = true
			continue
		if not app.waiting and causerie() is Dictionary:
			await passer_causerie()
			continue
		if noeud("MatchKickoff") != null and not app.model.get("live") is Dictionary:
			if noeud("QuiMeneMoi") != null: await cliquer("QuiMeneMoi")
			await create_timer(0.6).timeout
			await cliquer("MatchKickoff")
			continue
		if noeud("MatchBetweenStopResume") != null:
			await cliquer("MatchBetweenStopResume")
			continue
		var plus := noeud("MatchBetweenMore") as MenuButton
		if plus != null:
			plus.get_popup().id_pressed.emit(2)
			await settle(20)
			var confirmer := noeud("MatchBetweenHandOverConfirm")
			if confirmer != null: await cliquer_noeud(confirmer, "MatchBetweenHandOverConfirm (club)")
			continue
		if app.model.get("live") is Dictionary:
			await settle(20)
			continue
		var bouton: Button = app.primary_button
		if bouton != null and bouton.is_visible_in_tree() and not bouton.disabled:
			await cliquer_noeud(bouton, "Bouton principal (club : %s)" % app.primary_text())
			continue
		await settle(30)
	check(valide, "Club : amical joué et validé en clics (%s)" % app.last_error)
	print("Infirmeries du club traversées : ", infirmeries)
	await Flow.settle_club_meetings(app, self, check)
	await settle(20)
	await degager()
	return valide

## Infirmerie du club ouverte après le match du club (la sélection est déjà la rencontre du jour) : ses données sont celles
## du club, le dossier se traite et « Continuer » la referme.
func infirmerie(salle: Control) -> bool:
	infirmeries += 1
	var scene: Variant = app.model.get("clubLife", {}).get("clubMeetings", {}).get("scene")
	var pid := str(scene.get("playerId", "")) if scene is Dictionary else ""
	var effectif: Array = Array(app.model.get("squad", [])).map(func(p: Dictionary): return str(p.get("id", "")))
	check(pid.is_empty() or pid in effectif, "Infirmerie du club : le blessé %s est dans l'effectif du club" % pid)
	check(not textes(salle).has("JOUEUR PARTI"), "Infirmerie du club : jamais « JOUEUR PARTI »")
	await capture("club-infirmerie")
	for option: Node in salle.find_children("MedicalProtocol_*", "Button", true, false):
		if not (option as Button).disabled:
			await cliquer_noeud(option as Control, str(option.name))
			await wait_idle()
			break
	var continuer := salle.find_child("MedicalClose", true, false) as Button if is_instance_valid(salle) else null
	if continuer == null: return true
	check(not continuer.disabled, "Infirmerie du club : « Continuer » actif")
	if continuer.disabled: return false
	await cliquer_noeud(continuer, "MedicalClose")
	await wait_idle()
	await settle(20)
	return true

## Feuille de la sélection : « Continuer » y mène, Niveau des convoqués lisible, proposition du staff en un clic, puis un
## vrai glisser-déposer du n° 1 vers la place de pilier du banc (échange enregistré par le moteur).
func composer() -> bool:
	app._navigate("Bureau")
	await settle(10)
	await degager()
	await bureau_selection()
	check(app.primary_text() == "COMPOSITION  →", "Feuille vide : « Continuer » nomme la composition (%s)" % app.primary_text())
	await cliquer_noeud(app.primary_button, "Bouton principal")
	await settle(10)
	await degager()
	check(app.route == "Sélections" and str(app.management_ui.get("international_section", "")) == "sheet", "« Continuer » ouvre la feuille de la sélection (%s)" % app.route)
	check(noeud("NationalSheetRelay") != null and noeud("LineupSlot01") != null, "Écran de composition du club pour la sélection")
	rebours_barre("Feuille de la sélection")
	check(noeud("NationalSheetMode_manuel") != null and noeud("NationalSheetMode_vides") != null, "Réglages « Je fais moi-même » et « Le staff complète » visibles")
	var camp := {}
	for c: Dictionary in app.model.international.get("callups", []):
		if c.get("nation") == app.model.international.get("nation"):
			for id: String in c.get("playerIds", []): camp[id] = true
	var lisibles := 0
	for p: Dictionary in app.model.international.get("squad", []):
		if camp.has(p.id) and G.rating_text(p) != "?": lisibles += 1
	check(lisibles >= 23, "Niveau des convoqués lisible (%d)" % lisibles)
	# Colonne « Autres postes » : seulement des postes de la famille du joueur (un pilier n'est jamais 4·6·8·9·10…).
	var Nation: Script = load("res://ui/immersive08/tactics_nation.gd")
	var hors_famille: Array = []
	for p: Dictionary in Nation.modele(app).get("squad", []):
		for n: Variant in p.get("secondaryPositions", []):
			if Nation.FAMILLES[int(n) - 1] != int(p.get("fam", -1)): hors_famille.append("%s:%d" % [p.get("name", ""), int(n)])
	check(hors_famille.is_empty(), "Feuille : autres postes de la famille du joueur (%s)" % [hors_famille.slice(0, 5)])
	var jouer := noeud("NationalPlayMatch") as Button
	check(jouer != null and jouer.disabled and jouer.text.to_lower() == "jouer · feuille" and jouer.tooltip_text.is_empty(), "Feuille vide : « Jouer » inactif, motif « Feuille » écrit sur le bouton, pas de bulle (%s)" % (jouer.text if jouer != null else "absent"))
	await capture("selection-feuille-vide")
	await cliquer("NationalSheetStaff")
	await wait_idle()
	var statut: Dictionary = app.model.international.get("feuille", {})
	check(int(statut.get("compte", 0)) == 23, "Proposition du staff enregistrée (%s)" % str(statut.get("compte")))
	if variante == "moi":
		await degager()
		await capture("selection-feuille")
	if variante == "moi":
		var vue := noeud("TacticsVue_feuille") as Button
		if vue != null:
			vue.pressed.emit()
			await settle(5)
		var premier := str(Array(statut.lineup)[0])
		var depart := noeud("LineupSlot01")
		var arrivee := noeud("LineupSlot17")
		check(depart != null and arrivee != null, "Maillot n° 1 et place de pilier du banc")
		if depart != null and arrivee != null:
			await glisser(rect(depart).get_center(), rect(arrivee).get_center())
			statut = app.model.international.get("feuille", {})
			check(str(Array(statut.reserves)[1]) == premier and int(statut.compte) == 23, "Glisser-déposer enregistré par le moteur (%s)" % str(statut.reserves))
	await bureau_xv()
	jouer = noeud("NationalPlayMatch") as Button
	check(jouer != null and not jouer.disabled, "Feuille complète : « Jouer » actif")
	return jouer != null and not jouer.disabled

## « Jouer » de la sélection → avant-match du club pour la rencontre de la sélection.
func avant_match() -> bool:
	_suivi = true
	# Jour officiel (club et sélection le même jour) : le moteur garde le compte rendu du match du club (decisions.report).
	# Ici le club n'a joué qu'un amical : on pose un compte rendu de match du club pour que la pastille « V · score » soit
	# possible, comme le 19/09.
	var decisions: Dictionary = app.model.get("decisions", {}) if app.model.get("decisions") is Dictionary else {}
	if app.model.get("club") is Dictionary: decisions["report"] = {"score": [28, 25], "side": 0, "teams": [{"id": app.model.club.get("id"), "name": str(app.model.club.get("name", "Club"))}, {"id": 99999, "name": "Adversaire du club"}]}
	app.model["decisions"] = decisions
	bilan_du_club_pose = app.model.get("club") is Dictionary
	await cliquer("NationalPlayMatch")
	await wait_idle()
	await settle(30)
	await degager()
	check(app.last_command != "national_play_match", "« Jouer » ne simule plus le match")
	var ecran := noeud("MatchOpening")
	check(app.route == "Match" and ecran != null and selection_du_jour(), "« Jouer » ouvre l'avant-match de la sélection (%s)" % app.route)
	if ecran == null: return false
	check(noeud("MatchPosterStanding0") == null and noeud("MatchPosterStanding1") == null, "Avant-match : ni classement ni rang")
	# Le bilan du match du club joué le même jour (« V · écusson · score ») n'a rien à faire sur l'avant-match de la sélection.
	if variante != "seul": check(bilan_du_club_pose and Bilan.rapport(app.model).size() > 0, "Avant-match : le bilan d'un match du club existe dans le modèle (précondition)")
	check(noeud("MatchLastMatchChip") == null and noeud("MatchLastMatchOpen") == null, "Avant-match : pas de pastille du dernier match du club")
	sans_classement(ecran, "Avant-match")
	drapeaux(ecran, "Avant-match")
	var nous := notre_cote()
	var etiquette := noeud("MatchPosterSide%d" % nous) as Label
	var autre := noeud("MatchPosterSide%d" % (1 - nous)) as Label
	check(etiquette != null and etiquette.text.begins_with("TON ÉQUIPE") and autre != null and not autre.text.begins_with("TON ÉQUIPE"), "« TON ÉQUIPE » du côté de la nation dirigée (%d)" % nous)
	check(noeud("QuiMeneMoi") != null and noeud("QuiMeneStaff") != null, "Barre « Qui mène le match ? »")
	# Météo et heure annoncées comme au club (12/12 : le moteur les donne à la rencontre de la sélection).
	sans_reste_du_club(ecran, "Avant-match", ["MatchOpenWeatherPlan", "MatchOpenPreparation", "MatchOpenPlaybook", "MatchOpenTalk", "MatchCounterPlan"], ["Gabi n'a pas de clés", "Bulletin météo la veille"])
	var heure := noeud("MatchPosterTime") as Label
	var coup_envoi := str(app.model.next.get("kickoffLocal", ""))
	check(heure != null and heure.is_visible_in_tree() and not coup_envoi.is_empty() and heure.text == coup_envoi, "Avant-match : heure du coup d'envoi (%s / %s)" % [heure.text if heure != null else "absente", coup_envoi])
	var ciel := noeud("MeteoCiel") as Label
	check(ciel != null and ciel.is_visible_in_tree() and not ciel.text.is_empty(), "Avant-match : météo de la rencontre (%s)" % (ciel.text if ciel != null else "absente"))
	var cles := noeud("GabiCles")
	check(cles != null and cles.get_child_count() == 3, "Avant-match : trois clés de Gabi (%d)" % (cles.get_child_count() if cles != null else -1))
	var amorce := noeud("GabiPhrase") as Label
	check(amorce != null and amorce.text.contains("mondiaux"), "Avant-match : mot de Gabi sur l'adversaire (%s)" % (amorce.text if amorce != null else "absent"))
	# « Aucun blessé · état du groupe → » : la feuille de la sélection (ou pas de lien), jamais l'Effectif du club.
	var etat := noeud("MatchOpenSquad")
	if etat != null:
		await cliquer("MatchOpenSquad")
		check(app.route == "Sélections" and str(app.management_ui.get("international_section", "")) == "sheet", "Avant-match : « état du groupe » ouvre la feuille de la sélection (%s)" % app.route)
		app._navigate("Match")
		await settle(30)
		await degager()
		check(app.route == "Match" and noeud("MatchOpening") != null and selection_du_jour(), "Avant-match : retour à l'avant-match de la sélection (%s)" % app.route)
	await capture("selection-avant-match")
	return true

func direct_et_apres() -> void:
	await cliquer("QuiMeneMoi")
	await settle(10)
	await create_timer(0.6).timeout
	# B-1 (12/12/2026) : `model.selection` est la feuille du CLUB. Feuille du club incomplète avec un espoir à appeler (cas
	# vu en reprenant la carrière après une fermeture en plein direct) : le coup d'envoi de la sélection partait vers la
	# sous-page « espoir », que l'avant-match refuse pour la sélection, et rien ne se passait. Il doit lancer le direct.
	var feuille_club: Variant = app.model.get("selection")
	var club_incomplet: Dictionary = (feuille_club as Dictionary).duplicate() if feuille_club is Dictionary else {}
	club_incomplet["valid"] = false
	club_incomplet["espoirs"] = {"available": true, "slots": [{"slot": 22, "candidates": [{"id": "espoir-harnais", "name": "Jeune", "age": 19, "pos": "Pilier"}]}]}
	app.model["selection"] = club_incomplet
	check(not Espoir.offer(app.model).is_empty(), "Feuille du club incomplète avec un espoir à appeler (précondition)")
	await cliquer("MatchKickoff")
	await wait_idle()
	await settle(20)
	check(not causerie() is Dictionary, "Pas de causerie pour la sélection")
	var live: Variant = app.model.get("live")
	check(live is Dictionary and not bool(live.get("finished", false)), "Direct de la sélection ouvert (%s)" % app.last_error)
	if not live is Dictionary: return
	check(app.contextual_director.active() and app.contextual_director.kind == "live", "Écran du direct")
	var nations: Array = Array(live.get("teams", [])).map(func(t: Dictionary): return str(t.get("nation", "")))
	check(nations == [str(app.model.next.home.get("nation", "")), str(app.model.next.away.get("nation", ""))], "Direct : les deux nations (%s)" % [nations])
	check(int(live.get("camp", -1)) == notre_cote(), "Direct : camp du manager")
	var limite := Time.get_ticks_msec() + 60000
	while noeud("MatchBetweenMore") == null and Time.get_ticks_msec() < limite: await settle(10)
	await create_timer(3.0).timeout
	sans_classement(app.contextual_director.view, "Direct")
	# Bandeau : le drapeau ne touche jamais le nom, des deux côtés.
	for cote in 2:
		var ecusson := noeud("MatchClubCrest%d" % cote)
		var nom := noeud("MatchHomeName" if cote == 0 else "MatchAwayName")
		check(ecusson != null and nom != null and ecusson.get_child_count() > 0, "Direct : drapeau et nom du côté %d" % cote)
		if ecusson == null or nom == null or ecusson.get_child_count() == 0: continue
		var dessin := rect(ecusson.get_child(0) as Control)
		var ecart := rect(nom).position.x - dessin.end.x if cote == 0 else dessin.position.x - rect(nom).end.x
		check(ecart >= 2.0, "Direct : écart entre drapeau et nom du côté %d (%.1f px)" % [cote, ecart])
	entetes_mini_terrains("1920x1080")
	await colonne_de_droite("1920x1080")
	await capture("selection-direct")
	# Même contrôle à 1280×720, 2560×1440 et 3840×2160 (fenêtre réelle seulement), capture des en-têtes en 4K.
	if DisplayServer.get_name() != "headless":
		for taille: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(3840, 2160)]:
			DisplayServer.window_set_size(taille)
			root.size = taille
			for i in 30: await process_frame
			await RenderingServer.frame_post_draw
			entetes_mini_terrains("%dx%d" % [taille.x, taille.y])
			await colonne_de_droite("%dx%d" % [taille.x, taille.y])
			if taille.x == 3840:
				var image := root.get_texture().get_image()
				image.save_png(OS.get_environment("CD_SELECTION_DIRECT_CAPTURES").path_join("selection-direct-3840x2160.png"))
		root.size = Vector2i(1920, 1080)
		DisplayServer.window_set_size(root.size)
		await settle(10)
	# « Plus » → « Confier la fin à l'adjoint » et sa confirmation ; un arrêt du direct (décision attendue) passe devant :
	# on le reprend d'abord, comme un joueur.
	for essai in 8:
		await wait_idle()
		if apres() != null: break
		if noeud("MatchBetweenStopResume") != null:
			await cliquer("MatchBetweenStopResume")
			await wait_idle()
			continue
		var plus := noeud("MatchBetweenMore") as MenuButton
		if plus == null: break
		plus.get_popup().id_pressed.emit(2)
		await settle(20)
		var confirmer := noeud("MatchBetweenHandOverConfirm")
		if confirmer == null: continue
		await cliquer_noeud(confirmer, "MatchBetweenHandOverConfirm")
		await wait_idle()
		if await attendre_apres(90000) != null: break
	var ecran := await attendre_apres()
	check(ecran != null, "Après-match affiché")
	if ecran == null: return
	await settle(20)
	ecran = apres()
	for nom: String in ["ApresMatchClassement", "ApresMatchAutresMatchs", "ApresMatchRang"]:
		check(ecran.find_child(nom, true, false) == null, "Après-match : pas de " + nom)
	sans_classement(ecran, "Après-match")
	drapeaux(ecran, "Après-match")
	sans_reste_du_club(ecran, "Après-match", ["ApresMatchStatLevier_*", "ApresMatchAtelierTouche", "ApresMatchLevier_*"], [])
	check(ecran.find_children("ApresMatchStat_*", "Control", true, false).size() >= 3, "Après-match : statistiques gardées")
	check(ecran.find_child("ApresMatchGabi", true, false) != null, "Après-match : carte de Gabi gardée")
	await capture("selection-apres-match")
	var fixture := str(app.model.next.international.fixtureId)
	await cliquer("ApresMatchValider")
	limite = Time.get_ticks_msec() + 180000
	while (app.waiting or app.model.get("live") is Dictionary) and Time.get_ticks_msec() < limite: await settle(10)
	await settle(30)
	_suivi = false
	check(not app.model.get("live") is Dictionary and not selection_du_jour(), "Match de la sélection clos")
	check(app.route == "Réception", "Retour à la Réception (%s)" % app.route)
	check(not app.contextual_director.active() or app.contextual_director.kind == "medical", "Aucune conférence après la sélection (%s)" % app.contextual_director.kind)
	# Sans club, la presse du club de fond n'est jamais montrée ni due.
	if variante == "seul": check(not load("res://ui/action_obligatoire.gd").conference_en_attente(app.model), "Pas de conférence de presse")
	else: check(not bool(app.model.get("clubLife", {}).get("press", {}).get("conference", {}).get("available", false)), "Pas de conférence de presse")
	var courrier: Array = app.model.international.get("mail", []).filter(func(m: Dictionary): return str(m.get("id", "")) == "result/" + fixture)
	check(not courrier.is_empty() and str(courrier[0].get("body", "")).contains("Homme du match"), "Compte rendu au courrier (%s)" % fixture)
	check(bool(app.model.meta.calendarCadence.get("canAdvance", false)), "Jour suivant permis après la sélection")
	await lettre_resultat(fixture)

## Colonne de droite du direct sans classement ni autres matchs : récap du match et chiffres, jamais vide, dans l'écran.
func colonne_de_droite(taille: String) -> void:
	var limite := Time.get_ticks_msec() + 60000
	while noeud("MatchBetweenFeedLine") == null and Time.get_ticks_msec() < limite: await settle(10)
	await settle(6)
	var recap := noeud("MatchBetweenRecap")
	var jeu := noeud("MatchBetweenSideFigures")
	check(recap != null and jeu != null, "Direct %s : récap et chiffres à droite sans classement ni autres matchs" % taille)
	if recap == null or jeu == null: return
	check(noeud("MatchBetweenLiveDay0") == null and noeud("MatchBetweenLiveDay1") == null, "Direct %s : ni classement ni autres matchs" % taille)
	var between: Control = app.contextual_director.view.regie.between
	var zone := rect(recap)
	# Tête : les deux sigles et le score montré ; chaque essai ou carton montré est écrit, en entier.
	var score := noeud("MatchBetweenEventScore") as Label
	check(score != null and not score.text.is_empty() and zone.encloses(rect(score)), "Direct %s : score en tête du récap" % taille)
	var ecrits: Array = []
	for ligne: Node in recap.find_children("MatchBetweenEventLine*", "PanelContainer", true, false):
		if ligne.is_queued_for_deletion(): continue
		ecrits.append_array((ligne.get_meta("faits") as Array).map(func(x: Variant): return int(x)))
		for l: Label in ligne.find_children("*", "Label", true, false):
			check(not l.text.is_empty() and l.get_visible_line_count() == l.get_line_count() and zone.grow(1.0).encloses(rect(l)), "Direct %s : « %s » entier dans le récap" % [taille, l.text])
	ecrits.sort()
	var attendus: Array = between.domination.reperes.filter(func(x: Dictionary): return str(x.kind) in ["try", "card"]).map(func(x: Dictionary): return int(x.i))
	attendus.sort()
	check(ecrits == attendus, "Direct %s : essais et cartons du récap %s, attendu %s" % [taille, str(ecrits), str(attendus)])
	# Le dernier fait joué, écrit en entier dans le bandeau sous le terrain (ou la phrase forte à sa place).
	var fait := noeud("MatchBetweenFeedLine")
	check(fait != null or (between.etat as Label).is_visible_in_tree(), "Direct %s : une phrase sous le terrain" % taille)
	if fait != null:
		var texte: Array = fait.find_children("*", "Label", true, false).filter(func(l: Label): return l.autowrap_mode != TextServer.AUTOWRAP_OFF)
		check(texte.size() == 1 and not (texte[0] as Label).text.is_empty() and (texte[0] as Label).get_visible_line_count() == (texte[0] as Label).get_line_count() and rect(between.phrase_fm).grow(1.0).encloses(rect(texte[0])), "Direct %s : le fait du bandeau est écrit en entier" % taille)
	for cle: String in ["franchissements", "recuperations", "pieds", "plaquages_manques", "en_avant"]:
		var chiffre := noeud("MatchBetweenSideFigure_" + cle)
		check(chiffre != null and rect(jeu).grow(1.0).encloses(rect(chiffre)), "Direct %s : chiffre %s entier" % [taille, cle])
	check(rect(jeu).end.y <= root.get_visible_rect().size.y and rect(jeu).end.x <= root.get_visible_rect().size.x + 1.0, "Direct %s : la colonne tient dans l'écran" % taille)
	var barre := noeud("MatchBetweenSquadBar")
	check(barre != null and rect(barre).end.y <= root.get_visible_rect().size.y + 1.0 and rect(jeu).end.y <= rect(barre).position.y + 1.0, "Direct %s : Mon XV reste sous la colonne" % taille)

## En-têtes des deux mini-terrains du direct (drapeau, nom de la nation) : le drapeau ne mord jamais la première lettre.
func entetes_mini_terrains(taille: String) -> void:
	for k in 2:
		var tete := noeud("MatchBetweenLineupHead%d" % k)
		check(tete != null and tete.get_child_count() >= 2, "Direct %s : en-tête du mini-terrain %d" % [taille, k])
		if tete == null or tete.get_child_count() < 2 or tete.get_child(0).get_child_count() == 0: continue
		var drapeau := rect(tete.get_child(0).get_child(0) as Control)
		var titre := rect(tete.get_child(1) as Control)
		check(titre.position.x - drapeau.end.x >= 2.0, "Direct %s : écart entre drapeau et nom du mini-terrain %d (%.1f px)" % [taille, k, titre.position.x - drapeau.end.x])

## « Le staff s'en charge » : barre « Qui mène le match ? », confirmation, puis la voie du club : coup d'envoi délégué,
## match joué par le staff jusqu'au bout, après-match, « Valider », compte rendu complet (score, marqueurs, homme du match).
func au_staff() -> void:
	var fixture := str(app.model.next.international.fixtureId)
	await cliquer("QuiMeneStaff")
	await settle(10)
	await create_timer(0.6).timeout
	await cliquer("MatchKickoff")
	await settle(10)
	check(noeud("ConfirmationStaff") != null, "Staff : confirmation avant de confier le match")
	drapeaux(noeud("ConfirmationStaff"), "Confirmation du staff")
	await create_timer(0.8).timeout
	await wait_idle()
	await cliquer("ConfirmationStaffOui")
	await wait_idle()
	check(app.last_command in ["begin_match", "delegate"], "Staff : coup d'envoi délégué, pas de simulation au score (%s)" % app.last_command)
	var ecran := await attendre_apres()
	check(ecran != null, "Staff : après-match affiché")
	if ecran == null: return
	await settle(20)
	ecran = apres()
	var live: Variant = app.model.get("live")
	check(live is Dictionary and bool(live.get("finished", false)), "Staff : match joué jusqu'au bout")
	drapeaux(ecran, "Après-match (staff)")
	sans_classement(ecran, "Après-match (staff)")
	await cliquer("ApresMatchValider")
	var limite := Time.get_ticks_msec() + 180000
	while (app.waiting or app.model.get("live") is Dictionary) and Time.get_ticks_msec() < limite: await settle(10)
	await settle(30)
	_suivi = false
	check(not app.model.get("live") is Dictionary and not selection_du_jour(), "Staff : match de la sélection joué")
	check(app.route == "Réception", "Staff : résultat en Réception (%s)" % app.route)
	var courrier: Array = app.model.international.get("mail", []).filter(func(m: Dictionary): return str(m.get("id", "")) == "result/" + fixture)
	var corps := str(courrier[0].get("body", "")) if not courrier.is_empty() else ""
	check(not courrier.is_empty(), "Staff : courrier du résultat (%s)" % fixture)
	check(corps.contains(" – ") and (corps.contains("Essais — ") or corps.contains("Aucun essai.")) and corps.contains("Homme du match : "), "Staff : compte rendu avec score, marqueurs et homme du match (%s)" % corps)
	app._reset_reception("international:result/" + fixture)
	app._navigate("Réception")
	await settle(20)
	await degager()
	await create_timer(1.5).timeout
	await settle(10)
	var lu := false
	for n: Node in app.find_children("*", "Control", true, false):
		if not (n as Control).is_visible_in_tree(): continue
		var texte := (n as RichTextLabel).get_parsed_text() if n is RichTextLabel else ((n as Label).text if n is Label else "")
		if texte.contains("Homme du match"): lu = true
	check(lu, "Staff : compte rendu lisible en Réception")
	await degager()
	# Bulle d'aide de Gabi (« Le courrier ») : fermée pour que le compte rendu se lise en entier sur la capture.
	if is_instance_valid(app.coach) and app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
	await settle(4)
	await capture("selection-staff-courrier")

## Sélectionneur sans club (22/12/2026) : « Continuer » mène à sa feuille, le staff propose, « Jouer » ouvre l'avant-match.
func composer_seul() -> bool:
	app._navigate("Réception")
	await settle(10)
	await degager()
	check(app.primary_text() == "ACTION À FAIRE", "Seul, feuille vide : action à faire, comme avant le direct (%s)" % app.primary_text())
	await cliquer_noeud(app.primary_button, "Bouton principal (seul)")
	await settle(10)
	await degager()
	check(app.route == "Sélections" and str(app.management_ui.get("international_section", "")) == "sheet", "Seul : « Continuer » ouvre la feuille (%s)" % app.route)
	rebours_barre("Feuille du sélectionneur seul")
	await cliquer("NationalSheetStaff")
	await wait_idle()
	check(int(app.model.international.get("feuille", {}).get("compte", 0)) == 23, "Seul : proposition du staff enregistrée")
	check(app.primary_text() == "AVANT-MATCH  →", "Seul, feuille faite : « Continuer » nomme l'avant-match (%s)" % app.primary_text())
	var jouer := noeud("NationalPlayMatch") as Button
	check(jouer != null and not jouer.disabled, "Seul : « Jouer » actif")
	return jouer != null and not jouer.disabled

func run() -> void:
	variante = OS.get_environment("CD_SELECTION_DIRECT_VARIANTE")
	if variante.is_empty(): variante = "moi"
	create_timer(1000.0).timeout.connect(func():
		check(false, "Blocage : test non terminé en 1000 s")
		finish())
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 180000
	while (app.waiting or app.model.is_empty() or not app._has_career()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle(10)
	await degager()
	if variante == "seul":
		check(app._has_career() and app.model.international.get("role") == "nation", "Sélectionneur sans club")
		check(selection_du_jour(), "Seul : la sélection est la rencontre du jour")
		if not selection_du_jour() or not await composer_seul() or not await avant_match(): return finish()
		await direct_et_apres()
		return finish()
	check(app._has_career() and str(app.model.meta.calendarToday) == "2026-09-12", "Carrière au jour double (%s)" % str(app.model.get("meta", {}).get("calendarToday", "")))
	check(app.model.international.get("role") == "dual", "Double poste")
	check(str(app.model.get("next", {}).get("competitionId", "")) == "amical", "Le club d'abord : l'amical est la rencontre du jour")
	if not app._has_career(): return finish()
	print("Parcours : ", variante, " · ", app.model.international.get("nation"), " · ", app.model.meta.calendarToday)
	# Jour double, club pas encore joué : « Jouer » de la sélection grisé, motif « Club » écrit sur le bouton (pas de bulle).
	await ouvrir_feuille()
	var jouer := noeud("NationalPlayMatch") as Button
	check(jouer != null and jouer.disabled and jouer.text.to_lower() == "jouer · club" and jouer.tooltip_text.is_empty(), "Club d'abord : « Jouer » de la sélection grisé, motif « Club » sur le bouton, pas de bulle (%s)" % (jouer.text if jouer != null else "absent"))
	await capture("selection-club-d-abord")
	if not await jouer_le_club(): return finish()
	check(selection_du_jour(), "Après le club : la sélection est la rencontre du jour")
	check(bool(app.model.meta.calendarCadence.get("matchReady", false)) and not bool(app.model.meta.calendarCadence.get("canAdvance", true)), "Jour de la sélection : coup d'envoi permis, pas de jour suivant")
	if not selection_du_jour(): return finish()
	if not await composer(): return finish()
	if not await avant_match(): return finish()
	if variante == "staff": await au_staff()
	else: await direct_et_apres()
	check(fiches_club == 0, "Aucune fiche de club demandée pour une nation (%d)" % fiches_club)
	finish()
