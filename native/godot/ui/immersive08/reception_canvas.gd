extends RefCounted
## Réception, sobre comme la boîte de Football Manager (Léo, 22/12/2026) : à gauche un tiers, trois vues (Tous, Non lus,
## À traiter), la recherche et la liste groupée par jour ; à droite deux tiers, le mail ouvert sur toute la hauteur (réponses
## en tuiles, avis de Gabi, jamais d'effet annoncé), gabarits presse (coupure de journal) et médical (infirmerie). Rien
## sous les deux colonnes : les débuts d'un jeune se lisent dans leur courrier (reception_debut.gd).
const MatchProchain = preload("res://guide/gabi_semaine.gd")
const Copy = preload("res://ui/management_copy.gd")
const BanqueImages = preload("res://ui/banque_images.gd")
const RoomIdentityCouleurs = preload("res://ui/contextual/rooms/room_identity.gd")
const C = preload("res://ui/immersive08/components.gd")
const SeasonLabel = preload("res://ui/season_label.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const P = preload("res://ui/immersive08/projection.gd")
const Pastilles = preload("res://ui/immersive08/pastilles_club.gd")
const U = preload("res://ui/management_state.gd")
const GameSkin = preload("res://ui/game_skin.gd")
const Reading = preload("res://ui/immersive08/reception_reading.gd")
const ClubMail = preload("res://ui/club_mail.gd")
const AgentJoueur = preload("res://ui/agent_joueur.gd")
const Liste = preload("res://ui/immersive08/reception_liste.gd")
const Outils = preload("res://ui/immersive08/shell_outils.gd")
const Filtres = preload("res://ui/immersive08/reception_filtres.gd")
const Lettre = preload("res://ui/immersive08/reception_lettre.gd")
const Matin = preload("res://ui/immersive08/reception_matin.gd")
const Coupure = preload("res://ui/immersive08/reception_coupure_infirmerie.gd")
const Memoire = preload("res://ui/immersive08/reception_memoire.gd")
const RegleCourrier = preload("res://ui/regle_courrier.gd")
const BarreTemps = preload("res://ui/barre_temps.gd")

const ICONS = {"Staff":"train", "Médical":"heart", "Conseil":"shield", "Transferts":"search", "Formation":"school", "Compétitions":"trophy", "Club":"mail", "Météo":"cloud"}
## Les couleurs des catégories de courrier (jetons de la charte) vivent dans reception_messages.gd (`couleur`).
const ROUTES = {"Staff":"Préparation", "Médical":"Effectif", "Conseil":"Club", "Transferts":"Recrutement", "Formation":"Formation", "Compétitions":"Calendrier", "Club":"Bureau", "Météo":"Composition"}
## Expéditeur affiché dans la liste et en tête du mail ouvert (le moteur ne signe que le courrier du club).
const SENDERS = {"Staff":"Staff technique", "Médical":"Service médical", "Conseil":"Direction du club", "Transferts":"Cellule de recrutement", "Formation":"Centre de formation", "Compétitions":"Organisateur des compétitions", "Club":"Secrétariat du club", "Météo":"Intendance du club"}
## Gabarit 2248 × 1124 (coordonnées 2560 × 1440 du jeu) : liste 1/3, mail ouvert 2/3.
const PAGE := Vector2(2248, 1124)
## Hauteur minimale du gabarit quand la fenêtre est basse.
const MIN_HEIGHT := 680.0
const LIST_WIDTH := 744.0
const GAP := 16.0
## Largeur du mail ouvert.
const DETAIL_WIDTH := 2248.0 - 744.0 - 18.0
## Marge intérieure du mail et largeur maximale de la colonne de lecture (≈ 700 px de la maquette).
const PAD := 44.0
const READING_MAX := 1100.0
## Icône du service expéditeur (palette existante) ; un portrait n'est montré que pour une personne identifiée.
const SERVICE_ICONS = {"Presse":"globe", "Sélections":"flag", "Calendrier":"calendar", "Invitation":"people", "Staff":"train", "Médical":"heart", "Conseil":"shield", "Transferts":"search", "Formation":"school", "Compétitions":"trophy", "Club":"home", "Météo":"cloud"}
## Délai avant qu'une demande du club sans réponse soit classée (club-mail.json, cadence.delaiReponse).
const DELAI_REPONSE := 7
## Hauteur ajoutée à la fiche du panneau « Concerné » par ligne supplémentaire de « DISPONIBILITÉ ».
const SIDE_LINE_EXTRA := 26.0
## Condition sous laquelle un joueur apte figure à l'infirmerie comme « incertain » pour le prochain match.
const INCERTAIN := 65.0
## Rubrique du journal selon le type de courrier de presse (club-mail.json).
const RUBRIQUES = {"article":"COMPTE RENDU", "rumeur":"MERCATO", "critique":"TRIBUNE", "une_derby":"DERBY"}
const MONTHS = ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]
const DAYS = ["dim.", "lun.", "mar.", "mer.", "jeu.", "ven.", "sam."]
# Trois formes : singulier et pluriel accordés (moteur actuel) et la forme historique « contrat(s) expire(nt) » des anciennes carrières.
const SEASON_EXPIRY_MAILS := [
	"%d contrat expire à la fin de cette saison. Consulte l'onglet Contrats pour anticiper les départs.",
	"%d contrats expirent à la fin de cette saison. Consulte l'onglet Contrats pour anticiper les départs.",
	"%d contrat(s) expire(nt) à la fin de cette saison. Consulte l'onglet Contrats pour anticiper les départs.",
]
## Largeur du mail ouvert pour la construction en cours (dépend de la présence du panneau « Concerné »).
static var _w := DETAIL_WIDTH

static func _state(app: Control) -> Dictionary:
	if not app.management_ui.has("reception"):
		app.management_ui.reception = {"folder":0, "category":"Tous", "selected":"", "oldest_first":false, "marks":{}, "scroll":0, "recherche":"", "recherche_ouverte":false}
	var state: Dictionary = app.management_ui.reception
	if not state.has("activity_filter"): state.activity_filter = "all"
	if not state.has("expanded_threads"): state.expanded_threads = {}
	# Courriers ouverts sous « Non lus » : lus, mais gardés à leur place jusqu’au changement de filtre ou d’écran.
	if not state.get("garder_non_lus") is Dictionary or state.get("folder", 0) != 1: state.garder_non_lus = {}
	# Plus de filtre par service ni d'onglet « À savoir » (Léo, 22/12/2026) : un ancien réglage revient à « Tous ».
	state.category = "Tous"
	if state.activity_filter not in ["all", "todo"]: state.activity_filter = "all"
	if state.get("folder", 0) == 2: state.folder = 0
	return state

