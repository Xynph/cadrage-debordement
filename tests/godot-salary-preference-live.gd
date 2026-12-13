extends SceneTree
const Salary = preload("res://ui/salary_display.gd")
const Prefs = preload("res://ui/user_preferences.gd")
const G = preload("res://ui/game_skin.gd")
const Rooms = preload("res://qa_runner.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var output := OS.get_environment("CD_SALARY_LIVE_OUTPUT")
func _initialize() -> void:call_deferred("run")
func check(ok: bool,message: String) -> void:
	checks+=1
	if not ok:failures.append(message);printerr("FAIL: ",message)
func settle() -> void:
	# Let deferred controls/layout settle, then observe the actual rendered frame.
	# Fixed twelve-frame waits multiplied the software-rendering cost per dialog.
	for frame in 2:await process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func wait_response() -> void:
	var deadline := Time.get_ticks_msec()+45000
	while app.waiting and Time.get_ticks_msec()<deadline:await process_frame
	await settle()
	check(not app.waiting and app.bridge.last_response_ok,"Réponse moteur : "+str(app.last_error))
func capture(name: String) -> void:
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image.get_size()==Vector2i(2560,1440),"Capture2560×1440")
	check(image.save_png(output.path_join(name+".png"))==OK,"Capture "+name)
func choose_unit(unit: String, screenshot: bool=false) -> void:
	app.preferences_window();await settle()
	var dialog := app.find_child("PreferencesDialog",true,false) as AcceptDialog
	var tabs := dialog.find_child("PreferencesTabs",true,false) as TabContainer
	tabs.current_tab=2;await settle()
	var choice := dialog.find_child("PreferencesSalaryPeriod",true,false) as OptionButton
	check(choice != null,"Réglage salaires présent")
	var index := Salary.PERIODS.find(unit)
	choice.select(index);choice.item_selected.emit(index);await settle()
	check(app.user_preferences.data.salary_period==unit and Salary.period==unit,"Unité appliquée : "+unit)
	if screenshot:await capture("parametres-salaires-1440")
	dialog.confirmed.emit();await settle()
func texts(node: Node) -> Array[String]:
	var result: Array[String]=[]
	for child in node.find_children("*","Label",true,false):result.append(child.text)
	return result
func current_target(id: String) -> Dictionary:
	for player: Dictionary in app.model.market:
		if str(player.id)==id:return player
	return {}
## Fiche complète ouverte par un vrai clic sur la ligne de l'Effectif (lignes construites par paquets).
func ouvrir_fiche(id: String) -> void:
	var nom_ligne := "SquadPlayer"+id.replace(":","_")
	var ligne: Button = null
	for essai in 60:
		ligne = app.root_content.find_child(nom_ligne,true,false) as Button
		if ligne != null: break
		await process_frame
	check(ligne != null,"Ligne du joueur dans l'Effectif : "+nom_ligne)
	if ligne == null: return
	# Fin de la construction et du défilement mémorisé, puis la ligne est amenée à l'écran comme à la molette.
	for essai in 10: await process_frame
	var defilement := app.root_content.find_child("SquadScroll",true,false) as ScrollContainer
	if defilement != null: defilement.ensure_control_visible(ligne)
	await settle()
	# Bord gauche de la ligne : aucun lien posé dessus (nom, contrat), c'est la ligne elle-même qui reçoit le clic.
	var point := ligne.get_global_transform_with_canvas() * Vector2(20.0,ligne.size.y*.5)
	var mouvement := InputEventMouseMotion.new()
	mouvement.position=point;mouvement.global_position=point
	root.push_input(mouvement,true)
	for appui: bool in [true,false]:
		var clic := InputEventMouseButton.new()
		clic.button_index=MOUSE_BUTTON_LEFT;clic.pressed=appui
		clic.position=point;clic.global_position=point
		root.push_input(clic,true)
	for essai in 20:
		await settle()
		if app.root_content.find_child("ImmersivePlayerFull",true,false) != null: break
