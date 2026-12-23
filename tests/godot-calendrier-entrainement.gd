extends SceneTree
const ContextualFlow = preload("helpers/contextual_flow.gd")
var app: Control
var C: Script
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
	check(app._command(id,payload),"Commande acceptée · "+id)
	await attendre()
func found(id: String) -> Control: return app.find_child(id,true,false) as Control
func view() -> Control: return found("TrainingCalendar")
func mouse(point: Vector2, down: bool) -> void:
	var e:=InputEventMouseButton.new(); e.button_index=MOUSE_BUTTON_LEFT; e.pressed=down; e.position=point; e.global_position=point
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(e); await process_frame
func motion(point: Vector2, held: bool, previous: Vector2) -> void:
	var e:=InputEventMouseMotion.new(); e.position=point; e.global_position=point; e.relative=point-previous
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(e); await process_frame
func centre(c: Control) -> Vector2: return c.get_global_transform_with_canvas()*(c.size/2.0)
func click_at(p: Vector2) -> void:
	await motion(p,false,p); await mouse(p,true); await mouse(p,false)
	await attendre()
func click(id: String) -> void:
	var c:=found(id)
	check(c!=null and c.is_visible_in_tree(),"Présent et visible · "+id)
	if c==null: return
	await click_at(centre(c))
## Point au milieu de la case (jour, ligne).
func point_case(date: String, ligne: String) -> Vector2:
	var r: Rect2=view().jours[date].rects[ligne]
	return view().get_global_transform_with_canvas()*(r.get_center()*C.density)
## Glisse depuis `from_id` jusqu'à `q` ; `pendant` observe l'écran avant de lâcher.
func glisser(from_id: String, q: Vector2, pendant: Callable = Callable()) -> void:
	var a:=found(from_id)
	check(a!=null,"Glisser : %s présent" % from_id)
	if a==null: return
	var p:=centre(a)
	await motion(p,false,p); await mouse(p,true)
	var last:=p
	for i in range(1,9):
		var m:=p.lerp(q,i/8.0)
		await motion(m,true,last); last=m
	check(root.gui_is_dragging(),"La séance suit la souris · "+from_id)
	if pendant.is_valid(): pendant.call()
	await mouse(q,false)
	await attendre()
func camps() -> Dictionary: return app.model.calendarPlanning.camps
func jour(date: String) -> Dictionary:
	for s: Dictionary in camps().semaines:
		for j: Dictionary in s.jours:
			if j.date==date: return j
	return {}
func seance(date: String, ligne: String, label: String) -> Dictionary:
	for s: Dictionary in jour(date).get(ligne,[]):
		if s.label==label: return s
	return {}
func id_seance(s: Dictionary) -> String: return "TrainingSession_"+str(s.get("id","")).replace(":","_")
## Jours de la 2e semaine affichée, sans match, où `ligne` est libre.
func libres(ligne: String) -> Array:
	return camps().semaines[1].jours.filter(func(j: Dictionary): return j.match==null and j[ligne].size()<2).map(func(j: Dictionary): return str(j.date))
func vider(date: String) -> void:
	for ligne: String in ["avants","arrieres"]:
		while not jour(date).get(ligne,[]).is_empty():
			await command("calendar_session_remove",{"sessionId":jour(date)[ligne][0].id})
## Chaque ligne du libellé tient entre les marges (et l'icône) du bouton.
func texte_entier(b: Button, texte: String) -> bool:
	var boite:=b.get_theme_stylebox("normal")
	var reste:=b.size.x-boite.content_margin_left-boite.content_margin_right
	if b.icon!=null: reste-=b.get_theme_constant("icon_max_width")+b.get_theme_constant("h_separation")
	for ligne: String in texte.split("\n"):
		if b.get_theme_font("font").get_string_size(ligne,HORIZONTAL_ALIGNMENT_LEFT,-1,b.get_theme_font_size("font_size")).x>reste+1.5: return false
	return true
