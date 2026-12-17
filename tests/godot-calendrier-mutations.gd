extends SceneTree
## Calendrier du recrutement dans le vrai jeu (profil préparé par tests/godot-calendrier-mutations.cjs, vrai moteur),
## fenêtre 1280×720 : Recrutement (RecruitmentWindow), page Marché entre clubs (InterclubWindow, InterclubPreContractFilter,
## pastille d'état InterclubEtat_<id>, vue du pré-contrat PreContractArrivee/PreContractAnnees_n/PreContractCran_n, clic
## direct sur un cran : PreContractStatus), fiche
## joueur onglet Contrat (PlayerPreContract) et lien du courrier « precontrat_approche » (« Proposer une prolongation »,
## fiche du joueur sur l'onglet Contrat). Textes ≥ 13 px, aucun chevauchement.
const G = preload("res://ui/carnet_skin.gd")
const ClubMail = preload("res://ui/club_mail.gd")
## Plancher de lisibilité de la nouvelle direction artistique : 12 px réels (brief du 19/11/2026, densité Football Manager).
const TAILLE_MIN := 12
const PLANCHER_RECEPTION := 12
var app: Control
var sortie := OS.get_environment("CD_CALENDRIER_OUTPUT")
var attendu: Dictionary = {}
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

func noeud(parent: Node, nom: String) -> Node:
	return parent.find_child(nom, true, false) if parent != null else null

func texte(parent: Node, nom: String) -> String:
	var n := noeud(parent, nom)
	if n is Label: return (n as Label).text
	if n is Button: return (n as Button).text
	return ""

func taille(control: Control) -> int:
	return control.get_theme_font_size("normal_font_size" if control is RichTextLabel else "font_size")

## Texte affiché d'un Label ou d'un RichTextLabel (lettre de la Réception : BBCode avec liens, texte brut rendu).
func texte_affiche(c: Control) -> String:
	if c is RichTextLabel: return (c as RichTextLabel).get_parsed_text()
	if c is Label: return (c as Label).text
	return ""

## Tous les textes visibles d'un sous-arbre font au moins TAILLE_MIN px.
## `ecussons` : écrans refaits (accord de Léo via le directeur, 30/11) dont les écussons de club portent des initiales à 8 px par
## construction (tenue_club.ecusson, nœud « ClubCrestRecolored ») : seules ces initiales d'écusson ne comptent pas comme texte à lire.
func textes_lisibles(parent: Node, contexte: String, minimum := TAILLE_MIN, ecussons := false) -> void:
	var petits: Array[String] = []
	for n in parent.find_children("*", "Label", true, false) + parent.find_children("*", "Button", true, false) + parent.find_children("*", "RichTextLabel", true, false):
		var c := n as Control
		if c == null or not c.is_visible_in_tree() or (c is Label and (c as Label).text.is_empty()) or (c is Button and (c as Button).text.is_empty()) or (c is RichTextLabel and (c as RichTextLabel).get_parsed_text().strip_edges().is_empty()): continue
		if ecussons and c is Label and c.get_parent() != null and str(c.get_parent().name) == "ClubCrestRecolored": continue
		if taille(c) < minimum: petits.append("%s (%d px)" % [c.name, taille(c)])
	verifier(petits.is_empty(), contexte + " : textes sous %d px : %s" % [minimum, ", ".join(petits)])

## Rectangles sans chevauchement deux à deux, tous dans le cadre.
func sans_chevauchement(cadre: Control, noms: Array, contexte: String) -> void:
	var rects: Array = []
	for nom: String in noms:
		var c := noeud(cadre, nom) as Control
		if c == null or not c.is_visible_in_tree(): continue
		var r := c.get_global_rect()
		verifier(cadre.get_global_rect().grow(1.0).encloses(r), "%s : %s dans son cadre (%s ⊂ %s)" % [contexte, nom, str(r), str(cadre.get_global_rect())])
		for autre: Array in rects:
			verifier(not (autre[1] as Rect2).grow(-1.0).intersects(r.grow(-1.0)), "%s : %s ne chevauche pas %s" % [contexte, nom, autre[0]])
		rects.append([nom, r])

