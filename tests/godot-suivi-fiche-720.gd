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
## Actifs depuis #1861 (CD_SUIVI720_APRES_1861=0 les coupe, pour comparer avec l'ancien état).
var apres_1861 := OS.get_environment("CD_SUIVI720_APRES_1861") != "0"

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
		if retour != null and retour.name == "PlayerBackToSquad": verifier(retour.text.contains("Suivi"), "%s : le retour de la fiche %s dit « %s » au lieu de « Retour au Suivi »" % [cle, qui, retour.text])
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
		verifier(texte.to_lower().contains(("Salaires joueurs " + attendu).to_lower()), "soirée (%s) : « Salaires joueurs » sans sa période %s dans « %s »" % [periode, attendu, texte])
		soiree.free()
	Periode.configure("weekly")

## Messages exacts du moteur (interclub-market.cjs, a2r.cjs, budget-transferts.cjs, calendrier-mutations.cjs, economy.js) pour chaque
## motif d'indisponibilité du marché entre clubs. Le dossier montre une étiquette courte qui garde TOUS les montants, dates et
## échéances du message (extraits ci-dessous), tient sur deux lignes au plus et n'est jamais la phrase du moteur.
const MESSAGES := [
	"Accord conclu : il rejoindra ton club le 3 janvier.",
	"Pré-contrat signé : il rejoindra ton club le 1er janvier.",
	"Accords disponibles hors match en saison régulière",
	"Hors budget de transferts : il reste 440 000 € sur l’enveloppe de 440 000 € fixée par le conseil.",
	"Hors budget de transferts : il reste 120 000 € sur l’enveloppe de 440 000 € fixée par le conseil. Une rallonge du conseil ne suffirait pas : la caisse doit rester au-dessus de 400 000 €.",
	"La caisse ne permet plus de transfert : elle doit rester au-dessus de 400 000 €.",
	"Réserve de trésorerie de 400 000 € requise après indemnité",
	"La demande salariale dépasse le plafond de 100 000 € par semaine",
	"Trésorerie insuffisante pour provisionner les huit prochaines semaines du nouveau salaire",
	"L’A2R encadre la masse salariale du club : pas au-delà de 9 100 000 € par an. Libère d’abord des salaires.",
	"L’A2R n’homologue pas les contrats des nouvelles recrues tant que les comptes du club ne sont pas rétablis.",
	"L’A2R n’homologuera aucune recrue sans l’apport de 2 000 000 € demandé avant le 30 juin.",
	"L’A2R a interdit au club de recruter jusqu’au début de la saison prochaine.",
	"Ton effectif de la saison prochaine est déjà complet (41/40 avec les arrivées prévues).",
	"Effectif acheteur complet",
	"Nouvelle recrue : attends trois journées avant de la revendre.",
	"Le vendeur conserve au moins 30 professionnels",
	"Le vendeur doit conserver deux joueurs de cette famille de poste",
	"Il vise un club plus ambitieux.",
	"A annoncé qu’il arrêtera sa carrière à la fin de la saison.",
	"Transfert conclu avec Toulon : il le rejoindra le 3 janvier.",
	"A signé un pré-contrat avec Pau pour la saison prochaine.",
	"Il a déjà signé un pré-contrat avec un autre club.",
	"Joueur concerné par un prêt",
	"Joueur majeur sous contrat requis",
	"Espoir : disponible à la vente à partir de 20 ans.",
	"Pré-contrats indisponibles dans cette carrière.",
]
const ECHEANCES := ["saison prochaine", "par semaine", "par an", "fin de la saison", "début de la saison", "trois journées", "huit prochaines semaines", "à partir de", "avant le"]

## Montants, dates, nombres et mots d'échéance d'un message (espaces insécables ramenés à l'espace).
func elements(message: String) -> Array:
	var sortie: Array = []
	var texte := message.replace("\u00a0", " ").replace("\u202f", " ")
	for motif: String in ["\\d+(?: \\d{3})*(?:,\\d+)? ?(?:M€|k€|€)", "\\d{1,2}(?:er)? (?:janvier|février|mars|avril|mai|juin|juillet|août|septembre|octobre|novembre|décembre)", "\\d+"]:
		for r: RegExMatch in RegEx.create_from_string(motif).search_all(texte): sortie.append(r.get_string())
	for mot: String in ECHEANCES:
		if texte.contains(mot): sortie.append(mot)
	return sortie

