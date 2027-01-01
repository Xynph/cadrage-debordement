extends Node

# Fixed, in-process reception of the exact shipped app; no external UI inputs.
# It refuses existing data and only runs with an explicit disposable profile.
const Amicaux = preload("res://ui/amicaux.gd")
const ActionObligatoire = preload("res://ui/action_obligatoire.gd")
const TransfertKit = preload("res://ui/immersive08/transfert_kit.gd")
const NegoDonnant = preload("res://ui/immersive08/nego_donnant.gd")
const SeanceEte = preload("res://ui/seance_ete.gd")

var app:Control
var auto_start := true
var failures:Array[String]=[]
var checks:=0
var captures:=""
var engine_pid:=-1
var coach_reception: Dictionary = {}
var coach_voice_events := {"starts":0,"ends":0}
var coach_voice_observing := false
var coach_speech_instance := 0
var layout_reception: Array[Dictionary] = []
var systems_reception: Dictionary = {}
var file_reception: Dictionary = {}
var native06_reception: Dictionary = {}
var world_reception: Dictionary = {}
var press_choices: Array[Dictionary] = []
var press_literals: Array[Dictionary] = []
var journey := {"day_advances":0,"matches_started":0,"matches_finished":0,"weeks_closed":0,"meeting_commands":0,"interseason_reached":false,"season_two_reached":false}

# Explicit test setup only: this never runs from the production bridge. The
# portable QA and external GD suites share the same public-command sequence.
static func settle_club_meetings(application: Control, tree: SceneTree, verify: Callable, stop_before_kind: String = "") -> bool:
	application.timer.stop()
	for count in 85:
		var value: Variant = application.model.get("clubLife", {}).get("clubMeetings", {}).get("scene")
		if not value is Dictionary: return true
		var scene: Dictionary = value
		if scene.get("kind") == stop_before_kind: return true
		var command := ""
		var payload: Dictionary = {}
		if not scene.get("completed", false):
			if scene.get("kind") == "press":
				var press: Dictionary = application.model.get("clubLife", {}).get("press", {})
				var questions: Array = press.get("conference", {}).get("questions", [])
				verify.call(press.get("conference", {}).get("available", false) and not questions.is_empty(), "Préparation de base : vraies questions de presse disponibles")
				if questions.is_empty(): return false
				var answers: Array = []
				for question: Dictionary in questions:
					var offered: Array = question.get("answers", []).duplicate()
					if offered.is_empty(): verify.call(false, "Question réelle sans réponse autorisée"); return false
					offered.sort_custom(func(a: Dictionary, b: Dictionary):
						var left := _club_answer_impact(a)
						var right := _club_answer_impact(b)
						return str(a.id) < str(b.id) if left == right else left < right)
					answers.append({"questionId":question.id,"answerId":offered[0].id})
				command = "press_conference"
				payload = {"context":press.context,"answers":answers}
				if press.conference.get("invitationId") is String: payload.invitationId = press.conference.invitationId
			elif scene.get("ackAllowed", false):
				command = "club_meeting_ack"
				payload = {"meetingId":scene.id}
			else:
				var medical: Dictionary = application.model.get("clubLife", {}).get("clubSupport", {}).get("medical", {})
				var player: Dictionary = {}
				for candidate: Dictionary in medical.get("players", []):
					if candidate.get("id") == scene.get("playerId"): player = candidate; break
				var protocol: Dictionary = {}
				for candidate: Dictionary in medical.get("protocols", []):
					if candidate.get("key") == player.get("protocol"): protocol = candidate; break
				var allowed: bool = scene.get("kind") == "medical" and medical.get("available", false) and player.get("injury", 0) > 0 and not protocol.is_empty()
				verify.call(allowed, "Préparation de base : conserver le protocole médical réellement projeté")
				if not allowed: return false
				command = "medical_protocol"
				payload = {"context":scene.context,"id":player.id,"protocol":protocol.key}
			if not await _club_meeting_command(application, tree, verify, command, payload): return false
		var completed: Variant = application.model.get("clubLife", {}).get("clubMeetings", {}).get("scene")
		var same_completed: bool = completed is Dictionary and completed.get("id") == scene.id and completed.get("completed", false)
		verify.call(same_completed, "La décision réelle termine le même rendez-vous avant Continuer")
		if not same_completed: return false
		if not await _club_meeting_command(application, tree, verify, "club_meeting_continue", {"meetingId":completed.id}): return false
	verify.call(false, "La file bornée des rendez-vous doit se terminer")
	return false

static func continue_match_phase(application: Control, tree: SceneTree, verify: Callable, expected: String) -> bool:
	var value: Variant = application.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
	if not value is Dictionary: return true
	var valid: bool = value.get("phase") == expected and value.get("options", []).size() == 6
	verify.call(valid, "Phase réelle de causerie avant la préparation du direct : " + expected)
	if not valid: return false
	return await _club_meeting_command(application, tree, verify, "match_talk_continue", {"key":value.key,"phase":value.phase,"skip":true})

static func _club_answer_impact(answer: Dictionary) -> float:
	var cost := 0.0
	for value: Variant in answer.get("effects", {}).values():
		if (value is int or value is float) and is_finite(float(value)): cost += absf(float(value))
	return cost

static func _club_meeting_command(application: Control, tree: SceneTree, verify: Callable, command: String, payload: Dictionary) -> bool:
	var accepted: bool = application._command(command, payload)
	verify.call(accepted, "Préparation explicite du rendez-vous : " + command)
	if not accepted: return false
	var deadline := Time.get_ticks_msec() + 30000
	while application.waiting and Time.get_ticks_msec() < deadline: await tree.process_frame
	application.timer.stop()
	var ok: bool = not application.waiting and application.bridge.last_response_ok
	verify.call(ok, "Réponse réelle du rendez-vous : " + command + " · " + str(application.last_error))
	return ok

func _ready() -> void:
	if not auto_start: return
	# La réception couvre aussi le match 3D (caméras, qualité), coupé dans le jeu : rallumé pour elle seule (match_3d.gd).
	OS.set_environment("CD_MATCH_3D", "1")
	# Recette écrite avant la règle du courrier (ui/regle_courrier.gd) : elle avance sans ouvrir ses lettres.
	OS.set_environment("CD_HARNAIS_COURRIER_LU", "1")
	_observe_coach_voice()
	call_deferred("_run")

func _observe_coach_voice() -> void:
	if coach_voice_observing or not is_instance_valid(app) or not is_instance_valid(app.coach) or not is_instance_valid(app.coach.speech): return
	coach_voice_observing = true
	coach_speech_instance = app.coach.speech.get_instance_id()
	app.coach.speech.started.connect(func(_id: int): coach_voice_events.starts += 1)
	app.coach.speech.ended.connect(func(_id: int): coach_voice_events.ends += 1)

func _check(value:bool,message:String) -> void:
	checks+=1
	if value and message.begins_with("Préparation explicite du rendez-vous : "): journey.meeting_commands += 1
	if not value:
		failures.append(message)
		printerr("FAIL: ",message)

func _settle() -> void:
	for i in 5:await get_tree().process_frame

# Comme un joueur devant « Mesure de ta machine… » : rien n'est cliqué tant qu'une commande moteur est en cours.
func _settle_idle(limit_ms: int = 60000) -> void:
	await _settle()
	var deadline := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < deadline: await get_tree().process_frame
	await _settle()

func _resolutions(historical: Array) -> Array:
	var requested := OS.get_environment("QA_RESOLUTION")
	if requested.is_empty(): return historical
	var dimensions := requested.to_lower().replace("×", "x").split("x")
	if dimensions.size() == 2 and dimensions[0].is_valid_int() and dimensions[1].is_valid_int() and int(dimensions[0]) > 0 and int(dimensions[1]) > 0:
		return [Vector2i(int(dimensions[0]), int(dimensions[1]))]
	_check(false, "QA_RESOLUTION must specify positive widthxheight")
	return historical

func _resize_window(resolution: Vector2i) -> void:
	var window := get_tree().root
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var deadline := Time.get_ticks_msec() + 2000
	if DisplayServer.get_name() != "headless":
		while DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED and Time.get_ticks_msec() < deadline:
			await get_tree().process_frame
		_check(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED, "Windowed mode settled before resizing")
	await _settle()
	window.size = resolution
	DisplayServer.window_set_size(resolution)
	var expected := resolution
	deadline = Time.get_ticks_msec() + 2000
	while (window.size != resolution or window.content_scale_size != expected) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	_check(window.size == resolution and window.content_scale_size == expected, "Actual window and adaptive reference settled: " + str(resolution))
	# The production controller debounces its container/focus update by 80 ms.
	await get_tree().create_timer(.15).timeout
	await _settle()

func _display_reception() -> void:
	if DisplayServer.get_name() != "Windows":
		print("SKIP physical fullscreen/windowed reception: ",DisplayServer.get_name())
		return
	_check(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN,"Windows starts in standard fullscreen before any resize")
	await _capture("accueil-plein-ecran")
	app.preferences_window()
	await _settle()
	var dialog: AcceptDialog = app.find_child("PreferencesDialog",true,false)
	var tabs: TabContainer = dialog.find_child("PreferencesTabs",true,false)
	_check(tabs != null and tabs.get_tab_count() == 4,"Bundled preferences contain all four sections")
	if tabs != null: tabs.current_tab = 2
	await _settle()
	var windowed: Button = dialog.find_child("PreferencesWindowed",true,false)
	var fullscreen: Button = dialog.find_child("PreferencesFullscreen",true,false)
	_check(windowed != null and fullscreen != null,"Actual preferences expose both display modes")
	if windowed != null and fullscreen != null:
		for button in [windowed,fullscreen]:
			button.grab_focus()
			for down in [true,false]:
				var event := InputEventKey.new(); event.keycode = KEY_ENTER; event.pressed = down
				Input.parse_input_event(event)
				await get_tree().process_frame
			await get_tree().create_timer(.2).timeout
			await _settle()
			var expected := DisplayServer.WINDOW_MODE_MAXIMIZED if button == windowed else DisplayServer.WINDOW_MODE_FULLSCREEN
			_check(DisplayServer.window_get_mode() == expected,"Actual keyboard display action switches mode: " + str(button.name))
			if button == windowed:
				var usable := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
				var actual := DisplayServer.window_get_size()
				_check(actual.x >= usable.size.x - 32 and actual.y >= usable.size.y - 80,"Maximized window fills the usable screen")
			_check(button.has_focus(),"Display action retains keyboard focus: " + str(button.name))
			_check(button.is_visible_in_tree() and button.get_global_rect().end.y <= dialog.size.y,"Display action remains visible: " + str(button.name))
			await _capture("parametres-fenetre" if button == windowed else "parametres-plein-ecran")
	_dismiss()
	await _settle()

## 120 s : même garde que le moteur du jeu (native/engine/worker.cjs), une journée lente n'est pas une panne.
func _wait(limit_ms:int=120000) -> bool:
	var deadline:=Time.get_ticks_msec()+limit_ms
	var started := Time.get_ticks_msec()
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec()<deadline:await get_tree().process_frame
	# Diagnostic de la recette : la commande en attente et la durée observée accompagnent tout dépassement.
	if app.waiting or app.model.is_empty():
		printerr("QA engine response over ", limit_ms, " ms: ", app.last_command, " (", Time.get_ticks_msec() - started, " ms, waiting=", app.waiting, ")")
	_check(not app.waiting and not app.model.is_empty(),"Engine response is bounded")
	return not app.waiting and not app.model.is_empty()

