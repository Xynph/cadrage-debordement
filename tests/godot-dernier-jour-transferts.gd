extends SceneTree
## Dernier jour des transferts dans le vrai jeu (profil préparé par tests/godot-dernier-jour-transferts.cjs, vrai moteur) :
## bouton rouge « ACTION À FAIRE » → courrier « Dernier jour des transferts » → « Voir le dernier jour » → page « Dernière
## minute » (recruitment_pages.gd, transfert_dernier_jour.gd) ; page entière sans défilement en 1280×720, 1920×1080, 2560×1440 ;
## filtres du fil ; Accepter puis Refuser (sale_answer, un clic) ; « Continuer » passe minuit (clôture). Aucun « mutation » à l'écran.
const Pages = preload("res://ui/immersive08/recruitment_pages.gd")
const Action = preload("res://ui/action_obligatoire.gd")
const TAILLE_MIN := 12
const C = preload("res://ui/immersive08/components.gd")
var app: Control
var sortie := OS.get_environment("CD_DJ_OUTPUT")
var attendu: Dictionary = {}
var echecs: Array[String] = []
var controles := 0

func _initialize() -> void: call_deferred("executer")

func verifier(ok: bool, message: String) -> bool:
	controles += 1
	if not ok:
		echecs.append(message)
		printerr("FAIL: ", message)
	return ok

func poser(images := 6) -> void:
	for i in images: await process_frame

func attendre(etat: Callable, message: String, limite_ms := 120000) -> bool:
	var limite := Time.get_ticks_msec() + limite_ms
	while not etat.call() and Time.get_ticks_msec() < limite: await process_frame
	return verifier(etat.call(), message)

func attendre_moteur() -> void:
	await attendre(func(): return not app.waiting and not app.model.is_empty(), "réponse du vrai moteur")
	if app.timer: app.timer.stop()
	verifier(app.bridge.last_response_ok, "moteur sans erreur : " + str(app.last_error))
	await poser(10)

func visible(nom: String) -> Control:
	for c: Node in app.find_children(nom, "Control", true, false):
		if (c as Control).is_visible_in_tree() and not c.is_queued_for_deletion(): return c as Control
	return null

func clic(nom: String) -> bool:
	var bouton := visible(nom) as BaseButton
	if not verifier(bouton != null and not bouton.disabled, "bouton cliquable : " + nom): return false
	bouton.pressed.emit()
	return true

func vue() -> Dictionary:
	var d: Variant = app.model.get("mutations", {}).get("dernierJour")
	return d if d is Dictionary else {}

func capturer(nom: String) -> void:
	await poser(14)
	if DisplayServer.get_name() != "headless" and not sortie.is_empty():
		verifier(root.get_texture().get_image().save_png(sortie.path_join(nom)) == OK, "capture " + nom)

func taille(c: Control) -> int:
	return c.get_theme_font_size("font_size")

