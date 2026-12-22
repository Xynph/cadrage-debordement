extends SceneTree
## « Un libellé = un chiffre » (lot du 22/12/2026) : le glossaire ui/libelles_finance.gd donne UN libellé et UNE unité à chaque
## grandeur d'argent. Échoue si deux grandeurs partagent un libellé, si un libellé du glossaire n'est lu par aucun écran, si un
## libellé écrit en dur remplace le glossaire sur les écrans audités, ou si un écran répète un libellé de grandeur
## (trésorerie, budget de transferts… affichés deux fois). Carrière world-champ préparée par le .cjs ; les textes vus de
## chaque écran sont écrits dans le dossier de preuves (textes-<écran>.txt) : c'est l'inventaire de la PR.
const ContextualFlow = preload("helpers/contextual_flow.gd")
const LF = preload("res://ui/libelles_finance.gd")
const Finance = preload("res://ui/immersive08/finance_canvas.gd")
const SalaryDisplay = preload("res://ui/salary_display.gd")
## Libellés nus interdits comme intitulé de grandeur sur les écrans audités (ils désignaient deux chiffres).
const INTERDITS := ["caisse", "salaires", "salaires et cotisations", "transferts restants", "salaires · semaine", "revenus / sem.", "coûts / sem."]
## Flux hebdomadaires montrés deux fois à dessein dans la Synthèse (échéances de la semaine, puis répartition) : même grandeur.
const MAX_PAR_ECRAN := {"masse_totale": 2, "recettes": 2, "charges": 2}
var app: Control
var checks := 0
var failures: Array[String] = []
var proof := OS.get_environment("CD_LIBELLES_ARTIFACTS")

func _initialize() -> void: call_deferred("run")
func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		printerr("FAIL: " + message)
func settle() -> void:
	for i in 12: await process_frame
func worker() -> void:
	var deadline := Time.get_ticks_msec() + 30000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline: await process_frame
	app.timer.stop()
	await settle()
func command(id: String, payload: Dictionary = {}) -> void:
	app._command(id, payload)
	await worker()
	check(app.bridge.last_response_ok, "Worker réel " + id + " : " + app.last_error)

## Textes visibles de l'écran courant (étiquettes, boutons), dans l'ordre de lecture.
func _dans_barre_onglets(noeud: Node) -> bool:
	var n := noeud
	while n != null and n != app.body:
		if str(n.name).begins_with("FinanceTab"): return true
		n = n.get_parent()
	return false

func textes_visibles(hors_barre: bool = false) -> Array[String]:
	var trouves: Array = []
	for noeud: Node in app.body.find_children("*", "Control", true, false):
		var c := noeud as Control
		if not c.is_visible_in_tree(): continue
		if hors_barre and _dans_barre_onglets(c): continue
		var t := ""
		if c is Label: t = (c as Label).text
		elif c is Button: t = (c as Button).text
		elif c is RichTextLabel: t = (c as RichTextLabel).get_parsed_text()
		t = t.strip_edges()
		if t.is_empty(): continue
		var r := c.get_global_rect()
		trouves.append([snappedf(r.position.y, 12.0), r.position.x, t.replace("\n", " ")])
	trouves.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var sortie: Array[String] = []
	for t: Array in trouves: sortie.append(str(t[2]))
	return sortie

func ecran(nom: String, ouvrir: Callable) -> void:
	await ouvrir.call()
	await settle()
	var textes := textes_visibles()
	if not proof.is_empty():
		var f := FileAccess.open(proof.path_join("textes-%s.txt" % nom), FileAccess.WRITE)
		f.store_string("\n".join(PackedStringArray(textes)))
		f.close()
	check(not textes.is_empty(), "%s : textes lus" % nom)
	# Barre d'onglets chiffrés (Finances) : index de navigation, un libellé par onglet ; le corps ne le répète pas.
	var formes: Array[String] = []
	for t: String in textes_visibles(true): formes.append(LF.forme(t))
	for id: String in LF.ids():
		var cible := LF.forme(LF.libelle(id))
		var n := formes.count(cible)
		check(n <= int(MAX_PAR_ECRAN.get(id, 1)), "%s : le libellé « %s » (%s) n'apparaît qu'une fois (%d)" % [nom, LF.libelle(id), id, n])
	for interdit: String in INTERDITS:
		check(not formes.has(LF.forme(interdit)), "%s : libellé ambigu « %s » absent" % [nom, interdit])

func ouvrir_finances(tab: String, echeances: bool = false) -> Callable:
	return func() -> void:
		app._clear_dialogs()
		app.management_ui[Finance.KEY] = tab
		app.management_ui[Finance.WAGES_SCOPE_KEY] = echeances
		app._navigate("Bureau")
		await settle()
		app._navigate("Finances")

func ouvrir_route(route: String, cle_onglet: String = "", onglet: String = "") -> Callable:
	return func() -> void:
		app._clear_dialogs()
		if not cle_onglet.is_empty(): app.management_ui[cle_onglet] = onglet
		app._navigate("Bureau")
		await settle()
		app._navigate(route)

