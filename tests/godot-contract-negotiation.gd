extends SceneTree
const ContextualFlow = preload("helpers/contextual_flow.gd")
const Negotiation = preload("res://ui/contract_negotiation.gd")
const Salary = preload("res://ui/salary_display.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var output := OS.get_environment("CD_CONTRACT_NEGOTIATION_OUTPUT")
func _initialize() -> void: call_deferred("run")
func check(value: bool, text: String) -> void:
	checks += 1
	if not value: failures.append(text); printerr("FAIL: ",text)
func settle() -> void:
	for frame in 10: await process_frame
func wait_response() -> void:
	var deadline := Time.get_ticks_msec()+45000
	while app.waiting and Time.get_ticks_msec()<deadline: await process_frame
	await settle()
	check(not app.waiting and app.bridge.last_response_ok,"Réponse réelle du moteur : "+str(app.last_error))
func command(id: String, payload: Dictionary = {}) -> void:
	print("SDK_COMMAND ",Time.get_ticks_msec()," godot-contract-negotiation ",id)
	var accepted: bool=app._command(id,payload)
	check(accepted,"Commande publique acceptée : "+id)
	if not accepted:return
	await wait_response()
func current(id: String, recruiting: bool) -> Dictionary:
	for player: Dictionary in app.model.get("market" if recruiting else "squad",[]):
		if str(player.id)==id: return player
	return {}
## Recrutement : depuis l'écran Recrutement, l'offre est une sous-page « Offre au joueur » (recruitment_pages.gd) qui adopte
## le contenu de la fenêtre commune (masquée). Prolongation : la fenêtre commune reste affichée.
func open(id: String, recruiting: bool) -> ConfirmationDialog:
	app.SquadViews.contract(app,current(id,recruiting),recruiting)
	await settle()
	var dialog := app.find_child("ContractOffer",true,false) as ConfirmationDialog
	# Page « Offre au joueur » : la fenêtre adoptée par la page (une offre rouverte après une contre-offre peut porter un
	# autre nom de nœud tant que l'ancienne n'est pas libérée).
	var hote := app.get_node_or_null("RecrutementHote")
	if recruiting and hote != null and hote.get_meta("fenetre", null) is ConfirmationDialog: dialog = hote.get_meta("fenetre")
	if recruiting:
		var state: Variant = app.management_ui.get("recrutement_page")
		check(dialog != null and not dialog.visible and offer_page() != null and state is Dictionary and state.get("kind") == "negociation" and str(state.get("player_id","")) == id,"Écran commun raccordé : recrutement (Offre au joueur)")
	else:
		check(dialog != null and dialog.visible,"Dialogue commun raccordé : prolongation")
	return dialog
func offer_page() -> Control:
	var page := app.find_child("RecrutementSubpage_negociation",true,false) as Control
	return page if page != null and page.is_visible_in_tree() else null
## Élément de l'offre : dans la page « Offre au joueur » si elle est ouverte, sinon dans la fenêtre.
func part(dialog: ConfirmationDialog, id: String) -> Node:
	var page := offer_page()
	if page != null: return page.find_child(id,true,false)
	return dialog.find_child(id,true,false) if is_instance_valid(dialog) else null
func shown(dialog: ConfirmationDialog, id: String) -> Control:
	var node := part(dialog,id) as Control
	return node if node != null and node.is_visible_in_tree() else null
## Petite fenêtre « La discussion » (pastille d'étape) : valeur d'une tuile, puis fermeture par ✕.
func discussion_tile(dialog: ConfirmationDialog, index: int) -> String:
	var link := shown(dialog,"OffreEtapeLien") as Button
	check(link != null,"Pastille d'étape de la discussion cliquable")
	if link == null: return ""
	link.pressed.emit();await settle()
	var value := shown(dialog,"OffreFenetreDiscussionTuile_%dValeur" % index) as Label
	var text := value.text if value != null else ""
	var close := shown(dialog,"OffreFenetreDiscussionFermer") as Button
	check(value != null and close != null,"Petite fenêtre de la discussion ouverte, avec ✕")
	if close != null:
		close.pressed.emit();await settle()
	return text
## Rôle promis (négociation avec l'agent, idée 18) : obligatoire avant le contrat ; un clic sur la carte le promet.
func promise(dialog: ConfirmationDialog) -> void:
	for role in ["rotation","titulaire","espoir","appoint"]:
		var card := shown(dialog,"NegoRole_"+role) as Button
		if card != null:
			card.pressed.emit();await settle()
			return
	check(false,"Un rôle promis au moins est proposé")
## Envoi : page = un seul clic (« Signer si accord », règle du 23/11) ; fenêtre = validation.
func send(dialog: ConfirmationDialog) -> void:
	if offer_page() == null:
		dialog.confirmed.emit();return
	# Le bouton de la page recopie celui de la fenêtre toutes les 0,25 s (recruitment_pages.gd) : juste après la promesse du
	# rôle il peut encore être grisé. Cause de l'instabilité du « retrait après refus » : envoi raté au mauvais moment.
	var valider := shown(dialog,"RecrutementPageValider") as Button
	var limite := Time.get_ticks_msec()+1500
	while valider != null and valider.disabled and Time.get_ticks_msec()<limite:
		await process_frame
		valider = shown(dialog,"RecrutementPageValider") as Button
	check(valider != null and not valider.disabled,"Signer si accord disponible")
	if valider == null: return
	valider.pressed.emit();await settle()
	check(app.find_child("ContractSignatureConfirmationOk",true,false) == null,"Signature en un clic, sans confirmation en place")
func cancel(dialog: ConfirmationDialog) -> void:
	var page_cancel := shown(dialog,"RecrutementPageAnnuler") as Button
	if page_cancel != null: page_cancel.pressed.emit()
	elif is_instance_valid(dialog): dialog.canceled.emit()
	await settle()
func capture(name: String) -> void:
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image.get_size()==Vector2i(2560,1440),"Capture réelle 2560×1440")
	check(image.save_png(output.path_join(name+".png"))==OK,"Capture "+name)
## Contexte de l'offre de prolongation (negociation_agent.construire : meta « ctx » de la toile).
func ctx_of(dialog: ConfirmationDialog) -> Dictionary:
	var toile := dialog.find_child("OffreVisuelle",true,false) if is_instance_valid(dialog) else null
	var c: Variant = toile.get_meta("ctx",{}) if toile != null else {}
	return c if c is Dictionary else {}
