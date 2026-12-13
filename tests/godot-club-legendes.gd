extends SceneTree
## Club › Histoire › Légendes (maquette A et scène d'adieux, 07/12/2026) : Godot réel + worker réel, carrière Monde.
## 1. Partie préparée par tests/godot-club-legendes.cjs (club 32, saison close) : un cadre part, sa scène s'ouvre depuis
##    « Les adieux », avale le clavier, se quitte par « Saluer », « Au Panthéon » ou Échap.
## 2. Carrière neuve : XV incomplet, aucune scène.  3. Page chargée au maximum (modèle posé par le test, noms inventés).
## À 1280×720, 1920×1080 et 2560×1440 : tout tient dans la fenêtre, aucun texte coupé, seules les listes défilent.
## CD_LEGENDES_CAPTURES=<dossier> (hors --headless) : captures du vrai jeu.
const Flow = preload("helpers/contextual_flow.gd")
const Club = preload("res://ui/immersive08/club_canvas.gd")
const Records = preload("res://ui/immersive08/histoire_records.gd")
const EntityLink = preload("res://ui/entity_link.gd")
const Carte = preload("res://ui/carte_joueur_survol.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const LISTES := ["ClubLegendsHallList", "ClubLegendsFarewellList"]
var app: Control
var checks := 0
var failures: Array[String] = []
var captures: Array[String] = []
var sortie := OS.get_environment("CD_LEGENDES_CAPTURES")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)
func settle(n: int = 10) -> void:
	for frame in n: await process_frame
func attendre() -> void:
	var until := Time.get_ticks_msec() + 60000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
func command(id: String, payload: Dictionary = {}) -> bool:
	var accepted: bool = app._command(id, payload)
	await attendre()
	var ok: bool = accepted and not app.waiting and app.bridge.last_response_ok
	check(ok, "Préparation · " + id + " · " + str(app.last_error))
	return ok
func found(id: String) -> Control: return app.root_content.find_child(id, true, false) as Control
func scene_ouverte() -> Control: return app.get_node_or_null("ClubFarewellStage") as Control
func taille(t: Vector2i) -> void:
	root.size = t
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(t)
	await settle(6)
func page() -> void:
	app.management_ui.erase("competition_page")
	app.management_ui[Club.KEY] = "history"
	app.management_ui[Records.KEY] = "legendes"
	app._navigate("Club"); await settle()
func capture(nom: String) -> void:
	if sortie.is_empty() or DisplayServer.get_name() == "headless": return
	await settle(40)
	if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()  # bulle et voile de Gabi : hors sujet pour l'image
	var guidage: Node = app.get_node_or_null("GabiGuidage")
	if guidage != null: guidage.free()
	await settle(12)
	await RenderingServer.frame_post_draw
	var fichier := sortie.path_join(nom + ".png")
	check(root.get_texture().get_image().save_png(fichier) == OK, "Capture " + nom)
	captures.append(fichier)

func dans_liste(n: Node, racine: Node) -> bool:
	var p := n.get_parent()
	while p != null and p != racine:
		if p is ScrollContainer: return true
		p = p.get_parent()
	return false

func tient(racine: Control, cle: String) -> void:
	var fenetre := Rect2(Vector2.ZERO, Vector2(root.size)).grow(1)
	check(racine != null and racine.is_visible_in_tree(), cle + " : affiché")
	if racine == null: return
	check(fenetre.encloses(racine.get_global_rect()), "%s : tout dans la fenêtre (%s pour %s)" % [cle, racine.get_global_rect(), root.size])
	for s: Node in racine.find_children("*", "ScrollContainer", true, false):
		check(str(s.name) in LISTES, cle + " : seules les listes défilent (%s)" % s.name)
	var coupes: Array[String] = []
	var dehors: Array[String] = []
	for n: Node in racine.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text.strip_edges().is_empty(): continue
		var police := l.get_theme_font("font")
		var w := police.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
		if w > l.size.x + 1.0: coupes.append("%s « %s » %d/%d" % [l.name, l.text, w, l.size.x])
		if not dans_liste(l, racine):
			var zone := l.get_global_rect()
			if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER: zone.position.x += (zone.size.x - w) / 2.0
			elif l.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT: zone.position.x += zone.size.x - w
			zone.size.x = w
			if not fenetre.encloses(zone): dehors.append(l.text)
	check(coupes.is_empty(), "%s : %d texte(s) coupé(s) %s" % [cle, coupes.size(), ", ".join(coupes.slice(0, 8))])
	check(dehors.is_empty(), "%s : %d texte(s) hors fenêtre %s" % [cle, dehors.size(), ", ".join(dehors.slice(0, 8))])

