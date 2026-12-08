extends SceneTree
## Onglet Blessures en planche anatomique (choix 28 C de Léo, 07/12/2026), vrai jeu (carrière Monde importée avec des
## titulaires revenus de blessure, tools/ecrans-filmes/preparer-carriere.cjs --reprises), historique complété de
## blessures anciennes (dont une sans type connu) :
## - silhouettes face et dos dessinées ; une fiche par blessure, reliée par un trait au point de sa zone ;
## - deux blessures de la même zone : un seul point « 2 » ; une blessure sans zone connue n'a pas de point ;
## - fiches sans chevauchement, dans la carte, aucun texte coupé, à 1280 × 720, 1920 × 1080 et 2560 × 1440 ;
## - à droite : test de reprise (anneau des minutes conseillées, « 60′ max » gardé), compteurs ; aucun bouton Confirmer.
## CD_FB_CAPTURES=<dossier> : final-<L>.png aux trois tailles. Imprime FICHE_BLESSURES <n> controles, <m> echec(s).
const ContextualFlow = preload("helpers/contextual_flow.gd")
const Tests = preload("res://ui/immersive08/tests_physiques.gd")
const Fiche = preload("res://ui/immersive08/fiche_blessures.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_FB_CAPTURES")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)
func settle(frames := 8) -> void:
	for frame in frames: await process_frame
