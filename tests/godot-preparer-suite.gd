extends SceneTree
## « Préparer la suite » dans le vrai jeu : place cliquée puis joueur cliqué, retirer, échanger, reprendre le match 1, tout
## vider et annuler, filtres, clavier, absents expliqués, rafale de clics, reprise dans la vraie feuille depuis l'écran et
## depuis la Composition, objectif tactique, essai des contrats dans le Planificateur ; textes entiers aux trois tailles,
## noms longs compris ; aucun clic ne reconstruit l'écran.
const Flow = preload("helpers/contextual_flow.gd")
const C = preload("res://ui/immersive08/components.gd")
var app: Control
var echecs: Array[String] = []
var controles := 0
var dossier := OS.get_environment("CD_SUITE_CAPTURES")

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	controles += 1
	if not ok:
		echecs.append(message)
		printerr("FAIL : " + message)

func settle(images := 6) -> void:
	for i in images: await process_frame

func moteur() -> void:
	var fin := Time.get_ticks_msec() + 60000
	await settle(2)
	while (app.waiting or not _solde()) and Time.get_ticks_msec() < fin: await process_frame
	check(not app.waiting and app.bridge.last_response_ok, "Commande acceptée (%s)" % app.last_command)
	app.timer.stop()
	await settle()

func _solde() -> bool:
	var e: Variant = app.management_ui.get("preparer_suite")
	return not e is Dictionary or e.attente.is_empty() and e.envoi.is_empty()

func nom(id: String) -> Control: return app.find_child(id, true, false) as Control

func clic(c: Control, id := "") -> bool:
	if c == null or not c.is_visible_in_tree():
		check(false, "Commande à cliquer : " + id)
		return false
	var r := c.get_global_rect()
	var point := r.position + r.size * Vector2(.5, .5)
	for appui: bool in [true, false]:
		var bouge := InputEventMouseMotion.new()
		bouge.position = point
		bouge.global_position = point
		Input.parse_input_event(bouge)
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = appui
		b.position = point
		b.global_position = point
		Input.parse_input_event(b)
		await process_frame
	await settle(3)
	return true

func clic_id(id: String) -> bool: return await clic(nom(id), id)

func touche(code: Key) -> void:
	for appui: bool in [true, false]:
		var t := InputEventKey.new()
		t.keycode = code
		t.physical_keycode = code
		t.pressed = appui
		Input.parse_input_event(t)
		await process_frame
	await settle(3)

func plan() -> Dictionary: return app.model.managerPlanning
func equipe(i: int) -> Array: return plan().fixtures[i].slots
func place(slot: int) -> Control: return nom("SuitePlace%02d" % (slot + 1))
func ligne(id: String) -> Control: return nom("SuiteLigne_" + id.validate_node_name())
func feuille() -> Array: return app.model.selection.slots.map(func(s: Dictionary): return s.playerId)
func lignes_visibles() -> Array: return nom("SuiteLignes").get_children().filter(func(b: Node): return (b as Control).visible)

func ouvrir() -> void:
	app._navigate("Préparation")
	await settle()
	await clic_id("PreparationManagerPlanning")
	await settle()

func textes(noeud: Node) -> String:
	var mots: Array = []
	for l: Node in noeud.find_children("*", "Label", true, false):
		if (l as Label).is_visible_in_tree(): mots.append((l as Label).text)
	return " | ".join(mots)

