extends SceneTree
## Carrière › « Mobilité et recrutement » (choix 48 du 07/12/2026), carrière Monde préparée par
## tests/godot-carriere-mobilite.cjs ; candidatures activées par le vrai interrupteur de l'écran. À 2560 × 1440,
## 1920 × 1080 et 1280 × 720 : onglet entier dans la fenêtre, aucun texte coupé, textes ≥ 11 px, commandes ≥ 24 px,
## carte en points (glisser, zoom, mini-carte, écussons et étiquettes sans chevauchement), postes ouverts triés par
## affinité (la liste seule défile), « Construire la suite ». Puis : clic sur une ligne = club choisi ; clic sur un
## écusson de la carte = club choisi ; petites fenêtres Candidatures, Parcours et Carnet. Captures : CD_MOBILITE_OUTPUT.
const Fenetre = preload("res://ui/immersive08/fenetre_visuelle.gd")
var app: Control
var sortie := OS.get_environment("CD_MOBILITE_OUTPUT")
var echecs: Array[String] = []
var controles := 0
var mesures := {}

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
	while (app.waiting or app.model.is_empty() or not app.queued_action.is_empty()) and Time.get_ticks_msec() < limite: await process_frame
	verifier(not app.waiting and app.bridge.last_response_ok, "réponse du vrai moteur : " + str(app.last_error))
	await poser(10)

func ouvrir() -> Control:
	app.management_ui["immersive08_career_tab"] = "details"
	app._navigate("Carrière")
	await poser(16)
	return app.find_child("CareerMobilite", true, false) as Control

func plus_petits(noeud: Node) -> Dictionary:
	var texte := [INF, ""]
	var cible := [INF, ""]
	for n: Node in noeud.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text.strip_edges().is_empty(): continue
		var t := float(l.get_theme_font_size("font_size")) * l.get_global_transform().get_scale().y
		if t < texte[0]: texte = [t, l.text.left(30)]
	for n: Node in noeud.find_children("*", "BaseButton", true, false):
		var b := n as Control
		if not b.is_visible_in_tree(): continue
		var r := b.get_global_rect()
		if not _visible_dans_defile(b, r): continue
		var cote := minf(r.size.x, r.size.y)
		if cote < cible[0]: cible = [cote, str(b.name)]
	return {"texte": texte, "cible": cible}

func _visible_dans_defile(n: Control, r: Rect2) -> bool:
	var p := n.get_parent()
	while p != null:
		if p is ScrollContainer: return (p as Control).get_global_rect().grow(1).encloses(r)
		p = p.get_parent()
	return true

## Textes qui ne tiennent pas dans leur boîte, points de suspension compris (« aucun texte coupé »).
func coupes(noeud: Node) -> Array[String]:
	var l: Array[String] = []
	for n: Node in noeud.find_children("*", "Label", true, false):
		var t := n as Label
		if not t.is_visible_in_tree() or t.text.is_empty() or t.autowrap_mode != TextServer.AUTOWRAP_OFF: continue
		if not _visible_dans_defile(t, t.get_global_rect()): continue
		var w := t.get_theme_font("font").get_string_size(t.text, HORIZONTAL_ALIGNMENT_LEFT, -1, t.get_theme_font_size("font_size")).x
		if w > t.size.x + 1.0: l.append("%s (%d/%d)" % [t.text.left(24), int(w), int(t.size.x)])
	return l

func glisser(c: Control, de: Vector2, vers: Vector2) -> void:
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_LEFT
	b.pressed = true
	b.position = de
	c._gui_input(b)
	for i in 6:
		var m := InputEventMouseMotion.new()
		m.position = de.lerp(vers, (i + 1) / 6.0)
		c._gui_input(m)
	var f := InputEventMouseButton.new()
	f.button_index = MOUSE_BUTTON_LEFT
	f.pressed = false
	f.position = vers
	c._gui_input(f)

