extends SceneTree
## Budget de transferts dans le vrai jeu (profil préparé par tests/godot-budget-transferts.cjs, vrai moteur) :
## en-têtes Recrutement et Finances (« Disponible pour les transferts » = finance.transferBudget.disponible),
## puis une offre hors budget : bouton d'envoi grisé et raison écrite visible ; la caisse le permettant, le bouton
## « Demander X € au conseil » ouvre une confirmation (focus sur Annuler) ; la rallonge accordée rouvre le devis, signable.
## Captures 1920×1080 en affichage graphique.
const G = preload("res://ui/game_skin.gd")
const Budget = preload("res://ui/transfer_budget.gd")
const LIBELLE := "Disponible pour les transferts"
var app: Control
var sortie := OS.get_environment("CD_BUDGET_OUTPUT")
var echecs: Array[String] = []
var controles := 0

func _initialize() -> void: call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs.append(message)
		printerr("FAIL: ", message)

func poser(images := 6) -> void:
	for i in images: await process_frame

func attendre_moteur() -> void:
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	verifier(not app.waiting and app.bridge.last_response_ok, "réponse du vrai moteur : " + str(app.last_error))
	await poser(10)

func capturer(nom: String) -> void:
	await poser(14)
	if DisplayServer.get_name() != "headless" and not sortie.is_empty():
		verifier(root.get_texture().get_image().save_png(sortie.path_join(nom)) == OK, "capture " + nom)

func texte(nom: String) -> String:
	var noeud := app.find_child(nom, true, false)
	if noeud is Label: return (noeud as Label).text
	if noeud is Button: return (noeud as Button).text
	return ""

func visible_a_l_ecran(nom: String) -> bool:
	var noeud := app.find_child(nom, true, false) as CanvasItem
	return noeud != null and noeud.is_visible_in_tree()

