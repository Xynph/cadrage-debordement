extends SceneTree
## Comparateur de joueurs : logique pure de sélection et d’écarts (aucun moteur, aucun écran).
## Vrai écran (carrière Monde importée) : CD_COMPARATEUR_SAUVEGARDE=<export> ; case B vide à l'ouverture, second joueur au clic.
## Captures (rendu graphique) en plus avec CD_COMPARATEUR_CAPTURE=<dossier>. Sans sauvegarde : suite logique seule.
const Comparison = preload("res://ui/immersive08/recruitment_comparison.gd")
const Clic = preload("helpers/comparateur-clic.gd")
var checks := 0
var failures := 0
var app: Control
var capture_dir := OS.get_environment("CD_COMPARATEUR_CAPTURE")
const LONG_NAME := "Jean-Baptiste Montmorency-Delacroix de Villeneuve-Saint-Étienne"
func check(value: bool,message: String) -> void:
	checks+=1
	if not value:failures+=1;printerr("FAIL: ",message)
func person(id: String,pos: String,rating: float,extra: Dictionary={}) -> Dictionary:
	var result:={"id":id,"name":"Joueur "+id,"pos":pos,"rating":rating,"condition":80,"age":25,"salary":1000}
	result.merge(extra,true)
	return result
func _initialize() -> void:
	var squad:=[person("s1","Talonneur",70),person("s2","Talonneur",78),person("s3","Pilier",74)]
	var market:=[person("m1","Talonneur",90),person("s2","Talonneur",78)]
	var pool:=Comparison.pool({"squad":squad,"market":market})
	check(pool.size()==4,"Réserve : effectif puis marché, sans doublon")
	check(str(pool[0].id)=="s1" and str(pool[3].id)=="m1","Réserve : mon effectif passe d’abord")
	var own:=["s1","s2","s3"]
	var ids:=Comparison.initial_ids(pool,"m1",[],own)
	check(ids[0]=="m1" and ids[1]=="s2","Second choix par défaut : le meilleur de mon effectif au même poste")
	ids=Comparison.initial_ids(pool,"s3",[],own)
	check(ids[0]=="s3" and ids[1]!="s3" and ids[1]!="","Second choix : jamais le même joueur")
	ids=Comparison.initial_ids(pool,"",["s1","s3"],own)
	check(ids[0]=="s1" and ids[1]=="s3","Mémoire A/B respectée quand elle est complète")
	ids=Comparison.initial_ids(pool,"m1",["s1","s3"],own)
	check(ids[0]=="m1" and ids[1]=="s2","Mémoire d’un autre premier joueur ignorée")
	# Second choix par défaut : même poste dans mon effectif, puis poste proche, puis meilleur disponible, avec mention.
	var roster:=[person("h1","Demi de mêlée",72),person("h2","Demi de mêlée",66),person("l1","Deuxième ligne",80),person("l2","Deuxième ligne",75),person("c1","Centre",60),person("mh","Demi de mêlée",90)]
	var mine:=["h1","h2","l1","l2","c1"]
	ids=Comparison.initial_ids(roster,"h1",[],mine)
	check(ids[1]=="h2","Demi de mêlée : B est l’autre demi de mêlée de mon effectif, pas un deuxième ligne ni le marché")
	check(Comparison.default_note(roster,"h1","h2",mine)=="","Même poste dans mon effectif : aucune mention")
	var lone:=[person("o1","Ailier",70),person("o2","Centre",65),person("o3","Talonneur",90),person("o4","Ailier",50)]
	ids=Comparison.initial_ids(lone,"o1",[],["o1","o2","o3"])
	check(ids[1]=="o2","Poste proche dans mon effectif (centre pour un ailier) avant un autre poste")
	check(Comparison.default_note(lone,"o1","o2",["o1","o2","o3"]).contains("poste proche"),"Poste proche : mention claire")
	ids=Comparison.initial_ids(lone,"o3",[],["o1","o2","o3"])
	check(ids[1]=="o1","Aucun poste proche : le meilleur disponible")
	check(Comparison.default_note(lone,"o3","o1",["o1","o2","o3"]).contains("meilleur disponible"),"Meilleur disponible : mention claire")
	check(Comparison.default_note(lone,"o3","o2",["o1","o2","o3"])=="","Choix de B différent du défaut : aucune mention")
	check(Comparison.close_position("Pilier gauche","Talonneur") and not Comparison.close_position("Centre","Pilier droit"),"Familles de postes proches")
	var a:=person("a","Talonneur",70,{"__own":true,"condition":90,"age":30,"salary":500})
	var b:=person("b","Talonneur",70,{"__own":true,"condition":70,"age":22,"salary":2000})
	check(Comparison.leader("condition",[a,b])==0,"Meilleure condition : A en tête")
	check(Comparison.leader("condition",[b,a])==1,"Meilleure condition : B en tête")
	check(Comparison.leader("age",[a,b])==-1 and Comparison.leader("salary",[a,b])==-1,"Âge et salaire ne sont jamais un avantage à eux seuls")
	b.condition=90
	check(Comparison.leader("condition",[a,b])==-1,"Égalité : aucun écart mis en évidence")
	b.erase("condition")
	check(Comparison.leader("condition",[a,b])==-1,"Valeur inconnue : aucun écart mis en évidence")
	var x:=person("x","Talonneur",99,{"ratingRange":{"min":70,"max":78},"knowledge":{"owned":false,"stage":"observed"}})
	var y:=person("y","Talonneur",99,{"ratingRange":{"min":74,"max":82},"knowledge":{"owned":false,"stage":"observed"}})
	# Notation façon FM (24/11) : le meilleur se juge sur les LETTRES montrées (jamais sur les chiffres cachés) ; lettres
	# qui se chevauchent : pas de vainqueur.
	var N: Script = load("res://ui/notation_staff.gd")
	var lx: Dictionary = N.lettre_champ(x, "rating", false)
	var ly: Dictionary = N.lettre_champ(y, "rating", false)
	var attendu := -1 if int(lx.haut) >= int(ly.bas) and int(ly.haut) >= int(lx.bas) else (0 if int(lx.bas) > int(ly.haut) else 1)
	check(Comparison.leader("rating",[x,y])==attendu,"Lettres montrées qui se chevauchent : pas de vainqueur, sinon le mieux noté (%s / %s)" % [N.texte_note(lx), N.texte_note(ly)])
	y.ratingRange={"min":80,"max":86}
	check(Comparison.leader("rating",[x,y])==1,"Fourchettes disjointes : le mieux classé est désigné")
	print("COMPARATEUR JOUEURS : %d contrôles ; %d échecs" % [checks,failures])
	if OS.get_environment("CD_COMPARATEUR_SAUVEGARDE").is_empty():
		quit(0 if failures==0 else 1)
		return
	run_screens.call_deferred()

