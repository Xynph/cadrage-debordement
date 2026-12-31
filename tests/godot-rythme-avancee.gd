extends SceneTree
## Rythme d'avancée de « Continuer » (Express / Équilibré / Complet), Godot réel + worker réel, carrière Monde,
## CD_HARNAIS_COURRIER_LU=0 (profil préparé par tests/godot-rythme-avancee.cjs) :
## - préférence `continue_rythme` : défaut équilibré, ancien profil sans la clé, enregistrement et relecture, valeur inconnue refusée ;
## - commande d'avance : Équilibré garde les arrêts d'avant (aucune clé rythme), Express et Complet l'envoient ;
## - courrier non lu : retient « Continuer » en Équilibré et Complet, plus en Express (sauf s'il exige une décision) ;
## - Réglages (carrière), Réglages du dialogue, Réglages du match : trois boutons qui se cliquent et s'enregistrent,
##   la rangée « Blessures » seulement en Équilibré, aucune bulle sur la nouvelle rangée.
## Imprime une ligne RYTHME {checks, failures}.
const Flow = preload("helpers/contextual_flow.gd")
const Regle = preload("res://ui/regle_courrier.gd")
const Barre = preload("res://ui/barre_temps.gd")
const Progression = preload("res://ui/career_progression.gd")
const Dialogue = preload("res://ui/preferences_dialog.gd")
const FenetreMatch = preload("res://ui/contextual/match_reglages.gd")
const RYTHMES := ["express", "equilibre", "complet"]
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func settle(frames := 4) -> void:
	for frame in frames: await process_frame

func wait_engine() -> void:
	var until := Time.get_ticks_msec() + 240000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func today() -> String:
	return str(app.model.get("meta", {}).get("calendarToday", ""))

func nomme(nom: String, racine: Node = null) -> Control:
	return (racine if racine != null else app.root_content).find_child(nom, true, false) as Control

func ecrire(dossier: String, texte: String) -> void:
	DirAccess.make_dir_recursive_absolute(dossier)
	var f := FileAccess.open(dossier.path_join("interface.json"), FileAccess.WRITE)
	f.store_string(texte)
	f.close()

func run() -> void:
	root.size = Vector2i(1600, 900)
	preferences()
	progression()
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	check(app._command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"}), "Carrière créée")
	await wait_engine()
	await Flow.settle_club_meetings(app, self, check)
	app._navigate("Bureau")
	await settle()
	app.user_preferences.set_value("continue_rythme", "equilibre")
	payload()
	await courrier()
	await ecran_reglages()
	await ecran_dialogue()
	await ecran_match()
	print("RYTHME ", JSON.stringify({"checks": checks, "failures": failures}))
	app.closing = true
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)

## Préférence : défaut, ancien profil, enregistrement, relecture, refus d'une valeur inconnue.
func preferences() -> void:
	var base := OS.get_environment("CD_RYTHME_DIR")
	var script: Script = load("res://ui/user_preferences.gd")
	check(script.RYTHME_DEFAUT == "equilibre" and not script.DEFAULTS.has("continue_rythme") and script.CONTINUE_RYTHMES == ["express", "equilibre", "complet"], "Défaut : équilibré, trois rythmes")
	var neuf = script.new()
	check(neuf.load_profile(base.path_join("neuf")) and neuf.data.get("continue_rythme", "equilibre") == "equilibre", "Profil neuf : équilibré")
	# Ancien profil sans la clé : relu en équilibré, rien de perdu, octets intacts.
	var ancien := base.path_join("ancien")
	ecrire(ancien, '{"version":1,"volume":33,"reduced_motion":false,"quality":"detail","camera":"action","continue_injuries":"effectif","autosave":"mois"}')
	var octets := FileAccess.get_file_as_bytes(ancien.path_join("interface.json"))
	var p = script.new()
	check(p.load_profile(ancien) and p.data.get("continue_rythme", "equilibre") == "equilibre" and p.data.volume == 33 and p.data.quality == "detail" and p.data.continue_injuries == "effectif" and p.data.autosave == "mois", "Ancien profil sans continue_rythme : équilibré, le reste conservé (" + p.last_error + ")")
	check(FileAccess.get_file_as_bytes(ancien.path_join("interface.json")) == octets, "Lire l'ancien profil ne le réécrit pas")
	# Toucher à un autre réglage n'écrit pas la clé du rythme : un ancien jeu relirait le profil sans le refuser.
	check(p.set_value("volume", 40) and not JSON.parse_string(FileAccess.get_file_as_string(ancien.path_join("interface.json"))).has("continue_rythme"), "Volume réglé : la clé du rythme n'est pas écrite")
	for rythme: String in RYTHMES:
		check(p.set_value("continue_rythme", rythme) and p.data.get("continue_rythme", "equilibre") == rythme, "Enregistré : " + rythme)
		var q = script.new()
		check(q.load_profile(ancien) and q.data.get("continue_rythme", "equilibre") == rythme and q.data.volume == 40 and q.data.continue_injuries == "effectif", "Relu après redémarrage : " + rythme)
		check(JSON.parse_string(FileAccess.get_file_as_string(ancien.path_join("interface.json"))).continue_rythme == rythme, "Écrit dans interface.json : " + rythme)
	var avant := FileAccess.get_file_as_bytes(ancien.path_join("interface.json"))
	for inconnu: Variant in ["turbo", "", 2, true, null]:
		check(not p.set_value("continue_rythme", inconnu) and not p.last_error.is_empty(), "Valeur inconnue refusée : " + str(inconnu))
		check(FileAccess.get_file_as_bytes(ancien.path_join("interface.json")) == avant, "Le refus conserve les octets : " + str(inconnu))
	var faux := base.path_join("faux")
	ecrire(faux, '{"version":1,"volume":33,"reduced_motion":false,"quality":"detail","camera":"action","continue_rythme":"turbo"}')
	var r = script.new()
	check(not r.load_profile(faux), "Fichier à rythme inconnu refusé comme les autres choix inconnus")
	check(p.reset_defaults() and p.data.get("continue_rythme", "equilibre") == "equilibre", "Réinitialiser remet équilibré")