## Textes rognés ou sous 12 px, places qui se recouvrent, contenu hors de la fenêtre.
func lisible(contexte: String) -> void:
	var page := nom("ManagerPlanning")
	var coupes: Array = []
	var petits: Array = []
	for n: Node in page.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or not (c is Label or c is Button) or str(c.get("text")).is_empty(): continue
		if c is Label and (c as Label).autowrap_mode != TextServer.AUTOWRAP_OFF: continue
		var police: Font = c.get_theme_font("font")
		var taille: int = c.get_theme_font_size("font_size")
		var l := police.get_string_size(str(c.get("text")), HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
		if l > c.size.x + 1.5: coupes.append("%s « %s » %d > %d" % [c.name, c.get("text"), l, c.size.x])
		if taille * c.get_global_transform().get_scale().y < 11.6: petits.append("%s %d" % [c.name, taille])
	check(coupes.is_empty(), contexte + " : textes entiers (%d : %s)" % [coupes.size(), str(coupes.slice(0, 6))])
	check(petits.is_empty(), contexte + " : au moins 12 px (%s)" % str(petits.slice(0, 6)))
	var r := page.get_global_rect()
	check(Rect2(Vector2.ZERO, Vector2(root.size)).grow(2).encloses(r), contexte + " : page entière à l'écran (%s)" % str(r))
	var zones: Array = []
	if nom("SuitePlaces") != null: zones = nom("SuitePlaces").get_children().map(func(b: Node): return (b as Control).get_global_rect().grow(-1))
	var chevauche := 0
	for i in zones.size():
		for j in range(i + 1, zones.size()):
			if zones[i].intersects(zones[j]): chevauche += 1
	var barre: VScrollBar = app.body_scroll.get_v_scroll_bar()
	check(not barre.visible or barre.max_value <= barre.page + 1.0, contexte + " : la page ne défile pas (%d de trop)" % int(barre.max_value - barre.page))
	check(chevauche == 0, contexte + " : aucune place sur une autre (%d)" % chevauche)
	var minces: Array = []
	for n: Node in page.find_children("*", "BaseButton", true, false):
		var b := n as BaseButton
		if b.is_visible_in_tree() and b.mouse_filter != Control.MOUSE_FILTER_IGNORE and b.focus_mode != Control.FOCUS_NONE and (b.get_global_rect().size.y < 23.5 or b.get_global_rect().size.x < 23.5): minces.append(str(b.name))
	check(minces.is_empty(), contexte + " : cibles d'au moins 24 px (%s)" % str(minces.slice(0, 6)))

func tailles(label: String, chaque := Callable()) -> void:
	for t: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = t
		await settle(12)
		if chaque.is_valid():
			await chaque.call()
			await settle(8)
		if nom("ManagerPlanning") != null: lisible("%s %d" % [label, t.y])
		await image("%s-%d" % [label, t.y])
	root.size = Vector2i(1920, 1080)
	await settle(12)

func image(label: String) -> void:
	if dossier.is_empty(): return
	if app.coach != null: app.coach.close()
	await settle(20)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dossier.path_join(label + ".png"))

## Remplit les places vides de la rencontre affichée, par de vrais clics (place, puis premier joueur au repos proposé).
func remplir(sauf: Array = []) -> void:
	for slot: int in [0, 1, 2, 15, 16, 17, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 18, 19, 20, 21, 22]:
		if slot in sauf or place(slot).get_meta("player_id") != "": continue
		await clic(place(slot), "place")
		var ecran := nom("ManagerPlanning")
		var actuelle: Array = ecran.slots(ecran.e.match)
		for id: String in ecran.groupe.ordre:
			if actuelle.has(id): continue
			await clic(ligne(id), "joueur")
			break
	await touche(KEY_ESCAPE)
	await moteur()