## Effectif, fiche complète du même joueur et salaire écrit dans l'unité choisie, sans aucune navigation.
func verifier_fiche(person: Dictionary, unit: String) -> void:
	var fiche := app.root_content.find_child("ImmersivePlayerFull",true,false) as Control
	var ouverte := fiche != null and fiche.is_visible_in_tree() and bool(app.get_meta("immersive08_full_player",false))
	var joueur := str(fiche.get_meta("player_id","")) if fiche != null else ""
	check(app.route=="Effectif" and ouverte and joueur==str(person.id) and app.selected_player==str(person.id),"Changer unité garde écran et joueur : %s (route %s · fiche ouverte %s · joueur « %s », attendu %s)" % [unit, str(app.route), str(ouverte), joueur, str(person.id)])
	var valeur := app.root_content.find_child("PlayerSalaryValue",true,false) as Label
	check(valeur != null and valeur.text == Salary.format(person.salary),"Fiche actualisée sans navigation : %s (salaire lu « %s », attendu « %s »)" % [unit, valeur.text if valeur != null else "absente", Salary.format(person.salary)])
## Offre à une piste (accord de Léo via le directeur, 30/11) : écran « Contrat avec l'agent » ; rôle promis obligatoire ; on
## promet le rôle attendu (drapeau), sinon le premier proposé.
const Transfert = preload("res://ui/immersive08/transfert_kit.gd")
const Pages = preload("res://ui/immersive08/recruitment_pages.gd")
func engine_idle() -> void:
	var deadline := Time.get_ticks_msec()+45000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec()<deadline: await process_frame
	await settle()
func ouvrir_contrat(id: String) -> void:
	Transfert.approcher(app,id)
	for essai in 20:
		await engine_idle()
		if app.root_content.find_child("Transfert_contrat_grille",true,false) != null: break
func promise() -> void:
	# Discussion sujet par sujet (07/12) : une fois le rôle promis, l'offre rouvre au sujet Salaire ; les rôles sont au sujet Rôle.
	var sujet_role := app.root_content.find_child("Transfert_contrat_sujet_roleLien",true,false) as Button
	if app.root_content.find_child("Transfert_contrat_role_rotationLien",true,false) == null and sujet_role != null:
		sujet_role.pressed.emit()
		for essai in 10:
			await engine_idle()
			if app.root_content.find_child("Transfert_contrat_role_rotationLien",true,false) != null: break
	var cible: Button = null
	for role in ["titulaire","rotation","espoir","appoint"]:
		var lien := app.root_content.find_child("Transfert_contrat_role_%sLien" % role,true,false) as Button
		if lien == null: continue
		if cible == null: cible = lien
	check(cible != null,"Rôle promis disponible")
	if cible != null:
		cible.pressed.emit()
		for essai in 20:
			await engine_idle()
			if envoi() != null: break
	var sujet_salaire := app.root_content.find_child("Transfert_contrat_sujet_salaireLien",true,false) as Button
	if app.root_content.find_child("Transfert_contrat_salaire_valeur",true,false) == null and sujet_salaire != null:
		sujet_salaire.pressed.emit()
		for essai in 10:
			await engine_idle()
			if app.root_content.find_child("Transfert_contrat_salaire_valeur",true,false) != null: break
# Écran « discussion sujet par sujet » (07/12) : un seul bouton « Envoyer l'offre » remplace les cases (durée × colonne) ;
# le salaire se règle (−/+ ou saisie), les paliers de l'ancienne grille restent en méta de la barre « Ta réplique ».
func envoi() -> Button:
	var b := app.root_content.find_child("Transfert_contrat_envoyer",true,false) as Button
	return b if b != null and not b.disabled and not b.is_queued_for_deletion() else null
func paliers() -> Array:
	var barre: Node = app.root_content.find_child("Transfert_contrat_grille",true,false)
	return barre.get_meta("paliers",[]) if barre != null else []
func reglage_salaire() -> Control:
	return app.root_content.find_child("Transfert_contrat_salaire",true,false) as Control
func montant_salaire() -> Label:
	return app.root_content.find_child("Transfert_contrat_salaire_montant",true,false) as Label
## Salaire hebdomadaire saisi au réglage (comme le joueur : clic sur le montant, texte, Entrée), puis durée d'une saison.
func composer(hebdo: int) -> void:
	var valeur := app.root_content.find_child("Transfert_contrat_salaire_valeur",true,false) as Button
	if valeur == null: return
	valeur.pressed.emit()
	await process_frame
	var champ := app.root_content.find_child("Transfert_contrat_salaire_saisie",true,false) as LineEdit
	if champ == null: return
	# Saisie dans l'unité affichée (07/12/2026) : le joueur tape le montant tel qu'il le lit (mois, an), pas l'hebdomadaire.
	champ.text = "%.0f" % Salary.exact_value(float(hebdo))
	champ.text_submitted.emit(champ.text)
	await engine_idle()
	var une := app.root_content.find_child("Transfert_contrat_duree_1Lien",true,false) as Button
	if une != null: une.pressed.emit()
	for essai in 20:
		await engine_idle()
		if envoi() != null and int(envoi().get_meta("saisons",0)) == 1: break