## Dictionnaire d'arrêts transmis au moteur : équilibré sans clé rythme.
func progression() -> void:
	var equilibre := {"messages": "importants", "blessures": "titulaires"}
	check(Progression.continue_stops({}) == equilibre, "Sans préférence : dictionnaire d'avant")
	check(Progression.continue_stops({"continue_rythme": "equilibre"}) == equilibre, "Équilibré : dictionnaire d'avant, aucune clé rythme")
	check(Progression.continue_stops({"continue_rythme": "express"}) == {"messages": "importants", "blessures": "titulaires", "rythme": "express"}, "Express : clé rythme")
	check(Progression.continue_stops({"continue_rythme": "complet", "continue_injuries": "effectif"}) == {"messages": "importants", "blessures": "effectif", "rythme": "complet"}, "Complet : clé rythme")
	check(Progression.continue_stops({"continue_rythme": "turbo"}) == equilibre, "Rythme inconnu : traité comme équilibré")

## Payload réel de « Continuer » selon le rythme choisi.
func payload() -> void:
	var date := today()
	for rythme: String in RYTHMES:
		check(app.user_preferences.set_value("continue_rythme", rythme), "Rythme posé : " + rythme)
		var stops: Dictionary = app._continue_payload(date).stops
		if rythme == "equilibre": check(not stops.has("rythme") and stops == {"messages": "importants", "blessures": "titulaires", "courrier": true}, "Payload équilibré sans clé rythme : " + str(stops))
		else: check(stops.get("rythme", "") == rythme and stops.courrier == true, "Payload " + rythme + " : " + str(stops))
	app.user_preferences.set_value("continue_rythme", "equilibre")

func exige(message: Dictionary) -> bool:
	return Regle.exige_decision(app.model, message.get("club_mail", {})) or message.get("calendar_notice", {}).get("status", "") == "pending"

