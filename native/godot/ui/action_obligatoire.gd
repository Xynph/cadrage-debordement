extends RefCounted
## Courriers OBLIGATOIRES (décision de Léo via le directeur, 30/11/2026) : tant qu'un courrier exige une action avant d'avancer,
## « Continuer » est remplacé, au même endroit et à la même taille, par un bouton ROUGE « ACTION À FAIRE » ; un clic ou Espace
## ouvre ce courrier (le plus ancien d'abord), AUCUNE avance n'est possible (Continuer, Espace, Ctrl+J, commandes d'avance) tant
## que l'action n'est pas faite ; le bouton Continuer revient dès que le courrier est traité.
##
## Une action = {"type": String, "id": String, "ouvrir": "reception" | "rendez_vous" | "conference" | "feuille_selection" | "doublon"} : `id` est l'identifiant du courrier
## en Réception ("reception") ; "rendez_vous" rouvre la scène du rendez-vous obligatoire du moteur ; "conference" ouvre le courrier
## d'invitation de la conférence de presse puis sa salle.
##
## BRANCHER UN NOUVEAU TYPE D'ACTION OBLIGATOIRE EN UNE LIGNE : l'ajouter à `TYPES` (son identifiant) et faire rendre ses actions
## par `_trouver` (une branche `match`). La conférence de presse obligatoire (30/11/2026, sans accès libre) lit
## `clubLife.press.mandatoryMail` ({id, kind: "presse", route: "Réception"}, null sinon) : son courrier d'invitation s'ouvre en
## Réception, puis la salle de presse en plein écran ([{"type": "conference", "id": "<invitation>", "ouvrir": "conference"}]).
## Entretien avec un joueur (écran de conversation, 05/12/2026) : commencé et pas fini, il bloque l'avance comme un rendez-vous ;
## "conversation" rouvre son panneau (ui/conversation_panneau.gd).
## Dernier jour des transferts (08/12/2026) : son courrier attend une réponse (« Voir le dernier jour » ou « Laisser filer »).
## Courrier à trancher le jour même (ui/regle_courrier.gd, 10/12/2026) : courrier du club qui exige une réponse, et
## changement de date d'une rencontre.
## Entretien « À répondre » (audit « débutant », 28/12/2026) : ouvrir son courrier ne le règle pas ; l'avance attend qu'il
## soit tenu ou décliné (les deux depuis la Réception). Même interrupteur de harnais que la règle du courrier.
const TYPES := ["rendez_vous", "selection", "conference", "conversation", "imprevu", "dilemme", "doublon", "dernier_jour", "courrier", "entretien"]

## Actions obligatoires en attente dans le modèle, la plus ancienne d'abord ([] = Continuer disponible).
static func en_attente(model: Dictionary) -> Array:
	var out: Array = []
	for type: String in TYPES: out.append_array(_trouver(type, model))
	return out