## Textes visibles fautifs : montant sans espace des milliers (« 2715 € »), réplique de l'agent sans point final.
func textes_fautifs(racine: Node) -> Array:
	var colle := RegEx.create_from_string("\\d{4,}\\s?€")
	var out := []
	if racine == null: return out
	for n: Node in racine.find_children("*","Label",true,false):
		var l := n as Label
		if l.is_visible_in_tree() and (colle.search(l.text) != null or l.text.strip_edges().ends_with("mieux")): out.append(l.text)
	return out
var promis_prolong := ""
func low_offer(id: String, recruiting: bool) -> void:
	var dialog: ConfirmationDialog = await open(id,recruiting)
	await promise(dialog)
	if not recruiting: promis_prolong = str(ctx_of(dialog).get("role",""))
	var salary := part(dialog,"OfferSalary") as SpinBox
	var years := part(dialog,"OfferYears") as SpinBox
	salary.value=1000
	years.value=years.min_value
	if recruiting:
		await send(dialog)
		await wait_response()
		return
	# Prolongation (correctif du 07/12/2026) : Signer ne grille jamais une proposition ; salaire trop bas = « Trop bas. » et
	# Signer grisé. La proposition basse (rôle promis compris, conditions gardées par le moteur comme depuis l'écran) part par
	# la commande publique, pour obtenir la vraie contre-offre puis le retrait.
	await settle()
	var envoi := {"playerId":id,"salary":Salary.input_weekly(salary),"years":int(years.value),"confirmed":true,"memoriser":true}
	if not promis_prolong.is_empty(): envoi["role"] = promis_prolong
	check(dialog.get_ok_button().disabled and "Trop bas." in fil_agent(dialog),"Trop bas : Signer grisé, rien n'est envoyé (%s)" % str(fil_agent(dialog)))
	dialog.confirmed.emit();await settle()
	check(not app.waiting,"Trop bas : Valider ne part pas")
	dialog.canceled.emit();await settle()
	await command("extend_contract",envoi)
## Répliques de l'agent dans le fil de la prolongation.
func fil_agent(dialog: ConfirmationDialog) -> Array:
	var out := []
	for i in 12:
		var l := dialog.find_child("NegoBulle_%dTexte" % i,true,false) as Label if is_instance_valid(dialog) else null
		if l != null: out.append(l.text)
	return out
## Écran « Contrat avec l'agent » (recrutement d'une piste du marché, accord de Léo via le directeur, 30/11).
const T = preload("res://ui/immersive08/transfert_kit.gd")
const Pages = preload("res://ui/immersive08/recruitment_pages.gd")
const Offre = preload("res://ui/offre_visuelle.gd")
const NegoAgent = preload("res://ui/negociation_agent.gd")
const Retour = preload("res://ui/decision_feedback.gd")
const G = preload("res://ui/game_skin.gd")
var promis := ""
func wait_engine() -> void:
	var deadline := Time.get_ticks_msec()+45000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec()<deadline: await process_frame
	await settle()
func visible_node(id: String) -> Control:
	var n := app.root_content.find_child(id,true,false) as Control if is_instance_valid(app.root_content) else null
	return n if n != null and n.is_visible_in_tree() else null
func contrat_page() -> Control:
	return visible_node("RecrutementSubpage_contrat_agent")
## Discussion sujet par sujet (07/12/2026) : un seul bouton d'envoi, « Envoyer l'offre », actif quand l'offre composée peut
## partir (avant : les cases cliquables de la grille).
func cases() -> Array:
	return app.root_content.find_children("Transfert_contrat_envoyer","Button",true,false).filter(func(b: Node): return not b.is_queued_for_deletion() and not (b as Button).disabled)
## Salaire saisi comme le joueur (sujet Salaire, clic sur le montant, texte, Entrée) puis la durée en bouton ; attend l'offre prête.
func composer(salaire: int, saisons: int) -> Button:
	if visible_node("Transfert_contrat_salaire_valeur") == null:
		var sujet := visible_node("Transfert_contrat_sujet_salaireLien") as Button
		if sujet != null: sujet.pressed.emit();await wait_engine()
	var valeur := visible_node("Transfert_contrat_salaire_valeur") as Button
	if valeur == null: return null
	valeur.pressed.emit();await process_frame
	var champ := visible_node("Transfert_contrat_salaire_saisie") as LineEdit
	if champ == null: return null
	champ.text = str(salaire);champ.text_submitted.emit(champ.text);await wait_engine()
	var duree := visible_node("Transfert_contrat_duree_%dLien" % saisons) as Button
	if duree == null: return null
	duree.pressed.emit()
	return await offre_prete(salaire, saisons)
## « Envoyer l'offre » actif portant exactement ce salaire et ces saisons (devis du moteur reçu), sinon null.
func offre_prete(salaire: int, saisons: int) -> Button:
	for essai in 20:
		await wait_engine()
		for b: Node in cases():
			var envoi: Dictionary = b.get_meta("envoi",{})
			if int(envoi.get("salaire",-1)) == salaire and int(envoi.get("saisons",-1)) == saisons: return b as Button
	return null
## Vrais événements souris / clavier (coordonnées du viewport).
func souris_sur(c: Control, appui: bool) -> void:
	var p := c.get_global_transform_with_canvas() * (c.size / 2.0)
	var m := InputEventMouseMotion.new();m.position = p;m.global_position = p;root.push_input(m,true)
	var b := InputEventMouseButton.new();b.button_index = MOUSE_BUTTON_LEFT;b.pressed = appui;b.position = p;b.global_position = p;root.push_input(b,true)
func frappe(texte: String) -> void:
	for ch in texte:
		for appui in [true,false]:
			var k := InputEventKey.new();k.keycode = (KEY_0 + int(ch)) as Key;k.physical_keycode = k.keycode;k.unicode = ch.unicode_at(0);k.pressed = appui
			root.push_input(k,true);await process_frame
