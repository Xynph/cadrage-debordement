extends SceneTree
## Arrêt « Effectif au 1er juillet » (maquette A', choix de Léo du 14/12/2026) dans le vrai jeu : carrière Monde réelle,
## projection construite avec de vrais joueurs du club (portraits, lettres du staff). Fenêtre TRAITEMENT : corps en cercles
## à la place du fil, trou = cercle pointillé « + », repères ▲/◆ avec mot, « Plus tard » (Échap) puis « Après le 1er
## juillet → », « Calendrier → » et la croix, rien de coupé à 1280×720 ni à 1920×1080, texte lisible, ni bulle ni phrase.
## « Après le 1er juillet → » ouvre le Planificateur sur la saison prochaine. Un autre arrêt garde le fil et « Fermer ».
## CD_EFFECTIF_CAPTURES=<dossier> (rendu graphique) : captures 1280×720 et 1920×1080.
const Flow = preload("helpers/contextual_flow.gd")
const Charte = preload("res://ui/charte.gd")
var app: Control
var failures: Array[String] = []
var checks := 0

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: " + message)

func settle(frames := 8) -> void:
	for frame in frames: await process_frame

func wait_idle(limit_ms := 180000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func finish() -> void:
	print("EFFECTIF AU 1ER JUILLET : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	if app != null: app.bridge.stop()
	quit(0 if failures.is_empty() else 1)

func resolution(taille: Vector2i) -> void:
	root.size = taille
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
	await settle(10)

func capture(nom: String) -> void:
	var dossier := OS.get_environment("CD_EFFECTIF_CAPTURES")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(dossier.path_join(nom + ".png")) == OK, "Capture : " + nom)

func vivant(parent: Node, motif: String) -> Control:
	for n: Node in parent.find_children(motif, "", true, false):
		if n is Control and (n as Control).is_visible_in_tree() and not n.is_queued_for_deletion(): return n
	return null

## Vrai clic de souris au centre d'une commande.
func cliquer(c: Control) -> void:
	var centre := c.get_global_rect().get_center()
	var move := InputEventMouseMotion.new()
	move.position = centre
	move.global_position = centre
	Input.parse_input_event(move)
	await settle(3)
	for appui: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = appui
		e.position = centre
		e.global_position = centre
		Input.parse_input_event(e)
		await settle(3)

func joueur(i: int) -> Dictionary:
	var effectif: Array = app.model.get("squad", [])
	var p: Dictionary = effectif[i % effectif.size()]
	return {"id": str(p.id), "nom": str(p.name)}

## Projection fabriquée avec de vrais joueurs : un trou à la 3e ligne, deux postes justes, des départs.
func projection() -> Dictionary:
	var a := joueur(2)
	var b := joueur(5)
	var c := joueur(9)
	var d := joueur(12)
	var e := joueur(15)
	var f := joueur(18)
	var g := joueur(21)
	var h := joueur(24)
	return {
		"bascule": "2027-07-01", "jours": 42, "saison": 1,
		"total": {"aujourdhui": 36, "juillet": 34}, "trous": 1, "justes": 2,
		"partants": [{"id": a.id, "nom": a.nom, "pos": "Talonneur", "motif": "fin"}, {"id": b.id, "nom": b.nom, "pos": "Pilier gauche", "motif": "retraite"}, {"id": g.id, "nom": g.nom, "pos": "Centre", "motif": "vente"}],
		"arrivants": [{"id": h.id, "nom": h.nom, "pos": "Ailier", "source": "transfert"}],
		"autres": 0, "joueurs": {},
		"bandes": [
			{"id": "troisieme-ligne", "nom": "3e ligne aile", "sigle": "3L", "numeros": [6, 7], "titulaires": 2, "repere": "trou", "couverture": 1, "manque": 1,
				"partent": [{"id": b.id, "nom": b.nom, "motif": "retraite"}], "restent": [c.id], "arrivent": [], "jeunes": []},
			{"id": "talonneur", "nom": "Talonneur", "sigle": "T", "numeros": [2], "titulaires": 1, "repere": "juste", "couverture": 1, "manque": 0,
				"partent": [{"id": a.id, "nom": a.nom, "motif": "fin"}], "restent": [d.id], "arrivent": [], "jeunes": [f.id]},
			{"id": "pilier-gauche", "nom": "Pilier gauche", "sigle": "PG", "numeros": [1], "titulaires": 1, "repere": "juste", "couverture": 1, "manque": 0,
				"partent": [], "restent": [e.id], "arrivent": [], "jeunes": []},
		],
	}

func etendue(fenetre: Control, cle: String) -> void:
	var cadre: Rect2 = fenetre.card.get_global_rect().grow(1.0)
	var echelle: float = fenetre.card.scale.x
	for l: Label in fenetre.card.find_children("*", "Label", true, false):
		if not l.is_visible_in_tree() or l.is_queued_for_deletion() or l.text.is_empty(): continue
		check(cadre.encloses(l.get_global_rect()), "%s : « %s » dans la fenêtre" % [cle, l.text])
		var taille := float(l.get_theme_font_size("font_size")) * echelle
		check(taille >= 11.0, "%s : « %s » lisible (%.1f px)" % [cle, l.text, taille])
	var corps := vivant(fenetre.card, "EffectifJuilletCorps")
	# Les portraits arrivent par tranches (portrait_loader) : sur une machine lente certains arrivent après le contrôle. On les
	# fait tous arriver avant de compter les bulles, pour que le contrôle ne dépende plus de la vitesse du poste.
	preload("res://ui/portrait_loader.gd").flush()
	if corps != null:
		for c: Control in corps.find_children("*", "Control", true, false):
			check(c.tooltip_text.is_empty(), "%s : aucune bulle (%s)" % [cle, c.name])
	check(corps != null and cadre.encloses(corps.get_global_rect()), "%s : corps entier dans la fenêtre" % cle)
	var pied := vivant(fenetre.card, "ContinueProgressFooter")
	if corps != null and pied != null: check(corps.get_global_rect().end.y <= pied.get_global_rect().position.y + 1.0, "%s : le corps ne passe pas sous le pied (%.0f > %.0f)" % [cle, corps.get_global_rect().end.y, pied.get_global_rect().position.y])

## Un portrait qui arrive après coup (chargement progressif, poste lent) ne ramène pas de bulle : joueur jamais vu, donc pas en cache.
func controler_portrait_tardif() -> void:
	var visage: Control = load("res://ui/effectif_juillet_corps.gd")._visage({"id": "zz-portrait-tardif", "name": "Zed Tardif", "portraitIndex": 3}, "Zed Tardif", Color.TRANSPARENT, false)
	root.add_child(visage)
	await settle(2)
	preload("res://ui/portrait_loader.gd").flush()
	var bulles := 0
	for c: Control in visage.find_children("*", "Control", true, false):
		if not c.tooltip_text.is_empty(): bulles += 1
	check(bulles == 0, "Portrait arrivé après coup : aucune bulle (%d)" % bulles)
	visage.queue_free()

## Beaucoup de départs : ce que le joueur lit (visages de mouvement dans les bandes, mouvements nommés dans « Aussi », « +n autres »)
## s'additionne exactement aux mouvements réels (départs + arrivants), chacun compté une seule fois.
func controler_nombres() -> void:
	var departs: Array = []
	var bandes: Array = []
	var motifs := ["fin", "retraite", "vente", "libre"]
	for poste in 4:
		var partent: Array = []
		for k in 6:
			var j := joueur(poste * 6 + k)
			var d := {"id": j.id, "nom": j.nom, "pos": "x", "motif": motifs[(poste + k) % 4]}
			departs.append(d)
			partent.append({"id": j.id, "nom": j.nom, "motif": d.motif})
		bandes.append({"id": "poste%d" % poste, "nom": "Poste %d" % poste, "sigle": "P", "numeros": [1 + poste], "titulaires": 1, "repere": "trou", "couverture": 0, "manque": 1, "partent": partent, "restent": [], "arrivent": [], "jeunes": []})
	# Un départ de plus que les bandes ne montrent, sans bande (autre poste), et des arrivées hors des bandes.
	for k in 9:
		var j := joueur(24 + k)
		departs.append({"id": j.id, "nom": j.nom, "pos": "x", "motif": "fin"})
	var arrivants: Array = []
	for k in 5: arrivants.append({"id": joueur(34 + k).id, "nom": joueur(34 + k).nom, "pos": "x", "source": "pret" if k == 0 else "transfert"})
	var postes: Array = bandes.duplicate()
	postes.append({"id": "centre", "nom": "Centre", "sigle": "C", "repere": "juste"})
	var p := {"total": {"aujourdhui": 40, "juillet": 40 - departs.size() + arrivants.size()}, "trous": 4, "justes": 1, "partants": departs, "arrivants": arrivants, "bandes": bandes, "postes": postes, "joueurs": {}}
	var corps: Control = load("res://ui/effectif_juillet_corps.gd").construire(p, app.model)
	var mots := ["FIN", "RETRAITE", "VENDU", "PRÉ-CONTRAT", "ARRIVE", "RETOUR"]
	var visages := corps.find_children("EffectifJuilletMot", "Label", true, false).filter(func(l: Node): return (l as Label).text in mots).size()
	var nommes := corps.find_children("EffectifJuilletAussiMouvement_*", "HBoxContainer", true, false).size()
	var plus := 0
	var etiquette := corps.find_child("EffectifJuilletAussiPlus", true, false)
	if etiquette != null: plus = int((etiquette as Label).text.get_slice(" ", 0).trim_prefix("+"))
	var reels := departs.size() + arrivants.size()
	check(visages + nommes + plus == reels, "Nombres : %d visages de mouvement + %d nommés + %d « autres » = %d mouvements réels" % [visages, nommes, plus, reels])
	check(int(p.total.juillet) == int(p.total.aujourdhui) - departs.size() + arrivants.size(), "Nombres : le total affiché se vérifie (40 − %d + %d)" % [departs.size(), arrivants.size()])
	check(corps.find_child("EffectifJuilletPosteCache_centre", true, false) != null, "Nombres : le poste juste sans bande est nommé (Centre)")
	corps.queue_free()

## Joueur polyvalent : il part et tombe dans plusieurs postes affichés (le moteur le met dans le `partent` de chacun). Il n'est montré
## qu'une fois, avec une seule lettre (celle de sa fiche : Niveau), et les mouvements lus restent égaux aux mouvements réels.
func controler_polyvalents() -> void:
	var bourdon := joueur(3)
	var autre := joueur(7)
	var postes: Array = []
	for k in 3:
		var partent: Array = [{"id": bourdon.id, "nom": bourdon.nom, "motif": "fin"}]
		if k == 1: partent.append({"id": autre.id, "nom": autre.nom, "motif": "retraite"})
		postes.append({"id": "poste%d" % k, "nom": "Poste %d" % k, "sigle": "P", "numeros": [6 + k], "titulaires": 1, "repere": "trou", "couverture": 0, "manque": 1, "partent": partent, "restent": [], "arrivent": [], "jeunes": []})
	var p := {"total": {"aujourdhui": 30, "juillet": 28}, "trous": 3, "justes": 0, "partants": [{"id": bourdon.id, "nom": bourdon.nom, "pos": "x", "motif": "fin"}, {"id": autre.id, "nom": autre.nom, "pos": "x", "motif": "retraite"}], "arrivants": [], "bandes": postes, "postes": postes, "joueurs": {}}
	var corps: Control = load("res://ui/effectif_juillet_corps.gd").construire(p, app.model)
	var visages := corps.find_children("EffectifJuilletJoueur_*", "VBoxContainer", true, false)
	check(visages.size() == 2, "Polyvalent : 2 joueurs montrés pour 2 départs réels (%d)" % visages.size())
	var bourdons := visages.filter(func(v: Node): return str(v.name).contains(str(bourdon.id).validate_node_name()))
	check(bourdons.size() == 1, "Polyvalent : montré une seule fois malgré trois postes (%d)" % bourdons.size())
	var notes := corps.find_children("EffectifJuilletNote", "Panel", true, false)
	check(notes.size() <= visages.size(), "Une seule lettre par joueur (%d lettres pour %d joueurs)" % [notes.size(), visages.size()])
	var fiche: Dictionary = load("res://ui/notation_staff.gd").lettre_niveau(app.model, app.model.squad[3], true)
	var lue := ""
	for n: Node in bourdons[0].find_children("EffectifJuilletNote", "Panel", true, false): lue = str(n.get_meta("lettre", ""))
	check(lue == load("res://ui/notation_staff.gd").texte_note(fiche), "La lettre lue = celle de la fiche (%s / %s)" % [lue, load("res://ui/notation_staff.gd").texte_note(fiche)])
	corps.queue_free()

## Directeur sportif : une fin de contrat qu'il n'a pas encore tranchée porte son mot, et le total est un plancher (« + ») ; un prêt fini
## se lit « FIN DE PRÊT ». La lecture ne dit rien de sa décision.
func controler_directeur() -> void:
	var a := joueur(4)
	var b := joueur(8)
	var c := joueur(11)
	var base := {"total": {"aujourdhui": 30, "juillet": 28}, "ouverts": 1, "trous": 1, "justes": 0, "autres": 0, "joueurs": {}, "arrivants": [],
		"partants": [{"id": a.id, "nom": a.nom, "pos": "Arrière", "motif": "fin", "ds": true}, {"id": b.id, "nom": b.nom, "pos": "Arrière", "motif": "pret"}, {"id": c.id, "nom": c.nom, "pos": "Arrière", "motif": "fin", "voulu": true}],
		"bandes": [{"id": "arriere", "nom": "Arrière", "sigle": "AR", "numeros": [15], "titulaires": 1, "repere": "trou", "couverture": 0, "manque": 1,
			"partent": [{"id": a.id, "nom": a.nom, "motif": "fin", "ds": true}, {"id": b.id, "nom": b.nom, "motif": "pret"}, {"id": c.id, "nom": c.nom, "motif": "fin", "voulu": true}], "restent": [], "arrivent": [], "jeunes": []}]}
	var corps: Control = load("res://ui/effectif_juillet_corps.gd").construire(base, app.model)
	check(texte_juillet(corps, "EffectifJuilletJuillet") == "28+", "Directeur sportif : le total de juillet est un plancher « 28+ » (%s)" % texte_juillet(corps, "EffectifJuilletJuillet"))
	var mots: Array = corps.find_children("EffectifJuilletMot", "Label", true, false).map(func(l: Node) -> String: return (l as Label).text)
	check(mots.has("DIR. SPORTIF") and mots.has("FIN DE PRÊT") and mots.has("À PROLONGER") and not mots.has("FIN"), "Mots des départs : DIR. SPORTIF (fin ouverte), À PROLONGER (choix du récap), FIN DE PRÊT (%s)" % str(mots))
	corps.queue_free()
	var sans: Dictionary = base.duplicate(true)
	sans.ouverts = 0
	sans.partants[0].erase("ds")
	sans.bandes[0].partent[0].erase("ds")
	sans.partants.pop_back()
	sans.bandes[0].partent.pop_back()
	var corps2: Control = load("res://ui/effectif_juillet_corps.gd").construire(sans, app.model)
	check(texte_juillet(corps2, "EffectifJuilletJuillet") == "28", "Rien d'ouvert : le total reste « 28 »")
	var mots2: Array = corps2.find_children("EffectifJuilletMot", "Label", true, false).map(func(l: Node) -> String: return (l as Label).text)
	check(mots2.has("FIN"), "Fin de contrat tranchée : « FIN » (%s)" % str(mots2))
	corps2.queue_free()

func texte_juillet(corps: Node, nom: String) -> String:
	var l := corps.find_child(nom, true, false)
	return (l as Label).text if l is Label else ""

func run() -> void:
	create_timer(300.0).timeout.connect(func():
		check(false, "Blocage : test non terminé en 300 s")
		finish())
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	app._command("new_career", {"mode": "world-champ", "club": 9, "start": "premiers-clubs"})
	await wait_idle()
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach): app.coach.close()
	var guidage := app.get_node_or_null("GabiGuidage")
	if guidage != null and guidage.has_method("lever_spot"): guidage.lever_spot()
	if guidage != null: guidage.queue_free()
	app._navigate("Bureau")
	await settle(6)
	var fenetre: Control = app.continue_progress
	var jour := str(app.model.meta.calendarToday)
	var arret := {"kind": "info", "label": "Effectif au 1er juillet", "detail": "36 → 34 joueurs", "type": "effectif_juillet", "nature": "info", "palier": 42, "projection": projection()}
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		await resolution(taille)
		var cle := "%dx%d" % [taille.x, taille.y]
		fenetre.begin({"date": jour, "model": app.model}, false)
		fenetre.finish({"to": jour, "stop": arret}, app.model)
		await settle(14)
		check(fenetre.title.text == "Effectif au 1er juillet" and fenetre.title.is_visible_in_tree(), "%s : motif « Effectif au 1er juillet » (%s)" % [cle, fenetre.title.text])
		check(not fenetre.detail.visible, "%s : pas de second « 36 → 31 joueurs » sous le motif" % cle)
		check(vivant(fenetre.card, "EffectifJuilletAujourdhui").text == "36" and vivant(fenetre.card, "EffectifJuilletJuillet").text == "34", "%s : le total 36 → 34, une seule fois, en grand" % cle)
		check(fenetre._lien_juillet.get_theme_stylebox("normal").bg_color == Charte.OR, "%s : « Après le 1er juillet → » = l'action principale, seul aplat doré" % cle)
		check(vivant(fenetre.card, "EffectifJuilletCorps") != null, "%s : corps de l'arrêt présent" % cle)
		check(not fenetre._fil_corps.visible, "%s : fil caché" % cle)
		check(not fenetre._lien_reception.visible and fenetre._lien_juillet.visible and fenetre._lien_calendrier.visible, "%s : liens du pied (Après le 1er juillet, Calendrier)" % cle)
		check(fenetre._halt_texte.text == "Plus tard" and fenetre._halt_touche.text == "Échap" and fenetre._halt_touche.visible, "%s : « Plus tard » et la touche Échap" % cle)
		check(fenetre.halt_button.has_focus(), "%s : focus d'ouverture sur « Plus tard »" % cle)
		check(fenetre.visible and fenetre._closing.is_stopped(), "%s : la fenêtre reste ouverte (aucune fermeture automatique)" % cle)
		check(vivant(fenetre.card, "EffectifJuilletRepere_trou") != null and vivant(fenetre.card, "EffectifJuilletRepere_juste") != null, "%s : repères ▲ trou et ◆ justes" % cle)
		check(vivant(fenetre.card, "EffectifJuilletRepereTexte_trou").text.contains("▲") and vivant(fenetre.card, "EffectifJuilletRepereTexte_trou").text.contains("trou"), "%s : repère trou = forme + mot" % cle)
		check(vivant(fenetre.card, "EffectifJuilletRepereTexte_juste").text.contains("◆") and vivant(fenetre.card, "EffectifJuilletRepereTexte_juste").text.contains("justes"), "%s : repère juste = forme + mot (2 justes)" % cle)
		check(vivant(fenetre.card, "EffectifJuilletTrou_troisieme-ligne_0") != null, "%s : trou = cercle pointillé « + » à la 3e ligne" % cle)
		check(vivant(fenetre.card, "EffectifJuilletBande_troisieme-ligne") != null and vivant(fenetre.card, "EffectifJuilletBande_talonneur") != null and vivant(fenetre.card, "EffectifJuilletBande_pilier-gauche") != null, "%s : trois bandes de poste" % cle)
		# Chaque nombre affiché correspond à ce qui est listé : « AUSSI » sans compte, les deux noms (un départ, une arrivée) nommés.
		var aussi := vivant(fenetre.card, "EffectifJuilletAussi")
		check(aussi != null, "%s : « Aussi » : les autres mouvements" % cle)
		if aussi != null:
			var noms := aussi.find_children("*", "Label", true, false).filter(func(l: Node): return not (l as Label).text.is_empty())
			check((noms[0] as Label).text == "AUSSI", "%s : « AUSSI » sans nombre devant" % cle)
			var pilules := aussi.find_children("*", "PanelContainer", true, false).size()
			check(pilules == 2, "%s : deux mouvements nommés (%d) : un départ, une arrivée" % [cle, pilules])
			for l: Node in noms: check(not (l as Label).text.is_valid_int(), "%s : aucun compte isolé dans « Aussi » (%s)" % [cle, (l as Label).text])
		check(vivant(fenetre.card, "EffectifJuilletBandeCompte") == null, "%s : pas de compte à côté du titre d'un poste" % cle)
		var notes: int = fenetre.card.find_children("EffectifJuilletNote*", "", true, false).size()
		check(notes >= 4, "%s : une lettre du staff par joueur (%d)" % [cle, notes])
		etendue(fenetre, cle)
		await capture("arret-" + cle)
		# Ordre du clavier et de la manette : Plus tard, Après le 1er juillet, Calendrier, croix, puis retour.
		check(fenetre.halt_button.get_node(fenetre.halt_button.focus_next) == fenetre._lien_juillet, "%s : Tab : Plus tard → Après le 1er juillet" % cle)
		check(fenetre._lien_juillet.get_node(fenetre._lien_juillet.focus_next) == fenetre._lien_calendrier, "%s : Tab : → Calendrier" % cle)
		check(fenetre._lien_calendrier.get_node(fenetre._lien_calendrier.focus_next) == fenetre.close_button, "%s : Tab : → croix" % cle)
		check(fenetre.close_button.get_node(fenetre.close_button.focus_next) == fenetre.halt_button, "%s : Tab : croix → Plus tard" % cle)
		fenetre.dismiss()
		await settle(4)
	# Confirmation au moteur : seulement quand la fenêtre est réellement ouverte à l'arrivée. Fermée pendant l'avance (croix, Échap,
	# clic sur une ligne du fil), rien n'est confirmé : l'alerte reste due côté moteur.
	fenetre.begin({"date": jour, "model": app.model}, false)
	fenetre.finish({"to": jour, "stop": arret}, app.model)
	await settle(8)
	check(fenetre.alerte_vue_palier == 42, "Alerte montrée : palier 42 à confirmer au moteur (%d)" % fenetre.alerte_vue_palier)
	var charge: Dictionary = load("res://main_moteur.gd").continue_payload(app, jour)
	check(charge.stops.get("alerteVue", -1) == 42, "Alerte montrée : confirmée dans l'appui suivant sur Continuer (stops.alerteVue)")
	fenetre.dismiss()
	fenetre.begin({"date": jour, "model": app.model}, false)
	fenetre.request_stop()
	fenetre.finish({"to": jour, "stop": arret}, app.model)
	await settle(8)
	check(not fenetre.visible and fenetre.alerte_vue_palier == -1, "Fenêtre fermée pendant l'avance : rien à confirmer (%d)" % fenetre.alerte_vue_palier)
	check(not load("res://main_moteur.gd").continue_payload(app, jour).stops.has("alerteVue"), "Fenêtre fermée : aucune confirmation envoyée, l'alerte reste due")
	await controler_portrait_tardif()
	controler_nombres()
	controler_polyvalents()
	controler_directeur()
	# Échap = « Plus tard » : la fenêtre se ferme.
	await resolution(Vector2i(1280, 720))
	fenetre.begin({"date": jour, "model": app.model}, false)
	fenetre.finish({"to": jour, "stop": arret}, app.model)
	await settle(8)
	var echap := InputEventKey.new()
	echap.keycode = KEY_ESCAPE
	echap.pressed = true
	Input.parse_input_event(echap)
	await settle(6)
	check(not fenetre.visible, "Échap ferme l'arrêt (« Plus tard »)")
	# « Après le 1er juillet → » : le Planificateur sur la saison prochaine.
	fenetre.begin({"date": jour, "model": app.model}, false)
	fenetre.finish({"to": jour, "stop": arret}, app.model)
	await settle(8)
	await cliquer(fenetre._lien_juillet)
	await settle(14)
	check(not fenetre.visible, "« Après le 1er juillet → » (vrai clic) ferme l'arrêt")
	check(str(app.route) == "Effectif" and int(app.management_ui.roster.get("immersive_tab", -1)) == 4 and int(app.management_ui.roster.get("plan_saison", -1)) == 1, "« Après le 1er juillet → » : Effectif, Planificateur, saison prochaine (%s, %s)" % [app.route, str(app.management_ui.roster.get("plan_saison"))])
	check(int(app.management_ui.roster.get("plan_mode", 0)) == 1 and vivant(app, "PlanJuilletTableau") != null, "« Après le 1er juillet → » ouvre le mode « Après le 1er juillet » (tableau de l'effectif de la bascule)")
	var prochaine := vivant(app, "PlanSaisonFond1")
	var actuelle := vivant(app, "PlanSaisonFond0")
	check(prochaine != null and actuelle != null, "Planificateur affiché avec ses trois saisons")
	if prochaine != null and actuelle != null:
		check((prochaine as Panel).get_theme_stylebox("panel").bg_color == Charte.CREME and (actuelle as Panel).get_theme_stylebox("panel").bg_color != Charte.CREME, "Planificateur : la saison PROCHAINE est la saison choisie (pastille crème)")
	await capture("planificateur-prochaine-1280x720")
	# Un autre arrêt garde le fil, « Fermer » et le lien Réception.
	app._navigate("Bureau")
	await settle(6)
	fenetre.begin({"date": jour, "model": app.model}, false)
	fenetre.finish({"to": jour, "stop": {"kind": "info", "label": "Veille de match", "detail": "Demain.", "type": "veille", "nature": "info"}}, app.model)
	fenetre._closing.stop()
	await settle(8)
	check(fenetre._fil_corps.visible and not fenetre._corps_juillet.visible and fenetre._lien_reception.visible and not fenetre._lien_juillet.visible, "Autre arrêt : fil, Réception, pas de lien Après le 1er juillet")
	check(fenetre._halt_texte.text == "Fermer" and not fenetre._halt_touche.visible, "Autre arrêt : « Fermer » sans touche")
	fenetre.dismiss()
	# Nouvelle carrière après une alerte montrée : la confirmation de l'ancienne carrière ne suit jamais dans la nouvelle.
	app._navigate("Bureau")
	await settle(4)
	fenetre.begin({"date": jour, "model": app.model}, false)
	fenetre.finish({"to": jour, "stop": arret}, app.model)
	await settle(6)
	check(fenetre.alerte_vue_palier == 42, "Avant la nouvelle carrière : confirmation en attente (%d)" % fenetre.alerte_vue_palier)
	fenetre.dismiss()
	app._command("new_career", {"mode": "world-champ", "club": 9, "start": "premiers-clubs"})
	await wait_idle()
	check(fenetre.alerte_vue_palier == -1, "Nouvelle carrière : confirmation remise à zéro (%d)" % fenetre.alerte_vue_palier)
	check(not load("res://main_moteur.gd").continue_payload(app, str(app.model.meta.calendarToday)).stops.has("alerteVue"), "Nouvelle carrière : le premier Continuer n'envoie aucune confirmation")
	finish()
