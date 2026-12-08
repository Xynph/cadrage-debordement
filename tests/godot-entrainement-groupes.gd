extends SceneTree
const ContextualFlow = preload("helpers/contextual_flow.gd")
const LISTES := ["repos", "normal", "intense"]
var app: Control
var checks := 0
var failures: Array[String] = []
func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok: failures.append(message); printerr("FAIL: ",message)
func settle() -> void:
	for frame in 8: await process_frame
func attendre() -> void:
	await settle()
	var until:=Time.get_ticks_msec()+30000
	while app.waiting and Time.get_ticks_msec()<until: await process_frame
	app.timer.stop()
	await settle()
func command(id: String, payload: Dictionary = {}) -> void:
	check(app._command(id,payload),"Commande de préparation acceptée · "+id)
	await attendre()
func found(id: String) -> Control: return app.find_child(id,true,false) as Control
func mouse(point: Vector2, down: bool) -> void:
	var e:=InputEventMouseButton.new(); e.button_index=MOUSE_BUTTON_LEFT; e.pressed=down; e.position=point; e.global_position=point
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(e); await process_frame
func motion(point: Vector2, held: bool, previous: Vector2) -> void:
	var e:=InputEventMouseMotion.new(); e.position=point; e.global_position=point; e.relative=point-previous
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(e); await process_frame
func centre(c: Control) -> Vector2: return c.get_global_transform_with_canvas()*(c.size/2.0)
func click(id: String) -> void:
	var c:=found(id)
	check(c!=null and c.is_visible_in_tree(),"Présent et visible · "+id)
	if c==null: return
	var p:=centre(c)
	await motion(p,false,p); await mouse(p,true); await mouse(p,false)
	await attendre()
func glisser(from_id: String, to_id: String) -> void:
	var a:=found(from_id); var b:=found(to_id)
	check(a!=null and b!=null,"Glisser : %s vers %s présents" % [from_id,to_id])
	if a==null or b==null: return
	var p:=centre(a); var q:=centre(b)
	await motion(p,false,p); await mouse(p,true)
	var last:=p
	for i in range(1,9):
		var m:=p.lerp(q,i/8.0)
		await motion(m,true,last); last=m
	check(root.gui_is_dragging(),"Le joueur suit la souris · "+from_id)
	await mouse(q,false)
	await attendre()
func squad() -> Array: return app.model.get("squad",[])
func player(id: String) -> Dictionary:
	for p: Dictionary in squad():
		if str(p.id)==id: return p
	return {}
func key(id: String) -> String: return id.replace(":","_")
func rows(list: String) -> Array:
	var column:=found("TrainingList_"+list)
	return [] if column==null else column.find_children("TrainingRow_*","Control",true,false)
func first_mobile(list: String) -> String:
	for row: Control in rows(list):
		var id:=str(row.get_meta("player_id"))
		if float(player(id).get("injury",0))<=0: return id
	return ""
func in_list(id: String, list: String) -> bool:
	return rows(list).any(func(row: Control): return str(row.get_meta("player_id"))==id)
func layout(width: int, height: int, capture: bool = false) -> void:
	root.size=Vector2i(width,height); await settle(); app._render(); await settle(); await settle()
	var screen:=Rect2(Vector2.ZERO,root.get_visible_rect().size).grow(2)
	var total:=0
	for list: String in LISTES:
		var column:=found("TrainingList_"+list)
		check(column!=null and screen.encloses(column.get_global_rect()),"%d : liste %s dans l'écran" % [width,list])
		total+=rows(list).size()
	check(total==squad().size(),"%d : tout l'effectif réparti (%d / %d)" % [width,total,squad().size()])
	if rows("normal").is_empty():
		check(false,"%d : écran Groupes absent, arrêt" % width); app.bridge.stop(); quit(1); await process_frame; return
	var grid:GridContainer=rows("normal")[0].get_parent()
	check(grid.columns==(1 if width<1920 else 2),"%d : colonnes de la liste Normal" % width)
	# Aucun texte coupé : noms des joueurs, titres, plans.
	var cut: Array[String]=[]
	var zones: Array=[]
	for list: String in LISTES: zones.append(found("TrainingList_"+list))
	for plan: Dictionary in app.model.clubLife.clubSupport.training.plans: zones.append(found("TrainingPlanTile_"+str(plan.key)))
	zones.append(found("TrainingGroupWatch"))
	for zone: Control in zones:
		for l: Label in zone.find_children("*","Label",true,false):
			if l.get_theme_font("font").get_string_size(l.text,HORIZONTAL_ALIGNMENT_LEFT,-1,l.get_theme_font_size("font_size")).x>l.size.x+1.5: cut.append(l.text)
	# Les postes très longs peuvent s'abréger en petite fenêtre ; rien d'autre.
	check(cut.is_empty(),"%d : texte coupé %s" % [width,str(cut.slice(0,8))])
	var folder:=OS.get_environment("CD_CAPTURE_DIR")
	if capture and not folder.is_empty():
		DirAccess.make_dir_recursive_absolute(folder)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("groupes-%d.png" % width))
