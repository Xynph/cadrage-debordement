extends SceneTree
## Banc des remplaçants lisible dans la fenêtre « Équipe » (profil Monde préparé par tests/godot-banc-lisible.cjs,
## jour de match). Le vrai moteur donne `dispo`, `minutes`, `remplacementsRestants` ; la vraie fenêtre Équipe les montre :
## - titre « N changements restants » (moteur : 8 au coup d'envoi) ;
## - pastille de disponibilité par remplaçant : icône + un mot (Prêt, Blessé, Choc, Déjà sorti) ;
## - blessé, choc, déjà sorti (sans retour tactique) et plus aucun changement : tuile visible, estompée, non cliquable ;
## - jauge de fraîcheur (condition) et minutes jouées en petit chiffre pour qui a déjà joué ;
## - poste choisi : marqueur ✓ au poste / ◐ dépanne / ✕ hors poste sur chaque tuile ; entrant choisi : même marqueur sur
##   les médaillons cibles ; message du changement « … au poste de … » ;
## - aucun bouton Confirmer, nom d'un remplaçant = lien de fiche (rien au survol).
## Captures (affichage graphique) : CD_BANC_OUTPUT=<dossier>.
const P = preload("res://ui/contextual/match_banc_pastilles.gd")
var app: Control
var director: Node
var vue: Control
var fenetre: Control
var sortie := OS.get_environment("CD_BANC_OUTPUT")
var echecs: Array[String] = []
var controles := 0
var rapport := {}

func _initialize() -> void: call_deferred("executer")

func etape(nom: String) -> void:
	print("ETAPE ", nom)

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs.append(message)
		printerr("FAIL: ", message)

func poser(images := 8) -> void:
	for i in images: await process_frame

func jusqua(condition: Callable, limite_ms: int = 30000) -> bool:
	var fin := Time.get_ticks_msec() + limite_ms
	while Time.get_ticks_msec() < fin:
		if condition.call(): return true
		await process_frame
	return condition.call()

func attendre(commande: String) -> void:
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	verifier(not app.waiting and app.bridge.last_response_ok, commande + " : réponse du vrai moteur " + str(app.last_error))
	await poser(6)

func live() -> Dictionary:
	return app.model.get("live") if app.model.get("live") is Dictionary else {}

func talk() -> Dictionary:
	var v: Variant = app.model.get("clubLife", {}).get("matchTalks", {}).get("scene")
	return v if v is Dictionary else {}

func taille(largeur: int, hauteur: int) -> void:
	root.size = Vector2i(largeur, hauteur)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	await poser(10)

func capturer(nom: String) -> void:
	await poser(12)
	if DisplayServer.get_name() != "headless" and not sortie.is_empty():
		verifier(root.get_texture().get_image().save_png(sortie.path_join(nom + ".png")) == OK, "capture " + nom)

## Tous les textes des Label et Button sous un nœud.
func textes(racine: Node) -> Array:
	var t: Array = []
	for n in racine.find_children("*", "Label", true, false): t.append((n as Label).text)
	for n in racine.find_children("*", "Button", true, false): t.append((n as Button).text)
	return t

## Modèle montré : le vrai modèle, avec quatre remplaçants dans des états différents (le moteur en donne autant à ce stade :
## `dispo` typé, `minutes`, `condition`), et le compteur de changements du moteur.
func modele_etats(restants: int, retour_simule: int) -> Dictionary:
	var m: Dictionary = app.model.duplicate(true)
	var l: Dictionary = m.live
	var reserves: Array = l.reserves
	for n in reserves.size():
		var r: Dictionary = reserves[n]
		r["minutes"] = 0
		r["dispo"] = "dispo"
		if not r.has("rating"): r["rating"] = 70 + (n * 5) % 9
		r["condition"] = [100, 100, 96, 100, 100, 100, 100, 100][n % 8]
	reserves[0]["dispo"] = "blesse"
	reserves[0]["injury"] = 3
	reserves[1]["dispo"] = "sorti"
	reserves[1]["minutes"] = 34
	reserves[1]["condition"] = 61
	reserves[2]["dispo"] = "hia"
	reserves[3]["minutes"] = 12
	reserves[3]["condition"] = 83
	l["remplacementsRestants"] = restants
	l["retoursTactiquesRestants"] = 0
	# accord du directeur, 03/12 : le cas de retour autorisé représente un pilier rappelé pour blessure.
	var disponibles := {}
	for joueur: Dictionary in reserves:
		if restants > 0 and joueur.dispo == "dispo":
			disponibles[joueur.id] = true
	var rappel := retour_simule > 0
	for option: Dictionary in l.substitutions:
		var au_poste := disponibles.duplicate()
		if rappel and int(option.slot) < 3 and option.inIds.has(reserves[1].id):
			l.lineup[option.slot].injury = 1
			l.lineup[option.slot].dispo = "blesse"
			au_poste[reserves[1].id] = true
			rappel = false
		var garde := func(id: Variant) -> bool: return au_poste.has(id)
		option.inIds = option.inIds.filter(garde)
		if option.has("eligibleIds"): option.eligibleIds = option.eligibleIds.filter(garde)
	return m