func _ask(command:String,payload:Dictionary={},allow_refusal:bool=false) -> bool:
	if command in ["advance_day","begin_match","finish_round","next_season"] and not await _publish_press_invitation():
		return false
	# Une commande retenue par l'interface (action obligatoire, courrier, décision en cours) n'a rien envoyé : c'est un
	# échec, la réponse précédente du moteur ne dit rien d'elle.
	var sent: bool = app._command(command,payload)
	if sent: await _wait()
	var success:bool=sent and app.bridge.last_response_ok
	if success and command == "begin_match" and app.model.get("live") is Dictionary: journey.matches_started += 1
	if success and command == "delegate" and app.model.get("live") is Dictionary and app.model.live.get("finished", false): journey.matches_finished += 1
	if not allow_refusal:_check(success,command+" succeeds: "+app.last_error+("" if sent else " (non envoyée par l'interface)"))
	return success

func _dismiss() -> void:
	for child in app.get_children():
		if child is AcceptDialog and child!=app.file_dialog:
			child.hide()
			child.queue_free()

func _confirm() -> void:
	for child in app.get_children():
		if child is ConfirmationDialog and child.visible:
			child.confirmed.emit()
			return
	_check(false,"Expected confirmation is visible")

func _press(text:String) -> void:
	var director: Node = app.contextual_director
	var scope: Node = director.view if director.active() else app.root_content
	for item in scope.find_children("*","Button",true,false):
		if item is Button and item.text==text and item.is_visible_in_tree():
			_check(not item.disabled,"Control enabled: "+text)
			if not item.disabled:item.pressed.emit()
			return
	_check(false,"Control exists: "+text)

func _press_named(control_name: String, parent: Node = null) -> bool:
	var scope: Node = parent if parent != null else app.root_content
	var button := scope.find_child(control_name,true,false) as Button
	var available := button != null and button.is_visible_in_tree() and not button.disabled
	_check(available,"Visible action: " + control_name)
	if available: button.pressed.emit()
	return available

func _open_press_mail(id: String) -> bool:
	app._show_press_inbox()
	await _settle()
	_check(app.root_content.find_child("InboxOpenPressInvitation", true, false) == null, "Conference action requires opening its mail")
	var mail: Button
	for button: Button in app.root_content.find_children("*", "Button", true, false):
		if button.get_meta("message_id", "") == id:
			mail = button
			break
	_check(mail != null and mail.is_visible_in_tree() and not mail.disabled, "Visible persisted press mail: " + id)
	if mail == null or not mail.is_visible_in_tree() or mail.disabled: return false
	mail.pressed.emit()
	await _settle()
	if not _press_named("InboxOpenPressInvitation"): return false
	await _settle()
	return true

func _publish_press_invitation(restore_route: bool = true, minimize_impact: bool = false) -> bool:
	var conference: Dictionary = app.model.get("clubLife", {}).get("press", {}).get("conference", {})
	if not conference.get("required", false): return true
	var prior_route: String = app.route
	if not await _open_press_mail(str(conference.invitationId)): return false
	var director: Node = app.contextual_director
	var immersive: bool = director.active() and director.kind == "press"
	var scope: Node = director.view if immersive else app.root_content
	var expected: Array[Dictionary] = []
	var context: Dictionary = app.model.clubLife.press.context.duplicate(true)
	for index: int in conference.questions.size():
		# Salle de presse rapide : un clic sur une réponse affiche de lui-même la question suivante.
		if immersive and index > 0: await _settle()
		var question: Dictionary = conference.questions[index]
		var chosen: Dictionary = {}
		if minimize_impact:
			var offered: Array = question.answers.duplicate()
			offered.sort_custom(func(a: Dictionary, b: Dictionary):
				var left := _club_answer_impact(a)
				var right := _club_answer_impact(b)
				return str(a.id) < str(b.id) if left == right else left < right)
			if not offered.is_empty(): chosen = offered[0]
		else:
			for answer: Dictionary in question.answers:
				if answer.id == "r4": chosen = answer
		_check(not chosen.is_empty(), "The exact offered response is present before selection")
		if chosen.is_empty(): return false
		var journalist: Dictionary = question.journalist
		expected.append({"id":question.id,"season":context.season,"week":context.week,"club":context.club,"answerId":chosen.id,"questionText":question.question,"answerText":chosen.text,"journalist":{"id":journalist.id,"name":journalist.name,"outlet":journalist.outlet}})
		if not _press_named("PressAnswer_" + str(question.id) + "_" + str(chosen.id), scope): return false
	# Salle de presse : la dernière réponse publie d'elle-même (aucun bouton Publier, choix de Léo du 23/11/2026).
	if not immersive and not _press_named("PressSubmit", scope): return false
	await _wait()
	var success: bool = app.bridge.last_response_ok and not app.model.clubLife.press.conference.required
	if success:
		for selected: Dictionary in expected:
			var archived := _find_literal(app.model.clubLife.press.history, selected)
			_check(archived == selected, "Published question, response and journalist are archived verbatim")
			press_choices.append(selected)
	if success and immersive:
		if not _press_named("PressReturn", scope): return false
		await _wait()
		success = app.bridge.last_response_ok
	_check(success, "Publishing and leaving the conference releases the press appointment" + ("" if success else " · " + str(app.last_error) + " · ok=" + str(app.bridge.last_response_ok) + " requis=" + str(app.model.clubLife.press.conference.get("required")) + " scene=" + JSON.stringify(app.model.get("clubLife",{}).get("clubMeetings",{}).get("scene")) + " route=" + app.route + " immersif=" + str(immersive)))
	if restore_route: app._navigate(prior_route)
	return success

static func _literal(row: Dictionary) -> Dictionary:
	var projected := {}
	for key: String in ["id","season","week","club","answerId","questionText","answerText","journalist"]:
		projected[key] = row.get(key)
	return projected

static func _find_literal(history: Array, selected: Dictionary) -> Dictionary:
	for row: Dictionary in history:
		if row.get("id") == selected.id and row.get("season") == selected.season and row.get("week") == selected.week and row.get("club") == selected.club: return _literal(row)
	return {}

func _settle_required_meetings() -> bool:
	# The integrated EXE receipt enters each mandatory press meeting through its
	# real reception mail. The shared static fixture helper remains unchanged.
	for count in 85:
		if not await settle_club_meetings(app, get_tree(), _check, "press"): return false
		var value: Variant = app.model.get("clubLife", {}).get("clubMeetings", {}).get("scene")
		if not value is Dictionary: return true
		if value.get("completed", false):
			if not await _club_meeting_command(app, get_tree(), _check, "club_meeting_continue", {"meetingId":value.id}): return false
		elif not await _publish_press_invitation(true, true): return false
	_check(false, "Integrated mandatory press meetings finish within the bounded queue")
	return false

func _durable_press_literals() -> void:
	var profile := str(app.model.get("meta",{}).get("dataDir","")).path_join("donnees.json")
	var stored: Variant = JSON.parse_string(FileAccess.get_file_as_string(profile))
	if not stored is Dictionary: _check(false, "Durable press profile exists"); return
	var state: Variant = JSON.parse_string(stored.get("store",{}).get("bdt-v1",""))
	if not state is Dictionary: _check(false, "Durable press career exists"); return
	var history: Array = state.get("pressConference",{}).get("history",[])
	for selected: Dictionary in press_choices:
		var archived := _find_literal(history, selected)
		# Older branches imported during QA can legitimately drop later exchanges.
		# Every surviving exchange must retain the exact offered words.
		if not archived.is_empty():
			_check(archived == selected, "Durable selected press statement remains literal")
			press_literals.append({"expected":selected,"archived":archived})
	_check(press_literals.size() >= 2, "At least two selected literal statements survive in the final saved career")

func _keyboard_focus() -> void:
	var buttons:Array=app.root_content.find_children("*","Button",true,false)
	for button in buttons:
		if button is Button and button.is_visible_in_tree() and not button.disabled:
			button.grab_focus()
			_check(button.has_focus(),"Keyboard focus reaches visible action")
			var next:Control=button.find_next_valid_focus()
			_check(next!=null and next.is_visible_in_tree(),"Keyboard traversal has next visible control")
			if next!=null:next.grab_focus()
			return
	_check(false,"Keyboard accessible action exists")

func _capture(name:String) -> void:
	await _settle()
	# Compare canvas units with the real viewport, including the native1440p
	# reference; never infer its dimensions from a former stretch reference.
	var logical:Vector2=get_tree().root.get_visible_rect().size
	var end:Vector2=app.root_content.get_global_transform_with_canvas()*app.root_content.size
	layout_reception.append({"capture":name,"viewport":[logical.x,logical.y],"window":[DisplayServer.window_get_size().x,DisplayServer.window_get_size().y],"root_end":[end.x,end.y]})
	_check(end.x<=logical.x+1 and end.y<=logical.y+1,"Root fits client: "+name)
	if is_instance_valid(app.body) and app.route not in ["Accueil","Création"]:
		# The page content may extend vertically inside CareerWorkspace. Check
		# its visible viewport, while still refusing horizontal content clipping.
		var workspace: Control = app.body_scroll if is_instance_valid(app.body_scroll) else app.body
		end=workspace.get_global_transform_with_canvas()*workspace.size
		_check(end.x<=logical.x+1 and end.y<=logical.y+1,"Page fits client: "+name+" "+str(end))
		_check(app.body.size.x<=workspace.size.x+1,"Page content fits workspace width: "+name)
	for dialog in app.get_children():
		if not dialog is AcceptDialog or not dialog.visible:continue
		var client:Vector2=get_tree().root.get_visible_rect().size
		_check(Vector2(dialog.size).x<=client.x and Vector2(dialog.size).y<=client.y,"Dialog fits client: "+name)
		var ok:Button=dialog.get_ok_button()
		_check(ok.is_visible_in_tree() and ok.get_global_rect().end.y<=dialog.size.y,"Dialog confirmation is visible: "+name)
		if dialog is ConfirmationDialog:
			var cancel:Button=dialog.get_cancel_button()
			_check(cancel.is_visible_in_tree() and cancel.get_global_rect().end.y<=dialog.size.y,"Dialog cancel is visible: "+name)
	if captures.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	var image:=get_tree().root.get_texture().get_image()
	_check(image.get_size()==DisplayServer.window_get_size(),"Native capture dimensions "+name)
	_check(image.save_png(captures.path_join(name+".png"))==OK,"Capture saved "+name)

func _coverage() -> void:
	if not await _settle_required_meetings(): return
	await _ask("auto_lineup")
	if app.model.get("selection",{}).get("valid",true):return
	# This real paid action repairs injuries and qualified bench shortages.
	await _ask("promote_cover",{"confirmed":true})
	if not await _settle_required_meetings(): return
	_dismiss()
	# Accord du directeur, 04/12 : depuis #1521 le manager fait sa feuille ; les renforts signés, il la recompose (auto_lineup).
	await _ask("auto_lineup")
	_check(app.model.get("selection",{}).get("valid",false),"Native promotions restore legal selection")