## Correctifs PR2 (points 6 et 7) : un rendu de la page (réponse du moteur) pendant un appui maintenu sur + ou pendant la
## frappe ne recrée ni le bouton ni le champ ; les crans et les chiffres tapés comptent.
func gestes_reels_pendant_rendu() -> void:
	var sujet := visible_node("Transfert_contrat_sujet_salaireLien") as Button
	if visible_node("Transfert_contrat_salaire_valeur") == null and sujet != null: sujet.pressed.emit();await wait_engine()
	var reg := visible_node("Transfert_contrat_salaire")
	var plus := visible_node("Transfert_contrat_salaire_plus")
	var pas := int((reg.get_meta("bornes",{}) as Dictionary).get("pas",100)) if reg != null else 100
	var v0 := int(reg.get_meta("valeur",0)) if reg != null else -1
	var tient := false
	if plus != null:
		souris_sur(plus,true)
		await create_timer(.6).timeout
		app._render()
		await create_timer(1.2).timeout
		tient = is_instance_valid(plus) and plus.is_inside_tree() and not plus.is_queued_for_deletion()
		if is_instance_valid(plus): souris_sur(plus,false)
		await wait_engine()
	reg = visible_node("Transfert_contrat_salaire")
	var v1 := int(reg.get_meta("valeur",0)) if reg != null else -1
	check(tient and (v1 - v0) / maxi(1,pas) >= 5,"Maintien sur + avec un rendu pendant l'appui : bouton gardé, %d crans" % ((v1 - v0) / maxi(1,pas)))
	var valeur := visible_node("Transfert_contrat_salaire_valeur")
	var tape := str(maxi(1,v1 - 3 * pas))
	var garde := false
	if valeur != null:
		souris_sur(valeur,true);await process_frame;souris_sur(valeur,false)
		await settle()
		var champ := visible_node("Transfert_contrat_salaire_saisie") as LineEdit
		if champ != null:
			await frappe(tape.left(2))
			app._render()
			await process_frame
			await frappe(tape.substr(2))
			garde = is_instance_valid(champ) and champ.is_inside_tree() and champ.text == tape
			var entree := InputEventKey.new();entree.keycode = KEY_ENTER;entree.physical_keycode = KEY_ENTER;entree.pressed = true;root.push_input(entree,true)
			await wait_engine()
	reg = visible_node("Transfert_contrat_salaire")
	var v2 := int(reg.get_meta("valeur",0)) if reg != null else -1
	check(garde and absi(v2 - int(tape)) <= pas and visible_node("Transfert_contrat_salaire_saisie") == null,"Frappe avec un rendu pendant la saisie : champ gardé, %d / %s" % [v2, tape])
func approcher(id: String) -> void:
	T.approcher(app,id)
	for essai in 20:
		await wait_engine()
		if visible_node("Transfert_contrat_grille") != null or visible_node("Transfert_contrat_ferme") != null: break
## Discussion sujet par sujet (07/12) : la carte du rôle promis se lit au sujet Rôle ; on revient ensuite au sujet Salaire.
func role_choisi(role: String) -> bool:
	var sujet_role := visible_node("Transfert_contrat_sujet_roleLien") as Button
	if sujet_role != null: sujet_role.pressed.emit();await wait_engine()
	var carte := visible_node("Transfert_contrat_role_"+role)
	var choisi := carte != null and bool(carte.get_meta("choisi",false))
	var sujet_salaire := visible_node("Transfert_contrat_sujet_salaireLien") as Button
	if sujet_salaire != null: sujet_salaire.pressed.emit();await wait_engine()
	return choisi
func promettre() -> void:
	for role in ["rotation","titulaire","espoir","appoint"]:
		var lien := visible_node("Transfert_contrat_role_%sLien" % role) as Button
		if lien != null:
			lien.pressed.emit();promis = role
			for essai in 20:
				await wait_engine()
				if not cases().is_empty(): break
			return
	check(false,"Un rôle promis au moins est proposé")
## Petite fenêtre « La discussion » (pastille des propositions) : valeur d'une tuile, puis fermeture par ✕.
func discussion_contrat(index: int) -> String:
	# Réponse d'un devis en cours = page reconstruite : on la laisse arriver avant le clic, comme un joueur.
	await wait_engine()
	var link := visible_node("Transfert_contrat_etapeLien") as Button
	check(link != null,"Pastille d'étape de la discussion cliquable")
	if link == null: return ""
	link.pressed.emit();await settle()
	var value := visible_node("Transfert_contrat_etapeFenetreTuile_%dValeur" % index) as Label
	if value == null:
		var tuile := visible_node("Transfert_contrat_etapeFenetreTuile_%d" % index)
		if tuile != null:
			for l: Node in tuile.find_children("*","Label",true,false): value = l;break
	var text := value.text if value != null else ""
	var close := visible_node("Transfert_contrat_etapeFenetreFermer") as Button
	check(value != null and close != null,"Petite fenêtre de la discussion ouverte, avec ✕")
	if close != null:
		close.pressed.emit();await settle()
	return text
func affaire_libre(id: String) -> Dictionary:
	var derniere := {}
	for a: Variant in T.affaires(app):
		if a is Dictionary and str(a.get("playerId","")) == id and bool(a.get("libre",false)) and (derniere.is_empty() or int(str(a.get("id","a0")).substr(1)) > int(str(derniere.get("id","a0")).substr(1))): derniere = a
	return derniere
## Proposition basse : rôle promis, le palier le plus bas du staff sur la durée la plus courte (composée, puis envoyée).
func low_offer_contrat(id: String) -> void:
	await approcher(id)
	if str(T.charge_libre(app,id).get("role","")).is_empty(): await promettre()
	var n_avant := int(affaire_libre(id).get("propositions",{}).get("n",0))
	var basse: Button = null
	var barre := visible_node("Transfert_contrat_grille")
	var paliers: Array = barre.get_meta("paliers",[]) if barre != null else []
	for duree in [1,2,3]:
		if paliers.is_empty(): break
		basse = await composer(int(paliers[0]), duree)
		if basse != null: break
	check(basse != null,"Offre au palier le plus bas prête à partir")
	if basse == null: return
	basse.pressed.emit()
	for essai in 30:
		await wait_engine()
		var a := affaire_libre(id)
		if int(a.get("propositions",{}).get("n",0)) > n_avant or str(a.get("statut","")) != "a_traiter": break