## Textes des maillots : dans la pelouse et sans chevauchement d'un joueur à l'autre.
func pelouse(cle: String) -> void:
	var terrain := found("ClubLegendsPitch")
	check(terrain != null, cle + " : pelouse")
	if terrain == null: return
	var zones: Array = []
	for i in range(1, 16):
		var maillot := found("ClubLegendShirt_%d" % i)
		check(maillot != null, cle + " : maillot %d" % i)
		if maillot == null: continue
		for n: Node in maillot.find_children("*", "Label", true, false):
			var l := n as Label
			var w := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
			var r := l.get_global_rect()
			if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER: r.position.x += (r.size.x - w) / 2.0
			r.size.x = w
			r = r.grow_individual(0, -r.size.y * .12, 0, -r.size.y * .12)
			check(terrain.get_global_rect().grow(2).encloses(r), "%s : « %s » dans la pelouse" % [cle, l.text])
			for autre: Array in zones:
				if autre[0] != i: check(not r.intersects(autre[1]), "%s : « %s » (%d) chevauche « %s » (%d)" % [cle, l.text, i, autre[2], autre[0]])
			zones.append([i, r, l.text])

## Page conforme au modèle.
func contenu(cle: String) -> void:
	var data: Dictionary = app.model.get("legendesClub", {})
	for m: Dictionary in data.get("xv", []):
		var maillot := found("ClubLegendShirt_%d" % int(m.numero))
		if maillot == null: continue
		var j: Variant = m.get("joueur")
		var t: Variant = m.get("titulaire")
		var attendu := str(j.etat) if j is Dictionary else ("titulaire" if t is Dictionary else "vide")
		check(str(maillot.get_meta("etat", "")) == attendu, "%s : maillot %d %s" % [cle, int(m.numero), attendu])
		if j is Dictionary:
			var lien := found("ClubLegendShirtLink_%d" % int(m.numero))
			check((lien != null) == (j.get("id") != null and EntityLink.available(app, "player", j.id)), "%s : maillot %d cliquable ssi le joueur existe" % [cle, int(m.numero)])
		elif t is Dictionary:
			check(maillot.find_child("ClubLegendShirtDashed", true, false) != null and maillot.find_child("ClubLegendShirtGames", true, false) == null, "%s : titulaire %d en pointillé, sans chiffre" % [cle, int(m.numero)])
			check(found("ClubLegendShirtLink_%d" % int(m.numero)) != null, "%s : titulaire %d cliquable" % [cle, int(m.numero)])
	var legendes_xv: int = data.get("xv", []).filter(func(m: Dictionary) -> bool: return m.get("joueur") is Dictionary).size()
	var compteur := found("ClubLegendsFilled")
	check((compteur != null) == (legendes_xv < 15), cle + " : compteur du XV seulement s'il est incomplet")
	if compteur != null:
		check((compteur.find_children("*", "Label", true, false)[0] as Label).text == "%d / 15" % legendes_xv, cle + " : les titulaires ne comptent pas")
	var pantheon: Array = data.get("pantheon", [])
	for colonne: String in ["titres", "matchs", "essais", "points"]:
		var connue := pantheon.any(func(l: Dictionary) -> bool: return l.get(colonne) != null)
		check((found("ClubLegendHead_" + colonne) != null) == connue, "%s : colonne %s seulement si une valeur est connue" % [cle, colonne])
	# En-têtes du Panthéon : aucun ne mord sur son voisin, le dernier au bord droit.
	var entetes: Array = []
	for n: Node in app.root_content.find_children("ClubLegendHead_*", "Label", true, false):
		var e := n as Label
		var w := e.get_theme_font("font").get_string_size(e.text, HORIZONTAL_ALIGNMENT_LEFT, -1, e.get_theme_font_size("font_size")).x
		var r := e.get_global_rect()
		if e.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER: r.position.x += (r.size.x - w) / 2.0
		elif e.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT: r.position.x += r.size.x - w
		r.size.x = w
		for autre: Array in entetes: check(not r.intersects(autre[0]), "%s : en-têtes « %s » et « %s » séparés" % [cle, e.text, autre[1]])
		entetes.append([r, e.text])
	if found("ClubLegendHead_points") != null:
		var bord := found("ClubLegendsHall").get_global_rect().end.x
		check(bord - found("ClubLegendHead_points").get_global_rect().end.x < bord * .03, cle + " : « Points » au bord droit")
	for i in pantheon.size():
		var rangee := found("ClubLegendRow_%d" % i)
		check(rangee != null and str(rangee.get_meta("etat", "")) == str(pantheon[i].etat), "%s : Panthéon ligne %d" % [cle, i])
		if rangee == null: continue
		var inconnue: bool = ["titres", "matchs", "essais", "points"].all(func(k: String) -> bool: return pantheon[i].get(k) == null)
		var points := rangee.find_child("ClubLegendPoints", true, false) as Label
		if inconnue: check(points == null and rangee.find_child("ClubLegendGames", true, false) == null, "%s : ligne sans donnée laissée vide" % cle)
		elif pantheon[i].get("points") == null and points != null: check(points.text == "–", "%s : points inconnus = « – »" % cle)
		var nom := rangee.find_child("ClubLegendName_%d" % i, true, false)
		check((nom is Button) == (pantheon[i].get("id") != null and EntityLink.available(app, "player", pantheon[i].id)), "%s : nom %d cliquable ssi le joueur existe" % [cle, i])
	var adieux: Array = data.get("adieux", [])
	check((found("ClubLegendsFarewells") != null) == (not adieux.is_empty()), cle + " : « Bientôt les adieux » seulement s'il y a des départs")
	var cadres: Array = data.get("cadres", [])
	check((found("ClubLegendsRegulars") != null) == (adieux.is_empty() and not cadres.is_empty()), cle + " : « Les cadres » à la place des départs")
	if adieux.is_empty():
		for i in cadres.size():
			check((found("ClubRegularName_%d" % i) is Button) and found("ClubRegularProfile_%d" % i) is Button, "%s : cadre %d cliquable" % [cle, i])
			var rangee := found("ClubRegularRow_%d" % i)
			check(rangee != null and rangee.find_children("*", "Label", true, false).any(func(n: Node) -> bool: return (n as Label).text == str(int(cadres[i].matchs))), "%s : cadre %d, ses matchs" % [cle, i])
	var cles: Array = data.get("scenes", []).map(func(s: Dictionary) -> String: return str(s.joueur.id))
	for i in adieux.size():
		check((found("ClubFarewellScene_%d" % i) != null) == (str(adieux[i].id) in cles), "%s : bouton « Les adieux » ssi la scène existe (%d)" % [cle, i])

