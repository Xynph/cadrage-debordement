extends SceneTree
## Délégation de la composition au staff et alerte de fatigue de Gabi, dans le vrai jeu (moteur Node réel) :
## - alerte : des titulaires de la feuille du prochain match sont sous 70 % de condition (selection.fatigue,
##   calculée par le moteur) ; Gabi la signale (bulle ou bandeau, une seule fois par jour de jeu) et le carnet du
##   Bureau l'affiche avec « Suivre le conseil » ; suivre le conseil fait souffler les fatigués (set_lineup) ;
## - délégation : bouton « Déléguer le match » avant le coup d'envoi, liste de feuille de match visible,
##   choix mémorisé dans la carrière, match joué jusqu'au bout.
## Captures (hors CI) : CD_DELEGUE_CAPTURES=<dossier> sous un affichage réel.
const Avis = preload("res://guide/gabi_avis.gd")
const Semaine = preload("res://guide/gabi_semaine.gd")
const Dialogue = preload("res://ui/delegation_dialog.gd")
const ContextualFlow = preload("helpers/contextual_flow.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var avant: Dictionary = {}
var xv_depart: Dictionary = {}

func _initialize() -> void: call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1
	if not value: failures.append(message); printerr("FAIL: ", message)

func wait_model() -> void:
	var until := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	check(not app.waiting and not app.model.is_empty(), "Moteur réel disponible")

## Sous rendu logiciel, une requête du moteur peut tenir la navigation en attente : on attend la condition jusqu'à 30 s.
func attendre(condition: Callable, secondes: float = 30.0) -> void:
	var jusque := Time.get_ticks_msec() + int(secondes * 1000)
	while not condition.call() and Time.get_ticks_msec() < jusque: await process_frame

func settle(frames: int = 24) -> void:
	await create_timer(.25).timeout
	for i in frames: await process_frame

func capture(id: String) -> void:
	var directory := OS.get_environment("CD_DELEGUE_CAPTURES")
	if directory.is_empty() or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(directory.path_join(id + ".png"))

func sentences(text: String) -> int:
	return RegEx.create_from_string("[.!?…](\\s|$)").search_all(text.strip_edges()).size()

func run() -> void:
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await wait_model(); app.timer.stop()
	app._command("import", {"text": FileAccess.get_file_as_string(OS.get_environment("CD_DELEGUE_SAUVEGARDE"))}); await wait_model()
	check(app.model.get("club") is Dictionary and str(app.model.get("meta", {}).get("mode")) == "world", "Carrière Monde importée")
	check(app.model.get("next") is Dictionary and app.model.get("live") == null, "Jour de match, rien en cours")
	donnees()
	await bulle_et_carnet()
	await suivre()
	await un_seul_remplacement()
	await delegation()
	await confiee()
	print("DELEGUE_COMPOSITION ", checks, " controles, ", failures.size(), " echec", "s" if failures.size() > 1 else "")
	app.closing = true
	app.bridge.stop()
	quit(1 if failures.size() > 0 else 0)

## Ancienne partie dont le joueur avait confié la composition au staff (délégation durable) : elle s'ouvre sur
## « Le staff fait la composition » dans la Composition.
func confiee() -> void:
	app._command("import", {"text": FileAccess.get_file_as_string(OS.get_environment("CD_DELEGUE_SAUVEGARDE_CONFIEE"))}); await wait_model()
	app._navigate("Composition"); await settle(12)
	var liste := app.find_child("FeuilleMode", true, false) as OptionButton
	check(liste != null and liste.selected == 2 and liste.text == "Le staff fait la composition" and app.model.meta.get("feuilleMode") == "staff", "Ancienne carrière confiée par le joueur : « Le staff fait la composition »")

## Conseil de Gabi calculé sur le modèle réel : titulaires sous 70 %, remplaçants frais, action valide.
func donnees() -> void:
	var model: Dictionary = app.model
	var fatigue := Avis.fatigue_donnees(model)
	check(not fatigue.is_empty() and int(fatigue.get("threshold", 0)) == 70, "Le moteur signale les titulaires sous 70 %")
	var starters := {}
	for assignment: Dictionary in model.selection.slots:
		if int(assignment.slot) < 15 and assignment.get("playerId") is String: starters[assignment.playerId] = true
	for starter: Dictionary in fatigue.get("starters", []):
		check(float(starter.condition) < 70.0 and starters.has(str(starter.playerId)), "Signalé : titulaire sous 70 %% (%s)" % str(starter.condition))
	var avis := Avis.fatigue(model)
	var texte := str(avis.get("texte", ""))
	var count := sentences(texte)
	check(not texte.is_empty() and count >= 1 and count <= 3, "Texte de Gabi : 1 à 3 phrases (%d) : %s" % [count, texte])
	check(texte.contains("%") and not texte.contains("%d") and not texte.contains("{"), "Texte de Gabi : conditions citées, aucun gabarit oublié")
	# Bulle courte (chiffre et proposition) ; les noms sont dans le détail dépliable (« plus »).
	var nombre: int = (fatigue.starters as Array).size()
	check(texte.begins_with("%d titulaire" % nombre) and texte.contains("sous 70 %") and texte.contains("— je propose"), "Alerte courte : chiffre et proposition : " + texte)
	var detail := str(avis.get("plus", ""))
	var noms_cites := 0
	for starter: Dictionary in fatigue.starters.slice(0, 3):
		if detail.contains(Avis._nom(Avis.joueur(model, str(starter.playerId)))): noms_cites += 1
	check(noms_cites >= 1, "Gabi nomme les joueurs fatigués (détail dépliable)")
	var action: Dictionary = avis.get("action", {})
	check(str(action.get("type", "")) == "composition" and str(action.get("libelle", "")) == "Suivre le conseil", "Conseil actionnable : « Suivre le conseil »")
	var changes: Array = action.get("changements", [])
	check(changes.size() == mini((fatigue.changes as Array).size(), Avis.FATIGUE_CHANGEMENTS_MAX) and not changes.is_empty(), "Un remplacement proposé par titulaire fatigué, au plus %d (%d)" % [Avis.FATIGUE_CHANGEMENTS_MAX, changes.size()])
	for change: Dictionary in changes:
		var eligible := false
		for assignment: Dictionary in model.selection.slots:
			if int(assignment.slot) == int(change.slot) and str(change.playerId) in assignment.get("eligibleIds", []): eligible = true
		check(eligible and not starters.has(str(change.playerId)), "Remplaçant admissible au poste et jamais titulaire : " + str(change))
		var entrant := Avis.joueur(model, str(change.playerId))
		check(Avis.condition(entrant) >= 75.0 and not Avis.blesse(entrant), "Remplaçant frais et valide : %s (%d %%)" % [str(entrant.get("name")), int(Avis.condition(entrant))])
	check(Avis.fatigue(model) == avis, "Déterministe")
	var sans := model.duplicate(true)
	sans.selection.erase("fatigue")
	check(Avis.fatigue(sans).is_empty() and Avis.fatigue_donnees({}).is_empty(), "Sans alerte du moteur (ancien modèle compris) : rien")
	var semaine := Semaine.synthese(model)
	var alerte := ""
	var fatigue_au_carnet := false
	for ligne: Dictionary in semaine.get("lignes", []):
		if ligne.cle == "alerte": alerte = str(ligne.texte)
		if str(ligne.texte).contains("70 %") and str(ligne.texte).contains("titulaire"): fatigue_au_carnet = true
	# L'alerte suit l'ordre d'importance de Gabi (argent, résultats, confiance, infirmerie, feuille, puis fatigue) :
	# avec 3 blessés ou plus, l'infirmerie passe devant, et la fatigue des titulaires reste dite dans le carnet.
	var blesses := int(Semaine.P.group(model).get("injured", 0))
	if blesses >= 3:
		check(alerte.begins_with("%d blessés" % blesses), "Carnet : l'infirmerie passe devant la fatigue : " + alerte)
		check(fatigue_au_carnet, "Carnet : la fatigue des titulaires reste dite (ligne du groupe) : " + str(semaine.get("lignes", [])))
	else:
		check(alerte.contains("70 %") and alerte.contains("titulaire"), "Carnet : l'alerte de la semaine : " + alerte)
	var conseil: Dictionary = semaine.get("conseil", {})
	check(str(conseil.get("action", {}).get("type", "")) == "composition" and str(conseil.get("texte", "")).contains("souffler"), "Carnet : conseil de fatigue : " + str(conseil.get("texte", "")))
	check(str(Semaine.synthese(sans).get("conseil", {}).get("texte", "")) != str(conseil.get("texte", "")), "Sans alerte, le conseil de la semaine change")

func fatigue_bulle() -> bool:
	return app.coach._bulle.visible and str(app.coach._contenu.get("titre", "")) == "GABI · FATIGUE"

func fatigue_attente() -> bool:
	return str(app.coach._attente.get("event", "")).begins_with("fatigue:")

func cles_fatigue() -> int:
	var count := 0
	for key: Variant in app.coach.profile.data.events:
		if str(key).begins_with("fatigue:"): count += 1
	return count

## Bulle de Gabi : signalée une seule fois par jour de jeu, quel que soit l'écran ; carnet du Bureau avec « Suivre le conseil ».
func bulle_et_carnet() -> void:
	var coach: Control = app.coach
	for route: String in ["Bureau", "Effectif", "Bureau"]:
		app._navigate(route); await settle()
		if coach.expanded: coach.close(); await settle()
		if route == "Effectif":
			check(app.route == "Effectif" and coach._adjoint_actif(), "Gabi adjoint actif sur l’Effectif")
	# Règle de Léo (02/12/2026, accord via le directeur) : Gabi signale l'alerte par l'indice du bandeau, jamais par une
	# bulle ouverte d'elle-même ; elle s'ouvre au clic sur lui.
	check(not fatigue_bulle() and fatigue_attente(), "Alerte de fatigue en attente du clic (pas de bulle d'elle-même)")
	# Bureau C2 (08/12/2026) : plus de Gabi en pied, on clique Gabi dans le bandeau.
	var figure: Control = app.root_content.find_child("GabiBandeau", true, false)
	var figure_visible := is_instance_valid(figure) and figure.is_visible_in_tree()
	check(figure_visible, "Gabi visible au Bureau pour ouvrir l’alerte de fatigue")
	if figure_visible:
		await clic(figure.get_global_rect().get_center())
	check(fatigue_bulle(), "Gabi signale les titulaires fatigués dans sa bulle après le clic au Bureau")
	check(coach._bulle_suivre != null and coach._bulle_suivre.text == "Suivre le conseil", "La bulle propose « Suivre le conseil »")
	check(cles_fatigue() == 1, "Alerte consommée : une clé du jour dans le profil de Gabi (%d)" % cles_fatigue())
	check(coach.profile.last_error.is_empty() and coach.profile._valid(coach.profile.data), "Profil de Gabi valide avec la clé du jour (écriture acceptée) : " + coach.profile.last_error)
	await capture("gabi-alerte-fatigue-bulle")
	app._navigate("Bureau"); await settle()
	coach.fermer_bulle(); await settle()
	# Pas de spam : aucune seconde alerte le même jour, ni en changeant d'écran ni en revenant.
	var reapparitions := 0
	for route: String in ["Composition", "Effectif", "Club", "Bureau", "Finances", "Bureau"]:
		app._navigate(route); await settle(12)
		if coach.expanded: coach.close(); await settle(12)
		if fatigue_bulle() or fatigue_attente(): reapparitions += 1
	check(reapparitions == 0, "Une alerte par jour au plus : aucune réapparition (%d)" % reapparitions)
	check(cles_fatigue() == 1, "Toujours une seule clé du jour (%d)" % cles_fatigue())
	coach.fermer_bulle(); await settle()
	# Carnet du Bureau : alerte et conseil avec « Suivre le conseil ».
	# Le bloc Infirmerie liste d'abord les blessés (puis « +N autres ») : s'il y en a assez pour le remplir, les fatigués passent sous la coupure.
	# Cette recette lit la fatigue, pas les blessures du hasard : on retire les blessures de l'affichage (modèle de la vue seulement).
	for joueur: Dictionary in app.model.squad: joueur["injury"] = 0
	app._navigate("Bureau"); await settle(40)
	# Bureau C2 : la fatigue se lit dans le bloc Infirmerie (« nom · 63 % »), noms « sortant → entrant » dans la bulle de Gabi.
	var alertes: Array = app.find_children("OfficeInfirmerie*", "Button", true, false).filter(func(b: Button): return b.accessibility_name.ends_with(" %") and float(b.accessibility_name.get_slice(" · ", 1).trim_suffix(" %")) < 70.0)
	check(not alertes.is_empty(), "Bureau : l'infirmerie signale un joueur sous 70 %")
	# Choix de Léo (02/12) : le carnet n'est plus au Bureau, le même conseil se lit dans la bulle, « sortant → entrant ».
	# Règle de Léo (02/12, accord via le directeur) : cette bulle s'ouvre au clic sur Gabi, plus d'elle-même.
	await ouvrir_conseil()
	var lignes := noms_bulle()
	var changements: Array = Avis.fatigue(app.model).get("action", {}).get("changements", [{}])
	var changement: Dictionary = changements[0]
	check(not lignes.is_empty() and str(lignes[0]).contains("→") and str(lignes[0]).begins_with(nom(app.model, str(changement.get("sortant", "")))), "Bulle de Gabi au Bureau : conseil de fatigue (sortant → entrant)")
	forme_annonce(changements.size())
	var suivre: Button = bouton_suivre()
	check(suivre != null and suivre.text == "Suivre le conseil" and not suivre.disabled, "Carnet du Bureau : « Suivre le conseil »")
	await capture("gabi-alerte-fatigue")

## « Suivre le conseil » : les fatigués soufflent (remplacement par le meilleur remplaçant frais au poste).
func suivre() -> void:
	var model: Dictionary = app.model
	var proposition: Array = Avis.fatigue(model).action.changements
	var fatigue_avant := int(Avis.fatigue_donnees(model).get("count", 0))
	if bouton_suivre() == null: await ouvrir_conseil()
	var suivre: Button = bouton_suivre()
	if suivre == null: check(false, "Bouton « Suivre le conseil » introuvable"); return
	xv_depart = titulaires(model)
	var annonce := noms_bulle()
	var en_plus := reste_annonce()
	var xv_avant := titulaires(model)
	await appliquer(suivre)
	var apres: Dictionary = app.model
	verifier_annonce(annonce, en_plus, model, xv_avant, titulaires(apres))
	check(bool(apres.selection.valid), "La feuille reste valide après le conseil : " + str(apres.selection.get("errors")))
	for change: Dictionary in proposition:
		var place := ""
		for assignment: Dictionary in apres.selection.slots:
			if int(assignment.slot) == int(change.slot): place = str(assignment.get("playerId", ""))
		check(place == str(change.playerId), "Poste %d : le remplaçant frais est titulaire" % (int(change.slot) + 1))
	var fatigue_apres := int(Avis.fatigue_donnees(apres).get("count", 0))
	check(fatigue_apres <= fatigue_avant - proposition.size(), "L'alerte est réglée pour les joueurs remplacés (%d -> %d)" % [fatigue_avant, fatigue_apres])
	check(str(app.coach._contenu.get("titre", "")) == "GABI" and str(app.coach._contenu.get("texte", "")).contains("C'est fait"), "Gabi confirme : « C'est fait »")
	app.coach.fermer_bulle()

## Règle de Léo (02/12/2026, accord via le directeur) : plus de bulle fixe au Bureau ; le conseil (noms « sortant →
## entrant » et « Suivre le conseil ») s'ouvre d'un vrai clic sur Gabi dans le bandeau. Un mot daté en attente passe d'abord :
## on le referme et on reclique (2 essais).
func ouvrir_conseil() -> void:
	var coach: Control = app.coach
	for essai in 2:
		coach.fermer_bulle(); await settle(4)
		var figure: Control = app.root_content.find_child("GabiBandeau", true, false)
		if not is_instance_valid(figure) or not figure.is_visible_in_tree(): check(false, "Gabi dans le bandeau du Bureau (clic pour son conseil)"); return
		await clic(figure.get_global_rect().get_center())
		if coach._bulle.visible and str(coach._contenu.get("titre", "")) == "GABI · MON CONSEIL": return
	check(false, "Clic sur Gabi au Bureau : sa bulle ouvre le conseil de la semaine (%s)" % str(coach._contenu.get("titre", "")))

func clic(point: Vector2) -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT; ev.pressed = pressed
		ev.position = root.get_final_transform() * point; ev.global_position = ev.position
		root.push_input(ev)
		await process_frame
	await settle(8)

## Bulle de Gabi ouverte au Bureau (sinon null) et son bouton « Suivre le conseil ».
func bulle_bureau() -> Control:
	var coach: Control = app.coach
	return coach._bulle if coach._bulle.visible and str(app.route) == "Bureau" else null

func bouton_suivre() -> Button:
	var bulle := bulle_bureau()
	var bouton: Button = app.coach._bulle_suivre
	return bouton if bulle != null and is_instance_valid(bouton) and bouton.is_visible_in_tree() else null

## Noms écrits dans la bulle de Gabi au Bureau, une chaîne « Sortant → Entrant » par ligne affichée.
func noms_bulle() -> Array:
	var lignes: Array = []
	var bulle := bulle_bureau()
	if bulle == null: return lignes
	for i in 12:
		var ligne: Control = bulle.find_child("GabiBureauNomsCase%d" % i, true, false)
		if ligne == null or not ligne.is_visible_in_tree(): break
		var texte := ""
		for part: Node in ligne.find_children("*", "Label", true, false):
			texte += (part as Label).text
		lignes.append(texte)
	return lignes

## Nombre annoncé par la pastille « +N » de la bulle (0 : pas de pastille).
func reste_annonce() -> int:
	var bulle := bulle_bureau()
	var plus: Label = bulle.find_child("GabiBureauNomsPlus", true, false) if bulle != null else null
	return 0 if plus == null or not plus.is_visible_in_tree() else int(plus.text.trim_prefix("+"))

func nom(model: Dictionary, id: String) -> String:
	return str(Avis._nom(Avis.joueur(model, id)))

func titulaires(model: Dictionary) -> Dictionary:
	var xv := {}
	for assignment: Dictionary in model.selection.slots:
		if int(assignment.slot) < 15: xv[int(assignment.slot)] = str(assignment.get("playerId", ""))
	return xv

## 3 lignes au plus puis « +N » ; sinon une ligne par remplacement, sans pastille. Noms entiers, dans la bulle, au-dessus du bouton.
func forme_annonce(total: int) -> void:
	var lignes := noms_bulle()
	check(lignes.size() == mini(total, 3), "Bulle : %d ligne(s) pour %d remplacement(s)" % [lignes.size(), total])
	check(reste_annonce() == maxi(0, total - 3), "Bulle : pastille « +N » (%d) pour %d remplacement(s)" % [reste_annonce(), total])
	var bulle: Control = bulle_bureau()
	var bouton: Control = bouton_suivre()
	if bulle == null or bouton == null: check(false, "Bulle et bouton du Bureau présents"); return
	for i in lignes.size():
		var ligne: Control = bulle.find_child("GabiBureauNomsCase%d" % i, true, false)
		for part: Node in ligne.find_children("*", "Label", true, false):
			var label := part as Label
			var entier := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
			check(label.size.x + 1.0 >= entier and bulle.get_global_rect().grow(1).encloses(label.get_global_rect()) and label.get_global_rect().end.y <= bouton.get_global_rect().position.y + 1.0, "Bulle : nom entier, dans la bulle, au-dessus du bouton : " + label.text)

## Ce que la bulle annonçait est ce que le bouton a appliqué : chaque ligne = un poste du XV passé de « sortant » à « entrant »,
## le reste des postes changés est exactement le « +N ».
func verifier_annonce(annonce: Array, en_plus: int, model: Dictionary, avant_xv: Dictionary, apres_xv: Dictionary) -> void:
	var appliques: Array = []
	for slot: int in avant_xv:
		if str(avant_xv[slot]) != str(apres_xv.get(slot, "")): appliques.append("%s → %s" % [nom(model, str(avant_xv[slot])), nom(model, str(apres_xv.get(slot, "")))])
	var restants := appliques.duplicate()
	for ligne: String in annonce:
		var morceaux := ligne.split("→")
		var lue := "%s → %s" % [morceaux[0].strip_edges(), morceaux[morceaux.size() - 1].strip_edges()]
		check(restants.has(lue), "Annoncé « %s » = remplacement appliqué par le bouton (appliqués : %s)" % [lue, str(appliques)])
		restants.erase(lue)
	check(not annonce.is_empty() and appliques.size() == annonce.size() + en_plus, "Autant de remplacements appliqués (%d) qu'annoncés (%d + %d)" % [appliques.size(), annonce.size(), en_plus])

func appliquer(bouton: Button) -> void:
	bouton.pressed.emit()
	var until := Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < until:
		await process_frame
		if not app.waiting and app.coach._file.is_empty(): break
	await settle()

## Un seul remplacement, sans état fabriqué : après avoir suivi le reste de l'alerte, le manager remet lui-même
## (commande réelle set_lineup) un titulaire fatigué sorti par le conseil.
func un_seul_remplacement() -> void:
	for essai in 4:
		var changes: Array = Avis.fatigue(app.model).get("action", {}).get("changements", [])
		if changes.is_empty(): break
		app.coach.fermer_bulle()
		app._navigate("Bureau"); await settle(40)
		await ouvrir_conseil()
		forme_annonce(changes.size())
		var annonce := noms_bulle()
		var en_plus := reste_annonce()
		var avant_modele: Dictionary = app.model
		var bouton: Button = bouton_suivre()
		if bouton == null: check(false, "Bouton « Suivre le conseil » du conseil suivant"); return
		await appliquer(bouton)
		verifier_annonce(annonce, en_plus, avant_modele, titulaires(avant_modele), titulaires(app.model))
	app.coach.fermer_bulle()
	var xv := titulaires(app.model)
	for slot: int in xv_depart:
		var ancien := str(xv_depart[slot])
		if ancien == str(xv[slot]) or Avis.condition(Avis.joueur(app.model, ancien)) >= 70.0: continue
		app._command("set_lineup", {"playerId": ancien, "slot": slot}); await wait_model()
		break
	app._navigate("Bureau"); await settle(40)
	var seul: Array = Avis.fatigue(app.model).get("action", {}).get("changements", [])
	check(seul.size() == 1, "Un titulaire fatigué remis sur la feuille : un seul remplacement proposé (%d)" % seul.size())
	if seul.size() != 1: return
	await ouvrir_conseil()
	forme_annonce(1)
	await capture("gabi-un-remplacement")
	var ligne := noms_bulle()
	var modele: Dictionary = app.model
	var suivre_seul: Button = bouton_suivre()
	if suivre_seul == null: check(false, "Bouton « Suivre le conseil » du remplacement unique"); return
	await appliquer(suivre_seul)
	verifier_annonce(ligne, 0, modele, titulaires(modele), titulaires(app.model))
	app.coach.fermer_bulle()

## Avant le coup d'envoi : « Déléguer le match » reprend le choix de feuille de match.
func delegation() -> void:
	check(not Dialogue.composition_confiee({"meta": {"feuilleMode": "manuel"}}), "Nouvelle carrière en manuel : le staff ne refait pas la feuille")
	check(Dialogue.composition_confiee({}) and Dialogue.composition_confiee({"decisions": {"delegation": {"lineup": false}}}), "Ancienne sauvegarde sans le champ : le staff fait la composition du match")
	check(not Dialogue.composition_confiee({"decisions": {"delegation": {"matchLineup": false}}}), "Ancienne sauvegarde : le choix du manager est mémorisé")
	# Le coup d'envoi s'ouvre le jour de la rencontre (calendrier journalier du vrai jeu) : on avance jusque-là.
	check(await ContextualFlow.prepare_match_day(app, self, check), "Jour de match atteint")
	app.timer.stop()
	app._navigate("Match"); await settle(40)
	await attendre(func() -> bool:
		var attendu := app.find_child("MatchOpenDelegation", true, false) as Button
		return not app.waiting and attendu != null and attendu.is_visible_in_tree() and not attendu.disabled)
	var bouton: Button = app.find_child("MatchOpenDelegation", true, false)
	check(bouton != null and bouton.is_visible_in_tree() and not bouton.disabled, "Bouton « Déléguer le match » visible avant le coup d'envoi")
	if bouton == null or bouton.disabled: return
	bouton.pressed.emit(); await settle(30)
	await attendre(func() -> bool: return app.find_child("MatchDelegationPage", true, false) != null)
	# Plus de fenêtre : la délégation est une sous-page de l'avant-match (décision de Léo du 19/11/2026).
	check(app.get_node_or_null("MatchDelegationDialog") == null, "Aucune fenêtre de délégation")
	var dialogue: Control = app.find_child("MatchDelegationPage", true, false)
	check(dialogue != null and dialogue.is_visible_in_tree(), "La page de délégation s'ouvre")
	if dialogue == null: return
	var liste := dialogue.find_child("FeuilleMode", true, false) as OptionButton
	check(liste != null and liste.is_visible_in_tree() and liste.item_count == 3, "Liste des trois choix de feuille de match visible")
	# Composition « comme FM » (accord du directeur, 03/12/2026) : une ancienne partie que le joueur n'avait pas confiée au
	# staff s'ouvre sur « Je fais moi-même » ; l'ancienne partie confiée est vérifiée par confiee().
	check(liste != null and liste.selected == 0 and liste.text == "Je fais moi-même", "Ancienne carrière non confiée au staff : « Je fais moi-même »")
	if liste == null: return
	await capture("delegue-composition")
	liste.select(0)
	liste.item_selected.emit(0)
	await wait_model()
	await settle(6)
	liste = app.find_child("FeuilleMode", true, false) as OptionButton
	check(liste != null and liste.text == "Je fais moi-même" and app.model.meta.get("feuilleMode") == "manuel" and app.last_command == "set_delegation", "Le clic applique et mémorise le mode manuel")
	if liste == null: return
	liste.select(2)
	liste.item_selected.emit(2)
	await wait_model()
	await settle(6)
	dialogue = app.find_child("MatchDelegationPage", true, false) as Control
	liste = dialogue.find_child("FeuilleMode", true, false) as OptionButton if dialogue != null else null
	check(liste != null and liste.text == "Le staff fait la composition" and app.model.meta.get("feuilleMode") == "staff" and app.last_command == "set_delegation", "Le clic rétablit le choix du staff et le transmet au moteur")
	if dialogue == null: return
	var lineup_avant := bool(app.model.decisions.delegation.get("lineup", false))
	(dialogue.find_child("MatchDelegationConfirm", true, false) as Button).pressed.emit()
	await process_frame
	(app.find_child("ConfirmationStaffOui", true, false) as Button).pressed.emit()
	# begin_match { delegated, composition } puis delegate, chaînés : le match est joué jusqu'au bout.
	var until := Time.get_ticks_msec() + 180000
	while Time.get_ticks_msec() < until:
		await process_frame
		if not app.waiting and app.model.get("live") is Dictionary and app.model.live.get("finished", false): break
	for i in 30: await process_frame
	var live: Variant = app.model.get("live")
	check(live is Dictionary and live.get("finished", false), "Match délégué joué jusqu'au bout")
	check(str(app.last_command) in ["delegate", "match_talk_continue"] or live is Dictionary, "Commande de délégation reçue (" + str(app.last_command) + ")")
	check(Dialogue.composition_confiee(app.model) and app.model.meta.get("feuilleMode") == "staff" and app.model.decisions.delegation.get("feuille") == "staff", "Choix du staff mémorisé dans la carrière")
	check(lineup_avant and bool(app.model.decisions.delegation.get("lineup", false)) == lineup_avant, "Le match délégué conserve le réglage de la sélection des 23")
	await capture("delegue-composition-apres")