## Page entière dans la fenêtre (aucun défilement) : chaque élément « DernierJour_* » visible tient dans l'écran, textes lisibles,
## aucun texte ne dit « mutation ».
func page_entiere(contexte: String) -> void:
	var ecran := Rect2(Vector2.ZERO, Vector2(root.size))
	var dehors: Array[String] = []
	var petits: Array[String] = []
	var mots: Array[String] = []
	var racine: Node = app.root_content
	var noeuds := racine.find_children("DernierJour_*", "Control", true, false)
	verifier(noeuds.size() > 20, contexte + " : page posée (%d éléments)" % noeuds.size())
	for n: Node in noeuds:
		var c := n as Control
		if not c.is_visible_in_tree() or c.get_parent() != null and str(c.get_parent().name) == "DernierJour_tickerBande": continue
		if str(c.name) == "DernierJour_tickerBande": continue
		if not ecran.grow(1.0).encloses(c.get_global_rect()): dehors.append("%s %s" % [c.name, str(c.get_global_rect())])
	for n: Node in racine.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text.is_empty(): continue
		if l.text.to_lower().contains("mutation"): mots.append(l.text)
		if l.get_parent() != null and str(l.get_parent().name) == "ClubCrestRecolored": continue
		if taille(l) < TAILLE_MIN: petits.append("%s (%d px)" % [l.text.left(20), taille(l)])
	verifier(dehors.is_empty(), contexte + " : tout tient sans défilement : " + ", ".join(dehors.slice(0, 6)))
	verifier(petits.is_empty(), contexte + " : textes ≥ %d px : %s" % [TAILLE_MIN, ", ".join(petits.slice(0, 6))])
	verifier(mots.is_empty(), contexte + " : aucun « mutation » : " + ", ".join(mots))
	var ticker := visible("DernierJour_ticker")
	verifier(ticker != null and ticker.get_global_rect().end.y <= root.size.y + 1.0, contexte + " : bandeau défilant en bas, visible")
	# Aucun défilement : la zone de contenu (ScrollContainer de la coque) montre toute la page, bandeau défilant compris.
	var zone: Node = ticker.get_parent() if ticker != null else null
	while zone != null and not zone is ScrollContainer: zone = zone.get_parent()
	if verifier(zone != null, contexte + " : zone de contenu trouvée"):
		var sc := zone as ScrollContainer
		var barre := sc.get_v_scroll_bar()
		print("%s : zone %s, contenu %.0f / vue %.0f, défilement %d, bas du bandeau %.0f" % [contexte, str(sc.get_global_rect()), barre.max_value, sc.size.y, sc.scroll_vertical, ticker.get_global_rect().end.y])
		verifier(sc.scroll_vertical == 0 and barre.max_value <= sc.size.y + 1.0, contexte + " : rien à faire défiler (contenu %.0f, vue %.0f)" % [barre.max_value, sc.size.y])
		verifier(ticker.get_global_rect().end.y <= sc.get_global_rect().end.y + 1.0, contexte + " : bandeau défilant dans la zone visible")
		verifier(sc.get_global_rect().end.y - ticker.get_global_rect().end.y <= 40.0 * C.density + 2.0, contexte + " : bandeau défilant posé en bas (%.0f px dessous)" % (sc.get_global_rect().end.y - ticker.get_global_rect().end.y))
	var rebours := visible("DernierJour_rebours") as Label
	verifier(rebours != null and ecran.encloses(rebours.get_global_rect()), contexte + " : compte à rebours visible")

