extends SceneTree
## Attributs communs à l'écran : une grille qui ne bouge jamais d'une personne à l'autre, le rôle choisi en surbrillance, l'effet dans une
## zone fixe, la comparaison, le tableau des candidats ; exact, puis en fourchette ; textes entiers aux trois tailles.
## Captures : CD_ATTRIBUTS_CAPTURES.
const Flow = preload("helpers/contextual_flow.gd")
const Attributs = preload("res://ui/immersive08/attributs_communs.gd")
const TAILLES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]
var app: Control
var failures: Array[String] = []
var dossier := OS.get_environment("CD_ATTRIBUTS_CAPTURES")

func _initialize() -> void: call_deferred("run")
func pause(n := 10) -> void:
	for i in n: await process_frame
func verifier(ok: bool, message: String) -> void:
	if not ok: failures.append(message)
func moteur() -> void:
	var fin := Time.get_ticks_msec() + 240000
	await process_frame
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < fin: await process_frame
	app.timer.stop()
	await pause()
func noeud(nom: String) -> Control: return app.find_child(nom, true, false) as Control

func shot(nom: String) -> void:
	await pause(6)
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(dossier)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dossier.path_join("%s-%d.png" % [nom, root.size.y]))

## Textes entiers, à 12 px au moins, sans se toucher.
func entier(ou: Control, contexte: String) -> void:
	if ou == null:
		failures.append("absent : " + contexte)
		return
	var vus: Array = ou.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.is_visible_in_tree() and not l.text.is_empty())
	var cadres: Array[Rect2] = []
	for l: Label in vus:
		var e := l.get_global_transform().get_scale()
		var taille := l.get_theme_font_size("font_size")
		if taille * e.y < 11.9: failures.append("Petit « %s » %s" % [l.text, contexte])
		var large := l.get_theme_font("font").get_string_size(l.text.to_upper() if l.uppercase else l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
		var r := l.get_global_rect()
		if l.autowrap_mode == TextServer.AUTOWRAP_OFF:
			if large > l.size.x + 2: failures.append("Coupé « %s » %s (%d > %d)" % [l.text, contexte, large, l.size.x])
			r = Rect2(r.end.x - large * e.x if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT else r.get_center().x - large * e.x / 2 if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER else r.position.x, r.position.y + r.size.y * .25, large * e.x, r.size.y * .5)
		elif l.get_line_count() > l.get_visible_line_count(): failures.append("Lignes cachées « %s » %s" % [l.text, contexte])
		cadres.append(r)
	for i in vus.size():
		for j in range(i + 1, vus.size()):
			if cadres[i].intersects(cadres[j]): failures.append("Chevauche « %s » / « %s » %s" % [vus[i].text, vus[j].text, contexte])

func places() -> Dictionary:
	var sortie := {}
	for a: Array in Attributs.LISTE:
		var l := noeud("AttributLigne_" + str(a[0]))
		if l != null: sortie[a[0]] = l.get_global_rect()
	return sortie
func bandes(sorte: String) -> Array:
	return Attributs.LISTE.filter(func(a: Array) -> bool: return noeud(sorte + str(a[0])) != null).map(func(a: Array) -> String: return a[0])
func attendues(metier: String, n: int) -> Array:
	return Attributs.LISTE.filter(func(a: Array) -> bool: return Attributs.poids(a, metier) == n).map(func(a: Array) -> String: return a[0])

func fiche(m: Dictionary) -> void:
	app.management_ui.staff.erase("attributs")
	app.navigation_controller.open_entity({"kind": "staff", "id": m.id})
	await pause(14)
	verifier(noeud("StaffProfile") != null and str(noeud("StaffProfile").get_meta("staff_id", "")) == str(m.id), "fiche de " + str(m.name))
func surbrillance(metier: String, contexte: String) -> void:
	verifier(bandes("AttributCle_") == attendues(metier, 2), "clés " + contexte)
	verifier(bandes("AttributUtile_") == attendues(metier, 1), "utiles " + contexte)

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var fin := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < fin: await process_frame
	app.timer.stop()
	app._command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"})
	await moteur()
	await Flow.settle_club_meetings(app, self, func(ok: bool, m: String) -> void: verifier(ok, m))
	await Flow.settle_mandatory_actions(app, self, func(ok: bool, m: String) -> void: verifier(ok, m))
	await moteur()
	app._navigate("Staff")
	await pause(14)
	var nous: Array = []
	var voisins: Array = []
	for t: Dictionary in app.model.staff.teams:
		if int(t.id) == int(app.model.club.id): nous = t.members
		elif voisins.is_empty(): voisins = t.members
	var libres: Array = app.model.clubLife.staffCareer.candidates
	var un := func(l: Array, metiers: Array) -> Dictionary:
		for metier: String in metiers:
			for m: Dictionary in l:
				if str(m.get("metier", "")) == metier: return m
		return {}
	var avants: Dictionary = un.call(nous, ["forwards", "backs", "assistant"])
	var kine: Dictionary = un.call(nous, ["physio", "doctor", "rehab"])
	var candidat: Dictionary = un.call(libres, [str(avants.get("metier", "")), "assistant", "scout"])
	verifier(not avants.is_empty() and not kine.is_empty() and not candidat.is_empty(), "personnes à montrer : %s / %s" % [nous.map(func(m: Dictionary): return m.get("metier", "")), libres.map(func(m: Dictionary): return m.get("metier", ""))])
	verifier(not voisins.is_empty() and Attributs.valeurs(voisins[0]).size() == 19, "staff d'un autre club noté")
	if not failures.is_empty():
		terminer()
		return
	# Le dilemme déjà tranché reste ouvert : le vrai bouton le ferme.
	var fermer := noeud("DilemmeFenetreFermer") as Button
	if fermer != null: fermer.pressed.emit()
	await pause(10)
	for taille: Vector2i in TAILLES:
		root.size = taille
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
		await pause(12)
		verifier(noeud("DilemmeFenetreFermer") == null, "rien ne recouvre l'écran en %d" % taille.y)
		var t := " en %d" % taille.y
		await fiche(avants)
		var reference := places()
		verifier(reference.size() == 19, "19 lignes" + t)
		surbrillance(str(avants.metier), "avants" + t)
		entier(noeud("StaffQualitiesCard"), "avants" + t)
		await shot("fiche-avants")
		await fiche(kine)
		verifier(places() == reference, "la grille a bougé d'un métier à l'autre" + t)
		surbrillance(str(kine.metier), "kiné" + t)
		entier(noeud("StaffQualitiesCard"), "kiné" + t)
		await shot("fiche-kine")
		# Un autre métier choisi : mêmes chiffres, même place, autre surbrillance ; le sien reste marqué.
		await fiche(avants)
		(noeud("StaffRole_defence") as Button).pressed.emit()
		await pause(14)
		verifier(places() == reference, "la grille a bougé en changeant de métier" + t)
		surbrillance("defence", "métier choisi" + t)
		verifier(noeud("StaffRoleSien") != null and noeud("StaffRoleSelection") != null, "son métier marqué" + t)
		for a: Array in Attributs.LISTE:
			var ligne := noeud("AttributLigne_" + str(a[0])) as Button
			ligne.grab_focus()
			await process_frame
			verifier((noeud("AttributsAideTexte") as Label).text.begins_with(str(Attributs.EFFETS[a[0]])), "effet de " + str(a[1]) + t)
			entier(noeud("AttributsGrille"), str(a[1]) + t)
		await shot("fiche-autre-metier")
		# Candidat, puis comparé au nôtre.
		await fiche(candidat)
		verifier(places() == reference, "la grille a bougé chez un candidat" + t)
		entier(noeud("StaffQualitiesCard"), "candidat" + t)
		await shot("fiche-candidat")
		var liste := noeud("StaffCompare") as OptionButton
		verifier(liste.item_count > 1, "personne à comparer" + t)
		liste.select(1)
		liste.item_selected.emit(1)
		await pause(14)
		verifier(places() == reference and noeud("AttributAutre_soins") != null, "comparaison" + t)
		entier(noeud("StaffQualitiesCard"), "comparaison" + t)
		await shot("fiche-comparaison")
		# Tableau des candidats.
		app.management_ui.staff = {"tab": 1, "vue": "attributs"}
		app._navigate("Staff")
		app._render()
		await pause(30)
		if noeud("StaffHeadAttribut_soins") == null:
			load("res://ui/immersive08/staff_services.gd")._tableau(app, 1)
			app.management_ui.staff.vue = "attributs"
			app._render()
			await pause(30)
		verifier(noeud("StaffHeadAttribut_analyse") != null and noeud("StaffAttribut_analyse") != null, "tableau des candidats" + t)
		if noeud("StaffTableHead") != null:
			var tete := noeud("StaffHeadAttribut_analyse").get_global_rect()
			var cellule := noeud("StaffAttribut_analyse").get_global_rect()
			verifier(absf(tete.end.x - cellule.end.x) < 2.0, "colonnes alignées" + t)
			verifier(cellule.end.x <= taille.x, "tableau dans l'écran" + t)
			entier(noeud("StaffTableHead"), "tête du tableau" + t)
			var ligne := noeud("StaffAttribut_analyse").get_parent() as Control
			entier(ligne, "ligne du tableau" + t)
		await shot("candidats")
		# Carrière « En fourchette » : mêmes places, deux bornes.
		var exact := str(candidat.attributs)
		candidat.attributs = "J".repeat(19)
		candidat.attributsHaut = "N".repeat(19)
		await fiche(candidat)
		verifier(places() == reference and (noeud("Attribut_soins") as Label).text == "10-14", "fourchettes" + t)
		entier(noeud("StaffQualitiesCard"), "fourchettes" + t)
		await shot("fiche-fourchettes")
		candidat.attributs = exact
		candidat.erase("attributsHaut")
	terminer()

func terminer() -> void:
	print("ATTRIBUTS ", JSON.stringify({"failures": failures}))
	app.queue_free()
	await pause()
	quit(0 if failures.is_empty() else 1)
