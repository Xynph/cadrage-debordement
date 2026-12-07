extends SceneTree
const ContextualFlow = preload("helpers/contextual_flow.gd")
const BoardTalk = preload("res://ui/contextual/board_discussion.gd")
# Production main scene and exported worker only. Persistent meeting decisions
# must be accepted before the corresponding full-screen scene can continue.
var app: Control
var director: Node
var failures: Array[String] = []
var checks := 0
var directory := OS.get_environment("CD_THREE_ROOMS_ARTIFACTS")
var fixtures := OS.get_environment("CD_THREE_ROOMS_FIXTURES")
var dimensions_to_check: Array[Vector2i] = [Vector2i(1280,720),Vector2i(1600,900)]
var progress_phase := ""

func _initialize() -> void: call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		printerr("THREE ROOMS FAIL: " + message)

func settle() -> void:
	for i in 8: await process_frame

func progress(event: String, details: Dictionary = {}) -> void:
	if OS.get_environment("CD_THREE_ROOMS_PROGRESS") != "1": return
	var values := {"event":event,"phase":progress_phase,"ticks_ms":Time.get_ticks_msec()}
	if is_instance_valid(app):
		values.merge({"waiting":app.waiting,"last_command":app.last_command,"last_response_ok":app.bridge.last_response_ok,"request_id":app.bridge._next_id,"worker_pid":app.bridge.child_pid,"error":app.last_error})
	values.merge(details)
	print("THREE_ROOMS_PROGRESS ", JSON.stringify(values))

func wait_command(command: String, refusal: bool = false) -> void:
	var started := Time.get_ticks_msec()
	var deadline := started + 30000
	var next_progress := started + 5000
	while app.waiting and Time.get_ticks_msec() < deadline:
		if Time.get_ticks_msec() >= next_progress:
			progress("waiting", {"command":command,"elapsed_ms":Time.get_ticks_msec() - started})
			next_progress += 5000
		await process_frame
	progress("wait_finished", {"command":command,"elapsed_ms":Time.get_ticks_msec() - started})
	check(not app.waiting, "Real worker answered " + command)
	check(bool(app.bridge.last_response_ok) != refusal, "Production response for " + command)
	app.timer.stop()
	await settle()
	app.timer.stop()

func ask(command: String, payload: Dictionary = {}, refusal: bool = false) -> void:
	var started := Time.get_ticks_msec()
	if OS.get_environment("CD_THREE_ROOMS_PROGRESS") == "1":
		progress("dispatch", {"command":command,"import_bytes":str(payload.get("text", "")).to_utf8_buffer().size() if command == "import" else 0})
	var accepted: bool = app._command(command, payload)
	progress("dispatched", {"command":command,"accepted":accepted,"dispatch_ms":Time.get_ticks_msec() - started})
	await wait_command(command, refusal)
	progress("command_finished", {"command":command,"elapsed_ms":Time.get_ticks_msec() - started})

func prepare_match_day() -> bool:
	for day in 40:
		if not await ContextualFlow.settle_club_meetings(app, self, check): return false
		var cadence: Dictionary = app.model.meta.get("calendarCadence", {})
		if cadence.is_empty() or cadence.get("matchReady", false):
			check(app.model.get("next") is Dictionary, "Actual fixture exists on the permitted kickoff day")
			return app.model.get("next") is Dictionary
		check(cadence.get("canAdvance", false), "Actual calendar permits the next preparation day")
		if not cadence.get("canAdvance", false): return false
		await ask("advance_day", {"fromDate":app.model.meta.calendarToday})
		if not app.bridge.last_response_ok: return false
	check(false, "Actual calendar reaches kickoff within forty preparation days")
	return false

func start_app() -> void:
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var deadline := Time.get_ticks_msec() + 30000
	while (app.model.is_empty() or app.waiting) and Time.get_ticks_msec() < deadline: await process_frame
	check(not app.model.is_empty(), "Actual main scene is connected to its owned worker")
	app.timer.stop()
	var maximize := Callable(app, "_keep_filled_display")
	if root.size_changed.is_connected(maximize): root.size_changed.disconnect(maximize)
	if root.focus_entered.is_connected(maximize): root.focus_entered.disconnect(maximize)
	root.mode = Window.MODE_WINDOWED
	root.size = dimensions_to_check[0]
	await settle()
	check(root.size == dimensions_to_check[0], "Actual client area is exactly " + str(dimensions_to_check[0]))
	director = app.find_child("ContextualDirector", true, false)
	check(director != null, "Production contextual director is installed")

