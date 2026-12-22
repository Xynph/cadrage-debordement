extends RefCounted
## Présentation des conditions projetées. Le moteur conserve la négociation et la signature.
const C = preload("res://ui/immersive08/components.gd")
const Dialogs = preload("res://ui/immersive08/dialogs.gd")
const U = preload("res://ui/management_state.gd")
const G = preload("res://ui/game_skin.gd")
const Salary = preload("res://ui/salary_display.gd")
const Budget = preload("res://ui/transfer_budget.gd")
const Nego = preload("res://ui/negociation_agent.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const ProjectionJoueurs = preload("res://ui/immersive08/projection.gd")
const Ferme = preload("res://ui/ferme.gd")

static func money(value: Variant) -> String:
	return G.euros(value) if value is int or value is float else "Non communiqué"

static func signed_money(value: int) -> String:
	return ("+" if value >= 0 else "−") + G.salary(absi(value))

## Sur combien de propositions : « /3 » pour une prolongation ; rien pour l'agent d'une recrue (patience cachée, idée 24).
static func sur(quote: Dictionary) -> String:
	return "" if quote.get("agent") is Dictionary else "/3"

## Propositions déjà faites cette journée : vrai compte du moteur (au-delà de 3), sinon attempts.
static func tentatives(quote: Dictionary) -> int:
	var agent: Variant = quote.get("agent")
	if agent is Dictionary and agent.has("faites"): return int(agent.get("faites", 0))
	var negotiation: Dictionary = quote.get("negotiation", {}) if quote.get("negotiation") is Dictionary else {}
	return int(negotiation.get("attempts", 0))

static func state_text(quote: Dictionary) -> Dictionary:
	var negotiation: Dictionary = quote.get("negotiation", {})
	var n := sur(quote)
	var status := str(negotiation.get("status", ""))
	if status == "withdrawn":
		return {"title":"RETRAIT POUR CETTE JOURNÉE", "progress":("L’agent a coupé court" if n.is_empty() else "Trois propositions refusées") + " · discussion close", "action":"Reprise à la prochaine journée", "blocked":true}
	if status == "counter":
		var attempts := tentatives(quote)
		var prochaine := attempts + 1 if n.is_empty() else mini(3, attempts + 1)
		return {"title":"CONTRE-OFFRE REÇUE", "progress":"Proposition %d%s enregistrée" % [attempts, n], "action":"Proposition %d%s" % [prochaine, n], "blocked":false}
	return {"title":"PRÉPARER UNE PROPOSITION", "progress":"Prochaine proposition · 1%s" % n, "action":"Proposition 1%s" % n, "blocked":false}

static func _card(parent: Node, title: String, id: String, tint: Color) -> VBoxContainer:
	var card := PanelContainer.new()
	card.name = id
	card.set_meta("immersive_style_applied",true)
	card.add_theme_stylebox_override("panel",C.box(C.RAISED,tint,6,14))
	C.fill(card)
	parent.add_child(card)
	var body := C.v(8)
	card.add_child(body)
	body.add_child(C.label(title,17,tint,true,700))
	return body

static func _spin(parent: Node, id: String, title: String, minimum: float, maximum: float, initial: float, step: float, suffix: String) -> SpinBox:
	parent.add_child(C.label(title,16,C.MUTED))
	var control := SpinBox.new()
	control.name = id
	control.min_value = minimum
	control.max_value = maximum
	control.value = initial
	control.step = step
	control.suffix = suffix
	control.set_meta("immersive_style_applied",true)
	control.custom_minimum_size.y = C.px(38)
	control.get_line_edit().add_theme_font_override("font",C.BODY)
	control.get_line_edit().add_theme_font_size_override("font_size",C.px(20))
	control.get_line_edit().accessibility_name = title
	parent.add_child(control)
	return control

## `answer` : réponse du conseil à une demande de rallonge, affichée en tête quand le devis est rouvert après elle.
static func open(app: Control, player: Dictionary, recruiting: bool, answer: String = "") -> void:
	# Recrutement (30/11/2026) : plus de fenêtre « Offre au joueur » ; les écrans de transfert (Contrat avec l'agent, Accord)
	# prennent le relais. Cette fenêtre ne sert plus qu'à la prolongation.
	if recruiting:
		load("res://ui/immersive08/transfert_kit.gd").approcher(app, str(player.get("id", "")))
		return
	U.remember(app)
	# La fenêtre précédente reste ouverte après un envoi (la réponse arrive dans le fil) : libérée en différé, elle ne doit
	# pas garder le nom de la nouvelle.
	for ancienne: Node in app.get_children():
		if ancienne is ConfirmationDialog and str(ancienne.name) == "ContractOffer": ancienne.name = "ContractOfferFermee"
	app._clear_dialogs()
	var dialog := ConfirmationDialog.new()
	dialog.name = "ContractOffer"
	# Envoyer ne ferme pas la discussion : la réponse de l'agent s'affiche dans le fil (pas de fenêtre système).
	dialog.dialog_hide_on_ok = false
	# Prolongation (choix C du 07/12/2026) : fenêtre sans barre de titre sur voile sombre, à la taille de la toile ; sous
	# 1920 × 1080 elle prend tout l'écran.
	var ecran := app.get_viewport().get_visible_rect().size if app.get_viewport() != null else Vector2.ZERO
	var taille := Nego.taille_fenetre(ecran)
	app._prepare_dialog(dialog,taille.x)
	dialog.borderless = true
	dialog.transparent_bg = true
	var fond := C.box(C.PANEL, Color.TRANSPARENT, 24, 0)
	fond.content_margin_left = Nego.MARGE_X / 2.0
	fond.content_margin_right = Nego.MARGE_X / 2.0
	fond.content_margin_top = 30
	fond.content_margin_bottom = 30
	dialog.add_theme_stylebox_override("panel", fond)
	dialog.title = "Offre à " + str(player.name)
	dialog.dialog_text = ""
	var content := C.v(10)
	content.set_meta("immersive_style_applied",true)
	dialog.add_child(content)
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true
	# L'offre dessinée garde sa largeur : si la fenêtre du jeu rétrécit l'offre ouverte, elle défile au lieu de déborder.
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	C.fill(scroll,true)
	content.add_child(scroll)
	var body := C.v(12)
	C.fill(body)
	scroll.add_child(body)
	var quote: Dictionary = player.get("renewal", {}).duplicate()
	var negotiation: Dictionary = quote.get("negotiation", {}).duplicate()
	var phase := state_text(quote)
	var player_id := str(player.id)
	var bridge: NativeEngineBridge = app.get("bridge") as NativeEngineBridge if "bridge" in app else null
	# Devis ouvert dans une carrière : jamais envoyé à une autre (sauvegarde chargée entre-temps).
	var carriere: Array = [U.career_identity(app.model), app.get_meta("generation_carriere", 0)]
	var autre_carriere := func() -> bool: return [U.career_identity(app.model), app.get_meta("generation_carriere", 0)] != carriere
	var blocked := func() -> bool:
		if phase.blocked or not bool(quote.get("available",false)) or app.waiting or not app._live().is_empty(): return true
		if autre_carriere.call(): return true
		if not is_instance_valid(bridge): return false
		var current := ProjectionJoueurs.player(app.model, player_id)
		return current.get("contractEnd") != player.get("contractEnd") or not bool(current.get("renewal", {}).get("available", false))
	var identity := C.h(14)
	body.add_child(identity)
	var portrait := G.portrait(0,64,player)
	portrait.name = "ContractPlayerPortrait"
	portrait.set_meta("player_id",str(player.id))
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity.add_child(portrait)
	var identity_text := C.v(5)
	C.fill(identity_text)
	identity.add_child(identity_text)
	identity_text.add_child(C.label("RECRUTEMENT" if recruiting else "PROLONGATION",17,C.GOLD,true,700))
	identity_text.add_child(C.label(str(player.name),28,C.IVORY,true,800))
	var status := C.label(phase.title,19,C.ALERT if phase.blocked else C.GOLD,true,700)
	status.name = "ContractNegotiationStatus"
	body.add_child(status)
	var progress := C.label(phase.progress,16,C.MUTED)
	progress.name = "ContractNegotiationProgress"
	body.add_child(progress)
	if not answer.is_empty():
		var reply := C.wrap(answer,28,C.MINT if answer.begins_with("Le conseil accorde") else C.ALERT,true,700)
		reply.name = "ContractTransferBudgetAnswer"
		body.add_child(reply)
	var columns := C.h(16)
	body.add_child(columns)
	var demand := _card(columns,"DEMANDE ACTUELLE","ContractDemand",C.MINT)
	demand.add_child(C.label(G.salary(quote.get("salary")),20,C.IVORY,true,700))
	demand.add_child(C.wrap("Durée possible · %s à %s saison(s)" % [str(int(quote.get("minYears",1))),str(int(quote.get("maxYears",3)))],17,C.MUTED))
	demand.add_child(C.wrap("Prime à la signature · "+money(quote.get("fee")),18,C.GOLD))
	if not recruiting:
		demand.add_child(C.wrap("Contrat actuel · "+G.contract_year(player.get("contractEnd")),16,C.MUTED))
		demand.add_child(C.wrap("Salaire actuel · "+G.salary(player.get("salary")),16,C.MUTED))
	var counter := _card(columns,"DERNIÈRE CONTRE-OFFRE","ContractCounter",C.GOLD)
	var counter_text := C.wrap("Aucune contre-offre en cours.",20,C.IVORY,true,700)
	counter_text.name = "ContractCurrentNegotiation"
	if negotiation.get("status") == "counter":
		counter_text.text = "%s\n%d saison(s) · Proposition %d%s" % [G.salary(negotiation.get("salary")), int(negotiation.get("years",1)),tentatives(quote), sur(quote)]
	elif phase.blocked:
		counter_text.text = "Discussion close.\n" + str(quote.get("reason","Négociation close jusqu’à la prochaine journée."))
	counter.add_child(counter_text)
	var proposal := _card(columns,"TA NOUVELLE PROPOSITION","ContractProposal",C.BLUE)
	# Le plus petit salaire qu’un contrat peut porter vient du moteur quand il le fournit.
	var floor_salary := float(app.model.get("finance",{}).get("salaryFloor",1000))
	var initial_salary := float(quote.get("salary",player.get("salary",5000)))
	# Maximum du club pour ce joueur (championnat sans plafond salarial), sinon la borne des contrats.
	var ceiling_salary := float(quote.get("salaryMax",100000))
	var salary := _spin(proposal,"OfferSalary",Salary.field_label(),floor_salary,ceiling_salary,initial_salary,100,"")
	Salary.bind_input(salary,initial_salary,floor_salary,ceiling_salary)
	# Négociation : le champ et les crans à l’euro près, le montant affiché est le montant envoyé.
	Salary.bind_input_exact(salary)
	var years := _spin(proposal,"OfferYears","Durée du contrat",float(quote.get("minYears",1)),float(quote.get("maxYears",3)),maxf(float(quote.get("minYears",1)),2),1,"saison(s)")
	var difference := C.wrap("",16,C.GOLD)
	difference.name = "ContractOfferDifference"
	proposal.add_child(difference)
	var reuse := C.button("Reprendre la contre-offre",func():
		Salary.set_input_weekly(salary,float(negotiation.get("salary",Salary.input_weekly(salary))))
		years.value = float(negotiation.get("years",years.value)))
	reuse.name = "ContractUseCounteroffer"
	reuse.add_theme_font_size_override("font_size",C.px(18))
	proposal.add_child(reuse)
	var summary_panel := PanelContainer.new()
	summary_panel.set_meta("immersive_style_applied",true)
	summary_panel.add_theme_stylebox_override("panel",C.box(C.PANEL,C.LINE,6,14))
	body.add_child(summary_panel)
	var summary := C.wrap("",18,C.IVORY)
	summary.name = "OfferSummary"
	summary_panel.add_child(summary)
	var meta: Dictionary = app.model.get("meta",{})
	var first_season := int(meta.get("season",1)) + (1 if meta.get("phase") == "ended" else 0)
	var refresh := func():
		var weekly_salary := Salary.input_weekly(salary)
		var delta := weekly_salary - (0 if recruiting else int(player.get("salary",0)))
		var term := "Fin de contrat proposée : " + G.contract_year(first_season + int(years.value) - 1)
		if not recruiting:
			var end: Variant = player.get("contractEnd")
			term = "Échéance actuelle : %s · " % ("—" if end == null else G.contract_year(end)) + term
		summary.text = "IMMÉDIAT À LA SIGNATURE · %s : %s\nNOUVEAU SALAIRE · %s · %s %s\n%s\nDurée totale : %s saison(s) · trésorerie actuelle : %s" % ["acquisition" if recruiting else "prime de prolongation",money(quote.get("fee")),G.salary(weekly_salary),"ajout" if recruiting else "écart",signed_money(delta),term,str(int(years.value)),money(app.model.get("finance",{}).get("cash"))]
		difference.text = "Écart avec la demande actuelle · %s" % signed_money(weekly_salary-int(quote.get("salary",weekly_salary)))
		if negotiation.get("status") == "counter":
			difference.text += "\nÉcart avec la contre-offre · %s" % signed_money(weekly_salary-int(negotiation.salary))
	salary.value_changed.connect(func(_value:float):refresh.call())
	years.value_changed.connect(func(_value:float):refresh.call())
	refresh.call()
	var action := C.wrap(phase.action,18,C.ALERT if phase.blocked else C.MINT)
	action.name = "ContractNextAction"
	body.add_child(action)
	var transfer := Budget.data(app.model)
	var reason: Control
	var rallonge: Button
	if blocked.call() and not phase.blocked:
		reason = C.wrap(str(quote.get("reason","Cette offre ne peut pas être envoyée dans la situation actuelle.")),18,C.ALERT)
		reason.name = "ContractBlockedReason"
		body.add_child(reason)
		# Refus d’enveloppe que la caisse permettrait : le manager peut demander le manquant au conseil (R3 bis).
		var extension := Budget.extension_for_refusal(transfer, quote.get("fee"), quote.get("reason","")) if recruiting and not bool(quote.get("available",false)) else 0
		if extension > 0:
			var ask := C.button(Budget.extension_button(extension, transfer),func(): pass)
			rallonge = ask
			ask.pressed.connect(func(): if not autre_carriere.call(): _ask_extension(app,dialog,body,ask,player,transfer,extension))
			ask.name = "ContractTransferBudgetExtension"
			ask.add_theme_font_size_override("font_size",C.px(18))
			# Conseil fermé : le bouton le dit déjà avec sa date (« Conseil fermé jusqu’au … »), il garde son texte.
			var en_match: bool = not app._live().is_empty()
			Ferme.si(ask, en_match or Budget.extension_closed(transfer) != "", "match" if en_match else "ferme", "", Ferme.MOT if en_match else Ferme.ECRAN)
			Ferme.occupe(ask, app.waiting)
			body.add_child(ask)
	if recruiting and not transfer.is_empty():
		var share := C.wrap("%s : %s %s" % [Budget.LABEL, Budget.remaining(transfer), Budget.allocated(transfer)],16,C.MUTED)
		share.name = "ContractTransferBudget"
		share.mouse_filter = Control.MOUSE_FILTER_STOP
		share.tooltip_text = "La prime à la signature est prélevée sur ce budget ; le salaire n’y entre pas."
		body.add_child(share)
	# Les blocs ci-dessus restent construits (mêmes nœuds, mêmes champs) mais masqués : la toile de la négociation les remplace.
	for ancien: Variant in [identity, status, progress, columns, summary_panel, action, body.get_node_or_null("ContractTransferBudget")]:
		if ancien != null: (ancien as Control).visible = false
	# Valider et Annuler de la fenêtre posés sur la toile : « Signer » doré dans la carte du contrat, croix en haut à droite
	# (mêmes boutons, mêmes signaux : get_ok_button / get_cancel_button) ; la barre de boutons vide est masquée.
	var barre := dialog.get_ok_button().get_parent() as Control
	dialog.get_ok_button().name = "NegoSigner"
	dialog.get_cancel_button().name = "NegoFermer"
	var ctx := {"app":app, "player":player, "quote":quote, "salary":salary, "years":years, "first_season":first_season,
		"negotiation":negotiation, "phase":phase, "reuse":reuse, "prolongation":not recruiting, "ecran":ecran,
		"signer":dialog.get_ok_button(), "fermer":dialog.get_cancel_button()}
	salary.value_changed.connect(func(value: float):
		if value != float(salary.get_meta("salary_initial_display", value)): ctx["salaire_personnalise"] = true)
	salary.get_line_edit().text_changed.connect(func(_value: String): ctx["salaire_personnalise"] = true)
	reuse.pressed.connect(func(): ctx["salaire_personnalise"] = true)
	# Négociation avec l'agent (idée FM 18, choix A de Léo du 23/11/2026) : budgets / promesses puis contrat / bulles de
	# l'agent, au recrutement comme à la prolongation. Rôle promis obligatoire : la signature reste grisée sans lui.
	var ok_bouton := dialog.get_ok_button()
	var maj_signature := func(manquant: bool):
		var indisponible: bool = blocked.call()
		ok_bouton.disabled = indisponible or manquant
		salary.editable = not indisponible
		years.editable = not indisponible
		reuse.disabled = indisponible or negotiation.get("status") != "counter"
		# La raison du refus est dite par l'agent dans le fil (negociation_agent.fil) : l'ancien libellé reste masqué.
		if reason != null: reason.visible = false
		if is_instance_valid(rallonge): Ferme.occupe(rallonge, autre_carriere.call())
	ctx["maj_signature"] = maj_signature
	maj_signature.call(true)
	Nego.construire(body, ctx)
	barre.visible = false
	dialog.get_ok_button().tooltip_text = ""
	# La réponse actualise les commandes de la fenêtre en conservant la proposition en cours.
	if is_instance_valid(bridge):
		var maj_apres_reponse := func(_modele: Dictionary):
			if not is_instance_valid(dialog) or dialog.is_queued_for_deletion(): return
			var courant := ProjectionJoueurs.player(app.model, player_id)
			var devis: Dictionary = courant.get("renewal", {})
			if courant.get("contractEnd") == player.get("contractEnd") and not devis.is_empty():
				quote.assign(devis)
				negotiation.assign(devis.get("negotiation", {}))
				phase.assign(state_text(quote))
			# Réponse à notre envoi depuis cette fenêtre : signature (le fil dit « Marché conclu. », plus rien ne s'envoie).
			var reponse: Variant = app.model.get("meta", {}).get("negotiation")
			if bool(ctx.get("envoye", false)) and app.last_command == "extend_contract" and reponse is Dictionary \
					and str(reponse.get("playerId", "")) == player_id and str(reponse.get("status", "")) == "signed":
				ctx["signe"] = true
			maj_signature.call(Nego.signature_bloquee(ctx))
			if not Nego.actualiser_salaire_prolongation(ctx):
				refresh.call()
				(ctx.redessiner as Callable).call()
		bridge.model_changed.connect(maj_apres_reponse, CONNECT_DEFERRED)
		dialog.tree_exiting.connect(func():
			if is_instance_valid(bridge) and bridge.model_changed.is_connected(maj_apres_reponse):
				bridge.model_changed.disconnect(maj_apres_reponse), CONNECT_ONE_SHOT)
	dialog.confirmed.connect(func():
		if blocked.call() or Nego.signature_bloquee(ctx): return
		var envoi := {"playerId":player.id,"salary":Salary.input_weekly(salary),"years":int(years.value),"confirmed":true}
		# Rôle promis (idées 16 et 18) : choisi dans l'offre, gardé par le moteur à la signature.
		if ctx.has("role"): envoi["role"] = str(ctx.role)
		# Conditions de cette offre gardées par le moteur dans la discussion (offreGardee) : un rechargement en pleine
		# négociation reprend le rôle promis (negociation_agent._role_repris).
		if not recruiting: envoi["memoriser"] = true
		# Offre guidée (idée 17) : prime à la signature et clause libératoire choisies dans les lignes du contrat (recrutement).
		if recruiting: envoi.merge(preload("res://ui/offre_guidee.gd").charge(ctx, int(years.value)))
		# La fenêtre reste ouverte : champs et Signer se verrouillent pendant l'attente, puis la réponse arrive dans le fil.
		ctx["envoye"] = true
		app._command("recruit" if recruiting else "extend_contract",envoi)
		maj_signature.call(Nego.signature_bloquee(ctx)))
	dialog.canceled.connect(dialog.queue_free)
	# Échap ferme d'abord la petite fenêtre ouverte dans l'offre, puis seulement l'offre elle-même.
	dialog.dialog_close_on_escape = false
	dialog.window_input.connect(func(evenement: InputEvent):
		if not evenement.is_action_pressed("ui_cancel", false, true): return
		dialog.set_input_as_handled()
		if not PetiteFenetre.fermer_derniere(dialog.get_tree()): dialog.get_cancel_button().pressed.emit())
	# Voile sombre sous la fenêtre, retiré avec elle.
	var voile := ColorRect.new()
	voile.name = "ContractOfferVoile"
	voile.color = Color(0, 0, 0, .62)
	voile.mouse_filter = Control.MOUSE_FILTER_STOP
	app.add_child(voile)
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dialog.tree_exiting.connect(func(): if is_instance_valid(voile): voile.queue_free(), CONNECT_ONE_SHOT)
	app.add_child(dialog)
	Dialogs.show_centered(dialog,taille)
	# L'habillage commun (Dialogs._dress) vient de restyler les boutons : la toile reprend Signer doré et la croix.
	(ctx.redessiner as Callable).call()
	# Fenêtre du jeu redimensionnée : toile et fenêtre suivent (la saisie en cours est gardée, mêmes champs).
	var vue := app.get_viewport()
	if vue != null:
		var dialog_id := dialog.get_instance_id()
		var suivre := func():
			var fenetre := instance_from_id(dialog_id) as AcceptDialog
			if fenetre == null or not fenetre.is_inside_tree(): return
			var e := fenetre.get_parent().get_viewport().get_visible_rect().size
			ctx["ecran"] = e
			fenetre.set_meta("immersive_dialog_size", Nego.taille_fenetre(e))
			fenetre.set_meta("immersive_dialog_minimum", Vector2i(Nego.taille_fenetre(e).x, 0))
			(ctx.redessiner as Callable).call()
			Dialogs._fit(dialog_id)
		vue.size_changed.connect(suivre, CONNECT_DEFERRED)
		dialog.tree_exiting.connect(func():
			if is_instance_valid(vue) and vue.size_changed.is_connected(suivre): vue.size_changed.disconnect(suivre), CONNECT_ONE_SHOT)
	dialog.get_cancel_button().grab_focus()

## Rallonge demandée au conseil depuis le refus : confirmation (focus sur Annuler), puis devis rouvert avec la réponse.
static func _ask_extension(app: Control, dialog: ConfirmationDialog, body: Node, ask: Node, player: Dictionary, transfer: Dictionary, amount: int) -> void:
	var player_id := str(player.id)
	# Réponse traitée à l’image suivante, après la mise à jour du modèle et de l’erreur éventuelle par main.gd.
	var after := func(): _after_extension(app,player_id,player)
	var next_frame := func(_value: Dictionary): app.get_tree().process_frame.connect(after,CONNECT_ONE_SHOT)
	# Demande envoyée : l’ancienne vue se ferme, le devis est rouvert avec la réponse (jamais deux vues empilées).
	var envoyee := func():
		app.bridge.model_changed.connect(next_frame,CONNECT_ONE_SHOT)
		dialog.queue_free()
	Budget.send_extension(app,amount,envoyee)
static func _after_extension(app: Control, player_id: String, previous: Dictionary) -> void:
	if app.last_command != Budget.EXTENSION_COMMAND: return
	var refreshed := previous
	for candidate: Dictionary in app.model.get("market",[]):
		if str(candidate.get("id","")) == player_id: refreshed = candidate
	open(app,refreshed,true,Budget.extension_answer(app))