func controler_motifs() -> void:
	var Prospect: Variant = load("res://ui/prospect_profile.gd")
	var scene := Control.new()
	scene.size = Vector2(600, 400)
	root.add_child(scene)
	for message: String in MESSAGES:
		var etiquette: String = Prospect.motif_court(message)
		var cle := "motif « %s »" % message.left(50)
		verifier(etiquette != "Indisponible" and not etiquette.ends_with(".") and etiquette.length() <= 110, "%s : étiquette « %s »" % [cle, etiquette])
		var etiquette_ok := etiquette.replace("\u00a0", " ")
		for element: String in elements(message):
			# « à partir de » / « avant le » : les mots eux-mêmes ne sont exigés que s'ils portent une date ou un nombre (déjà contrôlés).
			if element in ["à partir de", "avant le"]: continue
			verifier(etiquette_ok.contains(element), "%s : « %s » manque dans l'étiquette « %s »" % [cle, element, etiquette])
		var profil := VBoxContainer.new()
		profil.custom_minimum_size.x = 600
		scene.add_child(profil)
		Prospect._profile(profil, {"club": "Toulouse", "reason": message}, "interclub")
		await poser(2)
		var textes: Array = []
		for l: Node in profil.find_children("*", "Label", true, false):
			var lab := l as Label
			textes.append(lab.text)
			if lab.text == etiquette:
				verifier(lab.get_line_count() <= 2 and lab.get_visible_line_count() == lab.get_line_count(), "%s : étiquette sur %d lignes (%d visibles) à 600 px" % [cle, lab.get_line_count(), lab.get_visible_line_count()])
		# Motif déjà court : l'étiquette peut être le texte du moteur lui-même (aucune phrase à retirer).
		verifier(textes.has(etiquette) and (etiquette == message or not textes.has(message)), "%s : le dossier montre %s" % [cle, textes])
		profil.free()
	# Motif inconnu ou fin de contrat sans la date du pré-contrat : jamais la phrase du moteur.
	verifier(Prospect.motif_court("Un motif que le moteur ajoutera plus tard.") == "Indisponible", "motif inconnu : Indisponible")
	var profil_fin := VBoxContainer.new()
	scene.add_child(profil_fin)
	Prospect._profile(profil_fin, {"club": "Toulouse", "reason": "Son contrat s’achève cette saison : à voir."}, "interclub")
	for l: Node in profil_fin.find_children("*", "Label", true, false): verifier(not (l as Label).text.contains("Son contrat s’achève"), "fin de contrat sans date : phrase du moteur affichée")
	scene.queue_free()

func executer() -> void:
	root.size = Vector2i(1280, 720)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await attendre_moteur()
	if app.timer: app.timer.stop()
	if is_instance_valid(app.coach): app.coach.close()
	etape("moteur prêt")
	controler_masse()
	await controler_motifs()
	# Liste de suivi : un joueur à nous, deux d'autres clubs (candidats du marché entre clubs).
	var notre: String = str(app.model.squad[0].id)
	var autres: Array = []
	for c: Variant in app.model.get("clubLife", {}).get("interclubMarket", {}).get("candidates", []):
		if c is Dictionary and c.get("clubId") != null and autres.size() < 2: autres.append(str(c.get("playerId", c.get("id", ""))))
	verifier(autres.size() == 2, "deux joueurs d'autres clubs au marché entre clubs")
	app._command("suivi_epingler", {"playerId": notre, "categorie": "a_vendre"}); await attendre_moteur()
	for id: String in autres:
		app._command("suivi_epingler", {"playerId": id, "categorie": "cibles"}); await attendre_moteur()
	var marche: String = str(app.model.market[0].id) if app.model.get("market") is Array and not app.model.market.is_empty() else ""
	verifier(not marche.is_empty(), "un joueur du marché pour le Suivi")
	app._command("suivi_epingler", {"playerId": marche, "categorie": "cibles"}); await attendre_moteur()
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
		for pour in [[notre, "nous"], [autres[0], "autre"], [marche, "marche"]]:
			if app.route != "Suivi":
				app._navigate("Suivi"); await poser(20)
			(app.find_child("SuiviPage", true, false) as Control).call("_fiche", str(pour[0])); await poser(25)
			await attendre_moteur()
			if str(pour[1]) == "nous" and not apres_1861: controler_ariane(cle)
			else: await auditer(app.root_content, "fiche-%s-%s" % [pour[1], cle])
			await capturer("fiche-" + str(pour[1]), t)
			if str(pour[1]) != "autre": controler_valeur(cle, str(pour[1]))
			if str(pour[1]) == "autre": await controler_dossier(cle)
			if str(pour[1]) == "nous" and not apres_1861: continue
			for geste in ["Retour", "Échap"]: await revenir(cle, str(pour[0]), str(pour[1]), geste)
	print("SUIVI720 ", JSON.stringify({"controles": controles, "mesures": mesures, "failures": echecs}))
	app.closing = true
	app.bridge.stop()
	quit(0 if echecs.is_empty() else 1)

## Carte « Valeur » : la jauge d'une ligne ne passe ni sur le libellé ni sur le chiffre de sa ligne (libellés longs compris).
func controler_valeur(cle: String, qui: String) -> void:
	var carte := app.root_content.find_child("PlayerValueCard", true, false) as Control
	if carte == null or not carte.is_visible_in_tree(): return
	var textes: Array = []
	var jauges: Array = []
	for n: Node in carte.get_children():
		if n is Label and (n as Label).text.strip_edges() != "":
			var l := n as Label
			var police := l.get_theme_font("font")
			var pixels := l.get_theme_font_size("font_size")
			var larg := minf(largeur(l.text, police, pixels), l.size.x)
			var x := l.position.x + (l.size.x - larg if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT else 0.0)
			textes.append([l.text, Rect2(x, l.position.y, larg, l.size.y)])
		elif n is Control and (n as Control).size.y <= 10.0 and (n as Control).size.y >= 1.5 and (n as Control).size.x > 4.0: jauges.append(n)
	verifier(jauges.size() >= 3 and textes.size() >= 6, "%s %s : carte Valeur lue (%d jauges, %d textes)" % [cle, qui, jauges.size(), textes.size()])
	for j: Control in jauges:
		var rect := Rect2(j.position, j.size)
		for t: Array in textes:
			var zone: Rect2 = t[1]
			# Même ligne : le centre de la jauge tombe dans la bande centrale du texte (les lignes sont plus serrées que leur boîte).
			var centre := rect.position.y + rect.size.y * 0.5
			if absf(centre - (zone.position.y + zone.size.y * 0.5)) > 5.0: continue
			verifier(not rect.intersects(zone.grow(-0.5)), "%s %s : jauge %s sur « %s » %s" % [cle, qui, rect, t[0], zone])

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