func activer() -> void:
	await load("res://qa_runner.gd").settle_club_meetings(app, self, verifier)
	var v := await ouvrir()
	verifier(v != null, "onglet Mobilité ouvert")
	var b := app.find_child("ManagerCareerActivate", true, false) as Button
	verifier(b != null and b.is_visible_in_tree() and not b.disabled, "interrupteur des candidatures actif")
	if b == null: return
	b.pressed.emit()
	await attendre_moteur()
	verifier(app.model.clubLife.managerCareer.get("active", false), "candidatures activées par l'interrupteur")
	v = await ouvrir()
	verifier(app.find_child("ManagerCareerActivate", true, false) == null, "interrupteur posé, plus de bouton d'activation")

func controler(taille: Vector2i) -> void:
	root.size = taille
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
	await poser(4)
	var cle := "%dx%d" % [taille.x, taille.y]
	var v := await ouvrir()
	verifier(v != null, cle + " : Mobilité ouverte")
	if v == null: return
	var mesure := {}
	verifier(Rect2(Vector2.ZERO, Vector2(taille)).grow(1).encloses(v.get_global_rect()), cle + " : onglet entier dans la fenêtre (%s)" % v.get_global_rect())
	for nom in ["MobiliteCandidatures", "MobilitePostes", "MobiliteSuite", "MobiliteCartePanneau", "CareerHero"]:
		var z := v.find_child(nom, true, false) as Control
		verifier(z != null and Rect2(Vector2.ZERO, Vector2(taille)).grow(1).encloses(z.get_global_rect()), "%s : %s dans la fenêtre" % [cle, nom])
	var p := plus_petits(v)
	mesure.texte = snappedf(p.texte[0], .1)
	mesure.cible = snappedf(p.cible[0], .1)
	verifier(p.texte[0] >= 11.0, "%s : texte de %s px « %s »" % [cle, snappedf(p.texte[0], .1), p.texte[1]])
	verifier(p.cible[0] >= 24.0, "%s : commande de %s px (%s)" % [cle, snappedf(p.cible[0], .1), p.cible[1]])
	var c := coupes(v)
	verifier(c.is_empty(), cle + " : textes coupés : " + ", ".join(c))
	# Postes ouverts : triés par affinité, la liste seule défile.
	var data: Dictionary = app.model.clubLife.managerCareer
	var lignes := v.find_children("MobiliteLigne_*", "", true, false)
	mesure.lignes = lignes.size()
	verifier(lignes.size() >= 5, cle + " : postes ouverts (%d)" % lignes.size())
	var aff: Array = []
	for o: Dictionary in (data.get("outlook", {}) as Dictionary).get("clubs", data.get("opportunities", [])): aff.append(int(o.get("affinity", 0)))
	aff.sort()
	aff.reverse()
	if not lignes.is_empty():
		var premier := int(str(lignes[0].name).trim_prefix("MobiliteLigne_"))
		var a0 := -1
		for o: Dictionary in (data.get("outlook", {}) as Dictionary).get("clubs", data.get("opportunities", [])):
			if int(o.clubId) == premier: a0 = int(o.affinity)
		verifier(not aff.is_empty() and a0 == aff[0], cle + " : première ligne = meilleure affinité (%d / %s)" % [a0, aff.slice(0, 1)])
	for z: String in ["MobiliteSuite", "MobiliteCandidatures"]:
		var n := v.find_child(z, true, false)
		verifier(n != null and n.find_children("*", "ScrollContainer", true, false).is_empty(), cle + " : " + z + " sans défilement")
	verifier(v.find_child("ManagerCareerDepuis", true, false) != null, cle + " : mandat affiché")
	# Postuler comme FM : avant la candidature, aucun club ne se distingue (ni motif, ni compteur d'intéressés).
	verifier(v.find_children("MobiliteRaison_*", "", true, false).is_empty() and v.find_child("VitrineCompte", true, false) == null, cle + " : intérêt des clubs caché avant la candidature")
	if not lignes.is_empty():
		var ch := (lignes[0] as Node).find_child("Championnat", true, false) as Label
		var nm := (lignes[0] as Node).find_child("Nom", true, false) as Label
		verifier(ch != null and nm != null, cle + " : championnat et drapeau sur chaque ligne")
		if ch != null and nm != null:
			# Le nom (police condensée) garde au moins 3 px de plus que le championnat (police du corps).
			verifier(nm.get_theme_font_size("font_size") >= ch.get_theme_font_size("font_size") + 3, cle + " : nom (%d px) plus grand que le championnat (%d px)" % [nm.get_theme_font_size("font_size"), ch.get_theme_font_size("font_size")])
	# Carte : écussons, étiquettes sans chevauchement, glisser, zoom, mini-carte.
	var k := v.find_child("MobiliteCarte", true, false) as Control
	verifier(k != null and k.is_visible_in_tree(), cle + " : carte du monde")
	if k == null: return
	verifier(k.find_child("CarteMini", true, false) != null, cle + " : mini-carte")
	var ancres: Array = k.find_children("MobiliteAncre_*", "", true, false).filter(func(e: Control): return e.visible and not e.is_queued_for_deletion())
	var etiquettes: Array = k.find_children("MobiliteEtiquette_*", "", true, false).filter(func(e: Control): return e.visible and not e.is_queued_for_deletion())
	mesure.ecussons = ancres.size()
	mesure.etiquettes = etiquettes.size()
	verifier(ancres.size() >= 3 and etiquettes.size() >= 3, cle + " : écussons (%d) et étiquettes (%d) sur la carte" % [ancres.size(), etiquettes.size()])
	for i in etiquettes.size():
		for j in range(i + 1, etiquettes.size()):
			verifier(not (etiquettes[i] as Control).get_global_rect().intersects((etiquettes[j] as Control).get_global_rect()), cle + " : étiquettes superposées")
	var avant: Dictionary = k.cam.duplicate()
	var centre: Vector2 = k.size / 2.0
	glisser(k, centre, centre + Vector2(-k.size.x * .15, k.size.y * .1))
	await poser(3)
	verifier(absf(float(k.cam.x) - float(avant.x)) > .5, cle + " : glisser déplace la carte")
	var zplus := k.find_child("CartePlus", true, false) as Button
	if zplus != null:
		var k0 := float(k.cam.k)
		zplus.pressed.emit(); await poser(3)
		verifier(float(k.cam.k) > k0 * 1.2, cle + " : + zoome")
	var recentrer := k.find_child("CarteRecentrer", true, false) as Button
	if recentrer != null:
		recentrer.pressed.emit()
		await create_timer(.8).timeout
	await poser(30)
	if DisplayServer.get_name() != "headless" and not sortie.is_empty():
		verifier(root.get_texture().get_image().save_png(sortie.path_join("mobilite-%s.png" % cle)) == OK, "capture " + cle)
	mesures[cle] = mesure