func wait_worker(limit_ms := 240000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
func found(id: String) -> Control: return app.find_child(id, true, false) as Control

func taille_fenetre(taille: Vector2i) -> void:
	# Une fenêtre agrandie au lancement ne reprend pas toujours sa taille du premier coup : jusqu'à quatre essais.
	for essai in 4:
		root.mode = Window.MODE_WINDOWED
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		root.borderless = true
		root.size = taille
		DisplayServer.window_set_size(taille)
		await create_timer(0.6).timeout
		await settle(12)
		if root.size == taille and (DisplayServer.get_name() == "headless" or Vector2i(root.get_texture().get_size()) == taille): break
	check(root.size == taille, "Fenêtre à %dx%d (%s)" % [taille.x, taille.y, root.size])

func rect_de(c: Control) -> Rect2: return c.get_global_rect()

## Libellés coupés (texte plus large que sa place) sous `noeud`.
func coupes(noeud: Node) -> Array:
	var out: Array = []
	if noeud is Label and (noeud as Label).is_visible_in_tree() and not (noeud as Label).text.is_empty():
		var l := noeud as Label
		var police := l.get_theme_font("font")
		var largeur := police.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
		if largeur > l.size.x + 1.5: out.append("%s « %s »" % [l.name, l.text])
	for enfant in noeud.get_children(): out.append_array(coupes(enfant))
	return out

func confirmations(noeud: Node) -> int:
	var n := 0
	if noeud is Button and noeud.is_visible_in_tree():
		var t := ((noeud as Button).text + " " + (noeud as Button).tooltip_text).to_lower()
		if "confirmer" in t or "valider" in t: n += 1
	for enfant in noeud.get_children(): n += confirmations(enfant)
	return n

func verifier(taille: Vector2i, id: String, attendues: int, minutes: int) -> void:
	var nom := " (%d)" % taille.x
	var planche := found("PlayerInjuryHistory")
	check(planche != null and planche.is_visible_in_tree(), "Onglet Blessures ouvert" + nom)
	if planche == null: return
	var cadre := rect_de(planche)
	var face := found("FicheBlessuresCorpsF")
	var dos := found("FicheBlessuresCorpsB")
	check(face != null and dos != null and face.size.y > cadre.size.y * .7, "Silhouettes face et dos, grandes" + nom)
	var cartes: Array = []
	for i in range(1, attendues + 1):
		var c := found("FicheBlessuresLigne%d" % i)
		check(c != null, "Fiche de la blessure %d" % i + nom)
		if c != null: cartes.append(c)
	for a in cartes.size():
		check(cadre.encloses(rect_de(cartes[a]).grow(-1)), "Fiche %s dans la carte" % cartes[a].name + nom)
		for b in range(a + 1, cartes.size()):
			check(not rect_de(cartes[a]).intersects(rect_de(cartes[b])), "Fiches %s et %s sans chevauchement" % [cartes[a].name, cartes[b].name] + nom)
	# Points : chaque fiche à zone connue en a un, sur une silhouette ; la blessure sans type n'en a pas.
	var reliees := {}
	var n := 0
	var deux := false
	while found("FicheBlessuresRepere%d" % (n + 1)) != null:
		n += 1
		var rp := found("FicheBlessuresRepere%d" % n)
		var centre := rect_de(rp).get_center()
		check(rect_de(face).has_point(centre) or rect_de(dos).has_point(centre), "Point %d sur une silhouette" % n + nom)
		for i: int in rp.get_meta("cartes", []): reliees[i] = true
		if int(rp.get_meta("nombre", 0)) == 2: deux = true
		check(int(rp.get_meta("nombre", 0)) >= (rp.get_meta("cartes", []) as Array).size(), "Point %d : chiffre ≥ fiches reliées" % n + nom)
	check(n >= 3, "Points sur le corps : %d" % n + nom)
	check(deux, "Deux blessures à l'épaule : un seul point « 2 »" + nom)
	for c: Control in cartes:
		var i := str(c.name).trim_prefix("FicheBlessuresLigne").to_int()
		var zone := (c.find_child("FicheBlessuresZone%d" % i, true, false) as Label).text
		if zone == "—": check(not reliees.has(i) and str(c.get_meta("vue", "x")) == "", "Blessure sans zone connue : jamais placée" + nom)
		else: check(reliees.has(i), "Fiche %d reliée à sa zone (%s)" % [i, zone] + nom)
	# Colonne de droite.
	var test := found("PlayerReturnTest")
	check(test != null and found("FicheBlessuresTestAnneau") != null and found("FicheBlessuresTestResultat") != null, "Test de reprise : anneau et résultat" + nom)
	var mn := found("FicheBlessuresTestMinutes") as Label
	check(mn != null and mn.text == "%d′" % minutes, "Minutes conseillées par le médecin (%s)" % (mn.text if mn != null else "absentes") + nom)
	var total := found("FicheBlessuresCompteTotal")
	check(total != null and (total.find_child("Valeur", true, false) as Label).text == str(attendues), "Compteur des blessures" + nom)
	check(found("FicheBlessuresZoneRepetee1") != null, "Zone touchée deux fois signalée" + nom)
	if test != null: check(cadre.size.y - rect_de(test).size.y < 2 and rect_de(test).end.x <= taille.x + 1, "Colonne de reprise à hauteur de la planche, dans l'écran" + nom)
	var coupe := coupes(planche)
	if test != null: coupe.append_array(coupes(test))
	check(coupe.is_empty(), "Aucun texte coupé%s : %s" % [nom, ", ".join(coupe)])
	check(confirmations(planche) == 0, "Aucun bouton Confirmer ni Valider" + nom)

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	var export := OS.get_environment("CD_FB_EXPORT")
	check(not export.is_empty() and app._command("import", {"text": FileAccess.get_file_as_string(export)}), "Carrière de test importée")
	await wait_worker()
	await ContextualFlow.settle_club_meetings(app, self, check)
	app.coach.close()
	var lignes := Tests.lignes(app.model)
	check(not lignes.is_empty(), "Un joueur testé par le moteur")
	if lignes.is_empty(): return finir()
	var id := str(lignes[0].j.get("id", ""))
	var minutes := int(lignes[0].minutes)
	# Historique du moteur, complété de blessures anciennes (épaule deux fois, une blessure sans type).
	var h: Array = Fiche.historique(app.model, id).duplicate(true)
	h.append_array([
		{"date": "2025-03-14", "fin": "2025-03-21", "type": "mollet", "semaines": 1, "cause": "entrainement", "enCours": false},
		{"date": "2024-10-22", "fin": "2024-12-03", "type": "genou", "semaines": 6, "cause": "match", "enCours": false},
		{"date": "2024-02-08", "fin": "2024-02-22", "type": "epaule", "semaines": 2, "cause": "match", "enCours": false},
		{"date": "2023-11-04", "fin": "2023-11-18", "type": null, "semaines": 2, "cause": null, "enCours": false},
		{"date": "2023-09-16", "fin": "2023-10-07", "type": "epaule", "semaines": 3, "cause": "match", "enCours": false},
	])
	app.model.clubLife.testsPhysiques.historique[id] = h
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		await taille_fenetre(taille)
		Tests.ouvrir_fiche(app, id)
		await settle(16)
		var fiche := found("ImmersivePlayerFull")
		check(fiche != null and str(fiche.get_meta("player_id", "")) == id, "Fiche du joueur testé (%d)" % taille.x)
		await verifier(taille, id, h.size(), minutes)
		if not captures.is_empty():
			if is_instance_valid(app.coach):
				if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
				app.coach.close()
			var loin := InputEventMouseMotion.new(); loin.position = Vector2(-50, -50); loin.global_position = loin.position
			Input.parse_input_event(loin)
			await settle(12)
			await create_timer(0.8).timeout
			var image := root.get_texture().get_image()
			if image != null: image.save_png(captures.path_join("final-%d.png" % taille.x))
	await douze(id)
	finir()

func capturer(fichier: String) -> void:
	if captures.is_empty(): return
	if is_instance_valid(app.coach):
		if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
		app.coach.close()
	await settle(12)
	await create_timer(0.8).timeout
	var image := root.get_texture().get_image()
	if image != null: image.save_png(captures.path_join(fichier))

## Douze blessures de face (genou, côtes, cuisse) : les deux colonnes servent, « + N » ouvre toute la liste, le chiffre
## de chaque point égale « N fois » de la colonne de droite.
func douze(id: String) -> void:
	await taille_fenetre(Vector2i(1920, 1080))
	var types := ["genou", "cotes", "contusion"]
	var h: Array = []
	for i in 12:
		var debut := "%04d-%02d-10" % [2025 - int(i / 4), 10 - (i % 4) * 2]
		var fin := "%04d-%02d-24" % [2025 - int(i / 4), 10 - (i % 4) * 2]
		h.append({"date": debut, "fin": fin, "type": types[i % 3], "semaines": 2, "cause": "match", "enCours": false})
	app.model.clubLife.testsPhysiques.historique[id] = h
	Tests.ouvrir_fiche(app, id)
	await settle(16)
	var gauche := 0
	var droite := 0
	var milieu := float(found("PlayerInjuryHistory").get_global_rect().get_center().x)
	var visibles := 0
	for i in range(1, 13):
		var c := found("FicheBlessuresLigne%d" % i)
		if c == null: continue
		visibles += 1
		if c.get_global_rect().get_center().x < milieu: gauche += 1
		else: droite += 1
	check(gauche > 0 and droite > 0, "Douze blessures : les deux colonnes servent (%d / %d)" % [gauche, droite])
	var plus := found("FicheBlessuresToutes") as BaseButton
	check(visibles < 12 and plus != null and plus.is_visible_in_tree(), "Douze blessures : « + N » cliquable (%d fiches)" % visibles)
	var n := 0
	while found("FicheBlessuresRepere%d" % (n + 1)) != null:
		n += 1
		var rp := found("FicheBlessuresRepere%d" % n)
		check(int(rp.get_meta("nombre", 0)) == 4, "Point %s : 4 blessures (%d)" % [rp.get_meta("zone", "?"), int(rp.get_meta("nombre", 0))])
	check(n == 3, "Douze blessures : trois points (%d)" % n)
	for k in range(1, 4):
		var fois := found("FicheBlessuresZoneRepetee%d" % k) as Label
		check(fois != null and fois.text == "4 fois", "« N fois » = chiffre du point, zone %d (%s)" % [k, fois.text if fois != null else "absent"])
	await capturer("final-douze-1920.png")
	if plus != null:
		plus.pressed.emit()
		await settle(12)
		check(found("FicheBlessuresListe") != null and found("FicheBlessuresListeLigne12") != null, "« + N » : les douze blessures dans la fenêtre")
		var liste := found("FicheBlessuresListe")
		if liste != null:
			var coupe := coupes(liste)
			check(coupe.is_empty(), "Fenêtre : aucun texte coupé : %s" % ", ".join(coupe))
		await capturer("final-douze-liste-1920.png")
	await trente(id)

## Libellés et pastilles d'une ligne qui se chevauchent.
func chevauchements(ligne: Node) -> Array:
	var morceaux: Array = []
	for enfant in ligne.get_children():
		if enfant is Label or (enfant is Panel and (enfant as Control).size.x > 20): morceaux.append(enfant)
	var out: Array = []
	for a in morceaux.size():
		for b in range(a + 1, morceaux.size()):
			if (morceaux[a] as Control).get_global_rect().grow(-1).intersects((morceaux[b] as Control).get_global_rect().grow(-1)):
				out.append("%s / %s" % [morceaux[a].name, morceaux[b].name])
	return out

## Trente blessures (le maximum de l'historique), tous les types, une commotion en cours (« retour JJ/MM ») : à 1280,
## la fenêtre « Toutes les blessures » montre les trente lignes, sans texte coupé ni chevauchement.
func trente(id: String) -> void:
	await taille_fenetre(Vector2i(1280, 720))
	var j: Dictionary = Tests.lignes(app.model)[0].j
	j["commotion"] = {"enCours": true, "retour": "2026-10-04"}
	var types := ["commotion", "epaule", "ischios", "cheville", "croises", "cou", "cotes", "contusion", "genou", "mollet"]
	var h: Array = [{"date": "2026-09-20", "fin": null, "type": "commotion", "semaines": 2, "cause": "match", "enCours": true}]
	for i in range(1, 30):
		var an := 2026 - int(i / 6)
		var mois := 12 - (i % 6) * 2
		h.append({"date": "%04d-%02d-02" % [an - 1, mois], "fin": "%04d-%02d-20" % [an - 1, mois], "type": types[i % types.size()], "semaines": 1 + i % 4, "cause": "entrainement" if i % 2 else "match", "enCours": false})
	app.model.clubLife.testsPhysiques.historique[id] = h
	Tests.ouvrir_fiche(app, id)
	await settle(16)
	var plus := found("FicheBlessuresToutes") as BaseButton
	check(plus != null, "Trente blessures : « + N » présent")
	if plus == null: return
	plus.pressed.emit()
	await settle(12)
	var liste := found("FicheBlessuresListe")
	check(liste != null and found("FicheBlessuresListeLigne30") != null, "Trente blessures : les trente lignes dans la fenêtre")
	if liste == null: return
	var panneau := found("FicheBlessuresListePanneau")
	check(panneau != null and Rect2(Vector2.ZERO, Vector2(root.size)).encloses(panneau.get_global_rect()), "Fenêtre dans l'écran à 1280")
	var coupe := coupes(liste)
	check(coupe.is_empty(), "Fenêtre à 1280 : aucun texte coupé : %s" % ", ".join(coupe))
	var dessus: Array = []
	for i in range(1, 31):
		var ligne := found("FicheBlessuresListeLigne%d" % i)
		if ligne != null: dessus.append_array(chevauchements(ligne))
	check(dessus.is_empty(), "Fenêtre à 1280 : aucun chevauchement : %s" % ", ".join(dessus))
	var premiere := found("FicheBlessuresListeLigne1")
	var lu := ""
	for l in premiere.find_children("*", "Label", true, false): lu += (l as Label).text + " | "
	check(lu.contains("retour 04/10") and lu.contains("Commotion"), "Commotion en cours : date du protocole (%s)" % lu)
	await capturer("final-trente-liste-1280.png")

func finir() -> void:
	print("FICHE_BLESSURES %d controles, %d echec(s)" % [checks, failures.size()])
	for f: String in failures: print("FAIL ", f)
	quit(0 if failures.is_empty() else 1)
