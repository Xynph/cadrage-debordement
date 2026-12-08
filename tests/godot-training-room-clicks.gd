extends SceneTree
## Observer la préparation, réglages de séance : Godot réel + worker réel, carrière Monde. Tuiles Aptes / Blessés /
## Chargés, avis du préparateur, charge, priorité, plans du staff. Le terrain : godot-observer-entrainement.
const ContextualFlow = preload("helpers/contextual_flow.gd")
var app: Control
var director: Node
var checks := 0
var failures: Array[String] = []
func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok: failures.append(message); printerr("FAIL: ",message)
func settle() -> void:
	for frame in 8: await process_frame
func wait_engine() -> void:
	var until:=Time.get_ticks_msec()+30000
	while app.waiting and Time.get_ticks_msec()<until: await process_frame
	app.timer.stop()
	await settle()
func command(id: String, payload: Dictionary = {}) -> void:
	check(app._command(id,payload),"Commande acceptée · "+id)
	await wait_engine()
	check(not app.waiting and app.bridge.last_response_ok,"Worker réel · "+id)
func view() -> Control: return director.view
func found(id: String) -> Control: return view().find_child(id,true,false) as Control if is_instance_valid(view()) else null
func click(point: Vector2) -> void:
	var move:=InputEventMouseMotion.new(); move.position=point; move.global_position=point
	Input.parse_input_event(move); await process_frame
	for down: bool in [true,false]:
		var event:=InputEventMouseButton.new(); event.button_index=MOUSE_BUTTON_LEFT; event.pressed=down; event.position=point; event.global_position=point
		Input.parse_input_event(event); await process_frame
	await settle()
func click_control(control: Control, label: String) -> void:
	check(control!=null and control.is_visible_in_tree(),"Présent et visible · "+label)
	if control!=null: await click(control.get_global_rect().get_center())
## Signal `pressed` du bouton.
func press(control: Control, label: String) -> void:
	check(control is BaseButton and control.is_visible_in_tree(),"Bouton présent et visible · "+label)
	if control is BaseButton: (control as BaseButton).pressed.emit()
	await settle()
func open_room() -> void:
	director.open_training(); await settle()
	check(director.kind=="training" and found("ObservePitch")!=null,"Salle d'entraînement ouverte")
func run() -> void:
	root.size=Vector2i(1920,1080)
	app=load("res://main.tscn").instantiate(); root.add_child(app)
	app.coach.speech.set_muted(true)
	var until:=Time.get_ticks_msec()+30000
	while app.model.is_empty() and Time.get_ticks_msec()<until: await process_frame
	app.timer.stop()
	await command("new_career",{"mode":"world-champ","club":102})
	await ContextualFlow.settle_club_meetings(app,self,check)
	app.coach.close()
	director=app.contextual_director
	await open_room()
	# Filtres : ils estompent les autres joueurs, le deuxième clic les rend.
	for f in ["blesses","aptes","charges"]:
		await click_control(found("TrainingRoomFilter_"+f),"filtre "+f)
		check(str(view().get_meta("filtre_groupe",""))==f,"Filtre "+f+" actif")
		await click_control(found("TrainingRoomFilter_"+f),"filtre "+f+" (retour)")
		check(str(view().get_meta("filtre_groupe",""))=="","Filtre "+f+" retiré")
	# Avis du préparateur : pastille d'état du moteur (pas de phrase), clic -> Effectif & 23.
	var avis:=found("TrainingAdvice")
	check(avis!=null and str(app.model.decisions.training.get("adviceState",{}).get("kind","")) in ["pret","charge","fatigue"],"Avis du préparateur en pastille d'état")
	if avis!=null:
		await press(avis.get_meta("bouton"),"avis du préparateur")
		check(not director.active() and app.route=="Effectif","Avis du préparateur -> Effectif & 23 (%s)" % app.route)
	await open_room()
	# Charge : une tuile par mode, le choix est coché et part avec la séance ; priorités : tuiles, choix du moteur.
	for mode in ["repos","intense","normal"]:
		await press(found("TrainingMode_"+mode).get_meta("bouton"),"charge "+mode)
		check(str(view().mode_choisi)==mode,"Charge %s choisie" % mode)
	var focus:=found("TrainingFocus_conquete")
	check(focus!=null and found("TrainingFocusGrid").get_child_count()==app.model.decisions.training.collective.options.size(),"Une tuile par priorité")
	if focus!=null:
		await press(focus.get_meta("bouton"),"priorité Conquête")
		await wait_engine()
		check(str(app.model.decisions.training.collective.selected)=="conquete","Priorité Conquête retenue par le moteur")
	await press(found("TrainingMaintain").get_meta("bouton"),"Maintenir les réglages")
	check(found("TrainingMaintain")==null and view().maintained,"Réglages gardés")
	var seance:=found("TrainingPerform") as Button
	check(seance!=null and not seance.disabled and seance.get_theme_stylebox("normal").bg_color!=preload("res://ui/charte.gd").DORE,"Effectuer la séance : bouton principal, pas doré")
	# Plans du staff : pilules = répartition du moteur, clic = plan appliqué par le worker.
	var plans: Array = app.model.clubLife.clubSupport.training.plans
	check(plans.size()==3,"Trois plans du staff projetés")
	for plan: Dictionary in plans:
		var tuile:=found("TrainingRoomPlan_"+str(plan.key))
		check(tuile!=null,"Tuile du plan "+str(plan.key))
		if tuile==null: continue
		var attendues:=0
		for mode in ["repos","normal","intense"]:
			if int(plan.get("effectiveCounts",{}).get(mode,0))>0: attendues+=1
		var split:=tuile.find_child("TrainingPlanSplit",true,false)
		check(split!=null and split.get_child_count()==attendues,"Plan %s : %d pilule(s) du moteur" % [plan.key,attendues])
	await click_control(found("TrainingRoomPlan_proteger"),"plan Protéger le XV")
	await wait_engine()
	check(app.bridge.last_response_ok and not bool(app.model.meta.get("trained",false)),"Plan appliqué sans lancer la séance")
	finish()
func finish() -> void:
	print("TRAINING ROOM CLICKS : ",checks," contrôles ; ",failures.size()," échec(s)")
	if app!=null: app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
