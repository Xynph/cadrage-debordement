extends SceneTree
const ContextualFlow = preload("helpers/contextual_flow.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
func _initialize() -> void: call_deferred("run")
func num(value: Variant, fallback: float) -> float:
	return float(value) if typeof(value) in [TYPE_INT, TYPE_FLOAT] else fallback

func check(value: bool, message: String) -> void:
	checks += 1
	if value and message.begins_with("Préparation explicite du rendez-vous : "):print("SDK_MEETING ",Time.get_ticks_msec()," ",message)
	if not value: failures.append(message); printerr("FAIL: ",message)
func settle() -> void:
	for i in 10: await process_frame
func response(id: String) -> void:
	var until := Time.get_ticks_msec()+45000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec()<until: await process_frame
	check(not app.waiting and app.bridge.last_response_ok,"Commande "+id+" · "+str(app.last_error))
	await settle()
func command(id: String,payload: Dictionary={}) -> void:
	print("SDK_COMMAND ",Time.get_ticks_msec()," godot-youth-scout-ui ",id)
	var accepted: bool=app._command(id,payload)
	check(accepted,"Commande publique acceptée : "+id)
	if not accepted:return
	await response(id)
## Négociation avec l'agent (accord de Léo via le directeur, 30/11 : écran « Contrat avec l'agent ») : un rôle promis est
## obligatoire avant le contrat ; un clic sur sa pastille le promet, puis « Envoyer l'offre » devient cliquable (07/12 :
## discussion sujet par sujet, un seul bouton d'envoi au lieu des cases salaire × durée).
func promettre() -> void:
	for role in ["rotation","titulaire","espoir","appoint"]:
		for lien: Button in app.find_children("Transfert_contrat_role_%sLien" % role,"Button",true,false):
			if lien.is_visible_in_tree():
				lien.pressed.emit()
				for essai in 20:
					await settle()
					while app.waiting: await process_frame
					if envoi() != null: break
				return
func envoi() -> Button:
	var b := app.root_content.find_child("Transfert_contrat_envoyer",true,false) as Button
	return b if b != null and not b.disabled and not b.is_queued_for_deletion() else null
func paliers() -> Array:
	var barre: Node = app.root_content.find_child("Transfert_contrat_grille",true,false)
	return barre.get_meta("paliers",[]) if barre != null else []
## Offre composée comme le joueur (salaire saisi au réglage, borné par l'écran ; durée) ; renvoie « Envoyer l'offre » prêt
## avec ces valeurs, ou null (remplace la case de grille la plus proche d'un salaire).
func composer(salaire: int, saisons: int) -> Button:
	var valeur := app.root_content.find_child("Transfert_contrat_salaire_valeur",true,false) as Button
	if valeur == null: return null
	valeur.pressed.emit()
	await process_frame
	var champ := app.root_content.find_child("Transfert_contrat_salaire_saisie",true,false) as LineEdit
	if champ == null: return null
	champ.text = str(salaire)
	champ.text_submitted.emit(champ.text)
	await settle()
	var duree := app.root_content.find_child("Transfert_contrat_duree_%dLien" % saisons,true,false) as Button
	if duree == null: return null
	duree.pressed.emit()
	for essai in 20:
		await settle()
		while app.waiting: await process_frame
		if envoi() != null and int(envoi().get_meta("saisons",0)) == saisons: return envoi()
	return null
func attendre_contrat() -> void:
	for essai in 20:
		await settle()
		while app.waiting: await process_frame
		if app.root_content.find_child("Transfert_contrat_grille",true,false) != null or app.root_content.find_child("Transfert_accord_recap",true,false) != null: break

func button(id: String) -> Button:
	for item: Button in app.find_children(id,"Button",true,false):
		if item.is_visible_in_tree() and not item.disabled:return item
	return null
func player_button(id: String,player_id: String) -> Button:
	for item: Button in app.find_children(id,"Button",true,false):
		if item.is_visible_in_tree() and not item.disabled and str(item.get_meta("player_id",""))==player_id:return item
	return null
func press(control: Control) -> void:
	check(is_instance_valid(control),"Commande clavier présente")
	if not is_instance_valid(control): return
	control.grab_focus(); await settle()
	check(control.is_visible_in_tree() and control.has_focus(),"Commande visible et focalisée : "+str(control.name))
	var ancestor := control.get_parent()
	while ancestor!=null and ancestor!=app:
		if ancestor is ScrollContainer: check(ancestor.get_global_rect().grow(2).encloses(control.get_global_rect()),"Commande entière dans le défilement : "+str(control.name))
		ancestor=ancestor.get_parent()
	for down in [true,false]:
		var event:=InputEventKey.new();event.keycode=KEY_ENTER;event.pressed=down;Input.parse_input_event(event);await process_frame
	await settle()
func dialog(id: String) -> AcceptDialog:
	return app.get_node_or_null(id) as AcceptDialog
func search(view: AcceptDialog,id: String,value: String) -> void:
	var field:=view.find_child(id,true,false) as LineEdit
	field.text=value;field.text_changed.emit(value);await settle()
func choose(view: AcceptDialog,id: String,index: int) -> void:
	var field:=view.find_child(id,true,false) as OptionButton
	field.select(index);field.item_selected.emit(index);await settle()
func cards(view: AcceptDialog,id: String) -> Array:
	return view.find_child(id,true,false).find_children("*","VBoxContainer",true,false).filter(func(c):return c.has_meta("player_id"))
func confirm_action() -> void:
	var windows:=app.find_children("*","ConfirmationDialog",true,false).filter(func(d):return d.visible)
	# Les confirmations d'argent sont EN PLACE (bloc « …ConfirmationOk »), plus des fenêtres.
	var en_place:=app.find_children("*ConfirmationOk","Button",true,false).filter(func(b):return b.is_visible_in_tree())
	check(windows.size()==1 or en_place.size()==1,"Confirmation publique réellement ouverte")
	if windows.size()==1: await press(windows[0].get_ok_button());await response("confirmation")
	elif en_place.size()==1: en_place[0].pressed.emit();await response("confirmation")
## Suivi des jeunes : un clic choisit et valide (règle de Léo, accord de la direction 29/11) ; aucune confirmation ne
## s'ouvre, la vraie commande part tout de suite.
func direct_action(id: String) -> void:
	var windows:=app.find_children("*","ConfirmationDialog",true,false).filter(func(d):return d.visible)
	var en_place:=app.find_children("*ConfirmationOk","Button",true,false).filter(func(b):return b.is_visible_in_tree())
	check(windows.is_empty() and en_place.is_empty(),"Clic direct, sans confirmation : "+id)
	await response(id)
## Pastille d'enjeu « progression ciblée remise à zéro » : visible seulement si l'objectif choisi change la qualité
## réellement travaillée alors qu'une progression ciblée est en cours (même règle que le moteur).
func reset_badge_matches(view: Node,person: Dictionary) -> void:
	var plan:=view.find_child("YouthPlan",true,false) as OptionButton
	var focus:=view.find_child("YouthFocus",true,false) as OptionButton
	var key: String=str(plan.get_item_metadata(plan.selected)) if plan!=null and plan.item_count>0 else ""
	var target: String=str(focus.get_item_metadata(focus.selected)) if focus!=null and key in ["specialist","integration"] and focus.item_count>0 else "equilibre"
	var expected: bool=person.get("model","")!="annual-v11" and num(person.get("current",{}).get("focusedXP",0),0.0)>0.0 and person.get("activeFocus")!=null and target!=str(person.activeFocus)
	var badge:=view.find_child("YouthPlanReset",true,false) as Control
	check(badge!=null and badge.is_visible_in_tree()==expected,"Pastille d'enjeu avant le clic (attendue : %s)"%expected)
## Relève (décision D7, accord de Léo via le directeur, 30/11) : plus de fenêtre « RegenScouting » ; la relève est la source
## « Relève » du tableau du Recrutement (recruitment_releve.gd). Mêmes contrôles : vrais candidats en lignes, filtres
## (origine, liste suivie), suivi par la même commande (`regen_shortlist`), mission, approche vers le Contrat.
func open_scout() -> Control:
	app._clear_dialogs();app._navigate("Recrutement");await settle()
	load("res://ui/immersive08/recruitment_releve.gd").ouvrir(app);await settle()
	var view:=app.find_child("CarnetMarket",true,false) as Control
	if view!=null:
		var field:=view.find_child("MarketSearch",true,false) as Control
		var source:=view.find_child("OpenRegenScouting",true,false) as Button
		check(field!=null and field.is_visible_in_tree() and Rect2(Vector2.ZERO,Vector2(root.size)).grow(2).encloses(field.get_global_rect()),"Filtres visibles à l’ouverture de la détection")
		check(source!=null and source.accessibility_name.ends_with("· actif"),"Source « Relève » active dans le tableau")
	return view
## Lignes affichées de la relève (toutes construites : quelques images suffisent à la construction progressive).
func scout_rows() -> Array:
	for i in 6: await process_frame
	return app.find_children("MarketPlayer_*","Button",true,false).filter(func(r): return r.is_visible_in_tree())
func scout_pastille(id: String) -> Button:
	return app.find_child(id,true,false) as Button
func open_youth() -> AcceptDialog:
	# Le bouton « OpenYouthDevelopment » ouvre une sous-page de la Formation (tests/godot-formation-da.gd) : la vue elle-même
	# (filtres, pagination, objectifs) se teste ici dans sa fenêtre d'origine, comme la détection.
	app._clear_dialogs();app._navigate("Formation");await settle()
	check(button("OpenYouthDevelopment")!=null,"Entrée suivi des jeunes présente dans la Formation")
	load("res://ui/youth_development_view.gd").open(app);await settle()
	var view:=dialog("YouthDevelopment")
	if view!=null:
		var field:=view.find_child("YouthDevelopmentSearch",true,false) as Control
		check(view.scroll.get_global_rect().grow(2).encloses(field.get_global_rect()),"Filtres visibles à l’ouverture du suivi")
	return view
func capture(id: String) -> void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(OS.get_environment("CD_YOUTH_SCOUT_CAPTURES").path_join(id+".png"))==OK,"Capture "+id)
func run() -> void:
	root.size=Vector2i(1280,800)
	app=load("res://main.tscn").instantiate();root.add_child(app)
	# Accord de Léo via le directeur, 30/11 : carrière Monde (l'offre passe par les affaires, réservées au Monde).
	await response("snapshot initial");await command("new_career",{"mode":"world-champ","club":102,"start":"veille"})
	await ContextualFlow.settle_club_meetings(app, self, check)
	app._navigate("Formation");await settle()
	check(button("OpenYouthDevelopment")!=null,"Entrée progression jeunes compacte")
	app._navigate("Recrutement");await settle()
	var tabs=app.body.find_child("MarketTabs",true,false)
	if tabs!=null:tabs.current_tab=1;await settle()
	check(button("OpenRegenScouting")!=null,"Entrée détection compacte")
	root.size=Vector2i(1920,1080);app._navigate("Formation");await settle()
	check(button("OpenYouthDevelopment")!=null,"Entrée progression jeunes immersive")
	app._navigate("Recrutement");await settle()
	check(button("OpenRegenScouting")!=null,"Entrée détection immersive")
	var scouting: Dictionary=app.model.get("clubLife",{}).get("regenScouting",{})
	var youth: Dictionary=app.model.get("clubLife",{}).get("youthDevelopment",{})
	check(scouting.get("available",false) and not scouting.get("candidates",[]).is_empty(),"Vrai vivier adulte disponible sans quota de profils inventé")
	check(youth.get("canEnable",false) and not youth.get("enabled",true),"Suivi jeunes non activé implicitement")
	if scouting.get("candidates",[]).is_empty() or youth.is_empty():await finish();return
	await command("export")
	var before: String=app.model.meta.exportText
	var profile: String=str(app.model.meta.dataDir).path_join("donnees.json")
	var bytes:=FileAccess.get_file_as_bytes(profile)
	var scout:=await open_scout()
	check(scout!=null and scout.is_visible_in_tree(),"Dialogue détection réellement ouvert")
	if scout==null:await finish();return
	# Accord de Léo via le directeur, 30/11 (D7) : plus de pages de vingt cartes ; toutes les lignes de la relève dans le
	# tableau défilant (« Suivant » n'existe plus). Mêmes contrôles : vrais candidats, rien d'inventé, tout le vivier lisible.
	var lignes:=await scout_rows()
	# Borne des vingt cartes tenue sur la VRAIE liste : au plus vingt lignes lisibles à la fois dans la liste défilante.
	var defile_reel:=scout.find_child("MarketScroll",true,false) as ScrollContainer
	var reel_a_la_fois:=lignes.filter(func(r):return defile_reel!=null and defile_reel.get_global_rect().intersects(r.get_global_rect()))
	check(lignes.size()==scouting.candidates.size() and lignes.all(func(r):return str(r.get_meta("player_id")) in scouting.candidates.map(func(p):return str(p.id))) and defile_reel!=null and reel_a_la_fois.size()>=mini(1,lignes.size()) and reel_a_la_fois.size()<=mini(20,scouting.candidates.size()),"Détection affiche les vrais candidats, au plus vingt cartes (%d à la fois sur %d)" % [reel_a_la_fois.size(), lignes.size()])
	check(button("RegenScoutNext") == null,"Page suivante indisponible quand le vivier tient sur une page")
	# Isolated UI projection exercises a long pool (25 profiles) even when the real seed has
	# fewer. It never reaches the worker or save file.
	# La projection travaille sur une copie : le modèle réel (que le pont réutilise pour les domaines inchangés) n'est
	# jamais modifié, puis il est remis tel quel.
	var real_model: Dictionary = app.model
	var fixture: Array = []
	for index in 25:
		var person: Dictionary = scouting.candidates[index % scouting.candidates.size()].duplicate(true)
		person.id = "qa-pagination-" + str(index); person.playerId = person.id; fixture.append(person)
	app.model = real_model.duplicate(true)
	app.model.clubLife.regenScouting.candidates = fixture
	scout=await open_scout()
	lignes=await scout_rows()
	# Accord de Léo via le directeur, 30/11 : plus de pages ; même seuil (vingt) appliqué à ce qui est rendu à la fois, c'est-à-
	# dire aux lignes visibles dans la liste défilante ; les autres (cinq au moins sur 25) restent à atteindre en défilant.
	var defile:=scout.find_child("MarketScroll",true,false) as ScrollContainer
	var a_la_fois:=lignes.filter(func(r):return defile!=null and defile.get_global_rect().intersects(r.get_global_rect()))
	check(lignes.size()==25 and defile!=null and a_la_fois.size()>=1 and a_la_fois.size()<=20 and lignes.size()-a_la_fois.size()>=5,"Projection UI : première page bornée à vingt cartes (%d à la fois sur %d)" % [a_la_fois.size(), lignes.size()])
	# « Page suivante » = la fin de la liste défilante : les cinq dernières lignes (ordre affiché) sont hors vue au départ,
	# puis lisibles une fois la liste défilée jusqu'au bout ; ce sont des candidats de la projection, chacun avec ses valeurs
	# (nom et poste du candidat lus sur la ligne), et la liste porte exactement les 25 candidats, sans doublon.
	var par_y:=lignes.duplicate()
	par_y.sort_custom(func(a,b):return a.global_position.y<b.global_position.y)
	var cinq:=par_y.slice(par_y.size()-5)
	var hors_vue_au_depart:=cinq.all(func(r):return defile!=null and not defile.get_global_rect().intersects(r.get_global_rect()))
	if defile!=null:
		defile.scroll_vertical=int(defile.get_v_scroll_bar().max_value)
		for i in 4: await process_frame
	var fixture_par_id:={}
	for person in fixture: fixture_par_id[str(person.id)]=person
	var ids_lignes:={}
	for r in lignes: ids_lignes[str(r.get_meta("player_id"))]=true
	var valeurs_ok:=cinq.size()==5 and defile!=null
	for r: Button in cinq:
		var p: Dictionary=fixture_par_id.get(str(r.get_meta("player_id")),{})
		if p.is_empty() or r.accessibility_name!="%s, %s" % [p.get("name","Joueur inconnu"), p.get("pos","Poste inconnu")] or not defile.get_global_rect().intersects(r.get_global_rect()): valeurs_ok=false
	check(hors_vue_au_depart and valeurs_ok and ids_lignes.size()==25 and fixture_par_id.keys().all(func(k):return ids_lignes.has(k)),"Projection UI : cinq dernières cartes sur la page suivante (%s)" % str(cinq.map(func(r):return str(r.get_meta("player_id")))))
	# Vue Relève (D7, 30/11) : le vivier (« Le vivier de joueurs ») et l'activation du renouvellement d'une ancienne carrière
	# retrouvent un accès visible ; projection isolée (jamais envoyée au worker) d'une population v1 activable.
	app.model.meta.population = {"active":false,"canEnable":true,"knownAccessible":1234}
	scout=await open_scout()
	var vivier:=scout.find_child("PopulationOverview",true,false) as Control
	check(vivier!=null and vivier.is_visible_in_tree() and str(vivier.tooltip_text).contains("25 candidats"),"Vivier visible dans la relève avec ses chiffres clés")
	var activer:=scout.find_child("EnablePopulation",true,false) as Button
	check(activer!=null and activer.is_visible_in_tree() and not activer.disabled and activer.size.y>=24.0,"Renouvellement activable d'un clic depuis la relève")
	check(scout.find_child("VivierEnjeuEffectif",true,false) is Control and scout.find_child("VivierEnjeuStaff",true,false) is Control,"Enjeu du renouvellement visible avant le clic")
	for nom in ["MarketReset","ReleveOrigine_1","ReleveBesoins_0","ReleveSuivis_0","OpenRegenScouting","EnablePopulation"]:
		var cible:=scout.find_child(nom,true,false) as Control
		check(cible!=null and cible.get_global_rect().size.y>=24.0,"Cible d'au moins 24 px : "+nom)
	check(scout.find_children("*","OptionButton",true,false).is_empty() and scout.find_children("*","SpinBox",true,false).is_empty() and scout.find_children("*","CheckBox",true,false).is_empty(),"Relève sans listes déroulantes, compteurs ni cases à cocher")
	app._clear_dialogs(); app.model=real_model
	scout=await open_scout()
	await press(scout_pastille("ReleveOrigine_0"))
	lignes=await scout_rows()
	check(lignes.all(func(c):return str(c.get_meta("player_id")) in scouting.candidates.filter(func(p):return p.origin.kind=="academy").map(func(p):return p.id)),"Filtre centres sans faux diplômé")
	await press(scout_pastille("ReleveOrigine_0"))
	check(str(app.management_ui.market.get("releve_origine","Toutes"))=="Toutes","Filtre d'origine retiré d'un clic")
	# 720 px de large : sous la taille minimale de la fenêtre du jeu (1280 × 720, project.godot) ; contrôle fait à 1280 × 720.
	for size in [Vector2i(1280,720),Vector2i(1280,800),Vector2i(1920,1080)]:
		root.size=size;await settle()
		scout=await open_scout()
		var tableau:=scout.find_child("ImmersiveMarketTable",true,false) as Control
		# Bornes en largeur ET en hauteur comme l'ancien contrôle (accord de Léo via le directeur, 30/11) : le tableau tient en
		# largeur, la liste défilante de la relève tient en hauteur dans la fenêtre.
		var liste:=scout.find_child("MarketScroll",true,false) as Control
		check(tableau!=null and tableau.get_global_rect().end.x<=size.x+1 and liste!=null and liste.get_global_rect().position.y>=-1 and liste.get_global_rect().end.y<=size.y+1,"Dialogue détection tient dans %d (liste %s)" % [size.x, str(liste.get_global_rect()) if liste!=null else "absente"])
		await press(scout_pastille("RechercheCibleeOuvrir"));await settle()
		# Accord de Léo via le directeur, 30/11 : le dialogue « missions » (ScoutTabs) est supprimé ; la pastille « Ciblée » ouvre la Recherche ciblée.
		check(bool(app.management_ui.get("recherche_ciblee",{}).get("ouverte",false)),"Recherche ciblée demandée depuis la relève à "+str(size.x))
		check(app.find_child("RechercheCibleeFenetre",true,false)!=null,"Réemploi de la vraie recherche ciblée (missions) à "+str(size.x))
		app.management_ui.erase("recherche_ciblee")
		scout=await open_scout()
		await capture("detection-"+str(size.x))
	app._navigate("Formation");await settle()
	var young:=await open_youth()
	check(young!=null and young.visible,"Dialogue progression réellement ouvert")
	if young==null:await finish();return
	check(cards(young,"YouthDevelopmentRows").size()<=20,"Progression borne les cartes à20")
	for p:Dictionary in youth.players:check(p.baseline==null and p.deltas==null,"Aucun gain historique inventé avant activation")
	for size in [Vector2i(720,800),Vector2i(1280,800),Vector2i(1920,1080)]:
		root.size=size;await settle()
		check(young.size.x<=size.x and young.size.y<=size.y,"Dialogue jeunes tient dans "+str(size.x))
		await capture("progression-"+str(size.x))
	await press(young.get_ok_button());await settle()
	await command("export")
	check(app.model.meta.exportText==before and FileAccess.get_file_as_bytes(profile)==bytes,"Lecture, filtres, pagination et redimensionnement sans mutation/RNG/disque")
	# Public watch command from the actual dialog; then close/reopen and snapshot.
	# Accord de Léo via le directeur, 30/11 (D7) : « SUIVRE » devient l'étoile de la ligne ; même commande `regen_shortlist`.
	scout=await open_scout()
	var follow:=button("Star_*")
	check(follow!=null,"Suivi disponible")
	var watched_id: String=str(follow.get_meta("player_id")) if follow!=null else ""
	if follow!=null:await press(follow);await response("regen_shortlist")
	check(app.last_command=="regen_shortlist","Étoile de la relève : même commande de suivi que l'ancienne page")
	check(app.model.clubLife.regenScouting.shortlist.any(func(p):return p.id==watched_id),"Suivi enregistré par le vrai worker")
	app._navigate("Formation");await settle();await command("snapshot")
	scout=await open_scout()
	check(app.model.clubLife.regenScouting.shortlist.any(func(p):return p.id==watched_id),"Suivi conservé après fermeture/réouverture")
	var etoile:=player_button("Star_*",watched_id)
	check(etoile!=null and etoile.text=="★","Étoile pleine sur la ligne suivie")
	await press(scout_pastille("ReleveSuivis_0"))
	check((await scout_rows()).size()==1,"Filtre liste suivie persistante")
	await press(button("Star_*"));await response("retirer suivi")
	check(not app.model.clubLife.regenScouting.shortlist.any(func(p):return p.id==watched_id),"Retrait du suivi réel")
	# A genuinely watched non-regen profile appears as an unavailable archive.
	var candidate_ids: Array=app.model.clubLife.regenScouting.candidates.map(func(p):return p.id)
	var external: Array=app.model.market.filter(func(p):return p.id not in candidate_ids)
	if not external.is_empty():
		var archived_id: String=str(external[0].id)
		await command("manager_recruitment_watch",{"context":app.model.clubLife.managerCareer.context.duplicate(true),"playerId":archived_id})
		scout=await open_scout()
		var archived: Array=app.model.clubLife.regenScouting.shortlist.filter(func(p):return p.id==archived_id)
		check(archived.size()==1 and not archived[0].has("name"),"Archive sans nom ni identité inventés par le backend")
		check((await scout_rows()).size()==1,"Archive indisponible lisible et filtrable")
		await press(player_button("Star_*",archived_id));await response("retirer archive")
		check(not app.model.clubLife.regenScouting.shortlist.any(func(p):return p.id==archived_id),"Archive indisponible retirable par vraie commande")
	# The existing public mission charges exactly once, through its confirmation.
	await press(scout_pastille("RechercheCibleeOuvrir"));await settle()
	var cash: float=float(app.model.finance.cash)
	# Accord de Léo via le directeur, 30/11 : CreateScoutMission + confirmation (supprimés) remplacés par « Envoyer le recruteur · 5 000 € »
	# (RechercheLancer, clic direct, sans confirmation : voir godot-recrutement-da.gd) après le choix d'un poste ; même prix, même commande.
	var poste_cible:=app.find_child("RecherchePosteChoisir_8",true,false) as Button
	check(poste_cible!=null,"Poste cliquable dans la recherche ciblée")
	if poste_cible!=null:poste_cible.pressed.emit();await settle()
	var lancer_recherche:=app.find_child("RechercheLancer",true,false) as Button
	check(lancer_recherche!=null and not lancer_recherche.disabled,"Envoi du recruteur possible")
	if lancer_recherche!=null and not lancer_recherche.disabled:lancer_recherche.pressed.emit();await response("scout_mission")
	check(is_equal_approx(cash-float(app.model.finance.cash),5000),"Mission existante facturée exactement5000€")
	check(not app.model.clubLife.regenScouting.missions.is_empty(),"Mission réelle conservée")
	# Genuine recruitment via the existing offer dialog, never an alternate engine.
	# « APPROCHER LE JOUEUR » devient l'action « Approcher » de la ligne (même chemin : écran « Contrat avec l'agent »).
	app.management_ui.erase("recherche_ciblee")
	scout=await open_scout()
	if str(app.management_ui.market.get("releve_suivis","Tous"))=="Suivis":await press(scout_pastille("ReleveSuivis_0"))
	var offer:=button("MarketRowAction_*")
	check(offer!=null,"Piste réellement approchable")
	var signed_id: String=str(offer.get_meta("player_id")) if offer!=null else ""
	if offer!=null:
		await press(player_button("Star_*",signed_id));await response("suivre avant contrat")
		offer=player_button("MarketRowAction_*",signed_id)
		await press(offer)
		# Accord de Léo via le directeur, 30/11 : l'offre est l'écran « Contrat avec l'agent » (affaire libre) ; mêmes contrôles.
		await attendre_contrat()
		var page_contrat: Variant = app.management_ui.get("recrutement_page")
		check(page_contrat is Dictionary and str(page_contrat.get("kind","")) == "contrat_agent","Réemploi vrai dialogue contrat")
		if page_contrat is Dictionary and str(page_contrat.get("kind","")) == "contrat_agent":
			# Demande du joueur, durée qu'il veut : une saison seule relève son salaire de réserve (+8 %), d'où une
			# contre-offre légitime selon le joueur tiré.
			await promettre()
			check(not app.root_content.find_children("Transfert_contrat_duree_*","",true,false).is_empty(),"Durée du contrat proposée")
			var demande_label := app.root_content.find_child("Transfert_contrat_demande_saisons",true,false) as Label
			var voulues := int(demande_label.text) if demande_label != null and demande_label.text.is_valid_int() else 1
			var premiere := await composer(int(app.model.market.filter(func(p):return str(p.id)==signed_id).map(func(p):return p.salary).front()) if app.model.market.any(func(p):return str(p.id)==signed_id) else 0, voulues)
			if premiere != null:
				premiere.pressed.emit();await response("affaire_contrat")
			await attendre_contrat()
			for tour in 2:
				if app.root_content.find_child("Transfert_accord_signer",true,false) != null: break
				var affaire: Dictionary=load("res://ui/immersive08/transfert_kit.gd").affaire_du_joueur(app,signed_id)
				if affaire.is_empty(): break
				# Contre-offre légitime : le manager rouvre l'offre depuis la relève et clique la case de sa demande.
				var asked: Dictionary=(affaire.get("agent",{}) as Dictionary).get("demande",{}) if affaire.get("agent") is Dictionary else {}
				scout=await open_scout()
				var again:=player_button("MarketRowAction_*",signed_id)
				if again==null:
					if str(app.management_ui.market.get("releve_suivis","Tous"))!="Suivis":await press(scout_pastille("ReleveSuivis_0"))
					again=player_button("MarketRowAction_*",signed_id)
				check(again!=null,"Piste rouverte après la contre-offre")
				if again==null: break
				await press(again)
				await attendre_contrat()
				var case_demande := await composer(int(asked.get("salaire",0)), int(asked.get("saisons",voulues)))
				check(case_demande!=null and not case_demande.disabled,"Champs salaire et durée visibles et modifiables")
				if case_demande!=null:
					case_demande.pressed.emit();await response("affaire_contrat contre-offre")
					await attendre_contrat()
			var signer := app.root_content.find_child("Transfert_accord_signer",true,false) as Button
			if signer != null:
				signer.pressed.emit();await response("affaire_signer")
			check(app.model.squad.any(func(p):return p.id==signed_id),"Recrutement réel dans effectif")

			scout=await open_scout()
			var archive: Array=app.model.clubLife.regenScouting.shortlist.filter(func(p):return p.id==signed_id)
			check(archive.size()==1 and not archive[0].has("name"),"Joueur signé devient archive suivie sans identité inventée")
			if str(app.management_ui.market.get("releve_suivis","Tous"))!="Suivis":await press(scout_pastille("ReleveSuivis_0"))
			check((await scout_rows()).size()==1,"Archive du joueur signé consultable")
			await press(player_button("Star_*",signed_id));await response("retirer joueur signé")
			check(not app.model.clubLife.regenScouting.shortlist.any(func(p):return p.id==signed_id),"Archive du joueur signé retirable")
	# Opt-in creates the reference; changing the plan grants no immediate growth.
	young=await open_youth();await press(button("YouthDevelopmentEnable"));await direct_action("suivi démarré")
	check(app.model.clubLife.youthDevelopment.enabled,"Activation explicite persistante")
	young=await open_youth()
	var xp: Dictionary={};var annual: Dictionary={}
	for person:Dictionary in app.model.clubLife.youthDevelopment.players:
		# La séance ne fait progresser qu'un jeune disponible et sous son plafond (graine non fixée : le premier
		# jeune de la liste pouvait être blessé ou déjà au plafond, donc sans aucune observation à enregistrer).
		var trainable: bool=num(person.get("injury",0),0.0)==0.0 and num(person.get("condition",100),100.0)>=65.0 and num(person.get("rating",0),0.0)<num(person.get("potential",0),INF)-1.0
		if person.model=="xp" and person.stage=="academy" and xp.is_empty() and trainable:xp=person
		if person.model=="annual-v11" and annual.is_empty():annual=person
	check(not xp.is_empty(),"Vrai jeune XP présent dans la carrière courante")
	if not xp.is_empty():
		await search(young,"YouthDevelopmentSearch",xp.name)
		var plan:=young.find_child("YouthPlan",true,false) as OptionButton
		for i in plan.item_count:
			if plan.get_item_metadata(i)=="integration":await choose(young,"YouthPlan",i)
		var quality:=young.find_child("YouthFocus",true,false) as OptionButton
		check(quality.visible and quality.item_count>0,"Plan intégration XP cible une qualité publique")
		reset_badge_matches(young,xp)
		await press(button("YouthPlanSave"));await direct_action("objectif appliqué")
		var actual: Dictionary=app.model.clubLife.youthDevelopment.players.filter(func(p):return p.id==xp.id)[0]
		check(actual.plan=="integration" and actual.focus!=null,"Plan XP réel enregistré")
		check(actual.rating==xp.rating and actual.current.attributes==xp.current.attributes,"Changer objectif n’ajoute aucun gain immédiat")
	# Native in-season development publishes XP profiles. The retained annual
	# rendering contract is received with an explicit UI-only legacy projection.
	var annual_model: Dictionary = app.model.duplicate(true)
	if annual.is_empty():
		annual = xp.duplicate(true); annual.id="qa-legacy-annual"; annual.model="annual-v11"
		annual.availablePlans=["general","integration"]; annual.focusOptions=[]; annual.focus=null; annual.defaultFocus=null; annual.plan="general"
		# Copie : depuis #770, le pont applique ses patchs sur son propre modèle, partagé par référence avec app.model ;
		# la projection d'affichage ne doit jamais l'altérer (sinon le snapshot suivant repart de cette liste factice).
		app.model=annual_model.duplicate(true)
		app.model.clubLife.youthDevelopment.players=[annual]
	young=await open_youth(); await search(young,"YouthDevelopmentSearch",annual.name)
	var annual_plan:=young.find_child("YouthPlan",true,false) as OptionButton
	var keys: Array=[]
	for i in annual_plan.item_count: keys.append(annual_plan.get_item_metadata(i))
	check(not keys.has("specialist") and keys.has("general"),"Profil annuel : spécialiste indisponible dans l’UI")
	var annual_focus:=young.find_child("YouthFocus",true,false) as OptionButton
	check(annual_focus.item_count==0 and not annual_focus.visible,"Profil annuel : aucune qualité ciblée inventée")
	var annual_requests: int=app.bridge._next_id
	# Clic direct (accord de la direction 29/11) : choisir un objectif sans l'appliquer ne commande rien ; un profil
	# annuel n'a jamais de progression ciblée à perdre, donc jamais de pastille d'enjeu.
	reset_badge_matches(young,annual)
	check(button("YouthPlanSave")!=null,"Profil annuel : objectif applicable d'un clic")
	check(app.bridge._next_id==annual_requests,"Annuler la projection annuelle ne commande aucun changement")
	app._clear_dialogs();app.model=annual_model
	app._clear_dialogs();await command("snapshot")
	check(app.model.clubLife.youthDevelopment.players.any(func(p):return p.id==xp.get("id") and p.plan=="integration"),"Objectif conservé après snapshot")
	await command("train",{"mode":"normal"})
	var trained: Dictionary=app.model.clubLife.youthDevelopment.players.filter(func(p):return p.id==xp.id)[0]
	check(trained.observations.any(func(o):return o.reason=="trainWeek"),"Vraie séance enregistrée dans les observations")
	# Les compteurs d'XP repartent de zéro à chaque point de niveau gagné (development.js : xp -= 1) : l'écart du
	# compteur est alors négatif alors que la progression est bien observée. On accepte donc l'écart de compteur
	# positif OU le gain de niveau / de qualité correspondant.
	var attribute_gain: bool=false
	for key in trained.deltas.attributes: attribute_gain=attribute_gain or float(trained.deltas.attributes[key])>0.0
	check((trained.deltas.generalXP>0 or trained.deltas.rating>0) and (trained.deltas.focusedXP>0 or attribute_gain),"Gains XP réellement observés après séance")
	young=await open_youth();await search(young,"YouthDevelopmentSearch",xp.name)
	check(button("YouthPlanSave")==null,"Objectif verrouillé après séance")
	var text: String=""
	for label: Label in young.find_children("*","Label",true,false):text+="\n"+label.text
	check(text.contains("Séance") and text.contains("Objectifs verrouillés"),"Séance et prochaine possibilité de révision expliquées")
	check(not text.contains("V11") and not text.contains("annual-v11"),"Aucun jargon modèle dans le parcours")
	await capture("progression-apres-seance")
	await counter_on_page()
	await finish()