func rencontres() -> void:
	await ouvrir()
	var ecran := nom("ManagerPlanning")
	check(ecran != null and nom("SuiteMatch2") != null and place(22) != null, "Trois cartes, XV et banc")
	if ecran == null: return
	check(nom("SuiteOnglet2") == null and not textes(ecran).to_lower().contains("effectif futur"), "Plus d'onglet « Effectif futur »")
	check(textes(nom("SuiteTitres")).contains("aujourd’hui"), "La condition est dite d'aujourd'hui")
	check(lignes_visibles().size() == app.model.squad.size() + plan().horsEffectif.size(), "Tout le groupe est listé")
	check(nom("SuiteFeuille") == null and nom("SuiteVider") == null, "Équipe vide : ni reprise ni « Tout vider »")
	# Une place, puis un joueur du poste.
	await clic(place(9), "n° 10")
	var proposes := lignes_visibles().size()
	check(proposes > 0 and proposes < app.model.squad.size() and textes(nom("SuiteTete")).contains("Clique un joueur"), "Le n° 10 montre ses joueurs (%d)" % proposes)
	var dix: String = ecran.groupe.ordre[0]
	await clic(ligne(dix), "un ouvreur")
	check(place(9).get_meta("player_id") == dix, "Placé tout de suite, sans attendre le moteur")
	await moteur()
	check(equipe(0)[9] == dix, "Le moteur a reçu l'équipe")
	check(nom("ManagerPlanning") == ecran, "L'écran n'est pas reconstruit")
	# Rafale : plusieurs clics pendant la réponse, un seul écran, la dernière équipe gagne.
	await clic(place(8), "n° 9")
	var mesure := Time.get_ticks_usec()
	for k in 3:
		ecran.placer(ecran.groupe.ordre[k])
	mesure = Time.get_ticks_usec() - mesure
	print("MESURE trois retouches : %.1f ms" % (mesure / 1000.0))
	var neuf: Variant = ecran.slots(0)[8]
	await moteur()
	check(neuf != null and equipe(0)[8] == neuf, "Clics rapprochés : la dernière équipe est la bonne")
	# Retirer.
	await clic_id("SuiteRetirer")
	check(place(8).get_meta("player_id") == "", "Retirer vide la place")
	await touche(KEY_ESCAPE)
	check(int(ecran.e.slot) == -1 and nom("ManagerPlanning") != null, "Échap oublie d'abord la place choisie")
	# Un joueur au repos cliqué sans place choisie prend la première place libre de son poste.
	var libre: String = ecran.groupe.ordre.filter(func(id: String): return not ecran.slots(0).has(id) and int(ecran.joueurs[id].primaryPosition) == 15)[0]
	(nom("SuiteDefilement") as ScrollContainer).ensure_control_visible(ligne(libre))
	await settle()
	await clic(ligne(libre), "un arrière")
	check(place(14).get_meta("player_id") == libre, "Un arrière au repos prend le n° 15")
	await touche(KEY_ESCAPE)
	await remplir()
	check(int(plan().fixtures[0].filled) == 23, "Équipe du match 1 complète, à la souris")
	check(textes(nom("SuiteMatch0")).contains("Complet"), "La carte du match le dit")
	# Échanger deux places.
	var avant := equipe(0).duplicate()
	await clic(place(10), "n° 11")
	await clic_id("SuiteEchanger")
	await clic(place(13), "n° 14")
	await moteur()
	check(equipe(0)[10] == avant[13] and equipe(0)[13] == avant[10], "Échange des ailiers")
	# Échange impossible : dit, rien ne bouge.
	await touche(KEY_ESCAPE)
	await clic(place(0), "n° 1")
	await clic_id("SuiteEchanger")
	await clic(place(14), "n° 15")
	check(textes(nom("SuiteTete")).contains("ne peut pas tenir le n° 1"), "Échange impossible expliqué")
	check(place(0).get_meta("player_id") == avant[0], "Le pilier reste à sa place")
	await touche(KEY_ESCAPE)
	# Un remplaçant choisi pour une place du XV : les deux échangent si c'est possible.
	var banc: String = ecran.slots(0)[20]
	var xv: String = ecran.slots(0)[11]
	await clic(place(11), "n° 12")
	if nom("SuiteFiltre_tous") != null: await clic_id("SuiteFiltre_tous")
	(nom("SuiteDefilement") as ScrollContainer).ensure_control_visible(ligne(banc))
	await settle()
	await clic(ligne(banc), "remplaçant")
	check(ecran.slots(0)[11] == banc and ecran.slots(0)[20] == xv, "Le remplaçant entre, le titulaire prend sa place au banc")
	await touche(KEY_ESCAPE)
	await moteur()
	# Match 2 : reprendre, vider, annuler.
	await clic_id("SuiteMatch1")
	check(nom("SuiteReprendre") != null and (nom("SuiteReprendre") as Button).text == "REPRENDRE LE MATCH 1", "« Reprendre le match 1 »")
	await clic_id("SuiteReprendre")
	await moteur()
	check(equipe(1) == equipe(0), "Match 2 : l'équipe du match 1")
	await clic_id("SuiteAnnuler")
	await moteur()
	check(int(plan().fixtures[1].filled) == 0, "Annuler rend l'équipe d'avant")
	await clic_id("SuiteReprendre")
	for slot in [2, 9, 18, 21]:
		await clic(place(slot), "place")
		await clic_id("SuiteRetirer")
	await touche(KEY_ESCAPE)
	await moteur()
	check(int(plan().fixtures[1].filled) == 19, "Match 2 : quatre places libres (%d)" % int(plan().fixtures[1].filled))
	check(textes(nom("SuiteMatch1")).contains("4 places libres"), "La carte compte les places libres")
	# Rotation et filtres.
	var titulaire: String = equipe(0)[3]
	check((nom("ManagerPlanning").groupe.lignes[titulaire].find_child("SuiteDebuts", true, false) as Label).text == "2", "Rotation : deux débuts comptés")
	await clic_id("SuiteFiltre_repos")
	check(lignes_visibles().size() == app.model.squad.size() - 19, "« Au repos » : ceux qui ne sont pas du match")
	await clic_id("SuiteFiltre_avants")
	check(lignes_visibles().all(func(b: Node): return int(ecran.joueurs[b.get_meta("player_id")].primaryPosition) <= 8), "« Avants »")
	await clic_id("SuiteFiltre_arrieres")
	check(lignes_visibles().all(func(b: Node): return int(ecran.joueurs[b.get_meta("player_id")].primaryPosition) > 8), "« Arrières »")
	await clic_id("SuiteFiltre_tous")