func executer() -> void:
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await attendre_moteur()
	if app.timer: app.timer.stop()
	var budget: Variant = app.model.get("finance", {}).get("transferBudget")
	verifier(budget is Dictionary and bool(budget.get("actif", false)), "budget de transferts actif dans le modèle : " + str(budget))
	if not budget is Dictionary: budget = {}
	var reste := G.euros(budget.get("disponible", 0))
	var enveloppe := G.euros(Budget.season_total(budget))
	# 1. Recrutement : bandeau en tête, à côté de la priorité du poste.
	# Le Recrutement s'ouvre sur la Base des joueurs : ce parcours contrôle le tableau (vue détaillée).
	app.management_ui.market.immersive_tab = 0
	app._navigate("Recrutement"); await poser(20)
	verifier(app.find_child("CarnetMarket", true, false) != null, "écran Recrutement ouvert")
	verifier(texte("RecruitmentTransferBudgetLabel").to_lower() == "restant", "libellé Recrutement (tuile Restant) : « %s »" % texte("RecruitmentTransferBudgetLabel"))
	verifier(texte("RecruitmentTransferBudgetAmount") == reste, "montant Recrutement « %s » = disponible « %s »" % [texte("RecruitmentTransferBudgetAmount"), reste])
	verifier(texte("RecruitmentTransferBudgetAllocated").contains(enveloppe), "enveloppe allouée au Recrutement : " + texte("RecruitmentTransferBudgetAllocated"))
	verifier(visible_a_l_ecran("RecruitmentTransferBudget"), "bandeau du budget visible")
	var bandeau := app.find_child("RecruitmentTransferBudget", true, false) as Control
	if bandeau != null:
		verifier(bandeau.tooltip_text.contains("Trésorerie du club") and bandeau.tooltip_text.contains("Dépensé") and bandeau.tooltip_text.contains("Reconstitué"), "infobulle trésorerie / dépensé / reconstitué : " + bandeau.tooltip_text)
		var montant := app.find_child("RecruitmentTransferBudgetAmount", true, false) as Label
		if montant != null:
			var police := montant.get_theme_font("font")
			var largeur := police.get_string_size(montant.text, HORIZONTAL_ALIGNMENT_LEFT, -1, montant.get_theme_font_size("font_size")).x
			verifier(largeur <= montant.size.x + 1.0, "montant Recrutement non tronqué (%.0f ≤ %.0f)" % [largeur, montant.size.x])
		var priorite := app.find_child("MarketNeed_0", true, false) as Control
		if priorite != null: verifier(not bandeau.get_global_rect().intersects(priorite.get_global_rect()), "bandeau sans chevauchement avec la priorité du poste")
		var comparer := app.find_child("CompareMarket", true, false) as Control
		if comparer != null: verifier(not bandeau.get_global_rect().intersects(comparer.get_global_rect()), "bandeau sans chevauchement avec « Comparer »")
	await capturer("budget-recrutement.png")
	# 2. Finances : tuile à côté de la trésorerie.
	app.management_ui["immersive08_finance_tab"] = "summary"
	app._navigate("Finances"); await poser(20)
	# Synthèse « façon Effectif » (22/11/2026) : panneau « Transferts » en trois lignes Alloué / Engagé / Restant,
	# plus la tuile « Transferts restants » du bandeau.
	verifier(app.find_child("FinanceMetric1", true, false) != null, "panneau Transferts des Finances présent")
	# Lot « un libellé = un chiffre » (22/12/2026) : le restant n'est plus répété (tuile et ligne retirées) ; il reste dans la barre d'onglets.
	verifier(app.find_child("FinanceTransfersLeft", true, false) == null and app.find_child("FinanceTransferBudgetAmount", true, false) == null, "restant des transferts non répété dans la Synthèse")
	verifier(texte("FinanceTabValeur_transfers") == reste, "Restant Finances (onglet) « %s » = disponible « %s »" % [texte("FinanceTabValeur_transfers"), reste])
	verifier(texte("FinanceTransferBudgetAllocated").contains(enveloppe), "Alloué aux Finances : " + texte("FinanceTransferBudgetAllocated"))
	verifier(not texte("FinanceTransferBudgetEngaged").is_empty(), "case Engagé présente")
	verifier(app.find_child("FinanceMetric0", true, false) == null and not texte("FinanceTabValeur_cash").is_empty(), "trésorerie dans la barre d'onglets seulement (tuile retirée)")
	await capturer("budget-finances.png")
	# 3. Offre hors budget : un joueur dont la prime dépasse le disponible ; le moteur rend le devis indisponible.
	var hors_budget: Dictionary = {}
	for joueur: Dictionary in app.model.get("market", []):
		var prime: Variant = joueur.get("fee")
		if (prime is int or prime is float) and float(prime) > float(budget.get("disponible", 0)) and str(joueur.get("reason", "")).to_lower().contains("budget"):
			hors_budget = joueur
			break
	verifier(not hors_budget.is_empty(), "au moins une piste refusée pour le budget de transferts (prime > disponible)")
	if not hors_budget.is_empty():
		verifier(not bool(hors_budget.get("available", true)), "devis indisponible pour " + str(hors_budget.get("name", "")))
		# Accord de Léo via le directeur, 30/11 : l'offre au joueur libre est l'écran « Contrat avec l'agent » ; mêmes contrôles
		# (envoi impossible, raison écrite et visible, budget restant, rallonge en un clic, réponse du conseil, offre possible après).
		app.SquadViews.contract(app, hors_budget, true); await poser(12)
		for essai in 20:
			if app.find_child("Transfert_contrat_refus_budget", true, false) != null: break
			await attendre_moteur(); await poser(4)
		var page: Variant = app.management_ui.get("recrutement_page")
		verifier(page is Dictionary and str(page.get("kind", "")) == "contrat_agent", "écran d'offre ouvert (Contrat avec l'agent)")
		var refus := app.find_child("Transfert_contrat_refus_budget", true, false) as Control
		# Le refus de budget DOIT être affiché : son absence fait échouer le test (les contrôles suivants ne sont jamais sautés en silence).
		verifier(refus != null, "refus de budget affiché sur l'écran d'offre (Transfert_contrat_refus_budget)")
		if refus != null:
			# Rôle promis d'abord : la grille reste sans clic tant que le budget refuse.
			for role in ["rotation", "titulaire", "espoir", "appoint"]:
				var carte := app.find_child("Transfert_contrat_role_%sLien" % role, true, false) as Button
				if carte != null:
					carte.pressed.emit()
					break
			for essai in 10:
				await attendre_moteur(); await poser(4)
				if app.find_child("Transfert_contrat_refus_budget", true, false) != null and app.find_child("Transfert_contrat_recap_role", true, false) != null and str(app.find_child("Transfert_contrat_recap_role", true, false).get_meta("valeur", "—")) != "—": break
			refus = app.find_child("Transfert_contrat_refus_budget", true, false) as Control
			# Discussion sujet par sujet (07/12/2026) : un seul bouton d'envoi, « Envoyer l'offre » (avant : les cases de la grille).
			verifier(app.find_child("Transfert_contrat_envoyer", true, false) != null and not envoi_actif(), "bouton d'envoi grisé hors budget (« Envoyer l'offre » grisé)")
			verifier(refus != null and refus.tooltip_text == str(hors_budget.get("reason", "")), "raison écrite : « %s »" % (refus.tooltip_text if refus != null else "—"))
			verifier(visible_a_l_ecran("Transfert_contrat_refus_budget"), "raison visible dans l'écran")
			verifier(texte("Transfert_commun_budget_disponible").contains(reste), "part du budget restant au-dessus de l'offre : " + texte("Transfert_commun_budget_disponible"))
			await capturer("budget-offre-refusee.png")
			# Rallonge (R3 bis) : refus d'enveloppe, caisse suffisante → pastille de demande au conseil.
			var montant := Budget.extension_amount(budget, hors_budget.get("fee"))
			verifier(montant > 0 and montant == int(ceil((float(hors_budget.get("fee")) - float(budget.get("reste", 0))) / 1000.0)) * 1000, "rallonge possible et arrondie au millier : " + str(montant))
			var demande := app.find_child("Transfert_contrat_rallongeLien", true, false) as Button
			verifier(demande != null and demande.is_visible_in_tree() and not demande.disabled, "bouton de rallonge visible sur un refus de budget")
			if demande != null:
				verifier(texte("Transfert_contrat_rallongeTexte") == Budget.extension_button(montant), "libellé « %s »" % texte("Transfert_contrat_rallongeTexte"))
				verifier(not texte("Transfert_contrat_rallongeTexte").contains("confiance") and not demande.tooltip_text.contains("confiance"), "aucun coût en confiance annoncé avant la demande")
				demande.pressed.emit()
				# Clic direct : aucune confirmation, la demande part tout de suite.
				verifier(app.find_child("TransferBudgetExtensionConfirm", true, false) == null, "aucun bloc de confirmation")
				await poser(2); await attendre_moteur(); await poser(12)
				for essai in 10:
					if envoi_actif(): break
					await attendre_moteur(); await poser(4)
				var reponse := app.find_child("Transfert_contrat_rallonge_reponse", true, false) as Control
				verifier(page is Dictionary and str(app.management_ui.get("recrutement_page", {}).get("kind", "")) == "contrat_agent" and app.find_child("Transfert_contrat_grille", true, false) != null, "devis rouvert après la réponse du conseil")
				verifier(reponse != null and reponse.tooltip_text.begins_with("Le conseil accorde une rallonge de " + G.euros(montant)), "réponse du conseil : « %s »" % (reponse.tooltip_text if reponse != null else "—"))
				verifier(envoi_actif(), "offre possible après la rallonge accordée (rôle promis)")
				var apres: Variant = app.model.get("finance", {}).get("transferBudget")
				verifier(apres is Dictionary and int(apres.get("rallonge", 0)) == montant, "rallonge inscrite au budget : " + str(apres))
				await capturer("budget-rallonge-accordee.png")

	print("BUDGET ", JSON.stringify({"controles": controles, "failures": echecs, "disponible": budget.get("disponible"), "joueur": str(hors_budget.get("name", ""))}))
	app.closing = true
	app.bridge.stop()
	quit(0 if echecs.is_empty() else 1)

## « Envoyer l'offre » de l'écran Contrat avec l'agent, actif (l'offre peut partir).
func envoi_actif() -> bool:
	var bouton := app.find_child("Transfert_contrat_envoyer", true, false) as Button
	return bouton != null and not bouton.disabled and bouton.is_visible_in_tree()