## Défaut du 30/11 (accord de Léo via le directeur) : la demande d'un agent de piste est arrondie à la dizaine (290 €), son
## minimum à la centaine supérieure (300 €) ; la case « DEMANDE » envoyait 290 € et l'agent contre-proposait 300 €.
## Pistes dont la demande brute n'est pas un multiple de 100 : la case DEMANDE (durée voulue) envoie exactement la demande
## affichée par l'agent, et cette proposition conclut l'accord (étape 4) au premier clic.
func demande_exacte_premier_clic(deja: String) -> void:
	var plancher := float(app.model.get("finance",{}).get("salaryFloor",1000))
	var pistes: Array = []
	for player: Dictionary in app.model.market:
		if str(player.id) != deja and player.available and int(player.salary) % 100 != 0 and float(player.salary) > plancher: pistes.append(str(player.id))
	check(pistes.size() >= 3,"Pistes à demande non multiple de 100 : %d" % pistes.size())
	var essais := 0
	for pid: String in pistes.slice(0, 8):
		if contrat_page() != null: Pages.fermer(app);await settle()
		await approcher(pid)
		if str(T.charge_libre(app,pid).get("role","")).is_empty(): await promettre()
		var d := T.devis_libre(app,"",pid)
		var voulue: Dictionary = (d.get("agent",{}) as Dictionary).get("demande",{}) if d.get("agent") is Dictionary else {}
		var grille_node := visible_node("Transfert_contrat_grille")
		var attendu := maxi(int(voulue.get("salaire",0)), int(grille_node.get_meta("plancher",0)) if grille_node != null else 0)
		# Raccourci « Demande » (sa demande exacte, au plancher au moins) et durée voulue : « Envoyer l'offre » porte exactement ces conditions.
		# Lire le devis peut redessiner la page : le raccourci est attendu comme un joueur attend l'écran.
		for essai in 20:
			if visible_node("Transfert_contrat_demande_colonneLien") != null: break
			await wait_engine()
		# Chaque clic redessine la page (nœuds libérés) : présence notée avant le clic.
		var raccourci := visible_node("Transfert_contrat_demande_colonneLien") as Button
		var avec_raccourci := raccourci != null
		if avec_raccourci: raccourci.pressed.emit();await wait_engine()
		var voulue_duree := visible_node("Transfert_contrat_duree_%dLien" % int(voulue.get("saisons",0))) as Button
		var avec_duree := voulue_duree != null
		if avec_duree: voulue_duree.pressed.emit()
		var bouton: Button = null
		if avec_raccourci and avec_duree: bouton = await offre_prete(attendu, int(voulue.get("saisons",0)))
		var envoi: Dictionary = bouton.get_meta("envoi",{}) if bouton != null else {}
		var etiquette := visible_node("Transfert_contrat_demande_salaire") as Label
		check(bouton != null and not voulue.is_empty() and int(envoi.get("salaire",-1)) == attendu and int(envoi.get("saisons",-1)) == int(voulue.get("saisons",0)) and etiquette != null and etiquette.text.contains(Salary.exact_amount(attendu)),"DEMANDE de %s : affichée et envoyée à %d € (%s)" % [pid, attendu, JSON.stringify(envoi)])
		if bouton == null: continue
		bouton.pressed.emit()
		for essai in 30:
			await wait_engine()
			if int(affaire_libre(pid).get("propositions",{}).get("n",0)) >= 1: break
		var a := affaire_libre(pid)
		var echanges: Array = a.get("echanges",[]) if a.get("echanges") is Array else []
		var contre := echanges.any(func(e: Variant): return e is Dictionary and str(e.get("de","")) == "agent" and str(e.get("kind","")) == "contre")
		check(int(a.get("etape",0)) == 4 and int(a.get("propositions",{}).get("n",0)) == 1 and not contre,"Piste %s (demande %d €) : accord au premier clic sur DEMANDE (étape %d, %d proposition(s), contre %s, %s, échanges %s)" % [pid, attendu, int(a.get("etape",0)), int(a.get("propositions",{}).get("n",0)), str(contre), str(a.get("statut","")), JSON.stringify(echanges)])
		essais += 1
	check(essais >= 3,"Demande exacte vérifiée sur au moins 3 pistes : %d" % essais)
	if contrat_page() != null: Pages.fermer(app);await settle()