func ecran(nom: String, tailles_capture: Array = [Vector2i(1920, 1080), Vector2i(1280, 720)]) -> void:
	for t: Vector2i in TAILLES:
		await taille(t)
		var cle := "%s %dx%d" % [nom, t.x, t.y]
		await page()
		check(found("ClubHistorySub_legendes") != null and found("ClubHistoryVisual") == null and found("ClubRecords") == null, cle + " : sous-onglet Légendes seul affiché")
		var rail := found("ClubHistorySubTabs")
		var dernier := found("ClubTab_history")
		check(rail != null and dernier != null and dernier.get_global_rect().end.x < rail.get_global_rect().position.x, cle + " : sous-onglets sans chevauchement")
		tient(found("ClubLegends"), cle)
		pelouse(cle)
		contenu(cle)
		if t in tailles_capture: await capture("%s-%d" % [nom, t.x])

func presser(nom: String, racine: Node, label: String) -> bool:
	var b := racine.find_child(nom, true, false) as BaseButton
	check(b != null and b.is_visible_in_tree() and not b.disabled, "Cliquable · " + label)
	if b == null: return false
	b.pressed.emit(); await settle()
	return true

func touche(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code; e.physical_keycode = code; e.pressed = true
	root.push_input(e)
	await settle()

func scene(nom: String) -> void:
	for t: Vector2i in TAILLES:
		await taille(t)
		var cle := "%s scène %dx%d" % [nom, t.x, t.y]
		await page()
		if not await presser("ClubFarewellScene_0", app.root_content, cle + " : Les adieux"): return
		var s := scene_ouverte()
		check(s != null, cle + " : scène ouverte")
		if s == null: return
		check(s.get_global_rect().encloses(Rect2(Vector2.ZERO, Vector2(root.size))), cle + " : plein écran")
		tient(s.find_child("ClubFarewellCanvas", true, false) as Control, cle)
		for id: String in ["ClubFarewellKind", "ClubFarewellName", "ClubFarewellStats", "ClubFarewellSalute"]:
			check(s.find_child(id, true, false) != null, cle + " : " + id)
		var aligne: bool = (s.get("scene") as Dictionary).get("match") is Dictionary
		check((s.find_child("ClubFarewellMatch", true, false) != null) == aligne, cle + " : dernier match seulement s'il a joué")
		# Les saisons, les chiffres, le bandeau du bas et les boutons ne se chevauchent pas.
		var bandes: Array = []
		for id: String in ["ClubFarewellName", "ClubFarewellStats", "ClubFarewellSeason_0", "ClubFarewellMatch", "ClubFarewellSalute"]:
			var n := s.find_child(id, true, false) as Control
			if n != null: bandes.append([id, n.get_global_rect()])
		for i in range(1, bandes.size()):
			check(bandes[i - 1][1].end.y <= bandes[i][1].position.y + 1, "%s : %s au-dessus de %s" % [cle, bandes[i - 1][0], bandes[i][0]])
		if t != Vector2i(2560, 1440): await capture("%s-adieux-%d" % [nom, t.x])
		var route: String = app.route
		await touche(KEY_1)
		await touche(KEY_M)
		check(app.route == route and scene_ouverte() != null, cle + " : le clavier ne traverse pas la scène")
		await presser("ClubFarewellSalute", s, cle + " : Saluer")
		check(scene_ouverte() == null and found("ClubLegends") != null, cle + " : « Saluer » revient aux Légendes")
	await taille(Vector2i(1920, 1080))
	await page()
	await presser("ClubFarewellScene_0", app.root_content, "Les adieux")
	# Visage d'un joueur de l'effectif : petite fenêtre ; Échap la ferme sans quitter la scène.
	if scene_ouverte() != null and scene_ouverte().find_child("ClubFarewellFace", true, false) != null:
		await presser("ClubFarewellFace", scene_ouverte(), "Visage")
		check(Carte.actuelle(app) != null and scene_ouverte() != null, "Visage : mini-fiche sur la scène")
		await touche(KEY_ESCAPE)
		check(Carte.actuelle(app) == null and scene_ouverte() != null, "Échap ferme d'abord la mini-fiche")
	await touche(KEY_ESCAPE)
	check(scene_ouverte() == null and found("ClubLegends") != null, "Échap quitte la scène montrée en entier, sans menu")
	await presser("ClubFarewellScene_0", app.root_content, "Les adieux")
	var s := scene_ouverte()
	if s == null: return
	var membre: bool = app.model.legendesClub.pantheon.any(func(x: Dictionary) -> bool: return str(x.get("id", "")) == str(s.scene.joueur.id))
	check((s.find_child("ClubFarewellHall", true, false) != null) == membre, "« Au Panthéon » seulement pour un membre")
	if membre:
		var id := str(s.scene.joueur.id)
		await presser("ClubFarewellHall", s, "Au Panthéon")
		check(scene_ouverte() == null, "« Au Panthéon » ferme la scène")
		var vises: Array = app.root_content.find_children("ClubLegendRow_*", "Panel", true, false).filter(func(r: Node) -> bool: return r.has_meta("surligne"))
		check(vises.size() == 1, "Sa ligne est mise en avant au Panthéon (%s)" % id)
		await capture("%s-au-pantheon-1920" % nom)

func cadres_en_saison() -> void:
	if not await Flow.settle_club_meetings(app, self, check): return
	app.coach.close()
	var d: Dictionary = app.model.get("legendesClub", {})
	check(d.get("adieux", []).is_empty() and d.get("cadres", []).size() == 2, "Début de saison : personne sur le départ, deux cadres")
	check(int(d.get("compteurs", {}).get("xvAvecToi", -1)) == 0, "Début de saison : personne n'entre au XV de légende")
	await ecran("cadres")
	var cadres: Array = d.get("cadres", [])
	if cadres.is_empty(): return
	await presser("ClubRegularName_0", app.root_content, "Nom d'un cadre")
	check(app.route != "Club", "Le cadre ouvre sa fiche (route %s)" % app.route)

## Scène d'un cadre non aligné au dernier match : aucun bloc « dernier match », donc jamais « 0′ ».
func scene_sans_match() -> void:
	var d := charge()
	d.scenes[0].match = null
	app.model["legendesClub"] = d
	await taille(Vector2i(1280, 720))
	await page()
	if not await presser("ClubFarewellScene_0", app.root_content, "Les adieux, non aligné"): return
	var s := scene_ouverte()
	check(s != null and s.find_child("ClubFarewellSalute", true, false) != null, "Non aligné : scène complète")
	if s == null: return
	check(s.find_child("ClubFarewellMatch", true, false) == null and s.find_child("ClubFarewellMinutes", true, false) == null, "Non aligné : pas de dernier match")
	tient(s.find_child("ClubFarewellCanvas", true, false) as Control, "scène non aligné")
	await capture("charge-adieux-non-aligne-1280")
	await presser("ClubFarewellSalute", s, "Saluer")

## Page chargée au maximum, noms inventés : longs noms, 23 membres, 4 départs, 12 saisons.
func charge() -> Dictionary:
	var noms := ["Maximilien-Alexandre VANDERSCHELDEN", "Callum HARDWICKE", "Teun OBRECHTSEN", "Niko SARVILAHTI", "Dario KELMINSKI", "Bram HOLLANDERSEN", "Arno BELTZ", "Jonas WEIR"]
	var postes := ["Pilier gauche", "Talonneur", "Pilier droit", "Deuxième ligne", "Deuxième ligne", "Troisième ligne aile", "Troisième ligne aile", "Numéro 8", "Demi de mêlée", "Demi d’ouverture", "Ailier", "Centre", "Centre", "Ailier", "Arrière"]
	var squad: Array = app.model.get("squad", [])
	var legende := func(i: int) -> Dictionary:
		var toi := i % 2 == 0
		var l := {"id": null, "nom": noms[i % noms.size()], "poste": postes[i % 15], "nation": null, "age": null, "de": 1998 + i % 12, "a": 2012 + i % 12,
			"periode": "%d-%d" % [1998 + i % 12, 2012 + i % 12], "matchs": 400 - i * 7, "essais": 12 + i, "points": 1318 if i % 3 == 0 else null,
			"titres": (1 + i % 3) if toi else null, "capitaine": 0, "avecToi": null, "etat": "avecToi" if toi else "avant"}
		if toi and i < squad.size():
			l.id = str(squad[i].id)
			l.avecToi = {"matchs": 100, "essais": 8, "points": 40, "saisons": 7}
		return l
	var xv: Array = []
	for i in 15: xv.append({"numero": i + 1, "poste": postes[i], "joueur": legende.call(i)})
	var pantheon: Array = []
	for i in 23: pantheon.append(legende.call(i))
	var adieux: Array = []
	var scenes: Array = []
	for i in 4:
		var a: Dictionary = legende.call(i * 2)
		a["motif"] = "retraite" if i % 2 == 0 else "finContrat"
		a.age = 34
		a.capitaine = 5
		a.titres = 3
		a.de = 2021
		a.periode = "2021-"
		adieux.append(a)
		var saisons: Array = []
		for n in 12: saisons.append({"saison": "%d-%02d" % [2026 + n, (27 + n) % 100], "matchs": 14 + n, "essais": 1, "points": 5, "titre": n % 3 == 1})
		scenes.append({"cle": "adieux:%d" % i, "joueur": a, "motif": a.motif, "rangMatchs": 2, "saisons": saisons,
			"match": {"pour": 31, "contre": 17, "adversaire": {"id": 0, "nom": "Kestrel Bay Rugby Football Club"}, "affluence": 15090, "minutes": 61}})
	return {"club": int(app.model.club.id), "saison": "2037-38", "compteurs": {"pantheon": 23, "xvAvecToi": 8, "adieux": 4},
		"xv": xv, "pantheon": pantheon, "adieux": adieux, "scenes": scenes}

func run() -> void:
	if not sortie.is_empty(): DirAccess.make_dir_recursive_absolute(sortie)
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate(); root.add_child(app)
	app.coach.speech.set_muted(true)
	await attendre()
	# 0. Seconde partie préparée (début de saison, quelques matchs) : personne sur le départ, « Les cadres ».
	if OS.get_environment("CD_LEGENDES_PARTIE") == "cadres":
		await cadres_en_saison()
		finish()
		return
	# 1. Saison close : un cadre part vraiment.
	var data: Variant = app.model.get("legendesClub")
	check(data is Dictionary and not data.get("scenes", []).is_empty(), "Partie préparée : scène d'adieux fournie par le moteur")
	if not data is Dictionary: finish(); return
	if not await Flow.settle_club_meetings(app, self, check): finish(); return
	app.coach.close()
	await ecran("depart")
	await scene("depart")
	# Sous-onglet au clic, puis un nom de joueur de l'effectif ouvre sa fiche.
	await taille(Vector2i(1920, 1080))
	app.management_ui[Records.KEY] = "saisons"
	app._navigate("Club"); await settle()
	await presser("ClubHistorySub_legendes", app.root_content, "Sous-onglet Légendes")
	check(app.route == "Club" and found("ClubLegends") != null, "Sous-onglet Légendes ouvert au clic")
	# 2. Carrière neuve : XV incomplet.
	if not await command("new_career", {"mode": "world-champ", "club": 29}): finish(); return
	if not await Flow.settle_club_meetings(app, self, check): finish(); return
	app.coach.close()
	var neuf: Array = app.model.legendesClub.xv
	check(neuf.any(func(m: Dictionary) -> bool: return m.get("joueur") == null and m.get("titulaire") is Dictionary), "Club 29 : XV incomplet, titulaires du moment")
	check(app.model.legendesClub.scenes.is_empty(), "Carrière neuve : aucune scène")
	await ecran("peu-connu")
	check(found("ClubLegendHead_matchs") == null, "Club 29 : aucune colonne vide au Panthéon")
	# 3. Page et scène chargées au maximum.
	app.model["legendesClub"] = charge()
	await ecran("charge")
	await scene("charge")
	var noms: Array = app.root_content.find_children("ClubLegendName_*", "Button", true, false)
	check(not noms.is_empty(), "Au moins un nom de joueur cliquable au Panthéon")
	if not noms.is_empty():
		await presser(str(noms[0].name), app.root_content, "Nom du Panthéon")
		check(app.route != "Club", "Le nom ouvre la fiche (route %s)" % app.route)
	await scene_sans_match()
	# Années connues, ni essais ni points : frise des années à la place.
	await taille(Vector2i(1280, 720))
	var peu := charge()
	for l: Dictionary in peu.pantheon:
		l.essais = null
		l.points = null
	app.model["legendesClub"] = peu
	await page()
	tient(found("ClubLegends"), "frise 1280")
	contenu("frise 1280")
	check(found("ClubLegendHead_annee0") != null and not app.root_content.find_children("ClubLegendYears", "Panel", true, false).is_empty(), "Frise des années")
	await capture("charge-frise-1280")
	# Sans donnée du moteur : le sous-onglet n'apparaît pas.
	app.model.erase("legendesClub")
	app.management_ui[Club.KEY] = "history"
	app.management_ui[Records.KEY] = "legendes"
	app._navigate("Club"); await settle()
	check(found("ClubHistorySub_legendes") == null and found("ClubLegends") == null and found("ClubHistoryVisual") != null, "Sans légendes : Saisons, sans le sous-onglet")
	finish()

func finish() -> void:
	print("CLUB LEGENDES ", JSON.stringify({"checks": checks, "failures": failures.slice(0, 40), "captures": captures.size()}))
	print("CLUB LEGENDES : %d contrôles, %d échec(s)" % [checks, failures.size()])
	if app != null: app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
