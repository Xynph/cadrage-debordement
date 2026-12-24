extends RefCounted
## Courrier du club (moteur : native/engine/club-mail.cjs, données club-mail.json). Les mails sont rangés dans la
## Réception avec les autres courriers ; ceux qui appellent une réponse portent des boutons de réponse (commande
## `club_mail_reply`, affichée tout de suite par ui/optimistic_decisions.gd) et chacun un bouton vers l'écran
## concerné. Les arrêts informatifs de « Continuer » ouvrent directement l'écran utile (veille de match :
## composition ; rapport médical : infirmerie ; mi-saison et fin de phase : classement ; marché : recrutement ;
## recruteur : fiche du joueur ; courrier : le mail en Réception).
const U = preload("res://ui/management_state.gd")

## Catégorie du moteur -> rubrique de la Réception (filtres, icônes et couleurs). Rubriques renommées par Léo le
## 23/11/2026 : Recrutement → Transferts, Direction → Conseil (les écrans du jeu gardent leur nom).
const CATEGORY := {"infirmerie":"Médical", "commotion":"Médical", "tests":"Médical", "vestiaire":"Staff", "staff":"Staff", "recrutement":"Transferts", "presse":"Club", "direction":"Conseil", "contrats":"Conseil", "competition":"Compétitions", "formation":"Formation", "moments":"Club", "meteo":"Météo", "transferts":"Transferts", "analyse":"Staff"}
## Écrans que le courrier et les arrêts peuvent ouvrir (routes de main.gd) ; « infirmerie », « contrats » et
## « fiche » sont des vues préparées (Effectif filtré, fiche d'un joueur).
const ROUTES := ["Composition", "Effectif", "Classements", "Recrutement", "Préparation", "Vestiaire", "Presse", "Club", "Finances", "Formation", "Calendrier", "Réception", "Suivi", "Bureau", "Carrière"]
## « ventes » : Recrutement, offres reçues ouvertes (ui/player_sales_view.gd).
const CAPTIONS := {"Presse":"Revue de presse", "tests":"Tests physiques", "infirmerie":"Infirmerie", "contrats":"Contrats", "prets":"Prêts", "fiche":"Fiche du joueur", "parcours":"Parcours du joueur", "histoire":"Histoire du club", "ventes":"Offres reçues", "affaire":"Affaire de transfert", "joker":"Joker médical", "doublon":"Semaine de doublon", "dernier_jour":"Dernier jour des transferts"}
## « prolongation » : un autre club approche un joueur en fin de contrat (calendrier-mutations.cjs) ; le lien ouvre sa
## fiche sur l'onglet Contrat pour lui proposer une prolongation.
const PROLONGATION := "Proposer une prolongation"

## Mails du club projetés par le moteur, du plus ancien au plus récent.
static func mails(model: Dictionary) -> Array:
	var box: Variant = model.get("clubLife", {}).get("clubMail")
	if not box is Dictionary or not box.get("mails") is Array: return []
	var result: Array = box.mails.duplicate()
	result.reverse()
	return result

## Réponse retenue (y compris celle affichée avant la réponse du moteur), ou "".
static func answer(model: Dictionary, mail: Dictionary) -> String:
	var answers: Variant = model.get("clubLife", {}).get("clubMail", {}).get("reponses")
	if answers is Dictionary and answers.has(mail.get("id", "")): return str(answers[mail.id])
	return str(mail.get("choice", "")) if mail.get("choice") is String else ""

## Choix « Déléguer » (moteur : club-mail.cjs, adjoint) : Gabi répond à ta place avec une des réponses du mail.
const DELEGUER := "deleguer"

## Vrai si Gabi a répondu à ce mail (délégation), y compris quand c'est affiché avant la réponse du moteur.
static func delegated(model: Dictionary, mail: Dictionary) -> bool:
	var marks: Variant = model.get("clubLife", {}).get("clubMail", {}).get("delegues")
	return mail.get("delegue", false) == true or (marks is Dictionary and marks.get(mail.get("id", ""), false) == true)

## Réponse retenue sous forme {id, libelle, genre} ({} sans réponse) : celle du moteur, ou celle affichée dès le clic.
static func chosen_option(model: Dictionary, mail: Dictionary) -> Dictionary:
	var chosen := answer(model, mail)
	if chosen.is_empty(): return {}
	if mail.get("reponse") is Dictionary and str(mail.reponse.get("id", "")) == chosen: return mail.reponse
	for option: Dictionary in mail.get("reponses", []):
		if str(option.get("id", "")) == chosen: return option
	return {"id":chosen, "libelle":chosen, "genre":"neutre"}