func stop_app() -> void:
	if not is_instance_valid(app): return
	app.closing = true
	app.timer.stop()
	if is_instance_valid(app.coach): app.coach.destroy()
	if is_instance_valid(app.soundscape): app.soundscape.dispose()
	app.bridge.stop()
	var deadline := Time.get_ticks_msec() + 3500
	while app.bridge.child_pid > 0 and Time.get_ticks_msec() < deadline: await process_frame
	check(app.bridge.child_pid <= 0, "Owned production worker is stopped and released")
	app.queue_free()
	await process_frame
	await process_frame

func checkpoint() -> Dictionary:
	await ask("export")
	return {"text":str(app.model.meta.exportText), "bytes":FileAccess.get_file_as_bytes(str(app.model.meta.dataDir).path_join("donnees.json"))}

func same_checkpoint(before: Dictionary, message: String) -> void:
	var after := await checkpoint()
	check(after.text == before.text, message + " preserves state, receipts, RNG and clock")
	check(after.bytes == before.bytes, message + " preserves every saved byte")

func saved_state() -> Dictionary:
	await ask("export")
	return JSON.parse_string(str(app.model.meta.exportText)).state

func fixture_text(name: String) -> String:
	return FileAccess.get_file_as_string(fixtures.path_join(name + ".json"))

func meeting() -> Dictionary:
	var value: Variant = app.model.get("clubLife", {}).get("clubMeetings", {}).get("scene")
	return value if value is Dictionary else {}

func player(id: String) -> Dictionary:
	for person: Dictionary in app.model.get("squad", []):
		if str(person.id) == id: return person
	return {}

func medical_row(id: String) -> Dictionary:
	for person: Dictionary in app.model.get("clubLife", {}).get("clubSupport", {}).get("medical", {}).get("players", []):
		if str(person.id) == id: return person
	return {}

func refused(command: String, payload: Dictionary = {}) -> void:
	var before := await checkpoint()
	await ask(command, payload, true)
	check(director.error_label.is_visible_in_tree() and not director.error_label.text.is_empty(), "Refusal is visible inside the mandatory room")
	no_global_modal()
	await same_checkpoint(before,"Refused " + command)

func pending_guards(kind: String) -> void:
	var id := str(meeting().id)
	var before := await checkpoint()
	director.close_room()
	app._navigate("Effectif")
	director.open_training()
	await settle()
	check(director.active() and director.kind == kind and str(meeting().id) == id, "Navigation, close and another room cannot bypass " + kind)
	await same_checkpoint(before,"Attempted local scene bypass")
	await refused("club_meeting_continue",{"meetingId":id})
	await refused("club_meeting_continue",{"meetingId":id,"completed":true})
	await refused("begin_match")
	await refused("tick",{"steps":1})
	if kind != "medical": await refused("train")
	else: await refused("club_board_priority",{"context":app.model.clubLife.clubStrategy.context,"key":"finances"})

func check_continue(name: String, completed: bool) -> void:
	var button: BaseButton = director.view.find_child(name,true,false)
	check(button != null if completed else button == null or button.disabled, "Continue is unavailable until the authoritative decision is completed")
	if button != null:
		check(button.disabled != completed,"Continue reflects authoritative completion")
		assert_visible_action(name)

func restart_meeting(id: String, completed: bool) -> void:
	var before := await checkpoint()
	await ask("save")
	var saved := await checkpoint()
	check(JSON.parse_string(before.text).state == JSON.parse_string(saved.text).state,"Saving the scene does not invent a decision")
	await stop_app()
	await start_app()
	check(str(meeting().get("id","")) == id and bool(meeting().get("completed",false)) == completed,"Actual worker restart restores pending/completed meeting exactly")
	await same_checkpoint(saved,"Worker restart")

func capture_room(kind: String, continue_name: String) -> void:
	for resolution in dimensions_to_check:
		root.size = resolution
		await settle()
		room_check(kind,resolution)
		assert_visible_action(continue_name)
		await capture(kind + "-" + str(resolution.x))
	root.size = dimensions_to_check[0]
	await settle()

## Conférence en un clic par question (choix A de Léo, 23/11/2026, #1202) : chaque réponse est dite au clic et la
## dernière publie. On répond à toutes les questions sauf la dernière ; la dernière reste à cliquer par l'appelant.
func answer_press() -> Dictionary:
	var data: Dictionary = app.model.clubLife.press
	var answers: Array = []
	var questions: Array = data.conference.questions
	for index in questions.size():
		var question: Dictionary = questions[index]
		check(not str(question.journalist.id).is_empty() and not str(question.journalist.name).is_empty(),"Question has its actual projected journalist")
		director.view._select_question(index)
		await settle()
		var shown: Label = director.view.find_child("PressQuestion", true, false)
		check(shown != null and str(shown.text).contains(str(question.question)),"Current full question is the real worker projection")
		var answer: Dictionary = question.answers[0]
		answers.append({"questionId":question.id,"answerId":answer.id})
		if index < questions.size() - 1:
			press_button("PressAnswer_" + str(question.id) + "_" + str(answer.id))
			await settle()
	check(director.view.choices.size() == questions.size() - 1,"Every real question but the last has one said answer")
	return {"context":data.context.duplicate(true),"answers":answers,"invitationId":data.conference.invitationId}