## Courrier non lu : retient « Continuer » sauf en Express, où seule une décision à prendre le retient.
func courrier() -> void:
	var p: RefCounted = app.user_preferences
	var boite: Dictionary = app.model.clubLife.clubMail
	var garde: Array = boite.mails.duplicate(true)
	p.set_value("continue_rythme", "equilibre")
	var equilibre: Array = Regle.non_lus(app)
	check(equilibre.size() >= 2, "Équilibré : du courrier non lu retient Continuer (%d)" % equilibre.size())
	check(Barre.etat(app, false) == "messages", "Équilibré : état MESSAGES")
	p.set_value("continue_rythme", "complet")
	check(Regle.non_lus(app).map(func(m: Dictionary): return str(m.id)) == equilibre.map(func(m: Dictionary): return str(m.id)), "Complet : même courrier retenu qu'en équilibré")
	check(Barre.etat(app, false) == "messages", "Complet : état MESSAGES")
	check(not app._continue_payload(today()).stops.has("dejaLu"), "Complet, courrier non lu : rien n'est dit lu au moteur")
	p.set_value("continue_rythme", "express")
	var express: Array = Regle.non_lus(app)
	check(express.all(func(m: Dictionary): return exige(m)), "Express : seuls les courriers à décision retiennent Continuer")
	check(express.size() < equilibre.size(), "Express : moins de courrier retenu (%d contre %d)" % [express.size(), equilibre.size()])
	# Aucune décision à prendre : plus rien ne retient, ni l'état MESSAGES ni celui de fin d'avance.
	boite.mails = []
	check(Regle.decisions(app.model).is_empty(), "Préalable : aucune décision en attente")
	check(Regle.compte(app) == 0 and Regle.ouvrir_plus_ancien(app) == false, "Express : le courrier sans décision ne retient plus (compte 0, rien à ouvrir)")
	app.set_meta(Barre.META_AVANCE, {})
	app.set_meta(Barre.META_AVANCE_FIN, today())
	check(Barre.non_lus_avance(app) == 0 and Barre.etat(app, false) != "messages", "Express : pas d'état MESSAGES de fin d'avance (" + Barre.etat(app, false) + ")")
	for rythme: String in ["equilibre", "complet"]:
		p.set_value("continue_rythme", rythme)
		check(Barre.non_lus_avance(app) > 0, rythme + " : le courrier de l'avance compte (" + str(Barre.non_lus_avance(app)) + ")")
		check(Regle.compte(app) > 0 and Barre.etat(app, false) == "messages", rythme + " : état MESSAGES")
	app.remove_meta(Barre.META_AVANCE)
	app.remove_meta(Barre.META_AVANCE_FIN)
	# Une décision à prendre retient toujours, quel que soit le rythme.
	var date := today()
	boite.mails = [{"id": "mail-990200", "type": "discipline", "categorie": "direction", "categorieLabel": "Direction", "date": date, "status": "nouveau", "arret": true, "nature": "action",
		"expediteur": "La commission", "sujet": "Amende à régler", "corps": "La commission attend ta réponse.", "ecran": "Bureau", "joueur": null,
		"reponses": [{"id": "accepter", "libelle": "Accepter", "disponible": true, "effets": ""}, {"id": "appel", "libelle": "Faire appel", "disponible": true, "effets": ""}]}]
	for rythme: String in RYTHMES:
		p.set_value("continue_rythme", rythme)
		app.management_ui.reception.marks.erase("mail-990200")
		check(Regle.decisions(app.model).has("mail-990200"), rythme + " : la décision est comptée")
		check(Regle.non_lus(app).any(func(m: Dictionary): return str(m.id) == "mail-990200"), rythme + " : le courrier à décision non lu retient Continuer")
		check(Barre.etat(app, false) == "messages", rythme + " : état MESSAGES pour une décision")
		var avant := today()
		check(not app._command("advance_until_event", {"fromDate": avant}), rythme + " : l'avance est refusée tant que la décision attend")
		await wait_engine()
		check(today() == avant, rythme + " : le temps n'a pas bougé")
	boite.mails = garde
	# Tout est lu : le moteur le sait en Complet (les messages du jour ne reviennent pas sur place), comme en Équilibré ; Express ne change pas.
	p.set_value("continue_rythme", "complet")
	for lecture in 80:
		if not Regle.ouvrir_plus_ancien(app): break
	check(Regle.compte(app) == 0 and app._continue_payload(today()).stops.get("dejaLu", false) == true, "Complet, tout est lu : confirmé au moteur")
	# Équilibré (décision et accord de Léo, 31/12/2026) : tout lu, plus d'appui qui ne ferait que changer d'écran. Express inchangé.
	p.set_value("continue_rythme", "equilibre")
	check(app._continue_payload(today()).stops.get("dejaLu", false) == true, "equilibre, tout est lu : confirmé au moteur")
	p.set_value("continue_rythme", "express")
	check(not app._continue_payload(today()).stops.has("dejaLu"), "express : appui inchangé")
	p.set_value("continue_rythme", "equilibre")