func glossaire() -> void:
	var vus := {}
	for id: String in LF.ids():
		var d: Dictionary = LF.GRANDEURS[id]
		check(not str(d.libelle).is_empty() and d.has("unite") and not str(d.get("def", "")).is_empty(), "Glossaire : %s a libellé, unité et définition" % id)
		var f := LF.forme(str(d.libelle))
		check(not vus.has(f), "Glossaire : « %s » (%s) ne répète pas le libellé de %s" % [d.libelle, id, str(vus.get(f, ""))])
		vus[f] = id
		check(str(d.unite) in ["", "periode", "/sem.", "/saison"], "Glossaire : unité connue pour %s" % id)
	# Période des salaires : l'unité suit Réglages, jamais mélangée.
	for p: String in SalaryDisplay.PERIODS:
		SalaryDisplay.configure(p)
		check(LF.intitule("salaires_joueurs").ends_with(SalaryDisplay.period_label(true)), "Glossaire : Salaires joueurs en %s" % p)
		check(LF.intitule_hebdo("masse_totale").ends_with("/sem."), "Glossaire : flux hebdomadaire toujours /sem. (%s)" % p)
	SalaryDisplay.configure("weekly")

## Chaque libellé du glossaire est lu par au moins un écran ; aucun écran audité n'écrit en dur un libellé du glossaire.
func usage() -> void:
	var fichiers: Array[String] = []
	_lister("res://ui", fichiers)
	var sources := {}
	for chemin: String in fichiers:
		if chemin.ends_with("libelles_finance.gd"): continue
		sources[chemin] = FileAccess.get_file_as_string(chemin)
	var motif := RegEx.new()
	motif.compile("LF\\.(?:libelle|intitule|intitule_hebdo|intitule_saison|unite)\\(\"([a-z_]+)\"\\)|LF\\.GRANDEURS\\[\"([a-z_]+)\"\\]")
	var utilises := {}
	for chemin: String in sources:
		for m: RegExMatch in motif.search_all(str(sources[chemin])):
			utilises[m.get_string(1) if not m.get_string(1).is_empty() else m.get_string(2)] = chemin
	for id: String in LF.ids():
		check(utilises.has(id), "Glossaire : « %s » est utilisé par un écran" % id)
	for id: String in utilises:
		check(LF.GRANDEURS.has(id), "Écran : grandeur « %s » connue du glossaire" % id)
	# Libellés écrits en dur : seules les écritures « Trésorerie »/« Budget de transferts » comme intitulé entier d'étiquette.
	for chemin: String in ["res://ui/immersive08/office_bureau_gauche.gd", "res://ui/immersive08/club_conseil.gd", "res://ui/immersive08/finance_synthese.gd", "res://ui/immersive08/finance_onglets.gd", "res://ui/immersive08/finance_mercato.gd"]:
		var texte: String = str(sources.get(chemin, ""))
		for litteral: String in ["\"Caisse\"", "\"Salaires et cotisations\"", "\"TRANSFERTS RESTANTS\"", "\"Salaires · semaine\"", "\"Budget de transferts\"", "\"MARGE COURANTE\""]:
			check(not texte.contains(litteral), "%s : plus de libellé écrit en dur %s" % [chemin.get_file(), litteral])

func _lister(dossier: String, sortie: Array[String]) -> void:
	for f: String in DirAccess.get_files_at(dossier):
		if f.ends_with(".gd"): sortie.append(dossier.path_join(f))
	for d: String in DirAccess.get_directories_at(dossier): _lister(dossier.path_join(d), sortie)

func run() -> void:
	glossaire()
	usage()
	root.size = Vector2i(1920, 1080)
	DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await worker()
	await command("import", {"text":FileAccess.get_file_as_string(proof.path_join("career.json"))})
	await ContextualFlow.settle_club_meetings(app, self, check)
	await ecran("bureau", ouvrir_route("Bureau"))
	for onglet: String in ["overview", "jeu", "direction", "infrastructure", "staff", "organigramme", "history"]:
		await ecran("club-" + onglet, ouvrir_route("Club", "immersive08_club_tab", onglet))
	for tab: String in ["summary", "cash", "wages", "transfers", "budget", "clubs"]:
		await ecran("finances-" + tab, ouvrir_finances(tab))
	await ecran("finances-echeances", ouvrir_finances("wages", true))
	await ecran("recrutement", ouvrir_route("Recrutement"))
	await ecran("selections", ouvrir_route("Sélections"))
	await ecran("reception", ouvrir_route("Réception"))
	await ecran("effectif", ouvrir_route("Effectif"))
	await ecran("travail-du-club", ouvrir_route("Travail du club"))
	await ecran("strategie", ouvrir_route("Stratégie"))
	var rapport := {"checks": checks, "failures": failures}
	if not proof.is_empty():
		var f := FileAccess.open(proof.path_join("rapport.json"), FileAccess.WRITE)
		f.store_string(JSON.stringify(rapport, "  "))
		f.close()
	print("LIBELLES_FINANCIERS %d contrôles, %d échec(s)" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