func visible_confirmation() -> ConfirmationDialog:
	for dialog in app.find_children("*","ConfirmationDialog",true,false):
		if dialog.visible: return dialog
	return null

func open_press_mail(invitation_id: String, completed: bool = false) -> bool:
	if app.route == "Accueil":
		var resume: Button = app.root_content.find_child("EntryResume", true, false)
		check(resume != null and resume.is_visible_in_tree() and not resume.disabled, "A saved career has a visible Resume action")
		if resume == null or resume.disabled or not resume.is_visible_in_tree(): return false
		resume.pressed.emit()
		await settle()
	var inbox_visible: bool = app.route == "Réception" and not director.active() and app.root_content.is_visible_in_tree()
	check(inbox_visible, "A pending or published press appointment leaves Réception visible until its mail is opened")
	if not inbox_visible: return false
	# L'ancienne route Presse ouvre la Revue de presse de Compétitions (accord de Léo via le directeur, 30/11 : #1420), mais la
	# conférence reste derrière son courrier.
	app._navigate("Presse")
	await settle()
	check(app.route == "Classements" and not director.active(), "Direct navigation to Presse opens the press review without starting the meeting")
	check(app.body.find_child("PressSubmit", true, false) == null and app.body.find_child("PressAnswer_*", true, false) == null, "Direct navigation to Presse cannot bypass its mail")
	app._navigate("Réception")
	await settle()
	check(app.body.find_child("InboxOpenPressInvitation", true, false) == null, "The conference action is absent before opening the mail")
	var mail: Button
	for row: Button in app.body.find_children("*", "Button", true, false):
		if row.get_meta("message_id", "") == invitation_id:
			mail = row
			break
	check(mail != null and mail.is_visible_in_tree() and not mail.disabled, "Réception contains the exact persisted press mail")
	if mail == null or mail.disabled or not mail.is_visible_in_tree(): return false
	mail.pressed.emit()
	await settle()
	check(app.route == "Réception" and not director.active(), "Reading the press mail still leaves Réception visible")
	var action: Button = app.body.find_child("InboxOpenPressInvitation", true, false)
	check(action != null and action.is_visible_in_tree() and not action.disabled, "Reading the press mail exposes its enabled conference action")
	if action == null or action.disabled or not action.is_visible_in_tree(): return false
	action.pressed.emit()
	await settle()
	var opened: bool = director.active() and director.kind == "press"
	check(opened and app.route == "Réception", "Only the mail action opens the press room over Réception")
	if opened: check_continue("PressReturn", completed)
	return opened