## Montant tapé au réglage du salaire tel que le joueur le lit dans l'unité choisie.
const Reglage = preload("res://ui/immersive08/reglage_montant.gd")
func saisir_affiche(hebdo: int) -> void:
	var valeur := app.root_content.find_child("Transfert_contrat_salaire_valeur",true,false) as Button
	if valeur == null: return
	valeur.pressed.emit()
	await process_frame
	var champ := app.root_content.find_child("Transfert_contrat_salaire_saisie",true,false) as LineEdit
	if champ == null: return
	champ.text = "%.0f" % Salary.exact_value(float(hebdo))
	champ.text_submitted.emit(champ.text)
	await engine_idle()
## Montant entier, sans décimales (espaces de milliers permis).
func is_valid_amount(texte: String) -> bool:
	var chiffres := texte.replace(" ","").replace(" ","").replace(" ","").replace("€","").strip_edges()
	return chiffres.is_valid_int()
func attendre_affaire(id: String, n: int) -> void:
	for essai in 30:
		await engine_idle()
		var a := Transfert.affaire_du_joueur(app,id)
		if int(a.get("propositions",{}).get("n",0)) >= n or (not a.is_empty() and int(a.get("etape",0)) == 4): break

func check_salary_input(input: SpinBox,unit: String) -> void:
	var number := input.get_line_edit().text.trim_suffix(input.suffix).strip_edges().replace(" ","")
	check(number.is_valid_int(),"Vrai formulaire sans décimales "+unit+" : "+input.get_line_edit().text)
	check(is_equal_approx(input.value,snappedf(input.value,100.0)),"Vrai formulaire en centaines "+unit)