## Géographie : écusson URC -> nation, ville des clubs français, région des clubs japonais ; aucune parité.
func geographie() -> void:
	var M = load("res://ui/immersive08/career_mobilite.gd")
	var attendu := {"wales": "wa", "scotland-italy": "sc", "ireland": "ni"}
	var vus := 0
	for club: Variant in app.catalogue:
		if not club is Dictionary: continue
		var e: Dictionary = club
		var code: String = M.pays_de(e)
		if str(e.get("country", "")) == "GB" and str(e.get("leagueId", "")) == "urc":
			vus += 1
			verifier(code == attendu.get(str(e.get("shield", "")), "?"), "%s : nation de l'écusson %s (%s)" % [e.get("name", ""), e.get("shield", ""), code])
		var a: Array = M.ancrage(e, code)
		if code == "fr" and M.VILLES.has(str(e.get("city", ""))):
			verifier(a[0] == "ville:" + str(e.city), "%s : posé à %s" % [e.get("name", ""), e.city])
		if code == "jp":
			verifier(str(a[0]).begins_with("region:") or str(a[0]).begins_with("ville:") or str(a[0]) == "nation:jp", "%s : posé dans sa région" % e.get("name", ""))
		if not code.is_empty(): verifier(a[1] != Vector2.INF, "%s : ancré sur la carte" % e.get("name", ""))
	verifier(vus >= 6, "clubs britanniques de l'URC vus (%d)" % vus)
	for club: Variant in app.catalogue:
		if not club is Dictionary: continue
		var nom := str(club.get("name", ""))
		var code: String = M.pays_de(club)
		if code.is_empty(): continue
		var a: Array = M.ancrage(club, code)
		if nom.begins_with("Londres "): verifier(a[0] == "ville:Londres", nom + " : posé à Londres")
		if nom.contains("Kyushu"): verifier(a[0] == "ville:Kyushu", nom + " : posé sur Kyushu")
		if nom.begins_with("Cardiff "): verifier(a[0] == "ville:Cardiff" and code == "wa", nom + " : posé à Cardiff")
	verifier(M.VILLES.Paris.y > 48.0 and M.VILLES.Toulon.y < 43.5 and M.VILLES.Toulon.x > 5.0, "Paris au nord, Toulon sur la Méditerranée")