func layout(width: int, height: int, capture: bool = false) -> void:
	root.size=Vector2i(width,height); await settle(); app._render(); await settle(); await settle()
	var screen:=Rect2(Vector2.ZERO,root.get_visible_rect().size).grow(2)
	var v:=view()
	check(v!=null,"%d : calendrier affiché" % width)
	if v==null: return
	for id: String in ["TrainingWeek_0","TrainingWeek_1","TrainingPalette","TrainingFollowAssistant","TrainingCopyWeek","TrainingPriority","TrainingOpenGroups","ContextualObserveTraining","TrainingCalendarNext"]:
		var c:=found(id)
		check(c!=null and screen.encloses(c.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,c.size)),"%d : %s dans l'écran" % [width,id])
	for s: Dictionary in camps().seances:
		check(found("TrainingPalette_"+str(s.label).validate_node_name().replace(" ","_"))!=null,"%d : palette · %s" % [width,s.label])
	var cut: Array[String]=[]
	for l: Label in v.find_children("*","Label",true,false):
		if l.get_theme_font("font").get_string_size(l.text,HORIZONTAL_ALIGNMENT_LEFT,-1,l.get_theme_font_size("font_size")).x>l.size.x+1.5: cut.append(l.text)
	check(cut.is_empty(),"%d : texte coupé %s" % [width,str(cut.slice(0,8))])
	for id: String in ["TrainingCopyWeek","TrainingPriority","TrainingOpenGroups","ContextualObserveTraining"]:
		var b:=found(id) as Button
		if b!=null: check(texte_entier(b,b.text),"%d : libellé entier · %s" % [width,b.text])
		if b!=null and id=="TrainingCopyWeek": check(not b.text.contains("\n"),"%d : libellé de recopie sur une seule ligne · %s" % [width,b.text.replace("\n","|")])
	var priorite:=found("TrainingPriority") as Button
	if priorite!=null:
		for o: Dictionary in app.model.decisions.training.collective.options:
			check(texte_entier(priorite,view()._deux_lignes(str(o.label))+"  ▾"),"%d : priorité entière · %s" % [width,o.label])
	var folder:=OS.get_environment("CD_CAPTURE_DIR")
	if capture and not folder.is_empty():
		DirAccess.make_dir_recursive_absolute(folder)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("calendrier-%d.png" % width))
func gestes(width: int) -> void:
	var dates:=libres("avants")
	check(dates.size()>=2,"%d : deux jours libres" % width)
	if dates.size()<2: return
	var d1: String=dates[0]
	var d2: String=dates[1]
	await vider(d1); await vider(d2)
	# Permis : la mêlée sur la ligne des avants.
	var vus:={}
	await glisser("TrainingPalette_Mêlée",point_case(d1,"avants"),func():
		vus.ok=found("TrainingDropOk_%s_avants" % d1)!=null
		vus.non=found("TrainingDropNo_%s_arrieres" % d1)!=null)
	check(vus.get("ok",false) and vus.get("non",false),"%d : cases permises et interdites montrées" % width)
	check(not seance(d1,"avants","Mêlée").is_empty() and jour(d1).arrieres.is_empty(),"%d : mêlée posée chez les avants" % width)
	# Refusé : le jeu au pied sur les avants.
	var avant:=JSON.stringify(camps().semaines)
	await glisser("TrainingPalette_Jeu_au_pied",point_case(d1,"avants"),func(): vus.hachure=found("TrainingDropNo_%s_avants" % d1)!=null)
	check(vus.get("hachure",false),"%d : cible interdite hachurée" % width)
	check(JSON.stringify(camps().semaines)==avant,"%d : dépôt interdit sans effet" % width)
	check(found("TrainingDropNo_%s_avants" % d1)==null,"%d : marques effacées après le glisser" % width)
	# D'un jour à l'autre.
	await glisser(id_seance(seance(d1,"avants","Mêlée")),point_case(d2,"avants"))
	check(seance(d1,"avants","Mêlée").is_empty() and not seance(d2,"avants","Mêlée").is_empty(),"%d : séance déplacée" % width)
	# Retirer en la glissant vers la palette.
	await glisser(id_seance(seance(d2,"avants","Mêlée")),centre(found("TrainingPalette_Force")))
	check(seance(d2,"avants","Mêlée").is_empty(),"%d : retirée sur la palette" % width)
	# Clic sur un créneau : seules les séances permises, un clic pose.
	await click("TrainingSlot_%s_arrieres" % d1)
	check(found("TrainingChoice_Circulation")!=null and found("TrainingChoice_Mêlée")==null,"%d : liste du créneau trois-quarts" % width)
	await click("TrainingChoice_Circulation")
	check(not seance(d1,"arrieres","Circulation").is_empty() and found("TrainingSlotWindow")==null,"%d : choisie au créneau" % width)
	await click("TrainingRemove_"+str(seance(d1,"arrieres","Circulation").get("id","")).replace(":","_"))
	check(seance(d1,"arrieres","Circulation").is_empty(),"%d : retirée avec ×" % width)