static func international_mail(model: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var international: Variant = model.get("international")
	if not international is Dictionary or not international.get("mail") is Array: return result
	var seen := {}
	for event: Variant in international.mail:
		if not event is Dictionary or not event.get("id") is String or event.id.is_empty() or seen.has(event.id): continue
		seen[event.id] = true
		result.append(event)
	return result

static func _priority_ids(model: Dictionary) -> Array[String]:
	var ids: Array[String] = []
	if model.get("international", {}).get("role") != "nation":
		for invitation: Dictionary in model.get("clubLife", {}).get("press", {}).get("invitations", []):
			if invitation.status == "pending": ids.append(invitation.id)
		for notice: Dictionary in model.get("calendarMail", []):
			if notice.status == "pending": ids.append(notice.id)
	for event: Dictionary in international_mail(model): ids.append("international:" + event.id)
	return ids

static func new_priority(previous: Dictionary, current: Dictionary) -> String:
	var before := _priority_ids(previous)
	for id in _priority_ids(current):
		if id not in before: return id
	return ""

## `tout` : aussi les messages de plus de deux semaines que la liste ne montre plus (mémoire de la Réception).
static func _messages(app: Control, tout := false) -> Array[Dictionary]:
	var national: bool = app.Immersive.Selections.nation_only(app.model)
	var source: Array = [] if national else app.model.get("messages", [])
	var parts: Dictionary = app.model.get("messageParts", {})
	var corps_actualites: Dictionary = app.model.get("corpsActualites", {})
	var messages: Array[Dictionary] = []
	var occurrences := {}
	# Le moteur ne fournit que des textes dans l'ordre de réception. Distinguer
	# deux exemplaires identiques sans modifier les données d'une carrière.
	for index in range(source.size()-1, -1, -1):
		var message := str(source[index])
		occurrences[message] = int(occurrences.get(message, 0)) + 1
		var id := message.sha256_text() + "-" + str(occurrences[message])
		var contracts_link := "les fiches des joueurs dans Effectif"
		var clean := Copy.news_at(app.model, index, contracts_link)
		var folded := U.fold(clean)
		var category := _category(folded)
		var destination: String = ROUTES[category]
		if category == "Conseil" and "contrat" in folded: destination = "Effectif"
		if category == "Conseil" and ("tresorerie" in folded or "billetterie" in folded): destination = "Finances"
		var item := {"id":id, "text":clean, "category":category, "route":destination, "position":source.size()-index}
		if parts.has(str(index)):
			item.pack_subject = _subject(Copy.news_at(app.model, index, contracts_link, true, true))
		if corps_actualites.has(str(index)):
			item["subject"] = clean
			item["text"] = Copy.news(str(corps_actualites[str(index)]))
		if _is_season_expiry_mail(message): item.season_expiry = true
		messages.push_front(item)
	var notices: Array = [] if national else app.model.get("calendarMail", [])
	for index in notices.size():
		var notice: Dictionary = notices[index]
		var previous_date := P.fixture_date({"date":notice.fromDate})
		var new_date := P.fixture_date({"date":notice.toDate})
		var opponent := str(notice.opponent)
		var fixture := "Ta rencontre" if opponent.is_empty() else "Ta rencontre contre " + opponent
		var text := "%s, initialement prévue le %s, aura lieu le %s." % [fixture, previous_date, new_date]
		match notice.status:
			"pending": text += "\n\nTu peux recaler les séances à venir sur la nouvelle date ou conserver la préparation prévue."
			"recalibrated": text += "\n\nLa préparation a été recalée."
			"kept": text += "\n\nLa préparation prévue a été conservée."
			"superseded": text += "\n\nUn courrier plus récent indique la nouvelle date."
			"expired": text += "\n\nCette rencontre ne permet plus de modifier la préparation."
		messages.push_front({
			"id":notice.id, "subject":"Changement de date", "text":text, "category":"Compétitions",
			"route":"Calendrier", "position":source.size()+index+1, "calendar_notice":notice
		})
	# Courrier du club (club-mail.cjs) : les plus récents en tête. Sans club : seulement les lettres adressées au manager
	# (son ancien conseil, les clubs qui lui proposent un poste : renvoi-manager.cjs).
	for item: Dictionary in ClubMail.messages(app.model):
		if not national or ClubMail.au_manager(item.club_mail): messages.push_front(item)
	if not national:
		# Invitations du club (entretiens, moments au club) : des messages à faire, comme le courrier du club.
		var scenes: Array = app.model.get("clubLife", {}).get("sceneInvitations", {}).get("invitations", [])
		for index in range(scenes.size() - 1, -1, -1):
			var scene: Dictionary = scenes[index]
			if scene.get("status") != "pending" or not scene.get("available", false): continue
			var reason := str(scene.get("reason", "")).strip_edges()
			# Qui demande à te voir : son nom dans l'objet et dans la phrase (« le joueur veut connaître… » ne le disait pas).
			var nom := _nom_invite(app.model, scene)
			var titre := str(scene.get("title", "Invitation du club"))
			if not nom.is_empty():
				titre = "Entretien · " + nom
				if reason.contains("le joueur veut"): reason = reason.replace("le joueur veut", nom + " veut")
				else: reason += "\n\nEntretien avec " + nom + "."
			messages.push_front({
				"id":"invitation:" + str(scene.id), "subject":titre,
				"text":reason if not reason.is_empty() else "Le club t'invite à un moment de rencontre.",
				"category":"Club", "route":"Bureau", "position":200000 + index, "scene_invitation":scene
			})
	var press: Dictionary = app.model.get("clubLife", {}).get("press", {})
	var invitations: Array = [] if national else press.get("invitations", [])
	for index in range(invitations.size() - 1, -1, -1):
		var invitation: Dictionary = invitations[index]
		var context: Dictionary = invitation.context
		var subject: String = {
			"arrival":"Présentation à la presse", "knockout":"Conférence de phase finale",
			"season_review":"Conférence de bilan", "weekly":"Conférence de la semaine",
			"prematch":"Conférence d’avant-match", "postmatch":"Conférence d’après-match",
			"recrue":"Conférence : la recrue", "rumeur":"Conférence : rumeur de départ"
		}.get(invitation.kind, "Invitation de presse")
		var detail := "%s · Saison %s · Semaine %d." % [_club_name(app, context.club), SeasonLabel.label(context.season), int(context.week) + 1]
		match invitation.status:
			"pending": detail += "\n\nLes journalistes t’attendent. Publie tes réponses pour poursuivre."
			"published": detail += "\n\nTes réponses ont été publiées."
			"expired": detail += "\n\nCe rendez-vous est passé."
		messages.push_front({
			"id":invitation.id, "subject":subject, "text":detail, "category":"Compétitions",
			"route":"Presse", "position":messages.size() + 1, "press_invitation":invitation
		})
		if invitation.status == "pending" and _today(app).length() >= 10: messages[0].jour = _today(app)
	var events := international_mail(app.model)
	for index in range(events.size() - 1, -1, -1):
		var event := events[index]
		messages.push_front({
			"id":"international:" + event.id, "subject":str(event.get("title", "Sélections internationales")),
			"text":str(event.get("body", "")), "category":"Compétitions",
			"position":messages.size() + 1, "international_event":event
		})
	# Tirage du Mondial (édition tirée par le jeu) : courrier qui ouvre la cérémonie, pour le club comme pour la sélection.
	for item: Dictionary in load("res://ui/immersive08/tirage_ceremonie.gd").courriers(app.model):
		item.position = messages.size() + 1
		messages.push_front(item)
	# Messages étoilés que le moteur ne garde pas (actualité, rendez-vous passé, avis de date) : leur copie, une fois l'original parti.
	messages.append_array(Memoire.copies(app, messages))
	# Courriers sans date (actualités, invitations) : le jour où ils sont apparus, gardé par la mémoire de la Réception.
	for message: Dictionary in messages:
		if not _day(message).is_empty(): continue
		var vu := Memoire.jour_vu(app, message)
		if vu.length() >= 10: message.jour = vu
	var horloge: Variant = app.model.get("meta", {}).get("horloge", {}) if app.model.get("meta") is Dictionary else {}
	_assign_hours(messages, horloge.get("courriers", {}) if horloge is Dictionary and horloge.get("courriers") is Dictionary else {}, _today(app), BarreTemps.heure_du_modele(app.model))
	var duree := conservation(app.model)
	var limite := _shift(_today(app), -duree) if duree > 0 and _today(app).length() >= 10 else ""
	if tout or limite.is_empty(): return messages
	return messages.filter(func(message: Dictionary): return _gardee(app, message, limite))

## Durée de garde du courrier, en jours (moteur, club-mail.cjs `conservation`) ; 0 : carrière sans cette règle.
static func conservation(model: Dictionary) -> int:
	var vie: Variant = model.get("clubLife")
	var boite: Variant = vie.get("clubMail") if vie is Dictionary else null
	return int(boite.get("conservation", 0)) if boite is Dictionary else 0

## Courrier à montrer : de deux semaines au plus, ou marqué d'une étoile, ou qui attend encore un geste. Le courrier du club est rangé
## par le moteur, qui l'efface aussi de la carrière ; les autres messages (actualités, rendez-vous passés…) quittent seulement la liste.
static func _gardee(app: Control, message: Dictionary, limite: String) -> bool:
	if limite.is_empty() or message.has("club_mail"): return true
	var jour := _day(message)
	if jour.is_empty() or jour >= limite: return true
	return Memoire.etoilee(app, message) or Reading.status(message, app.model).key != "info"

## Ordre d'arrivée dans une journée : les courriers datés hors courrier du club dans leur ordre d'arrivée (`position`,
## croissante avec l'arrivée : sélections, presse, avis du calendrier), puis le courrier du club par numéro (stable).
static func _arrival(message: Dictionary) -> float:
	# Courrier du club : le plus important du jour en tête (réponse attendue, puis info, puis routine ; moteur :
	# club-mail.cjs « importance »), puis l'ordre d'arrivée.
	if message.has("club_mail"):
		var mail: Dictionary = message.club_mail
		return float(int(mail.get("importance", 0))) * 1000000.0 + float(str(message.id).trim_prefix("mail-").to_int())
	return -100000000.0 + float(int(message.get("position", 0)))

## Heure de réception (défauts signalés par Léo le 07/12/2026 : l'écran n'invente plus d'heure) :
##  - courrier du club : l'heure du moteur (`meta.horloge.courriers`, native/engine/horloge.cjs), la même que la fenêtre
##    TRAITEMENT et que l'horloge de la barre ;
##  - autre courrier (sélections, presse, avis, invitations : le moteur ne leur donne pas d'heure) : début de journée du
##    moteur (DEBUT_JOURNEE), jamais après l'horloge de la barre le jour même ; leur ordre est celui d'arrivée (`arrival`).
## `aujourd_hui` / `horloge` : date du jeu et heure montrée par la barre (BarreTemps.heure_du_modele).
const DEBUT_JOURNEE := 9 * 60 # native/engine/horloge.json « debutJournee »
static func _assign_hours(messages: Array, heures_moteur: Dictionary = {}, aujourd_hui: String = "", horloge: String = "") -> void:
	var days := {}
	for message: Dictionary in messages:
		var day := _day(message)
		if day.is_empty(): continue
		if not days.has(day): days[day] = []
		days[day].append(message)
	for day: String in days:
		var list: Array = days[day]
		list.sort_custom(func(a: Dictionary, b: Dictionary): return _arrival(a) < _arrival(b) or (_arrival(a) == _arrival(b) and str(a.id) < str(b.id)))
		var debut := DEBUT_JOURNEE
		if day == aujourd_hui and horloge.length() == 5: debut = mini(debut, horloge.left(2).to_int() * 60 + horloge.right(2).to_int())
		for index in list.size():
			var moteur := str(heures_moteur.get(str(list[index].id), "")) if list[index].has("club_mail") else ""
			list[index].hour = moteur if moteur.length() == 5 else "%02d:%02d" % [debut / 60, debut % 60]
			list[index].arrival = index

static func _is_season_expiry_mail(message: String) -> bool:
	# Les courriers historiques du moteur ne contiennent ni type ni identifiants de joueurs.
	var count := message.get_slice(" ", 0).to_int()
	if count <= 0: return false
	var normalized := message.replace("’", "'")
	for template: String in SEASON_EXPIRY_MAILS:
		if normalized == (template % count): return true
	return false

## Photo d'en-tête d'un courrier : résultat du match, finale, titre ou relégation (banque d'images) ;
## sinon la pelouse habituelle.
static func photo_resultat(texte: String) -> String:
	var f := U.fold(texte)
	var id := ""
	if "relegu" in f or "descente en" in f: id = "resultat-relegation"
	elif "champion" in f and ("sacre" in f or "titre" in f): id = "resultat-titre-trophee-leve"
	elif f.begins_with("victoire"): id = "resultat-finale-gagnee" if "finale" in f else ("resultat-bonus-offensif" if "bonus offensif" in f else "resultat-victoire")
	elif f.begins_with("defaite"): id = "resultat-finale-perdue" if "finale" in f else "resultat-defaite"
	elif f.begins_with("match nul"): id = "resultat-nul"
	if id.is_empty(): id = BanqueImages.courrier(texte)
	return id if not id.is_empty() and BanqueImages.texture(id) != null else "mail-pitch"

static func _category(message: String) -> String:
	if "blesse" in message or "indisponibilite" in message or "medical" in message: return "Médical"
	# « Bilan de direction : … formation 10 %… » vient du conseil, pas du centre de formation.
	if message.begins_with("bilan de direction"): return "Conseil"
	if "espoir" in message or "formation" in message or "promu" in message: return "Formation"
	if "recrutement" in message or "mercato" in message or "transfert" in message: return "Transferts"
	if "contrat" in message or "direction" in message or "president" in message or "tresorerie" in message or "billetterie" in message: return "Conseil"
	if "entrainement" in message or "vestiaire" in message or "preparation" in message: return "Staff"
	if message.begins_with("victoire") or message.begins_with("defaite") or message.begins_with("match nul") or "classement" in message: return "Compétitions"
	return "Club"

static func unread(app: Control) -> int:
	var marks: Dictionary = _state(app).marks
	return _messages(app).filter(func(message: Dictionary): return not marks.get(message.id, {}).get("read", false)).size()

## Jour de réception connu (AAAA-MM-JJ) : courrier du club, sélections, avis du calendrier, invitations ; "" sinon.
static func _day(message: Dictionary) -> String:
	# Invitation de presse en attente : le moteur ne la date pas ; elle vient d'arriver, elle prend le jour courant.
	if message.get("jour") is String and str(message.jour).length() >= 10: return str(message.jour).left(10)
	for key in ["club_mail", "international_event", "calendar_notice", "scene_invitation"]:
		var source: Variant = message.get(key)
		if source is Dictionary and source.get("date") is String and str(source.date).length() >= 10: return str(source.date).left(10)
	return ""

static func _unix(day: String) -> int:
	return int(Time.get_unix_time_from_datetime_string(day + "T12:00:00"))

static func _shift(day: String, days: int) -> String:
	return Time.get_date_string_from_unix_time(_unix(day) + days * 86400)

## « mar. 26 août » (année si elle diffère de l'année en cours de la partie).
static func _short_date(day: String, today: String = "", weekday: bool = true) -> String:
	if day.length() < 10: return ""
	var parts := day.split("-")
	var stamp := Time.get_datetime_dict_from_unix_time(_unix(day))
	var caption := "%d %s" % [int(parts[2]), MONTHS[clampi(int(parts[1]) - 1, 0, 11)]]
	if weekday: caption = DAYS[int(stamp.weekday)] + " " + caption
	if today.length() >= 4 and today.left(4) != day.left(4): caption += " " + day.left(4)
	return caption

static func _today(app: Control) -> String:
	return str(app.model.get("meta", {}).get("calendarToday", ""))

## En-tête de jour de la liste : « Mer 13 mars » (comme FM), ou « Plus tôt » pour un courrier sans date.
static func _section(app: Control, message: Dictionary, _pinned: bool) -> String:
	var day := _day(message)
	if day.is_empty(): return "Plus tôt"
	var date := _short_date(day, _today(app)).replace(".", "")
	return date.left(1).to_upper() + date.substr(1)

## « Aujourd'hui » ou « Hier » à droite de la date ; "" pour les autres jours.
static func _jour_relatif(app: Control, message: Dictionary) -> String:
	var day := _day(message)
	var today := _today(app)
	if day.is_empty() or today.length() < 10: return ""
	return "Aujourd'hui" if day == today else "Hier" if day == _shift(today, -1) else ""

## Ordre d'affichage de la boîte (et du raccourci Espace) : strictement du plus récent au plus ancien, jour puis heure, le
## dernier arrivé tout en haut (demande de Léo du 05/12/2026 : plus de bloc « à traiter » épinglé au-dessus ; les courriers
## à faire gardent leur repère et le filtre « À faire »). Messages sans date à la fin (au début avec le tri inverse).
## `pinned` : toujours 0, gardé pour les appelants.
static func _display_order(_app: Control, visible: Array, state: Dictionary) -> Dictionary:
	var oldest: bool = state.get("oldest_first", false)
	var dated: Array = visible.filter(func(message: Dictionary): return not _day(message).is_empty())
	var undated: Array = visible.filter(func(message: Dictionary): return _day(message).is_empty())
	dated.sort_custom(func(a: Dictionary, b: Dictionary): return _plus_recent(b, a) if oldest else _plus_recent(a, b))
	var ordered: Array = undated + dated if oldest else dated + undated
	return {"items":ordered, "pinned":0}

## `a` est-il arrivé après `b` ? Jour, puis heure de réception, puis ordre d'arrivée dans la journée.
static func _plus_recent(a: Dictionary, b: Dictionary) -> bool:
	var jour_a := _day(a)
	var jour_b := _day(b)
	if jour_a != jour_b: return jour_a > jour_b
	var heure_a := str(a.get("hour", ""))
	var heure_b := str(b.get("hour", ""))
	if heure_a != heure_b: return heure_a > heure_b
	if int(a.get("arrival", 0)) != int(b.get("arrival", 0)): return int(a.get("arrival", 0)) > int(b.get("arrival", 0))
	return str(a.id) > str(b.id)

## Lignes de la liste : fils regroupés, et courriers d'information identiques consécutifs (même expéditeur, même objet,
## même jour) réunis en une ligne « ×N » (`members` : identifiants réunis). La lettre sélectionnée représente son groupe.
static func _entries(app: Control, items: Array, pinned: int, oldest_first: bool, selected_id: String = "") -> Array:
	var pinned_ids := items.slice(0, pinned).map(func(message: Dictionary): return message.id)
	var result: Array = []
	for group: Dictionary in Reading.groups(items):
		var linked: Array = group.messages
		var section := _section(app, linked[0], linked[0].id in pinned_ids)
		if linked.size() == 1 and not result.is_empty():
			var last: Dictionary = result[-1]
			if last.single and last.section == section and _same(app, last.messages[0], linked[0]):
				last.messages.append(linked[0])
				continue
		result.append({"section":section, "key":group.key, "messages":linked.duplicate(), "single":linked.size() == 1})
	# « À traiter » et recherche : chaque courrier sur sa propre ligne, rien de réuni.
	if str(_state(app).get("activity_filter", "all")) == "all" and str(_state(app).get("recherche", "")).strip_edges().is_empty(): result = _selections_reunies(result, oldest_first)
	for entry: Dictionary in result:
		entry.collapsed = entry.single and entry.messages.size() > 1
		if entry.collapsed:
			var grouped: Array = entry.messages
			var member_ids := grouped.map(func(message: Dictionary): return str(message.id))
			var selected_index := member_ids.find(selected_id)
			var representative: Dictionary = grouped[-1] if oldest_first else grouped[0]
			if selected_index >= 0:
				representative = grouped[selected_index]
			representative.members = member_ids
			entry.messages = [representative]
	return result

## Direction A (choix de Léo du 05/12/2026) : tous les courriers des sélections nationales réunis en une seule ligne
## « Sélections · N » à drapeaux (reception_liste.gd), rangée à la date du plus récent d'entre eux.
const CLE_SELECTIONS := "selections"
static func _selections_reunies(entries: Array, oldest_first: bool) -> Array:
	var membres: Array = []
	var rang := -1
	for index in entries.size():
		var entry: Dictionary = entries[index]
		if entry.messages.is_empty() or not entry.messages.all(func(message: Dictionary): return message.has("international_event")): continue
		membres.append_array(entry.messages)
		if rang < 0 or oldest_first: rang = index
	if membres.size() < 2: return entries
	var result: Array = []
	for index in entries.size():
		var entry: Dictionary = entries[index]
		if index == rang: result.append({"section":entry.section, "key":CLE_SELECTIONS, "messages":membres, "single":false, "selections":true})
		elif not entry.messages.all(func(message: Dictionary): return message.has("international_event")): result.append(entry)
	return result

static func _same(app: Control, a: Dictionary, b: Dictionary) -> bool:
	if Reading.status(a, app.model).key == "todo" or Reading.status(b, app.model).key == "todo": return false
	return _sender(app, a) == _sender(app, b) and str(a.get("subject", _subject(str(a.text)))) == str(b.get("subject", _subject(str(b.text))))

## Identifiants représentés par une ligne (elle-même, ou tous les courriers réunis sous « ×N »).
static func members(message: Dictionary) -> Array:
	return message.get("members", [str(message.get("id", ""))])

static func _any_unread(marks: Dictionary, message: Dictionary) -> bool:
	return members(message).any(func(id: String): return not marks.get(id, {}).get("read", false))

## Ordre d'affichage du dossier « Tous » (messages non archivés), une entrée par ligne de la liste : celui de la liste
## et de `next_unread` (bouton « Courrier suivant non lu »).
static func display_order(app: Control) -> Array:
	var state := _state(app)
	var view := {"marks":state.marks, "oldest_first":state.oldest_first}
	var visible := _messages(app).filter(func(message: Dictionary): return not state.marks.get(message.id, {}).get("archived", false))
	if state.oldest_first: visible.reverse()
	var order := _display_order(app, visible, view)
	var result: Array = []
	for entry: Dictionary in _entries(app, order.items, int(order.pinned), state.oldest_first): result.append_array(entry.messages)
	return result

## Une lettre ouverte depuis le Bureau reste accessible malgré les filtres et les fils repliés.
static func open_message(app: Control, id: String) -> void:
	var state := _state(app)
	for message: Dictionary in _messages(app):
		if message.id != id: continue
		state.recherche = ""
		if not _visible(message, state): state.folder = 3 if state.marks.get(id, {}).get("archived", false) else 0
		if Reading.status(message, app.model).key == "info": state.activity_filter = "all"
		state.expanded_threads[Reading.thread_key(message)] = true
		break
	# Lettre partie au bout de deux semaines : la Réception s'ouvre sur son courrier, sans filtre.
	if not _messages(app).any(func(message: Dictionary): return message.id == id):
		state.folder = 0
		state.activity_filter = "all"
		state.recherche = ""
	state.selected = id
	Matin.fermer(state)
	app._navigate("Réception")

## Prochain message non lu, dans l'ordre d'affichage de la boîte (priorités en tête, jours, fils, lignes « ×N »).
## Dictionnaire vide s'il n'en reste aucun. Sert au bouton « Non lu suivant » ; Continuer et Espace prennent le plus
## ancien (ui/regle_courrier.gd).
static func next_unread(app: Control, skip_id: String = "") -> Dictionary:
	var marks: Dictionary = _state(app).marks
	for message: Dictionary in display_order(app):
		if str(message.get("id", "")) == skip_id: continue
		if _any_unread(marks, message): return message
	return {}

## Ouvre le prochain message non lu : même effet qu'un clic sur sa ligne (sélection, marqué lu), dossier et filtres remis à « Tous ».
static func open_next_unread(app: Control, skip_id: String = "") -> bool:
	var message := next_unread(app, skip_id)
	if message.is_empty(): return false
	ouvrir_non_lu(app, message)
	return true

## Ouvre `message` en Réception : sélection, marqué lu, dossier et filtres remis à « Tous ». Une lettre de routine ouvre la page
## « courrier du matin » : toute la routine du même jour, lue d'un coup (reception_matin.gd).
static func ouvrir_non_lu(app: Control, message: Dictionary) -> void:
	var state := _state(app)
	var page := Matin.page_de(app, message)
	state.folder = 0
	state.recherche = ""
	state.activity_filter = "all"
	state.selected = message.id
	state.press_opened = message.id if message.has("press_invitation") else ""
	state.expanded_threads[Reading.thread_key(message)] = true
	if message.has("international_event"): state.expanded_threads[CLE_SELECTIONS] = true
	state.scroll = 0
	_mark_members(state, message, "read", true)
	Matin.fermer(state)
	if not page.is_empty():
		Matin.ouvrir(state, page, str(message.id))
		for lettre: Dictionary in page: _mark_members(state, lettre, "read", true)
	if app.route == "Réception": app._render()
	else: app._navigate("Réception")

## Vue « À faire » : courrier qui suit `id` dans la file affichée (au bout de la file : le premier restant) ; {} s'il n'en
## reste aucun. À lire AVANT d'envoyer la réponse, tant que `id` est encore dans la file.
static func suivant_a_faire(app: Control, id: String) -> Dictionary:
	var state := _state(app)
	var visible := _messages(app).filter(func(message: Dictionary): return _visible(message, state) and Reading.status(message, app.model).key == "todo")
	if state.oldest_first: visible.reverse()
	var order := _display_order(app, visible, state)
	var file: Array = []
	for entry: Dictionary in _entries(app, order.items, int(order.pinned), state.oldest_first): file.append_array(entry.messages)
	var rang := file.find_custom(func(message: Dictionary): return message.id == id)
	for message: Dictionary in file.slice(rang + 1) + file.slice(0, maxi(rang, 0)):
		if message.id != id: return message
	return {}

## Courriers d'information non lus parmi `messages` : jamais une décision (« À faire », « En attente »),
## ni une priorité (invitation de presse ou avis de calendrier en attente, courrier de sélection).
static func markable_read(app: Control, messages: Array) -> Array[Dictionary]:
	var marks: Dictionary = _state(app).marks
	var priority := _priority_ids(app.model)
	var result: Array[Dictionary] = []
	for message: Dictionary in messages:
		if marks.get(message.id, {}).get("read", false) or message.id in priority: continue
		if message.get("press_invitation", {}).get("status") == "pending" or message.get("calendar_notice", {}).get("status") == "pending": continue
		if Reading.status(message, app.model).key == "info": result.append(message)
	return result

## État d'interface de session (mêmes marques que l'ouverture d'un courrier) : aucune commande moteur.
static func mark_all_read(app: Control, messages: Array) -> int:
	var marks: Dictionary = _state(app).marks
	var targets := markable_read(app, messages)
	for message: Dictionary in targets:
		var mark: Dictionary = marks.get(message.id, {})
		mark.read = true
		marks[message.id] = mark
	return targets.size()

static func _tasks(app: Control) -> Array:
	var tasks := []
	if app.Immersive.Selections.nation_only(app.model): return tasks
	if not app.model.get("selection", {}).get("valid", false): tasks.append(["Compléter la feuille de match", "Composition"])
	if not app.model.get("meta", {}).get("trained", false): tasks.append(["Organiser la charge de la semaine", "Entraînement"])
	var contracts := P.contracts_ending(app.model)
	if not contracts.is_empty(): tasks.append(["Examiner %s" % P.plural(contracts.size(), "fin de contrat", "fins de contrat"), "Effectif"])
	if P.group(app.model).injured > 0: tasks.append(["Voir les indisponibilités", "Effectif"])
	var reports: Array = app.model.get("decisions", {}).get("recruitment", {}).get("reports", [])
	if not reports.is_empty(): tasks.append(["Lire %s" % P.plural(reports.size(), "rapport", "rapports"), "Recrutement"])
	return tasks

static func heading(row: Control, app: Control) -> Label:
	# Tirage au sort ouvert depuis son courrier (sous-page de la Réception) : son propre en-tête.
	var Tirage: Script = load("res://ui/immersive08/tirage_ceremonie.gd")
	if not Tirage.ouverte(app).is_empty(): return Tirage.heading(row, app)
	# Même hiérarchie que les autres pages (Bureau, Effectif) : surtitre, grand titre, puis l'état de la boîte.
	# Maquette : « RÉCEPTION. » en capitales italiques, compteurs sur la même ligne, « ! N urgent » en rouge ; pas de surtitre.
	var title := D.text(row,-1,58,"RÉCEPTION.",50,C.IVORY,800,520)
	title.add_theme_font_override("font", C.Charte.TITRE_FICHE)
	title.name = "InboxPageTitle"
	var messages := _messages(app)
	var counts := Reading.counts(messages,app.model)
	var x := C.Charte.TITRE_FICHE.get_string_size("RÉCEPTION.", HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(50)).x / C.density + 26.0
	# Non lus et « à traiter » sont comptés sur leurs onglets : ici, le volume de la semaine et les urgences.
	var today := _unix(_today(app))
	var week := messages.filter(func(message: Dictionary) -> bool:
		var day := _day(message)
		return not day.is_empty() and today - _unix(day) <= 7 * 86400 and today - _unix(day) >= 0).size()
	var line := "%d cette semaine" % week
	D.text(row,x,56,line,19,C.MUTED,500,560).name = "InboxPageCounts"
	if counts.urgent > 0:
		var after := x + C.font(500).get_string_size(line + " · ", HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(19)).x / C.density + 8.0
		D.text(row,after,56,"! %d urgent%s" % [counts.urgent, "" if counts.urgent == 1 else "s"],19,C.Charte.PERTE,700,260).name = "InboxPageUrgent"
	# En haut à droite : « Tout lu » (agit sur les courriers d'information).
	var pending := markable_read(app, messages).size()
	var bandeau := C.h(10)
	bandeau.name = "InboxPageVolume"
	var all_read := C.button("Tout lu ✓" if pending > 0 else "Tout est lu", func():
		mark_all_read(app, _messages(app))
		_redraw(app, "InboxMarkAllRead"), false, app.accent)
	all_read.name = "InboxMarkAllRead"
	C.style_bouton_lien(all_read, 19)
	all_read.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	all_read.disabled = pending == 0
	bandeau.add_child(all_read)
	Pastilles.poser_a_droite(row, bandeau, PAGE.x - 24, 50)
	return title

static func build(app: Control) -> Control:
	var Tirage: Script = load("res://ui/immersive08/tirage_ceremonie.gd")
	if not Tirage.ouverte(app).is_empty(): return Tirage.build(app)
	return _au_plancher(func() -> Control: return _construire(app))

## Textes de la Réception à 12 px RÉELS au moins : le gabarit est un peu réduit par la coque en petite fenêtre
## (shell.gd), le plancher de police est relevé d'autant le temps de la construction.
static func _au_plancher(construire: Callable) -> Variant:
	var avant := C.plancher
	C.plancher = maxi(avant, Outils._coque_floor)
	var resultat: Variant = construire.call()
	C.plancher = avant
	return resultat

static func _construire(app: Control) -> Control:
	var page := Control.new()
	page.name = "ImmersiveInbox"
	var state := _state(app)
	var height := _height(state)
	page.custom_minimum_size = Vector2(PAGE.x, height)*C.density
	C.fill(page,true)
	var messages := _messages(app)
	var marks: Dictionary = state.marks
	var active := messages.map(func(message: Dictionary): return message.id)
	for id in marks.keys():
		if id not in active: marks.erase(id)
	var selected: Array = messages.filter(func(message: Dictionary): return message.id == state.selected and _visible(message, state))
	if state.activity_filter == "todo" and not selected.is_empty() and Reading.status(selected[0], app.model).key == "info":
		state.activity_filter = "all" # Un courrier choisi reste visible après une mise à jour du modèle.
	var vue := _vue(app, state, messages)
	var visible: Array = vue.visible
	if not visible.any(func(message: Dictionary): return message.id == state.selected):
		var ordinary := visible.filter(func(message: Dictionary): return not message.has("press_invitation"))
		state.selected = "" if ordinary.is_empty() else ordinary[0].id
	var current: Dictionary = {}
	for message: Dictionary in visible:
		if message.id == state.selected: current=message; break
	var list := _surface(page,Rect2(0,0,LIST_WIDTH,height),"InboxMessages")
	var top := Filtres.barre(list, app, state, messages.filter(func(item: Dictionary): return not marks.get(item.id, {}).get("archived", false)))
	Liste._list(list,app,state,visible,vue.entries,top,height-top)
	# Deux colonnes seulement (1/3, 2/3) : les joueurs, clubs et rencontres cités sont des liens dans la lettre et sous
	# elle (mini-fiche au survol d'un joueur).
	_w = DETAIL_WIDTH
	var lecture := _surface(page,Rect2(LIST_WIDTH+GAP,0,_w,height),"InboxDetail")
	if not current.is_empty() and Matin.ouverte(state): Matin.detail(lecture,app,state,messages,height)
	else: Lettre._detail(lecture,app,state,current,height)
	if state.get("return_focus", false):
		state.return_focus = false
		_restore_reading.call_deferred(page, state)
	_fit.call_deferred(app, page)
	# Lu, favori, archivé : gardés pour le prochain lancement (fichier à part, jamais dans la sauvegarde).
	Memoire.enregistrer(app, messages)
	return page

## Courriers de la vue ouverte (onglet et recherche), dans l'ordre de la liste, et leurs lignes.
static func _vue(app: Control, state: Dictionary, messages: Array) -> Dictionary:
	var retenus := messages.filter(func(message: Dictionary):
		return _visible(message, state) and (state.activity_filter == "all" or Reading.status(message, app.model).key != "info") and Filtres.trouve(app, state, message))
	if state.oldest_first: retenus.reverse()
	var order := _display_order(app, retenus, state)
	var entries := _entries(app, order.items, int(order.pinned), state.oldest_first, str(state.selected))
	var visible: Array = []
	for entry: Dictionary in entries: visible.append_array(entry.messages)
	return {"visible":visible, "entries":entries}

## Recherche en cours de frappe : seule la liste est refaite, le champ garde le focus et le mail ouvert ne bouge pas.
static func _refaire_liste(app: Control) -> void:
	var card := app.root_content.find_child("InboxMessages", true, false) as Panel
	if card == null: return
	var ancien := card.get_node_or_null("InboxMessageScroll") as ScrollContainer
	if ancien == null: return
	var haut := ancien.position.y / C.density
	card.remove_child(ancien)
	ancien.queue_free()
	var vide := card.get_node_or_null("InboxAucunMessage")
	if vide != null:
		card.remove_child(vide)
		vide.queue_free()
	var state := _state(app)
	var vue := _vue(app, state, _messages(app))
	_au_plancher(func(): Liste._list(card, app, state, vue.visible, vue.entries, haut, card.size.y / C.density - haut))

## Fond d'une colonne (palette du jeu) : liste et mail sur le vert sombre, panneau « Concerné » un ton plus bas.
static func _surface(parent: Control, area: Rect2, id: String, darker: bool = false) -> Panel:
	var card := Panel.new()
	card.name = id
	card.add_theme_stylebox_override("panel", C.Charte.ombrer_droit(C.box(C.BG if darker else C.PANEL, Color(C.LINE,.55), 0, 0)))
	parent.add_child(card)
	D.place(card, area)
	card.clip_contents = true
	C.Charte.ombre_derriere(card) # le panneau rogne son contenu : l'ombre passe à un calque frère
	return card

## Hauteur d'une rangée de boutons : gabarit approuvé, sans descendre sous la hauteur minimale réelle d'un bouton
## (police plancher de 12 px) quand la fenêtre est petite.
static func _h(base: float) -> float:
	return maxf(base, 32.0 / C.density)

## Marque (lu, favori, archivé) tous les courriers représentés par une ligne.
static func _mark_members(state: Dictionary, message: Dictionary, key: String, value: bool) -> void:
	for id: String in members(message):
		var mark: Dictionary = state.marks.get(id, {})
		mark[key] = value
		if key == "archived": mark.read = true
		state.marks[id] = mark

## Date du prochain match quand le courrier parle de son adversaire et l'a précédé, "" sinon.
static func _match_vise(app: Control, mail: Dictionary) -> String:
	if mail.get("club") == null: return ""
	var prochain := MatchProchain.prochain_match(app.model)
	var date := str(prochain.get("date", "")).left(10)
	if date.length() < 10 or str(mail.date).left(10) > date: return ""
	for cote: String in ["home", "away"]:
		var club: Variant = prochain.get(cote)
		if club is Dictionary and str(club.get("id", "")) == str(mail.club) and str(mail.club) != str(app.model.get("club", {}).get("id", "")): return date
	return ""

## Échéance d'un courrier qui attend une action ("" sinon) : forme courte pour la liste, longue pour le panneau.
static func _deadline(app: Control, message: Dictionary, long: bool = false) -> String:
	var today := _today(app)
	var mail: Dictionary = message.get("club_mail", {})
	if bool(mail.get("facultative", false)): return ""  # Réponse facultative : ni « À faire » ni date butoir.
	# Décision à prendre le jour même (ui/regle_courrier.gd) : courrier du club qui l'exige, changement de date.
	if RegleCourrier.exige_decision(app.model, mail) or (RegleCourrier.active() and message.get("calendar_notice", {}).get("status") == "pending"):
		return "aujourd'hui"
	if not mail.is_empty() and ClubMail.awaiting(app.model, mail) and str(mail.get("categorie", "")) != "meteo" and str(mail.get("date", "")).length() >= 10:
		var limit := _shift(str(mail.date).left(10), DELAI_REPONSE)
		# Courrier sur un match (arbitre, plan adverse, joueur gêné) : la réponse ne sert qu'avant ce match.
		var match_vise := _match_vise(app, mail)
		if not match_vise.is_empty() and match_vise <= limit: return "avant le match du %s" % _short_date(match_vise, today, false)
		return "avant le %s" % _short_date(limit, today, false)
	var notice: Dictionary = message.get("calendar_notice", {})
	if notice.get("status") == "pending" and str(notice.get("toDate", "")).length() >= 10:
		return ("avant la rencontre du %s" if long else "avant le %s") % _short_date(str(notice.toDate), today, false)
	var reading := Reading.status(message, app.model)
	if reading.key == "todo" and message.has("press_invitation") and reading.urgent:
		return "Rendez-vous obligatoire : à tenir avant de continuer." if long else "avant de continuer"
	if reading.key == "todo" and message.has("international_event") and reading.urgent:
		return "jour de match"
	return ""

static func _height(state: Dictionary) -> float:
	return clampf(float(state.get("page_height", PAGE.y)), MIN_HEIGHT, PAGE.y)

## La boîte tient dans la hauteur visible de l'espace de travail : liste et pied du mail sans défilement de page.
## Une seule reconstruction quand la hauteur disponible change (taille de fenêtre, bandeau au-dessus de la boîte).
static func _fit(app: Control, page: Control) -> void:
	if is_instance_valid(page) and page.is_inside_tree():
		# Le nœud peut quitter l'arbre pendant la première attente (écran reconstruit) : l'arbre est gardé, pas relu.
		var tree := page.get_tree()
		await tree.process_frame
		if not is_instance_valid(page) or not page.is_inside_tree(): return
		await tree.process_frame
	if not is_instance_valid(page) or not page.is_inside_tree() or app.route != "Réception": return
	var workspace := app.body_scroll as Control
	if not is_instance_valid(workspace): return
	var available := (workspace.get_global_rect().end.y - page.get_global_rect().position.y - C.px(6)) / C.density
	var state := _state(app)
	var target := clampf(available, MIN_HEIGHT, PAGE.y)
	if absf(target - _height(state)) <= 4.0: return
	state.page_height = target
	app._render()

static func _visible(message: Dictionary, state: Dictionary) -> bool:
	var mark: Dictionary = state.marks.get(message.id, {})
	var archived: bool = mark.get("archived", false)
	if state.folder == 3: return archived
	if archived: return false
	if state.folder == 1: return not mark.get("read",false) or state.get("garder_non_lus", {}).has(message.id)
	return true

## Nombre de messages rangés dans les archives.
static func messages_archived(app: Control) -> int:
	var marks: Dictionary = _state(app).marks
	return _messages(app).filter(func(message: Dictionary): return marks.get(message.id, {}).get("archived", false)).size()

static func _open_related(app: Control, message: Dictionary, action: Callable) -> void:
	if message.is_empty():
		action.call()
		return
	var state := _state(app)
	state.selected = message.id
	state.expanded_threads[Reading.thread_key(message)] = true
	var scroll := app.root_content.find_child("InboxMessageScroll", true, false) as ScrollContainer
	if scroll != null: state.scroll = scroll.scroll_vertical
	state.return_focus = true
	action.call()

static func _restore_reading(page: Control, state: Dictionary) -> void:
	if not is_instance_valid(page) or not page.is_inside_tree(): return
	for row in page.find_children("*", "Button", true, false):
		if row.get_meta("message_id", "") == state.selected:
			row.grab_focus()
			var scroll := page.find_child("InboxMessageScroll", true, false) as ScrollContainer
			if scroll != null: scroll.set_deferred("scroll_vertical", int(state.scroll))
			return

## Rendez-vous obligatoire du club en cours (conférence de presse d'arrivée…), vide sinon.
static func _blocking(app: Control) -> Dictionary:
	return app.contextual_director.blocking_meeting() if is_instance_valid(app.contextual_director) else {}

## Service expéditeur (clé de SERVICE_ICONS) : presse, sélections, calendrier, invitation ou catégorie du courrier.
static func _service(message: Dictionary) -> String:
	if message.has("press_invitation") or str(message.get("club_mail", {}).get("categorie", "")) == "presse": return "Presse"
	if message.has("international_event"): return "Sélections"
	if message.has("calendar_notice"): return "Calendrier"
	if message.has("scene_invitation"): return "Invitation"
	return str(message.get("category", "Club"))

## Joueur identifié qui signe le courrier (son nom est l'expéditeur) ; vide sinon.
static func _sender_player(app: Control, message: Dictionary) -> Dictionary:
	var mail: Dictionary = message.get("club_mail", {})
	if mail.is_empty() or not mail.get("joueur") is String or str(mail.joueur).is_empty(): return {}
	for player: Dictionary in app.model.get("squad", []):
		if str(player.get("id", "")) == str(mail.joueur):
			return player if not str(player.get("name", "")).is_empty() and str(mail.get("expediteur", "")).contains(str(player.name)) else {}
	return {}

## Agent nommé qui signe un courrier « Un agent de joueurs » (moteur : club_mail.agent) ; vide sinon.
static func _mail_agent(app: Control, message: Dictionary) -> Dictionary:
	var mail: Variant = message.get("club_mail")
	if not mail is Dictionary or str(mail.get("agent", "")).is_empty(): return {}
	return AgentJoueur.agent(app, str(mail.agent))

## Toile de la Réception (ImmersiveInbox) qui porte la petite fenêtre de l'agent.
static func _inbox_page(noeud: Node) -> Control:
	var n := noeud
	while n != null and str(n.name) != "ImmersiveInbox": n = n.get_parent()
	return (n if n != null else noeud) as Control

## Expéditeur du courrier, pour la liste et l'en-tête du mail ouvert.
static func _sender(app: Control, message: Dictionary) -> String:
	if message.has("club_mail"): return str(message.club_mail.get("expediteur", SENDERS.Club))
	if message.has("scene_invitation"): return SENDERS.Club
	if message.has("press_invitation"): return "Service de presse"
	if message.has("international_event"): return "Sélections" if not app.Immersive.Selections.nation_only(app.model) else "Fédération"
	if message.has("calendar_notice"): return "Calendrier des compétitions"
	return SENDERS.get(message.get("category","Club"), SENDERS.Club)

## Date de réception connue (courrier du club, sélections, presse) ; vide pour les anciens messages du moteur.
static func _date(message: Dictionary) -> String:
	if message.has("club_mail"): return P.fixture_date({"date":message.club_mail.get("date")})
	if message.has("international_event"): return P.fixture_date({"date":message.international_event.get("date")})
	var context: Dictionary = message.get("press_invitation",{}).get("context",{})
	if context.has_all(["season","week"]): return "Sem. %d" % (int(context.week)+1)
	return ""

static func _row_id(message: Dictionary) -> String:
	if message.has("club_mail"): return "InboxClubMail_" + str(message.id).replace("-", "_")
	if message.has("scene_invitation"): return "InboxSceneInvitation_" + str(message.scene_invitation.id).replace("-", "_").replace(":", "_")
	if message.get("press_invitation", {}).get("status") == "pending": return "InboxPressInvitation"
	if message.has("press_invitation"): return "InboxPressMessage_" + str(message.position)
	return "InboxMessage_" + str(message.position)

## Joueurs et clubs cités dans un texte, prêts à devenir des liens : [{start, end, kind, id}], sans chevauchement,
## triés dans l'ordre du texte. Seules les entités qui ont un écran de destination sont rendues (jamais de lien mort).
static func entities(app: Control, text: String) -> Array:
	return Lettre.entities(app, text)

## Texte du courrier en BBCode : chaque entité citée devient un lien « kind:id » (couleur or-encre, soulignée).
static func linked_text(text: String, found: Array) -> String:
	return Lettre.linked_text(text, found)

## Largeur de la colonne de lecture du mail (≈ 700 px de la maquette, jamais plus large que le mail).
static func _reading_width() -> float:
	return minf(_w - 2 * PAD, READING_MAX)

## Colonnes du tableau de l'infirmerie [titre, part de la largeur] ; « BLESSURE » est la plus large (noms longs).
## Hauteur maximale (px de mise en page) des lignes du tableau avant défilement sous l'en-tête figé.
const INFIRMARY_MAX_ROWS := 460.0

## Tableau de l'infirmerie (données réelles de la partie) : joueurs blessés et en reprise, retour estimé et statut
## pour la prochaine rencontre (forfait rouge, apte vert, risque doré).
static func infirmary_rows(model: Dictionary) -> Array[Dictionary]:
	return Coupure.infirmary_rows(model)

## Nombre de lignes d'un texte à retour à la ligne (police et taille du jeu, largeur en unités de mise en page).
static func wrapped_lines(text: String, font_size: int, width: float, font: Font = C.BODY) -> int:
	var pixels := maxi(C.plancher, C.px(font_size))
	var flags := TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE | TextServer.BREAK_MANDATORY
	var size := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, maxf(1.0, C.px(width)), pixels, -1, flags)
	return maxi(1, roundi(size.y / maxf(1.0, font.get_height(pixels))))