func _coach_reception() -> void:
	_check(is_instance_valid(app.coach), "Shipped executable contains the native coach")
	if not is_instance_valid(app.coach): return
	app._navigate("Bureau")
	await _ask("export")
	var before: String = app.model.meta.exportText
	var profile: String = str(app.model.meta.dataDir).path_join("donnees.json")
	var disk_before := FileAccess.get_sha256(profile)
	var requests: Array[String] = []
	_observe_coach_voice()
	var events := coach_voice_events
	app.coach.speech.requested.connect(func(text: String): requests.append(text))
	var help := app.coach.find_child("GuideHelp", true, false) as Button
	_check(help != null and not help.disabled, "Coach help is available from its usual button")
	if help != null: help.pressed.emit()
	await _settle()
	_check(app.coach.expanded, "Coach opens from the actual app")
	var portrait: TextureRect = app.coach.portrait
	_check(app.root_content.offset_bottom == 0 and app.coach.mouse_filter == Control.MOUSE_FILTER_IGNORE
		and app.coach.size.x <= 700.0, "Coach floats without reserving or intercepting the workspace")
	_check(portrait.texture is AtlasTexture and portrait.texture.atlas != null, "Guide portrait is loaded")
	await _capture("coach-developpe")
	# Décision de Léo, 19/12/2026 : Gabi parle par défaut ; le joueur peut couper sa voix dans Paramètres.
	_check(app.user_preferences.data.get("gabi_voice", true) == true and app.coach.speech.has_complete_recordings(), "Gabi's voice is active by default with its complete recordings")
	var options := app.coach.find_child("GuideOptions", true, false) as Button
	_check(options != null, "Visual guide settings are available")
	if options != null: options.pressed.emit()
	await _settle()
	var mute_control := app.coach.find_child("GuideMute", true, false) as Control
	_check(mute_control != null and mute_control.is_visible_in_tree(), "Voice mute option is available by default")
	# Le joueur coupe la voix dans Paramètres : plus aucun clip ni voix système ne démarre.
	_check(app.user_preferences.set_value("gabi_voice", false) and app.coach.speech.muted, "Cutting Gabi's voice in settings mutes the guide")
	app.coach.replay()
	await _settle()
	_check(app.coach.speech.muted and not app.coach.speech.speaking and requests.is_empty() and events.starts == 0 and events.ends == 0, "No clip or system fallback starts when speech is requested with the voice cut")
	app.coach.close()
	await _ask("export")
	_check(app.model.meta.exportText == before and FileAccess.get_sha256(profile) == disk_before, "Coach leaves the actual career and its disk unchanged")
	coach_reception = {"voice_available":app.coach.speech.has_complete_recordings(),"voice_status":"cut by the player","voice_muted":app.coach.speech.muted,"starts":events.starts,"ends":events.ends,"player_present":is_instance_valid(app.coach.speech.player),"separate_profile":FileAccess.file_exists(str(app.model.meta.dataDir).path_join("guide.json"))}
	await _capture("coach-integre")

func _run() -> void:
	if OS.get_environment("CD_GODOT_DATA_DIR").is_empty():get_tree().quit(2);return
	captures=OS.get_environment("CD_GODOT_QA_CAPTURES")
	if not captures.is_empty():DirAccess.make_dir_recursive_absolute(captures)
	if not await _wait():await _finish();return
	engine_pid=app.bridge.child_pid
	app.timer.stop()
	var data_dir:String=app.model.get("meta",{}).get("dataDir",OS.get_environment("CD_GODOT_DATA_DIR"))
	if FileAccess.file_exists(data_dir.path_join("donnees.json")):
		printerr("Reception requires a fresh empty profile; existing career was not modified.")
		app.bridge.stop()
		get_tree().quit(2)
		return
	_check(not app._has_career() and app.route=="Accueil","Fresh profile opens menu without creating career")
	await _display_reception()
	if OS.get_environment("CD_GODOT_QA_CHAMP") == "1":
		var champ: Node = preload("res://qa_champ.gd").new()
		add_child(champ)
		await champ.run(self)
		await _finish()
		return
	if OS.get_environment("CD_GODOT_QA_NATIONALE") == "1":
		var nationale: Node = preload("res://qa_nationale.gd").new()
		add_child(nationale)
		await nationale.run(self)
		await _finish()
		return
	if OS.get_environment("CD_GODOT_QA_JAPAN") == "1":
		var japan: Node = preload("res://qa_japan.gd").new()
		add_child(japan)
		await japan.run(self)
		await _finish()
		return
	if OS.get_environment("CD_GODOT_QA_PACIFIC") == "1":
		await _pacific_reception()
		await _finish()
		return
	if OS.get_environment("CD_GODOT_QA_WORLD") == "1":
		await _world_reception()
		await _finish()
		return
	for resolution in _resolutions([Vector2i(1280,720),Vector2i(1600,900),Vector2i(1920,1080),Vector2i(2560,1440)]):
		await _resize_window(resolution)
		app._navigate("Accueil")
		await _capture("accueil-"+str(resolution.x))
		app.pack_manager.creation_mode = "auto"
		app._navigate("Création")
		await _settle()
		await _capture("creation-"+str(resolution.x))
	# Comme un joueur : choisir le premier club proposé dans la liste, puis prendre les rênes.
	var chosen_club := -1
	var choices := app.find_child("CreationClubsScroll",true,false) as ScrollContainer
	var club_buttons: Array = choices.find_children("CreationClub*","Button",true,false) if choices != null else []
	_check(not club_buttons.is_empty(),"Creation lists Monde clubs")
	if not club_buttons.is_empty():
		var picked: Button = club_buttons[0]
		chosen_club = int(str(picked.name).trim_prefix("CreationClub"))
		picked.pressed.emit()
		await _settle()
	if app.find_child("CreationNext",true,false) != null:
		_press_named("CreationNext")
		await _settle()
	await _settle_idle()
	_press_named("CreationStart")
	await _wait(180000) # la base Monde (5 962 joueurs) se génère plus lentement que l'ancienne base à 30 clubs
	_check(str(app.model.get("meta",{}).get("mode","")).begins_with("world") and int(app.model.club.id)==chosen_club,"Actual Monde career created through UI")
	_check(int(app.model.get("meta",{}).get("database",{}).get("playerCount",0))>=1592,"Monde database keeps its player base")
	_check(app.model.meta.get("rosterFoundation",{}).get("version") == 2, "Shipped registry initializes new careers in v2")
	if not app._has_career():await _finish();return
	await _settle_required_meetings()
	_check(app.model.get("squad",[]).size()>=23,"Real squad for club29")
	_check(app.model.get("leagues",[]).size()>=2,"Several divisions projected")
	await _coach_reception()
	for resolution in _resolutions([Vector2i(1280,720),Vector2i(1600,900),Vector2i(1920,1080),Vector2i(2560,1440)]):
		await _resize_window(resolution)
		var pages: Array[String] = []
		app._navigate("Bureau")
		# Recherche de la barre haute : Ctrl+K met le focus dans le champ, Entrée ouvre l'écran Recherche (aucune fenêtre).
		_check(app.navigation_controller.focus_search(), "Bundled navigation focuses the top bar search field")
		app.navigation_controller.submit_search("a")
		await _settle()
		_check(app.route == "Recherche" and app.root_content.find_child("SearchResult0", true, false) != null, "Search results open as a shell screen")
		await _capture("recherche-"+str(resolution.x))
		for chapter: Dictionary in app.NAV_CHAPTERS:
			for page: String in chapter.routes: pages.append(page)
		_check(pages.size() == 22 and pages.has("Réception") and not pages.has("Presse"), "Every native career route is included, with press entered through its inbox mail")
		for page in pages:
			app._navigate(page)
			await _capture(page.to_lower()+"-"+str(resolution.x))
			_keyboard_focus()
	# Submit a real offer through the transfer screens rather than a synthetic UI value.
	# Accord du directeur, 04/12, puis négociation « donnant-donnant » du 10/12 : une piste libre du marché s'ouvre sur cet
	# écran (transfert_kit.approcher). Rien n'est signé avant la signature explicite, l'offre part d'un clic, et seule la
	# signature (affaire conclue) ajoute la recrue.
	app._navigate("Recrutement")
	for candidate in app.model.get("market",[]):
		if not candidate.get("available",false):continue
		await _contract_offer_reception(candidate)
		break
	app._navigate("Composition")
	var selection:Dictionary=app.model.get("selection",{})
	if not selection.get("slots",[]).is_empty():
		var slot:Dictionary=selection.slots[0]
		for id in slot.get("eligibleIds",[]):
			if id!=slot.get("playerId"):
				await _ask("set_lineup",{"playerId":id,"slot":0})
				_check(app.model.lineup[0]==id,"Lineup decision really changes selected player")
				break
	await _ask("auto_lineup")
	if not app.model.get("selection",{}).get("valid",true):
		app._navigate("Composition")
		# Renforts d'urgence : sous-page de la Composition (plus de fenêtre), « Signer les renforts » confirme.
		var jeunes: bool = not app.model.get("selection", {}).get("coverage", {}).get("jeunes", []).is_empty()
		_press_named("LineupYouth" if jeunes else "LineupCover")
		await _settle()
		await _capture("renforts-confirmation")
		_press_named("LineupCoverYouth" if jeunes else "LineupCoverConfirm")
		await _wait()
		var promoted: bool = app.bridge.last_response_ok
		# Accord du directeur, 04/12 : depuis #1521 la signature des renforts ne refait plus la feuille du manager.
		if promoted: await _ask("auto_lineup")
		_check(promoted and app.model.selection.valid,"Academy call-up or paid promotions restore initial source coverage")
		_dismiss()
	var tactics:Dictionary=app.model.get("tactics",{})
	for option in tactics.get("attacks",[]):
		if option.id!=tactics.get("attack"):
			await _ask("set_tactics",{"attack":option.id,"defense":tactics.defense})
			_check(app.model.tactics.attack==option.id,"Attack decision persisted")
			break
	# La carrière commence le 13 juillet : pas de séance avant l'ouverture du calendrier (22/12/2026). Le parcours le constate
	# l'été, vit l'avant-saison, puis fait la vraie séance de la semaine.
	await _summer_training_reception()
	if not await _publish_press_invitation(): await _finish(); return
	if not await _advance_preseason(): await _finish(); return
	if not await _settle_required_meetings(): await _finish(); return
	app._navigate("Préparation")
	app.Immersive.open_training(app)
	await _settle()
	await _training_reception()
	if not await _publish_press_invitation(): await _finish(); return
	if not await _reach_world_match_day(): await _finish(); return
	var first_match_week: int = int(app.model.meta.week)
	app._navigate("Match")
	_press("COUP D'ENVOI")
	await _wait()
	_check(app.model.live!=null,"Actual fixture begins")
	if app.model.live==null:await _finish();return
	journey.matches_started += 1
	await continue_match_phase(app, get_tree(), _check, "pre")
	await _ask("tick",{"steps":12})
	await _ask("pause",{"paused":true})
	_check(app.model.live.paused,"Real pause")
	await _capture("match-live")
	var live_view: Control = app.contextual_director.view
	# En temps forts (régie du direct), la barre du bas est masquée : la caméra se choisit dans le
	# menu « PLUS » de l'écran intermédiaire. Sans régie (repli), c'est la barre du bas.
	var more := live_view.find_child("MatchBetweenMore", true, false) as MenuButton
	var tactical_ready := false
	var tactical_id := -1
	var more_menu: PopupMenu = null
	if more != null and more.is_visible_in_tree():
		more_menu = more.get_popup()
		for index in more_menu.item_count:
			if more_menu.get_item_metadata(index) == "tactical":
				tactical_ready = not more.disabled and not more_menu.is_item_disabled(index)
				tactical_id = more_menu.get_item_id(index)
	else:
		var tactical: Button = live_view._camera_controls[1]
		tactical_ready = tactical.is_visible_in_tree() and not tactical.disabled
		if tactical_ready: tactical.pressed.emit()
	_check(tactical_ready, "Actual immersive tactical camera control is enabled")
	if tactical_ready and more_menu != null: more_menu.id_pressed.emit(tactical_id)
	_check(app.user_preferences.effective_camera() == "tactical" and live_view.stage._camera_mode == "tactical", "Actual immersive camera control applies and preserves the tactical view")
	await _capture("match-tactical")
	var changes:Array=app.model.live.get("substitutions",[])
	for change in changes:
		if not change.get("inIds",[]).is_empty():
			var incoming:String=change.inIds[0]
			await _ask("substitute",{"outId":change.outId,"inId":incoming})
			# Depuis la file d'arrêt (match-arrets.cjs) le changement entre au prochain arrêt de jeu : sur la feuille ou en attente.
			var pilotage:Variant=app.model.live.get("pilotage")
			var arrets:Variant=pilotage.get("arrets") if pilotage is Dictionary else null
			var file:Array=arrets.get("file",[]) if arrets is Dictionary and arrets.get("file") is Array else []
			var en_attente:=file.any(func(e):return e is Dictionary and str(e.get("inId",""))==incoming)
			_check(en_attente or app.model.live.lineup.any(func(p):return p is Dictionary and p.get("id")==incoming),"Actual substitution reaches live lineup or the stoppage queue")
			break
	await _ask("delegate")
	_check(app.model.live.finished,"Actual match finishes")
	await _capture("resultat")
	_press("VALIDER LA JOURNÉE  →")
	await _wait()
	# « Ce soir » (20/12/2026) : le match validé mène à l'écran du soir, puis le joueur retrouve sa Réception.
	_check(app.bridge.last_response_ok and app.model.get("live") == null and app.route == "Ce soir","Validating the result opens the evening screen: " + app.route)
	await _settle()
	var evening: Control = app.body.find_child("CeSoir", true, false) as Control
	_check(evening != null and evening.is_visible_in_tree() and evening.find_child("CeSoirScore", true, false) != null, "The evening screen shows the validated match")
	await _capture("ce-soir")
	app._navigate("Réception")
	await _settle()
	_check(app.route=="Réception","The evening screen releases the reception")
	if not await _close_world_match_week(): await _finish(); return
	_check(int(app.model.meta.week)==first_match_week+1,"The competitions played by the chosen club advance one week after its first match")
	await _settle_required_meetings()
	if not await _reach_world_match_day(): await _finish(); return
	await _coverage()
	if not await _publish_press_invitation(): await _finish(); return
	app._navigate("Match")
	await _settle()
	_check(not app.pause_button.disabled,"Second kickoff reenabled")
	_press("COUP D'ENVOI")
	await _wait()
	_check(app.model.live!=null,"Second actual match starts after reopening Match: "+app.last_error)
	if app.model.live != null: journey.matches_started += 1
	if app.model.live==null:await _finish();return
	await continue_match_phase(app, get_tree(), _check, "pre")
	await _ask("delegate")
	await _ask("finish_round")
	if not await _close_world_match_week(): await _finish(); return
	await _settle_required_meetings()
	app._navigate("Bureau")
	var rounds:=0
	while not app.model.meta.get("canAdvanceSeason",false) and rounds<40:
		if not await _settle_required_meetings(): break
		if app.model.get("next") == null:
			if not await _advance_world_day(): break
			continue
		if not await _reach_world_match_day(): break
		if not app.model.meta.get("trained",false):await _ask("train",{"mode":"repos"})
		if app.model.get("next")!=null:
			await _coverage()
			# Accord du directeur, 04/12 : un coup d'envoi refusé écrit son erreur et fait échouer la recette (plus de sortie muette).
			if not await _ask("begin_match"):break
			await continue_match_phase(app, get_tree(), _check, "pre")
			await _ask("delegate")
		await _ask("finish_round")
		if not await _close_world_match_week(): break
		await _settle_required_meetings()
		rounds+=1
	_check(app.model.meta.get("canAdvanceSeason",false),"Complete season reaches interseason")
	journey.interseason_reached = app.model.meta.get("canAdvanceSeason",false)
	if not app.model.meta.get("canAdvanceSeason",false):await _finish();return
	await _capture("fin-saison")
	if app.model.meta.get("canAdvanceSeason",false):
		await _ask("next_season",{"confirmed":true})
		_check(int(app.model.meta.season)==2,"Native interseason changes season")
		journey.season_two_reached = int(app.model.meta.season) == 2
	var exported:=data_dir.path_join("reception-export.json")
	app.import_mode=false
	app._file_selected(exported)
	await _wait()
	_check(FileAccess.file_exists(exported),"Native UI export written")
	# Le mode France n'existe plus pour une nouvelle carrière : la seconde carrière est une carrière Monde
	# sur un autre club que celui de la carrière exportée, que l'import doit ensuite restaurer.
	var career_club := int(app.model.club.id)
	await _ask("new_career",{"club":1 if career_club == 0 else 0,"mode":"world-champ"})
	await _settle_required_meetings()
	app._navigate("Bureau")
	await _capture("bureau-toulouse")
	app.import_mode=true
	app._file_selected(exported)
	_confirm()
	await _wait()
	_check(int(app.model.club.id)==career_club and int(app.model.meta.season)==2,"UI import restores exact club and season")
	_dismiss()
	var legacy_fixture := OS.get_environment("CD_GODOT_QA_V1_FIXTURE")
	if not legacy_fixture.is_empty():
		var legacy: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(legacy_fixture))
		app.import_mode = true
		app._file_selected(legacy_fixture)
		_confirm(); await _wait()
		_check(app.bridge.last_response_ok and app.model.meta.get("rosterFoundation",{}).get("version") == 1, "Actual shipped UI imports the genuine v1 career without migration")
		await _ask("export")
		var observed: Dictionary = JSON.parse_string(app.model.meta.exportText)
		_check(observed.state == legacy.state, "Actual v1 player profiles, contracts and progress remain exact")
		_dismiss()
		app.import_mode = true
		app._file_selected(exported)
		_confirm(); await _wait()
		_check(app.bridge.last_response_ok and app.model.meta.get("rosterFoundation",{}).get("version") == 2, "Actual shipped UI restores its v2 season2 career")
		_dismiss()
	await _systems_reception()
	await _readonly_export_reception()
	await _finish()

