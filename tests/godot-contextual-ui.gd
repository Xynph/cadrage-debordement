extends SceneTree
# Structural contract fixtures only. End-to-end worker coverage is contextual-flow.
const Director = preload("res://ui/contextual/director.gd")
const Charte = preload("res://ui/charte.gd")
const Causerie = preload("helpers/causerie_geometrie.gd")
class Host extends Control:
	var model: Dictionary = {}
	var root_content: Control
	var coach: Control
	var timer: Timer
	var match_screen: Control
	var match_view: Node3D
	var pause_button: Button
	var match_finish: Button
	var match_clock: Label
	var waiting := false
	var last_error := ""
	var route := "Réception"
	var tick_steps := 1
	var user_preferences: Variant = null
	var body: Control
	var sent: Array = []
	func _command(command: String, payload: Dictionary = {}) -> bool:
		sent.append([command, payload.duplicate(true)])
		return true
	func _render(_remember: bool = false) -> void: pass
	func confirm(_title: String, _body: String, _callback: Callable) -> void: pass
	func notice(_title: String, _body: String) -> void: pass
var checks := 0
## Noms réalistes, dont de longs patronymes : aucun ne doit être coupé sur les tuiles.
const NOMS := ["Simon BRUNEAU", "Eliott CAZAUX", "Mamuka CHKHAIDZE-BERIDZE", "Pieter VAN DER WESTHUIZEN", "Sione TUIPULOTU-VAINIKOLO", "Thibaut VILLARD", "Gauthier SALAUN", "Loïc BERGER", "Taniela TUIPULOTU-VAINIKOLO", "Melvin CABROL", "Tristan FREMONT", "Sébastien SCHNEIDER", "Geoffrey CHATELAIN", "Nathan LANDRY", "Simon ARNAUD", "Idrissa SANOGO-DIALLO", "Firmin BRASSEUR", "Ronan MURIEL", "Pierre-Alexandre LE GUELLEC", "Lucas OGOUNDELE", "Corentin GUILLEMOTEAU", "Emmanuel DESCHAMPS", "Mahé BOSC"]
var failures := 0
func check(value: bool, message: String) -> void:
	checks += 1
	if not value: failures += 1; printerr("FAIL ", message)
func settle() -> void:
	for i in 4: await process_frame
## Captures du vestiaire (CD_VESTIAIRE_OUTPUT : dossier ; rendu fenêtré seulement) : la fenêtre prend la taille voulue.
## Canevas aux pixels de la fenêtre, comme dans le jeu (interface_layout.gd) : sans cela, les trois tailles donnent
## le même canevas 1600 × 900 étiré.
func taille(resolution: Vector2i) -> void:
	root.size = resolution
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(resolution)
	await settle()
func photographier(nom: String) -> void:
	var sortie := OS.get_environment("CD_VESTIAIRE_OUTPUT")
	if DisplayServer.get_name() == "headless" or sortie.is_empty(): return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image != null and image.save_png(sortie.path_join("vestiaire-" + nom + ".png")) == OK, "capture vestiaire-" + nom)