func press_flow() -> bool:
	await ask("new_career",{"mode":"common","club":29})
	check(meeting().get("kind") == "press" and not meeting().completed,"New career records its real press appointment")
	var id := str(meeting().id)
	var invitation_id := str(app.model.clubLife.press.conference.invitationId)
	if not await open_press_mail(invitation_id): return false
	await capture_room("press","PressAnswer_" + str(app.model.clubLife.press.conference.questions[0].id) + "_" + str(app.model.clubLife.press.conference.questions[0].answers[0].id))
	var before := await checkpoint()
	await ask("snapshot")
	await same_checkpoint(before,"Viewing/reading the press room")
	await pending_guards("press")
	await refused("club_meeting_ack",{"meetingId":id})
	await restart_meeting(id,false)
	if not await open_press_mail(invitation_id): return false
	var original := await checkpoint()
	var payload := await answer_press()
	await same_checkpoint(original,"Selecting local press answers")
	var stale: Dictionary = payload.duplicate(true)
	stale.context.week = int(stale.context.week) + 1
	await refused("press_conference",stale)
	check(director.view.choices.size() == payload.answers.size() - 1,"Worker refusal preserves the prepared answers")
	var last: Dictionary = payload.answers[payload.answers.size() - 1]
	# Envoi fiable (Léo, 24/11/2026) : disque réellement bloqué au premier envoi ; le jeu relance seul les mêmes
	# réponses dès que le disque répond, sans bouton, et la conférence n'est publiée qu'une fois.
	var history_before: int = app.model.clubLife.press.history.size()
	var blocked := block_disk()
	press_button("PressAnswer_" + str(last.questionId) + "_" + str(last.answerId))
	check(app.waiting and app.last_command == "press_conference","Publish uses actual public command bookkeeping")
	var all_disabled := true
	for control in director.overlay.find_children("*","BaseButton",true,false):
		if control.has_meta("contextual_enabled") and not control.disabled: all_disabled = false
	check(all_disabled,"Conference actions disable while the real worker is pending")
	await wait_command("press_conference", true)
	check(not app.bridge.last_response_ok and not meeting().completed,"Real disk failure refuses the first send")
	var answer_enabled := false
	for control in director.view.find_children("PressAnswer_*","BaseButton",true,false):
		if not control.disabled: answer_enabled = true
	check(director.view._request_in_flight and not answer_enabled,"Refused send stays pending, with no button to press")
	unblock_disk(blocked)
	var retry_deadline := Time.get_ticks_msec() + 20000
	while not (meeting().get("completed", false) and not app.waiting) and Time.get_ticks_msec() < retry_deadline: await process_frame
	await settle()
	check(app.bridge.last_response_ok and app.last_command == "press_conference","The game resends the conference by itself")
	check(app.model.clubLife.press.history.size() == history_before + payload.answers.size(),"Answers are published exactly once")
	check(str(director.error_label.text).is_empty() or not director.error_label.is_visible_in_tree(),"No refusal phrase remains after the automatic resend")
	check(str(meeting().id) == id and meeting().completed,"Accepted conference authoritatively completes the persisted press appointment")
	check(app.model.clubLife.press.lastOutcome.context == payload.context,"Outcome is from this real career context")
	var history_size: int = app.model.clubLife.press.history.size()
	check_continue("PressReturn",true)
	await refused("press_conference",payload)
	await restart_meeting(id,true)
	if not await open_press_mail(invitation_id,true): return false
	check(app.model.clubLife.press.history.size() == history_size,"Completed restart does not replay any journalist answer")
	press_button("PressReturn")
	await wait_command("club_meeting_continue")
	check(meeting().get("kind") == "board" and str(meeting().get("id")) != id,"Continue advances to the next actual initial board appointment")
	await refused("club_meeting_continue",{"meetingId":id})
	return true

## Une réponse de la discussion avec la direction : un clic, aucune confirmation ; si elle décide, le vrai moteur répond.
func board_answer(id: String) -> void:
	var view: Control = director.view
	var reps: Array = BoardTalk.noeud(view._noeud, view._ctx).reponses
	var reponse: Dictionary = {}
	for r: Dictionary in reps:
		if str(r.id) == id: reponse = r
	check(not reponse.is_empty(), "Board talk offers " + id + " at " + str(view._noeud))
	press_button("BoardReply_" + id)
	await settle()
	check(visible_confirmation() == null, "One click answers " + id + ", without confirmation")
	var commande: String = {"priority":"club_board_priority","objective":"club_board_objective","project":"club_board_project"}.get(str(reponse.get("action", "")), "")
	if commande != "": await wait_command(commande)

## Parcourt la discussion jusqu'à la feuille : première réponse, sauf la contre-proposition (affichage seul).
func board_walk() -> void:
	var garde := 0
	while is_instance_valid(director.view) and director.view._noeud != "fin" and garde < 12:
		garde += 1
		var view: Control = director.view
		var reps: Array = BoardTalk.noeud(view._noeud, view._ctx).reponses
		var choix: Dictionary = reps[0]
		for r: Dictionary in reps:
			if str(r.get("action", "")) != "noeud" and bool(r.get("actif", true)) and str(r.id) != "rien":
				choix = r
				break
		await board_answer(str(choix.id))
	check(is_instance_valid(director.view) and director.view._noeud == "fin", "The board talk reaches the season sheet")