static func _trouver(type: String, model: Dictionary) -> Array:
	match type:
		# Rendez-vous obligatoire du club (point médical, direction) : le moteur refuse d'avancer tant qu'il n'est pas clos.
		"rendez_vous":
			var club: Dictionary = model.get("clubLife", {})
			var reunions: Variant = club.get("clubMeetings")
			var out: Array = []
			if reunions is Dictionary:
				if reunions.get("scene") is Dictionary: out.append(_reunion(type, reunions.scene, club.get("press", {})))
				if reunions.get("queue") is Array:
					for reunion: Variant in reunions.queue:
						if reunion is Dictionary: out.append(_reunion(type, reunion, club.get("press", {})))
			return out
		# Courrier de match de sélection du jour (carrière de sélectionneur) : le match se prépare depuis la Réception.
		"selection":
			var Immersive = load("res://ui/immersive08/shell.gd")
			# Double poste (11/12/2026) : le match de la sélection se prépare et se joue comme celui du club (Continuer).
			if not Immersive.Selections.nation_only(model): return []
			var match_du_jour: Dictionary = Immersive.Selections.current_fixture(model)
			if match_du_jour.is_empty(): return []
			# Feuille incomplète en « Je fais moi-même » (04/12/2026) : on mène à la Feuille de match de la sélection.
			var Sheet = load("res://ui/national_sheet.gd")
			if Sheet.incomplete(model.get("international", {})):
				return [{"type": type, "id": "international:match-day/" + str(match_du_jour.get("id", "")), "ouvrir": "feuille_selection"}]
			# Sélectionneur seul qui dirige son match (22/12/2026) : feuille prête, « Continuer » mène au match comme au club.
			if load("res://ui/amicaux.gd").selection(model.get("next")): return []
			return [{"type": type, "id": "international:match-day/" + str(match_du_jour.get("id", "")), "ouvrir": "reception"}]
		# Conférence de presse obligatoire (30/11/2026) : le moteur signale son courrier d'invitation (`mandatoryMail`) tant que
		# la salle de presse n'a pas publié les réponses ; jamais en carrière de sélectionneur seul (pas de club à interroger).
		"conference":
			var Immersive = load("res://ui/immersive08/shell.gd")
			if Immersive.Selections.nation_only(model): return []
			# Conférence d'arrivée : déjà comptée par son rendez-vous du club (même conférence, même courrier).
			for action: Dictionary in _trouver("rendez_vous", model):
				if str(action.ouvrir) == "conference": return []
			var presse: Variant = model.get("clubLife", {}).get("press")
			var courrier: Variant = presse.get("mandatoryMail") if presse is Dictionary else null
			if courrier is Dictionary: return [{"type": type, "id": str(courrier.get("id", "")), "ouvrir": "conference"}]
			return []
		# Entretien commencé et pas fini (clubLife.conversations.courante).
		"conversation":
			return load("res://ui/conversation_panneau.gd").en_attente(model)
		# Imprévu (car bloqué, terrain gelé, arbitrage) : sa fenêtre Traitement attend un choix.
		"imprevu":
			var imprevu: Dictionary = load("res://ui/imprevu_fenetre.gd").attente(model)
			if not imprevu.is_empty(): return [{"type": type, "id": str(imprevu.get("id", "")), "ouvrir": "imprevu"}]
		# Dilemme de gestion (dilemmes-carriere.cjs) : choix à faire ; pendant la marge de revirement plus rien n'oblige.
		"dilemme":
			var dilemme: Dictionary = load("res://ui/dilemme_fenetre.gd").attente(model)
			if load("res://ui/dilemme_fenetre.gd").obligatoire(model): return [{"type": type, "id": str(dilemme.get("id", "")), "ouvrir": "dilemme"}]
		# Semaine de doublon (semaine-doublon.cjs, `arret`) : un titulaire manque au départ, ou un international rentre blessé.
		"doublon":
			var arret: Variant = load("res://ui/immersive08/doublon_page.gd").donnees(model).get("arret")
			if not arret is Dictionary: return []
			var retour := str(arret.get("raison", "")) == "retour"
			return [{"type": type, "id": "doublon/" + ("retour" if retour else str(arret.get("fixtureId", ""))), "ouvrir": "doublon"}]
		"dernier_jour":
			# Seulement le jour même : passé minuit, les offres sont tombées et le courrier ne bloque plus rien.
			var calendrier: Variant = model.get("mutations")
			var dj: Variant = calendrier.get("dernierJour") if calendrier is Dictionary else null
			if not (dj is Dictionary and str(dj.get("etat", "")) == "dernier-jour"): return []
			var Courrier = load("res://ui/club_mail.gd")
			for mail: Variant in Courrier.mails(model):
				if mail is Dictionary and str(mail.get("type", "")) == "transferts_dernier_jour" and Courrier.awaiting(model, mail):
					return [{"type": type, "id": str(mail.get("id", "")), "ouvrir": "reception"}]
			return []
		"courrier":
			return load("res://ui/regle_courrier.gd").decisions(model).map(func(id: String): return {"type": type, "id": id, "ouvrir": "reception"})
		"entretien":
			if not load("res://ui/regle_courrier.gd").active() or load("res://ui/immersive08/shell.gd").Selections.nation_only(model): return []
			var scenes: Variant = model.get("clubLife", {}).get("sceneInvitations")
			if not scenes is Dictionary: return []
			var attente: Array = []
			# Le moteur les donne de la plus récente à la plus ancienne.
			for scene: Variant in scenes.get("invitations", []):
				if scene is Dictionary and scene.get("status") == "pending" and scene.get("available", false):
					attente.push_front({"type": type, "id": "invitation:" + str(scene.id), "ouvrir": "reception"})
			return attente
	return []

## Rendez-vous du club obligatoire : celui de la presse (conférence d'arrivée) passe par son courrier comme la conférence convoquée.
static func _reunion(type: String, reunion: Dictionary, presse: Dictionary) -> Dictionary:
	if reunion.get("kind") != "press":
		return {"type": type, "id": str(reunion.get("id", "")), "ouvrir": "rendez_vous"}
	var id := ""
	if reunion.get("completed", false):
		var recu: Variant = presse.get("lastOutcome")
		if recu is Dictionary and recu.get("context") == reunion.get("context") and recu.get("invitationId") is String:
			id = recu.invitationId
	else:
		var courrier: Variant = presse.get("mandatoryMail")
		var conference: Dictionary = presse.get("conference", {})
		if courrier is Dictionary: id = str(courrier.get("id", ""))
		elif conference.get("available", false) and conference.get("invitationId") is String: id = conference.invitationId
	return {"type": type, "id": id, "ouvrir": "conference"}

## Vrai quand une conférence de presse obligatoire attend (coup d'envoi et avance refusés, bouton rouge).
static func conference_en_attente(model: Dictionary) -> bool:
	for action: Dictionary in en_attente(model):
		if str(action.type) == "conference" or str(action.ouvrir) == "conference": return true
	return false