## Prise de poste en attente (affichage seul, donnée remise ensuite) : à 1920 et 1280, « Ouvertes », « Prochaine saison »,
## le club et « Annuler » ne se chevauchent pas, même avec le nom de club le plus long.
func attente() -> void:
	var mc: Dictionary = app.model.clubLife.managerCareer
	var avant: Variant = mc.get("pending")
	var long := -1
	var lmax := 0
	for club: Variant in app.catalogue:
		if club is Dictionary and str(club.get("name", "")).length() > lmax:
			lmax = str(club.name).length()
			long = int(club.id)
	mc["pending"] = {"toClub": long, "fromClub": 0, "season": 0, "offerId": "x", "coachChanges": 0}
	for taille in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		root.size = taille
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
		await poser(4)
		var v := await ouvrir()
		var p: Control = v.find_child("MobiliteCandidatures", true, false) as Control if v != null else null
		verifier(p != null, "attente : bandeau Candidatures")
		if p == null: continue
		var zones: Array = []
		for nom in ["MobiliteBascule", "ManagerCareerOuvertes", "ManagerCareerFermees", "ManagerCareerProchaine", "ManagerCareerProchainClub", "ManagerCareerCancel"]:
			var n := p.find_child(nom, true, false) as Control
			if n != null and n.is_visible_in_tree(): zones.append([nom, n.get_global_rect()])
		verifier(zones.size() >= 5, "%dx%d attente : éléments posés (%d)" % [taille.x, taille.y, zones.size()])
		for i in zones.size():
			verifier(p.get_global_rect().grow(1).encloses(zones[i][1]), "%dx%d attente : %s dans le bandeau" % [taille.x, taille.y, zones[i][0]])
			for j in range(i + 1, zones.size()):
				verifier(not (zones[i][1] as Rect2).intersects(zones[j][1]), "%dx%d attente : %s chevauche %s" % [taille.x, taille.y, zones[i][0], zones[j][0]])
		var c := coupes(p)
		verifier(c.is_empty(), "%dx%d attente : textes coupés : %s" % [taille.x, taille.y, ", ".join(c)])
		if DisplayServer.get_name() != "headless" and not sortie.is_empty():
			await poser(10)
			root.get_texture().get_image().save_png(sortie.path_join("mobilite-attente-%dx%d.png" % [taille.x, taille.y]))
	if avant == null: mc.erase("pending")
	else: mc["pending"] = avant
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	await poser(4)

## Offre reçue : « Refuser l'offre » est un bouton rouge à part, ni à la place ni au style de « Rester sur le carnet ».
func offre() -> void:
	var v := await ouvrir()
	if v == null: return
	var Manager = load("res://ui/manager_career_view.gd")
	var ctx: Dictionary = app.model.clubLife.managerCareer.get("context", {})
	var refus := {"n": 0}
	Manager._confirm(app, ctx, {"id": "x", "clubId": int(app.catalogue[0].id)}, func(): refus.n += 1)
	await poser(8)
	var r := app.find_child("CareerOfferRefuser", true, false) as Button
	var a := app.find_child("CareerOfferAnnuler", true, false) as Button
	var c := app.find_child("CareerOfferConfirmer", true, false) as Button
	verifier(r != null and a != null and c != null, "offre : Rester, Refuser et Confirmer présents")
	if r != null and a != null and c != null:
		verifier(a.text != r.text and not a.get_global_rect().intersects(r.get_global_rect()) and not c.get_global_rect().intersects(r.get_global_rect()), "offre : Refuser à part")
		verifier(r.get_theme_color("font_color") != a.get_theme_color("font_color"), "offre : Refuser d'un autre style")
		if DisplayServer.get_name() != "headless" and not sortie.is_empty():
			await poser(20)
			root.get_texture().get_image().save_png(sortie.path_join("mobilite-offre-%dx%d.png" % [root.size.x, root.size.y]))
		a.pressed.emit()
		await poser(4)
		verifier(refus.n == 0 and app.find_child("CareerOfferRefuser", true, false) == null, "offre : Rester ferme sans refuser")