## Vrai si le mail attend encore une réponse du manager.
static func awaiting(model: Dictionary, mail: Dictionary) -> bool:
	return str(mail.get("status", "")) == "nouveau" and answer(model, mail).is_empty() and not (mail.get("reponses", []) as Array).is_empty()

## Courriers de la Réception (même forme que les autres : id, subject, text, category, route, position).
static func messages(model: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for brut: Dictionary in mails(model):
		var mail := _sans_recevoir_ancien(model, brut)
		var text := str(mail.get("corps", "")) + "\n\n— " + str(mail.get("expediteur", ""))
		var chosen := chosen_option(model, mail)
		if not chosen.is_empty():
			# Le libellé de la réponse est déjà dit par la bande « TA RÉPONSE » / « GABI A RÉPONDU » sous le courrier : le texte ne garde que la suite.
			if mail.get("resultat") is String: text += "\n\n" + str(mail.resultat)
		# Classé au départ du club (renvoi, mutation) : la phrase ne vaut que pour un courrier qui attendait une réponse.
		elif str(mail.get("status", "")) == "classe" and (str(mail.get("nature", "action")) == "action" or not (mail.get("reponses", []) as Array).is_empty()): text += "\n\nSans réponse de ta part, le dossier a été classé."
		result.append({"id":str(mail.id), "subject":str(mail.get("sujet", "")), "text":text, "category":CATEGORY.get(str(mail.get("categorie", "")), "Club"),
			"route":route_of(str(mail.get("ecran", ""))), "position":100000 + int(str(mail.id).trim_prefix("mail-")), "club_mail":mail})
	return result

## Lettre adressée au manager lui-même, pas à son club : elle le suit quand il n'a plus de club.
static func au_manager(mail: Variant) -> bool:
	return mail is Dictionary and str(mail.get("type", "")).begins_with("renvoi_")

## Lot 5 : « Le recevoir » (entretien dans le panneau de droite, model.clubLife.conversations.courriers) remplace l'ancienne
## réponse en tête à tête quand l'entretien est possible (une bonne fin la donne, avec ses effets) ; sinon elle reste.
const TETE_A_TETE := {"cadre_rdv": "recevoir", "promesse_rompue": "expliquer"}

static func _sans_recevoir_ancien(model: Dictionary, mail: Dictionary) -> Dictionary:
	var ancienne := str(TETE_A_TETE.get(str(mail.get("type", "")), ""))
	if ancienne.is_empty() or not awaiting(model, mail): return mail
	if load("res://ui/conversation_panneau.gd").courrier(model, str(mail.get("id", ""))).is_empty(): return mail
	var copie := mail.duplicate()
	copie["reponses"] = (mail.get("reponses", []) as Array).filter(func(o: Variant) -> bool: return not (o is Dictionary and str(o.get("id", "")) == ancienne))
	return copie

## Libellé du bouton vers l'écran concerné.
static func caption(ecran: String, affaire: String = "") -> String:
	# Courrier d'une affaire de transfert (offre reçue, accord signé) : « Ouvrir l'offre » mène à l'écran de l'affaire.
	if not affaire.is_empty() and ecran in ["ventes", "affaire"]: return "Ouvrir l’offre" if affaire.begins_with("v:") else "Ouvrir l’affaire"
	if ecran == "prolongation": return PROLONGATION
	return "Ouvrir · " + str(CAPTIONS.get(ecran, ecran if ecran in ROUTES else "Bureau"))

static func route_of(ecran: String) -> String:
	if ecran == "doublon": return "Doublon"
	if ecran == "adieux" or ecran == "histoire": return "Club"
	if ecran in ["infirmerie", "contrats", "prets"]: return "Effectif"
	# Consignes de match (réponse « Régler les consignes » du plan adverse de la veille).
	if ecran == "Plan de jeu": return ecran
	# Tests de reprise du médecin : sous-page de l'avant-match.
	if ecran == "tests": return "Match"
	if ecran == "fiche" or ecran == "ventes" or ecran == "prolongation" or ecran == "parcours" or ecran == "affaire" or ecran == "joker" or ecran == "dernier_jour": return "Recrutement"
	return ecran if ecran in ROUTES else "Bureau"

## Prépare l'écran utile (filtres de l'effectif) et rend la route à ouvrir ; "" si une fiche de joueur a été ouverte.
static func prepare(app: Control, ecran: String, joueur: String, deferred: bool, affaire: String = "") -> String:
	# Courrier portant une affaire de transfert : l'écran de l'étape où elle en est (jamais la liste des ventes).
	if not affaire.is_empty() and ecran in ["ventes", "affaire"]:
		var Transfert: Script = load("res://ui/immersive08/transfert_kit.gd")
		var trouvee: Dictionary = Transfert.affaire(app, affaire)
		if not trouvee.is_empty():
			if deferred: Transfert.call_deferred("ouvrir_affaire", app, trouvee, Transfert.origine(app))
			else: Transfert.ouvrir_affaire(app, trouvee, Transfert.origine(app))
			return ""
		return "Recrutement"
	match ecran:
		# Courrier d'adieux : la scène par-dessus l'écran en cours ; saison passée, Club › Histoire › Légendes.
		"adieux":
			var Adieux: Script = load("res://ui/immersive08/histoire_adieux.gd")
			var scene: Dictionary = Adieux.scene_de(app.model, joueur)
			if scene.is_empty():
				Adieux.viser_legendes(app)
				return "Club"
			if deferred: Adieux.call_deferred("ouvrir", app, scene)
			else: Adieux.ouvrir(app, scene)
			return ""
		# Récit d'une défaite : Club › Histoire › Souvenirs.
		"histoire":
			load("res://ui/immersive08/histoire_souvenirs.gd").viser(app)
			return "Club"
		"joker":
			# Courrier du médecin : onglet « Joker médical » du Recrutement, sur ce blessé.
			load("res://ui/immersive08/joker_medical_page.gd").preparer(app, joueur)
			return "Recrutement"
		"infirmerie", "contrats":
			var roster := U.defaults()
			if ecran == "infirmerie": roster.available = "Blessés"
			else:
				roster.contract = "Fin de saison"
				roster.sort = "Échéance"
				roster.immersive_tab = 2
			app.management_ui.roster = roster
			app.management_ui.profile_scroll = 0
			app.roster_filter = roster.family
			app.roster_sort = roster.sort
			app.selected_player = ""
			return "Effectif"
		# Offre pour un joueur de la liste des prêts : Effectif › Prêts, sur ce joueur.
		"prets":
			app.management_ui.roster = U.defaults()
			app.management_ui.roster.immersive_tab = load("res://ui/immersive08/squad_socle.gd").ONGLET_PRETS
			app.management_ui.roster.pret_joueur = joueur
			app.management_ui.profile_scroll = 0
			app.selected_player = ""
			return "Effectif"
		"tests":
			app.management_ui["avant_page"] = "tests"
			return "Match"
		# Dernier jour des transferts : la page « Dernière minute » du Recrutement (retour : l’écran d’où l’on vient).
		"dernier_jour":
			var Kit: Script = load("res://ui/immersive08/transfert_kit.gd")
			var args := {"retour_page": Kit.origine(app)}
			if deferred: Kit.call_deferred("ouvrir", app, "dernier_jour", args)
			else: Kit.ouvrir(app, "dernier_jour", args)
			return ""
		# Courrier « Il y a un an » : Club › Histoire (la frise des saisons).
		"histoire":
			viser_histoire(app)
			return "Club"
		"ventes":
			app.set_meta("open_player_sales", true)
			return "Recrutement"
		"fiche", "prolongation", "parcours":
			if joueur.is_empty() or not is_instance_valid(app.navigation_controller): return "Recrutement"
			# Joueur parti du club depuis le courrier : plus de fiche à ouvrir, l'Histoire garde son souvenir.
			if ecran == "parcours" and joueur_introuvable(app, joueur):
				viser_histoire(app)
				return "Club"
			var target := {"kind":"player", "id":joueur}
			# Espoir appelé puis reparti au centre : sa fiche est celle du centre (onglet Parcours compris).
			var FicheCommune: Script = load("res://ui/immersive08/fiche_commune.gd") # chargé ici : fiche_commune précharge déjà ce fichier
			if ecran == "parcours" and FicheCommune.trouver(app, joueur, "squad").is_empty() and not FicheCommune.trouver(app, joueur, "academy").is_empty(): target.kind = "academy"
			if ecran == "prolongation": target.section = "contract"
			if ecran == "parcours": target.section = "parcours"
			if deferred: app.navigation_controller.call_deferred("open_entity", target)
			else: app.navigation_controller.open_entity(target)
			return ""
	return route_of(ecran)

## Prépare Club › Histoire (la route « Club » reste à ouvrir).
static func viser_histoire(app: Control) -> void:
	app.management_ui[load("res://ui/immersive08/club_socle.gd").KEY] = "history"
	app.management_ui.club_tab = 1
	app.management_ui.erase("club_page")

## Vrai si le joueur n'est ni à l'effectif ni au centre de formation.
static func joueur_introuvable(app: Control, joueur: String) -> bool:
	var FicheCommune: Script = load("res://ui/immersive08/fiche_commune.gd")
	return FicheCommune.trouver(app, joueur, "squad").is_empty() and FicheCommune.trouver(app, joueur, "academy").is_empty()

## Bouton « Ouvrir » d'un mail ou réponse qui ouvre l'écran (« ouvrir » dans les données).
static func open_screen(app: Control, ecran: String, joueur: String, affaire: String = "") -> void:
	var target := prepare(app, ecran, joueur, false, affaire)
	# Tests de reprise : la sous-page de l'avant-match reste ouverte en changeant d'écran.
	if not target.is_empty(): app._navigate(target, false, ecran == "tests")

## Arrêt informatif de « Continuer » : ouvre l'écran utile au lieu du seul panneau. Rend la route à afficher
## (la réponse du moteur redessine ensuite l'écran), ou "" si rien n'est à changer.
static func stop_route(app: Control, stop: Dictionary) -> String:
	var mail := str(stop.get("mail", ""))
	var ecran := str(stop.get("ecran", ""))
	if not mail.is_empty() or ecran == "Réception":
		app._reset_reception(mail)
		return "Réception"
	if ecran.is_empty(): return ""
	return prepare(app, ecran, str(stop.get("joueur", "")), true, str(stop.get("affaireId", "")) if stop.get("affaireId") is String else "")

## Réponse du manager (ou DELEGUER : Gabi répond) : commande du moteur envoyée dès le clic, sans confirmation
## (règle de Léo du 23/11/2026), affichée tout de suite et annulée si le moteur la refuse.
static func reply(app: Control, mail_id: String, choice: String) -> bool:
	var found := false
	for mail: Dictionary in mails(app.model):
		if str(mail.get("id", "")) != mail_id: continue
		if not awaiting(app.model, mail): return false
		found = true
		break
	if not found: return false
	var queued: bool = app.waiting
	if not app._command("club_mail_reply", {"id":mail_id, "choice":choice}): return false
	if is_instance_valid(app.navigation_controller):
		var revision: int = app.navigation_controller.navigation_revision
		if queued: app.queued_action["mail_navigation_revision"] = revision
		else: app.set_meta("club_mail_reply_navigation", revision)
	return true

## Après la réponse du moteur : une réponse marquée « ouvrir » mène à l'écran du mail.
static func after_reply(app: Control) -> void:
	if app.has_meta("club_mail_reply_navigation"):
		var revision := int(app.get_meta("club_mail_reply_navigation"))
		app.remove_meta("club_mail_reply_navigation")
		if is_instance_valid(app.navigation_controller) and revision != app.navigation_controller.navigation_revision: return
	var receipt: Variant = app.model.get("meta", {}).get("clubMailReply")
	if app.route == "Réception" and receipt is Dictionary and receipt.get("ouvrir", false):
		var reception: Dictionary = app.management_ui.get("reception", {})
		var selected := str(reception.get("selected", ""))
		var auto: Variant = reception.get("selection_apres_reponse")
		reception.erase("selection_apres_reponse")
		# Courrier suivant ouvert par la file « À faire » au clic : ce n'est pas un autre choix du manager.
		var choix_file: bool = auto is Dictionary and str(auto.get("mail", "")) == str(receipt.get("id", "")) and str(auto.get("selected", "")) == selected
		if not choix_file and (selected.is_empty() or selected != str(receipt.get("id", ""))): return
		open_screen(app, str(receipt.get("ecran", "")), str(receipt.get("joueur", "")) if receipt.get("joueur") is String else "")

## Commotion en cours : date de retour du protocole « JJ/MM », "" sinon. Elle seule fait foi, partout : les semaines
## restantes ne servent alors ni à écrire une durée ni à calculer une autre date.
static func retour_commotion(player: Dictionary) -> String:
	var commotion: Variant = player.get("commotion")
	if not (commotion is Dictionary and bool(commotion.get("enCours", false))): return ""
	var iso := str(commotion.get("retour", ""))
	return "%s/%s" % [iso.substr(8, 2), iso.substr(5, 2)] if iso.length() >= 10 else ""

## Durée d'indisponibilité écrite : « retour JJ/MM » en protocole commotion, sinon `semaines` tel quel.
static func duree_blessure(player: Dictionary, semaines: String) -> String:
	var retour := retour_commotion(player)
	return semaines if retour.is_empty() else "retour " + retour

## Type de blessure d'un joueur (moteur : club-mail.cjs, données « blessures ») ; « Blessure » si inconnu
## (ancienne sauvegarde, joueur rétabli).
static func injury_label(model: Dictionary, player: Dictionary) -> String:
	var key: Variant = player.get("injuryType")
	var labels: Variant = model.get("clubLife", {}).get("clubMail", {}).get("blessures")
	if key is String and labels is Dictionary and labels.get(key) is String: return str(labels[key])
	return "Blessure"