## Écran Réglages de la carrière (ui/reglages_images.gd).
func ecran_reglages() -> void:
	var p: RefCounted = app.user_preferences
	app._navigate("Réglages")
	await settle(10)
	await wait_engine()
	check(app.route == "Réglages" and nomme("PreferencesPage") != null, "Écran Réglages ouvert")
	var haut_rythme := Vector2(-1, -1)
	for rythme: String in RYTHMES:
		var nom := "PreferencesContinueRythme_" + rythme
		var bouton := nomme(nom) as Button
		check(bouton != null and bouton.is_visible_in_tree() and not bouton.disabled, nom + " : présent et cliquable")
		if bouton == null: continue
		check(bouton.tooltip_text == "", nom + " : aucune bulle")
		bouton.pressed.emit()
		await settle(4)
		check(str(p.data.get("continue_rythme", "equilibre")) == rythme and bool(nomme(nom).get_meta("choisi", false)), nom + " : enregistré et allumé")
		# La rangée Rythme ne bouge pas quand « Arrêt sur blessures » apparaît ou disparaît (14/12/2026).
		var y_rythme: Vector2 = nomme("PreferencesContinueRythme").get_parent().get_global_rect().position
		if haut_rythme.x < 0.0: haut_rythme = y_rythme
		check((y_rythme - haut_rythme).length() < 0.5, nom + " : rangée Rythme à la même place (%s / %s)" % [y_rythme, haut_rythme])
		var blessures := nomme("PreferencesContinueInjuries_effectif")
		check(blessures != null and blessures.is_visible_in_tree() == (rythme == "equilibre"), nom + " : rangée Blessures " + ("visible" if rythme == "equilibre" else "masquée"))
	check((nomme("PreferencesContinueRythme") as Control).tooltip_text == "", "Réglages : rangée Rythme sans bulle")
	var bouton := nomme("PreferencesContinueRythme_equilibre") as Button
	bouton.pressed.emit()
	await settle(4)
	check(str(p.data.get("continue_rythme", "equilibre")) == "equilibre" and nomme("PreferencesContinueInjuries_effectif").is_visible_in_tree(), "Réglages : retour en équilibré, Blessures revient")
	var zone: ScrollContainer = app.body_scroll
	var barre := zone.get_v_scroll_bar()
	check(not barre.visible and barre.max_value <= barre.page + 1.0, "Réglages : aucun défilement (%d pour %d)" % [barre.max_value, barre.page])

## Réglages du dialogue (ui/preferences_dialog.gd) : liste Rythme à trois choix.
func ecran_dialogue() -> void:
	var p: RefCounted = app.user_preferences
	var page: Control = Dialogue.page(app, p)
	root.add_child(page)
	await settle(6)
	var liste := page.find_child("PreferencesContinueRythme", true, false) as OptionButton
	var blessures := page.find_child("PreferencesContinueInjuries", true, false) as OptionButton
	check(liste != null and blessures != null and liste.item_count == 3, "Dialogue : liste Rythme à trois choix")
	if liste != null and blessures != null:
		check(liste.tooltip_text == "", "Dialogue : aucune bulle sur Rythme")
		for i in 3:
			liste.select(i)
			liste.item_selected.emit(i)
			await settle(2)
			check(str(p.data.get("continue_rythme", "equilibre")) == RYTHMES[i] and liste.selected == i, "Dialogue : " + RYTHMES[i] + " enregistré")
			check(blessures.visible == (RYTHMES[i] == "equilibre"), "Dialogue : Blessures " + ("visible" if RYTHMES[i] == "equilibre" else "masquée") + " en " + RYTHMES[i])
		check(liste.get_item_text(0).contains("Express") and liste.get_item_text(1).contains("Équilibré") and liste.get_item_text(2).contains("Complet"), "Dialogue : Express, Équilibré, Complet")
	p.set_value("continue_rythme", "equilibre")
	page.queue_free()
	await settle(3)

## Réglages du match (ui/contextual/match_reglages.gd), onglet Affichage : trois boutons, un clic enregistre.
func ecran_match() -> void:
	var p: RefCounted = app.user_preferences
	app.management_ui["reglages_onglet"] = 2
	var fenetre := FenetreMatch.new()
	fenetre.name = "MatchReglages"
	root.add_child(fenetre)
	fenetre.monter(app, 1.0, 1, Control.new())
	await settle(8)
	for i in 3:
		var nom := "PreferencesContinueRythme_%d" % i
		var bouton := nomme(nom, fenetre) as Button
		check(bouton != null and bouton.is_visible_in_tree() and not bouton.disabled, nom + " : présent et cliquable")
		if bouton == null: continue
		check(bouton.tooltip_text == "", nom + " : aucune bulle")
		bouton.pressed.emit()
		await settle(8)
		check(str(p.data.get("continue_rythme", "equilibre")) == RYTHMES[i], nom + " : enregistré (" + str(p.data.get("continue_rythme", "equilibre")) + ")")
		var nouveau := nomme(nom, fenetre) as Button
		check(nouveau != null and bool(nouveau.get_meta("choisi", false)), nom + " : allumé après redessin")
		check((nomme("PreferencesContinueInjuries_0", fenetre) != null) == (RYTHMES[i] == "equilibre"), nom + " : rangée Blessures " + ("présente" if RYTHMES[i] == "equilibre" else "absente"))
	p.set_value("continue_rythme", "equilibre")
	fenetre.queue_free()
	await settle(3)