## L'été, la salle d'entraînement s'ouvre mais ne propose aucune séance : une pastille dit quand elles reprennent.
func _summer_training_reception() -> void:
	_check(app.model.meta.get("preseason") is Dictionary and SeanceEte.actif(app.model), "A new Monde career starts in summer, before any weekly training")
	if not SeanceEte.actif(app.model): return
	app._navigate("Préparation")
	app.Immersive.open_training(app)
	await _settle()
	if not _press_named("ContextualObserveTraining"): return
	await _settle()
	var director: Node = app.contextual_director
	var opened: bool = director.active() and director.view != null and director.view.name == "ContextualTraining"
	_check(opened, "Training room opens in summer")
	if not opened: return
	var waiting: Control = director.view.find_child("TrainingSummerWait", true, false) as Control
	_check(waiting != null and waiting.is_visible_in_tree() and director.view.find_child("TrainingPerform", true, false) == null, "Summer training room announces the first session and offers none")
	director.close_training()
	await _settle()

## Séance de la semaine par les vrais écrans (calendrier d'entraînement, 08/12) : « Voir l'entraînement », la charge
## choisie sur sa tuile, puis « Effectuer la séance ». Ouvrir l'écran ou choisir la charge n'effectue rien.
func _training_reception() -> void:
	if not _press_named("ContextualObserveTraining"): return
	# La Préparation lit la fiche de l'adversaire (amical compris) : les commandes sont grisées le temps de la réponse.
	await _settle_idle()
	var director: Node = app.contextual_director
	var opened: bool = director.active() and director.view != null and director.view.name == "ContextualTraining"
	_check(opened, "Weekly training screen opens from the calendar")
	if not opened: return
	# La tuile porte le nom de la charge, son bouton transparent est « Bouton » (training_visuels.cliquable).
	var tile: Node = director.view.find_child("TrainingMode_normal", true, false)
	_check(tile != null, "Weekly training offers the load choice")
	if tile != null and _press_named("Bouton", tile): await _settle()
	_check(not app.model.meta.get("trained", false), "Weekly training requires an explicit load choice")
	if _press_named("TrainingPerform", director.view): await _wait()
	_check(app.model.meta.trained and str(app.model.meta.get("training", "")) == "normal", "Training performed via real control")
	director.close_training()
	await _settle()

func _visible_node(id: String) -> Control:
	var node: Control = app.root_content.find_child(id, true, false) as Control if is_instance_valid(app.root_content) else null
	return node if node != null and node.is_visible_in_tree() else null

# Écrans de transfert : la réponse d'un devis reconstruit la page ; on attend le moteur et la décision en file, comme un joueur.
func _transfer_idle() -> void:
	var deadline := Time.get_ticks_msec() + 45000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < deadline: await get_tree().process_frame
	await _settle()

func _in_squad(player_id: String) -> bool:
	return app.model.get("squad", []).any(func(p: Dictionary): return str(p.get("id", "")) == player_id)

# Dernière affaire (ouverte ou close) du joueur : la plus récente par numéro.
func _player_deal(player_id: String) -> Dictionary:
	var latest := {}
	for deal: Variant in TransfertKit.affaires(app):
		if deal is Dictionary and str(deal.get("playerId", "")) == player_id and (latest.is_empty() or int(str(deal.get("id", "a0")).substr(1)) > int(str(latest.get("id", "a0")).substr(1))): latest = deal
	return latest