## Ouvre l'action la plus ancienne (sans rien avancer). Rend vrai quand quelque chose a été ouvert.
static func ouvrir(app: Control, model: Dictionary) -> bool:
	var actions := en_attente(model)
	if actions.is_empty(): return false
	var action: Dictionary = actions[0]
	if str(action.ouvrir) == "conference":
		app._open_press_conference()
	elif str(action.ouvrir) == "feuille_selection":
		# Feuille déjà ouverte (sélectionneur seul, feuille vide) : la première case à remplir s'allume, sinon l'appui semblerait mort.
		var deja_feuille: bool = str(app.route) == "Sélections" and str(app.management_ui.get("international_section", "")) == "sheet"
		app.navigation_controller.open_entity({"kind": "menu", "route": "Sélections", "section": "sheet"})
		if deja_feuille: load("res://ui/signe_decision.gd").signaler_plus_tard(app, _premiere_case_vide(model))
	elif str(action.ouvrir) == "imprevu":
		load("res://ui/imprevu_fenetre.gd").ouvrir(app)
	elif str(action.ouvrir) == "dilemme":
		load("res://ui/dilemme_fenetre.gd").ouvrir(app)
	elif str(action.ouvrir) == "doublon":
		var retour := str(action.id) == "doublon/retour"
		var deja_doublon: bool = app.route == "Doublon"
		load("res://ui/immersive08/doublon_page.gd").open(app, "retour" if retour else "depart")
		# Page déjà ouverte : le choix attendu s'allume (ui/signe_decision.gd), comme pour le courrier.
		if deja_doublon: load("res://ui/signe_decision.gd").signaler_plus_tard(app, "DoublonSuivreStaff" if retour else "DoublonMode_*")
	elif str(action.ouvrir) == "conversation":
		load("res://ui/conversation_panneau.gd").ouvrir(app)
	elif str(action.ouvrir) == "conversation_staff":
		load("res://ui/conversation_panneau.gd").ouvrir(app, true)
	elif str(action.ouvrir) == "conversation_groupe":
		load("res://ui/conversation_panneau.gd").ouvrir(app, false, true)
	elif str(action.type) == "selection" and _lettre_ouverte(app, str(action.id)):
		# Lettre du match déjà ouverte en Réception : le clic suit son lien (« Préparer la feuille de match »), jamais inerte.
		var event: Dictionary = {}
		for mail: Dictionary in load("res://ui/immersive08/reception_canvas.gd").international_mail(model):
			if "international:" + str(mail.id) == str(action.id): event = mail
		if event.is_empty(): app.navigation_controller.open_entity({"kind": "menu", "route": "Sélections", "section": "sheet"})
		else: load("res://ui/immersive08/reception_reponses.gd")._open_international(app, event)
	elif str(action.ouvrir) == "rendez_vous":
		var directeur: Variant = app.get("contextual_director")
		if is_instance_valid(directeur): directeur.render_if_needed()
	else:
		# Déjà en Réception (le courrier y est souvent déjà ouvert, sélectionné ou affiché par défaut) : ses réponses s'allument
		# (ui/signe_decision.gd), sinon l'appui semblerait mort.
		var deja: bool = app.route == "Réception"
		ouvrir_courrier(app, str(action.id))
		if deja: load("res://ui/signe_decision.gd").signaler_plus_tard(app, "InboxReplyBand")
	return true

## Nom de la première case vide de la feuille de la sélection (LineupSlot01…23 de la composition), sinon le motif de toutes les cases.
static func _premiere_case_vide(model: Dictionary) -> String:
	var feuille: Variant = model.get("international", {}).get("feuille") if model.get("international") is Dictionary else null
	if feuille is Dictionary:
		var cases: Array = []
		if feuille.get("lineup") is Array: cases.append_array(feuille.lineup)
		if feuille.get("reserves") is Array: cases.append_array(feuille.reserves)
		for i in cases.size():
			if cases[i] == null or str(cases[i]).is_empty(): return "LineupSlot%02d" % (i + 1)
	return "LineupSlot*"

## La lettre `id` est celle affichée en Réception.
static func _lettre_ouverte(app: Control, id: String) -> bool:
	return str(app.route) == "Réception" and str(app.management_ui.get("reception", {}).get("selected", "")) == id

## Ouvre la lettre dans son dossier et laisse son action au manager.
static func ouvrir_courrier(app: Control, id: String, presse := false) -> void:
	app._reset_reception(id)
	var inbox: Dictionary = app.management_ui.reception
	var marque: Dictionary = inbox.marks.get(id, {})
	if marque.get("archived", false): inbox.folder = 3
	marque.read = true
	inbox.marks[id] = marque
	if presse: inbox.press_opened = id
	app._navigate("Réception", false)