func clavier() -> void:
	var ecran := nom("ManagerPlanning")
	place(9).grab_focus()
	await touche(KEY_ENTER)
	var ici := root.gui_get_focus_owner()
	check(int(ecran.e.slot) == 9 and ici != null and str(ici.name).begins_with("SuiteLigne_"), "Entrée sur une place : le focus passe aux joueurs")
	await touche(KEY_DOWN)
	var suivant := root.gui_get_focus_owner()
	check(suivant != ici and str(suivant.name).begins_with("SuiteLigne_"), "Flèche bas : joueur suivant")
	var id := str(suivant.get_meta("player_id"))
	await touche(KEY_ENTER)
	check(ecran.slots(1)[9] == id and root.gui_get_focus_owner() == place(9), "Entrée place le joueur et revient à sa place")
	await touche(KEY_DELETE)
	check(ecran.slots(1)[9] == null, "Suppr vide la place")
	await touche(KEY_ESCAPE)
	await moteur()

## Absents : mis en scène dans le modèle reçu (affichage), comme le moteur les projette (tests/preparer-suite.cjs).
func absents() -> void:
	var garde: Dictionary = app.model
	var m: Dictionary = garde.duplicate()
	m.managerPlanning = garde.managerPlanning.duplicate(true)
	m.squad = garde.squad.duplicate(true)
	var s: Array = m.managerPlanning.fixtures[1].slots
	var trois := [{"id":s[5], "motif":"blesse", "sur":true, "reste":3.0}, {"id":s[4], "motif":"suspendu", "sur":true, "reste":2.0}, {"id":s[12], "motif":"selection", "sur":true, "retour":"2026-11-22"}, {"id":s[7], "motif":"blesse", "sur":false, "reste":1.0}]
	m.managerPlanning.fixtures[1].absences = trois
	m.managerPlanning.fixtures[0].absences = [trois[0]]
	m.managerPlanning.horsEffectif = [{"id":"prete-essai", "name":"Maximilien Vandenberghe", "pos":null, "motif":"pret", "club":"Meadowbridge Rovers"}]
	for p: Dictionary in m.squad:
		if p.id == s[5]: p.injury = 3
		if p.id == s[4]: p.suspension = 2
		if p.id == s[6]: p.name = "Maximilien Vandenberghe-Lafontaine"
		if p.id == s[17]: p.name = "Jean-Christophe Papadimitrakopoulos"
		if p.id == s[14]: p.name = "Bartholomew Featherstonehaugh"
	app.model = m
	app._render()
	await settle()
	check(textes(place(5)).contains("Blessé, 3 sem.") and textes(place(4)).contains("Suspendu") and textes(place(12)).contains("Sélection"), "Absents écrits sur leur place")
	check(textes(nom("SuiteMatch1")).contains("3 absents"), "La carte du match compte les trois absents, pas le blessé qui revient à temps")
	check(ligne("prete-essai") != null and textes(ligne("prete-essai")).contains("En prêt à Meadowbridge Rovers"), "Joueur prêté visible et expliqué")
	await tailles("trois-rencontres", func():
		app._render()
		await settle(4)
		(nom("SuiteDefilement") as ScrollContainer).scroll_vertical = 0)
	for cas: Array in [[5, "blessé, encore 3 semaines"], [4, "suspendu, encore 2 matchs"], [12, "en sélection, retour le 22 nov."], [7, "blessé, retour prévu avant ce match"]]:
		await clic(place(cas[0]), "absent")
		check(textes(nom("SuitePied")).contains(cas[1]), "Raison entière : " + str(cas[1]))
		if cas[0] == 12: await tailles("absent-choisi", func(): app._render())
		await touche(KEY_ESCAPE)
	await clic(place(9), "n° 10")
	await tailles("place-choisie", func(): app._render())
	await touche(KEY_ESCAPE)
	app.model = garde
	app._render()
	await settle()