## Lignes à puces « • » d'un texte.
func puces(t: String) -> int:
	var n := 0
	for l in t.split("\n"): if l.begins_with("• "): n += 1
	return n

## Textes d'un bouton et de ses libellés.
func textes_de(n: Node) -> String:
	var parts := PackedStringArray([(n as Button).text if n is Button else ""])
	for l: Label in n.find_children("*", "Label", true, false): parts.append(l.text)
	return " ".join(parts)

## Ouvre un courrier du club en Réception : corps à retours à la ligne, entier, lisible, sans chevauchement ; capture.
## Rend le texte affiché.
func courrier(info: Dictionary, capture: String, contexte: String) -> String:
	app._reset_reception(str(info.id))
	app._navigate("Réception", false)
	await poser(24)
	var detail := noeud(app.root_content, "InboxDetail") as Control
	# Nouvelle Réception (lettre papier) : le corps est un RichTextLabel (noms en liens BBCode) ; l'ancien Label reste accepté.
	var corps := noeud(app.root_content, "InboxMessageText") as Control
	var lisible := corps is Label or corps is RichTextLabel
	verifier(detail != null and lisible and corps.is_visible_in_tree(), contexte + " : courrier ouvert en Réception")
	if detail == null or not lisible: return ""
	var affiche := texte_affiche(corps)
	var paragraphes := affiche.split("\n").size()
	# Le titre de la lettre est en capitales : comparaison sans casse.
	verifier(textes_de(detail).to_lower().contains(str(info.sujet).to_lower()), contexte + " : sujet « %s » affiché" % str(info.sujet))
	verifier(corps.get("autowrap_mode") != TextServer.AUTOWRAP_OFF, contexte + " : retours à la ligne automatiques")
	verifier(corps.get_line_count() >= paragraphes, contexte + " : une ligne par puce (%d lignes pour %d paragraphes)" % [corps.get_line_count(), paragraphes])
	if corps is Label: verifier((corps as Label).max_lines_visible < 0 or (corps as Label).get_visible_line_count() >= corps.get_line_count(), contexte + " : texte entier")
	else: verifier((corps as RichTextLabel).get_visible_line_count() >= corps.get_line_count(), contexte + " : texte entier (%d/%d lignes)" % [(corps as RichTextLabel).get_visible_line_count(), corps.get_line_count()])
	var d := detail.get_global_rect()
	var c := corps.get_global_rect()
	verifier(c.position.x >= d.position.x - 1.0 and c.end.x <= d.end.x + 1.0, contexte + " : texte dans la largeur du courrier (%s ⊂ %s)" % [str(c), str(d)])
	# Réception (coque immersive) : plancher de la coque en 1280×720, 12 px (comme tests/godot-courrier-club.gd).
	textes_lisibles(detail, contexte, PLANCHER_RECEPTION)
	sans_chevauchement(detail, ["InboxReadingScroll", "InboxReplyHeading", "InboxClubMailOpen"], contexte)
	await capturer(capture)
	return affiche

## Vue du pré-contrat du devis préparé : attend la lecture (fiche du club vendeur) puis remet le devis dans le modèle affiché.
func afficher_devis() -> void:
	app._render(false)
	await poser(10)
	var limite := Time.get_ticks_msec() + 20000
	while app.waiting and Time.get_ticks_msec() < limite: await process_frame
	await poser(4)
	var candidats: Array = app.model.get("clubLife", {}).get("interclubMarket", {}).get("candidates", [])
	for i in candidats.size():
		if candidats[i] is Dictionary and str(candidats[i].get("id", "")) == str(attendu.devis.id): candidats[i] = (attendu.devis as Dictionary).duplicate(true)
	app._render(false)
	await poser(10)

