extends SceneTree
# Santé lisible (maquette E1, 07/12/2026) : colonne INFO de l'Effectif et de la Composition. Pastilles empilées au
# repos (la plus grave devant), déployées au survol avec un mot, clic = petite fenêtre ; une seule pastille par maillot ;
# 1280 × 720, 1920 × 1080 et 2560 × 1440 sans coupe ni chevauchement de colonne. Carrière Monde réelle, états injectés.
const Flow = preload("helpers/contextual_flow.gd")
const Sante = preload("res://ui/pastilles_sante.gd")
const Selection = preload("res://ui/immersive08/tactics_selection.gd")
var app: Control
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: " + message)

func settle(frames := 8) -> void:
	for frame in frames: await process_frame

func wait_idle(limit_ms := 240000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func finish() -> void:
	print("SANTE LISIBLE : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	if app != null: app.bridge.stop()
	quit(0 if failures.is_empty() else 1)

func capture(id: String) -> void:
	var dossier := OS.get_environment("CD_CAPTURE_DIR")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	if is_instance_valid(app.coach): app.coach.close()
	await settle(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dossier.path_join(id + ".png"))

func ecran(noeud: Control) -> Rect2:
	var t := noeud.get_global_transform()
	return Rect2(t.origin, noeud.size * t.get_scale())

func joueur(id: String) -> Dictionary:
	for p: Dictionary in app.model.squad:
		if str(p.id) == id: return p
	return {}

## États injectés dans le modèle affiché (le moteur n'en a aucun au premier jour).
func injecter(ids: Array) -> void:
	var sante: Dictionary = app.model.clubLife.santeLisible
	var a: Dictionary = joueur(ids[0])
	a.condition = 58.0
	sante.joueurs[ids[0]] = {"niveau": "haut", "raisons": {"condition": true, "enchainement": true, "fragilite": true, "retour": true}}
	var b: Dictionary = joueur(ids[1])
	b.injury = 3.0
	b.injuryType = "mollet"
	var c: Dictionary = joueur(ids[2])
	c.injury = 2.0
	c.commotion = {"n": 1, "derniere": "2026-09-22", "retour": "2026-10-04", "enCours": true}
	sante.blesses = [{"id": ids[1], "cause": "training", "type": "mollet", "date": "2026-09-20", "retour": "2026-10-11"},
		{"id": ids[2], "cause": "match", "type": "commotion", "date": "2026-09-22", "retour": "2026-10-04", "commotion": {
			"hia": [{"numero": 1, "date": "2026-09-22", "fait": true}, {"numero": 2, "date": "2026-09-22", "fait": true}, {"numero": 3, "date": "2026-09-24", "fait": true}],
			"etape": 3, "etapes": ["Activité légère", "Aérobie", "Exercice seul", "Sans contact", "Contact", "Match"].map(func(n: String): return {"nom": n, "debut": "2026-09-27"}),
			"retour": "2026-10-04", "possible": "2026-09-29"}}]
	joueur(ids[3]).suspension = 2
	var e: Dictionary = joueur(ids[4])
	if not e.get("playerFacts") is Dictionary: e.playerFacts = {}
	e.playerFacts.onInternationalDuty = true
	sante.joueurs[ids[5]] = {"niveau": "moyen", "raisons": {"condition": true, "enchainement": false, "fragilite": false, "retour": false}}

func case_info(id: String, racine: Node = null) -> Button:
	return (racine if racine != null else app).find_child("SanteInfo_" + id.validate_node_name(), true, false) as Button

## La case INFO tient dans sa ligne, dans l'écran, et ne touche aucun texte ni bouton voisin visible.
func sans_chevauchement(case_: Button, contexte: String) -> void:
	var ligne := case_.get_parent() as Control
	var zone := ecran(case_)
	check(ecran(ligne).grow(1.0).encloses(zone), contexte + " : case INFO dans sa ligne")
	check(Rect2(Vector2.ZERO, Vector2(root.size)).encloses(zone), contexte + " : case INFO dans l'écran %s %s" % [zone, root.size])
	for p: Node in case_.find_children("Sante*", "Control", true, false):
		check(zone.grow(1.0).encloses(ecran(p as Control)), contexte + " : pastille entière dans la case")
	var code := case_.find_child("Code", true, false) as Label
	check(code.get_theme_font("font").get_string_size(code.text, HORIZONTAL_ALIGNMENT_LEFT, -1, code.get_theme_font_size("font_size")).x <= ecran(code).size.x + 1.0, contexte + " : code non coupé")
	for n: Node in ligne.find_children("*", "Control", true, false):
		var autre := n as Control
		if autre == case_ or case_.is_ancestor_of(autre) or not autre.is_visible_in_tree(): continue
		var rect := ecran(autre)
		if autre is Label:
			var l := autre as Label
			if l.text.is_empty(): continue
			var w := minf(rect.size.x, l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x * l.get_global_transform().get_scale().x)
			if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER: rect.position.x += (rect.size.x - w) / 2.0
			elif l.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT: rect.position.x += rect.size.x - w
			rect.size.x = w
		elif not (autre is Button and (autre as Button).text != ""): continue
		var commun := zone.intersection(rect)
		check(commun.size.x <= 1.0 or commun.size.y <= 1.0, contexte + " : INFO sans chevauchement avec %s « %s »" % [autre.name, autre.get("text")])

func clic_case(id: String) -> Control:
	var case_ := case_info(id)
	check(case_ != null, "Case INFO présente : " + id)
	if case_ == null: return null
	case_.pressed.emit()
	await settle()
	return Sante.fenetre(app)

func texte_de(racine: Node, nom: String) -> String:
	var l := racine.find_child(nom, true, false) as Label if racine != null else null
	return l.text if l != null else ""

var _souris_avant := Vector2.ZERO

func souris(position: Vector2, masque: int = 0) -> void:
	var mouvement := InputEventMouseMotion.new()
	mouvement.position = position
	mouvement.global_position = position
	mouvement.relative = position - _souris_avant
	_souris_avant = position
	mouvement.button_mask = masque
	root.push_input(mouvement)
	await process_frame

func clic(position: Vector2, appui: bool) -> void:
	var bouton := InputEventMouseButton.new()
	bouton.button_index = MOUSE_BUTTON_LEFT
	bouton.pressed = appui
	bouton.button_mask = MOUSE_BUTTON_MASK_LEFT if appui else 0
	bouton.position = position
	bouton.global_position = position
	root.push_input(bouton)
	await process_frame

## Pastilles sur le joueur de la place `slot`, puis écran redessiné.
func signaler(slot: int) -> void:
	var id := str(Selection.occupant(app.model, slot).get("id", ""))
	joueur(id).condition = 58.0
	app.model.clubLife.santeLisible.joueurs[id] = {"niveau": "haut", "raisons": {"condition": true}}
	app._render()
	await settle(30)

func controle(nom: String, enfant: String = "") -> Control:
	var n := app.find_child(nom, true, false) as Control
	if n == null or enfant.is_empty(): return n
	return n.find_child(enfant, true, false) as Control

## Vrai cliqué-déposé à la souris d'une place à une autre, en partant ou en lâchant sur une pastille.
## `prefixe` : maillots (LineupSlot) ou lignes de la feuille (TacticsRow) ; `pastilles` : motif de la pastille.
func glisser_pastille(contexte: String, prefixe: String, pastilles: String, depuis_pastille: bool) -> void:
	var paire := []
	for a in 15:
		for b in 15:
			var data: Variant = Selection.payload(app, str(Selection.occupant(app.model, a).get("id", "")), a)
			var retour: Variant = Selection.payload(app, str(Selection.occupant(app.model, b).get("id", "")), b)
			# Échange dans les deux sens : aucune place de la feuille ne reste vide après le dépôt.
			if paire.is_empty() and a != b and retour != null and data != null and Selection.can_drop(app, data, b) and Selection.can_drop(app, retour, a) and controle(prefixe + "%02d" % (a + 1)) != null and controle(prefixe + "%02d" % (b + 1)) != null: paire = [a, b]
	check(not paire.is_empty(), contexte + " : deux places échangeables")
	if paire.is_empty(): return
	var glisse := str(Selection.occupant(app.model, paire[0]).id)
	await signaler(paire[0] if depuis_pastille else paire[1])
	var depart := controle(prefixe + "%02d" % (paire[0] + 1), pastilles if depuis_pastille else "")
	var arrivee := controle(prefixe + "%02d" % (paire[1] + 1), "" if depuis_pastille else pastilles)
	check(depart != null and arrivee != null, contexte + " : pastille à l'écran")
	if depart == null or arrivee == null: return
	var de := ecran(depart).get_center()
	var vers := ecran(arrivee).get_center()
	await souris(de)
	await settle(3)
	await clic(de, true)
	for etape in range(1, 16): await souris(de.lerp(vers, etape / 15.0), MOUSE_BUTTON_MASK_LEFT)
	await souris(vers + Vector2(1, 1), MOUSE_BUTTON_MASK_LEFT)
	await settle(2)
	check(root.gui_is_dragging(), contexte + " : le glisser est parti")
	check(Sante.plateau(app) == null, contexte + " : aucun plateau pendant le glisser")
	await clic(vers, false)
	await wait_idle()
	await settle(20)
	check(str(Selection.occupant(app.model, paire[1]).get("id", "")) == glisse, contexte + " : joueur déposé")
	check(Sante.fenetre(app) == null, contexte + " : le glisser n'ouvre pas la petite fenêtre")
	Sante.replier(app)
	await souris(Vector2(2, 2))

## Saisir une ligne près de son bord et tirer vers la ligne voisine, toutes deux à pastilles : le joueur est échangé, rien
## ne se déploie ni ne se replie sous le bouton enfoncé et la petite fenêtre ne s'ouvre pas.
func glisser_voisines(nom: String) -> void:
	var paire := []
	for a in 14:
		for sens: int in [1, -1]:
			var b := a + sens
			if b < 0 or not paire.is_empty(): continue
			var data: Variant = Selection.payload(app, str(Selection.occupant(app.model, a).get("id", "")), a)
			var retour: Variant = Selection.payload(app, str(Selection.occupant(app.model, b).get("id", "")), b)
			if data != null and retour != null and Selection.can_drop(app, data, b) and Selection.can_drop(app, retour, a): paire = [a, b]
	check(not paire.is_empty(), nom + " : deux lignes voisines échangeables")
	if paire.is_empty(): return
	for de_haut: bool in [false, true]:
		for pas: int in [1, 6]:
			var a: int = paire[1] if de_haut else paire[0]
			var b: int = paire[0] if de_haut else paire[1]
			for slot: int in [a, b]:
				var id := str(Selection.occupant(app.model, slot).get("id", ""))
				joueur(id).condition = 58.0
				app.model.clubLife.santeLisible.joueurs[id] = {"niveau": "haut", "raisons": {"condition": true}}
			app._render()
			await settle(30)
			var contexte := "%s voisines %d→%d en %d pas" % [nom, a + 1, b + 1, pas]
			var glisse := str(Selection.occupant(app.model, a).id)
			var depart := controle("TacticsRow%02d" % (a + 1), "SanteInfo_*")
			var arrivee := controle("TacticsRow%02d" % (b + 1), "SanteInfo_*")
			check(depart != null and arrivee != null, contexte + " : deux pastilles à l'écran")
			if depart == null or arrivee == null: return
			var zone := ecran(depart)
			var de := Vector2(zone.get_center().x, zone.position.y + 2.0 if b < a else zone.end.y - 2.0)
			var vers := ecran(arrivee).get_center()
			await souris(zone.get_center())
			await settle(3)
			await souris(de)
			await settle(3)
			await clic(de, true)
			for etape in range(1, pas + 1): await souris(de.lerp(vers, float(etape) / pas), MOUSE_BUTTON_MASK_LEFT)
			await souris(vers + Vector2(1, 1), MOUSE_BUTTON_MASK_LEFT)
			await settle(2)
			check(root.gui_is_dragging(), contexte + " : le glisser est parti")
			await clic(vers, false)
			await wait_idle()
			await settle(20)
			check(str(Selection.occupant(app.model, b).get("id", "")) == glisse, contexte + " : joueur déposé")
			check(Sante.fenetre(app) == null, contexte + " : pas de petite fenêtre")
			Sante.fermer(app)
			Sante.replier(app)
			await souris(Vector2(2, 2))

class Directeur extends Node:
	var app: Control
	var view: Control
	func _refresh_controls() -> void: pass

func textes(racine: Node) -> String:
	var sortie := PackedStringArray()
	for n: Node in racine.find_children("*", "Control", true, false):
		if (n is Label or n is Button) and not str(n.get("text")).is_empty(): sortie.append(str(n.get("text")))
	return " | ".join(sortie)

## Commotion : dossier de l'Infirmerie, fenêtre détaillée, historique et XV adverse disent la date de la liste, jamais des semaines.
func dates_commotion(id: String) -> void:
	var p := joueur(id)
	var directeur := Directeur.new()
	directeur.app = app
	root.add_child(directeur)
	var salle: Control = load("res://ui/contextual/medical_room_view.gd").new()
	salle.director = directeur
	directeur.view = salle
	app.add_child(salle)
	salle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	salle.update_frame(app.model, {"playerId": id})
	await settle(12)
	var dossier := salle.find_child("MedicalDossier", true, false)
	var lu := textes(dossier) if dossier != null else "absent"
	check(salle.selected_id == id and lu.contains("RETOUR 04/10") and not lu.contains("SEM."), "Infirmerie, dossier : date du protocole (%s)" % lu)
	await capture("infirmerie-commotion")
	salle.queue_free()
	directeur.queue_free()
	await settle()
	Sante.detail(app, id)
	await settle(12)
	var tuile := app.find_child("FenetreBlessureRetour", true, false)
	lu = textes(tuile).to_lower() if tuile != null else "absente"
	check(lu.contains("04/10") and not lu.contains("sem."), "Fenêtre détaillée : date du protocole (%s)" % lu)
	check(app.find_child("FenetreBlessureSemaine1", true, false) == null, "Fenêtre détaillée : pas de cases de semaines")
	await capture("detail-commotion")
	var hote := app.find_child("FenetreBlessureHote", true, false)
	if hote != null: hote.queue_free()
	app._render()
	await settle(12)
	var historique: Variant = app.model.clubLife.get("testsPhysiques")
	if not historique is Dictionary: historique = {}
	if not historique.get("historique") is Dictionary: historique.historique = {}
	historique.historique[id] = [{"date": "2026-09-22", "type": "commotion", "semaines": 2, "cause": "match", "enCours": true}]
	app.model.clubLife.testsPhysiques = historique
	var carte := Panel.new()
	app.add_child(carte)
	load("res://ui/immersive08/fiche_blessures.gd").construire(carte, app, p)
	var duree := carte.find_child("FicheBlessuresDuree1", true, false) as Label
	check(duree != null and duree.text.ends_with("retour 04/10") and not duree.text.contains("sem."), "Historique des blessures : date du protocole (%s)" % (duree.text if duree != null else "absente"))
	carte.queue_free()
	var preparation: Control = load("res://ui/immersive08/preparation_xv.gd").new()
	var remarque := str(preparation._remarque(p, "")[0])
	check(remarque.contains("retour 04/10") and not remarque.contains("sem."), "XV adverse : date du protocole (%s)" % remarque)
	preparation.match_context.free()
	preparation.free()

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	app._command("new_career", {"mode": "world-champ", "club": 102, "start": "premiers-clubs"})
	await wait_idle()
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach): app.coach.close()
	check(app.model.clubLife.get("santeLisible") is Dictionary, "Projection santeLisible présente")
	check(not Selection.occupant(app.model, 0).is_empty(), "XV composé")
	app._navigate("Effectif")
	await settle(12)
	var page := app.find_child("CarnetSquad", true, false)
	var ids: Array = page.rows.get_children().filter(func(n: Node): return n is Button and n.has_meta("player_id")).slice(0, 6).map(func(n: Node): return str(n.get_meta("player_id")))
	check(ids.size() == 6, "Six joueurs affichés")
	if ids.size() < 6: return finish()
	injecter(ids)
	var attendus := [["haut", "rep", "fat"], ["bles"], ["comm"], ["susp"], ["sel"], ["surv"]]
	for i in 6:
		check(Sante.etats(app, joueur(ids[i])) == Array(attendus[i], TYPE_STRING, "", null), "États %d : %s" % [i, Sante.etats(app, joueur(ids[i]))])

	# Une seule date de retour pour le commotionné, et la case « Indisponibles » le compte à part.
	var commotionne := joueur(ids[2])
	var dispo: Dictionary = load("res://ui/immersive08/fiche_commune.gd").disponibilite(app, commotionne, "squad")
	check(str(dispo.texte).ends_with("retour 04/10") and not str(dispo.texte).contains("sem."), "Fiche : date du protocole (%s)" % dispo.texte)
	app._render()
	await settle(30)
	var case_indispos := app.find_child("EffectifTuileIndisponibles", true, false) as Button
	check(case_indispos != null and case_indispos.accessibility_name.contains("1 commotion") and case_indispos.accessibility_name.contains("1 blessé ·"), "Indisponibles : commotion à part (%s)" % (case_indispos.accessibility_name if case_indispos != null else "absente"))

	await dates_commotion(ids[2])

	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]:
		var nom := "%d" % taille.x
		root.size = taille
		await settle(4)
		app._render()
		await settle(30)
		check(app.find_child("RosterColumn_INFO", true, false) != null and app.find_child("RosterColumn_STATUT", true, false) != null, nom + " : colonnes INFO et STATUT distinctes")
		check(app.find_child("RosterBadge_Blesse", true, false) == null, nom + " : plus de badge blessure derrière le nom")
		for i in 6:
			var case_ := case_info(ids[i])
			check(case_ != null, nom + " : case INFO %d" % i)
			if case_ != null: sans_chevauchement(case_, "%s Effectif %d" % [nom, i])
		var pile := case_info(ids[0])
		if pile == null: continue
		check(str(pile.find_child("SanteDevant", false, false).get_meta("etat")) == "haut", nom + " : la plus grave devant")
		check(pile.find_child("SanteDos_rep", false, false) != null and pile.find_child("SanteDos_fat", false, false) != null, nom + " : les autres empilées derrière")
		check(Sante.plateau(app) == null, nom + " : rien de déployé au repos")
		await capture("effectif-repos-" + nom)
		pile.mouse_entered.emit()
		var plateau := Sante.plateau(app)
		check(plateau != null, nom + " : plateau au survol")
		if plateau != null:
			plateau.set_meta("tenu", true)
			await settle()
			var items := ["haut", "rep", "fat"].map(func(k: String): return plateau.find_child("SanteEtat_" + k, false, false) as Button)
			check(items.all(func(b): return b != null), nom + " : trois pastilles côte à côte")
			if items.all(func(b): return b != null):
				check(not ecran(items[0]).intersects(ecran(items[1])) and not ecran(items[1]).intersects(ecran(items[2])), nom + " : pastilles déployées sans recouvrement")
				items[2].mouse_entered.emit()
				await settle()
				check(texte_de(plateau, "Mot") == "Fatigué", nom + " : un mot au-dessus de la pastille visée")
			check(Rect2(Vector2.ZERO, Vector2(root.size)).encloses(ecran(plateau)), nom + " : plateau dans l'écran")
			await capture("effectif-survol-" + nom)
			Sante.replier(app)
		var route := str(app.route)
		var f := await clic_case(ids[0])
		check(f != null and str(app.route) == route, nom + " : clic = petite fenêtre, sans quitter l'écran")
		if f != null:
			for r in ["condition", "enchainement", "fragilite", "retour"]:
				check(f.find_child("SanteRaison_" + r, true, false) != null, nom + " : raison en icône " + r)
			for l: Node in f.find_children("*", "Label", true, false):
				check(not (l as Label).text.contains("%"), nom + " : aucun pourcentage dans la fenêtre")
			check(Rect2(Vector2.ZERO, Vector2(root.size)).encloses(ecran(f.get_node("SanteCarte"))), nom + " : fenêtre entière à l'écran")
			await capture("effectif-fenetre-risque-" + nom)
		Sante.fermer(app)
		f = await clic_case(ids[1])
		check(texte_de(f, "SanteCause") == "Entraînement" and texte_de(f, "SanteDate") == "20/09" and texte_de(f, "SanteRetour") == "11/10" and texte_de(f, "SanteType") != "", nom + " : blessé = cause, type, date, retour")
		check(f != null and f.find_child("SanteDetail", true, false) != null, nom + " : flèche vers la fenêtre détaillée")
		await capture("effectif-fenetre-blesse-" + nom)
		Sante.fermer(app)
		f = await clic_case(ids[2])
		check(f != null and f.find_child("SanteHIA3", true, false) != null and f.find_child("SanteEtape6", true, false) != null and texte_de(f, "SanteRetour") == "04/10", nom + " : commotion = HIA, six étapes, retour")
		if f != null: check(Rect2(Vector2.ZERO, Vector2(root.size)).encloses(ecran(f.get_node("SanteCarte"))), nom + " : fenêtre commotion entière")
		await capture("effectif-fenetre-commotion-" + nom)
		Sante.fermer(app)
		f = await clic_case(ids[4])
		check(f != null and f.find_child("SanteDetail", true, false) == null, nom + " : pas de flèche hors blessure")
		for l: Node in (f.find_children("*", "Label", true, false) if f != null else []):
			check((l as Label).text != "—", nom + " : pas de date inconnue affichée")
		Sante.fermer(app)
		f = await clic_case(ids[3])
		check(texte_de(f, "SanteMatchs") == "2" and texte_de(f, "SanteRetour") != "", nom + " : suspendu = matchs restants et retour")
		var echap := InputEventKey.new()
		echap.keycode = KEY_ESCAPE
		echap.pressed = true
		root.push_input(echap)
		await settle()
		check(Sante.fenetre(app) == null and str(app.route) == route, nom + " : Échap ferme la fenêtre")

	# Composition : feuille, candidats, maillots.
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]:
		var nom := "%d" % taille.x
		root.size = taille
		await settle(4)
		app._navigate("Composition")
		Selection.state(app).vue = "feuille"
		app._render()
		await settle(30)
		await wait_idle()
		var titulaire := str(Selection.occupant(app.model, 0).get("id", ""))
		var sante: Dictionary = app.model.clubLife.santeLisible
		var p := joueur(titulaire)
		p.condition = 58.0
		sante.joueurs[titulaire] = {"niveau": "haut", "raisons": {"condition": true}}
		app._render()
		await settle(30)
		check(app.find_child("TacticsColonneInfo", true, false) != null, nom + " : colonne INFO de la feuille")
		var carte := app.find_child("LineupSlot01", true, false)
		var unes: Array = carte.find_children("SanteUne_*", "Button", true, false) if carte != null else []
		check(unes.size() == 1, nom + " : une seule pastille sur le maillot (%d, %s, %s)" % [unes.size(), Sante.etats(app, Selection.occupant(app.model, 0)), carte.get_class() if carte != null else "absente"])
		for n: Node in app.find_children("SanteInfo_*", "Button", true, false):
			var case_ := n as Button
			var zone := case_.get_parent() as Control
			var defile := zone.get_parent()
			while defile != null and not defile is ScrollContainer: defile = defile.get_parent()
			if case_.is_visible_in_tree() and defile != null and ecran(defile).encloses(ecran(zone)): sans_chevauchement(case_, nom + " Composition " + str(zone.name))
		await capture("composition-" + nom)
		var une := carte.find_child("SanteUne_*", true, false) as Button if carte != null else null
		if une != null:
			une.pressed.emit()
			await settle()
			check(Sante.fenetre(app) != null, nom + " : clic sur la pastille du maillot = petite fenêtre")
			await capture("composition-fenetre-" + nom)
			Sante.fermer(app)
		var voir := app.find_child("TacticsRowCandidates", true, false) as Button
		if voir == null:
			(app.find_child("TacticsRow01", true, false) as Button).pressed.emit()
			await settle(20)
			voir = app.find_child("TacticsRowCandidates", true, false) as Button
		check(voir != null, nom + " : accès aux candidats")
		if voir != null:
			voir.pressed.emit()
			await settle(30)
			check(app.find_child("CandidateColonne_info", true, false) != null, nom + " : colonne INFO des candidats")
			var cases := app.find_child("TacticsCandidateRows", true, false).find_children("SanteInfo_*", "Button", true, false)
			check(not cases.is_empty(), nom + " : pastilles des candidats et indisponibles")
			var vue := app.find_child("TacticsCandidateScroll", true, false) as Control
			for n: Node in cases:
				if ecran(vue).encloses(ecran((n as Control).get_parent())): sans_chevauchement(n as Button, nom + " Candidats " + str(n.name))
			await capture("candidats-" + nom)
		Selection.state(app).vue = "feuille"
		Selection.state(app).player_id = ""
		Selection.state(app).mode = "bench"
		app._render()
		await settle(30)
		for d: bool in [true, false]:
			var sens := "départ pastille" if d else "lâcher sur pastille"
			await glisser_pastille("%s maillot, %s" % [nom, sens], "LineupSlot", "SanteUne_*", d)
			await glisser_pastille("%s ligne, %s" % [nom, sens], "TacticsRow", "SanteInfo_*", d)
		await glisser_voisines(nom)
	finish()