## Offre de contrat à une piste libre du marché par le vrai écran, la négociation « donnant-donnant » (maquette B du 10/12,
## qui remplace « Contrat avec l'agent ») : un échange composé au clic (un jeton donné, une baisse de salaire demandée),
## « Proposer l'échange », puis « Signer l'accord actuel ». Rien n'est signé avant la signature explicite.
func _contract_offer_reception(candidate: Dictionary) -> void:
	var player_id := str(candidate.get("id", ""))
	var cash: Variant = app.model.get("finance", {}).get("cash")
	var count: int = app.model.get("squad", []).size()
	var unsigned := func() -> bool: return not _in_squad(player_id) and _player_deal(player_id).is_empty() and app.model.squad.size() == count and app.model.finance.cash == cash
	app.SquadViews.contract(app, candidate, true)
	for attempt in 20:
		await _transfer_idle()
		if _visible_node("NegoDonnant") != null: break
	await _capture("offre-contrat")
	var file: Dictionary = NegoDonnant.actuelle(app)
	var opened: bool = _visible_node("NegoDonnant") != null and str(file.get("playerId", "")) == player_id and str(file.get("statut", "")) == "ouvert"
	if not opened or not unsigned.call(): printerr("QA contract offer: route=", app.route, " dossier=", JSON.stringify(file).left(300), " in_squad=", _in_squad(player_id), " deal=", JSON.stringify(_player_deal(player_id)).left(300), " error=", app.last_error)
	_check(opened and unsigned.call(), "Contract offer is explicit before signature")
	if not opened:
		NegoDonnant.fermer(app); await _settle()
		return
	# Le rôle promis est écrit dans « Accord actuel » avant tout envoi ; le jeton du rôle part de préférence.
	var role := _visible_node("NegoDonnantAccord_" + "Rôle".validate_node_name()) as Label
	_check(role != null and not role.text.is_empty(), "Contract offer requires a promised role from the offer page")
	var tokens: Array = file.get("jetons", [])
	var topic := str(tokens[0].sujet) if not tokens.is_empty() else ""
	for token: Dictionary in tokens:
		if str(token.sujet) == "role": topic = "role"
	if _press_named("NegoDonnantJeton_" + topic + "Lien"): await _settle()
	_check(_visible_node("NegoDonnantDonne_" + topic) != null, "Contract offer concession is placed in the exchange by click")
	# Salaire : un cran de 100 € demandé en moins, comme le joueur.
	var reduction := 100
	if _press_named("NegoDonnantPlusLien"): await _settle()
	_check(_visible_node("NegoDonnantClubBaisse") != null and int(NegoDonnant.brouillon(app, NegoDonnant.actuelle(app)).baisse) == reduction, "Contract salary entry applies on click")
	file = NegoDonnant.actuelle(app)
	_check(int(file.get("tour", 0)) == 0 and (file.get("echanges", []) as Array).is_empty() and unsigned.call(), "Contract offer is explicit before signature: nothing is signed until the offer is sent")
	var offer := _visible_node("NegoDonnantProposer") as Button
	_check(offer != null and not offer.disabled, "Contract offer can be sent from the offer page")
	if offer == null or offer.disabled:
		NegoDonnant.fermer(app); await _settle()
		return
	offer.pressed.emit()
	for attempt in 30:
		await _transfer_idle()
		if int(NegoDonnant.actuelle(app).get("tour", 0)) > 0: break
	file = NegoDonnant.actuelle(app)
	var exchanges: Array = file.get("echanges", [])
	var line: Dictionary = exchanges[-1] if not exchanges.is_empty() else {}
	_check(app.bridge.last_response_ok and int(file.get("tour", 0)) == 1 and str(line.get("issue", "")) in ["accepte", "contre", "refuse", "insulte"], "Native negotiation returns through UI: " + str(app.last_error))
	_check(line.get("donne", []) == [topic] and int(line.get("demande", {}).get("salaire", 0)) == reduction, "Contract offer carries the composed exchange %s" % JSON.stringify(line).left(200))
	_check(not _in_squad(player_id) and app.model.squad.size() == count, "Only confirmed negotiation adds recruited player: the offer alone signs nothing")
	var sign := _visible_node("NegoDonnantSigner") as Button
	_check(sign != null and not sign.disabled, "Agreed contract exposes its explicit signature")
	var agreed: Dictionary = file.get("accord", {})
	if sign != null and not sign.disabled:
		sign.pressed.emit()
		for attempt in 30:
			await _transfer_idle()
			if str(NegoDonnant.actuelle(app).get("statut", "")) != "ouvert": break
		var salary := -1
		for player: Dictionary in app.model.squad:
			if str(player.get("id", "")) == player_id: salary = int(player.get("salary", 0))
		# Un « Signer » refusé ou sans effet doit échouer : l'égalité finale resterait vraie (faux = faux).
		_check(app.bridge.last_response_ok and str(NegoDonnant.actuelle(app).get("statut", "")) == "signe" and str(_player_deal(player_id).get("statut", "")) == "conclu" and _in_squad(player_id) and salary == int(agreed.get("salaire", 0)), "Agreed contract signature concludes the deal: " + str(app.last_error))
	var deal := _player_deal(player_id)
	var signed := _in_squad(player_id)
	if signed != (str(deal.get("statut", "")) == "conclu"): printerr("QA contract signature: in_squad=", signed, " deal=", JSON.stringify(deal).left(300), " error=", app.last_error)
	_check(signed == (str(deal.get("statut", "")) == "conclu"), "Only confirmed negotiation adds recruited player")
	NegoDonnant.fermer(app)
	await _settle()

func _readonly_export_reception() -> void:
	var destination := OS.get_environment("CD_GODOT_QA_DENIED_EXPORT")
	if destination.is_empty():
		file_reception = {"executed":false}
		return
	_check(destination.is_absolute_path() and FileAccess.file_exists(destination), "Readonly export fixture is explicit and already exists")
	if not destination.is_absolute_path() or not FileAccess.file_exists(destination): return
	var original := FileAccess.get_file_as_bytes(destination)
	var profile := str(app.model.meta.dataDir).path_join("donnees.json")
	var before := FileAccess.get_sha256(profile)
	app.import_mode = false
	app._file_selected(destination)
	await _wait()
	await _settle()
	var visible_refusal: bool = app.last_error.contains("refus") and is_instance_valid(app.status) and app.status.text.contains("ACTION NON EFFECTUÉE")
	var original_preserved := FileAccess.get_file_as_bytes(destination) == original
	var profile_preserved := FileAccess.get_sha256(profile) == before
	_check(visible_refusal, "Bundled atomic replacement reports a real readonly refusal")
	_check(original_preserved, "Readonly destination retains every original byte")
	_check(profile_preserved, "Failed native UI export never changes the career profile")
	await _capture("export-refuse")
	file_reception = {"executed":true,"readonly_export":visible_refusal,"original_preserved":original_preserved,"profile_preserved":profile_preserved}
	_dismiss()
	await _ask("snapshot")

func _systems_reception() -> void:
	# Exercise the actual relocated engine and resources, after the full season.
	# These are real, visible decisions in the disposable S2 reception career.
	var initial_failures := failures.size()
	var domains := ["press","relationships","clubWorld","academyPathways","clubStrategy","clubSupport","managerCareer","playbook","coachNotebook"]
	for domain in domains:
		_check(app.model.get("clubLife",{}).has(domain), "Bundled engine projects native domain: " + domain)
	var press: Dictionary = app.model.clubLife.press
	var five_tones: bool = press.conference.available
	# Annuaire de presse du club (presse locale, PR #705) : un club français de l'Élite garde exactement ses
	# trente journalistes français et reçoit en plus la presse européenne des coupes d'Europe (rotation).
	var national_press: Array = press.people.filter(func(j: Dictionary): return str(j.get("region", "")) == "fr" and not j.has("leagues"))
	var league_press: Array = press.people.filter(func(j: Dictionary): return j.has("leagues"))
	var european_only := league_press.all(func(j: Dictionary): return str(j.get("region", "")) == "eu" and j.leagues.has("elite"))
	_check(national_press.size() == 30 and european_only and press.people.size() == national_press.size() + league_press.size(), "Bundled press retains all thirty journalists")
	if national_press.size() != 30 or not european_only or press.people.size() != national_press.size() + league_press.size():
		printerr("QA press directory: national=", national_press.size(), " league=", league_press.size(), " total=", press.people.size())
	# Rentrée façon FM (#928) : la conférence arrive la semaine du 1er match officiel, pas au changement de saison.
	# Comme le joueur : avant-saison, rendez-vous du club (point médical…), puis un jour à la fois ; arrêt dès
	# que la conférence de rentrée est proposée, avant que l'avance suivante ne la publie.
	# Été vécu de la saison 2 : les rendez-vous obligatoires qui l'attendent se règlent avant d'avancer.
	if not press.conference.available and await _settle_required_meetings() and await _advance_preseason():
		press = app.model.clubLife.press
		for day in range(120):
			if press.conference.available or not await _settle_required_meetings(): break
			press = app.model.clubLife.press
			if press.conference.available or (app.model.meta.get("calendarCadence", {}).get("matchReady", false) and not Amicaux.est(app.model.get("next"))): break
			if not await _advance_world_day(): break
			press = app.model.clubLife.press
	five_tones = press.conference.available
	if press.conference.available:
		for question: Dictionary in press.conference.questions:
			five_tones = five_tones and question.answers.size() == 5 and question.answers.any(func(a: Dictionary): return str(a.id) == "r4" and str(a.toneLabel) == "Humour")
			_check(question.answers.size() == 5, "Every executable conference question offers five tones")
			_check(question.answers.any(func(a: Dictionary): return str(a.id) == "r4" and str(a.toneLabel) == "Humour"), "The fifth response is the actual Humour tone")
		await _publish_press_invitation(false)
		_check(app.model.clubLife.press.lastOutcome != null, "Bundled conference persists its actual outcome")
	else:
		_check(false, "S2 reception has a real conference available")
	await _settle_required_meetings()
	await _native06_reception()
	var professional_ids: Array = app.model.squad.map(func(p: Dictionary): return str(p.id))
	app._navigate("Centre")
	# Carrière Monde (22/11/2026) : les parcours s'ouvrent pour tous les clubs du monde, tous les modules ouverts (les vrais
	# matchs des jeunes du pays remplacent le championnat Espoirs). L'activation par l'interface exportée est exigée.
	var pathways_open: bool = app.model.clubLife.academyPathways.get("available", false)
	_check(pathways_open or not app.model.clubLife.academyPathways.get("world", true), "Monde Centre opens pathways for every world club")
	if pathways_open:
		# Depuis #2164, les parcours d'une nouvelle carrière sont ouverts d'office : le bouton n'existe que s'ils ne le sont
		# pas encore (accord de Léo du 01/01/2027). Le contrôle « parcours actifs » reste exigé dans les deux cas.
		if not app.model.clubLife.academyPathways.get("active", false): _press("ACTIVER LES PARCOURS")
		await _settle()
		# Accord du directeur, 04/12 : clic direct sans confirmation (#1412, règle du 23/11) ; l'ancien _confirm() devient
		# la preuve qu'aucune fenêtre de confirmation ne s'intercale entre le clic et l'activation.
		_check(not app.get_children().any(func(c: Node): return c is ConfirmationDialog and c.visible), "Academy activation applies on direct click without a confirmation dialog")
		await _wait()
		_check(app.model.clubLife.academyPathways.active, "Actual exported UI activates academy pathways")
		if app.model.clubLife.academyPathways.get("world", false):
			_check(not app.model.clubLife.academyPathways.has("closedModules") and int(app.model.clubLife.academyPathways.get("totalRounds", 0)) == 26, "Monde Centre opens every module, junior periods included")
	else:
		await _settle()
		var activation: Array = app.root_content.find_children("*", "Button", true, false).filter(func(b: Button): return b.text == "ACTIVER LES PARCOURS")
		_check(activation.is_empty() and not app.model.clubLife.academyPathways.get("active", false), "Monde Centre keeps Espoirs pathways closed without an activation button")
	_check(app.model.squad.map(func(p: Dictionary): return str(p.id)) == professional_ids, "Academy activation preserves the professional roster")
	await _capture("centre-parcours-s2")
	app._navigate("Presse")
	await _settle()
	# L'écran Presse est devenu l'onglet Revue de presse de Compétitions (accord de Léo via le directeur, 30/11).
	var revue_papier: Control = app.root_content.find_child("RevuePapier",true,false)
	var revue_historique: Button = app.root_content.find_child("RevueVueHistorique",true,false) as Button
	_check(revue_papier != null and revue_historique != null, "Exported press exposes the Revue de presse tab (Journal and History)")
	if revue_historique != null: revue_historique.pressed.emit()
	await _settle()
	await _capture("revue-de-presse-historique-s2")
	if app.management_ui.get("competition") is Dictionary: app.management_ui.competition.tab = "league"
	var support: Dictionary = app.model.clubLife.clubSupport
	await _ask("staff_meeting", {"context":support.context,"plan":"cohesion"})
	_check(app.model.clubLife.clubSupport.meeting.lastDecision != null, "Bundled staff meeting records its weekly decision")
	var strategy: Dictionary = app.model.clubLife.clubStrategy
	await _ask("club_board_priority", {"context":strategy.context,"key":"effectif"})
	_check(app.model.clubLife.clubStrategy.board.priority == "effectif", "Bundled board priority is applied")
	var playbook: Dictionary = app.model.clubLife.playbook
	_check(playbook.zones.size() == 4, "Bundled playbook exposes four field zones")
	var zone: String = str(playbook.zones[0].id)
	var attack: String = str(playbook.attackOptions[1].id)
	await _ask("playbook_set", {"context":playbook.context,"key":"attack","zone":zone,"value":attack})
	_check(app.model.clubLife.playbook.zones[0].attack == attack, "Bundled local tactical instruction persists")
	await _ask("export")
	var before: String = app.model.meta.exportText
	_check(app.user_preferences.set_value("volume",40), "Bundled atomic helper saves local volume")
	_check(app.user_preferences.set_value("camera","action"), "Bundled atomic helper saves preferred camera")
	_check(app.user_preferences.set_value("quality","economy"), "Bundled atomic helper saves visual quality")
	app._navigate("Match")
	await _settle()
	_check(app.match_view._camera_mode == "action" and app.match_view._quality == "economy", "Exported scene applies the saved camera and quality")
	_check(app.user_preferences.set_value("reduced_motion",true), "Bundled calm preference is saved")
	_check(app.match_view._camera_mode == "tactical", "Exported calm mode uses a fixed tactical camera")
	_check(app.user_preferences.set_value("reduced_motion",false), "Bundled calm mode can be disabled")
	_check(app.match_view._camera_mode == "action", "Exported scene restores the preferred camera")
	await _ask("export")
	_check(app.model.meta.exportText == before, "Local comfort settings never change the career")
	var before_document: Dictionary = JSON.parse_string(before)
	var profile_path: String = str(app.model.meta.dataDir).path_join("donnees.json")
	var private_before: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(profile_path))
	await _ask("import", {"text":before})
	await _ask("export")
	var after_document: Dictionary = JSON.parse_string(app.model.meta.exportText)
	# In the actual application, import advances the wall clock. Only the export
	# envelope date changes; compare every career field and its checksum exactly.
	var exact_import: bool = after_document.state == before_document.state and after_document.checksum == before_document.checksum and after_document.format == before_document.format and after_document.exportVersion == before_document.exportVersion
	_check(exact_import and app.model.clubLife.academyPathways.get("active", false) == pathways_open, "New native domains survive exact import in the executable")
	if not exact_import:
		var differing: Array = after_document.get("state", {}).keys().filter(func(k): return JSON.stringify(after_document.state.get(k)) != JSON.stringify(before_document.get("state", {}).get(k)))
		printerr("QA exact import: checksum=", after_document.get("checksum") == before_document.get("checksum"), " format=", after_document.get("format") == before_document.get("format"), " exportVersion=", after_document.get("exportVersion") == before_document.get("exportVersion"), " state keys=", differing.slice(0, 12))
	var private_after: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(profile_path))
	_check(private_after.seed == private_before.seed, "Executable import preserves the actual private RNG cursor")
	_check(app.user_preferences.data.camera == "action" and app.user_preferences.data.volume == 40, "Career import preserves the independent local preferences")
	systems_reception = {"passed":failures.size() == initial_failures,"domains":domains,"academy_active":app.model.clubLife.academyPathways.active,"press_five_tones":five_tones,"staff_decision":app.model.clubLife.clubSupport.meeting.lastDecision != null,"board_priority":app.model.clubLife.clubStrategy.board.priority,"atomic_preferences":app.user_preferences.data.camera == "action" and app.user_preferences.data.volume == 40,"exact_import":exact_import,"rng_preserved":private_after.seed == private_before.seed}