func board_flow() -> void:
	check(meeting().get("kind") == "board" and not meeting().completed,"Board appointment is automatically required")
	var id := str(meeting().id)
	check_continue("BoardRoomClose",false)
	await capture_room("board","BoardReply_ok")
	await pending_guards("board")
	await restart_meeting(id,false)
	var strategy: Dictionary = app.model.clubLife.clubStrategy
	var project: Dictionary = {}
	for offer: Dictionary in strategy.board.projectOptions:
		if not offer.used and float(strategy.finance.cash) >= float(offer.cost): project = offer; break
	check(not project.is_empty(),"A real offered board project is affordable from the actual club cash")
	if project.is_empty(): return
	var before := await checkpoint()
	await board_answer("ok")
	await same_checkpoint(before,"Display-only answer to the president")
	check(not meeting().completed,"A display-only answer cannot complete a mandatory decision")
	var key := "finances" if strategy.board.priority != "finances" else "performance"
	await board_answer(key)
	check(app.model.clubLife.clubStrategy.board.priority == key and meeting().completed,"Actual priority command is a completed decision, without client acknowledgement")
	# Jalons et projet : la discussion continue sur le rendez-vous déjà décidé (garde moteur assouplie, 07/12/2026).
	var cash_before := float(app.model.finance.cash)
	var garde := 0
	while director.view._noeud not in ["proj", "fin"] and garde < 8:
		garde += 1
		var reps: Array = BoardTalk.noeud(director.view._noeud, director.view._ctx).reponses
		var choix: Dictionary = reps[0]
		for r: Dictionary in reps:
			if str(r.get("action", "")) == "objective": choix = r; break
		await board_answer(str(choix.id))
		if str(choix.get("action", "")) == "objective":
			check(app.model.clubLife.clubStrategy.board.objectives.any(func(o: Dictionary): return o.type == choix.type and is_equal_approx(float(o.target), float(choix.target)) and int(o.deadline) == int(choix.deadline)),"Real milestone recorded: " + str(choix.type))
	check(director.view._noeud == "proj","The sporting director proposes the projects")
	await board_answer(str(project.id))
	check(float(app.model.finance.cash) == cash_before - float(project.cost),"Only the actual project cost is debited")
	check(meeting().completed and str(meeting().id) == id,"Board decisions stay on their authoritative appointment")
	check(app.model.clubLife.clubStrategy.board.projects.any(func(row: Dictionary): return row.kind == project.id),"Real project is present in the career record")
	await refused("club_board_project",{"context":strategy.context,"kind":project.id,"confirmed":true})
	await restart_meeting(id,true)
	check(director.view._noeud == "fin","A decided appointment reopens on its season sheet")
	check_continue("BoardRoomClose",true)
	press_button("BoardRoomClose")
	await wait_command("club_meeting_continue")
	check(meeting().is_empty(),"All introductory decisions are completed and continued")
	# A second real, validated pending board save exercises the priority path.
	await ask("import",{"text":fixture_text("board")})
	check(meeting().get("kind") == "board","Imported actual pending board appointment resumes automatically")
	await board_answer("ok")
	key = "finances" if app.model.clubLife.clubStrategy.board.priority != "finances" else "performance"
	await board_answer(key)
	check(app.model.clubLife.clubStrategy.board.priority == key and meeting().completed,"Actual priority command is a completed decision, without client acknowledgement")
	await board_walk()
	press_button("BoardRoomClose")
	await wait_command("club_meeting_continue")

func medical_flow() -> void:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(fixtures.path_join("meta.json")))
	var patient := str(meta.patientId)
	await ask("import",{"text":fixture_text("medical")})
	check(meeting().is_empty(),"Legacy import without the optional meeting namespace is not mutated by a read")
	var imported := await checkpoint()
	await ask("snapshot")
	await same_checkpoint(imported,"Reading imported availability facts")
	await ask("auto_lineup")
	check(meeting().get("kind") == "medical" and str(meeting().get("playerId")) == patient,"An actual management mutation schedules the factual injured player")
	var id := str(meeting().id)
	check(not meeting().ackAllowed and not meeting().completed,"Available injured case requires an actual medical protocol")
	await capture_room("medical","MedicalClose")
	await medical_names_whole()
	await pending_guards("medical")
	await restart_meeting(id,false)
	await refused("club_meeting_ack",{"meetingId":id})
	var rows: Array = director.view.find_children("MedicalPlayerRow_*","BaseButton",true,false)
	check(not rows.is_empty() and rows.all(func(row: BaseButton): return row.disabled),"The assigned patient cannot be switched away to bypass the meeting")
	var portrait: TextureRect = director.view.find_child("MedicalPlayerPortrait",true,false)
	check(portrait != null and str(portrait.get_meta("person_id")) == patient,"Medical portrait belongs to the actual assigned player")
	var before_player := player(patient).duplicate(true)
	# Charte du 30/11 (accord de Léo via le directeur) : le clic sur le suivi l'applique, plus de « Confirmer ».
	check(director.view.find_child("MedicalConfirmProtocol",true,false) == null,"No separate protocol confirmation button")
	press_button("MedicalProtocol_prudent")
	await wait_command("medical_protocol")
	check(medical_row(patient).protocol == "prudent" and meeting().completed,"Real protocol confirmation completes the correct patient's appointment")
	check(player(patient).injury == before_player.injury and player(patient).condition == before_player.condition and player(patient).physicalLoad == before_player.physicalLoad,"Confirming a protocol does not invent immediate recovery or conditioning")
	await restart_meeting(id,true)
	press_button("MedicalClose")
	await wait_command("club_meeting_continue")
	await medical_follow_up(patient)