## Actions du mail, en bas, sur une rangée (au-dessus du rappel Espace).
## Libellé du bouton d'une invitation du club : « Ouvrir l’entretien » pour un entretien (staff, joueur),
## « Ouvrir l’invitation » pour les autres moments au club. Casse normale, style « action » du jeu.
## Nom de la personne d'un entretien proposé (joueur ou membre du staff) ; "" pour une réunion du groupe ou une personne partie.
static func _nom_invite(model: Dictionary, scene: Dictionary) -> String:
	if not str(scene.get("kind", "")) in ["private_player", "private_staff"]: return ""
	var skin = load("res://ui/contextual/skin.gd")
	var personne: Dictionary = skin.person(model, scene.get("participantId"))
	if personne.is_empty() and scene.has("participantSourceId"): personne = skin.person(model, scene.participantSourceId)
	return str(personne.get("name", "")).strip_edges()

static func scene_invitation_caption(scene: Dictionary) -> String:
	var title := str(scene.get("title", "")).to_lower()
	return "Ouvrir l’entretien" if title.contains("entretien") else "Ouvrir l’invitation"

static func _subject(message: String) -> String:
	var colon := message.find(":")
	if colon >= 8 and colon <= 63: return message.left(colon).strip_edges()
	var period := message.find(". ")
	if period > 0 and period <= 72: return message.left(period).strip_edges()
	# Une longue première phrase s'arrête à sa virgule plutôt qu'au milieu d'une tournure (« avec une… »).
	var comma := message.rfind(", ", 72)
	if comma >= 30: return message.left(comma).strip_edges()
	var words := D.words(message,70,1)
	return words[0]+("…" if words[0]!=message else "") if not words.is_empty() else "Message du club"

