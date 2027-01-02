extends RefCounted
## Mémoire de la Réception entre deux lancements (demande de Léo du 05/12/2026 : un courrier lu ne redevient pas non
## lu au redémarrage). Fichier à part, `reception-marques.json` dans le dossier du profil : la sauvegarde de la
## carrière et le rejeu n'en dépendent pas. Absent, illisible ou abîmé : la Réception repart sans marques.
##
## - Une carrière = sa graine de création et son mode ; une nouvelle carrière repart de zéro, même avec la même graine.
## - Une marque vise le contenu d'un courrier (objet, texte, date ou rendez-vous), jamais son numéro : après une
##   sauvegarde plus ancienne rechargée, les marques des jours qui n'ont pas encore eu lieu sont oubliées.
## - Courriers sans date (actualités, invitations) : ils prennent le jour où ils sont apparus ; ceux déjà là à la
##   création de la mémoire restent sans jour (en bas de la liste).
const FICHIER := "reception-marques.json"
const ABIME := "reception-marques.abime.json"
const VERSION := 1
const META := "reception_memoire"
## Au-delà de deux ans de calendrier, une marque ne vise plus aucun courrier affiché.
const DUREE_JOURS := 730

## Mémoire active : un dictionnaire {chemin, donnees, texte} rangé sur l'application ; {} quand elle est coupée.
static func _memoire(app: Control) -> Dictionary:
	if app.has_meta(META): return app.get_meta(META)
	var memoire := {}
	var dossier := str(app.call("_profile_path")) if app.has_method("_profile_path") else ""
	# Outils de développement lancés sans profil de test : jamais d'écriture dans le profil réel.
	if not dossier.is_empty() and not (OS.has_feature("editor") and OS.get_environment("CD_GODOT_DATA_DIR").is_empty()):
		memoire = {"chemin": dossier.path_join(FICHIER), "donnees": _lire(dossier), "texte": ""}
	app.set_meta(META, memoire)
	return memoire

static func _lire(dossier: String) -> Dictionary:
	var vide := {"version": VERSION, "carrieres": {}}
	var chemin := dossier.path_join(FICHIER)
	if not FileAccess.file_exists(chemin): return vide
	var texte := FileAccess.get_file_as_string(chemin)
	var lu: Variant = JSON.parse_string(texte)
	if lu is Dictionary and int(lu.get("version", 0)) == VERSION and lu.get("carrieres") is Dictionary:
		for cle: Variant in lu.carrieres.keys():
			if not _carriere_valide(lu.carrieres[cle]): lu.carrieres.erase(cle)
		return lu
	# Fichier abîmé : gardé de côté une fois (jamais effacé), la Réception repart sans marques.
	var copie := dossier.path_join(ABIME)
	if not texte.is_empty() and not FileAccess.file_exists(copie):
		var sortie := FileAccess.open(copie, FileAccess.WRITE)
		if sortie != null: sortie.store_string(texte); sortie.close()
	return vide

static func _carriere_valide(carriere: Variant) -> bool:
	return carriere is Dictionary and carriere.get("marques") is Dictionary and carriere.get("vus") is Dictionary and carriere.get("cree") is String

static func cle_carriere(model: Dictionary) -> String:
	var graine: Variant = model.get("meta", {}).get("careerVariation", {}).get("seed") if model.get("meta", {}).get("careerVariation") is Dictionary else null
	if graine == null or not model.get("club") is Dictionary: return ""
	return "%s:%s" % [str(graine), str(model.get("meta", {}).get("mode", ""))]

## Contenu d'un courrier : ce qui ne change pas quand on y répond.
static func cle(message: Dictionary) -> String:
	if message.has("cle_garde"): return str(message.cle_garde)
	var parts: Array = []
	if message.get("club_mail") is Dictionary:
		var mail: Dictionary = message.club_mail
		parts = ["courrier", mail.get("date", ""), mail.get("sujet", ""), mail.get("corps", ""), mail.get("expediteur", "")]
	elif message.get("calendar_notice") is Dictionary:
		var avis: Dictionary = message.calendar_notice
		parts = ["calendrier", avis.get("fromDate", ""), avis.get("toDate", ""), avis.get("opponent", "")]
	elif message.get("press_invitation") is Dictionary:
		var invitation: Dictionary = message.press_invitation
		var contexte: Dictionary = invitation.get("context", {}) if invitation.get("context") is Dictionary else {}
		parts = ["presse", invitation.get("kind", ""), contexte.get("season", ""), contexte.get("week", ""), contexte.get("club", ""), contexte.get("slot", "")]
	elif message.get("scene_invitation") is Dictionary:
		var scene: Dictionary = message.scene_invitation
		parts = ["rencontre", scene.get("id", ""), scene.get("title", ""), scene.get("reason", "")]
	elif message.get("international_event") is Dictionary:
		var evenement: Dictionary = message.international_event
		parts = ["selection", evenement.get("id", ""), evenement.get("title", ""), evenement.get("body", "")]
	else:
		# Actualité : l'identifiant est déjà l'empreinte du texte et son rang parmi les textes identiques.
		return "actualite:" + str(message.get("id", ""))
	return "|".join(parts.map(func(part: Variant): return str(part))).sha256_text()