func medical_follow_up(patient: String) -> void:
	# Training is a real mutation; it supplies a read-only medical follow-up.
	progress_phase = "medical_reimport_after_protocol_restart"
	await ask("import",{"text":fixture_text("medical")})
	progress_phase = "medical_training_after_reimport"
	await ask("train",{"mode":"repos"})
	check(meeting().get("kind") == "medical" and meeting().ackAllowed,"Actual completed training schedules a read-only factual medical follow-up")
	check(not app.model.clubLife.clubSupport.medical.available,"Worker medical decision flags are unavailable after real training")
	var confirm: Button = director.view.find_child("MedicalProtocol_standard",true,false)
	check(confirm == null or confirm.disabled,"Protocol cannot be changed when actual medical flags forbid it")
	var id := str(meeting().id)
	await refused("medical_protocol",{"context":app.model.clubLife.clubSupport.context,"id":patient,"protocol":"standard"})
	var readonly := await checkpoint()
	# La prise de connaissance se fait à la sortie : « CONTINUER » l'enregistre puis referme la salle.
	press_button("MedicalClose")
	await wait_command("club_meeting_ack")
	await wait_medical_left(id)
	check(str(meeting().get("id","")) != id,"Explicit acknowledgement completes the actual read-only follow-up")
	var acknowledged := await saved_state()
	var prior: Dictionary = JSON.parse_string(readonly.text).state
	check(acknowledged.clubs == prior.clubs,"Acknowledging facts gives no injury, condition or load gain")
	# A recorded return stage allows acknowledging the actual current plan.
	await ask("import",{"text":fixture_text("return")})
	await ask("auto_lineup")
	check(meeting().get("kind") == "medical" and meeting().ackAllowed and medical_row(patient).stage == "reprise","Actual recorded return stage supports its explicit current-plan acknowledgement")
	var return_player := player(patient).duplicate(true)
	press_button("MedicalLoad_repos")
	await wait_command("set_player_load")
	check(player(patient).loadPlan == "repos" and not meeting().completed,"Actual reprise load choice is applied but does not bypass the required conversation acknowledgement")
	check(player(patient).injury == return_player.injury and player(patient).condition == return_player.condition and player(patient).physicalLoad == return_player.physicalLoad,"Changing a return load plan alone gives no physical recovery gain")
	var return_id := str(meeting().id)
	await refused("club_meeting_continue",{"meetingId":return_id})
	press_button("MedicalClose")
	await wait_command("club_meeting_ack")
	await wait_medical_left(return_id)
	check(str(meeting().get("id","")) != return_id,"Return plan acknowledgement is persisted by the worker")

## Vraie salle, vrai effectif, de 720p à 1440p : chaque nom de la liste et du dossier est écrit en entier (jamais rogné
## ni remplacé par « … »), son (i) reste dans sa ligne.
func medical_names_whole() -> void:
	var sizes: Array[Vector2i] = []
	sizes.append_array(dimensions_to_check)
	for extra in [Vector2i(1920,1080), Vector2i(2560,1440)]:
		if not sizes.has(extra): sizes.append(extra)
	for resolution in sizes:
		root.size = resolution
		await settle()
		var names: Array = director.view.find_children("MedicalPlayerName_*","Button",true,false)
		check(names.size() == app.model.squad.size(),"Every real squad player has a name in the medical list at " + str(resolution))
		var whole := true
		for button: Button in names:
			var row: Control = button.get_parent()
			while row != null and not str(row.name).begins_with("MedicalPlayerRow_"): row = row.get_parent()
			var info: Control = null
			for child in button.get_children():
				if str(child.name).begins_with("CarteJoueurInfo_"): info = child
			var fits := not button.clip_text and button.text.length() > 0 and button.size.x + 0.5 >= button.get_minimum_size().x
			if row != null: fits = fits and button.get_global_rect().end.x <= row.get_global_rect().end.x + 0.5 and (info == null or info.get_global_rect().end.x <= row.get_global_rect().end.x + 0.5)
			if not fits:
				whole = false
				printerr("MEDICAL NAME CUT: ", button.text, " at ", resolution)
		check(whole,"No medical list name is clipped at " + str(resolution))
		var dossier: Button = director.view.find_child("MedicalDossierName",true,false)
		check(dossier != null and not dossier.clip_text and dossier.size.x + 0.5 >= dossier.get_minimum_size().x,"Dossier name is whole at " + str(resolution))
		if resolution.x >= 1920: await capture("medical-" + str(resolution.x))
	root.size = dimensions_to_check[0]
	await settle()
	# Clic sur un nom = fiche complète posée sur la salle ; Échap la referme et l'on reste à l'infirmerie.
	var first_name: Button = director.view.find_child("MedicalDossierName",true,false)
	if first_name != null:
		first_name.pressed.emit()
		await settle()
		check(director.view.find_child("MedicalPlayerSheetCanvas",true,false) != null and director.active() and director.kind == "medical","Name click opens the full sheet over the medical room")
		check(preload("res://ui/petite_fenetre.gd").fermer_derniere(self),"Escape closes the full sheet first")
		await settle()
		check(director.view.find_child("MedicalPlayerSheet",true,false) == null and director.active() and director.kind == "medical","Closing the sheet keeps the medical room open")