func executer() -> void:
	attendu = JSON.parse_string(OS.get_environment("CD_DJ_ATTENDU"))
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	await attendre_moteur()
	if is_instance_valid(app.coach): app.coach.close()
	verifier(str(app.model.meta.calendarToday) == str(attendu.today), "carrière au 30 juin (%s)" % str(app.model.meta.calendarToday))
	verifier(str(vue().get("etat", "")) == "dernier-jour", "vue du dernier jour lue par Godot")
	app._navigate("Bureau")
	await poser(10)
	# 1. Barre haute : « Dernier jour des transferts » sous la date ; bouton rouge.
	var delai := visible("BarreDelai") as Label
	verifier(delai != null and delai.text == "Dernier jour des transferts", "barre de date : « Dernier jour des transferts » (« %s »)" % (delai.text if delai != null else "absent"))
	var actions: Array = Action.en_attente(app.model)
	verifier(actions.size() == 1 and str(actions[0].type) == "dernier_jour" and str(actions[0].id) == str(attendu.mail), "action à faire : le courrier du dernier jour (%s)" % str(actions))
	verifier(app.primary_text() == "ACTION À FAIRE", "bouton rouge « ACTION À FAIRE » (« %s »)" % app.primary_text())
	var date_avant := str(app.model.meta.calendarToday)
	# 2. Clic : le courrier s'ouvre en Réception ; « Voir le dernier jour » ouvre la page.
	app.primary_action()
	await poser(10)
	verifier(app.route == "Réception" and str(app.management_ui.get("reception", {}).get("selected", "")) == str(attendu.mail), "le bouton rouge ouvre le courrier")
	verifier(str(app.model.meta.calendarToday) == date_avant, "aucune avance tant que le courrier attend")
	# Second appui, le courrier déjà ouvert : rien n'avance, ses réponses s'allument (jamais un clic mort).
	app.primary_action()
	await poser(6)
	var signe: Variant = app.get_node_or_null("SigneDecision")
	verifier(signe != null and is_instance_valid(signe.cible) and str(signe.cible.name) == "InboxReplyBand" and signe.cible.is_visible_in_tree(), "courrier déjà ouvert : ses réponses s'allument")
	verifier(app.route == "Réception" and str(app.model.meta.calendarToday) == date_avant, "courrier déjà ouvert : même écran, aucune avance")
	if clic("InboxClubMailReply_voir"):
		await attendre_moteur()
		await attendre(func(): return Pages.actuelle(app) == "dernier_jour", "« Voir le dernier jour » ouvre la page « Dernière minute »", 10000)
	await poser(10)
	verifier(app.route == "Recrutement" and Pages.actuelle(app) == "dernier_jour", "page « Dernière minute » ouverte (route %s, page %s)" % [app.route, Pages.actuelle(app)])
	verifier(app.primary_text() != "ACTION À FAIRE", "courrier traité : Continuer revient")
	var pastille := visible("DernierJour_pastilleTexte") as Label
	verifier(pastille != null and pastille.text == "TRANSFERTS · J-0", "pastille « TRANSFERTS · J-0 » (« %s »)" % (pastille.text if pastille != null else "absente"))
	var rebours := visible("DernierJour_rebours") as Label
	verifier(rebours != null and rebours.text == "MINUIT" and (visible("DernierJour_reboursMot") as Label).text == "CE SOIR", "compte à rebours : MINUIT CE SOIR")
	var compte := visible("DernierJour_offresCompte")
	verifier(compte != null and int(compte.get_meta("n", -1)) == (attendu.offres as Array).size(), "« Pour tes joueurs » : %d offres" % (attendu.offres as Array).size())
	verifier(visible("DernierJour_offre_0_accepter") != null and visible("DernierJour_offre_0_refuser") != null and visible("DernierJour_offre_0_echeance") != null, "offre : Accepter, Refuser, échéance « Minuit »")
	verifier(visible("DernierJour_echeance_sans-club") != null and visible("DernierJour_echeance_prets") != null, "pastilles des autres échéances")
	# 3. Trois tailles : page entière sans défilement, captures.
	for t: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = t
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(t)
		await poser(12)
		app._render(false)
		await poser(12)
		page_entiere("%dx%d" % [t.x, t.y])
		await capturer("dernier-jour-%d.png" % t.x)
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app._render(false)
	await poser(12)
	# 4. Filtres du fil : un clic filtre (Rumeurs, Accords, Mon club, Tout).
	var total := int(visible("DernierJour_fil").get_meta("total", 0))
	for f: String in ["rumeurs", "accords", "mon_club", "tout"]:
		if not clic("DernierJour_filtre_%s_lien" % f): continue
		await poser(8)
		var segment := visible("DernierJour_filtre_" + f)
		verifier(segment != null and bool(segment.get_meta("actif", false)), "filtre « %s » allumé" % f)
		var fil := visible("DernierJour_fil")
		var lignes := fil.find_children("DernierJour_fil_*", "Control", false, false).filter(func(n: Node) -> bool: return n.has_meta("type"))
		var bons := true
		for l: Node in lignes:
			var genre := str(l.get_meta("filtre", ""))
			var type := str(l.get_meta("type", ""))
			if f == "rumeurs" and genre != "rumeurs": bons = false
			if f == "accords" and genre != "accords": bons = false
			if f == "mon_club" and type not in ["offre", "accepte", "refuse", "expiree", "retiree", "accord"]: bons = false
		verifier(bons, "filtre « %s » : seules les bonnes lignes (%d)" % [f, lignes.size()])
		if f == "rumeurs": verifier(lignes.size() >= 1, "au moins une rumeur au fil")
		if f == "tout": verifier(int(fil.get_meta("total", 0)) == total, "« Tout » rend tout le fil")
	# 5. Accepter la 1re offre (un clic, sale_answer), refuser la 2e.
	var offres: Array = vue().get("offres", [])
	var premiere: Dictionary = offres[0]
	var bouton := visible("DernierJour_offre_0_accepter") as Button
	if premiere.get("accept", {}).get("available", false):
		var avant: int = app.bridge._next_id
		clic("DernierJour_offre_0_accepter")
		verifier(app.waiting or app.bridge._next_id > avant, "Accepter envoie la commande au premier clic")
		await attendre_moteur()
		verifier(str(vue().offres[0].etat) == "acceptee", "1re offre acceptée (%s)" % str(vue().offres[0].etat))
		verifier(visible("DernierJour_offre_0_etat") != null and visible("DernierJour_offre_0_accepter") == null, "pastille « Acceptée », plus de boutons")
	else:
		verifier(bouton != null and bouton.disabled, "Accepter grisé quand la garde de vente refuse")
	await capturer("dernier-jour-acceptee.png")
	if offres.size() > 1 and str(vue().offres[1].etat) == "ouverte":
		clic("DernierJour_offre_1_refuser")
		await attendre_moteur()
		verifier(str(vue().offres[1].etat) == "refusee", "2e offre refusée (%s)" % str(vue().offres[1].etat))
		verifier(visible("DernierJour_offre_1_etat") != null, "pastille « Refusée »")
		var types: Array = (vue().fil as Array).map(func(x: Variant) -> String: return str(x.type))
		verifier("refuse" in types, "fil : refus noté")
	await capturer("dernier-jour-repondu.png")
	# 6. Continuer passe minuit : clôture.
	for i in 6:
		if str(app.model.meta.calendarToday) > "2027-06-30": break
		if not verifier(app.primary_text() != "ACTION À FAIRE", "Continuer disponible"): break
		app.primary_action()
		await attendre_moteur()
	verifier(str(app.model.meta.calendarToday) > "2027-06-30", "minuit passé (%s)" % str(app.model.meta.calendarToday))
	verifier(str(vue().get("etat", "")) == "clos", "transferts clos (%s)" % str(vue().get("etat", "")))
	verifier(Action.en_attente(app.model).filter(func(a: Dictionary) -> bool: return str(a.type) == "dernier_jour").is_empty(), "plus d'action du dernier jour")
	# Fenêtre « Traitement » (temps qui défile) : fermée comme le ferait le joueur.
	if is_instance_valid(app.continue_progress) and app.continue_progress.visible:
		app.continue_progress.close_button.pressed.emit()
		await poser(8)
	load("res://ui/immersive08/transfert_kit.gd").ouvrir(app, "dernier_jour")
	await poser(14)
	var clos := visible("DernierJour_pastilleTexte") as Label
	verifier(clos != null and clos.text == "TRANSFERTS · CLOS", "pastille « TRANSFERTS · CLOS » (« %s »)" % (clos.text if clos != null else "absente"))
	var suites: Array = (vue().fil as Array).filter(func(x: Variant) -> bool: return str(x.type) in ["accord", "dementi"] and str(x.date) == "2027-06-30")
	verifier(not suites.is_empty(), "rumeurs tranchées à minuit (accords conclus ou démentis au 30 juin)")
	page_entiere("clos 1920x1080")
	await capturer("dernier-jour-clos.png")
	# 7. Retour.
	clic("RecrutementRetour")
	await poser(10)
	verifier(Pages.actuelle(app) != "dernier_jour", "« ← Retour » quitte la page")
	print("DERNIER_JOUR " + JSON.stringify({"controles": controles, "failures": echecs}))
	app.closing = true
	app.timer.stop()
	if is_instance_valid(app.coach): app.coach.destroy()
	app.bridge.stop()
	quit(0 if echecs.is_empty() else 1)