## Actions obligatoires hors rendez-vous du club (semaine de doublon, imprévu, dernier jour des transferts) : comme un
## joueur, « ACTION À FAIRE » (ui/action_obligatoire.gd) ouvre la plus ancienne, puis le vrai bouton de la décision.
func _settle_mandatory_actions() -> bool:
	for count in 20:
		var actions: Array = ActionObligatoire.en_attente(app.model)
		if actions.is_empty() or str(actions[0].type) not in ["doublon", "imprevu", "dilemme", "dernier_jour"]: return true
		var action: Dictionary = actions[0]
		var prior_route: String = app.route
		_check(ActionObligatoire.ouvrir(app, app.model), "The mandatory action opens: " + str(action.type))
		await _settle_idle()
		var pressed := false
		if str(action.type) == "doublon":
			pressed = _press_named("DoublonSuivreStaff" if str(action.id) == "doublon/retour" else "DoublonMode_staff")
		elif str(action.type) == "imprevu":
			var window: Node = app.get_node_or_null("ImprevuFenetre")
			var choices: Array = window.find_children("ImprevuFenetreChoix_*", "Button", true, false) if window != null else []
			_check(not choices.is_empty(), "The incident window offers its choices")
			if not choices.is_empty(): pressed = _press_named(str(choices[0].name), window)
		elif str(action.type) == "dilemme":
			var fenetre: Node = app.get_node_or_null("DilemmeFenetre")
			var options: Array = fenetre.find_children("DilemmeFenetreChoix_*", "Button", true, false) if fenetre != null else []
			_check(not options.is_empty(), "The dilemma window offers its choices")
			if not options.is_empty(): pressed = _press_named(str(options[0].name), fenetre)
		else:
			pressed = _press_named("InboxClubMailReply_laisser")
		if not pressed: return false
		await _wait()
		await _settle_idle()
		var done: bool = app.bridge.last_response_ok and not ActionObligatoire.en_attente(app.model).any(func(a: Dictionary): return a.type == action.type and a.id == action.id)
		_check(done, "The mandatory action is settled by its real control: " + str(action.type) + " " + str(action.id) + ("" if done else " · " + str(app.last_error)))
		if not done: return false
		app._navigate(prior_route)
	_check(false, "Mandatory actions finish within the bounded queue")
	return false

func _advance_world_day() -> bool:
	if not await _settle_mandatory_actions(): return false
	var today: String = app.model.meta.get("calendarToday", "")
	var cadence: Dictionary = app.model.meta.get("calendarCadence", {})
	var previous_week: int = app.model.meta.week
	if today.is_empty() or not cadence.get("canAdvance", false):
		_check(false, "Calendar can advance from " + today)
		return false
	if not await _ask("advance_day", {"fromDate":today}): return false
	var next_day := Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_datetime_string(today)) + 86400)
	# Une fois la saison du club terminée (phase ended), la semaine du calendrier ne bouge plus :
	# seuls les jours défilent jusqu'à l'ouverture de la saison suivante.
	# Après la fin de saison du club (phase ended), le moteur peut encore tourner la semaine le dimanche
	# (vu sur Windows : 2027-07-04, semaine 45 -> 46) ou la laisser fixe : les deux sont admis, seule la
	# date doit avancer d'exactement un jour.
	var season_over: bool = str(app.model.meta.get("phase", "")) == "ended"
	var week_now: int = int(app.model.meta.week)
	var week_ok: bool
	if season_over:
		week_ok = week_now == previous_week or (int(cadence.day) == 6 and week_now == previous_week + 1)
	else:
		week_ok = week_now == previous_week + (1 if int(cadence.day) == 6 else 0)
	var advanced: bool = app.model.meta.calendarToday == next_day and week_ok
	if not advanced: printerr("DIAG jour: avant=%s semaine=%d jour=%d -> apres=%s semaine=%d attendu=%s phase=%s" % [today, previous_week, int(cadence.day), app.model.meta.calendarToday, int(app.model.meta.week), next_day, str(app.model.meta.get("phase",""))])
	_check(advanced, "Calendar advances exactly one day from " + today)
	if advanced: journey.day_advances += 1
	return advanced

func _advance_preseason() -> bool:
	# Début de carrière Monde en avant-saison (13/07) : un seul pas jusqu'à l'ouverture du calendrier.
	var preseason: Variant = app.model.meta.get("preseason")
	if not preseason is Dictionary: return true
	var opening: String = str(preseason.get("opening", ""))
	if not await _ask("preseason_advance", {"fromDate":str(preseason.get("today", "")),"until":"saison"}): return false
	var done: bool = not app.model.meta.get("preseason") is Dictionary and (opening.is_empty() or app.model.meta.calendarToday == opening)
	_check(done, "The preseason advances to the opening of the calendar")
	return done

func _reach_world_match_day() -> bool:
	if not await _advance_preseason(): return false
	# The longest preparation includes the 23 weeks before the Pacific opener.
	for day in range(197):
		if not await _settle_required_meetings(): return false
		# Un amical ne retient pas le parcours : « Jour suivant » le confie au staff.
		if app.model.meta.get("calendarCadence", {}).get("matchReady", false) and not Amicaux.est(app.model.get("next")):
			var fixture: Variant = app.model.get("next")
			var ready: bool = fixture is Dictionary and fixture.get("date", app.model.meta.calendarToday) == app.model.meta.calendarToday
			_check(ready, "Kickoff is available on the fixture date")
			return ready
		if not await _advance_world_day(): return false
	_check(false, "The calendar reaches a match within the preparation limit")
	return false

func _close_world_match_week() -> bool:
	var week: int = app.model.meta.week
	var confirmed: bool = app.model.meta.get("calendarCadence", {}).get("resultConfirmed", false) and app.model.get("live") == null
	_check(confirmed, "The confirmed result releases the remaining days of the week")
	if not confirmed: return false
	for day in 7:
		if not await _settle_required_meetings(): return false
		if not await _advance_world_day(): return false
		if int(app.model.meta.week) == week + 1:
			journey.weeks_closed += 1
			return true
	_check(false, "The match week closes after the final calendar day")
	return false

func _world_match(expected_competition: String) -> bool:
	if not await _reach_world_match_day(): return false
	await _settle_required_meetings()
	var next: Variant = app.model.get("next")
	_check(next is Dictionary and next.get("competitionId") == expected_competition,"Actual fixture: " + expected_competition)
	if not next is Dictionary or next.get("competitionId") != expected_competition: return false
	if not app.model.selection.valid:
		await _ask("auto_lineup")
		if not app.model.selection.valid:
			if not await _ask("promote_cover",{"confirmed":true}): return false
			# Accord du directeur, 04/12 : depuis #1521 la feuille se recompose après les renforts.
			if not await _ask("auto_lineup"): return false
	if not await _ask("begin_match"): return false
	await continue_match_phase(app, get_tree(), _check, "pre")
	app.timer.stop()
	app._navigate("Match")
	await _capture("monde-match-" + expected_competition)
	if not await _ask("delegate"): return false
	_check(app.model.live is Dictionary and app.model.live.finished,"Native rugby match finishes: " + expected_competition)
	if not await _ask("finish_round"): return false
	if not await _close_world_match_week(): return false
	await _settle_required_meetings()
	var recorded: bool = app.model.history.any(func(r): return r.get("competitionId") == expected_competition and r.get("pair", []).has(app.model.club.id) and r.get("stats") is Array)
	_check(recorded,"Competition-specific result and match statistics recorded")
	return recorded