func run() -> void:
	root.size=Vector2i(1920,1080)
	app=load("res://main.tscn").instantiate(); root.add_child(app)
	app.coach.speech.set_muted(true)
	var until:=Time.get_ticks_msec()+30000
	while app.model.is_empty() and Time.get_ticks_msec()<until: await process_frame
	app.timer.stop()
	await command("new_career",{"mode":"world-champ","club":29})
	await ContextualFlow.settle_club_meetings(app,self,check)
	app.coach.profile.data.enabled=false
	app.coach.close()
	app.Immersive.open_training(app); await settle()
	app.find_child("ImmersiveTraining",true,false)._open_tab(1); await settle()
	await layout(1920,1080)

	# Plan du staff : un clic l'applique.
	await click("SupportTraining_proteger")
	var plan: Dictionary={}
	for candidate: Dictionary in app.model.clubLife.clubSupport.training.plans:
		if candidate.key=="proteger": plan=candidate
	var gaps:=0
	for row: Dictionary in plan.get("players",[]):
		var p:=player(str(row.id))
		if float(p.get("injury",0))<=0 and str(p.get("loadPlan",""))!=str(row.plan): gaps+=1
	check(gaps==0,"Plan « Protéger le XV » appliqué (%d écarts)" % gaps)
	check(found("TrainingPlanOn_proteger")!=null and found("SupportTraining_proteger")==null,"Plan marqué « En place »")

	# Flèches : Normal -> Repos -> Normal -> Intensif.
	var id:=first_mobile("normal")
	check(not id.is_empty(),"Un joueur valide en Normal")
	await click("TrainingLeft_"+key(id))
	check(player(id).loadPlan=="repos" and in_list(id,"repos"),"Flèche gauche : joueur au repos")
	check(found("TrainingLeft_"+key(id))==null,"Pas de flèche gauche en Repos")
	await click("TrainingRight_"+key(id))
	check(player(id).loadPlan in ["normal","collective"] and in_list(id,"normal"),"Flèche droite : retour en Normal")
	await click("TrainingRight_"+key(id))
	check(player(id).loadPlan=="intense" and in_list(id,"intense"),"Flèche droite : intensif")

	# Cliqué-déposé à la souris : Intensif -> Repos (liste), Repos -> Intensif (liste vide), Normal -> Repos.
	await glisser("TrainingName_"+key(id),"TrainingList_repos")
	check(app.route!="Effectif","Glisser n'ouvre pas la fiche")
	check(player(id).loadPlan=="repos" and in_list(id,"repos"),"Glisser vers Repos")
	await glisser("TrainingName_"+key(id),"TrainingList_intense")
	check(player(id).loadPlan=="intense" and in_list(id,"intense"),"Glisser vers la liste Intensif vide")
	await glisser("TrainingName_"+key(id),"TrainingList_normal")
	check(player(id).loadPlan in ["normal","collective"] and in_list(id,"normal"),"Glisser vers Normal")

	# Blessés : en Repos, sans flèche.
	for p: Dictionary in squad():
		if float(p.get("injury",0))<=0: continue
		check(in_list(str(p.id),"repos") and found("TrainingLeft_"+key(str(p.id)))==null and found("TrainingRight_"+key(str(p.id)))==null and found("TrainingInjured_"+key(str(p.id)))!=null,"Blessé affiché au repos, sans flèche")

	# Chiffre d'un plan : ses joueurs en petite fenêtre.
	await click("TrainingPlanPart_equilibrer_1")
	check(found("TrainingGroupPanel")!=null,"Chiffre du plan : liste des joueurs")
	await click("TrainingGroupClose")

	await layout(1280,720)
	var small:=first_mobile("normal")
	await click("TrainingLeft_"+key(small))
	check(player(small).loadPlan=="repos","1280 : flèche cliquable")
	await glisser("TrainingName_"+key(small),"TrainingList_normal")
	check(player(small).loadPlan in ["normal","collective"],"1280 : cliqué-déposé")
	# Captures : plan « relève » (des joueurs en Intensif) et quelques-uns au repos.
	await layout(1920,1080)
	await click("SupportTraining_relever")
	for i in 5: await click("TrainingLeft_"+key(first_mobile("normal")))
	await layout(1280,720,true)
	await layout(2560,1440,true)
	await layout(1920,1080,true)

	# Clic sur le nom : la fiche.
	var named:=first_mobile("normal")
	await click("TrainingName_"+key(named))
	check(app.route=="Effectif" and app.selected_player==named,"Clic sur le nom : fiche du joueur")
	print("ENTRAINEMENT GROUPES : ",checks," contrôles ; ",failures.size()," échec(s)")
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