## Clic sur une ligne, puis sur un écusson de la carte : le club est choisi (ligne allumée) et reste choisi.
func choisir() -> void:
	var v := await ouvrir()
	if v == null: return
	var lignes := v.find_children("MobiliteChoisir_*", "Button", true, false)
	verifier(lignes.size() >= 3, "lignes cliquables")
	if lignes.size() < 3: return
	var b := lignes[2] as Button
	var id := int(str(b.name).trim_prefix("MobiliteChoisir_"))
	b.pressed.emit()
	await poser(12)
	verifier(int(app.management_ui.get("immersive08_career_mobilite", {}).get("sel", -1)) == id, "clic sur la ligne = club %d choisi" % id)
	v = app.find_child("CareerMobilite", true, false) as Control
	verifier(v != null and v.find_child("MobiliteLigne_%d" % id, true, false) != null, "la page reste sur Mobilité")
	# La carte vole vers le club choisi (0,48 s) et regroupe ses écussons : on attend la fin du vol.
	await create_timer(1.2).timeout
	await poser(10)
	var k := v.find_child("MobiliteCarte", true, false) as Control
	var cible: Control = null
	# Clubs lointains posés au centre de leur nation : groupés ; la vue d'Europe (recentrer) montre des écussons seuls.
	for essai in 2:
		for e: Control in k.find_children("MobiliteAncre_*", "", true, false):
			if e.is_queued_for_deletion() or not e.has_meta("clubs"): continue
			var n := str(e.get_meta("clubs"))
			if e.visible and e.is_visible_in_tree() and not n.contains(",") and int(n) != id:
				cible = e
				break
		if cible != null or essai == 1: break
		var recentrer := k.find_child("CarteRecentrer", true, false) as Button
		if recentrer == null: break
		recentrer.pressed.emit()
		await create_timer(1.0).timeout
		await poser(10)
	verifier(cible != null, "un écusson seul visible sur la carte")
	if cible == null: return
	var autre := int(str(cible.get_meta("clubs")))
	var point: Vector2 = cible.get_global_rect().get_center() - k.get_global_rect().position
	glisser(k, point, point)
	await poser(14)
	verifier(int(app.management_ui.get("immersive08_career_mobilite", {}).get("sel", -1)) == autre, "clic sur l'écusson = club %d choisi" % autre)
	if DisplayServer.get_name() != "headless" and not sortie.is_empty():
		await poser(20)
		root.get_texture().get_image().save_png(sortie.path_join("mobilite-choisi-%dx%d.png" % [root.size.x, root.size.y]))