func reprise() -> void:
	await clic_id("SuiteMatch0")
	var voulue := equipe(0).duplicate()
	# Une vraie feuille déjà faite : confirmation obligatoire.
	app._command("auto_lineup")
	await moteur()
	await settle()
	var faite := feuille()
	if faite == voulue:
		await clic(place(10), "n° 11")
		await clic_id("SuiteEchanger")
		await clic(place(13), "n° 14")
		await moteur()
		voulue = equipe(0).duplicate()
	check(nom("SuiteFeuille") != null, "« Reprendre dans ma feuille » au match 1")
	await clic_id("SuiteFeuille")
	await settle()
	check(nom("SuiteReprise") != null and textes(nom("SuiteReprise")).contains("sera remplacée"), "Feuille déjà faite : confirmation demandée")
	await tailles("reprise", func():
		app._render()
		await settle(3)
		(nom("SuiteFeuille") as Button).pressed.emit())
	# Places que le moteur laisserait vides (projection mise en scène ; règles : tests/preparer-suite.cjs).
	var garde: Dictionary = app.model
	var m: Dictionary = garde.duplicate()
	m.managerPlanning = garde.managerPlanning.duplicate(true)
	m.managerPlanning.reprise.refus = [{"slot":4.0, "id":voulue[4], "motif":"blesse"}, {"slot":9.0, "id":voulue[9], "motif":"selection"}, {"slot":18.0, "id":voulue[18], "motif":"suspendu"}]
	app.model = m
	await tailles("reprise-absents", func():
		app._render()
		await settle(3)
		(nom("SuiteFeuille") as Button).pressed.emit())
	var annonce := textes(nom("SuiteReprise"))
	check(annonce.contains("Resteront vides") and annonce.contains("5 · ") and annonce.contains(", blessé") and annonce.contains(", en sélection") and annonce.contains("19 · ") and annonce.contains(", suspendu"), "Places laissées vides dites avant, avec leur raison (%s)" % annonce)
	app.model = garde
	await touche(KEY_ESCAPE)
	await create_timer(.3).timeout
	check(nom("SuiteReprise") == null and nom("ManagerPlanning") != null and feuille() == faite, "Échap : rien n'est remplacé")
	# Depuis la Composition.
	app._navigate("Composition")
	await settle(12)
	check(nom("TacticsEquipePreparee") != null, "Composition : « Reprendre l’équipe préparée »")
	for t: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = t
		await settle(12)
		var b := nom("TacticsEquipePreparee")
		check(b != null and b.get_global_rect().end.x <= t.x, "Composition %d : bouton entier" % t.y)
		await image("composition-%d" % t.y)
	root.size = Vector2i(1920, 1080)
	await settle(12)
	await clic_id("TacticsEquipePrepareeLien")
	await settle()
	check(nom("SuiteRepriseOui") != null, "Composition : même confirmation")
	await image("composition-reprise-1080")
	await clic_id("SuiteRepriseOui")
	await moteur()
	check(app.route == "Composition" and feuille() == voulue, "La vraie feuille est l'équipe préparée")
	check(nom("TacticsEquipePreparee") == null, "Plus rien à reprendre : le bouton s'efface")
	# Un joueur devenu impossible : place vide, annoncée avant.
	await ouvrir()
	check(textes(nom("SuitePied")).contains("Déjà sur ta feuille"), "L'écran dit que la feuille est déjà la même")

