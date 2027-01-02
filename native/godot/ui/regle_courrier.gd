extends RefCounted
## Règle du courrier (demande de Léo du 10/12/2026) : aucun passage au jour suivant avec du courrier non lu, ni avec un
## courrier qui exige une décision. Continuer (Espace) ouvre le plus ancien non lu, un par appui, sans avancer le temps ;
## (la routine du jour s'ouvre et se lit en une page : ui/immersive08/reception_matin.gd, 30/12/2026) ;
## les décisions bloquent comme les autres actions obligatoires (ui/action_obligatoire.gd, type « courrier »), et
## « Continuer » s'arrête au jour où un courrier arrive (native/engine/continuer.cjs, réglage d'arrêt `courrier`).
##
## Courrier arrivé avant la mise en place de la règle dans une carrière en cours (reception_memoire.gd, `regle`) : jamais
## bloquant, une ancienne sauvegarde ne se retrouve pas devant des dizaines de lettres à ouvrir.
##
## CD_HARNAIS_COURRIER_LU=1 : suites écrites avant la règle (le courrier y est tenu pour lu et tranché), posé par la CI
## (ci/suite-tmp.sh) ; les suites de la règle y reçoivent 0.
const HARNAIS := "CD_HARNAIS_COURRIER_LU"
const META_DEPUIS := "regle_courrier_depuis"
## Courrier d'information qui ne retient jamais « Continuer » (demande de Léo, 14/12/2026 : lettre de départ d'un joueur suivi).
## Lettres d'arrivée dans un club (02/01/2027) : seules celles du premier jour et la promesse au président le retiennent.
const NON_BLOQUANTS := ["depart_suivi", "arrivee_vestiaire", "arrivee_accueil", "arrivee_visite",
	"arrivee_contrats", "arrivee_sante", "arrivee_centre", "arrivee_saison", "arrivee_legende", "arrivee_bilan"]
## Lettres du conseil au manager : retiennent « Continuer » dans tous les rythmes (native/engine/continuer-arrets.json, `toujoursVus`).
const TOUJOURS_VUS := ["renvoi_avertissement", "renvoi_mi_saison", "renvoi_zone", "renvoi_ultimatum", "renvoi_remontee", "renvoi_conseil", "renvoi_saison", "renvoi_fin_saison"]

static func active() -> bool:
	return OS.get_environment(HARNAIS) != "1"

## Rythme d'avancée des préférences (« express », « equilibre », « complet ») ; « equilibre » sans préférences.
static func rythme(app: Control) -> String:
	var preferences: Variant = app.get("user_preferences") if is_instance_valid(app) else null
	var valeur := "equilibre"
	if preferences != null and preferences.get("data") is Dictionary: valeur = str(preferences.data.get("continue_rythme", "equilibre"))
	return valeur if valeur in ["express", "complet"] else "equilibre"