func _world_creation(club_id: int, league: String, edition: String = "world") -> bool:
	app.selected_club = club_id
	app.pack_manager.creation_mode = edition
	app._navigate("Création")
	await _settle()
	if not _press_named("CreationDivision_" + league): return false
	await _settle()
	if not _press_named("CreationClub" + str(club_id)): return false
	await _settle()
	var replacing: bool = app._has_career()
	if app.find_child("CreationNext",true,false) != null:
		if not _press_named("CreationNext"): return false
		await _settle()
	await _settle_idle()
	if not _press_named("CreationStart"): return false
	if replacing:
		await _settle()
		_confirm()
	await _wait()
	var created: bool = app.model.get("club") is Dictionary and int(app.model.club.id) == club_id and app.model.meta.mode == "world" and app.model.meta.get("edition","world") == edition
	_check(created,"World career created through actual club picker")
	if created: await _settle_required_meetings()
	return created

func _world_reception() -> void:
	var pack := OS.get_environment("CD_GODOT_WORLD_PACK")
	_check(not pack.is_empty() and FileAccess.file_exists(pack),"Private world pack supplied to the disposable test profile")
	if pack.is_empty() or not FileAccess.file_exists(pack): return
	if not await _ask("pack_inspect",{"path":pack,"mode":"world"}): return
	var preview: Dictionary = app.model.packs.preview
	_check(int(preview.counts.clubs) == 58 and int(preview.counts.players) == int(app.model.meta.worldDatabase.playerCount) and int(preview.counts.staff) >= 808,"Full world pack reconciled with bundled catalogue")
	if not await _ask("pack_install",{"path":pack,"digest":preview.digest}): return
	if not await _ask("pack_select",{"id":preview.id,"scope":"creation","mode":"world"}): return
	if not await _world_creation(30,"prem"): return
	_check(app.model.packs.career == preview.id and FileAccess.file_exists(app.model.club.get("logoPath","")),"Installed real club logo selected by default in the test career")
	_check(app.model.staff.teams.size() == 58 and app.model.leagues.size() == 6,"World staff and all competitions exposed")
	_check(app.model.squad.any(func(p): return FileAccess.file_exists(p.get("portraitPath",""))),"Actual squad portrait assets resolve on disk")
	for resolution in _resolutions([Vector2i(1280,720),Vector2i(1600,900),Vector2i(1920,1080),Vector2i(2560,1440)]):
		await _resize_window(resolution)
		for route_name in ["Création","Bureau","Effectif","Calendrier","Classements","Staff"]:
			app._navigate(route_name)
			await _capture("monde-" + route_name.to_lower() + "-" + str(resolution.x))
	if not await _world_match("prem"): return
	if not await _world_creation(40,"urc"): return
	if not await _world_match("urc"): return
	var euro := OS.get_environment("CD_GODOT_WORLD_EURO_EXPORT")
	var final_doc := OS.get_environment("CD_GODOT_WORLD_FINAL_EXPORT")
	_check(FileAccess.file_exists(euro) and FileAccess.file_exists(final_doc),"Both exact-season career checkpoints supplied")
	if not FileAccess.file_exists(euro) or not FileAccess.file_exists(final_doc): return
	if not await _ask("import",{"text":FileAccess.get_file_as_string(euro)}): return
	if not await _world_match("champions"): return
	# Exercise the actual file picker handler, not just the engine import command.
	var file := FileAccess.open(final_doc,FileAccess.READ)
	if file == null: return
	var final_size := file.get_length()
	file.close()
	_check(final_size > 8 * 1024 * 1024,"World season checkpoint exceeds the historical limit")
	app.open_file(true)
	app.file_dialog.hide()
	app.file_dialog.file_selected.emit(final_doc)
	await _settle()
	_confirm()
	await _wait()
	_check(app.bridge.last_response_ok and app.model.meta.canAdvanceSeason,"File picker restores a finished world season")
	if not app.model.meta.canAdvanceSeason: return
	if not await _ask("next_season",{"confirmed":true}): return
	await _settle_required_meetings()
	_check(int(app.model.meta.season)==2 and app.model.archives.seasons.size()==1,"Interseason, promotions and European qualification run in the exported app")
	app._navigate("Classements")
	await _capture("monde-intersaison-2560")
	world_reception={"passed":failures.is_empty(),"pack":preview.counts,"competitions_played":["prem","urc","champions"],"season_export_bytes":final_size,"second_season":int(app.model.meta.season)}

func _pacific_reception() -> void:
	var pack := OS.get_environment("CD_GODOT_PACIFIC_PACK")
	var final_doc := OS.get_environment("CD_GODOT_PACIFIC_FINAL_EXPORT")
	var complete := OS.get_environment("CD_GODOT_PACIFIC_EXPECT_COMPLETE") == "1"
	_check(FileAccess.file_exists(pack) and FileAccess.file_exists(final_doc), "Pack and completed Pacific career supplied")
	if not FileAccess.file_exists(pack) or not FileAccess.file_exists(final_doc): return
	app.pack_manager.creation_mode = "world-pacific"
	app._navigate("Création")
	await _settle()
	_check(app.pack_manager.mode("creation") == "world-pacific", "Pacific workshop uses its reception catalogue")
	app.pack_manager.open("creation")
	await _settle()
	app.pack_manager.picker.file_selected.emit(pack)
	if not await _wait(): return
	var preview: Dictionary = app.pack_manager.preview()
	_check(not preview.is_empty(), "File picker inspects the Pacific archive in its own edition")
	if preview.is_empty(): return
	var counts: Dictionary = preview.counts
	_check(int(counts.clubs) == 68 and int(counts.logos) == 68 and int(counts.players) == 3589 and int(counts.staff) == 947, "Pacific pack has the exact merged catalogues")
	if complete:
		_check(int(counts.official + counts.synthetic) == 3589 and int(counts.staffOfficial + counts.staffSynthetic) == 947, "All player and staff portraits resolve in the release pack")
	app.pack_manager.install()
	if not await _wait() or not app.bridge.last_response_ok:
		_check(false,"Pacific pack installs through the native pack page")
		return
	app.pack_manager.select(preview.id,"creation")
	if not await _wait() or not app.bridge.last_response_ok:
		_check(false,"Pacific pack is selected for creation")
		return
	if not await _world_creation(58,"srp","world-pacific"): return
	_check(app.model.meta.worldCatalogue.size() == 58 and app.model.meta.pacificCatalogue.size() == 68 and app.model.leagues.size() == 7, "Both editions and five domestic leagues stay distinct")
	_check(app.model.packs.career == preview.id and FileAccess.file_exists(app.model.club.get("logoPath","")) and app.model.staff.teams.size() == 68, "Real club identity and staff are attached to the career")
	_check(app.model.squad.any(func(p): return FileAccess.file_exists(p.get("portraitPath",""))), "Squad has decoded pack portraits")
	for resolution in _resolutions([Vector2i(1280,720),Vector2i(1600,900),Vector2i(1920,1080),Vector2i(2560,1440)]):
		await _resize_window(resolution)
		for route_name in ["Création","Bureau","Effectif","Calendrier","Classements","Rivalités","Staff"]:
			app._navigate(route_name)
			await _capture("pacifique-" + route_name.to_lower() + "-" + str(resolution.x))
			if route_name == "Création":
				var list := app.find_child("CreationClubsScroll",true,false) as ScrollContainer
				var last := app.find_child("CreationClub67",true,false) as Button
				_check(last != null and list != null and list.get_global_rect().encloses(last.get_global_rect()), "All ten Pacific clubs are visible without changing page at " + str(resolution.x))
	app._navigate("Rivalités")
	await _settle()
	if not await _reach_world_match_day(): return
	_check(int(app.model.meta.week) == 23 and app.model.next is Dictionary and app.model.next.date == "2027-02-13", "Preparation stops before the first official match of the selected Pacific club")
	if not await _world_match("srp"): return
	var file := FileAccess.open(final_doc,FileAccess.READ)
	if file == null:
		_check(false, "Pacific checkpoint readable")
		return
	var final_size := file.get_length()
	file.close()
	_check(final_size > 8 * 1024 * 1024 and final_size <= 16 * 1024 * 1024,"Pacific checkpoint uses the world transport limit")
	app.open_file(true)
	app.file_dialog.hide()
	app.file_dialog.file_selected.emit(final_doc)
	await _settle()
	_confirm()
	await _wait()
	_check(app.bridge.last_response_ok and app.model.meta.canAdvanceSeason and app.model.meta.edition == "world-pacific", "Native file picker loads the completed Pacific season")
	if not app.model.meta.canAdvanceSeason: return
	if not await _ask("next_season",{"confirmed":true}): return
	await _settle_required_meetings()
	_check(int(app.model.meta.season) == 2 and app.model.archives.seasons.size() == 1 and app.model.leagues.size() == 7, "Pacific season two and annual European qualification are live")
	if not await _ask("export"): return
	var before: Dictionary = JSON.parse_string(app.model.meta.exportText).state
	before.erase("identityPack")
	if not await _ask("pack_select",{"id":preview.id,"scope":"career","mode":"world-pacific"}): return
	_check(app.model.packs.career == preview.id, "Pacific pack can be attached in an existing career")
	if not await _ask("export"): return
	var after: Dictionary = JSON.parse_string(app.model.meta.exportText).state
	after.erase("identityPack")
	_check(before == after, "Changing presentation keeps all simulation state")
	app._navigate("Classements")
	await _capture("pacifique-intersaison-2560")
	world_reception = {"passed":failures.is_empty(),"edition":"world-pacific","pack":counts,"pack_complete_requested":complete,"competitions_played":["srp"],"season_export_bytes":final_size,"second_season":int(app.model.meta.season)}