static func _carriere(app: Control) -> Dictionary:
	var memoire := _memoire(app)
	if memoire.is_empty(): return {}
	var cle_c := cle_carriere(app.model)
	if cle_c.is_empty(): return {}
	return memoire.donnees.carrieres.get(cle_c, {})

## Jour d'apparition d'un courrier sans date ("" : déjà là quand la mémoire a été créée, ou inconnu).
static func jour_vu(app: Control, message: Dictionary) -> String:
	var carriere := _carriere(app)
	if carriere.is_empty(): return ""
	return str(carriere.vus.get(cle(message), ""))

## Jour depuis lequel la règle du courrier retient le temps dans cette carrière (ui/regle_courrier.gd) : le début d'une
## carrière neuve, ou le jour où une carrière en cours l'a rencontrée. Mémoire coupée : le premier jour vu en session.
static func debut_regle(app: Control) -> String:
	var carriere := _carriere(app)
	if str(carriere.get("regle", "")).length() >= 10: return str(carriere.regle)
	var aujourd_hui := str(app.model.get("meta", {}).get("calendarToday", "")).left(10)
	var cle_c := cle_carriere(app.model)
	var seance: Dictionary = app.get_meta("regle_courrier_depuis", {})
	if not seance.has(cle_c) or str(seance[cle_c]) > aujourd_hui:
		seance[cle_c] = aujourd_hui
		app.set_meta("regle_courrier_depuis", seance)
	return str(seance[cle_c])

## Lettres sous enveloppe déjà décachetées (reception_enveloppe.gd) : affichage seulement. Mémoire coupée : pour la session.
static func enveloppe_ouverte(app: Control, mail: Dictionary) -> bool:
	return _enveloppes(app).has(cle({"club_mail": mail}))

static func ouvrir_enveloppe(app: Control, mail: Dictionary) -> void:
	_enveloppes(app)[cle({"club_mail": mail})] = str(mail.get("date", "")).left(10)
	_ecrire(_memoire(app))

static func _enveloppes(app: Control) -> Dictionary:
	var carriere := _carriere(app)
	if carriere.is_empty():
		if not app.has_meta("enveloppes_ouvertes"): app.set_meta("enveloppes_ouvertes", {})
		return app.get_meta("enveloppes_ouvertes")
	if not carriere.get("enveloppes") is Dictionary: carriere.enveloppes = {}
	return carriere.enveloppes

## Accroche de la page « courrier du matin » (reception_matin.gd) : rang de la phrase servie ce jour-là pour cette occasion. La même
## au même jour ; sinon une jamais servie, puis la plus ancienne. Mémoire coupée : rang tiré du jour.
static func accroche(app: Control, jour: String, occasion: String, nombre: int) -> int:
	var depart := posmod(hash(cle_carriere(app.model) + occasion), nombre)
	var carriere := _carriere(app)
	if carriere.is_empty(): return posmod(depart + int(Time.get_unix_time_from_datetime_string(jour) / 86400), nombre)
	if not carriere.get("accroches") is Dictionary: carriere.accroches = {}
	if not carriere.accroches.get(occasion) is Dictionary: carriere.accroches[occasion] = {}
	var servies: Dictionary = carriere.accroches[occasion]
	if servies.has(jour): return posmod(int(servies[jour]), nombre)
	var derniere := {}
	for date: String in servies: derniere[int(servies[date])] = maxi(int(derniere.get(int(servies[date]), 0)), int(Time.get_unix_time_from_datetime_string(date)))
	var choix := -1
	for pas in nombre:
		var rang := (depart + pas) % nombre
		if choix < 0 or int(derniere.get(rang, 0)) < int(derniere.get(choix, 0)): choix = rang
	servies[jour] = choix
	return choix