# ---- Vrai jeu, carrière Monde importée -----------------------------------------------------------------------------

func settle(frames: int = 12) -> void:
	# Sous rendu logiciel, une requête du moteur tient la navigation en attente : on attend le moteur libre (30 s au plus).
	if is_instance_valid(app):
		var libre := Time.get_ticks_msec() + 30000
		while app.waiting and Time.get_ticks_msec() < libre: await process_frame
	await create_timer(.4).timeout
	for i in frames: await process_frame
	if DisplayServer.get_name()!="headless": await RenderingServer.frame_post_draw

func wait_engine() -> void:
	var deadline := Time.get_ticks_msec() + 180000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline: await process_frame
	check(not app.waiting and app.bridge.last_response_ok,"Vraie réponse du moteur : "+str(app.last_error))
	await settle()

## Attend (30 s au plus) la fin de la requête en cours au moteur.
func attendre_moteur_libre() -> void:
	var fin := Time.get_ticks_msec()+30000
	while app.waiting and Time.get_ticks_msec()<fin: await process_frame
	await settle(6)

func capture(name: String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name()=="headless": return
	await settle(16)
	check(root.get_texture().get_image().save_png(capture_dir.path_join(name+".png"))==OK,"Capture "+name)

func close_dialogs() -> void:
	app._clear_dialogs()
	await settle(6)

## Nombre de valeurs marquées « meilleur des deux » (▲) dans le comparateur ouvert.
## Accord de Léo via le directeur, 30/11 : l'ancienne fenêtre « MarketComparison » est remplacée par la page plein écran
## « Comparateur » (ImmersiveComparateur) ; mêmes contrôles, seule la page attendue change.
func green_count() -> int:
	var page := app.find_child("ImmersiveComparateur",true,false)
	var total := 0
	if page==null: return 0
	for node: Node in page.find_children("*","Label",true,false):
		if node.is_visible_in_tree() and str(node.text).contains("▲"): total+=1
	return total

func long_name_fits(label: String) -> void:
	var page := app.find_child("ImmersiveComparateur",true,false)
	check(page!=null and app.route=="Comparateur",label+" : comparateur ouvert")
	if page==null: return
	for slot in 2:
		var card := page.find_child("ComparateurNom"+str(slot),true,false) as Control
		check(card!=null and card.is_visible_in_tree(),label+" : fiche "+["A","B"][slot]+" visible")
	print("DIAG ",label," : fenêtre=",root.size," vert=",green_count())

## Seul le joueur A est mémorisé : la case de droite reste vide (décision de Léo), B se choisit au clic.
func open_squad_comparison(first_id: String) -> void:
	app.management_ui.compare=[first_id]
	app._navigate("Effectif")
	await settle(24)
	var button := app.find_child("OpenComparison",true,false) as Button
	check(button!=null and not button.disabled,"Bouton COMPARER de l’Effectif")
	if button!=null: button.pressed.emit()
	await settle(24)
	var nom_a := app.find_child("ComparateurNom0",true,false) as Control
	check(nom_a!=null and nom_a.has_focus() and not nom_a.has_focus(true),"Ouverture à la souris : aucun cadre de focus sur le nom de gauche")

## Case de droite vide exigée, puis second joueur choisi par de vrais clics.
func choose_second(first_id: String, label: String) -> void:
	check(app.route=="Comparateur",label+" : comparateur ouvert")
	Clic.require_empty_slot(app,check,first_id,label)
	await Clic.click_second_player(app,self,check,first_id,label)
	await settle(24)

func run_screens() -> void:
	create_timer(900.0).timeout.connect(func():
		printerr("FAIL: délai dépassé (900 s)")
		quit(1))
	if not capture_dir.is_empty(): DirAccess.make_dir_recursive_absolute(capture_dir)
	root.size=Vector2i(1920,1080)
	DisplayServer.window_set_size(root.size)
	app=load("res://main.tscn").instantiate()
	root.add_child(app)
	await wait_engine()
	app.timer.stop()
	app._command("import",{"text":FileAccess.get_file_as_string(OS.get_environment("CD_COMPARATEUR_SAUVEGARDE"))})
	await wait_engine()
	app.timer.stop()
	check(app.model.get("club") is Dictionary and str(app.model.get("meta",{}).get("mode"))=="world","Carrière Monde importée")
	var squad: Array = app.model.get("squad",[])
	var market: Array = app.model.get("market",[])
	check(squad.size()>=2 and market.size()>=1,"Effectif (%d) et marché (%d) présents" % [squad.size(),market.size()])
	if squad.size()<2 or market.is_empty():
		finish()
		return
	# Mon joueur : le mieux classé de l’effectif ; joueur du marché : un poste que mon effectif occupe, noms longs des deux.
	# Niveau du marché parfois absent (null) en carrière Monde : 0 pour le choix du joueur, jamais float(null).
	var niveau := func(p: Dictionary) -> float: return float(p.get("rating")) if Comparison.numeric(p.get("rating")) else 0.0
	var mine: Dictionary = squad[0]
	for player: Dictionary in squad:
		if niveau.call(player)>niveau.call(mine): mine=player
	var target: Dictionary = market[0]
	for player: Dictionary in market:
		if str(player.get("pos",""))==str(mine.get("pos","")) and niveau.call(player)>=niveau.call(target): target=player
	var nom_mine := str(mine.get("name",""))
	var nom_target := str(target.get("name",""))
	mine["name"]=LONG_NAME
	target["name"]=LONG_NAME+" II"
	for size: Vector2i in [Vector2i(2560,1440),Vector2i(1920,1080),Vector2i(1280,720)]:
		root.size=size
		DisplayServer.window_set_size(size)
		await settle(24)
		var tag := "%dp" % size.y
		# 1. Depuis l’Effectif : joueur A mémorisé seul, bouton COMPARER  ; B reste vide puis se choisit au clic.
		await open_squad_comparison(str(mine.id))
		await choose_second(str(mine.id),"Effectif "+tag)
		long_name_fits("Effectif "+tag)
		await capture("comparateur-effectif-"+tag)
		await close_dialogs()
		# 2. Depuis la fiche joueur : bouton « Comparer » de la fiche complète (le premier joueur est mémorisé).
		app.management_ui.compare=[]
		app._navigate("Effectif")
		await settle(24)
		app.selected_player=str(mine.id)
		app.management_ui.immersive_player_tab=0
		app.set_meta("immersive08_full_player",true)
		app._render()
		await settle(30)
		var compare := app.find_child("FullPlayerCompare",true,false) as Button
		check(compare!=null,"Bouton Comparer de la fiche joueur "+tag)
		if compare!=null: compare.pressed.emit()
		await settle(24)
		await choose_second(str(mine.id),"Fiche joueur "+tag)
		long_name_fits("Fiche joueur "+tag)
		await capture("comparateur-fiche-"+tag)
		await close_dialogs()
		app.set_meta("immersive08_full_player",false)
		# 3. Joueur du marché contre mon joueur (entrée du Recrutement : premier choix = le joueur du marché).
		# Accord de Léo via le directeur, 30/11 : pastille « Comparer » du Recrutement (page Comparateur), plus l'ancienne fenêtre.
		app.management_ui.compare=[str(mine.id)]
		app.management_ui.market.player_id=str(target.id)
		app._navigate("Recrutement")
		await settle(24)
		var compare_market := app.find_child("CompareMarket",true,false) as Button
		check(compare_market!=null,"Pastille Comparer du Recrutement "+tag)
		if compare_market!=null: compare_market.pressed.emit()
		await settle(24)
		long_name_fits("Marché contre effectif "+tag)
		await capture("comparateur-marche-"+tag)
		await close_dialogs()
		# 4. Maquette A (07/12/2026) : mon joueur à gauche, la piste à droite, vrais noms du jeu (pas de nom long).
		mine["name"]=nom_mine
		target["name"]=nom_target
		await maquette_a(str(mine.id),str(target.id),tag,size==Vector2i(1920,1080))
		mine["name"]=LONG_NAME
		target["name"]=LONG_NAME+" II"
	finish()

## Clic de souris réel au centre d'un contrôle (événements poussés dans la fenêtre), après contrôle qu'il est à l'écran.
func click(control: Control, label: String) -> bool:
	check(control!=null and control.is_visible_in_tree(),label+" : visible")
	if control==null or not control.is_visible_in_tree(): return false
	var zone := control.get_global_rect()
	check(Rect2(Vector2.ZERO,Vector2(root.size)).grow(1).encloses(zone),label+" : entier dans l'écran "+str(zone))
	var centre: Vector2 = control.get_global_transform_with_canvas()*(control.size/2.0)
	await Clic._pointer(self,centre)
	await Clic._press(self,centre)
	await settle(16)
	return true

func named(nom: String) -> Control:
	return app.root_content.find_child(nom,true,false) as Control

## Maquette A : têtes et visages « Au même poste », deux colonnes, toile, actions ; aucun « ? », rien hors de l'écran.
## Entrées « Comparer » de la fiche d'une piste et du rapport du recruteur, au vrai clic.
func maquette_a(mine_id: String, target_id: String, tag: String, actions: bool) -> void:
	app.management_ui.compare=[mine_id,target_id]
	app._navigate("Effectif")
	await settle(12)
	load("res://ui/immersive08/comparateur_canvas.gd").ouvrir(app)
	await settle(24)
	check(app.route=="Comparateur","A "+tag+" : comparateur ouvert")
	var ecran := Rect2(Vector2.ZERO,Vector2(root.size)).grow(1)
	for nom: String in ["ComparateurTete0","ComparateurTete1","ComparateurMemePoste","RadarSynthese0","RadarSynthese1","RadarDessin","ComparateurFiche0","ComparateurProlonger0","ComparateurApprocher1","ComparateurSuivre1"]:
		var n := named(nom)
		check(n!=null and n.is_visible_in_tree() and ecran.encloses(n.get_global_rect()),"A %s : %s entier à l'écran (%s)" % [tag,nom,str(n.get_global_rect()) if n!=null else "absent"])
	for i in 8:
		var axe := named("RadarAxe"+str(i))
		check(axe!=null and ecran.encloses(axe.get_global_rect()),"A %s : axe %d entier à l'écran" % [tag,i])
	var page := named("ImmersiveComparateur")
	var textes: Array = []
	var interdits: Array = []
	for n: Node in page.find_children("*","Label",true,false):
		if not (n as Label).is_visible_in_tree(): continue
		textes.append((n as Label).text)
		if (n as Label).text.contains("?"): interdits.append((n as Label).text)
	check(interdits.is_empty(),"A "+tag+" : aucun « ? » à l'écran "+str(interdits))
	for libelle: String in ["SUR LE TERRAIN","POUR LE CLUB","Niveau","Potentiel","Au poste","5 derniers matchs","Condition","Santé","Indemnité","Fin de contrat","AU MÊME POSTE"]:
		check(textes.has(libelle),"A %s : ligne « %s »" % [tag,libelle])
	check(textes.any(func(t: String): return t.begins_with("Notre jeu · ")),"A "+tag+" : ligne « Notre jeu · style du plan »")
	check(textes.any(func(t: String): return t.begins_with("Salaire")),"A "+tag+" : ligne Salaire")
	check(named("ComparateurForme0")!=null and named("ComparateurForme1")!=null,"A "+tag+" : cinq derniers matchs des deux joueurs")
	# Aucun chiffre caché : Niveau / Potentiel / Au poste en lettres seulement.
	for k in 2:
		for champ: String in ["Niveau","Potentiel","Auposte"]:
			var v := named("RadarSynthese%d_%s" % [k,champ]) as Label
			check(v!=null and RegEx.create_from_string("\\d").search(v.text)==null,"A %s : %s sans chiffre" % [tag,champ])
	# Au même poste : le second joueur cerclé d'abord ; un clic sur un autre visage le remplace (un clic choisit et valide).
	var premier := named("ComparateurMemePoste0")
	var poste := func(id: String) -> String:
		for p: Dictionary in app.model.get("squad",[])+app.model.get("market",[]):
			if str(p.get("id",""))==id: return str(p.get("pos",""))
		return ""
	if poste.call(mine_id)==poste.call(target_id): check(premier!=null and str(premier.get_meta("player_id",""))==target_id and bool(premier.get_meta("choisi",false)),"A "+tag+" : le second joueur en premier visage, cerclé")
	await capture("comparateur-ecran-"+tag)
	var autre := named("ComparateurMemePoste1")
	if autre!=null:
		var id_autre := str(autre.get_meta("player_id",""))
		await click(autre,"A "+tag+" : visage « au même poste »")
		check(app.management_ui.compare.size()==2 and str(app.management_ui.compare[0])==mine_id and str(app.management_ui.compare[1])==id_autre,"A "+tag+" : le visage cliqué remplace le second joueur "+str(app.management_ui.compare))
		var nouveau := named("ComparateurMemePoste0")
		check(nouveau!=null and str(nouveau.get_meta("player_id",""))==id_autre,"A "+tag+" : le nouveau second joueur passe en premier visage")
	else: print("DIAG A ",tag," : un seul joueur au même poste")
	app.management_ui.compare=[mine_id,target_id]
	app._render(false)
	await settle(16)
	await prolonger_comme_la_fiche(mine_id,tag)
	# Le (i) du nom de gauche reste à côté de « Changer », sans le recouvrir.
	var info := named("CarteJoueurInfo_"+mine_id.validate_node_name())
	var changer := named("ComparateurJoueur0")
	check(info!=null and changer!=null and not info.get_global_rect().intersects(changer.get_global_rect()),"A %s : le (i) du nom de gauche ne chevauche pas « Changer » (%s / %s)" % [tag,str(info.get_global_rect()) if info!=null else "absent",str(changer.get_global_rect()) if changer!=null else "absent"])
	if actions:
		# Actions vers les vrais écrans : Fiche (fiche complète), Prolonger (négociation), Approcher (écran de transfert).
		await click(named("ComparateurFiche0"),"Fiche")
		check(app.route!="Comparateur" or bool(app.get_meta("immersive08_full_player",false)),"Fiche : la fiche du joueur s'ouvre (route %s)" % app.route)
		app.set_meta("immersive08_full_player",false)
		app.management_ui.compare=[mine_id,target_id]
		load("res://ui/immersive08/comparateur_canvas.gd").ouvrir(app)
		await settle(16)
		# Prolonger au vrai clic : un joueur dont le moteur ouvre réellement la prolongation.
		var ouverts: Array = app.model.get("squad",[]).filter(func(p: Dictionary): return bool((p.get("renewal",{}) as Dictionary).get("available",false)))
		check(not ouverts.is_empty(),"Prolonger : un joueur de l'effectif est prolongeable")
		if not ouverts.is_empty():
			app.management_ui.compare=[str(ouverts[0].id),target_id]
			app._render(false)
			await settle(16)
			var prolonger := named("ComparateurProlonger0") as Button
			check(prolonger!=null and not prolonger.disabled,"Prolonger : actif pour un joueur prolongeable")
			if prolonger!=null and not prolonger.disabled:
				await click(prolonger,"Prolonger")
				check(app.get_node_or_null("ContractOffer")!=null,"Prolonger : la négociation de prolongation s'ouvre")
				await close_dialogs()
			app.management_ui.compare=[mine_id,target_id]
			app._render(false)
			await settle(16)
		var approcher := named("ComparateurApprocher1") as Button
		check(approcher!=null,"Bouton Approcher de la piste")
		if approcher!=null and not approcher.disabled:
			await click(approcher,"Approcher")
			check(app.route!="Comparateur","Approcher : l'écran de transfert s'ouvre (route %s)" % app.route)
			await capture("comparateur-approcher-"+tag)
		else: print("DIAG Approcher désactivé : ",approcher.tooltip_text if approcher!=null else "absent")
	# Entrée « Comparer » de la fiche complète d'une piste (vrai clic).
	# « Approcher » (1080p) lance une demande de devis au moteur : tant que la réponse n'est pas arrivée, l'ouverture d'une
	# fiche est mise en attente par la navigation (course en rendu logiciel). On attend le moteur au repos avant d'ouvrir.
	await attendre_moteur_libre()
	await close_dialogs()
	app.management_ui.compare=[mine_id]
	app.navigation_controller.open_entity({"kind":"market","id":target_id})
	await settle(30)
	var fin_attente := Time.get_ticks_msec()+30000
	while named("FullPlayerCompare")==null and Time.get_ticks_msec()<fin_attente: await settle(6)
	var depuis_fiche := named("FullPlayerCompare")
	if depuis_fiche==null: print("DIAG Fiche piste ",tag," : route=",app.route," attente=",app.waiting," erreur=",app.last_error," fiche=",app.management_ui.get("fiche_joueur"))
	check(depuis_fiche!=null,"Fiche d'une piste "+tag+" : lien « Comparer »")
	if depuis_fiche!=null:
		await click(depuis_fiche,"Fiche d'une piste "+tag+" : Comparer")
		check(app.route=="Comparateur" and app.management_ui.compare.has(target_id),"Fiche d'une piste "+tag+" : la piste rejoint le comparateur "+str(app.management_ui.compare))
	app.set_meta("immersive08_full_player",false)
	# Entrée « Comparer » du rapport du recruteur (vrai clic).
	app.management_ui.compare=[mine_id]
	load("res://ui/immersive08/recruitment_pages.gd").ouvrir(app,"recruteur",{"player_id":target_id})
	await settle(30)
	var depuis_rapport := named("RapportRecruteurComparerLien")
	check(depuis_rapport!=null,"Rapport du recruteur "+tag+" : pastille « Comparer »")
	if depuis_rapport!=null:
		await click(depuis_rapport,"Rapport du recruteur "+tag+" : Comparer")
		check(app.route=="Comparateur" and app.management_ui.compare.has(target_id),"Rapport du recruteur "+tag+" : la piste rejoint le comparateur "+str(app.management_ui.compare))
	await close_dialogs()

## « Prolonger » suit la règle de la fiche joueur : grisé (motif en infobulle) tant que renewal.available est faux
## (pré-contrat signé ailleurs, discussion rompue, contrat trop long), actif sinon.
func prolonger_comme_la_fiche(mine_id: String, tag: String) -> void:
	var joueur: Dictionary = {}
	for p: Dictionary in app.model.get("squad",[]):
		if str(p.get("id",""))==mine_id: joueur=p
	check(not joueur.is_empty(),"Prolonger "+tag+" : joueur retrouvé dans l'effectif")
	if joueur.is_empty(): return
	var avant: Variant = joueur.get("renewal")
	for ouverte: bool in [false,true]:
		var motif := "" if ouverte else "Il a déjà signé ailleurs."
		joueur["renewal"]={"available":ouverte,"reason":motif}
		app._render(false)
		await settle(12)
		var bouton := named("ComparateurProlonger0") as Button
		check(bouton!=null and bouton.disabled==(not ouverte),"Prolonger %s : %s quand renewal.available=%s" % [tag,"actif" if ouverte else "grisé",str(ouverte)])
		check(bouton!=null and bouton.tooltip_text==motif,"Prolonger %s : motif en infobulle (« %s »)" % [tag,bouton.tooltip_text if bouton!=null else "absent"])
	joueur["renewal"]=avant
	app._render(false)
	await settle(12)

func finish() -> void:
	print("COMPARATEUR ÉCRANS : %d contrôles ; %d échecs" % [checks,failures])
	app.closing=true
	app.bridge.stop()
	quit(0 if failures==0 else 1)