func executer() -> void:
	attendu = JSON.parse_string(OS.get_environment("CD_CALENDRIER_ATTENDU"))
	var demande := OS.get_environment("CD_CALENDRIER_SIZE").split("x")
	root.size = Vector2i(int(demande[0]), int(demande[1])) if demande.size() == 2 and int(demande[0]) > 0 else Vector2i(1280, 720)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await attendre_moteur()
	if app.timer: app.timer.stop()
	verifier(str(app.model.get("mutations", {}).get("summary", "")) == str(attendu.summary), "calendrier lu par Godot = moteur")

	# 1. Recrutement : période des joueurs sans club écrite au-dessus des accès au marché.
	# Le Recrutement s'ouvre sur la Base des joueurs : ce parcours contrôle le tableau (vue détaillée).
	app.management_ui.market.immersive_tab = 0
	app._navigate("Recrutement"); await poser(20)
	var pastille := noeud(app, "RecruitmentWindow") as Control
	var fenetre := noeud(app, "RecruitmentWindowTexte") as Label
	verifier(pastille != null and pastille.is_visible_in_tree() and fenetre != null, "période des joueurs sans club visible dans Recrutement (pastille)")
	if fenetre != null:
		var resume := str(attendu.summary)
		var court := load("res://ui/immersive08/recruitment_canvas.gd").fenetre_courte(resume) as String
		verifier(fenetre.text == court and court != resume and court.length() <= 22, "pastille courte : « %s » (depuis « %s »)" % [fenetre.text, resume])
		verifier(taille(fenetre) >= TAILLE_MIN, "période lisible (%d px)" % taille(fenetre))
		verifier(pastille.tooltip_text.contains("1er mai"), "infobulle : période des mutations (" + pastille.tooltip_text + ")")
	var page := noeud(app, "CarnetMarket") as Control
	if page != null: sans_chevauchement(page, ["RecruitmentWindow", "OpenPlayerSales", "OpenRegenScouting", "OpenInterclubMarket", "MarketTab0", "RecruitmentTransferBudget"], "Recrutement")
	var acces := noeud(app, "OpenInterclubMarket") as Button
	verifier(acces != null and acces.tooltip_text == str(attendu.interclubNote), "accès au marché entre clubs : période en infobulle")
	await capturer("calendrier-recrutement.png")

	# 2. Marché entre clubs : période des mutations, filtre des fins de contrat, pré-contrat signé.
	# Accord de Léo via le directeur, 30/11 : l'ancienne fenêtre est remplacée par la page à lignes (marche_entre_clubs.gd).
	# Mêmes contrôles : période écrite (pastille, date en infobulle), filtre des fins de contrat, pré-contrat signé visible
	# avec son arrivée au 1er juillet, textes lisibles.
	var Marche = load("res://ui/immersive08/marche_entre_clubs.gd")
	var nom_signe := ""
	for person: Dictionary in Marche.candidats(app):
		if str(person.id) == str(attendu.signe.id): nom_signe = str(person.name)
	load("res://ui/interclub_market_view.gd").open(app, {"nom": nom_signe})
	await poser(12)
	var marche := noeud(app, "InterclubMarket") as Control
	verifier(marche != null and marche.is_visible_in_tree(), "marché entre clubs ouvert (page)")
	if marche != null:
		# Variante C (08/12) : on écrit « transferts », jamais « mutations » (texte du moteur remplacé à l'affichage, même date).
		var periode := noeud(marche, "InterclubWindow") as Control
		var note_attendue := str(load("res://ui/immersive08/transfert_kit.gd").sans_mutations(str(attendu.interclubNote)))
		verifier(periode != null and periode.tooltip_text == note_attendue and periode.tooltip_text.contains("1er mai") and not periode.tooltip_text.to_lower().contains("mutation"), "période des transferts : " + ("" if periode == null else periode.tooltip_text))
		verifier(periode != null and not texte(periode, "InterclubWindowTexte").to_lower().contains("mutation"), "pastille « Transferts » (jamais « mutations »)")
		# Plus de filtre « Fins de contrat » : les joueurs en fin de contrat ont leur section « Libres l'été prochain · pré-contrat ».
		var section := noeud(marche, "InterclubSection_libres") as Control
		verifier(section != null and int(section.get_meta("n", 0)) >= 1, "section des fins de contrat (pré-contrat)")
		var etat_signe := noeud(marche, "InterclubEtat_" + str(attendu.signe.id).validate_node_name()) as Control
		verifier(etat_signe != null and str(etat_signe.get_meta("etat", "")) == "signe" and etat_signe.tooltip_text == str(attendu.signe.label), "pré-contrat signé : " + ("" if etat_signe == null else etat_signe.tooltip_text))
		verifier(str(attendu.signe.label).contains("1er juillet"), "arrivée au 1er juillet")
		textes_lisibles(marche, "marché entre clubs")
		await capturer("calendrier-marche.png")

		# 3. Vue du pré-contrat (devis du moteur) : arrivée, sans indemnité, durée en pastilles, salaire en crans avec la prime.
		# Accord de Léo via le directeur, 30/11 : plus de champs à saisir ni de confirmation « Annuler » (clic direct) ; mêmes
		# contrôles sur l'arrivée, la prime du devis et l'absence de commande tant que rien n'est cliqué. Comme l'ancien test
		# (qui donnait `attendu.devis` à la fenêtre), la vue lit le devis préparé par le .cjs (règle « 12 mois avant la fin »
		# posée seulement dans la préparation) : il est remis dans le modèle affiché, après la lecture de la fiche du club vendeur.
		Marche.ouvrir_precontrat(app, str(attendu.devis.id))
		await afficher_devis()
		var devis: Dictionary = attendu.devis.preContract
		verifier(texte(app, "PreContractArriveeTexte").contains("1er juillet"), "arrivée écrite : " + texte(app, "PreContractArriveeTexte"))
		verifier(noeud(app, "PreContractSansIndemnite") != null, "sans indemnité")
		verifier(texte(app, "PreContractCalendrierTitre") == "CALENDRIER DES TRANSFERTS", "vue du pré-contrat : « transferts », jamais « mutations » (" + texte(app, "PreContractCalendrierTitre") + ")")
		verifier(noeud(app, "PreContractAnnees_1") != null, "durée en pastilles")
		var cran := noeud(app, "PreContractCran_0") as Button
		var carte := noeud(app, "PreContractCran_0_carte") as Control
		verifier(cran != null and carte != null and int(carte.get_meta("prime", -1)) == int(devis.premium), "prime à la signature du devis sur le premier cran : %s" % ("—" if carte == null else str(carte.get_meta("prime", -1))))
		if cran != null: verifier(cran.size.y >= 24.0, "cran cliquable ≥ 24 px (%d)" % int(cran.size.y))
		var salaires: Array = []
		for i in 3:
			var c := noeud(app, "PreContractCran_%d_carte" % i) as Control
			if c != null: salaires.append(int(c.get_meta("salaire", 0)))
		verifier(salaires.size() == 3 and salaires[0] < salaires[1] and salaires[1] < salaires[2] and G.salary(salaires[0]) != G.salary(salaires[1]) and G.salary(salaires[1]) != G.salary(salaires[2]), "trois crans à trois salaires distincts et croissants : %s" % str(salaires))
		textes_lisibles(app.root_content, "vue du pré-contrat")
		await capturer("calendrier-precontrat.png")
		verifier(app.last_command != "precontract_offer", "rien n’est proposé au moteur sans clic")
		# Un seul retour sur la fiche (07/12) : Échap referme la fiche et revient à la liste du marché, pas au Recrutement.
		verifier(noeud(app, "PreContractRetour") == null and noeud(app, "RecrutementRetour") != null, "un seul lien de retour sur la fiche")
		var echap := InputEventKey.new()
		echap.keycode = KEY_ESCAPE
		echap.physical_keycode = KEY_ESCAPE
		echap.pressed = true
		app.get_viewport().push_input(echap)
		await poser(10)
		verifier(noeud(app, "InterclubRows") != null and noeud(app, "PreContractCible") == null, "Échap revient à la liste du marché entre clubs")
		load("res://ui/immersive08/recruitment_pages.gd").fermer(app)
		await poser(6)
	# 4. Fiche joueur, onglet Contrat : approche d'un autre club.
	app.selected_player = str(attendu.approche.playerId)
	app.management_ui.immersive_player_tab = 3
	app._navigate("Effectif"); await poser(10)
	app.set_meta("immersive08_full_player", true)
	app._render(); await poser(20)
	var panneau := noeud(app, "PlayerSalePanel") as Control
	verifier(panneau != null and panneau.is_visible_in_tree(), "carte Marché des transferts sur la fiche")
	if panneau != null:
		verifier(texte(panneau, "PlayerPreContract") == str(attendu.approche.short), "approche sur la fiche : " + texte(panneau, "PlayerPreContract"))
		var ligne := noeud(panneau, "PlayerPreContract") as Label
		if ligne != null: verifier(taille(ligne) >= TAILLE_MIN, "approche lisible (%d px)" % taille(ligne))
		sans_chevauchement(panneau, ["PlayerSaleStatus", "PlayerPreContract", "PlayerSaleToggle", "PlayerSaleOffers"], "fiche")
		textes_lisibles(panneau, "fiche · marché")
	await capturer("calendrier-fiche.png")

	# 5. Courrier « precontrat_approche » : lien « Proposer une prolongation » vers la fiche, onglet Contrat.
	var courrier: Dictionary = {}
	for mail: Dictionary in ClubMail.mails(app.model):
		if str(mail.get("type", "")) == "precontrat_approche": courrier = mail
	verifier(not courrier.is_empty(), "courrier d’approche en Réception")
	verifier(str(courrier.get("nature", "")) == "info" and not bool(courrier.get("arret", true)), "courrier d’information, sans arrêt de « Continuer »")
	verifier(ClubMail.caption(str(courrier.get("ecran", ""))) == "Proposer une prolongation", "lien : " + ClubMail.caption(str(courrier.get("ecran", ""))))
	app.management_ui.immersive_player_tab = 0
	app.selected_player = ""
	ClubMail.open_screen(app, str(courrier.get("ecran", "")), str(courrier.get("joueur", "")))
	await poser(24)
	verifier(app.selected_player == str(attendu.approche.playerId), "le lien ouvre la fiche du joueur approché")
	verifier(int(app.management_ui.immersive_player_tab) == 3, "onglet Contrat ouvert")

	# 6. Écran des ventes : une vente acceptée prend effet au changement de saison (1er juillet), jamais tout de suite.
	# Accord de Léo via le directeur, 30/11 : la fenêtre « Offres reçues » (SalesWindow, SaleOffer_*) est supprimée ; mêmes contrôles
	# (≥ 3 offres affichées, effet au 1er juillet, ni « tout de suite » ni « 1er mai », textes lisibles) sur le flux des affaires :
	# liste des ventes (une ligne par offre) puis écran Offre reçue (pastille « Accord effectif au … »). La phrase de période
	# « Ventes possibles… » n'existe plus : la pastille de départ de l'écran Offre reçue la remplace.
	var Kit = load("res://ui/immersive08/transfert_kit.gd")
	var Pages = load("res://ui/immersive08/recruitment_pages.gd")
	Kit.ouvrir_liste(app, "vente")
	await poser(14)
	var lignes: Array = app.root_content.find_children("Transfert_affaires_ligne_*", "Button", true, false)
	verifier(str(app.management_ui.get("recrutement_page", {}).get("kind", "")) == "affaires", "écran des ventes ouvert (liste des affaires)")
	verifier(lignes.size() >= 3, "offres reçues affichées (%d)" % lignes.size())
	textes_lisibles(app.root_content, "écran des ventes", TAILLE_MIN, true)
	await capturer("calendrier-ventes.png")
	var premiere: Dictionary = Kit.affaire(app, "v:offre-mai-0")
	verifier(not premiere.is_empty(), "offre « offre-mai-0 » dans les affaires")
	if not premiere.is_empty():
		Kit.ouvrir_affaire(app, premiere, {"kind": "affaires"})
		await poser(14)
		var depart := noeud(app, "Transfert_vente_depart")
		var periode := ""
		for n: Node in [depart] + (depart.find_children("*", "Label", true, false) if depart != null else []):
			if n is Label: periode += (n as Label).text + " "
		verifier(periode.contains("1er juil"), "ventes : effet au 1er juillet : " + periode)
		verifier(not periode.to_lower().contains("immédiat") and not periode.contains("1er mai"), "ventes : ni départ immédiat ni « 1er mai » : " + periode)
		# Accord de Léo via le directeur, 30/11 : « période des ventes entière » porté sur la pastille de départ (chaque texte
		# affiché en entier : aucune ligne masquée, aucun texte coupé par des points de suspension).
		var entiere := depart != null
		for n: Node in ([depart] + depart.find_children("*", "Label", true, false)) if depart != null else []:
			if n is Label:
				var l := n as Label
				if l.get_visible_line_count() < l.get_line_count(): entiere = false
				if l.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING and l.autowrap_mode == TextServer.AUTOWRAP_OFF and l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x + 1.0: entiere = false
		verifier(entiere, "période des ventes entière : " + periode)
		textes_lisibles(app.root_content, "écran Offre reçue", TAILLE_MIN, true)
	Pages.fermer(app)
	await poser(6)

	# 7. Réception : « Point mercato » (offres reçues regroupées, lien « Ouvrir · Offres reçues ») et « Échos du mercato »
	# (liste à puces puis « et N autres »).
	var point := await courrier(attendu.point, "calendrier-point-mercato.png", "Point mercato")
	verifier(point.contains("Offres reçues pour nos joueurs :"), "Point mercato : offres reçues regroupées")
	verifier(puces(point) >= 3, "Point mercato : une puce par offre")
	var lien := noeud(app.root_content, "InboxClubMailOpen") as Control
	verifier(lien != null and lien.is_visible_in_tree() and textes_de(lien).to_lower().contains("offres reçues"), "lien « Ouvrir · Offres reçues » : " + ("" if lien == null else textes_de(lien)))
	var echos := await courrier(attendu.echos, "calendrier-echos-mercato.png", "Échos du mercato")
	verifier(puces(echos) == 6, "Échos : six lignes à puces")
	verifier(echos.contains("\net 2 autres\n"), "Échos : « et 2 autres » sur sa ligne")

	# 8. Arrêt de « Continuer » « Effectif trop juste » (arrêt réel du moteur) dans le panneau de Continuer.
	var progression = app.continue_progress
	var court: Dictionary = attendu.court
	verifier(progression != null, "panneau de Continuer")
	if progression != null:
		progression.begin({"date": str(court.get("from", attendu.today))}, false)
		await poser(4)
		progression.finish(court)
		await poser(6)
		verifier(progression.visible, "panneau d’arrêt affiché")
		verifier(progression.title.text == "Effectif trop juste", "titre de l’arrêt : " + progression.title.text)
		verifier(progression.detail.text == str(court.stop.detail) and progression.detail.text.contains("pilier droit"), "détail de l’arrêt : " + progression.detail.text)
		verifier(progression.detail.get_visible_line_count() >= progression.detail.get_line_count(), "détail de l’arrêt entier (%d/%d lignes)" % [progression.detail.get_visible_line_count(), progression.detail.get_line_count()])
		textes_lisibles(progression.card, "panneau d’arrêt")
		# Taille réellement affichée (la carte est mise à l'échelle de la fenêtre).
		var petits: Array[String] = []
		for l: Label in progression.card.find_children("*", "Label", true, false):
			if l.is_visible_in_tree() and not l.text.is_empty() and taille(l) * progression.card.scale.y < TAILLE_MIN - 0.01: petits.append("%s (%.1f px)" % [l.name, taille(l) * progression.card.scale.y])
		verifier(petits.is_empty(), "panneau d’arrêt : textes affichés sous %d px : %s" % [TAILLE_MIN, ", ".join(petits)])
		var ecran := Rect2(Vector2.ZERO, Vector2(root.size))
		var carte: Rect2 = progression.card.get_global_transform() * Rect2(Vector2.ZERO, progression.card.size)
		verifier(ecran.encloses(carte), "carte d’arrêt dans la fenêtre : " + str(carte))
		var zones: Array = []
		for nom: String in ["ContinueProgressSheet", "ContinueProgressTitle", "ContinueProgressDetail", "ContinueProgressBar"]:
			var c := noeud(progression.card, nom) as Control
			if c == null or not c.is_visible_in_tree(): continue
			var r: Rect2 = c.get_global_transform() * Rect2(Vector2.ZERO, c.size)
			verifier(carte.grow(1.0).encloses(r), "panneau d’arrêt : %s dans la carte" % nom)
			for autre: Array in zones: verifier(not (autre[1] as Rect2).grow(-1.0).intersects(r.grow(-1.0)), "panneau d’arrêt : %s ne chevauche pas %s" % [nom, autre[0]])
			zones.append([nom, r])
		await capturer("calendrier-effectif-court.png")
		progression.dismiss()

	# 9. Pré-contrat en clic direct (décision du directeur D6 = A, 30/11) : un clic sur le premier cran envoie
	# `precontract_offer` (mêmes paramètres que l'ancienne fenêtre), sans confirmation ; la vue d'un pré-contrat signé (signé par
	# la préparation, données réelles du moteur) montre l'état et la prime payée après coup. La signature elle-même est vérifiée
	# côté moteur (tests/calendrier-mutations.cjs) : ici les règles du jeu ferment les pré-contrats en septembre.
	var Marche9 = load("res://ui/immersive08/marche_entre_clubs.gd")
	load("res://ui/interclub_market_view.gd").open(app)
	Marche9.ouvrir_precontrat(app, str(attendu.signe.id))
	app._render(false)
	await poser(12)
	var statut := noeud(app, "PreContractStatus") as Control
	verifier(statut != null and statut.is_visible_in_tree() and statut.tooltip_text == str(attendu.signe.label), "état « Pré-contrat signé » : " + ("" if statut == null else statut.tooltip_text))
	verifier(noeud(app, "PreContractPrimePayee") != null, "prime payée (▼) affichée après coup")
	verifier(noeud(app, "PreContractCran_0") == null, "plus de crans une fois signé")
	await capturer("calendrier-precontrat-signe.png")
	Marche9.ouvrir_precontrat(app, str(attendu.devis.id))
	await afficher_devis()
	var cran9 := noeud(app, "PreContractCran_0") as Button
	verifier(cran9 != null and not cran9.disabled, "premier cran cliquable")
	if cran9 != null:
		cran9.pressed.emit()
		var limite := Time.get_ticks_msec() + 30000
		while Time.get_ticks_msec() < limite and (app.waiting or app.last_command != "precontract_offer"): await process_frame
		await poser(8)
		verifier(app.last_command == "precontract_offer", "un clic envoie precontract_offer (aucune étape de plus)")
		verifier(noeud(app, "PreContractConfirmation") == null and noeud(app, "PreContractConfirmationAnnuler") == null, "aucune confirmation")
	load("res://ui/immersive08/recruitment_pages.gd").fermer(app)
	await poser(6)
	print("CALENDRIER ", JSON.stringify({"controles": controles, "failures": echecs}))
	app.closing = true
	app.bridge.stop()
	quit(0 if echecs.is_empty() else 1)