## Réponse du moteur reçue : mémoire de la carrière ouverte, jours oubliés si la date a reculé, marques rendues.
static func recevoir(app: Control, commande: String, reponse_ok: bool) -> void:
	# Autre carrière ouverte : les étoiles en attente étaient pour les lettres de la précédente.
	if str(app.get_meta(CARRIERE, "")) != cle_carriere(app.model):
		for nom: String in [ATTENTE, TRANSMISES, ENVOI]:
			if app.has_meta(nom): app.remove_meta(nom)
		app.set_meta(CARRIERE, cle_carriere(app.model))
	var memoire := _memoire(app)
	if memoire.is_empty() or not app.model.get("club") is Dictionary: return
	var cle_c := cle_carriere(app.model)
	var aujourd_hui: String = str(app.model.get("meta", {}).get("calendarToday", "")).left(10)
	if cle_c.is_empty() or aujourd_hui.length() < 10: return
	var carrieres: Dictionary = memoire.donnees.carrieres
	var nouvelle: bool = reponse_ok and commande == "new_career"
	var creee: bool = nouvelle or not carrieres.has(cle_c)
	if creee: carrieres[cle_c] = {"cree": aujourd_hui, "marques": {}, "vus": {}}
	var carriere: Dictionary = carrieres[cle_c]
	var recul := _oublier_futur(carriere, aujourd_hui)
	if str(carriere.get("regle", "")).length() < 10 or str(carriere.regle) > aujourd_hui: carriere.regle = aujourd_hui
	var Canvas: Variant = app.Immersive.Reception
	var messages: Array = Canvas._messages(app, true)
	# Courriers sans date : jour d'apparition (à la création de la mémoire d'une carrière déjà en cours : aucun).
	for message: Dictionary in messages:
		if not Canvas._day(message).is_empty() and not message.has("jour"): continue
		var cle_m := cle(message)
		if not carriere.vus.has(cle_m): carriere.vus[cle_m] = "" if (creee and not nouvelle) or recul else aujourd_hui
	# Marques gardées : rendues aux courriers qui n'en ont pas encore dans cette session.
	var marks: Dictionary = Canvas._state(app).marks
	# Étoiles refusées par le moteur (trop de lettres gardées) : retirées de l'écran et de la mémoire, et dit une fois.
	if commande == ETOILE and app.has_meta(ENVOI):
		var envoi: Dictionary = app.get_meta(ENVOI)
		var refus: Variant = app.model.get("meta", {}).get("etoilesRefusees", []) if reponse_ok else envoi.ids
		app.remove_meta(ENVOI)
		if refus is Array and not refus.is_empty():
			for message: Dictionary in messages:
				if not str(_source(message).get("id", "")) in refus: continue
				marks.get_or_add(str(message.get("id", "")), {})["favorite"] = not bool(envoi.etoile) if not reponse_ok else false
				if reponse_ok and carriere.marques.get(cle(message)) is Dictionary: carriere.marques[cle(message)].erase("f")
			if reponse_ok: app._refuse_action.call_deferred(PLEIN + (" : %d lettres n’ont pas pu être gardées." % refus.size() if refus.size() > 1 else " : retire d’abord une étoile."))
	for message: Dictionary in messages:
		var id := str(message.get("id", ""))
		var gardee: Variant = carriere.marques.get(cle(message))
		# Étoile connue de la carrière : elle se voit même sans la mémoire de l'écran (autre ordinateur, profil neuf).
		var source := _source(message)
		if bool(source.get("etoile", false)) and not marks.get(id, {}).has("favorite"):
			marks[id] = {"read": bool(gardee.get("r", false)) if gardee is Dictionary else false, "favorite": true, "archived": bool(gardee.get("a", false)) if gardee is Dictionary else false}
		if not gardee is Dictionary or (marks.get(id) is Dictionary and not marks[id].is_empty()): continue
		marks[id] = {"read": bool(gardee.get("r", false)), "favorite": bool(gardee.get("f", false)), "archived": bool(gardee.get("a", false))}
	# Étoiles connues du seul écran (posées avant la règle, ou moteur occupé) : transmises avant que les vieilles lettres partent ;
	# copie gardée ici pour les messages que la carrière ne garde pas.
	if Canvas.conservation(app.model) > 0:
		var connues: Dictionary = app.get_meta(TRANSMISES, {})
		var attente: Dictionary = app.get_meta(ATTENTE, {})
		for message: Dictionary in messages:
			if not bool(marks.get(str(message.get("id", "")), {}).get("favorite", false)): continue
			var source := _source(message)
			if source.is_empty():
				_copier(app, carriere, message)
				continue
			if bool(source.get("etoile", false)) or connues.has(cle(message)): continue
			connues[cle(message)] = true
			attente[str(source.id)] = true
		app.set_meta(TRANSMISES, connues)
		app.set_meta(ATTENTE, attente)
	_ecrire(memoire)