func run() -> void:
	root.size=Vector2i(2560,1440)
	app=load("res://main.tscn").instantiate();root.add_child(app)
	var deadline := Time.get_ticks_msec()+45000
	while app.model.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	check(not app.model.is_empty(),"Vraie application prête")
	app.timer.stop()
	# Accord de Léo via le directeur, 30/11 : carrière Monde (l'offre à une piste passe par les affaires, réservées au Monde).
	# Club 29 et non 102 : au 102, tous les joueurs libres à plus de 2 000 € refusent de venir (vedettes-petits-clubs.cjs).
	app._command("new_career",{"mode":"world-champ","club":29,"start":"veille"});await wait_response()
	if not await Rooms.settle_club_meetings(app,self,check):await app._close(1);return
	var person: Dictionary=app.model.squad[0]
	app.selected_player=str(person.id);app._navigate("Effectif");await settle()
	await ouvrir_fiche(str(person.id))
	var profile := str(app.model.meta.dataDir).path_join("donnees.json")
	var before := FileAccess.get_sha256(profile)
	for unit in Salary.PERIODS:
		await choose_unit(unit,unit=="monthly")
		verifier_fiche(person,unit)
		var reopened := Prefs.new()
		check(reopened.load_profile(str(app.model.meta.dataDir)) and reopened.data.salary_period==unit,"Choix réellement relu sur disque : "+unit)
		check(FileAccess.get_sha256(profile)==before,"Préférence ne modifie pas carrière : "+unit)
		# Accord de Léo via le directeur, 30/11 : l'ancienne fenêtre « Comparer » (ligne Salaire) est supprimée ; le Comparateur
		# plein écran ne montre plus de salaire. Mêmes contrôles sur l'écran qui montre le salaire des deux pistes côte à
		# côte : la tuile « Salaire demandé » du Recrutement, piste A puis piste B, dans l'unité choisie.
		# Pistes A et B : la première et la dernière ligne de la liste (onglet Recherche, sans filtre).
		app.management_ui.market.merge({"immersive_tab":1,"followed":false,"position":"Tous","poste_groupe":"","search":""},true)
		app._navigate("Recrutement");await settle()
		var lignes: Array=app.root_content.find_children("MarketPlayer_*","Button",true,false)
		check(lignes.size()>=2,"Deux pistes dans la liste du Recrutement")
		if lignes.size()<2:await app._close(1);return
		var marche := func(id: String) -> Dictionary:
			for p: Dictionary in app.model.market:
				if str(p.id)==id:return p
			return {}
		var a: Dictionary=marche.call(str(lignes[0].get_meta("player_id")))
		var b: Dictionary=marche.call(str(lignes[-1].get_meta("player_id")))
		var tuiles: Array[String]=[]
		for piste: Dictionary in [a,b]:
			app.management_ui.market.player_id=str(piste.id)
			app._navigate("Recrutement");await settle()
			var tuile: Node=app.root_content.find_child("RecruitmentCostSalary",true,false)
			tuiles.append(" | ".join(texts(tuile)) if tuile!=null else "<absente>")
		check(tuiles[0].contains(Salary.amount(a.salary)),"Recrutement : montant salarial dans unité "+unit+" ("+tuiles[0]+")")
		var unite := Salary.period_label(false).to_lower()
		check(tuiles[1].contains(Salary.amount(b.salary)) and tuiles[0].to_lower().contains(unite) and tuiles[1].to_lower().contains(unite),"Salaires des deux pistes comparables dans la même unité sans précision perdue : "+unit+" ("+tuiles[1]+")")
		app.selected_player=str(person.id);app._navigate("Effectif");await settle()
		await ouvrir_fiche(str(person.id))
		await capture("salaire-joueur-"+unit+"-1440")
	# Retour réel annuel → hebdomadaire, fiche restée ouverte.
	await choose_unit("weekly")
	verifier_fiche(person,"weekly")
	app._navigate("Effectif");await settle()
	# Accord de Léo via le directeur, 30/11 : l'offre à une piste est l'écran « Contrat avec l'agent » (cases de salaire, un clic
	# = la proposition part). Mêmes contrôles sur ses cases : montants dans l'unité choisie, entiers en centaines, source
	# hebdomadaire exacte, rien d'écrit avant le clic, proposition basse sans débit, montant hebdomadaire persisté, signature.
	var target: Dictionary={}
	for candidate: Dictionary in app.model.market:
		if candidate.available and candidate.salary>2000 and candidate.salary<10000:target=candidate;break
	check(not target.is_empty(),"Piste réelle pour vérifier commande")
	if target.is_empty():await app._close(1);return
	var id := str(target.id)
	for unit in Salary.PERIODS:
		await choose_unit(unit)
		await ouvrir_contrat(id)
		await promise()
		var carte := reglage_salaire()
		var montant := montant_salaire()
		check(montant != null and is_valid_amount(montant.text),"Vrai formulaire sans décimales "+unit+" : "+(montant.text if montant != null else "—"))
		check(montant != null and carte != null and montant.text == Salary.exact_amount(int(carte.get_meta("valeur",0))),"Montant affiché = montant envoyé "+unit)
		# Accord de Léo via le directeur, 30/11 : plus de champ prérempli ; la case de sa demande (colonne « DEMANDE », durée
		# voulue) porte EXACTEMENT le salaire hebdomadaire du moteur (demande du devis, jamais sous finance.salaryFloor) et
		# l'affiche dans l'unité choisie.
		var devis: Dictionary = Transfert.devis_libre(app,"",id)
		var demande_moteur: Dictionary = (devis.get("agent",{}) as Dictionary).get("demande",{}) if devis.get("agent") is Dictionary else {}
		var source := maxi(int(demande_moteur.get("salaire",-1)), int(app.model.get("finance",{}).get("salaryFloor",1000)))
		# Raccourci « Demande » (07/12) : porte le salaire de sa demande ; un clic le règle, le montant affiché suit l'unité.
		# Lire le devis peut redessiner la page : le raccourci est attendu comme un joueur attend l'écran.
		for essai in 20:
			if app.root_content.find_child("Transfert_contrat_demande_colonneLien",true,false) != null: break
			await engine_idle()
		var case_source: Node = app.root_content.find_child("Transfert_contrat_demande_colonne",true,false)
		# Le clic redessine la page (nœud libéré) : le salaire porté par le raccourci est lu avant.
		var salaire_raccourci := int(case_source.get_meta("salaire",-1)) if case_source != null else -1
		var raccourci := app.root_content.find_child("Transfert_contrat_demande_colonneLien",true,false) as Button
		if raccourci != null: raccourci.pressed.emit()
		for essai in 10:
			await engine_idle()
			if reglage_salaire() != null and int(reglage_salaire().get_meta("valeur",0)) == source: break
		var montant_source := montant_salaire()
		check(not demande_moteur.is_empty() and salaire_raccourci == source and montant_source != null and int(reglage_salaire().get_meta("valeur",0)) == source and montant_source.text == Salary.exact_amount(source),"Formulaire inchangé conserve source exacte "+unit+" (%d €/sem. ; raccourci %s ; réglage %s)" % [source, str(salaire_raccourci) if salaire_raccourci >= 0 else "absent", str(reglage_salaire().get_meta("valeur",-1)) if reglage_salaire() != null else "absent"])
		# Saisie et − / + dans l'unité affichée (07/12/2026) : le montant tapé se lit dans l'unité choisie et redevient exactement
		# le même hebdomadaire ; « + » passe au cran suivant de l'unité (100 €/sem. ; 500 €/mois et 5 000 €/an, chiffres ronds).
		var cible_hebdo := source + 137
		await saisir_affiche(cible_hebdo)
		var regle := reglage_salaire()
		check(regle != null and int(regle.get_meta("valeur",0)) == cible_hebdo and montant_salaire() != null and montant_salaire().text == Salary.exact_amount(cible_hebdo),"Saisie lue dans l'unité "+unit+" (%d €/sem. tapé « %s », réglé %s)" % [cible_hebdo, "%.0f" % Salary.exact_value(float(cible_hebdo)), str(regle.get_meta("valeur",-1)) if regle != null else "absent"])
		var pas_unite := Reglage.pas_affiche(regle.get_meta("bornes",{}) if regle != null else {"pas":100}, unit)
		var plus := app.root_content.find_child("Transfert_contrat_salaire_plus",true,false) as Button
		var avec_plus := plus != null
		if avec_plus: plus.pressed.emit()
		await engine_idle()
		var apres := int(reglage_salaire().get_meta("valeur",0)) if reglage_salaire() != null else -1
		var affiche_apres := Salary.exact_value(float(apres))
		var cran_ok := apres == cible_hebdo + 100 if unit == "weekly" else (apres > cible_hebdo and is_zero_approx(fmod(affiche_apres, float(pas_unite))) and affiche_apres - Salary.exact_value(float(cible_hebdo)) <= pas_unite)
		check(avec_plus and cran_ok and montant_salaire() != null and montant_salaire().text == Salary.exact_amount(apres),"« + » dans l'unité "+unit+" : %s → %s (cran %d, écrit « %s »)" % [Salary.exact_amount(cible_hebdo), Salary.exact_amount(apres), pas_unite, montant_salaire().text if montant_salaire() != null else "—"])
		await capture("offre-salaire-"+unit+"-1440")
		Pages.fermer(app);await settle()
		check(FileAccess.get_sha256(profile)==before,"Annuler formulaire ne modifie pas carrière "+unit)
	await choose_unit("monthly")
	await ouvrir_contrat(id)
	await promise()
	# Plus basse offre de l'ancienne grille : premier palier, une saison.
	var p_bas := paliers()
	if not p_bas.is_empty(): await composer(int(p_bas[0]))
	var basse := reglage_salaire()
	# Accord de Léo via le directeur, 30/11 : plus de champ de saisie ; même exactitude que l'ancien contrôle
	# (affiché = snappedf(hebdomadaire moteur × 52/12, 100)) sur le montant mensuel de la case, hebdomadaire moteur en méta.
	var hebdo_moteur := int(basse.get_meta("valeur",0)) if basse != null else 0
	check(not p_bas.is_empty() and hebdo_moteur == int(p_bas[0]),"Palier bas réglé (%d €/sem.)" % hebdo_moteur)
	var montant_case := montant_salaire()
	var affiche := montant_case.text.replace(" ","").replace(" ","").replace(" ","").replace("€","").strip_edges() if montant_case != null else ""
	check(hebdo_moteur > 0 and affiche.is_valid_int() and int(affiche) == int(Salary.exact_value(float(hebdo_moteur))) and roundi(float(affiche) * 12.0 / 52.0) == hebdo_moteur,"Montant moteur exact sans édition en mensuel, affiché = envoyé (%d €/sem. → %s)" % [hebdo_moteur, montant_case.text if montant_case != null else "—"])
	var periode: Node = app.root_content.find_child("Transfert_contrat_grille",true,false)
	check(periode != null and " | ".join(texts(periode)).to_lower().contains("mois"),"Saisie dans unité choisie")
	var montant_bas := montant_salaire()
	check(montant_bas != null and is_valid_amount(montant_bas.text),"Vrai formulaire sans décimales monthly commande réelle")
	check(montant_bas != null and montant_bas.text == Salary.exact_amount(int(basse.get_meta("valeur",0))),"Montant affiché = montant envoyé monthly contre-offre")
	var cash: Variant=app.model.finance.cash
	var roster_count: int=app.model.squad.size()
	check(FileAccess.get_sha256(profile)==before,"Modifier saisie mensuelle sans débit ni écriture")
	var hebdo_bas := int(basse.get_meta("valeur",0)) if basse != null else 0
	var bouton := envoi()
	check(bouton != null and int(bouton.get_meta("salaire",0)) == hebdo_bas and int(bouton.get_meta("saisons",0)) == 1,"Offre basse prête à partir (palier bas, une saison)")
	if bouton != null: bouton.pressed.emit()
	await attendre_affaire(id, 1)
	var a := Transfert.affaire_du_joueur(app,id)
	# Accord de Léo via le directeur, 30/11 : l'ancien status == "counter" devient l'affaire ouverte à l'étape 3 (pas d'accord,
	# étape 4) avec au moins une contre-demande de l'agent dans le fil des échanges.
	var echanges: Array = a.get("echanges",[]) if a.get("echanges") is Array else []
	var contre := echanges.any(func(e: Variant): return e is Dictionary and str(e.get("de","")) == "agent" and str(e.get("kind","")) == "contre")
	check(str(a.get("statut","")) == "a_traiter" and int(a.get("etape",0)) == 3 and contre and app.model.finance.cash==cash,"Offre mensuelle basse devient vraie contre-offre sans débit")
	app._command("export");await wait_response()
	var exported: Dictionary=JSON.parse_string(app.model.meta.exportText)
	var found := false
	for affaire: Variant in (exported.state.get("affairesTransferts",{}).get("affaires",{}) as Dictionary).values():
		if affaire is Dictionary and str(affaire.get("playerId","")) == id:
			for e: Variant in affaire.get("echanges",[]):
				if e is Dictionary and str(e.get("de","")) == "nous": found = found or int(e.get("montant",0)) == hebdo_bas
	check(found,"Commande persistée conserve %d euros HEBDO, pas le mensuel" % hebdo_bas)
	await choose_unit("annual")
	await ouvrir_contrat(id)
	# Plus haute offre de l'ancienne grille : dernier palier, une saison.
	for essai in 20:
		await engine_idle()
		if not paliers().is_empty(): break
	var p_haut := paliers()
	if not p_haut.is_empty(): await composer(int(p_haut[-1]))
	var haute := reglage_salaire()
	var montant_haut := montant_salaire()
	check(montant_haut != null and is_valid_amount(montant_haut.text),"annual commande réelle : "+(montant_haut.text if montant_haut != null else "—"))
	check(montant_haut != null and haute != null and montant_haut.text == Salary.amount(int(haute.get_meta("valeur",0))),"%d hebdo affichés en annuels" % (int(haute.get_meta("valeur",0)) if haute != null else 0))
	var hebdo_haut := int(haute.get_meta("valeur",0)) if haute != null else 0
	for essai in 3:
		if essai > 0 and not p_haut.is_empty(): await composer(int(p_haut[-1]))
		var case_haute := envoi()
		if case_haute == null: break
		var n := int(Transfert.affaire_du_joueur(app,id).get("propositions",{}).get("n",0))
		case_haute.pressed.emit()
		await attendre_affaire(id, n + 1)
		if app.root_content.find_child("Transfert_accord_signer",true,false) != null: break
	var fee: Variant=Transfert.affaire_du_joueur(app,id).get("accord",{}).get("indemnite",current_target(id).get("fee",0))
	var signer := app.root_content.find_child("Transfert_accord_signer",true,false) as Button
	if signer != null: signer.pressed.emit()
	await wait_response()
	var conclue := false
	for affaire: Variant in Transfert.affaires(app):
		if affaire is Dictionary and str(affaire.get("playerId","")) == id and str(affaire.get("statut","")) == "conclu": conclue = true
	check(conclue,"Signature autorisée depuis saisie annuelle")
	check(app.model.finance.cash==cash-fee,"Prime unique inchangée par unité")
	var signed_salary: Variant=null
	for player: Dictionary in app.model.squad:
		if str(player.id)==id:signed_salary=player.salary
	check(signed_salary==hebdo_haut and app.model.squad.size()==roster_count+1,"Moteur signe %d hebdo, pas l'annuel" % hebdo_haut)

	var result := FileAccess.open(output.path_join("report.json"),FileAccess.WRITE)
	result.store_string(JSON.stringify({"checks":checks,"failures":failures,"display":DisplayServer.get_name(),"resolution":[2560,1440]},"  "));result.close()
	print("SALAIRES GLOBAUX : %d contrôles ; %d échecs" % [checks,failures.size()])
	await app._close(0 if failures.is_empty() else 1)
