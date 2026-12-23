extends SceneTree
## Été vécu jour après jour (carrière créée comme par l'écran, départ « Reprise des premiers clubs ») : Godot réel + worker
## réel. La salle d'entraînement ne propose ni « Effectuer la séance », ni charge, ni plan avant l'ouverture du calendrier :
## une pastille dit quand les séances reprennent ; la commande elle-même est refusée et le jour ne bouge pas (avant le
## 22/12/2026, un clic ouvrait le calendrier au 17 août et l'été disparaissait).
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
func view() -> Control: return director.view
func found(id: String) -> Control: return view().find_child(id,true,false) as Control if is_instance_valid(view()) else null
func textes(node: Node) -> Array:
	var out: Array = []
	if node is Label and (node as Label).is_visible_in_tree(): out.append(node)
	for child in node.get_children(): out.append_array(textes(child))
	return out
func run() -> void:
	root.size=Vector2i(1920,1080)
	app=load("res://main.tscn").instantiate(); root.add_child(app)
	app.coach.speech.set_muted(true)
	var until:=Time.get_ticks_msec()+30000
	while app.model.is_empty() and Time.get_ticks_msec()<until: await process_frame
	app.timer.stop()
	check(app._command("new_career",{"mode":"world-champ","club":102,"start":"premiers-clubs"}),"Commande acceptée · new_career")
	await wait_engine()
	check(app.bridge.last_response_ok,"Worker réel · new_career")
	await ContextualFlow.settle_club_meetings(app,self,check)
	app.coach.close()
	check(str(app.model.meta.get("calendarToday",""))=="2026-07-13","Carrière au 13 juillet")
	check(str(app.model.clubLife.clubSupport.training.get("ete",{}).get("reprise",""))=="2026-08-17","Le moteur annonce la reprise des séances")
	director=app.contextual_director
	director.open_training(); await settle()
	check(director.kind=="training" and found("ObservePitch")!=null,"Salle d'entraînement ouverte")
	check(found("TrainingPerform")==null,"« Effectuer la séance » n'est pas proposé l'été")
	for id in ["TrainingModeChoice","TrainingMaintain","TrainingRoomPlan_proteger"]:
		check(found(id)==null,"Aucun réglage de séance sans effet · "+id)
	var attente:=found("TrainingSummerWait")
	check(attente!=null and attente.is_visible_in_tree(),"Pastille d'attente visible")
	if attente!=null:
		var mots:=textes(attente)
		check(mots.size()==1 and str((mots[0] as Label).text)=="Séances dès le 17 août","Mot de la pastille : « Séances dès le 17 août »")
		if mots.size()==1:
			var l:=mots[0] as Label
			var echelle: float = l.get_global_transform().get_scale().y
			check(l.get_theme_font_size("font_size")*echelle>=12.0,"Texte d'au moins 12 px réels (%.1f)" % (l.get_theme_font_size("font_size")*echelle))
			check(attente.tooltip_text.is_empty() and l.tooltip_text.is_empty(),"Aucune bulle au survol")
	# La commande elle-même est refusée : le jour ne bouge pas, l'été reste à vivre.
	app._command("train",{"mode":"normal"})
	await wait_engine()
	check(not app.bridge.last_response_ok,"Séance refusée par le moteur pendant l'été")
	check(str(app.model.meta.get("calendarToday",""))=="2026-07-13" and app.model.meta.has("preseason") and not bool(app.model.meta.get("trained",false)),"Toujours le 13 juillet, avant-saison en cours")
	director.close_training(); await settle()
	await autres_vues()
	finish()
## Groupes, « Selon la forme » et Tactique › Entraînement, dans la petite et la grande fenêtre.
func autres_vues() -> void:
	for taille: Vector2i in [Vector2i(1280,720),Vector2i(1920,1080)]:
		root.size=taille
		app.management_ui.immersive_training={"tab":1}
		app.Immersive.open_training(app); await settle()
		var page:=app.find_child("ImmersiveTraining",true,false)
		check(page!=null,"Groupes ouvert")
		if page==null: return
		attente_visible(page,"Groupes %d" % taille.x)
		var fleches:=page.find_children("TrainingRight_*","Button",true,false)
		check(not fleches.is_empty() and fleches.all(func(b: Button): return b.disabled and b.modulate.a<0.6),"Groupes : flèches fermées et éteintes")
		var appliquer:=page.find_children("SupportTraining_*","Button",true,false)
		check(appliquer.all(func(b: Button): return b.disabled and b.modulate.a<0.6),"Groupes : plans fermés et éteints")
		check((page.find_child("TrainingGroupSessionLink",true,false) as Button).disabled,"Groupes : séance collective fermée")
		app.management_ui.immersive_training={"tab":2}
		app._render(); await settle()
		page=app.find_child("ImmersiveTraining",true,false)
		attente_visible(page,"Selon la forme %d" % taille.x)
		var choix:=page.find_children("IntensiteJoueur_*","Button",true,false)
		check(not choix.is_empty() and choix.all(func(b: Button): return b.disabled),"Selon la forme : aucun choix d'intensité par joueur")
		app._navigate("Composition"); await settle()
		var onglet:=app.find_child("TacticsTab4",true,false) as Button
		check(onglet!=null,"Composition : onglet Entraînement (route %s)" % app.route)
		if onglet!=null: onglet.pressed.emit()
		await settle()
		var pastille:=app.find_child("TacticsTabSeance",true,false)
		check(pastille!=null,"Tactique › Entraînement : pastille présente")
		if pastille!=null:
			var mots:=textes(pastille)
			check(mots.size()==1 and str((mots[0] as Label).text)=="Séances dès le 17 août","Tactique : la pastille n'annonce plus « Séance à faire »")
func attente_visible(page: Node, vue: String) -> void:
	var attente:=page.find_child("TrainingSummerWait",true,false) as Control
	check(attente!=null and attente.is_visible_in_tree(),vue+" : le mot d'attente est visible")
	if attente!=null:
		var mots:=textes(attente)
		check(mots.size()==1 and str((mots[0] as Label).text)=="Séances dès le 17 août" and attente.tooltip_text.is_empty(),vue+" : « Séances dès le 17 août », sans bulle")
		if mots.size()==1:
			var l:=mots[0] as Label
			var px: float = l.get_theme_font_size("font_size")*l.get_global_transform().get_scale().y
			check(px>=12.0,vue+" : texte d'au moins 12 px réels (%.1f)" % px)
func finish() -> void:
	print("SEANCE ETE : ",checks," contrôles ; ",failures.size()," échec(s)")
	if app!=null: app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