## Commandes du moteur : lettre gardée au-delà de deux semaines (club-mail.cjs `marquer`), enveloppe décachetée (`decacheter`).
const ETOILE := "club_mail_etoile"
const OUVERTE := "club_mail_ouverte"
const ENVOI := "reception_etoile_envoi"
const ATTENTE := "reception_etoiles_attente"
const TRANSMISES := "reception_etoiles_transmises"
const CARRIERE := "reception_etoiles_carriere"
const MAX_COPIES := 100
const PLEIN := "Tu gardes déjà 100 lettres"

## Courrier que la carrière garde elle-même : courrier du club, courrier de sélection. {} pour les autres (actualité, rendez-vous, avis
## de date, mot du médecin composé à l'affichage), dont une copie étoilée est gardée ici.
static func _source(message: Dictionary) -> Dictionary:
	for nom: String in ["club_mail", "international_event"]:
		var source: Variant = message.get(nom)
		if source is Dictionary and not str(source.get("id", "")).is_empty() and not str(source.id).begins_with("med-"): return source
	return {}

## Étoile de ce message : celle de la carrière, de la session, ou de la mémoire (au lancement, la session est encore vide).
static func etoilee(app: Control, message: Dictionary) -> bool:
	if bool(_source(message).get("etoile", false)): return true
	var marque: Dictionary = app.Immersive.Reception._state(app).marks.get(message.get("id", ""), {})
	if marque.has("favorite"): return bool(marque.favorite)
	var gardee: Variant = _carriere(app).get("marques", {}).get(cle(message))
	return gardee is Dictionary and bool(gardee.get("f", false))