func finish() -> void:
	print(JSON.stringify({"checks":checks,"failures":failures}))
	app.queue_free();await process_frame;quit(0 if failures.is_empty() else 1)
## Offre faite depuis la relève (page du Recrutement) : si le joueur répond par une contre-offre, l'écran « Offre au joueur »
## se rouvre avec la contre-offre en pastille, au lieu de revenir muet à la liste.
func counter_on_page() -> void:
	# Carrière au club 29 pour ce seul scénario : au 102, toutes les pistes qui demandent plus que le plancher refusent de venir
	# (vedettes-petits-clubs.cjs).
	app.management_ui.erase("recrutement_page");app._clear_dialogs()
	await command("new_career",{"mode":"world-champ","club":29,"start":"veille"})
	await ContextualFlow.settle_club_meetings(app, self, check)
	var Pages=load("res://ui/immersive08/recruitment_pages.gd")
	var candidates: Array=app.model.get("clubLife",{}).get("regenScouting",{}).get("candidates",[]).filter(func(c):return c.has("name") and c.get("available",false))
	var seen_counter := false
	# Accord de Léo via le directeur, 30/11 : scénario seul adapté (même contrôle, même seuil). Une piste qui demande le
	# plancher (1 000 €) accepte d'emblée la case la plus basse ; on prend d'abord les pistes dont la demande dépasse le
	# plancher (salaire demandé lu sur le marché), et la base proposée (case la plus basse) reste sous leur demande.
	var demande_de := func(c: Dictionary) -> int:
		for m: Variant in app.model.get("market",[]):
			if m is Dictionary and str(m.get("id",""))==str(c.id): return int(num(m.get("salary",0),0))
		return 0
	candidates=candidates.filter(func(c): return app.model.get("market",[]).any(func(m): return str(m.get("id",""))==str(c.id) and m.get("available",false)))
	candidates.sort_custom(func(a: Dictionary,b: Dictionary): return int(demande_de.call(a))>int(demande_de.call(b)))
	for person: Dictionary in candidates.slice(0,10):
		app.management_ui.erase("recrutement_page");app.management_ui.erase("recherche_ciblee");app._clear_dialogs();app._navigate("Recrutement");await settle()
		# Accord de Léo via le directeur, 30/11 (D7) : la relève est la source « Relève » du tableau, toutes origines.
		app.management_ui.market.releve_origine="Toutes";app.management_ui.market.releve_suivis="Tous"
		Pages.ouvrir(app,"releve");await settle()
		var offer:=player_button("MarketRowAction_*",str(person.id))
		if offer==null:continue
		# Accord de Léo via le directeur, 30/11 : écran « Contrat avec l'agent » ; la proposition la plus basse (plus petit
		# salaire, durée la plus courte) part en un clic ; mêmes contrôles sur la contre-offre.
		offer.pressed.emit();await attendre_contrat()
		await promettre()
		var bas:=paliers()
		var send: Button = null
		if not bas.is_empty(): send = await composer(int(bas[0]),1)
		if send==null:continue
		send.pressed.emit();await response("offre depuis la relève")
		await attendre_contrat()
		var affaire: Dictionary=load("res://ui/immersive08/transfert_kit.gd").affaire_du_joueur(app,str(person.id))
		if str(affaire.get("statut",""))=="a_traiter" and int(affaire.get("etape",0))==3 and int(affaire.get("propositions",{}).get("n",0))>=1:
			seen_counter=true
			check(str(app.management_ui.get("recrutement_page",{}).get("kind",""))=="contrat_agent","Contre-offre : l'écran « Offre au joueur » reste ouvert")
			var chip: Node = app.root_content.find_child("Transfert_contrat_derniere_reaction",true,false)
			check(chip!=null and chip.is_visible_in_tree(),"Contre-offre affichée dans l'offre faite depuis la relève")
			break
	check(seen_counter,"Une contre-offre a pu être observée depuis la relève")
