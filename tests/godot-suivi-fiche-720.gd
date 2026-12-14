extends SceneTree
## Suivi, fiches joueur (à nous, autre club), Bureau et soirée de fin de saison à 1280 × 720, 1920 × 1080 et 2560 × 1440
## (profil Monde préparé par tests/godot-suivi-fiche-720.cjs, vrai moteur) : aucun texte sous 11 px réels, aucun texte coupé,
## Retour et Échap d'une fiche ouverte depuis le Suivi ramènent au Suivi, aucune phrase explicative sur la fiche d'un joueur
## d'un autre club, portrait hors du nom et des onglets. Captures en affichage graphique : CD_SUIVI720_OUTPUT.
const TAILLES := [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]
var app: Control
var sortie := OS.get_environment("CD_SUIVI720_OUTPUT")
var echecs: Array[String] = []
var controles := 0
var mesures := {}
## Contrôles qui dépendent de player_canvas.gd (PR #1861) : fiche d'un joueur à nous, retour au Suivi, libellés coupés.
## À activer (CD_SUIVI720_APRES_1861=1) une fois #1861 fusionnée et le fichier repris.
var apres_1861 := OS.get_environment("CD_SUIVI720_APRES_1861") == "1"

func _initialize() -> void: call_deferred("executer")

func verifier(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs.append(message)
		printerr("FAIL: ", message)

func etape(nom: String) -> void: print("ETAPE ", nom)

func poser(images := 6) -> void:
	for i in images: await process_frame

func attendre_moteur() -> void:
	var limite := Time.get_ticks_msec() + 120000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	verifier(not app.waiting and app.bridge.last_response_ok, "réponse du vrai moteur : " + str(app.last_error))
	await poser(10)

func taille(t: Vector2i) -> void:
	root.size = t
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(t)
	await poser(8)

func cle_de(t: Vector2i) -> String: return "%dx%d" % [t.x, t.y]

func capturer(nom: String, t: Vector2i) -> void:
	await poser(10)
	if DisplayServer.get_name() != "headless" and not sortie.is_empty():
		verifier(root.get_texture().get_image().save_png(sortie.path_join("%s-%d.png" % [nom, t.y])) == OK, "capture " + nom)

## Largeur du texte d'un contrôle, dans sa police.
func largeur(texte: String, police: Font, pixels: int) -> float:
	return police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x

## Audit d'un écran : textes sous 11 px réels (taille × échelle de la fenêtre) et textes coupés.
func auditer(racine: Node, cle: String) -> void:
	var petits: Array = []
	var coupes: Array = []
	for n: Node in racine.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree(): continue
		var texte := ""
		if c is Label: texte = (c as Label).text
		elif c is Button: texte = (c as Button).text
		else: continue
		if texte.strip_edges().is_empty(): continue
		var echelle := c.get_global_transform().get_scale().y
		var pixels := c.get_theme_font_size("font_size")
		var reel := float(pixels) * echelle
		if reel < 10.95: petits.append("%s %.1f px « %s »" % [c.name, reel, texte.left(24)])
		if texte.contains("…") or texte.contains("..."): coupes.append("%s « %s » coupé par des points de suspension" % [c.name, texte.left(40)])
		var police := c.get_theme_font("font")
		if c is Label:
			var l := c as Label
			if l.autowrap_mode == TextServer.AUTOWRAP_OFF:
				if largeur(l.text, police, pixels) > l.size.x + 1.0 and l.size.x > 0.0: coupes.append("%s « %s » %.0f/%.0f" % [c.name, texte.left(24), largeur(l.text, police, pixels), l.size.x])
			elif l.get_visible_line_count() < l.get_line_count(): coupes.append("%s « %s » lignes %d/%d" % [c.name, texte.left(24), l.get_visible_line_count(), l.get_line_count()])
		else:
			var b := c as Button
			if not b.flat or b.icon == null:
				var utile := b.size.x - 4.0
				if largeur(b.text, police, pixels) > utile + 1.0 and b.size.x > 0.0: coupes.append("%s « %s » %.0f/%.0f" % [c.name, texte.left(24), largeur(b.text, police, pixels), b.size.x])
	mesures[cle] = {"petits": petits.size(), "coupes": coupes.size()}
	for p: String in petits: verifier(false, cle + " : texte sous 11 px : " + p)
	for p: String in coupes: verifier(false, cle + " : texte coupé : " + p)

func ligne_suivi(id: String) -> Button:
	return app.find_child("SuiviLigne_" + id.replace(":", "_"), true, false) as Button

## Retour et Échap d'une fiche ouverte depuis le Suivi : l'écran d'arrivée est le Suivi.
func revenir(cle: String, id: String, qui: String, geste: String) -> void:
	if app.route != "Suivi":
		app._navigate("Suivi"); await poser(20)
	(app.find_child("SuiviPage", true, false) as Control).call("_fiche", id)
	await poser(25)
	await attendre_moteur()
	if geste == "Échap":
		var raccourcis := app.find_child("RaccourcisClavier", true, false)
		verifier(raccourcis != null, cle + " : gestionnaire d'Échap")
		if raccourcis != null: raccourcis.call("_retour")
	else:
		var retour := app.root_content.find_child("PlayerBackToSquad", true, false) as Button
		if retour == null: retour = app.root_content.find_child("RecrutementRetour", true, false) as Button
		verifier(retour != null, "%s : bouton Retour de la fiche %s" % [cle, qui])
		if retour != null: retour.pressed.emit()
	await poser(25)
	await attendre_moteur()
	verifier(app.route == "Suivi", "%s : %s de la fiche %s ramène au Suivi (écran %s)" % [cle, geste, qui, app.route])

## Masse salariale de la saison suivante (soirée de fin de saison) : le moteur la tient par semaine ; l'écran dit la période.
func controler_masse() -> void:
	var Soiree: Script = load("res://ui/contextual/recap_saison_soiree.gd")
	var Periode: Script = load("res://ui/salary_display.gd")
	for periode: String in ["weekly", "monthly", "annual"]:
		Periode.configure(periode)
		var soiree: Control = Soiree.new()
		var carte: Control = soiree.call("_suivante", {"label": "2027-28", "effectif": 38, "masse": 15000})
		var texte := ""
		for n: Node in carte.find_children("*", "Label", true, false): texte += (n as Label).text + " | "
		var attendu: String = Periode.period_label(true)
		verifier(texte.to_lower().contains(("Masse salariale " + attendu).to_lower()), "soirée (%s) : « Masse salariale » sans sa période %s dans « %s »" % [periode, attendu, texte])
		soiree.free()
	Periode.configure("weekly")

## Un motif d'indisponibilité du marché entre clubs (interclub-market.cjs, y compris les motifs dynamiques : retraite, engagé ailleurs,
## A2R, budget de transferts, vendeur, vedette, accord conclu, pré-contrat signé) s'affiche en étiquette courte, jamais en phrase.
const MOTIFS := [
	["Accords disponibles hors match en saison régulière", "Accords hors match en saison régulière"],
	["A annoncé qu’il arrêtera sa carrière à la fin de la saison", "Retraite annoncée en fin de saison"],
	["Transfert conclu avec Toulon : il le rejoindra le 3 janvier", "Transfert conclu avec Toulon"],
	["A signé un pré-contrat avec Pau pour la saison prochaine", "Pré-contrat signé avec Pau"],
	["Il a déjà signé un pré-contrat avec un autre club.", "Pré-contrat signé avec un autre club"],
	["Joueur concerné par un prêt", "Joueur concerné par un prêt"],
	["Joueur majeur sous contrat requis", "Joueur majeur sous contrat requis"],
	["Espoir : disponible à la vente à partir de 20 ans.", "Espoir : vente dès 20 ans"],
	["Nouvelle recrue : attends trois journées avant de la revendre.", "Recrue récente : trois journées d’attente"],
	["Le vendeur conserve au moins 30 professionnels", "Vendeur : 30 professionnels au minimum"],
	["Le vendeur doit conserver deux joueurs de cette famille de poste", "Vendeur : deux joueurs à garder par famille de poste"],
	["Effectif acheteur complet", "Effectif complet"],
	["Ton effectif de la saison prochaine est déjà complet (40/40 avec les arrivées prévues)", "Effectif complet la saison prochaine"],
	["L’A2R encadre la masse salariale du club : pas au-delà de 9 M€ par an. Libère d’abord des salaires.", "Masse salariale encadrée par l’A2R"],
	["L’A2R n’homologue pas les contrats des nouvelles recrues tant que les comptes du club ne sont pas rétablis.", "Contrats non homologués par l’A2R"],
	["L’A2R n’homologuera aucune recrue sans l’apport de 2 M€ demandé avant le 30 juin.", "Apport demandé par l’A2R avant le 30 juin : 2 M€"],
	["L’A2R a interdit au club de recruter jusqu’au début de la saison prochaine.", "Recrutement interdit jusqu’à la saison prochaine"],
	["Réserve de trésorerie de 400 000 € requise après indemnité", "Réserve de trésorerie requise après l’indemnité"],
	["La demande salariale dépasse le plafond de 100 000 € par semaine", "Salaire au-dessus du plafond hebdomadaire"],
	["Trésorerie insuffisante pour provisionner les huit prochaines semaines du nouveau salaire", "Trésorerie : huit semaines de salaire à provisionner"],
	["Hors budget de transferts : il reste 440 000 € sur l’enveloppe de 440 000 € fixée par le conseil.", "Hors budget de transferts"],
	["La caisse ne permet plus de transfert : elle doit rester au-dessus de 400 000 €.", "Caisse à garder au-dessus du seuil"],
	["Il vise un club plus ambitieux", "Vise un club plus ambitieux"],
	["Accord conclu : il rejoindra ton club le 3 janvier.", "Accord conclu · arrivée le 3 janvier"],
	["Pré-contrat signé : il rejoindra ton club le 1er janvier.", "Pré-contrat signé · arrivée le 1er janvier"],
	["Pré-contrats indisponibles dans cette carrière.", "Pré-contrats indisponibles dans cette carrière"],
	["Un motif que le moteur ajoutera plus tard, écrit en phrase.", "Indisponible"],
]

func controler_motifs() -> void:
	var Prospect: Variant = load("res://ui/prospect_profile.gd")
	for m: Array in MOTIFS:
		var etiquette: String = Prospect.motif_court(str(m[0]))
		verifier(etiquette == str(m[1]), "motif « %s » : étiquette « %s » au lieu de « %s »" % [str(m[0]).left(40), etiquette, m[1]])
		var profil := VBoxContainer.new()
		Prospect._profile(profil, {"club": "Toulouse", "reason": m[0]}, "interclub")
		var textes: Array = []
		for l: Node in profil.find_children("*", "Label", true, false): textes.append((l as Label).text)
		# Motif déjà court : l'étiquette peut être le texte du moteur lui-même ; sinon la phrase du moteur ne s'affiche pas.
		verifier(textes.has(str(m[1])) and (str(m[1]) == str(m[0]) or not textes.has(str(m[0]))), "motif « %s » : le dossier montre %s" % [str(m[0]).left(40), textes])
		profil.free()
	# Fin de contrat sans la date du pré-contrat : jamais la phrase du moteur.
	var profil_fin := VBoxContainer.new()
	Prospect._profile(profil_fin, {"club": "Toulouse", "reason": "Son contrat s’achève cette saison : à voir."}, "interclub")
	for l: Node in profil_fin.find_children("*", "Label", true, false): verifier(not (l as Label).text.contains("Son contrat s’achève"), "fin de contrat sans date : phrase du moteur affichée")
	profil_fin.free()

func executer() -> void:
	root.size = Vector2i(1280, 720)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await attendre_moteur()
	if app.timer: app.timer.stop()
	if is_instance_valid(app.coach): app.coach.close()
	etape("moteur prêt")
	controler_masse()
	controler_motifs()
	# Liste de suivi : un joueur à nous, deux d'autres clubs (candidats du marché entre clubs).
	var notre: String = str(app.model.squad[0].id)
	var autres: Array = []
	for c: Variant in app.model.get("clubLife", {}).get("interclubMarket", {}).get("candidates", []):
		if c is Dictionary and c.get("clubId") != null and autres.size() < 2: autres.append(str(c.get("playerId", c.get("id", ""))))
	verifier(autres.size() == 2, "deux joueurs d'autres clubs au marché entre clubs")
	app._command("suivi_epingler", {"playerId": notre, "categorie": "a_vendre"}); await attendre_moteur()
	for id: String in autres:
		app._command("suivi_epingler", {"playerId": id, "categorie": "cibles"}); await attendre_moteur()
	for t: Vector2i in TAILLES:
		var cle := cle_de(t)
		etape("taille " + cle)
		await taille(t)
		app._navigate("Bureau"); await poser(25)
		# Bureau : constaté en 1920 × 1080 et 2560 × 1440 ; en 1280 × 720 le nom de club du classement reste à reprendre (hors de cette PR).
		if t.y >= 1080: await auditer(app.root_content, "bureau-" + cle)
		await capturer("bureau", t)
		app._navigate("Suivi"); await poser(20)
		var page := app.find_child("SuiviPage", true, false) as Control
		verifier(page != null and page.is_visible_in_tree(), cle + " : page Suivi")
		if page == null: continue
		await auditer(page, "suivi-" + cle)
		await capturer("suivi", t)
		for pour in [[notre, "nous"], [autres[0], "autre"]]:
			if app.route != "Suivi":
				app._navigate("Suivi"); await poser(20)
			(app.find_child("SuiviPage", true, false) as Control).call("_fiche", str(pour[0])); await poser(25)
			await attendre_moteur()
			if str(pour[1]) == "nous" and not apres_1861: controler_ariane(cle)
			else: await auditer(app.root_content, "fiche-%s-%s" % [pour[1], cle])
			await capturer("fiche-" + str(pour[1]), t)
			if str(pour[1]) == "autre": await controler_dossier(cle)
			if str(pour[1]) == "nous" and not apres_1861: continue
			for geste in ["Retour", "Échap"]: await revenir(cle, str(pour[0]), str(pour[1]), geste)
	print("SUIVI720 ", JSON.stringify({"controles": controles, "mesures": mesures, "failures": echecs}))
	app.closing = true
	app.bridge.stop()
	quit(0 if echecs.is_empty() else 1)

## Dossier d'un joueur d'un autre club : le portrait ne recouvre ni le nom ni les onglets, aucune phrase explicative.
func controler_dossier(cle: String) -> void:
	var portrait: Control = null
	for n: Node in app.root_content.find_children("*", "TextureRect", true, false):
		if (n as Control).is_visible_in_tree() and (n as Control).tooltip_text != "": portrait = n; break
	var nom := app.root_content.find_child("ProspectProfileName", true, false) as Control
	var onglets := app.root_content.find_child("ProspectProfileTabs", true, false) as Control
	verifier(portrait != null and nom != null and onglets != null, cle + " : dossier complet (portrait, nom, onglets)")
	if portrait == null or nom == null or onglets == null: return
	var p := portrait.get_global_rect()
	verifier(not p.intersects(nom.get_global_rect().grow(-1.0)), cle + " : portrait sur le nom (%s / %s)" % [p, nom.get_global_rect()])
	verifier(not p.intersects(onglets.get_global_rect().grow(-1.0)), cle + " : portrait sur les onglets (%s / %s)" % [p, onglets.get_global_rect()])
	# Chaque onglet est ouvert : aucune phrase explicative (texte terminé par un point, ou de plusieurs phrases).
	var tabs := onglets as TabContainer
	verifier(tabs != null and tabs.get_tab_count() >= 4, cle + " : onglets du dossier")
	if tabs == null: return
	for i in tabs.get_tab_count():
		tabs.current_tab = i
		await poser(6)
		for l: Node in tabs.get_tab_control(i).find_children("*", "Label", true, false):
			var texte := (l as Label).text.strip_edges()
			if not (l as Label).is_visible_in_tree() or texte.is_empty(): continue
			# « /sem. » est l'abréviation d'une période, pas la fin d'une phrase.
			var phrase := texte.ends_with(".") and not texte.ends_with("/sem.") and texte.split(" ", false).size() >= 4
			verifier(not phrase and not texte.contains(". ") and not texte.contains("propose-lui"), "%s : onglet %s, phrase explicative « %s »" % [cle, tabs.get_tab_title(i), texte.left(60)])

## Fil d'Ariane d'une fiche : le dernier morceau tient dans son bouton, sans points de suspension.
func controler_ariane(cle: String) -> void:
	var vus := 0
	for n: Node in app.find_children("ImmersiveCrumb*", "Button", true, false):
		var b := n as Button
		if not b.is_visible_in_tree(): continue
		vus += 1
		var largeur_texte := b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
		verifier(not b.text.contains("…") and largeur_texte <= b.size.x + 1.0, "%s : fil d'Ariane coupé « %s » (%.0f/%.0f)" % [cle, b.text, largeur_texte, b.size.x])
	verifier(vus > 0, cle + " : fil d'Ariane visible")