func tendance(rang: int, cle: String) -> Array:
	var n:=found("TrainingWeekEffect_%d_%s" % [rang,cle])
	return n.get_meta("tendance") if n!=null else ["absent"]
## Ligne d'effets de la semaine et séances répétées (carrière à vrais choix : « ½ » puis éteinte ; sinon rien de tel).
func repetition(marque: bool) -> void:
	check(app.model.calendarPlanning.has("vraisChoix")==marque,"Vrais choix annoncés par le modèle : %s" % marque)
	for rang in 2:
		var bande:=found("TrainingWeekEffects_%d" % rang)
		check(bande!=null,"Ligne d'effets · semaine %d" % rang)
		if bande==null: return
		check(Rect2(Vector2.ZERO,root.get_visible_rect().size).grow(2).encloses(bande.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,bande.size)),"Ligne d'effets dans l'écran · semaine %d" % rang)
		for cle: String in ["fatigue","condition","blessure","progression"]: check(found("TrainingWeekEffect_%d_%s" % [rang,cle])!=null,"Effet affiché · %s" % cle)
		check(tendance(rang,"progression").size()==2,"Progression : une tendance par ligne")
		var fond:=found("TrainingWeekEffectsBand_%d" % rang)
		for groupe: Control in fond.get_children(): check(groupe.position.x+groupe.size.x<=fond.size.x+1.0,"Bandeau : %s tient dans la bande" % groupe.name)
		for l: Label in bande.find_children("*","Label",true,false):
			check(l.get_theme_font_size("font_size")>=12,"Ligne d'effets : texte d'au moins 12 px · "+l.text)
			check(l.tooltip_text.is_empty(),"Ligne d'effets : aucune bulle au survol · "+l.text)
	var dates: Array=camps().semaines[1].jours.filter(func(j: Dictionary): return j.match==null).map(func(j: Dictionary): return str(j.date)).slice(0,4)
	check(dates.size()==4,"Quatre jours sans match dans la 2e semaine")
	if dates.size()<4: return
	for d: String in dates: await vider(d)
	var avant:=tendance(1,"fatigue")
	# Force et Puissance : même famille pour le moteur ; Vitesse : une autre (même couleur à l'écran).
	var poses:=[["strength","Force"],["strength","Puissance"],["strength","Force"],["speed","Vitesse"]]
	for i in 4: await command("calendar_session_add",{"date":dates[i],"kind":poses[i][0],"label":poses[i][1]})
	check(tendance(1,"fatigue")!=avant and tendance(1,"fatigue")[0].begins_with("▲"),"La ligne d'effets suit les séances posées : %s → %s" % [avant,tendance(1,"fatigue")])
	var cles: Array=[]
	for i in 4: cles.append(str(seance(dates[i],"avants",poses[i][1]).get("id","")).replace(":","_"))
	var signes: Array=cles.map(func(c: String): return found("TrainingRepeat_"+c))
	var eteintes: Array=cles.map(func(c: String): return bool(found("TrainingSession_"+c).get_meta("eteinte",false)))
	if marque:
		check(signes[0]==null and signes[3]==null,"1re séance de la famille et autre famille : entières")
		check(signes[1]!=null and is_equal_approx(float(signes[1].get_meta("part")),.5),"2e séance de la famille : « ½ »")
		check(signes[2]!=null and is_zero_approx(float(signes[2].get_meta("part"))),"3e séance de la famille : sans apport")
		check(eteintes==[false,false,true,false],"Seule la 3e est éteinte : %s" % str(eteintes))
		for signe: Variant in [signes[1],signes[2]]:
			if signe!=null:
				# Le signe porte l'icône de la famille, la même que la séance et que la vignette de la palette.
				var famille:=signe.find_child("Famille",true,false) as TextureRect
				var seance_force:=found("TrainingSession_"+cles[0]).find_children("*","TextureRect",true,false)
				check(signe.get_meta("famille")=="strength" and famille!=null and seance_force.any(func(t: TextureRect): return t.texture==famille.texture),"Signe : icône de la famille, celle de la séance")
				var vignette:=found("TrainingPalette_Puissance").find_children("*","TextureRect",true,false)
				check(famille!=null and vignette.any(func(t: TextureRect): return t.texture==famille.texture),"Palette : même icône pour toute la famille")
				for l: Label in signe.find_children("*","Label",true,false): check(l.get_theme_font_size("font_size")>=12,"Signe de répétition lisible · "+l.text)
	else:
		check(signes.all(func(x: Variant): return x==null) and not eteintes.has(true),"Sans la marque : ni « ½ » ni séance éteinte")
	# Avant de choisir : la fenêtre d'un créneau annonce la part d'une séance de plus.
	var libre:=""
	for j: Dictionary in camps().semaines[1].jours:
		if libre.is_empty() and j.match==null and j.avants.is_empty() and j.arrieres.is_empty(): libre=str(j.date)
	if not libre.is_empty():
		await click("TrainingSlot_%s_avants" % libre)
		var annonce:=found("TrainingChoiceRepeat_Force")
		check((annonce!=null and is_zero_approx(float(annonce.get_meta("part")))) if marque else annonce==null,"Créneau : part annoncée avant de choisir (%s)" % marque)
		check(found("TrainingChoiceRepeat_Mêlée")==null,"Créneau : famille absente de la semaine, entière")
		view().Fenetre.fermer(view().page,"TrainingSlotWindow"); await attendre()
	# Retirer une séance remet la ligne et les signes à jour.
	var apres:=tendance(1,"fatigue")
	await command("calendar_session_remove",{"sessionId":seance(dates[0],"avants","Force").id})
	if marque: check(found("TrainingRepeat_"+cles[1])==null and found("TrainingRepeat_"+cles[2])!=null and not bool(found("TrainingSession_"+cles[2]).get_meta("eteinte",false)),"Une Force retirée : Puissance entière, la Force restante à « ½ »")
	for d: String in dates: await vider(d)
	check(tendance(1,"fatigue")!=apres,"La ligne d'effets suit le retrait")