## Petites fenêtres des compteurs : Candidatures, Parcours, Carnet (devis), Suivis.
func fenetres() -> void:
	for d: Array in [["CareerMetricLienCandidatures", "MobiliteFenetreCandidatures"], ["CareerMetricLienParcours", "MobiliteFenetreParcours"], ["CareerMetricLienCarnet", "MobiliteFenetreCarnet"], ["MobiliteCarnet", "MobiliteFenetreCarnet"]]:
		var v := await ouvrir()
		if v == null: return
		var b := v.find_child(d[0], true, false) as Button
		verifier(b != null, "compteur " + d[0])
		if b == null: continue
		b.pressed.emit()
		await poser(10)
		var f := app.find_child(d[1], true, false) as Control
		verifier(f != null and f.is_visible_in_tree(), d[0] + " -> petite fenêtre " + d[1])
		if f != null:
			var c := coupes(f)
			verifier(c.is_empty(), d[1] + " : textes coupés : " + ", ".join(c))
			if d[1] == "MobiliteFenetreCarnet":
				var rap := f.find_child("MobiliteRapports", true, false)
				verifier(rap != null, "Carnet : rapports datés")
				var nb := mini(8, (app.model.clubLife.managerCareer.get("reports", []) as Array).size())
				if rap != null:
					verifier(rap.find_children("ManagerRapportNote_*", "", true, false).size() == nb, "Carnet : %d derniers rapports datés (%d)" % [nb, rap.find_children("ManagerRapportNote_*", "", true, false).size()])
					# Le moteur range du plus récent au plus ancien : la première ligne est le rapport le plus récent.
					var tous: Array = app.model.clubLife.managerCareer.get("reports", [])
					if not tous.is_empty():
						var premier := rap.find_child("ManagerRapportJoueur_0", true, false)
						var attendu: String = load("res://ui/immersive08/career_mobilite.gd").joueur(app, str(tous[0].playerId))
						verifier(premier != null and str(premier.get("text")) == attendu, "Carnet : premier rapport = le plus récent (%s / %s)" % [premier.get("text") if premier != null else "?", attendu])
			if d[1] == "MobiliteFenetreCarnet" and not (app.model.clubLife.managerCareer.get("recruitment", []) as Array).is_empty():
				verifier(f.find_child("ManagerRecruitmentWatchDevis", true, false) != null, "Carnet : devis et Suivre")
			if DisplayServer.get_name() != "headless" and not sortie.is_empty() and d[0] != "MobiliteCarnet":
				await poser(20)
				root.get_texture().get_image().save_png(sortie.path_join("mobilite-%s-%dx%d.png" % [d[1].trim_prefix("MobiliteFenetre").to_lower(), root.size.x, root.size.y]))
			Fenetre.fermer(app.find_child("ImmersiveManagerCareer", true, false), d[1])
			await poser(4)

## Fenêtre Carnet à 1280 × 720 : devis et rapports entiers (aucun libellé coupé).
func carnet_1280() -> void:
	root.size = Vector2i(1280, 720)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	await poser(4)
	var v := await ouvrir()
	if v == null: return
	var b := v.find_child("CareerMetricLienCarnet", true, false) as Button
	verifier(b != null, "1280 : compteur Carnet")
	if b == null: return
	b.pressed.emit()
	await poser(10)
	var f := app.find_child("MobiliteFenetreCarnet", true, false) as Control
	verifier(f != null, "1280 : fenêtre Carnet")
	if f == null: return
	var c := coupes(f)
	verifier(c.is_empty(), "1280 Carnet : textes coupés : " + ", ".join(c))
	var rap := f.find_child("MobiliteRapports", true, false)
	if rap != null:
		for n: Node in rap.find_children("ManagerRapportJoueur_*", "", true, false):
			verifier(not str(n.get("text")).begins_with("Profil suivi"), "1280 Carnet : rapport sans nom de joueur (%s)" % n.get("text"))
	if DisplayServer.get_name() != "headless" and not sortie.is_empty():
		await poser(20)
		root.get_texture().get_image().save_png(sortie.path_join("mobilite-carnet-1280x720.png"))
	Fenetre.fermer(app.find_child("ImmersiveManagerCareer", true, false), "MobiliteFenetreCarnet")
	await poser(4)

func executer() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate(); root.add_child(app); await attendre_moteur()
	if app.timer: app.timer.stop()
	await activer()
	await geographie()
	await attente()
	await offre()
	for taille in [Vector2i(2560, 1440), Vector2i(1920, 1080), Vector2i(1280, 720)]: await controler(taille)
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	await choisir()
	await fenetres()
	await carnet_1280()
	print("MOBILITE ", JSON.stringify({"controles": controles, "mesures": mesures, "failures": echecs}))
	app.closing = true
	app.bridge.stop()
	quit(0 if echecs.is_empty() else 1)