func run() -> void:

	root.size=Vector2i(2560,1440)
	app=load("res://main.tscn").instantiate();root.add_child(app)
	var until := Time.get_ticks_msec()+45000
	while app.model.is_empty() and Time.get_ticks_msec()<until: await process_frame
	app.timer.stop()
	check(not app.model.is_empty(),"Application reliée au vrai moteur")
	# Accord de Léo via le directeur, 30/11 : carrière Monde (les affaires de transfert n'existent qu'en Monde) ; le recrutement
	# d'une piste du marché passe par l'écran « Contrat avec l'agent » (affaire libre). Mêmes contrôles et mêmes seuils sur
	# ses éléments ; la partie prolongation (fenêtre commune) ne change pas.
	# Club 29 (élite, salaires de l'effectif au-dessus de 2 000 €/sem. comme le club 0 de l'ancien mode) : la prolongation
	# garde son critère « salaire > 2 000 » ; au club 102 aucun joueur ne l'atteint (1 820 € au plus, mesuré le 30/11).
	await command("new_career",{"mode":"world-champ","club":29,"start":"veille"})
	await ContextualFlow.settle_club_meetings(app, self, check)
	app._navigate("Recrutement");await settle()
	var target: Dictionary={}
	# Piste nettement au-dessus du plancher : une offre au plancher est toujours refusée (jamais un accord par hasard).
	var plancher := float(app.model.get("finance",{}).get("salaryFloor",1000))
	for player: Dictionary in app.model.market:
		if player.available and player.salary>plancher*3: target=player;break
	check(not target.is_empty(),"Piste réelle négociable")
	if target.is_empty(): await app._close(1);return
	# Patience de l'agent cachée (idée 24), ton « À tout prix » donné comme un manager.
	await command("agent_ton",{"playerId":str(target.id),"ton":"tout_prix"})
	check(current(str(target.id),true).get("agent",{}).get("ton","") == "tout_prix","Ton donné à l'agent")
	var id := str(target.id)
	var profile := str(app.model.meta.dataDir).path_join("donnees.json")
	var before := FileAccess.get_sha256(profile)
	var cash: Variant=app.model.finance.cash
	var count: int=app.model.squad.size()
	await approcher(id)
	var page := contrat_page()
	var state: Variant = app.management_ui.get("recrutement_page")
	check(page != null and state is Dictionary and state.get("kind") == "contrat_agent" and str(state.get("player_id","")) == id,"Écran commun raccordé : recrutement (Offre au joueur)")
	# Rôle promis obligatoire : contrat fermé (aucune case cliquable) tant qu'aucun rôle n'est promis.
	check(cases().is_empty() and visible_node("Transfert_contrat_role_rotation") != null and visible_node("Transfert_contrat_grille") != null,"Rôle promis obligatoire avant le contrat")
	await settle();await create_timer(.3).timeout
	check(cases().is_empty(),"Signature grisée sans rôle promis")
	await promettre()
	var ouvert := not cases().is_empty()
	var promis_vu: bool = await role_choisi(promis)
	check(ouvert and promis_vu,"Rôle promis : contrat ouvert")
	var viewport := Rect2(Vector2.ZERO,root.get_visible_rect().size)
	page = contrat_page()
	check(page != null and page.size.x>=1450 and viewport.grow(1).encloses(page.get_global_rect()) and visible_node("Transfert_contrat_grille") != null,"Surface de négociation conçue pour1440p")
	# Discussion sujet par sujet (07/12/2026) : le montant est celui du réglage du salaire (− / +, saisie, image B). Plancher de
	# lisibilité inchangé (18 px) ; la borne haute de 22 px (taille des anciennes cases) devient 40 px, la taille du réglage
	# (à valider par le directeur, voir le rapport).
	var montant := visible_node("Transfert_contrat_salaire_montant") as Label
	check(montant != null and montant.get_theme_font_size("font_size")>=18 and montant.get_theme_font_size("font_size")<=40,"Montant lisible en1440p (%s)" % (str(montant.get_theme_font_size("font_size")) if montant != null else "absent"))
	var retour := visible_node("RecrutementRetour") as Button
	check(retour != null and retour.has_focus(),"Annulation focalisée par défaut")
	var portrait: Node = null
	var bandeau := visible_node("Transfert_commun_joueur")
	if bandeau != null:
		for n: Node in bandeau.find_children("*","",true,false):
			if str(n.get_meta("player_id","")) == id: portrait = n;break
	check(portrait != null,"Portrait existant rattaché au bon joueur")
	check((await discussion_contrat(0)).begins_with("0"),"Prochaine proposition : 1 (aucune encore)")
	await wait_engine()
	# Budgets de l'offre (masse salariale, budget de transferts) : lecture seule, rien n'est transmis.
	var requests: int=app.bridge._next_id
	await create_timer(.3).timeout
	check(not cases().is_empty() and not (cases()[0] as Button).disabled,"Signer si accord disponible une fois le rôle promis")
	check(visible_node("Transfert_contrat_masse") != null and visible_node("Transfert_commun_budget") != null and visible_node("Transfert_contrat_demande_salaire") != null,"Budgets à gauche, bulles de l'agent à droite")
	check(app.bridge._next_id==requests and FileAccess.get_sha256(profile)==before and app.model.finance.cash==cash,"Saisie et lecture ne débitent ni écrivent")
	await capture("contrat-recrutement-initial-1440")
	await gestes_reels_pendant_rendu()
	var escape :=InputEventKey.new();escape.keycode=KEY_ESCAPE;escape.pressed=true;root.push_input(escape,true)
	await settle()
	check(contrat_page() == null,"Échap ferme sans proposition")
	check(FileAccess.get_sha256(profile)==before and T.affaire_du_joueur(app,id).is_empty(),"Annuler n'envoie aucune proposition")
	if contrat_page() != null: Pages.fermer(app);await settle()
	await low_offer_contrat(id)
	var a := T.affaire_du_joueur(app,id)
	check(str(a.get("statut","")) == "a_traiter" and int(a.get("etape",0)) == 3 and (a.get("agent",{}) as Dictionary).get("demande") is Dictionary,"Vraie contre-offre moteur")
	check(app.model.finance.cash==cash and app.model.squad.size()==count,"Contre-offre sans signature ni débit")
	await command("snapshot")
	a = T.affaire_du_joueur(app,id)
	var counter: Dictionary=(a.get("agent",{}) as Dictionary).get("demande",{})
	var counter_disk := FileAccess.get_sha256(profile)
	# Rechargement en pleine négociation : l'état de l'écran est perdu (rôle, prime, clause) ; seule reste la carrière, où le
	# moteur garde les conditions de l'offre envoyée dans l'affaire (offreGardee, clé `memoriser`).
	app.management_ui.erase("transfert")
	var garde: Variant = a.get("offreGardee")
	check(garde is Dictionary and str((garde as Dictionary).get("role","")) == promis,"Offre envoyée gardée pour un rechargement (%s)" % JSON.stringify(garde))
	await approcher(id)
	var ouvert_c := not cases().is_empty()
	var promis_c: bool = await role_choisi(promis)
	check(str(T.charge_libre(app,id).get("role","")) == promis and promis_c and ouvert_c,"Contre-offre : le rôle promis reste promis")
	var demande_label := visible_node("Transfert_contrat_demande_salaire") as Label
	check(demande_label != null and demande_label.text.contains(Salary.exact_amount(counter.get("salaire",0))),"Contre-offre retrouvée après snapshot")
	var fautifs_r := textes_fautifs(contrat_page())
	check(fautifs_r.is_empty(),"Contrat recrue : montants exacts avec espace des milliers, répliques ponctuées (%s)" % str(fautifs_r))
	check(int(a.get("propositions",{}).get("n",0))==1,"Numéro réellement enregistré")
	check((await discussion_contrat(0)).begins_with("1"),"Prochaine tentative : 2 (une faite)")
	var allumee := false
	for r in ["satisfait","reserve","agace"]:
		var p := visible_node("Transfert_contrat_reaction_"+r)
		if p != null and bool(p.get_meta("allumee",false)): allumee = true
	check(allumee and visible_node("NegoPropo_1") == null,"Humeur de l'agent, plus de ronds numérotés")
	# Contre-offre reprise : la colonne de sa demande est signalée ; la case de sa demande (saisons voulues) porte son salaire.
	var reuse := visible_node("Transfert_contrat_demande_colonne")
	check(reuse != null,"Contre-offre cliquable")
	# Accord de Léo via le directeur, 30/11 : plus de champ de saisie ; la colonne « DEMANDE » porte EXACTEMENT sa demande et
	# la case de la durée qu'il veut envoie exactement ce salaire et ces saisons (même exactitude que l'ancien contrôle).
	# Accord de Léo via le directeur, 30/11 : une case ne part jamais sous le plancher hebdomadaire du moteur ; la valeur
	# attendue est max(demande, plancher), toujours exacte. Cette piste (club 29, salaire > 3 × plancher) garde le cas
	# d'une demande AU-DESSUS du plancher, où la case porte exactement la demande de l'agent.
	var grille_node := visible_node("Transfert_contrat_grille")
	var plancher_devis := int(grille_node.get_meta("plancher",-1)) if grille_node != null else -1
	check(plancher_devis > 0 and int(counter.get("salaire",0)) > plancher_devis,"Contre-offre au-dessus du plancher (%d > %d)" % [int(counter.get("salaire",0)), plancher_devis])
	var attendu := maxi(int(counter.get("salaire",0)), plancher_devis)
	# Raccourci « Demande » puis la durée de sa contre-offre : « Envoyer l'offre » porte exactement ses conditions.
	var raccourci_c := visible_node("Transfert_contrat_demande_colonneLien") as Button
	if raccourci_c != null: raccourci_c.pressed.emit()
	await wait_engine()
	var duree_c := visible_node("Transfert_contrat_duree_%dLien" % int(counter.get("saisons",0))) as Button
	if duree_c != null: duree_c.pressed.emit()
	var reprise: Button = await offre_prete(attendu, int(counter.get("saisons",0)))
	var envoi: Dictionary = reprise.get_meta("envoi",{}) if reprise != null else {}
	check(reprise != null and not reprise.disabled and int(envoi.get("salaire",-1)) == attendu and int(envoi.get("saisons",-1)) == int(counter.get("saisons",0)),"Reprendre contre-offre copie conditions exactes (%d saisons · %d · envoi %s)" % [int(counter.get("saisons",0)), attendu, JSON.stringify(envoi)])
	check(FileAccess.get_sha256(profile)==counter_disk and app.model.finance.cash==cash,"Reprendre conditions ne transmet pas l'offre")
	await capture("contrat-recrutement-contreoffre-1440")
	var retour_c := visible_node("Transfert_contrat_retour") as Button
	if retour_c != null: retour_c.pressed.emit();await settle()
	check(contrat_page() == null,"Annuler ferme l'écran d'offre")
	# Refus jusqu'à la rupture : entre la 2e et la 5e proposition selon la patience de l'agent (3 au plus dans une affaire).
	var refus := 1
	while refus < 5 and str(affaire_libre(id).get("statut","")) == "a_traiter" and int(affaire_libre(id).get("etape",0)) == 3:
		await low_offer_contrat(id);refus += 1
	check(str(affaire_libre(id).get("statut","")) == "refuse","Retrait réel après %d refus (%s)" % [refus, JSON.stringify(affaire_libre(id)).left(300)])
	check(refus >= 2 and refus <= 5,"Patience de l'agent entre 2 et 5 propositions : %d" % refus)
	if contrat_page() != null: Pages.fermer(app)
	# Rendez-vous obligatoire en attente : aucune consultation automatique (le moteur la refuserait, fenêtre d'erreur).
	var vie: Dictionary = app.model.get("clubLife", {})
	var reunions_avant: Variant = vie.get("clubMeetings", {})
	vie["clubMeetings"] = {"scene":null,"queue":[{"kind":"press"}]}
	T.cache(app).devis.clear();T.cache(app).demande.clear();T.cache(app).dernier.clear()
	var derniere := str(app.last_command)
	var rompue: bool = T.rompue_libre(app,id)
	await settle()
	check(not rompue and T.cache(app).demande.is_empty() and str(app.last_command) == derniere,"Rendez-vous en attente : aucune consultation envoyée (%s · %s)" % [str(T.cache(app).demande.keys()), str(app.last_command)])
	await wait_engine()
	vie["clubMeetings"] = reunions_avant
	# Vrai chemin du jeu vers la ligne d'une piste : lecture remise à neuf (poste du besoin compris), piste ciblée.
	app.navigation_controller._set_market_target(id,str(current(id,true).get("name","")))
	app._navigate("Recrutement");await settle()
	# Seul le devis (lecture) dit si la discussion est encore fermée : réponse du moteur attendue avant de lire le bouton.
	var consult: Button = null
	for essai in 20:
		await wait_engine()
		consult = app.find_child("OfferRecruitment",true,false) as Button
		if consult != null and consult.text.to_lower().contains("consulter"): break
	check(consult != null and not consult.disabled and consult.text.to_lower().contains("consulter"),"Recrutement propose une consultation du retrait (%s · désactivé %s · piste du bouton %s, attendue %s · erreur « %s »)" % [consult.text if consult != null else "absent", str(consult.disabled) if consult != null else "—", str(consult.get_meta("player_id","")) if consult != null else "—", id, str(app.last_error)])
	if consult != null:
		consult.pressed.emit();await settle()
	for essai in 20:
		if visible_node("Transfert_contrat_refus_ferme") != null: break
		await wait_engine()
	check(contrat_page() != null,"La consultation réelle ouvre le dossier retiré (route %s · page %s)" % [str(app.route), JSON.stringify(app.management_ui.get("recrutement_page",{}))])
	check(cases().is_empty(),"Retrait interdit la confirmation dans l'interface (%d case(s) cliquable(s))" % cases().size())
	var ferme := visible_node("Transfert_contrat_refus_ferme")
	var pastilles_refus: Array = app.root_content.find_children("Transfert_contrat_refus*","",true,false).map(func(n: Node): return str(n.name))
	check(ferme != null,"Dossier retiré : discussion close affichée (pastilles de refus %s · erreur « %s »)" % [str(pastilles_refus), str(app.last_error)])
	check(ferme != null and ferme.tooltip_text.contains("prochaine journée"),"Reprise le jour suivant expliquée (%s)" % (ferme.tooltip_text if ferme != null else "pastille absente"))
	var withdrawn_disk := FileAccess.get_sha256(profile)
	app._command("affaire_contrat",{"playerId":id,"salaire":int(target.salary),"saisons":1,"role":promis});await wait_engine()
	check(not app.bridge.last_response_ok and FileAccess.get_sha256(profile)==withdrawn_disk and app.model.finance.cash==cash,"Confirmation forcée d'un dossier verrouillé ne commande rien (réponse acceptée %s · erreur « %s »)" % [str(app.bridge.last_response_ok), str(app.last_error)])
	await capture("contrat-recrutement-retrait-1440")
	if contrat_page() != null: Pages.fermer(app);await settle()

	var dialog: ConfirmationDialog
	var renewal: Dictionary={}
	for player: Dictionary in app.model.squad:
		if player.get("renewal",{}).get("available",false) and player.salary>2000: renewal=player;break
	check(not renewal.is_empty(),"Prolongation réelle disponible")
	if renewal.is_empty(): await app._close(1);return
	var renewal_id := str(renewal.id)
	await low_offer(renewal_id,false)
	check(current(renewal_id,false).renewal.negotiation.status=="counter","Contre-offre réelle pour prolongation")
	# Rechargement en pleine prolongation : le rôle promis de l'offre envoyée revient (gardé par le moteur dans la discussion).
	app.management_ui.erase("negociation_roles")
	check(str(current(renewal_id,false).renewal.negotiation.get("offreGardee",{}).get("role","")) == promis_prolong,"Prolongation : rôle de l'offre gardé dans la discussion")
	dialog=await open(renewal_id,false)
	check(not promis_prolong.is_empty() and str(ctx_of(dialog).get("role","")) == promis_prolong,"Prolongation rechargée : rôle promis repris (%s / %s)" % [str(ctx_of(dialog).get("role","")), promis_prolong])
	var c_p := ctx_of(dialog)
	# Contre-offre rouverte (correctif du 07/12/2026) : la durée de la contre-offre et le salaire demandé pour ce rôle et cette
	# durée (jamais le salaire du devis, demandé sans rôle), au plancher au moins.
	var nego_r: Dictionary = current(renewal_id,false).renewal.negotiation
	var ans_r := int((c_p.years as SpinBox).value) if c_p.get("years") is SpinBox else -1
	var attendu_r := maxi(Offre.seuil_du_role(current(renewal_id,false).renewal, promis_prolong, ans_r), NegoAgent.plancher(c_p)) if not c_p.is_empty() else -1
	check(ans_r == int(nego_r.get("years",0)) and c_p.get("salary") is SpinBox and Salary.input_weekly(c_p.salary) == attendu_r,"Contre-offre rouverte : durée %d / %d, salaire %d / %d" % [ans_r, int(nego_r.get("years",0)), Salary.input_weekly(c_p.salary) if c_p.get("salary") is SpinBox else -1, attendu_r])
	# Demande sous le plancher (jeunes à petit salaire, club 102 : seuil 200 € pour un plancher de 210 €) : la demande affichée
	# et la contre-offre restent au plancher, le montant que le moteur accepte.
	if not c_p.is_empty() and c_p.quote.get("roles") is Dictionary:
		var c_bas: Dictionary = c_p.duplicate()
		c_bas["quote"] = (c_p.quote as Dictionary).duplicate(true)
		for r: Dictionary in c_bas.quote.roles.liste:
			r["salary"] = 1
			r["seuils"] = [1, 1, 1]
		var d_bas := NegoAgent.donnees(c_bas)
		var plancher_p := NegoAgent.plancher(c_p)
		check(plancher_p > 1 and NegoAgent._demande_role(c_bas, promis_prolong) == plancher_p and int(d_bas.demande) == plancher_p and int(d_bas.cible) >= plancher_p,"Demande jamais sous le plancher (%d · %d · %d / %d)" % [NegoAgent._demande_role(c_bas, promis_prolong), int(d_bas.demande), int(d_bas.cible), plancher_p])
	var sujet_salaire := dialog.find_child("NegoSujet_salaireLien",true,false) as Button
	if sujet_salaire != null: sujet_salaire.pressed.emit()
	elif c_p.get("redessiner") is Callable:
		c_p["sujet"] = "salaire";(c_p.redessiner as Callable).call()
	await settle()
	var champ := dialog.find_child("OfferSalary",true,false) as SpinBox
	var affiche := champ.get_line_edit().get_node_or_null("NegoSalaireAffiche") as Label if champ != null else null
	check(affiche != null and champ != null and affiche.visible and affiche.text == Salary.exact(Salary.input_weekly(champ)) and not RegEx.create_from_string("\\d{4,}").search(affiche.text),"Salaire saisi écrit avec l'espace des milliers (%s)" % (affiche.text if affiche != null else "absent"))
	var fautifs_p := textes_fautifs(dialog.find_child("OffreVisuelle",true,false))
	check(fautifs_p.is_empty(),"Prolongation : montants exacts avec espace des milliers, répliques ponctuées (%s)" % str(fautifs_p))
	check(Retour._ecrit("Offre de 1900 € sur 3 saison(s)") == "Offre de 1 900 € sur 3 saisons" and Retour._ecrit("1 saison(s)") == "1 saison","Bandeau : milliers espacés, saisons accordées")
	check(dialog.find_child("OfferSummary",true,false).text.contains("écart") and dialog.find_child("OfferSummary",true,false).text.contains("Échéance actuelle"),"Contrat actuel et écart conservés")
	await capture("contrat-prolongation-contreoffre-1440")
	var renewal_quote: Dictionary=current(renewal_id,false).renewal.duplicate(true)
	dialog.find_child("ContractUseCounteroffer",true,false).pressed.emit();await settle()
	var agreed_salary := Salary.input_weekly(dialog.find_child("OfferSalary",true,false) as SpinBox)
	var pre_signature_cash: Variant=app.model.finance.cash
	dialog.confirmed.emit();await wait_response()
	check(app.model.meta.negotiation.status=="signed","Signature réelle après autorisation explicite")
	check(app.model.finance.cash==pre_signature_cash-renewal_quote.fee,"Prime unique débitée uniquement à signature")
	check(current(renewal_id,false).salary==agreed_salary,"Salaire signé égal au montant autorisé")
	check(app.model.squad.size()==count,"Prolongation ne duplique pas l'effectif")
	# Signé, fenêtre encore ouverte : contrat et prime déjà comptés par le modèle, contre-offre close.
	await settle()
	var apres: Array = ["NegoDureeContre","NegoMasseAjout","NegoTresoreriePrime","OffreContreOffre"].filter(func(n: String): return is_instance_valid(dialog) and dialog.find_child(n,true,false) != null and (dialog.find_child(n,true,false) as Control).is_visible_in_tree())
	var tresor_apres := dialog.find_child("NegoTresorerieApres",true,false) as Label if is_instance_valid(dialog) else null
	check(is_instance_valid(dialog) and bool(ctx_of(dialog).get("signe",false)) and apres.is_empty(),"Après signature : ni CONTRE, ni ajout à la masse, ni prime en plus (%s)" % str(apres))
	check(tresor_apres != null and tresor_apres.text == G.euros(app.model.finance.cash),"Après signature : trésorerie affichée = trésorerie réelle (%s)" % (tresor_apres.text if tresor_apres != null else "absente"))
	# Bandeau « Contrat actuel » : le contrat signé (nouvelle échéance, nouveau salaire), pas l'ancien.
	var bandeau_c := dialog.find_child("NegoContratActuel",true,false) if is_instance_valid(dialog) else null
	var mots_c: Array = bandeau_c.find_children("*","Label",true,false).map(func(n: Node): return (n as Label).text) if bandeau_c != null else []
	var signe_j := current(renewal_id,false)
	var fin_c := ("Fin " + G.contract_year(signe_j.get("contractEnd"))).to_upper()
	check(fin_c in mots_c and Salary.exact(signe_j.get("salary")).to_upper() in mots_c,"Après signature : bandeau Contrat actuel à jour (%s attendu %s · %s)" % [str(mots_c), fin_c, Salary.exact(signe_j.get("salary"))])
	if is_instance_valid(dialog): dialog.canceled.emit();await settle()
	var second_renewal: Dictionary = {}
	for player: Dictionary in app.model.squad:
		if str(player.id)!=renewal_id and player.get("renewal",{}).get("available",false) and player.salary>2000: second_renewal=player;break
	check(not second_renewal.is_empty(),"Deuxième prolongation pour recevoir le retrait")
	if not second_renewal.is_empty():
		var second_id := str(second_renewal.id)
		var before_withdrawal: Variant = app.model.finance.cash
		for attempt in 3: await low_offer(second_id,false)
		check(current(second_id,false).renewal.negotiation.status=="withdrawn","Retrait réel imbriqué de prolongation")
		dialog=await open(second_id,false)
		check(dialog.get_ok_button().disabled and not dialog.find_child("OfferSalary",true,false).editable,"Prolongation retirée : champs et confirmation verrouillés")
		check(app.model.finance.cash==before_withdrawal,"Trois refus de prolongation sans débit")
		# Rupture : aucune prime ne sera payée, la trésorerie affichée est la vraie, sans étiquette « Prime ».
		await settle()
		var tresor_r := dialog.find_child("NegoTresorerieApres",true,false) as Label
		var prime_r := dialog.find_child("NegoTresoreriePrime",true,false) as Control
		check(tresor_r != null and tresor_r.text == G.euros(app.model.finance.cash) and (prime_r == null or not prime_r.is_visible_in_tree()),"Rupture : trésorerie sans prime (%s · étiquette %s)" % [tresor_r.text if tresor_r != null else "absente", str(prime_r != null)])
		await capture("contrat-prolongation-retrait-1440")
		dialog.canceled.emit();await settle()
	# Prolongation : la demande affichée est le seuil du rôle promis pour la durée choisie, et l'envoyer signe.
	var troisieme: Dictionary = {}
	for player: Dictionary in app.model.squad:
		if str(player.id) not in [renewal_id, str(second_renewal.get("id",""))] and player.get("renewal",{}).get("available",false) and str(player.get("renewal",{}).get("negotiation",{}).get("status","")) not in ["counter","withdrawn","signed"]: troisieme=player;break
	check(not troisieme.is_empty(),"Troisième prolongation pour la demande par rôle et durée")
	if not troisieme.is_empty():
		var tid := str(troisieme.id)
		dialog=await open(tid,false)
		await promise(dialog)
		var c3 := ctx_of(dialog)
		var role3 := str(c3.get("role",""))
		var ans := dialog.find_child("OfferYears",true,false) as SpinBox
		var lues: Array = []
		var justes := not role3.is_empty()
		for n in range(int(ans.min_value), int(ans.max_value)+1):
			ans.value = n;await settle()
			var seuil := Offre.seuil_du_role(current(tid,false).renewal, role3, n)
			var etiquette := dialog.find_child("NegoRoleDemande_"+role3,true,false)
			var texte := ""
			if etiquette is Label: texte = (etiquette as Label).text
			elif etiquette != null:
				for l: Node in etiquette.find_children("*","Label",true,false): texte = (l as Label).text;break
			lues.append("%d:%s/%d" % [n, texte, seuil])
			if seuil < 0 or not texte.contains(Salary.exact_amount(seuil)): justes = false
		check(justes,"Demande affichée = seuil du rôle %s par durée (%s)" % [role3, str(lues)])
		var signer_n := int(ans.max_value)
		ans.value = signer_n;await settle()
		var demande3 := Offre.seuil_du_role(current(tid,false).renewal, role3, signer_n)
		Salary.set_input_weekly(dialog.find_child("OfferSalary",true,false) as SpinBox, float(demande3));await settle()
		dialog.confirmed.emit();await wait_response()
		check(str(current(tid,false).get("renewal",{}).get("negotiation",{}).get("status","")) != "counter" and int(current(tid,false).salary) == demande3,"Demande affichée envoyée telle quelle : signée (%d € · %d saisons · statut %s)" % [demande3, signer_n, str(app.model.get("meta",{}).get("negotiation",{}).get("status",""))])
		if is_instance_valid(dialog): dialog.canceled.emit();await settle()
	await demande_exacte_premier_clic(id)
	var final := FileAccess.open(output.path_join("report.json"),FileAccess.WRITE)
	final.store_string(JSON.stringify({"checks":checks,"failures":failures,"display":DisplayServer.get_name(),"resolution":[2560,1440]},"  "));final.close()
	print("NÉGOCIATIONS CONTRACTUELLES1440 : %d contrôles ; %d échecs" % [checks,failures.size()])
	await app._close(0 if failures.is_empty() else 1)