## « CONTINUER » sur un suivi à prendre en compte : le moteur enregistre la prise de connaissance, puis la salle se
## referme d'elle-même (club_meeting_continue, refusé par le moteur tant que l'échange n'est pas terminé).
func wait_medical_left(id: String) -> void:
	var deadline := Time.get_ticks_msec() + 30000
	while (app.waiting or str(meeting().get("id", "")) == id) and Time.get_ticks_msec() < deadline:
		await process_frame
	check(not app.waiting and str(meeting().get("id", "")) != id,"Real worker answered club_meeting_continue after acknowledgement")

func priorities_and_context() -> void:
	await ask("import",{"text":fixture_text("board")})
	var prior_id := str(meeting().id)
	await ask("new_career",{"mode":"common","club":28})
	check(meeting().get("kind") == "press" and int(meeting().context.club) == 28 and str(meeting().id) != prior_id,"New career invalidates the previous club's appointment and records its own conversation")
	check(app.route == "Réception" and not director.active(),"Changing clubs requires opening the new press mail")
	await ask("import",{"text":fixture_text("baseline")})
	check(meeting().is_empty() and not director.active(),"Import restores exactly the saved completed meetings without an old ghost room")
	# Current-match priority is tested with a real pending pre-match scene.
	await ask("train",{"mode":"repos"})
	check(meeting().is_empty(),"Completed same-context meeting receipts are not re-created by training")
	if not await prepare_match_day(): return
	await ask("auto_lineup")
	if not await ContextualFlow.settle_club_meetings(app, self, check): return
	await ask("begin_match")
	check(director.kind == "locker" and app.model.clubLife.matchTalks.scene.phase == "pre","Actual match talk remains above all three management rooms")
	var before := await checkpoint()
	for kind in ["press","medical","board"]: director.open_room(kind)
	await settle()
	check(director.kind == "locker" and not app.root_content.is_visible_in_tree(),"No room navigation can replace the real match immersion")
	await same_checkpoint(before,"Room attempts during real match")

func press_button(name: String) -> void:
	var button: BaseButton = director.view.find_child(name, true, false)
	check(button != null and not button.disabled and button.is_visible_in_tree(), "Current scene exposes enabled " + name)
	if button != null and not button.disabled: button.pressed.emit()

func no_global_modal() -> void:
	for dialog in app.find_children("*", "AcceptDialog", true, false):
		check(not dialog.visible, "A global modal cannot obscure the contextual conversation")

func room_check(kind: String, resolution: Vector2i) -> void:
	check(root.size == resolution, "Actual client area equals requested " + str(resolution))
	check(director.active() and director.kind == kind, "Active full-screen meeting is " + kind)
	check(not app.root_content.is_visible_in_tree(), "Management shell hidden during " + kind)
	check(not app.coach.is_visible_in_tree(), "Coach hidden during " + kind)
	check(director.overlay.get_global_rect().size.distance_to(Vector2(resolution)) < 1.0, "Meeting covers the full application")
	if kind == "board":
		# Point avec la direction : discussion 2D avec les cinq dirigeants, plus de salle 3D (Léo, 07/12/2026).
		check(director.view.find_child("BoardRoomToile", true, false) != null, "Board meeting is the 2D talk with the directors")
		check(director.view.find_children("*", "SubViewport", true, false).is_empty(), "No 3D room behind the board talk")
		no_global_modal()
		return
	if kind == "press":
		# Salle de presse : la photo de la page Presse, plein cadre, sans salle 3D (Léo, 25/11/2026).
		var photo: TextureRect = director.view.find_child("PressRoomPhoto", true, false)
		check(photo != null and photo.texture != null and photo.get_meta("immersive_art", "") == "press-room", "Press meeting stands on the press-room photograph")
		if photo != null: check(photo.get_global_rect().position.distance_to(Vector2.ZERO) < 1.0 and photo.size.distance_to(Vector2(resolution)) < 1.0, "Press photograph covers the full client area")
		check(director.view.find_children("*", "SubViewport", true, false).is_empty(), "No 3D room behind the press conference")
		no_global_modal()
		return
	var container: SubViewportContainer = director.view.find_child("ContextualRoomViewport", true, false)
	check(container != null and container.stretch, "Meeting renders an actual native room viewport")
	if container != null:
		check(container.get_global_rect().position.distance_to(Vector2.ZERO) < 1.0 and container.size.distance_to(Vector2(resolution)) < 1.0, "3D room covers the full client area")
		var viewport: SubViewport = container.get_child(0)
		check(viewport.size == resolution and viewport.get_child_count() > 0, "3D pixels and geometry follow actual client resolution")
		var room: Node3D = viewport.get_child(0)
		check(room != null and room.get_child_count() > 10, "Room is actual native geometry, not a still image")
		check(room.get("club").get("name", "") == app.model.club.get("presentation", {}).get("name", app.model.club.get("name", "")), "Physical room resolves the current club identity")
	no_global_modal()