func run() -> void:
	C=load("res://ui/immersive08/components.gd")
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
	app.Immersive.open_training(app); await attendre()
	check(app.model.calendarPlanning.get("camps") is Dictionary,"Modèle à deux lignes présent")
	await layout(1920,1080)
	if view()==null: app.bridge.stop(); quit(1); return
	# Carrière à vrais choix (lancement à part, CD_FORMATION_MARQUE=1) : seulement les séances répétées.
	if OS.get_environment("CD_FORMATION_MARQUE")=="1":
		await repetition(true)
		await layout(1280,720)
		await repetition(true)
		print("CALENDRIER ENTRAINEMENT (vrais choix) : ",checks," contrôles ; ",failures.size()," échec(s)")
		app.bridge.stop()
		quit(0 if failures.is_empty() else 1)
		return
	await gestes(1920)
	# Jour de match : seule l'activation. On avance jusqu'à la première semaine qui en a un.
	var rang:=-1
	for i in range(1,camps().semaines.size()):
		if rang<0 and camps().semaines[i].jours.any(func(j: Dictionary): return j.match!=null): rang=i
	check(rang>0,"Une semaine de match dans la vue")
	if rang>0:
		for i in rang-1: await click("TrainingCalendarNext")
		var matchs: Array=camps().semaines[rang].jours.filter(func(j: Dictionary): return j.match!=null)
		var jm:=str(matchs[0].date)
		check(view().permis({"id":"","date":"","kind":"speed","label":"Activation","cibles":["avants","arrieres"],"jourDeMatch":true},jm,"avants") or not matchs[0].avants.is_empty(),"Activation permise le jour du match")
		check(not view().permis({"id":"","date":"","kind":"strength","label":"Force","cibles":["avants","arrieres"],"jourDeMatch":false},jm,"avants"),"Force refusée le jour du match")
		check(found("TrainingMatch_"+jm)!=null,"Match visible")
		var dossier:=OS.get_environment("CD_CAPTURE_DIR")
		if not dossier.is_empty():
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(dossier.path_join("calendrier-match-1920.png"))
		for i in rang-1: await click("TrainingCalendarPrev")
	# L'adjoint : un clic, état visible.
	check(found("TrainingAssistantFace")!=null and found("TrainingAssistantName")!=null,"Visage et nom de l'adjoint")
	await click("TrainingFollowAssistant")
	var suivie: Array=camps().semaines.slice(0,2).filter(func(s: Dictionary): return s.adjointSuivi)
	check(suivie.size()==1,"Avis de l'adjoint suivi")
	check((found("TrainingAssistantState") as Label).text.contains("SUIVI"),"État « suivi » affiché")
	# Recopier la semaine d'avant : un clic, la semaine visée (la première) reprend la précédente.
	await click("TrainingCalendarNext")
	var cible: Dictionary=camps().semaines[1]
	check(bool(cible.recopiable) and not (found("TrainingCopyWeek") as Button).disabled,"Recopie disponible")
	await click("TrainingCopyWeek")
	check(camps().semaines[1].personnalisee,"Semaine recopiée posée")
	for i in 7:
		var a: Dictionary=camps().semaines[0].jours[i]
		var b: Dictionary=camps().semaines[1].jours[i]
		if b.match!=null: continue
		for ligne: String in ["avants","arrieres"]:
			var la: Array=a[ligne].map(func(x: Dictionary): return x.label); la.sort()
			var lb: Array=b[ligne].map(func(x: Dictionary): return x.label); lb.sort()
			check(la==lb,"Recopie · %s %s : %s / %s" % [b.date,ligne,la,lb])
	await click("TrainingCalendarPrev")
	# Semaines suivante et précédente.
	var plage:=(found("TrainingCalendarRange") as Label).text
	await click("TrainingCalendarNext")
	check((found("TrainingCalendarRange") as Label).text!=plage,"Semaine suivante")
	await click("TrainingCalendarPrev")
	check((found("TrainingCalendarRange") as Label).text==plage,"Semaine précédente")
	# Priorité, Groupes, Observer.
	if found("TrainingPriority")!=null and not (found("TrainingPriority") as Button).disabled:
		await click("TrainingPriority")
		var option: Dictionary=app.model.decisions.training.collective.options[1]
		await click("CollectiveFocus_"+str(option.id))
		check(app.model.decisions.training.collective.selected==option.id,"Priorité choisie en un clic")
	await click("TrainingOpenGroups")
	check(found("TrainingList_normal")!=null and view()==null,"Accès Groupes")
	await click("TrainingTab2")
	check(found("TrainingList_normal")==null,"Accès « Selon la forme »")
	await click("TrainingBackToCalendar")
	check(view()!=null,"Retour au calendrier")
	await click("ContextualObserveTraining")
	check(found("ContextualTraining")!=null,"Voir l'entraînement")
	app.contextual_director.close_training(); await attendre()
	await layout(1280,720)
	await gestes(1280)
	await layout(1280,720,true)
	await layout(1920,1080,true)
	await repetition(false)
	# La séance se fait comme avant avec le calendrier composé.
	await command("train",{"mode":"normal"})
	check(app.model.meta.trained==true,"Séance effectuée")
	app._render(); await settle()
	check(camps().semaines[0].modifiable==false,"Semaine faite : verrouillée")
	print("CALENDRIER ENTRAINEMENT : ",checks," contrôles ; ",failures.size()," échec(s)")
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
