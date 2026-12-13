extends SceneTree
const ContextualFlow = preload("helpers/contextual_flow.gd")
const ZONES := ["repos", "normal", "intense", "infirmerie"]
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
func director() -> Node: return app.contextual_director
func token(id: String) -> String: return "ObserveToken_"+key(id)
func tokens(zone: String) -> Array:
	var z:=found("ObserveZone_"+zone)
	return [] if z==null else z.find_children("ObserveToken_*","Button",true,false)
func in_zone(id: String, zone: String) -> bool:
	return tokens(zone).any(func(t: Node): return str(t.name)==token(id))
func first_mobile(zone: String) -> String:
	for p: Dictionary in squad():
		if float(p.get("injury",0))<=0 and in_zone(str(p.id),zone): return str(p.id)
	return ""
func open_room() -> void:
	app.Immersive.open_training(app); await settle()
	await click("ContextualObserveTraining")
	check(director().kind=="training" and found("ObservePitch")!=null,"« Voir l'entraînement » ouvre le terrain en 2D")
func layout(width: int, height: int, capture: bool = false) -> void:
	root.size=Vector2i(width,height); await settle(); director().view._dessiner(); await settle(); await settle()
	var screen:=Rect2(Vector2.ZERO,root.get_visible_rect().size).grow(2)
	for id: String in ["ObserveHeader","ObservePitch","ObserveSettings","ObserveClose","TrainingPerform"]:
		var c:=found(id)
		check(c!=null and screen.encloses(c.get_global_rect()),"%d : %s dans l'écran %s" % [width,id,str(c.get_global_rect()) if c!=null else "absent"])
	var pitch:=found("ObservePitch").get_global_rect()
	var settings:=found("ObserveSettings")
	if width<1600: check(settings.get_global_rect().position.y>=pitch.end.y,"%d : réglages sous le terrain" % width)
	else: check(settings.get_global_rect().position.x>=pitch.end.x,"%d : réglages à droite" % width)
	var box:Control=settings.get_child(0)
	var need:=box.get_combined_minimum_size()*box.scale
	check(need.x<=settings.size.x+1 and need.y<=settings.size.y+1,"%d : réglages entiers (%s dans %s)" % [width,str(need),str(settings.size)])
	var total:=0
	for zone: String in ZONES:
		var z:=found("ObserveZone_"+zone)
		check(z!=null and screen.encloses(z.get_global_rect()),"%d : zone %s dans l'écran" % [width,zone])
		total+=tokens(zone).size()
		var scroll:=found("ObserveScroll_"+zone) as ScrollContainer
		if scroll!=null: check(scroll.get_child(0).get_combined_minimum_size().y<=scroll.size.y+1,"%d : zone %s sans défilement (%d / %d)" % [width,zone,int(scroll.get_child(0).get_combined_minimum_size().y),int(scroll.size.y)])
	check(total==squad().size(),"%d : tout l'effectif sur le terrain (%d / %d)" % [width,total,squad().size()])
	var cut: Array[String]=[]
	for zone: String in ZONES:
		for l: Label in found("ObserveZone_"+zone).find_children("*","Label",true,false):
			if l.get_theme_font("font").get_string_size(l.text,HORIZONTAL_ALIGNMENT_LEFT,-1,l.get_theme_font_size("font_size")).x>l.size.x+1.5: cut.append(l.text)
	check(cut.is_empty(),"%d : texte coupé %s" % [width,str(cut.slice(0,8))])
	var folder:=OS.get_environment("CD_CAPTURE_DIR")
	if capture and not folder.is_empty():
		DirAccess.make_dir_recursive_absolute(folder)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("observer-%d.png" % width))
func stop_app() -> void:
	app.closing=true
	app.timer.stop()
	if is_instance_valid(app.coach): app.coach.destroy()
	if is_instance_valid(app.soundscape): app.soundscape.dispose()
	app.bridge.stop()
	var until:=Time.get_ticks_msec()+3500
	while app.bridge.child_pid>0 and Time.get_ticks_msec()<until: await process_frame
	app.queue_free()
	await settle()