## Copies des messages étoilés dont l'original n'est plus dans `messages`.
static func copies(app: Control, messages: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var gardees: Variant = _carriere(app).get("copies")
	if not gardees is Dictionary or gardees.is_empty(): return out
	var presents := {}
	for message: Dictionary in messages: presents[str(message.get("id", ""))] = true
	for cle_m: String in gardees:
		var copie: Dictionary = gardees[cle_m]
		if presents.has(str(copie.get("id", ""))): continue
		var message := copie.duplicate()
		message.merge({"position": 0, "cle_garde": cle_m})
		out.append(message)
	return out

static func _copier(app: Control, carriere: Dictionary, message: Dictionary) -> bool:
	if not carriere.get("copies") is Dictionary: carriere.copies = {}
	var cle_m := cle(message)
	if carriere.copies.has(cle_m): return true
	if carriere.copies.size() >= MAX_COPIES: return false
	var Canvas: Variant = app.Immersive.Reception
	var texte := str(message.get("text", ""))
	var copie := {"id": str(message.get("id", "")), "subject": str(message.get("subject", Canvas._subject(texte))), "text": texte,
		"category": str(message.get("category", "Club")), "route": str(message.get("route", "Bureau"))}
	var jour: String = Canvas._day(message)
	if jour.is_empty(): jour = str(carriere.vus.get(cle_m, ""))
	if not jour.is_empty(): copie.jour = jour
	carriere.copies[cle_m] = copie
	return true

## Étoile posée ou retirée sur une ligne de la liste (elle peut réunir plusieurs courriers) : la carrière l'apprend, ou la copie est gardée.
static func etoiler(app: Control, message: Dictionary, garder: bool) -> void:
	var Canvas: Variant = app.Immersive.Reception
	if Canvas.conservation(app.model) <= 0: return
	var vises: Array = Canvas.members(message)
	var attente: Dictionary = app.get_meta(ATTENTE, {})
	var carriere := _carriere(app)
	for item: Dictionary in Canvas._messages(app, true):
		if not item.id in vises: continue
		# Étoile retirée d'une vieille lettre : elle quitte la liste avant d'y être relue, la mémoire l'oublie ici.
		var gardee: Variant = carriere.get("marques", {}).get(cle(item))
		if not garder and gardee is Dictionary: gardee.erase("f")
		var source := _source(item)
		if not source.is_empty(): attente[str(source.id)] = garder
		elif carriere.is_empty(): continue
		elif not garder: carriere.get("copies", {}).erase(cle(item))
		elif not _copier(app, carriere, item):
			Canvas._state(app).marks.get_or_add(str(item.id), {})["favorite"] = false
			app._refuse_action(PLEIN + " : retire d’abord une étoile.")
	app.set_meta(ATTENTE, attente)
	envoyer_etoiles(app)

## Étoiles en attente envoyées au moteur quand il est libre : au clic, après la réponse en cours, et toujours avant une avance du temps
## (main_moteur.gd), qui dit aussi au moteur les enveloppes décachetées. Vrai si une commande est partie.
static func envoyer_etoiles(app: Control, avant_avance := false) -> bool:
	if app.waiting or app.closing or app.connection_error or app.model.get("live") is Dictionary: return false
	var Canvas: Variant = app.Immersive.Reception
	var attente: Dictionary = app.get_meta(ATTENTE, {})
	if not attente.is_empty():
		var garder: bool = attente.values().has(true)
		var ids: Array = attente.keys().filter(func(id: String): return attente[id] == garder).slice(0, 200)
		for id: String in ids: attente.erase(id)
		app.set_meta(ATTENTE, attente)
		app.set_meta(ENVOI, {"ids": ids, "etoile": garder})
		return app._command(ETOILE, {"ids": ids, "etoile": garder} if ids.size() > 1 else {"id": ids[0], "etoile": garder})
	if not avant_avance or Canvas.conservation(app.model) <= 0: return false
	var Enveloppe: Script = load("res://ui/immersive08/reception_enveloppe.gd")
	for mail: Dictionary in load("res://ui/club_mail.gd").mails(app.model):
		if not Enveloppe.est(mail) or bool(mail.get("ouverte", false)) or not mail.get("arrivee") is Dictionary or not mail.arrivee.get("blocs") is Array: continue
		var lue := bool(Canvas._state(app).marks.get(str(mail.id), {}).get("read", false))
		if Enveloppe.attend(app, mail) and (Enveloppe.anime(app) or not lue): continue
		return app._command(OUVERTE, {"id": str(mail.id)})
	return false

## Marques de la session recopiées dans la mémoire (après chaque affichage de la Réception).
static func enregistrer(app: Control, messages: Array) -> void:
	var carriere := _carriere(app)
	if carriere.is_empty(): return
	var marks: Dictionary = app.Immersive.Reception._state(app).marks
	for message: Dictionary in messages:
		var cle_m := cle(message)
		var marque: Variant = marks.get(str(message.get("id", "")))
		var garde := {}
		if marque is Dictionary:
			for champ: String in ["read", "favorite", "archived"]:
				if bool(marque.get(champ, false)): garde[champ.left(1)] = true
		if garde.is_empty():
			carriere.marques.erase(cle_m)
			continue
		var jour: String = app.Immersive.Reception._day(message)
		garde.j = jour if not jour.is_empty() else str(carriere.vus.get(cle_m, ""))
		carriere.marques[cle_m] = garde
	_ecrire(_memoire(app))

## Sauvegarde plus ancienne rouverte : ce qui « a été vu » après sa date n'a pas encore eu lieu.
static func _oublier_futur(carriere: Dictionary, aujourd_hui: String) -> bool:
	var recul: bool = aujourd_hui < str(carriere.cree)
	if recul: carriere.cree = aujourd_hui
	var limite := Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(aujourd_hui) - DUREE_JOURS * 86400)
	for table: Dictionary in [carriere.marques, carriere.vus, carriere.get("enveloppes") if carriere.get("enveloppes") is Dictionary else {},
			carriere.get("copies") if carriere.get("copies") is Dictionary else {}]:
		for cle_m: Variant in table.keys():
			var jour: String = str(table[cle_m].get("j", table[cle_m].get("jour", ""))) if table[cle_m] is Dictionary else str(table[cle_m])
			# Sans jour : déjà là à la création de la mémoire ; oublié si l'on rouvre une date antérieure à celle-ci.
			var etoile: bool = table[cle_m] is Dictionary and (bool(table[cle_m].get("f", false)) or table[cle_m].has("text"))
			if (jour.is_empty() and recul) or (not jour.is_empty() and (jour > aujourd_hui or (jour < limite and not etoile))): table.erase(cle_m)
	# Accroches des jours pas encore vécus : tirées de nouveau.
	if carriere.get("accroches") is Dictionary:
		for servies: Variant in carriere.accroches.values():
			if servies is Dictionary:
				for jour: Variant in servies.keys():
					if str(jour) > aujourd_hui or str(jour) < limite: servies.erase(jour)
	return recul

## Écriture seulement si quelque chose a changé ; fichier temporaire puis remplacement.
static func _ecrire(memoire: Dictionary) -> void:
	if memoire.is_empty(): return
	var texte := JSON.stringify(memoire.donnees)
	if texte == memoire.texte: return
	var temporaire := str(memoire.chemin) + ".tmp"
	var sortie := FileAccess.open(temporaire, FileAccess.WRITE)
	if sortie == null: return
	sortie.store_string(texte)
	sortie.close()
	if DirAccess.rename_absolute(temporaire, memoire.chemin) != OK: return
	memoire.texte = texte