## Courriers non lus qui retiennent le temps, le plus ancien d'abord ([] en match, hors carrière ou sous le harnais).
static func non_lus(app: Control) -> Array:
	if not active() or not is_instance_valid(app) or app.model.is_empty(): return []
	if not app.has_method("_has_career") or not app._has_career() or not app._live().is_empty(): return []
	var reception: Variant = load("res://ui/immersive08/reception_canvas.gd")
	var depuis: String = load("res://ui/immersive08/reception_memoire.gd").debut_regle(app)
	var marks: Dictionary = reception._state(app).marks
	var express := rythme(app) == "express"
	var Enveloppe: Script = load("res://ui/immersive08/reception_enveloppe.gd")
	var result: Array = reception.display_order(app).filter(func(message: Dictionary):
		var jour: String = reception._day(message)
		if jour.length() < 10 or jour < depuis: return false
		# Lettre de l'ancien coach : reçue le premier jour, elle retient jusqu'à l'ouverture de l'enveloppe ; l'ancienne version, jamais.
		if Enveloppe.est(message.get("club_mail")):
			return message.club_mail.get("arrivee") is Dictionary and message.club_mail.arrivee.get("blocs") is Array and not express and (reception._any_unread(marks, message) or (Enveloppe.anime(app) and Enveloppe.attend(app, message.club_mail)))
		if not reception._any_unread(marks, message): return false
		if str(message.get("club_mail", {}).get("type", "")) in NON_BLOQUANTS: return false
		# Express : un courrier sans décision à prendre arrive en Réception sans retenir « Continuer ».
		if str(message.get("club_mail", {}).get("type", "")) in TOUJOURS_VUS: return true
		return not express or exige_decision(app.model, message.get("club_mail", {})) or message.get("calendar_notice", {}).get("status") == "pending")
	# Premier jour dans un club : le mot du président, puis la lettre de l'ancien coach, avant le reste du jour.
	var accueil := func(m: Dictionary) -> int: return [Enveloppe.TYPE, "arrivee_club"].find(str(m.get("club_mail", {}).get("type", "")))
	result.sort_custom(func(a: Dictionary, b: Dictionary):
		var rang_a: int = accueil.call(a)
		var rang_b: int = accueil.call(b)
		if rang_a != rang_b and reception._day(a) == reception._day(b): return rang_a > rang_b
		return reception._plus_recent(b, a))
	return result

static func compte(app: Control) -> int:
	return non_lus(app).size()

## Ouvre le plus ancien courrier non lu. Faux quand tout est lu.
static func ouvrir_plus_ancien(app: Control) -> bool:
	var attente := non_lus(app)
	if attente.is_empty(): return false
	# L'enveloppe attendue est déjà à l'écran : la décacheter est la seule chose à faire.
	var enveloppe: Control = load("res://ui/immersive08/reception_enveloppe.gd").a_l_ecran(app)
	if enveloppe != null and enveloppe.etat == enveloppe.FERMEE and str(enveloppe.mail.get("id", "")) == str(attente[0].get("club_mail", {}).get("id", "-")):
		enveloppe.ouvrir()
		return true
	load("res://ui/immersive08/reception_canvas.gd").ouvrir_non_lu(app, attente[0])
	return true

## Courrier du club qui exige une décision le jour même : le moteur attend une réponse (`arret`, nature « action ») et
## au moins une est possible. Le dernier jour des transferts a sa propre règle ; le bulletin météo n'attend rien.
static func exige_decision(model: Dictionary, mail: Dictionary) -> bool:
	if not active() or not bool(mail.get("arret", false)) or str(mail.get("categorie", "")) == "meteo": return false
	if str(mail.get("type", "")) == "transferts_dernier_jour": return false
	if not load("res://ui/club_mail.gd").awaiting(model, mail): return false
	return (mail.get("reponses", []) as Array).any(func(r: Variant): return r is Dictionary and bool(r.get("disponible", true)))

## Identifiants des courriers à trancher (courrier du club, changements de date), le plus ancien d'abord.
static func decisions(model: Dictionary) -> Array:
	if not active(): return []
	# Sans club : seules les lettres adressées au manager (poste proposé par un club) se tranchent.
	var seul: bool = load("res://ui/immersive08/shell.gd").Selections.nation_only(model)
	var result: Array = []
	var avis: Variant = model.get("calendarMail")
	if avis is Array and not seul:
		for notice: Variant in avis:
			if notice is Dictionary and str(notice.get("status", "")) == "pending": result.append(str(notice.get("id", "")))
	var club: Array = []
	for mail: Variant in load("res://ui/club_mail.gd").mails(model):
		if mail is Dictionary and exige_decision(model, mail) and (not seul or load("res://ui/club_mail.gd").au_manager(mail)): club.append(mail)
	club.sort_custom(func(a: Dictionary, b: Dictionary): return [str(a.get("date", "")), str(a.get("id", "")).length(), str(a.get("id", ""))] < [str(b.get("date", "")), str(b.get("id", "")).length(), str(b.get("id", ""))])
	for mail: Dictionary in club: result.append(str(mail.get("id", "")))
	return result