static func _icon(parent: Control, id: String, rectangle: Rect2, color: Color) -> void:
	var icon := C.icon(id, int(rectangle.size.x), color)
	parent.add_child(icon)
	D.place(icon,rectangle)

static func _metric(parent: Control, rectangle: Rect2, icon: String, value: String, color: Color) -> void:
	var tile := D.rect(parent,rectangle,Color(color,.10),6,Color(color,.6))
	_icon(tile,icon,Rect2(15,11,22,22),color)
	D.text(tile,47,29,value,20,C.IVORY,700,rectangle.size.x-94)

static func _redraw(app: Control, focus: String) -> void:
	var state := _state(app)
	var scroll: ScrollContainer = app.root_content.find_child("InboxMessageScroll",true,false)
	if is_instance_valid(scroll) and not focus.begins_with("InboxFolder") and not focus.begins_with("InboxActivity") and not focus.begins_with("InboxRecherche"):
		state.scroll = scroll.scroll_vertical
	app._render()
	var action: Control = app.root_content.find_child(focus,true,false)
	if action == null: action=app.root_content.find_child("InboxFolder"+str(state.folder),true,false)
	if action != null: _focus.call_deferred(action)

static func _focus(action: Control) -> void:
	if is_instance_valid(action) and action.is_inside_tree(): action.grab_focus()