func _finish() -> void:
	if not press_choices.is_empty(): _durable_press_literals()
	app.closing = true
	app.timer.stop()
	var voice_player_present := false
	var voice_muted := false
	if coach_voice_observing:
		var same_speech: bool = is_instance_valid(app.coach) and is_instance_valid(app.coach.speech) and app.coach.speech.get_instance_id() == coach_speech_instance
		_check(same_speech, "The same Gabi speech instance was observed throughout the executable receipt")
		if same_speech:
			# Depuis le 19/12/2026 la voix est active par défaut : son lecteur existe toujours. Coupée par le joueur au début du
			# parcours (_coach_reception), elle doit le rester toute la saison : aucun départ, réglage toujours en place.
			voice_player_present = is_instance_valid(app.coach.speech.player)
			voice_muted = app.coach.speech.muted and app.user_preferences.data.get("gabi_voice", true) == false
			_check(voice_player_present, "Gabi's recorded voice keeps its player")
			_check(voice_muted, "Gabi's voice stays cut in settings until shutdown")
			_check(not app.coach.speech.speaking and coach_voice_events.starts == 0 and coach_voice_events.ends == 0, "Gabi remained silent throughout the complete receipt before shutdown: " + str(coach_voice_events))
	if is_instance_valid(app.coach): app.coach.destroy()
	await get_tree().process_frame
	if coach_voice_observing:
		coach_reception.merge({"starts":coach_voice_events.starts,"ends":coach_voice_events.ends,"player_present":voice_player_present,"voice_muted":voice_muted,"observation":"From QA startup through coach destruction"},true)
		_check(coach_voice_events.starts == 0 and coach_voice_events.ends == 0, "No Gabi speech event occurred during shutdown")
	if is_instance_valid(app.soundscape): app.soundscape.dispose()
	app.bridge.stop()
	var deadline:=Time.get_ticks_msec()+NativeEngineBridge.STOP_GRACE_MS+500
	while app.bridge.child_pid>0 and Time.get_ticks_msec()<deadline:await get_tree().process_frame
	_check(app.bridge.child_pid<=0,"Owned worker stopped")
	var final_club:Dictionary=app.model.club if app.model.get("club") is Dictionary else {}
	var result:Dictionary={"passed":failures.is_empty(),"checks":checks,"failures":failures,"mode":"fresh","data_dir":str(app.model.get("meta",{}).get("dataDir","")),"native_display":DisplayServer.get_name(),"captures":captures,"pid":OS.get_process_id(),"engine_pid":engine_pid,"executable":OS.get_executable_path(),"season":app.model.get("meta",{}).get("season"),"club":final_club.get("id"),"coach":coach_reception,"layout":layout_reception}
	result.systems = systems_reception
	result.files = file_reception
	result.native06 = native06_reception
	result.world = world_reception
	result.journey = journey
	result.press_literals = press_literals
	if not captures.is_empty():
		var file:=FileAccess.open(captures.path_join("report.json"),FileAccess.WRITE)
		if file!=null:file.store_string(JSON.stringify(result,"\t"));file.close()
	print(JSON.stringify(result))
	get_tree().quit(0 if failures.is_empty() else 1)

func _key_action(control: Control) -> void:
	_check(is_instance_valid(control) and control.is_visible_in_tree(), "Native06 keyboard target is visible")
	if not is_instance_valid(control) or not control.is_visible_in_tree(): return
	control.grab_focus()
	await _settle()
	_check(control.has_focus(), "Native06 action has keyboard focus: " + str(control.name))
	var ancestor := control.get_parent()
	while ancestor != null and ancestor != app:
		if ancestor is ScrollContainer:
			_check(ancestor.get_global_rect().encloses(control.get_global_rect()), "Native06 keyboard action fits its real scroll viewport: " + str(control.name))
		ancestor = ancestor.get_parent()
	for down in [true,false]:
		var event := InputEventKey.new(); event.keycode = KEY_ENTER; event.pressed = down
		Input.parse_input_event(event)
		await get_tree().process_frame
	await _settle()

func _key_text(line: LineEdit, text: String) -> void:
	line.grab_focus(); await _settle()
	# Enter ends editing in Godot 4.7 while retaining focus. Re-enter by keyboard.
	if not line.is_editing(): await _key_action(line)
	line.select_all()
	for character in text:
		for down in [true,false]:
			var event := InputEventKey.new()
			event.keycode = character.unicode_at(0); event.unicode = character.unicode_at(0); event.pressed = down
			Input.parse_input_event(event)
			await get_tree().process_frame
	await _settle()

func _native06_reception() -> void:
	var initial_failures := failures.size()
	_check(is_instance_valid(app.soundscape) and app.soundscape_ready and app.sound_profile_loaded, "Native06 sound manager and actual profile are loaded")
	if not is_instance_valid(app.soundscape): return
	var assets: Array[String] = []
	for id in app.soundscape.ASSETS:
		var path: String = "res://audio/assets/" + str(app.soundscape.ASSETS[id])
		var stream: AudioStreamWAV = AudioStreamWAV.load_from_file(path) if OS.has_feature("editor") and FileAccess.file_exists(path) else ResourceLoader.load(path) as AudioStreamWAV
		_check(stream != null and stream.get_length() > 0, "Native06 exported WAV decodes: " + str(id))
		if stream != null: assets.append(str(id))
	_check(assets.size() == 6, "Native06 all six original WAVs received")
	app._navigate("Bureau"); await _settle()
	# Bureau dessiné (maquette validée, #1369) : plus de lien « Mon carnet personnel » ; le carnet de carrière s'ouvre
	# alors par son point d'entrée (office.gd) et la suite vérifie toujours l'enregistrement au clavier.
	var lien_carnet := app.root_content.find_child("OpenCoachNotebook",true,false) as Control
	if lien_carnet != null: await _key_action(lien_carnet)
	else:
		print("SKIP Native06 notebook link: drawn Bureau has no notebook link")
		preload("res://ui/immersive08/office.gd").open_notebook(app); await _settle()
	var popup: AcceptDialog = app.get_node_or_null("CoachNotebook")
	_check(popup != null and popup.visible, "Native06 notebook opens from Bureau")
	if popup == null: return
	var editor: TextEdit = popup.find_child("CoachNoteText",true,false)
	editor.text = "Mon cap de réception : avancer ensemble. 😀"; editor.text_changed.emit()
	await _key_action(popup.find_child("CoachNoteSave",true,false)); await _wait(); await _settle()
	_check(app.bridge.last_response_ok and app.model.clubLife.coachNotebook.entries.any(func(row): return row.target == "career" and row.text == editor.text), "Native06 career note reaches the actual worker")
	popup.hide(); popup.queue_free(); await _settle()
	var player_id: String = str(app.model.squad[0].id)
	app.selected_player = player_id
	app.management_ui.profile_tab = 0
	app._navigate("Effectif"); await _settle()
	var full_profile := app.root_content.find_child("OpenPlayerFull",true,false) as Button
	# Effectif dessiné : le nom du joueur ouvre sa fiche complète (décision de Léo du 19/11, tests/godot-immersive08.gd).
	if full_profile == null: full_profile = app.root_content.find_child("SquadOpenPlayer_"+player_id.validate_node_name(),true,false) as Button
	if full_profile != null:
		await _key_action(full_profile)
		await _settle()
	await _key_action(app.root_content.find_child("OpenPlayerCoachNote",true,false))
	popup = app.get_node_or_null("CoachNotebook")
	_check(popup != null and popup.visible, "Native06 player note opens from Overview by keyboard")
	if popup == null: return
	_check(str(popup.get("_target")) == player_id, "Native06 player note uses the current stable ID")
	editor = popup.find_child("CoachNoteText",true,false)
	editor.text = "Mon repère personnel sur ce joueur."; editor.text_changed.emit()
	await _key_action(popup.find_child("CoachNoteSave",true,false)); await _wait(); await _settle()
	_check(app.bridge.last_response_ok and app.model.clubLife.coachNotebook.entries.any(func(row): return row.target == player_id and row.text == editor.text), "Native06 player note is persisted by ID")
	popup.hide(); popup.queue_free(); await _settle()
	await _ask("export")
	var before: String = app.model.meta.exportText
	var directory: String = str(app.model.meta.dataDir)
	var private_before := FileAccess.get_file_as_bytes(directory.path_join("donnees.json"))
	var interface_before := FileAccess.get_file_as_bytes(directory.path_join("interface.json")) if FileAccess.file_exists(directory.path_join("interface.json")) else PackedByteArray()
	var master_gain := AudioServer.get_bus_volume_linear(0)
	var master_mute := AudioServer.is_bus_mute(0)
	for resolution in _resolutions([Vector2i(1280,720),Vector2i(1600,900),Vector2i(1920,1080)]):
		await _resize_window(resolution)
		app.preferences_window(); await _settle()
		var dialog: AcceptDialog = app.get_node("PreferencesDialog")
		var tabs: TabContainer = dialog.find_child("PreferencesTabs",true,false)
		_check(tabs != null and tabs.get_tab_count() == 4, "Native06 four compact settings tabs")
		var client := Rect2i(Vector2i.ZERO, Vector2i(get_tree().root.get_visible_rect().size))
		var dialog_bounds := Rect2i(dialog.position, dialog.size)
		_check(dialog.visible and client.encloses(dialog_bounds), "Native06 settings fit the actual client: " + str(dialog_bounds))
		_check(dialog.find_child("PreferencesScroll",true,false) == null, "Native06 settings need no global scroll")
		var groups := [["PreferencesMotion","PreferencesCamera","PreferencesQuality","PreferencesReset"],["PreferencesInterfaceVolume","PreferencesStadiumVolume"],["PreferencesFullscreen","PreferencesWindowed"]]
		for index in 3:
			tabs.current_tab = index; await _settle()
			for id: String in groups[index]:
				var control: Control = dialog.find_child(id,true,false)
				_check(control.is_visible_in_tree() and Rect2(Vector2.ZERO,Vector2(dialog.size)).encloses(control.get_global_rect()), "Native06 setting is entirely visible: " + id)
			tabs.get_tab_bar().grab_focus()
			_check(tabs.get_tab_bar().has_focus(), "Native06 tab bar accepts keyboard focus")
			dialog.get_ok_button().grab_focus()
			_check(dialog.get_ok_button().has_focus() and dialog.get_ok_button().is_visible_in_tree(), "Native06 settings can be closed from every tab")
		tabs.current_tab = 1; await _settle()
		var interface_volume: SpinBox = dialog.find_child("PreferencesInterfaceVolume",true,false)
		var stadium_volume: SpinBox = dialog.find_child("PreferencesStadiumVolume",true,false)
		for pair in [[interface_volume,"interface_volume"],[stadium_volume,"stadium_volume"]]:
			var field: SpinBox = pair[0]
			var line := field.get_line_edit()
			var previous: int = app.soundscape.preferences.get_value(pair[1])
			await _key_text(line,"0")
			_check(app.soundscape.preferences.get_value(pair[1]) == previous, "Native06 sound typing does not write before commit")
			await _key_action(line)
			_check(app.soundscape.preferences.get_value(pair[1]) == 0 and int(field.value) == 0, "Native06 sound zero commits from keyboard")
			_check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Interface" if pair[1] == "interface_volume" else "Stade")), "Native06 zero really mutes its independent bus")
			await _key_text(line,"36" if pair[1] == "interface_volume" else "26")
			await _key_action(line)
			_check(app.soundscape.preferences.get_value(pair[1]) == (36 if pair[1] == "interface_volume" else 26), "Native06 sound volume commits from keyboard: " + str(pair[1]) + "=" + str(app.soundscape.preferences.get_value(pair[1])) + ", text=" + line.text)
		dialog.hide(); dialog.queue_free(); await _settle()
	var reloaded = preload("res://audio/sound_preferences.gd").new()
	_check(reloaded.load_profile(directory) and reloaded.get_value("interface_volume") == 36 and reloaded.get_value("stadium_volume") == 26, "Native06 sound.json reloads both persisted channels")
	_check((FileAccess.get_file_as_bytes(directory.path_join("interface.json")) if FileAccess.file_exists(directory.path_join("interface.json")) else PackedByteArray()) == interface_before, "Native06 sound settings leave interface.json byte exact")
	_check(is_equal_approx(AudioServer.get_bus_volume_linear(0),master_gain) and AudioServer.is_bus_mute(0) == master_mute, "Native06 sound settings preserve Master gain and mute")
	await _ask("export")
	_check(app.model.meta.exportText == before and FileAccess.get_file_as_bytes(directory.path_join("donnees.json")) == private_before, "Native06 local sound UI leaves career and RNG bytes exact")
	native06_reception = {"passed":failures.size() == initial_failures,"assets":assets,"notes_by_id":true,"settings_tabs":3,"sound_independent":true,"sound_volumes":reloaded.data.duplicate(true)}