func assert_visible_action(name: String) -> void:
	var button: BaseButton = director.view.find_child(name, true, false)
	check(button != null and button.is_visible_in_tree(), "Meeting action remains visible: " + name)
	if button != null:
		check(Rect2(Vector2.ZERO,Vector2(root.size)).encloses(button.get_global_rect()), "Meeting action fits without leaving the application: " + name)

func capture(name: String) -> void:
	if directory.is_empty() or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image.get_size() == root.size, "Capture has the exact tested client dimensions")
	check(image.save_png(directory.path_join(name + ".png")) == OK, "Saved real rendered meeting " + name)

func finish() -> void:
	await stop_app()
	var report := {"checks":checks,"failures":failures,"real_worker":true,"display":DisplayServer.get_name(),"invented_sporting_results":false}
	if not OS.get_environment("CD_THREE_ROOMS_FLOW_PHASE").is_empty():
		report["diagnostic_phase"] = OS.get_environment("CD_THREE_ROOMS_FLOW_PHASE")
	if not directory.is_empty():
		var file := FileAccess.open(directory.path_join("report.json"),FileAccess.WRITE)
		if file != null: file.store_string(JSON.stringify(report,"  ")); file.close()
	print("THREE_ROOMS_FLOW ",JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)

func run() -> void:
	if OS.get_environment("CD_GODOT_DATA_DIR").is_empty() or fixtures.is_empty():
		printerr("Three-room QA requires explicit disposable career and validated fixture paths")
		quit(1)
		return
	AudioServer.set_bus_mute(0,true)
	if OS.get_environment("QA_RESOLUTION") == "2560x1440": dimensions_to_check = [Vector2i(2560,1440)]
	if not directory.is_empty(): DirAccess.make_dir_recursive_absolute(directory)
	await start_app()
	if director == null:
		await finish()
		return
	var phase := OS.get_environment("CD_THREE_ROOMS_FLOW_PHASE")
	if not phase.is_empty():
		# Diagnostic slices still use the real app/worker and all assertions in the
		# selected flow. Their caller supplies a copied disposable starting profile.
		check(phase in ["medical", "medical-follow-up"], "Known diagnostic three-room phase")
		if phase == "medical": await medical_flow()
		elif phase == "medical-follow-up":
			var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(fixtures.path_join("meta.json")))
			var patient := str(meta.patientId)
			check(meeting().is_empty() and medical_row(patient).get("protocol") == "prudent" and not app.model.meta.get("trained", false), "Diagnostic resumes the actual closed prudent-protocol checkpoint before reimport")
			await medical_follow_up(patient)
		await finish()
		return
	if not await press_flow():
		await finish()
		return
	await board_flow()
	await medical_flow()
	await priorities_and_context()
	await finish()

## Disque bloqué pour de vrai : dossiers à la place du secours et du journal d'actions (originaux mis à l'abri).
func block_disk() -> Dictionary:
	var dir := str(app.model.meta.dataDir)
	var saved := {}
	for name in ["donnees-precedentes.json", "journal-actions.jsonl"]:
		var path := dir.path_join(name)
		if FileAccess.file_exists(path):
			saved[path] = FileAccess.get_file_as_bytes(path)
			check(DirAccess.remove_absolute(path) == OK, "Disk fixture sets aside " + name)
		check(DirAccess.make_dir_absolute(path) == OK, "Disk fixture blocks " + name)
	return {"dir":dir, "saved":saved}

func unblock_disk(blocked: Dictionary) -> void:
	for name in ["donnees-precedentes.json", "journal-actions.jsonl"]:
		var path := str(blocked.dir).path_join(name)
		check(DirAccess.remove_absolute(path) == OK, "Disk fixture unblocks " + name)
		if blocked.saved.has(path):
			var file := FileAccess.open(path, FileAccess.WRITE)
			file.store_buffer(blocked.saved[path])
			file.close()