## Portrait de l'expéditeur d'un courrier (banque d'images, par fonction) ; sinon le staff habituel.
static func portrait_expediteur(expediteur: String) -> String:
	var f := U.fold(expediteur)
	var id := ""
	for paire: Array in [[["president"], "staff-president"], [["directeur sportif", "direction sportive"], "staff-directeur-sportif"],
			[["secretariat", "secretaire"], "staff-secretaire-general"], [["medecin", "medical", "infirmerie"], "staff-medecin"],
			[["kine"], "staff-kine"], [["preparat", "physique"], "staff-prepa-physique"], [["analys", "video"], "staff-analyste"],
			[["recrut", "cellule de recrutement"], "staff-recruteur"], [["adjoint", "entraineur", "staff"], "staff-adjoint"],
			[["quotidien", "journal", "presse", "redaction"], "presse-journaliste"], [["television", "tele", "consultant"], "presse-consultant-tv"],
			[["supporter", "abonne", "tribune"], "supporter-ancien"], [["agent"], "agent-joueur"], [["sponsor", "partenaire"], "sponsor-dirigeant"],
			[["arbitr", "ligue", "federation", "commission"], "arbitre"]]:
		for mot: String in paire[0]:
			if id.is_empty() and mot in f: id = paire[1]
	return id if not id.is_empty() and BanqueImages.texture(id) != null else "mail-staff"

## Nom du club d'une invitation de presse, lu dans les classements.
static func _club_name(app: Control, id: Variant) -> String:
	for division: Dictionary in app.model.get("leagues", []):
		for row: Dictionary in division.get("rows", []):
			if int(row.id) == int(id): return GameSkin.club_name(row)
	return "Club %s" % id