func start_app() -> void:
	app=load("res://main.tscn").instantiate(); root.add_child(app)
	app.coach.speech.set_muted(true)
	var until:=Time.get_ticks_msec()+30000
	while app.model.is_empty() and Time.get_ticks_msec()<until: await process_frame
	app.timer.stop()
func run() -> void:
	root.size=Vector2i(1920,1080)
	await start_app()
	await command("new_career",{"mode":"world-champ","club":29})
	await ContextualFlow.settle_club_meetings(app,self,check)
	app.coach.profile.data.enabled=false
	app.coach.close()
	await open_room()
	check(director().view.find_children("*","SubViewport",true,false).is_empty(),"Plus de 3D")
	await layout(1920,1080)

	# Cliqué-déposé à la vraie souris : Collectif -> Récupération -> Intensif -> Collectif.
	var id:=first_mobile("normal")
	check(not id.is_empty(),"Un joueur valide au Collectif")
	await glisser(token(id),"ObserveZone_repos")
	check(player(id).loadPlan=="repos" and in_zone(id,"repos"),"Glisser vers Récupération")
	check(director().active() and director().kind=="training","Glisser n'ouvre pas la fiche")
	await glisser(token(id),"ObserveZone_intense")
	check(player(id).loadPlan=="intense" and in_zone(id,"intense"),"Glisser vers Intensif")
	await glisser(token(id),"ObserveZone_normal")
	check(player(id).loadPlan in ["normal","collective"] and in_zone(id,"normal"),"Glisser vers Collectif")
	await glisser(token(id),"ObserveZone_infirmerie")
	check(float(player(id).get("injury",0))<=0 and in_zone(id,"normal"),"L'infirmerie n'est pas une cible")

	# Un blessé (posé dans le modèle affiché) : à l'infirmerie, qui n'est pas une source.
	var hurt:=first_mobile("normal")
	var before:=str(player(hurt).get("loadPlan",""))
	player(hurt)["injury"]=3
	director().sync(); await settle()
	check(in_zone(hurt,"infirmerie"),"Blessé à l'infirmerie")
	var a:=centre(found(token(hurt))); var b:=centre(found("ObserveZone_intense"))
	await motion(a,false,a); await mouse(a,true); await motion(b,true,a)
	check(not root.gui_is_dragging(),"Un blessé ne se glisse pas")
	await mouse(b,false); await attendre()
	check(str(player(hurt).get("loadPlan",""))==before and in_zone(hurt,"infirmerie"),"Charge du blessé inchangée")
	player(hurt)["injury"]=0
	director().sync(); await settle()

	# Plan du staff : un clic l'applique ; la salle reste ouverte.
	await click("TrainingRoomPlan_relever")
	check(app.bridge.last_response_ok and director().kind=="training" and not tokens("intense").is_empty(),"Plan de la relève appliqué")
	await layout(1280,720,true)
	var small:=first_mobile("normal")
	await glisser(token(small),"ObserveZone_repos")
	check(player(small).loadPlan=="repos" and in_zone(small,"repos"),"1280 : cliqué-déposé")
	await layout(2560,1440,true)
	await layout(1920,1080,true)

	# Clic sur un visage : la fiche.
	var named:=first_mobile("normal")
	await click(token(named))
	check(not director().active() and app.route=="Effectif" and app.selected_player==named,"Clic sur un visage : fiche du joueur (%s, %s)" % [app.route,str(app.selected_player)])

	# Enregistrement : la charge choisie à la souris survit au redémarrage.
	await command("save")
	await stop_app()
	await start_app()
	await attendre()
	check(str(player(small).get("loadPlan",""))=="repos","Charge enregistrée")
	await open_room()
	# La charge choisie ici est celle des zones et celle de la séance lancée.
	await click("TrainingMode_intense")
	check(str(app.management_ui.immersive_training.get("mode",""))=="intense" and not tokens("intense").is_empty(),"Charge intensive choisie : les zones suivent")
	await click("TrainingPerform"); await attendre()
	check(str(app.model.meta.get("training",""))=="intense" and bool(app.model.meta.get("trained",false)),"La séance lancée est bien intensive (%s)" % str(app.model.meta.get("training")))
	print("OBSERVER ENTRAINEMENT : ",checks," contrôles ; ",failures.size()," échec(s)")
	await stop_app()
	quit(0 if failures.is_empty() else 1)