func tuile(id: String) -> Button:
	return fenetre.tuiles.get(id)

func ids_banc() -> Array:
	return (live().get("reserves", []) as Array).map(func(j: Variant) -> String: return str(j.get("id", "")))

func pastille(id: String) -> Control:
	var t := tuile(id)
	return t.find_child("BancDispo", true, false) if t != null else null

func executer() -> void:
	etape("debut")
	await taille(1920, 1080)
	app = load("res://main.tscn").instantiate(); root.add_child(app)
	await attendre("ouverture")
	director = app.find_child("ContextualDirector", true, false)
	app._command("begin_match", {})
	await attendre("begin_match")
	if director != null and director.view != null and director.view.has_method("_continue") and not talk().is_empty():
		director.view._continue(true)
		await attendre("match_talk_continue")
	await jusqua(func() -> bool: return app.find_child("ContextualLiveMatch", true, false) != null, 20000)
	vue = app.find_child("ContextualLiveMatch", true, false)
	verifier(vue != null and "equipe" in vue, "direct ouvert avec la fenêtre Équipe")
	if vue == null or not "equipe" in vue:
		_fin()
		return
	fenetre = vue.equipe
	await jusqua(func() -> bool: return live().get("direct") is Dictionary, 30000)
	await poser(10)
	etape("vue ouverte")
	var bouton: Button = vue.find_child("MatchBetweenTeam", true, false)
	if bouton == null: bouton = vue.find_child("MatchTeamButton", true, false)
	verifier(bouton != null, "bouton ÉQUIPE")
	if bouton != null:
		bouton.disabled = false
		bouton.pressed.emit()
	await poser(4)
	verifier(await jusqua(func() -> bool: return bool(live().get("paused", false)) and not app.waiting, 30000), "match en pause, fenêtre ouverte")
	fenetre.update_frame(app.model)
	await poser(8)
	var ids := ids_banc()
	verifier(ids.size() >= 6 and fenetre.tuiles.size() == ids.size(), "une tuile par remplaçant (%d/%d)" % [fenetre.tuiles.size(), ids.size()])

	etape("# --- 1.")
	# --- 1. Début de match, vrai modèle du moteur ---------------------------------------------------------------------
	var reel: Dictionary = live()
	rapport.restants_moteur = reel.get("remplacementsRestants")
	rapport.retours_moteur = reel.get("retoursTactiquesRestants")
	verifier(int(reel.get("remplacementsRestants", -1)) == 8, "moteur : 8 changements restants au coup d'envoi (%s)" % str(reel.get("remplacementsRestants")))
	verifier((reel.reserves as Array).all(func(j: Variant) -> bool: return str(j.get("dispo", "")) == "dispo" and j.has("minutes")), "moteur : chaque remplaçant a `dispo` et `minutes`")
	var compte: Label = fenetre.find_child("TeamBenchCount", true, false)
	verifier(compte != null and compte.text == "8 changements restants", "titre « 8 changements restants » (%s)" % (compte.text if compte != null else "absent"))
	var prets := 0
	for id: String in ids:
		var p := pastille(id)
		verifier(p != null, "pastille de disponibilité sur le remplaçant " + id)
		if p != null and str(p.get_meta("etat", "")) == "dispo" and "Prêt" in textes(p): prets += 1
		var t := tuile(id)
		verifier(t != null and t.find_child("BancFraicheurJauge", true, false) != null, "jauge de fraîcheur sur le remplaçant " + id)
		verifier(t != null and not t.disabled and t.modulate.a > 0.9, "remplaçant disponible net et cliquable " + id)
	verifier(prets == ids.size(), "« Prêt » sur tous les remplaçants en début de match (%d/%d)" % [prets, ids.size()])
	verifier(fenetre.find_children("BancAuPoste", "", true, false).is_empty(), "sans poste choisi : aucun marqueur au poste")
	await capturer("equipe-banc-debut-1920x1080")

	etape("# --- 2.")
	# --- 2. États du banc ---------------------------------------------------------------------------------------------
	fenetre.update_frame(modele_etats(5, 0))
	await poser(8)
	compte = fenetre.find_child("TeamBenchCount", true, false)
	verifier(compte != null and compte.text == "5 changements restants", "titre « 5 changements restants » (%s)" % (compte.text if compte != null else "absent"))
	var blesse: String = ids[0]
	var sorti: String = ids[1]
	var choc: String = ids[2]
	var ayant_joue: String = ids[3]
	var normal: String = ids[4]
	var etats := {blesse: ["Blessé", "blesse"], sorti: ["Déjà sorti", "sorti"], choc: ["Choc", "hia"], normal: ["Prêt", "dispo"]}
	for id: String in etats:
		var p := pastille(id)
		verifier(p != null and etats[id][0] in textes(p) and str(p.get_meta("etat", "")) == etats[id][1], "pastille « %s » (%s)" % [etats[id][0], str(textes(p) if p != null else "absente")])
		verifier(p != null and p.find_children("*", "Control", true, false).any(func(c: Control) -> bool: return c.get_script() != null and "genre" in c), "la pastille « %s » a une icône (la couleur n'est pas seule)" % etats[id][0])
	for id: String in etats:
		for lab: Label in pastille(id).find_children("*", "Label", true, false):
			verifier(lab.get_theme_font_size("font_size") >= 13, "pastille « %s » : 13 px au moins (%d)" % [lab.text, lab.get_theme_font_size("font_size")])
			verifier(lab.get_theme_color("font_color").get_luminance() > 0.6, "pastille « %s » : texte clair" % lab.text)
	for id: String in [blesse, sorti, choc]:
		var t := tuile(id)
		verifier(t != null and t.disabled and t.modulate.a < 0.6 and bool(t.get_meta("indisponible", false)), "indisponible : estompé et non cliquable " + id)
	verifier(not tuile(normal).disabled and tuile(normal).modulate.a > 0.9, "remplaçant prêt : net et cliquable")
	# Clic sur un indisponible : rien n'est choisi, aucune commande n'est envoyée.
	var avant := str(app.last_command)
	for id: String in [blesse, sorti, choc]:
		tuile(id).pressed.emit()
		verifier(fenetre.entrant_choisi.is_empty(), "clic sur l'indisponible %s : il n'est pas choisi" % id)
	verifier(str(app.last_command) == avant, "clic sur un indisponible : aucune commande")
	# Fraîcheur : minutes jouées en petit chiffre seulement pour qui a joué.
	var m_sorti: Label = tuile(sorti).find_child("BancMinutes", true, false)
	verifier(m_sorti != null and m_sorti.text == "34′", "minutes jouées « 34′ » sur le remplaçant déjà sorti (%s)" % (m_sorti.text if m_sorti != null else "absentes"))
	var m_joue: Label = tuile(ayant_joue).find_child("BancMinutes", true, false)
	verifier(m_joue != null and m_joue.text == "12′", "minutes jouées « 12′ » (%s)" % (m_joue.text if m_joue != null else "absentes"))
	verifier(tuile(normal).find_child("BancMinutes", true, false) == null, "sans minute jouée : pas de petit chiffre")
	var jauge: Control = tuile(sorti).find_child("BancFraicheurJauge", true, false)
	verifier(jauge != null and int(jauge.get_meta("condition", -1)) == 61, "jauge à la condition du joueur (61)")
	# Retour tactique encore possible : le « déjà sorti » reste cliquable (le moteur filtre les entrants légaux).
	fenetre.update_frame(modele_etats(5, 2))
	await poser(6)
	verifier(not tuile(sorti).disabled and "Déjà sorti" in textes(pastille(sorti)), "déjà sorti avec retour tactique possible : cliquable, pastille « Déjà sorti »")
	verifier(tuile(blesse).disabled, "blessé : toujours non cliquable avec des retours tactiques")

	etape("# --- 3.")
	# --- 3. Au poste --------------------------------------------------------------------------------------------------
	fenetre.update_frame(modele_etats(5, 0))
	await poser(6)
	var vus := {}
	var complet_ok := true
	var meilleur := 1 # le poste qui accepte le plus de remplaçants : la capture montre des tuiles nettes
	var plus_nets := -1
	for slot in 15:
		fenetre.choisir_poste(slot)
		await poser(2)
		for id: String in ids:
			var t := tuile(id)
			var marque: Control = t.find_child("BancAuPoste", true, false) if t != null else null
			# Un seul pictogramme par ligne : le marqueur de poste remplace « Prêt » ; l'indisponible garde son état, sans marqueur.
			var pastille_t: Control = t.find_child("BancDispo", true, false) if t != null else null
			if t != null and t.disabled:
				verifier(marque == null and pastille_t != null, "indisponible %s : son état reste écrit, pas de marqueur de poste" % id)
				continue
			verifier(pastille_t == null and marque != null, "poste %d, disponible %s : le marqueur remplace « Prêt » (un seul pictogramme)" % [slot + 1, id])
			if marque == null:
				complet_ok = false
				continue
			for lab: Label in marque.find_children("*", "Label", true, false):
				verifier(lab.get_theme_font_size("font_size") >= 13, "mot du marqueur « %s » : 13 px au moins (%d)" % [lab.text, lab.get_theme_font_size("font_size")])
				verifier(lab.get_theme_color("font_color").get_luminance() > 0.6, "mot du marqueur « %s » : texte clair sur la pastille teintée" % lab.text)
			var attendu := P.classe_poste(P.niveau_au_poste(fenetre._joueur_complet(fenetre._reserve(id)), slot + 1))
			verifier(str(marque.get_meta("classe", "")) == attendu, "marqueur au poste %d de %s : %s (attendu %s)" % [slot + 1, id, str(marque.get_meta("classe", "")), attendu])
			vus[attendu] = true
			var mot: String = {"naturel": "Au poste", "depanne": "Dépanne", "hors": "Hors poste"}.get(attendu, "")
			if not attendu.is_empty():
				verifier(marque.find_children("*", "Control", true, false).any(func(c: Control) -> bool: return "genre" in c), "marqueur « %s » : icône" % mot)
				verifier(mot in textes(marque), "marqueur « %s » : le mot double l'icône sur une tuile disponible" % mot)
		var nets := ids.filter(func(id: String) -> bool: return bool(tuile(id).get_meta("eligible", false)) and not tuile(id).disabled).size()
		if nets > plus_nets:
			plus_nets = nets
			meilleur = slot
		fenetre.choisir_poste(slot) # le deuxième clic libère le poste
	verifier(complet_ok, "poste choisi : un marqueur sur chaque tuile disponible")
	rapport.marqueurs_vus = vus.keys()
	verifier(vus.has("naturel") and vus.has("hors"), "les marqueurs « au poste » et « hors poste » existent sur le banc (%s)" % str(vus.keys()))
	# Poste choisi (talonneur) puis capture avec les états.
	fenetre.choisir_poste(meilleur)
	await poser(4)
	await capturer("equipe-poste-1920")
	await taille(2560, 1440)
	fenetre.update_frame(modele_etats(5, 0))
	await capturer("equipe-poste-2560")
	await taille(1920, 1080)
	fenetre.update_frame(modele_etats(5, 0))
	fenetre.choisir_poste(meilleur)
	await poser(2)
	# Entrant choisi : marqueur sur les médaillons cibles.
	var entrant := ""
	for id: String in ids:
		if bool(tuile(id).get_meta("eligible", false)) and not tuile(id).disabled: entrant = id
	verifier(not entrant.is_empty(), "un remplaçant autorisé existe")
	if not entrant.is_empty():
		tuile(entrant).pressed.emit()
		await poser(4)
		verifier(fenetre.entrant_choisi == entrant, "remplaçant choisi")
		var cibles := 0
		for slot: int in fenetre.medaillons:
			var med: Control = fenetre.medaillons[slot]
			if bool(med.cible):
				cibles += 1
				verifier(int(med.au_poste) >= 0, "médaillon cible %d : marqueur au poste (%d)" % [slot + 1, int(med.au_poste)])
		verifier(cibles > 0, "médaillons cibles marqués (%d)" % cibles)
		await capturer("equipe-banc-entrant-1920x1080")
		fenetre.choisir_entrant(entrant)
	await poser(2)

	etape("# --- 4.")
	# --- 4. Plus aucun changement -------------------------------------------------------------------------------------
	fenetre.update_frame(modele_etats(0, 0))
	await poser(6)
	compte = fenetre.find_child("TeamBenchCount", true, false)
	verifier(compte != null and compte.text == "0 changement restant", "titre « 0 changement restant » (%s)" % (compte.text if compte != null else "absent"))
	verifier(ids.all(func(id: String) -> bool: return tuile(id).modulate.a < 0.6 and tuile(id).disabled), "plus aucun changement : toutes les tuiles estompées et non cliquables")
	await capturer("equipe-banc-zero-1920x1080")

	etape("# --- 5.")
	# --- 5. Clic direct : aucun bouton Confirmer ----------------------------------------------------------------------
	fenetre.update_frame(modele_etats(5, 0))
	await poser(4)
	var confirmer := fenetre.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return "confirm" in b.text.to_lower() or "confirm" in b.name.to_lower())
	verifier(confirmer.is_empty(), "aucun bouton Confirmer dans la fenêtre Équipe (%d)" % confirmer.size())
	# Un vrai changement par deux clics (remplaçant puis poste) : le message dit où il entre.
	fenetre.update_frame(app.model)
	await poser(4)
	var slot := -1
	var entrant_reel := ""
	for option: Variant in live().get("substitutions", []):
		if option is Dictionary and not (option.get("inIds", []) as Array).is_empty() and slot < 0:
			slot = int(option.slot)
			entrant_reel = str(option.inIds[0])
	if slot >= 0:
		tuile(entrant_reel).pressed.emit()
		verifier(fenetre.entrant_choisi == entrant_reel and str(app.last_command) != "substitute", "un premier clic choisit seulement l'entrant")
		fenetre.medaillons[slot].pressed.emit()
		verifier(str(app.last_command) == "substitute", "deuxième clic (le poste) : le changement part, sans bouton Confirmer")
		await attendre("substitute")
		await poser(4)
		var statut: Label = fenetre.find_child("TeamStatus", true, false)
		rapport.message = statut.text if statut != null else ""
		var apres: String = statut.text.get_slice(" : ", 1) if statut != null and " : " in statut.text else (statut.text if statut != null else "")
		verifier(not apres.is_empty() and apres.left(1) == apres.left(1).to_upper(), "le nom du remplaçant garde sa majuscule : « %s »" % rapport.message)
		verifier(statut != null and "entre à la place de" in statut.text and " au poste de " in statut.text, "message du changement avec le poste : « %s »" % rapport.message)
	# Changement mis en file au prochain arrêt de jeu : le message garde la majuscule du nom (pas « bLACKBURN »).
	var sauve: Variant = app.model.get("meta", {})
	app.model["meta"] = (sauve as Dictionary).merged({"fileArret": {"enAttente": true}}, true)
	fenetre._succes = "BLACKBURN entre à la place de OLLERENSHAW au poste de talonneur."
	fenetre._succes_nom = true
	fenetre._attente = "substitute"
	await poser(3)
	var statut_file: Label = fenetre.find_child("TeamStatus", true, false)
	verifier(statut_file != null and statut_file.text == "⧗ Au prochain arrêt de jeu : BLACKBURN entre à la place de OLLERENSHAW au poste de talonneur.", "message d'attente : le nom garde sa majuscule (%s)" % (statut_file.text if statut_file != null else "absent"))
	app.model["meta"] = sauve
	_fin()

func _fin() -> void:
	print("BANC ", JSON.stringify({"controles": controles, "failures": echecs, "rapport": rapport}))
	app.closing = true
	app.bridge.stop()
	quit(0 if echecs.is_empty() else 1)