func objectif() -> void:
	await clic_id("SuiteOnglet1")
	check(nom("SuiteObjectifVide") != null, "Aucun objectif au départ")
	await clic_id("SuiteCiblePlus_scrums")
	check((nom("SuiteCible_scrums") as Label).text == "85 %", "La cible se règle")
	await clic_id("SuiteObjectifChoisir_lineouts")
	await moteur()
	check(plan().goal != null and plan().goal.metric == "lineouts" and int(plan().goal.target) == 85, "Objectif reçu par le moteur")
	check(nom("SuiteObjectifEnCours") != null and textes(nom("SuiteObjectifSuivi")).contains("À jouer"), "Objectif en cours, matchs à venir")
	await tailles("objectif", func(): app._render())
	# Matchs joués (affichage) : mesure, moyenne et moments.
	var garde: Dictionary = app.model
	var m: Dictionary = garde.duplicate()
	m.managerPlanning = garde.managerPlanning.duplicate(true)
	m.managerPlanning.goal.merge({"value":78.6, "measuredMatches":2.0, "rows":[
		{"opponentName":"Bordeaux Estuaire Rugby", "home":true, "score":[24, 17], "value":88.9, "events":[{"minute":12.0, "text":"Touche conservée au premier bloc, le ballon porté avance de quinze mètres."}, {"minute":41.0, "text":"Lancer perdu dans les 22 mètres."}]},
		{"opponentName":"Vannes Morbihan XV", "home":false, "score":[31, 12], "value":68.2, "events":[]}]}, true)
	app.model = m
	app._render()
	await settle()
	check(textes(nom("SuiteObjectifMoyenne").get_parent()).contains("78,6 % en moyenne sur 2 matchs"), "Moyenne des matchs mesurés")
	check(textes(nom("SuiteObjectifMoments")).to_lower().contains("vannes"), "Moments du dernier match")
	await clic_id("SuiteObjectifMatch1")
	check(textes(nom("SuiteObjectifMoments")).contains("12′"), "Un clic montre les moments d'un autre match")
	await tailles("objectif-suivi", func(): app._render())
	app.model = garde

func contrats() -> void:
	app._navigate("Effectif")
	await settle(10)
	app.management_ui.roster.immersive_tab = 4
	app._render()
	await settle(12)
	await clic_id("PlanTesterOuvrir")
	await settle(10)
	check(nom("PlanEssais") != null and nom("PlannerScenarioAdd") != null and nom("PlannerHorizon") != null, "Planificateur : « Tester un contrat »")
	var salaires := textes(nom("PlanEssais"))
	await clic_id("PlannerScenarioAdd")
	await moteur()
	await settle(8)
	check(plan().scenario.operations.size() == 1 and nom("PlannerRemoveScenario") != null, "L'essai est compté, rien n'est signé")
	check(textes(nom("PlanEssais")) != salaires, "L'effet de l'essai se lit")
	for t: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = t
		await settle(14)
		var cadre := nom("PlanEssai")
		check(cadre != null and Rect2(Vector2.ZERO, Vector2(t)).encloses(cadre.get_global_rect()), "Essai %d : fenêtre entière" % t.y)
		await image("tester-contrat-%d" % t.y)
	root.size = Vector2i(1920, 1080)
	await settle(12)
	await touche(KEY_ESCAPE)
	await create_timer(.3).timeout
	await settle(8)
	check(nom("PlanEssai") == null and nom("PlanTesterOuvrir") != null, "Échap referme l'essai")
	for t: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = t
		await settle(14)
		var b := nom("PlanTesterOuvrir").get_global_rect()
		var touches := app.find_children("PlanCarte_*", "Control", true, false).filter(func(c: Node): return (c as Control).get_global_rect().intersects(b.grow(-1)))
		check(touches.is_empty(), "Planificateur %d : le bouton ne recouvre aucun poste (%s)" % [t.y, str(touches)])
		await image("planificateur-%d" % t.y)

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.bridge.command_failed.connect(func(message: String): printerr("REFUS MOTEUR : ", message))
	var fin := Time.get_ticks_msec() + 60000
	while app.model.is_empty() and Time.get_ticks_msec() < fin: await process_frame
	# Une erreur de script arrête la suite tout de suite, sans attendre le délai de la CI.
	create_timer(380).timeout.connect(func(): print("PREPARER : arrêt après %d controles" % controles); quit(1))
	app.timer.stop()
	app._command("new_career", {"mode":"world-champ", "club":0})
	await moteur()
	await Flow.settle_club_meetings(app, self, check)
	if app.coach != null: app.coach.close()
	await rencontres()
	if nom("ManagerPlanning") != null:
		await clavier()
		await absents()
		await reprise()
		await objectif()
		await contrats()
	print("PREPARER LA SUITE %d controles, %d echec" % [controles, echecs.size()])
	app.bridge.stop()
	quit(0 if echecs.is_empty() else 1)