## Tuile du joueur qui contient ce nœud (bouton porteur de participant_id), quelle que soit la profondeur de la mise en page.
func card_of(node: Node) -> Control:
	while node != null and not node.has_meta("participant_id"): node = node.get_parent()
	return node as Control
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var host := Host.new()
	root.size = Vector2i(1280, 720)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(host)
	host.root_content = Control.new(); host.add_child(host.root_content)
	host.coach = Control.new(); host.add_child(host.coach)
	host.timer = Timer.new(); host.add_child(host.timer)
	host.body = VBoxContainer.new(); host.root_content.add_child(host.body)
	var participants: Array = []
	var squad: Array = []
	for number in 23:
		var id := "test:ui:%d" % number
		participants.append({"id":id,"number":number + 1,"group":"forwards" if number < 8 or number in [15,16,17,18,19] else "backs"})
		squad.append({"id":id,"name":NOMS[number],"portraitIndex":number,"condition":85,"physicalLoad":{"fatigue":10}})
	# Deliberately mismatch primary positions and match jerseys. Bench numbers
	# must never be interpreted as a fixed role (16 is an actual fullback here).
	squad[0].pos = "Centre"
	squad[5].pos = "Talonneur"
	squad[15].pos = "Arrière"
	squad[22].pos = "Pilier droit"
	var options: Array = []
	# Six tons, un par déclaration (match-pilotage.js) : calme, exigeant, encourageant, furieux, rassurant, affirmé.
	var tones := [["calm","Calme"],["demanding","Exigeant"],["warm","Encourageant"],["furious","Furieux"],["protective","Rassurant"],["assertive","Affirmé"]]
	for i in 6: options.append({"id":"test:choice:%d" % i,"text":["Il pleut : mains sûres, jeu simple, et du pied quand il faut.","Biarritz Côte Basque XV est notre voisin au classement. Des points contre eux, ça vaut cher.","Ceux qui ont fait la route pour nous méritent un grand match.","Je ne veux pas entendre parler du terrain ni du voyage. Cognez !","Les premières minutes seront dures. C’est prévu, ne vous affolez pas.","Prenez le milieu du terrain, et le stade se taira tout seul."][i],"tone":tones[i][0],"toneLabel":tones[i][1],"intent":"focus","tendance":["porte","crispe","divise","neutre"][i % 4],"gabi":i == 0})
	# Une phrase longue (comme la vraie déclaration furieuse à l'extérieur) : jamais coupée sur sa carte.
	options[4].text = "On se déplace pour gagner, pas pour subir. Soyez durs dès le coup d'envoi et ne lâchez rien jusqu'au bout."
	var scene := {"key":"test:fixture","phase":"pre","context":{"score":[0,0]},"participants":participants,"options":options,"decision":null}
	host.model = {"club":{"id":0,"name":"Club de test","color":"#234e53"},"squad":squad,"meta":{"trained":false},"clubLife":{"matchTalks":{"scene":scene},"sceneInvitations":{"active":null}}}
	# Ce que le jeu connaît autour du match : classement et forme, météo et vent, stade, caractère et moral des joueurs.
	host.model.meta.identiteManager = {"visage":{"type":"banque","id":"manager-h09"}}
	host.model.league = [{"id":0,"rank":13,"played":8,"form":["D","D","V","D","N"]},{"id":1,"rank":4,"played":8,"form":["V","V","D","V","V"]}]
	host.model.live = {"userSide":0,"teams":[{"id":0,"name":"Club de test","abbr":"CDT","stadium":"Stade des Essais"},{"id":1,"name":"Les Voisins","abbr":"VOI"}],
		"meteo":{"libelle":"Grand vent","conseil":"Le staff conseille de jouer au pied.","ventDos":[1,0]}}
	var relations: Array = []
	for k in participants.size(): relations.append({"id":participants[k].id,"score":50 + k,"personality":{"trait":["Calme","Ambitieux","Leader"][k % 3]}})
	host.model.clubLife.relationships = {"players":relations}
	scene.context = {"score":[0,0],"userSide":0,"venue":"home"}
	var director := Director.new(); host.add_child(director); director.setup(host)
	check(director.sync(), "talk opens")
	await settle()
	check(not host.root_content.visible and not host.coach.visible, "shell and coach hidden")
	Causerie.avant_la_parole(self, director.view, "à l'ouverture")
	check(director.view.find_child("TalkStake", true, false) != null and director.view.find_child("TalkWeather", true, false) != null \
		and director.view.find_child("TalkManager", true, false) != null and director.view.find_child("TalkMiniTrait", true, false) != null, "stake, weather, manager and player card are shown")
	var visage: Control = director.view.find_child("TalkManagerFace", true, false)
	var portrait: Array = visage.find_children("VisageManager", "TextureRect", true, false) if visage != null else []
	check(portrait.size() == 1 and portrait[0].size.x > visage.size.x * .8 and portrait[0].size.y > visage.size.y * .8, "the manager's own face fills the centre")
	check(director.view.options_grid.columns in [2, 6] and director.view.options_grid.get_child_count() == 6, "six declarations in a readable grid")
	# Le ton d'abord (en or, en capitales), la phrase dessous ; le ton furieux est un choix comme les autres.
	var tone_texts: Array = director.view.options_grid.find_children("TalkChoiceTone", "Label", true, false).map(func(l: Label) -> String: return l.text)
	check(tone_texts == ["CALME","EXIGEANT","ENCOURAGEANT","FURIEUX","RASSURANT","AFFIRMÉ"], "tone label first on each declaration " + str(tone_texts))
	var furious: Button = director.view.options_grid.find_child("TalkChoice_furious", true, false)
	check(furious != null and furious.get_meta("choice_id") == "test:choice:3" and str(furious.get_meta("text")) == "Une déclaration courte 3.", "furious declaration keeps its sentence under the tone")
	check(director.view.tone_label({"tone":"furious"}) == "Furieux" and director.view.tone_label({"tone":"warm","toneLabel":"Encourageant"}) == "Encourageant", "tone label falls back on the six French tones")
	check(director.view.options_grid.find_children("TalkChoiceTrend", "Label", true, false).size() == 6 and director.view.options_grid.find_children("TalkChoiceGabi", "Label", true, false).size() == 1, "each declaration shows the expected reaction, one carries Gabi's advice")
	# Captures : causerie avant la décision (six cartes de ton), en 1080p puis en 720p.
	await taille(Vector2i(1920,1080)); await photographier("avant-1920x1080")
	await taille(Vector2i(1280,720)); await photographier("avant-1280x720")
	check(director.overlay.get_global_rect().size == host.size, "overlay covers full viewport")
	var photos := director.view.find_children("ParticipantPortrait", "TextureRect", true, false)
	check(photos.size() == 23, "all 23 actual projected participants have portraits")
	var fond := director.view.find_child("ContextualRoomPhoto", true, false)
	check(fond is TextureRect and fond.texture != null and director.view.find_children("*", "SubViewportContainer", true, false).is_empty(), "locker photograph, no 3D room")
	var cartes: Array = Causerie.joueurs(director.view)
	check(cartes.size() == 23 and cartes.all(func(c: Node) -> bool: return not str(c.get_meta("position", "")).is_empty()), "each actual participant carries his position")
	for card: Node in cartes:
		var id: String = str(card.get_meta("participant_id"))
		if id == participants[0].id: check(card.get_meta("position") == "Pilier gauche", "starter jersey 1 overrides primary centre")
		if id == participants[5].id: check(card.get_meta("position") == "Troisième ligne aile", "starter jersey 6 is flanker despite primary hooker")
		if id == participants[15].id: check(card.get_meta("position") == "Arrière", "bench jersey 16 shows actual primary fullback")
		if id == participants[22].id: check(card.get_meta("position") == "Pilier droit", "bench jersey 23 shows actual primary tighthead")
	var roles: Array = director.view.find_children("ParticipantPosition", "Label", true, false)
	check(roles.size() == 8 and roles.all(func(r: Label) -> bool: return r.get_meta("position") == card_of(r).get_meta("position")), "each substitute shows his position under his name")
	check(director.view._position_label({"number":18}, {"rosterProfile":{"position":{"primary":"Centre"}}}) == "Centre", "missing bench pos uses authoritative profile primary")
	check(director.view._position_label({"number":16}, {}) == "Poste non renseigné", "missing bench position remains explicitly unknown")
	check(director.view._position_label({"number":20}, {"pos":"Numéro 8"}) == "Troisième ligne centre", "bench primary number eight uses third-row centre terminology")
	host.model.selection = {"slots":[{"slot":7,"label":"N° 8"}]}
	check(director.view._position_label({"number":8}, {"pos":"Arrière"}) == "Troisième ligne centre", "starter jersey 8 uses third-row centre terminology")
	for resolution in [Vector2i(1280,720),Vector2i(2560,1440)]:
		await taille(resolution)
		for role: Label in director.view.find_children("ParticipantPosition", "Label", true, false):
			check(Rect2(Vector2.ZERO, host.size).encloses(role.get_global_rect()), "position label stays visible at " + str(resolution))
		for number in range(1, 24):
			var row: Control = director.view.find_child("Participant_%d" % number, true, false)
			check(row != null and row.get_global_rect().size.y >= 24 and Rect2(Vector2.ZERO, host.size).encloses(row.get_global_rect()), "player row %d is a 24 px target on screen at %s" % [number, str(resolution)])
	for resolution in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2560,1440)]:
		await taille(resolution)
		check(host.size == Vector2(resolution), "the talk is measured at the real size %s (%s)" % [resolution, host.size])
		Causerie.page(self, director.view, host.size, "avant la parole")
		Causerie.avant_la_parole(self, director.view, "avant la parole " + str(resolution))
	await taille(Vector2i(1280,720))
	await photographier("avant-longs-noms-1280x720")
	(director.view.find_child("Participant_1", true, false) as Button).pressed.emit()
	await settle()
	Causerie.au_dessus(self, director.view, "TalkPlayerWindowLayer")
	await photographier("fenetre-1280x720")
	director.view.close_player_window()
	await settle()
	# Le nom ouvre la fiche (sans commande) ; la fiche se referme sur la causerie.
	var liens := director.view.find_children("ParticipantNameLink", "Button", true, false)
	check(liens.size() == 23, "each player name is a link")
	# Viser une ligne allume la moitié visée.
	director.view._set_audience("forwards")
	await settle()
	check(Causerie.joueurs(director.view).all(func(c: Node) -> bool:
		var avant: bool = participants[int(str(c.name).get_slice("_", 1)) - 1].group == "forwards"
		return is_equal_approx(c.modulate.a, 1.0) == avant), "aiming at the forwards lights that half only")
	director.view._set_audience("group")
	# Toute tuile agit. Onglet Groupe : un clic sur chaque joueur ouvre sa petite fenêtre (numéro, tuiles d'état, fiche).
	var windows := 0
	for number in range(1, 24):
		var tile: Button = director.view.find_child("Participant_%d" % number, true, false)
		if tile == null: continue
		tile.pressed.emit()
		await process_frame
		var popup: Node = director.view.find_child("TalkPlayerPopup", true, false)
		if popup != null and str(popup.get_meta("player_id")) == str(tile.get_meta("participant_id")) \
			and popup.find_child("TalkPlayerPopupNumber", true, false).text == str(number) \
			and popup.find_child("TalkPlayerPopupTiles", true, false).get_child_count() >= 2 \
			and popup.find_child("TalkPlayerFullSheet", true, false) != null: windows += 1
		director.view.close_player_window()
		await process_frame
	check(windows == 23, "each player tile opens his own window (%d/23)" % windows)
	check(host.sent.is_empty(), "a player window sends no command")
	# Onglet Joueurs : un clic vise, un second clic retire.
	director.view._set_audience("players")
	for number in range(1, 24):
		var tile: Button = director.view.find_child("Participant_%d" % number, true, false)
		if tile != null: tile.pressed.emit()
	check(director.view.selected_ids.size() == 23 and director.view.find_children("ParticipantTargeted", "", true, false).size() == 23, "each player tile is targeted with a check in the Joueurs tab")
	for number in range(1, 24):
		var tile: Button = director.view.find_child("Participant_%d" % number, true, false)
		if tile != null: tile.pressed.emit()
	check(director.view.selected_ids.is_empty() and director.view.find_child("TalkPlayerPopup", true, false) == null, "a second click removes the target without opening a window")
	director.view._set_audience("group")
	var original := JSON.stringify(host.model)
	director.view._set_audience("players")
	var locked := true
	for card in director.view.options_grid.get_children():
		if not card.disabled: locked = false
	check(locked, "players audience without a chosen player keeps the declarations locked")
	director.view._select_choice(options[1])
	check(host.sent.is_empty(), "a declaration cannot be pronounced to nobody")
	director.view._toggle_player(participants[0].id)
	await settle()
	Causerie.page(self, director.view, host.size, "joueurs visés")
	check(host.sent.is_empty() and JSON.stringify(host.model) == original, "recipient selection remains local")
	director.view._select_choice(options[1])
	check(host.sent.size() == 1 and host.sent[0][0] == "match_talk_decide", "clicking a declaration pronounces it without confirmation")
	check(director.view.find_child("TalkPronounce", true, false) == null, "no separate Prononcer confirmation button")
	check(host.sent[0][1].playerIds == [participants[0].id] and not host.sent[0][1].has("tone"), "real selected id and no caller-supplied tone")
	# Chaque tuile de ton prononce sa propre phrase.
	for i in 6:
		var tone_tile: Button = director.view.find_child("TalkChoice_" + str(options[i].tone), true, false)
		if tone_tile != null: tone_tile.pressed.emit()
	var spoken: Array = host.sent.slice(1).map(func(row: Array) -> String: return str(row[1].get("choiceId", "")))
	check(spoken == options.map(func(o: Dictionary) -> String: return str(o.id)), "each tone tile pronounces its own declaration " + str(spoken))
	for resolution in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2560,1440)]:
		await taille(resolution)
		for card in director.view.options_grid.get_children():
			check(Rect2(Vector2.ZERO, host.size).encloses(card.get_global_rect()), "choice fits " + str(resolution))
			var phrase: Label = card.find_child("TalkChoiceText", true, false)
			check(phrase != null and phrase.get_visible_line_count() == phrase.get_line_count() and card.get_global_rect().grow(1).encloses(phrase.get_global_rect()), "tone card sentence is never cut at " + str(resolution))
			check(is_equal_approx(card.size.y, director.view.options_grid.get_child(0).size.y), "six tone cards share one height at " + str(resolution))
	# Touches 1 à 6 : le ton du même rang.
	var envois := host.sent.size()
	var touche := InputEventKey.new()
	touche.physical_keycode = KEY_3
	touche.pressed = true
	root.push_input(touche)
	await process_frame
	check(host.sent.size() == envois + 1 and str(host.sent.back()[1].get("choiceId", "")) == str(options[2].id), "key 3 pronounces the third tone")
	host.waiting = true; director._refresh_controls()
	check(director.view.options_grid.get_child(0).disabled, "pending response disables duplicate command")
	host.waiting = false
	root.size = Vector2i(1280,720)
	# Réactions visibles (match-talks.cjs) : libellé de l'état, couleur selon le sens (delta).
	var states := [["galvanise","Galvanisé",1,2.1],["indifferent","Indifférent",0,0.1],["vexe","Vexé",-1,-1.8]]
	var reactions: Array = []
	for k in participants.size():
		var state: Array = states[k % 3]
		reactions.append({"id":participants[k].id,"score":state[3],"etat":state[0],"label":state[1],"delta":state[2]})
	scene.decision = {"choiceId":"test:choice:3","text":"Message prononcé","tone":"furious","toneLabel":"Furieux","intent":"focus","audience":"group","playerIds":participants.map(func(p: Dictionary): return p.id),"reactions":reactions,"moraleBefore":60,"moraleAfter":61,"moraleDelta":1,"par":"manager"}
	director.sync(); await settle()
	await photographier("apres-1280x720")
	await taille(Vector2i(1920,1080)); await photographier("apres-1920x1080")
	await taille(Vector2i(1280,720))
	# Après la parole : chaque visage porte le symbole et la couleur de sa réaction, le mot est sous le compteur.
	var portees: int = Causerie.reactions_portees(director.view, scene.decision)
	check(portees == 23, "each player carries his reaction symbol and colour (%d/23)" % portees)
	var teintes := {}
	for card: Node in Causerie.joueurs(director.view): teintes[(card.get_meta("teinte", Color.BLACK) as Color).to_html()] = true
	check(teintes.size() == 3 and not teintes.has(Color.BLACK.to_html()), "three reactions, three colours")
	for resolution in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2560,1440)]:
		await taille(resolution)
		Causerie.page(self, director.view, host.size, "après la parole")
	await taille(Vector2i(1280,720))
	var go_on: Button = director.view.find_child("TalkContinue", true, false)
	check(go_on != null and go_on.custom_minimum_size.y >= 70 and go_on.get_theme_font_size("font_size") >= 24, "Continuer is a large primary button after the talk")
	if go_on != null: check(Rect2(Vector2.ZERO, host.size).encloses(go_on.get_global_rect()), "Continuer stays on screen at 720p")
	var decision_title: Label = director.view.find_child("TalkDecisionTone", true, false)
	check(decision_title != null and decision_title.text.contains("Furieux"), "decision recalls the tone")
	var morale_label: Label = director.view.find_child("TalkDecisionMorale", true, false)
	check(morale_label != null and morale_label.text == "Moral du groupe +1", "decision shows the group morale change")
	var summary: Node = director.view.find_child("TalkDecisionReactions", true, false)
	check(summary != null and summary.get_child_count() == 3, "decision sums up the visible reactions")
	for role: Label in director.view.find_children("ParticipantPosition", "Label", true, false):
		var card: Control = card_of(role)
		check(Rect2(Vector2.ZERO, host.size).encloses(card.get_global_rect()), "reaction player card stays on screen at 720p")
		for detail: Control in role.get_parent().get_children():
			check(card.get_global_rect().encloses(detail.get_global_rect()), "name, position and reaction fit the same player card at 720p " + str(detail.name) + " " + str(detail.get_global_rect()) + " in " + str(card.get_global_rect()))
	# Les sept sortes de réactions à la fois : les mots restent entiers.
	var sept := [["galvanise","Galvanisé",1],["motive","Motivé",1],["serein","Serein",0],["indifferent","Indifférent",0],["relache","Relâché",-1],["tendu","Tendu",-1],["vexe","Vexé",-1]]
	for k in reactions.size():
		reactions[k] = {"id":participants[k].id,"score":0.0,"etat":sept[k % 7][0],"label":sept[k % 7][1],"delta":sept[k % 7][2]}
	scene.decision.text = "Message aux sept réactions"
	director.sync(); await settle()
	for resolution in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2560,1440)]:
		await taille(resolution)
		Causerie.compteurs_entiers(self, director.view, 7, "sept réactions " + str(resolution))
		Causerie.page(self, director.view, host.size, "sept réactions")
		await photographier("sept-%dx%d" % [resolution.x, resolution.y])
	await taille(Vector2i(1280,720))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	await settle()
	host.model.erase("live")
	host.model.clubLife.matchTalks.scene = null
	check(not director.sync(), "empty context closes")
	check(host.root_content.visible and host.coach.visible, "shell restored")
	director.open_training(); await settle()
	check(director.kind == "training", "training observer is local")
	for mode in ["repos", "intense"]:
		host.model.meta.training = mode
		director.sync()
		director.view.maintained = true
		director.view._perform_training()
		check(host.sent.back()[0] == "train" and host.sent.back()[1].mode == mode, "Maintaining preserves actual training mode " + mode)
	host.model.meta.trained = true
	director.sync(); await settle()
	# Les visages, le suivi médical et les filtres (fiche, navigation, filtre local) ne décident rien : seules les actions comptent.
	var train_buttons := director.view.find_children("*", "Button", true, false).filter(func(b: Node) -> bool:
		var parent := str(b.get_parent().name)
		return not str(b.name).begins_with("ObserveToken_") and str(b.name) != "ObserveMedical" and not parent.begins_with("TrainingRoomFilter_"))
	check(train_buttons.size() == 1, "completed training is read only with only return action")
	var command_count := host.sent.size()
	director.view._perform_training()
	check(host.sent.size() == command_count, "completed training emits no second command")
	director.close_training()
	check(not director.active(), "training closes")
	host.coach.hide()
	director.open_training(); director.close_training()
	check(not host.coach.visible, "closing restores prior hidden coach preference")
	root.size = Vector2i(1280,720)
	host.model.clubLife.sceneInvitations.active = {"id":"test:invitation", "kind":"private_player", "participantId":participants[0].id, "available":true, "title":"Un entretien", "reason":"Une invitation réelle projetée par le domaine.", "options":options}
	director.sync(); await settle()
	check(director.kind == "conversation", "typed invitation opens office")
	# Entretien à la charte (accord de Léo via le directeur, 30/11) : un clic sur une réponse l'envoie, plus de
	# « Confirmer » ; six réponses du serveur, le nom du joueur (fiche) et deux sorties neutres.
	var buttons := director.view.find_children("*", "Button", true, false)
	check(buttons.size() == 9, "server invitation choices, the name link and two explicit exits")
	check(director.view.find_children("ConversationChoice_*", "Button", true, false).size() == options.size(), "one card per server answer")
	for button in buttons:
		check(not button.text.contains("CONFIRMER"), "no confirmation button in the interview")
		if button.text == "REVENIR AU COURRIER" or button.name.begins_with("ConversationChoice_"):
			check(Rect2(Vector2.ZERO,host.size).encloses(button.get_global_rect()), "office action visible at 720p")
			check(button.get_global_rect().size.y >= 24, "office target at least 24 px at 720p")
	var mots: Array = director.view.find_children("ConversationChoiceApproach", "", true, false).map(func(p: Node) -> String: return (p.find_child("PillText", true, false) as Label).text)
	var distincts := {}
	for mot: String in mots: distincts[mot] = true
	check(mots.size() == options.size() and distincts.size() == mots.size(), "one distinct approach word per answer " + str(mots))
	var panneau: Control = director.view.find_child("ConversationPanel", true, false)
	check(panneau != null and panneau.get_parent().get_parent().get_global_rect().size.x <= host.size.x * 0.42, "interview panel leaves the room visible at 720p")
	await photographier("entretien-1280x720")
	await taille(Vector2i(1920,1080)); await photographier("entretien-1920x1080")
	await taille(Vector2i(2560,1440)); await photographier("entretien-2560x1440")
	panneau = director.view.find_child("ConversationPanel", true, false)
	check(panneau != null and panneau.get_parent().get_parent().get_global_rect().size.x <= host.size.x * 0.42, "interview panel leaves the room visible at 1440p")
	await taille(Vector2i(1280,720))
	buttons = director.view.find_children("*", "Button", true, false)
	var gold := buttons.filter(func(b: Button) -> bool: return (b.get_theme_stylebox("normal") as StyleBoxFlat) != null and (b.get_theme_stylebox("normal") as StyleBoxFlat).bg_color.is_equal_approx(Charte.DORE))
	check(gold.is_empty(), "no gold action before the answer")
	var sent_before := host.sent.size()
	var first_card: Button = director.view.find_child("ConversationChoice_" + str(options[2].id).validate_node_name(), true, false)
	if first_card != null: first_card.pressed.emit()
	check(host.sent.size() == sent_before + 1 and host.sent.back()[0] == "scene_invitation_reply" and host.sent.back()[1].choiceId == options[2].id, "one click on an answer sends it without confirmation")
	# Nom cliquable (fiche posée sur la scène : vérifiée sur la vraie carrière, contextual-flow) et son (i).
	var name_link: Button = director.view.find_child("ConversationPersonName", true, false)
	check(name_link != null and name_link.find_child("CarteJoueurInfo_*", true, false) != null, "the player's name is a link with its (i) card")
	host.model.clubLife.sceneInvitations.active = {"id":"test:invitation", "kind":"private_player", "participantId":participants[0].id, "available":true, "title":"Un entretien", "reason":"Une invitation réelle projetée par le domaine.", "options":options, "decision":{"choiceId":options[2].id, "nextStep":"relationships", "summary":"Entretien enregistré."}}
	director.sync(); await settle()
	await photographier("entretien-recu-1280x720")
	var after: Array = director.view.find_children("*", "Button", true, false)
	var gold_after := after.filter(func(b: Button) -> bool: return (b.get_theme_stylebox("normal") as StyleBoxFlat) != null and (b.get_theme_stylebox("normal") as StyleBoxFlat).bg_color.is_equal_approx(Charte.DORE))
	check(gold_after.size() == 1 and gold_after[0].name == "ConversationContinue", "after the answer, the exit is the single gold action")
	if not gold_after.is_empty(): check(Rect2(Vector2.ZERO,host.size).encloses(gold_after[0].get_global_rect()), "office exit visible at 720p")
	host.last_error = "Refus explicite du moteur"
	await settle()
	check(director.error_label.visible and director.error_label.get_parent().visible and director.error_label.text == host.last_error, "server errors remain visible in immersion")
	host.free()
	await settle()
	print("CONTEXTUAL_UI_CHECKS checks=",checks," failures=",failures)
	quit(0 if failures == 0 else 1)
