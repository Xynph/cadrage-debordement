extends SceneTree
## « Mon effectif sait-il jouer mon style ? » (07/12/2026).
## 1. Calculs purs : déterministe, qualités non publiées jamais lues (fourchettes : les bornes seules), trois états,
##    recrue contre titulaire, ouvreur et demi de mêlée sans numéro.
## 2. Vrai jeu, deux clubs de niveaux différents : trois états, lettres différentes ; onglet de l'Effectif, colonne
##    « Notre jeu » du Recrutement, bloc « Dans notre jeu » du rapport ; ni chiffre ni coupe, aux trois tailles.
## CD_STYLE_CAPTURES=<dossier> : captures style-<écran>-<largeur>.png (la taille est celle de la fenêtre lancée, puis
## les deux autres).
const ContextualFlow = preload("helpers/contextual_flow.gd")
const Style = preload("res://ui/style_lecture.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Rapport = preload("res://ui/immersive08/rapport_recruteur.gd")
const Pages = preload("res://ui/immersive08/recruitment_pages.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_STYLE_CAPTURES")

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)
func settle(frames := 8) -> void:
	for frame in frames: await process_frame
func wait_worker(limit_ms := 90000) -> void:
	var until := Time.get_ticks_msec() + limit_ms
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()
func found(id: String) -> Control: return app.find_child(id, true, false) as Control
func press(id: String) -> bool:
	var control := found(id) as Button
	check(control != null and control.is_visible_in_tree() and not control.disabled, "Bouton présent · " + id)
	if control == null: return false
	control.pressed.emit()
	await settle(12)
	return true

# ---------------------------------------------------------------- 1. calculs purs

const CLES := ["passing", "acceleration", "topSpeed", "vision", "scrumTechnique", "strength", "lineoutThrow", "lineoutJump", "ballCarry", "tackling", "decisions", "kickAccuracy", "kickDistance", "kickChase", "aerialAbility"]

## Joueur de synthèse : qualités = écart habituel du poste + `niveau` + `ajout`.
func joueur(id: String, numero: int, ajout: float, connaissance := {"owned": true}) -> Dictionary:
	var attributs := {}
	for cle: String in CLES: attributs[cle] = 70.0 + ajout + float(Style.USUEL[Style.FAMILLES[numero]].get(cle, 0))
	return {"id": id, "name": id, "rating": 70.0, "primaryPositions": [numero], "primaryPosition": numero, "knowledge": connaissance, "attributesV2": attributs}

func calculs() -> void:
	var xv: Array = []
	var ids: Array = []
	for n in range(1, 16):
		xv.append(joueur("j%d" % n, n, 10.0 if n <= 3 else (-12.0 if n >= 11 else 0.0)))
		ids.append("j%d" % n)
	var modele := {"club": {"id": 7}, "squad": xv, "lineup": ids, "reserves": [], "tactics": {"attack": "large"}}
	check(Style.plan(modele) == "large", "Style du plan lu dans les consignes")
	var l := Style.lecture(modele, xv[9], "large", 10, true)
	check(not l.is_empty() and l == Style.lecture(modele, xv[9], "large", 10, true) and Style.lettre_style(modele, "large") == Style.lettre_style(modele.duplicate(true), "large"), "Déterministe")
	var etats := {}
	for rangee: Dictionary in Style.RANGEES: etats[Style.ligne(modele, rangee, "conquete").etat] = true
	check(etats.has("atout") and etats.has("correct") and etats.has("manque"), "Atout, Correct et Manque selon le poste (%s)" % str(etats.keys()))
	check(Style.lettre_style(modele, "conquete") > Style.lettre_style(modele, "large"), "Des avants forts et des ailiers faibles : meilleure lettre au près qu'au large")
	# Recrue non observée : qualités présentes dans les données mais jamais lues.
	var cachee := joueur("x", 10, 30.0, {"owned": false, "stage": "unobserved"})
	check(Style.lecture(modele, cachee, "large", 10, false).is_empty() and Style.signe({}) == "—" and Style.recrue(modele, cachee, "large", 10).signe == "—", "Qualités non publiées : « — », rien d'inventé")
	# Fourchettes : seules les bornes publiées comptent.
	var floue := joueur("y", 10, 0.0, {"owned": false, "stage": "observed", "qualitesLargeur": 9})
	check(Style.lecture(modele, floue, "large", 10, false).is_empty(), "En fourchettes sans bornes : inconnu")
	floue.attributesV2Range = {}
	for cle: String in CLES: floue.attributesV2Range[cle] = {"min": floue.attributesV2[cle] - 4.0, "max": floue.attributesV2[cle] + 4.0}
	var avant := Style.lecture(modele, floue, "large", 10, false)
	floue.attributesV2.passing = 99.0
	check(not avant.is_empty() and Style.lecture(modele, floue, "large", 10, false) == avant, "En fourchettes : la valeur cachée ne change rien")
	var forte := joueur("z", 10, 25.0, {"owned": false, "exact": true})
	check(Style.recrue(modele, forte, "large", 10).signe == "▲▲" and Style.recrue(modele, joueur("w", 10, -25.0, {"owned": false, "exact": true}), "large", 10).signe == "▼", "Recrue contre le niveau de notre XV : ▲▲ ou ▼")
	# Ouvreur et demi de mêlée sans numéro.
	check(Rapport._poste({"pos": "Demi d’ouverture"}) == 10 and Rapport._poste({"pos": "Demi d'ouverture"}) == 10 and Rapport._poste({"pos": "Ouvreur"}) == 10, "Ouvreur sans numéro : 10")
	check(Rapport._poste({"pos": "Demi de mêlée"}) == 9 and Rapport._poste({"pos": "Pilier droit"}) == 3 and Rapport._poste({"pos": "Talonneur"}) == 2, "Demi de mêlée : 9, autres postes inchangés")

# ---------------------------------------------------------------- 2. vrai jeu

func carriere(club: int) -> void:
	check(app._command("new_career", {"mode": "world-champ", "club": club, "start": "veille"}), "Carrière du club %d" % club)
	await wait_worker()
	await ContextualFlow.settle_club_meetings(app, self, check)
	await wait_worker()
	app.coach.close()

## Les quatre lettres et les trois états du club courant.
func bilan() -> void:
	var lettres: Array = Style.STYLES.map(func(s: Dictionary): return Notation.texte_lettre(Style.lettre_style(app.model, s.id)))
	var compte := {}
	for rangee: Dictionary in Style.RANGEES:
		for s: Dictionary in Style.STYLES:
			var e: String = Style.ligne(app.model, rangee, s.id).etat
			compte[e] = int(compte.get(e, 0)) + 1
	print("club %s : lettres %s, états %s" % [app.model.club.id, lettres, compte])
	for e: String in ["atout", "correct", "manque"]: check(int(compte.get(e, 0)) >= 3, "Club %s : état « %s » présent (%s)" % [app.model.club.id, e, compte])
	check(lettres.any(func(t: String): return t != lettres[0]), "Club %s : les quatre lettres ne sont pas identiques" % app.model.club.id)
	check(not "?" in lettres, "Club %s : une lettre par style" % app.model.club.id)

func coupes(racine: Node) -> Array:
	var sortie: Array = []
	for n: Node in racine.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text.is_empty() or l.autowrap_mode != TextServer.AUTOWRAP_OFF: continue
		if l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x + 1.5: sortie.append(l.text)
	return sortie

func sans_defilement(contexte: String) -> void:
	check(app.body.get_combined_minimum_size().y <= app.body_scroll.size.y + 1.0, contexte + " : page sans défilement (%d > %d)" % [app.body.get_combined_minimum_size().y, app.body_scroll.size.y])

func capture(nom: String) -> void:
	if captures.is_empty(): return
	if is_instance_valid(app.coach):
		if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
		app.coach.close()
	await settle(20)
	await create_timer(1.2).timeout
	var image := root.get_texture().get_image()
	if image != null: image.save_png(captures.path_join("style-%s-%d.png" % [nom, image.get_width()]))

func taille(v: Vector2i) -> void:
	root.mode = Window.MODE_WINDOWED
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		root.borderless = true
	root.size = v
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_size(v)
		await create_timer(0.5).timeout
	await settle(6)
	app._render(false)
	await settle(16)

func onglet() -> void:
	app._clear_dialogs()
	app._navigate("Effectif")
	await settle(12)
	await press("RosterTab5")

func page_style() -> void:
	await onglet()
	var ariane := found("ImmersiveCrumb2") as Button
	check(ariane != null and ariane.text == "Style de jeu", "Fil d'Ariane « Style de jeu »")
	for s: Dictionary in Style.STYLES:
		var lettre := found("StyleLettre_" + s.id)
		check(found("StyleBandeau_" + s.id) != null and lettre != null and str(lettre.get_meta("lettre", "")) in Notation.LETTRES, "Bandeau et lettre · " + s.id)
	check(bool(found("StyleBandeau_" + Style.plan(app.model)).get_meta("en_avant", false)) and found("StyleNotrePlan") != null, "Le style du plan est en avant")
	for i in Style.RANGEES.size():
		check(found("StyleLigne_%d" % i) != null and found("StyleTitulaire_%d_0" % i) != null and found("StyleDoublure_%d" % i) != null, "Ligne · " + Style.RANGEES[i].nom)
	await press("StyleBandeauOuvrir_conquete")
	check(bool(found("StyleBandeau_conquete").get_meta("en_avant", false)), "Clic sur un bandeau : sa colonne en avant")
	# Changement de plan : le bandeau cliqué ne reste pas en avant.
	var plan_avant := str(app.model.tactics.get("attack", ""))
	app.model.tactics.attack = "occupation"
	app._render(false)
	await settle(16)
	check(bool(found("StyleBandeau_occupation").get_meta("en_avant", false)) and not bool(found("StyleBandeau_conquete").get_meta("en_avant", false)), "Plan changé : la colonne du nouveau plan en avant")
	app.model.tactics.attack = plan_avant
	app._render(false)
	await settle(16)
	await press("StyleBandeauOuvrir_conquete")
	for taille_voulue: Vector2i in TAILLES:
		await taille(taille_voulue)
		sans_defilement("Style %d" % taille_voulue.x)
		var table := found("StyleTable")
		check(table != null and table.get_global_rect().end.y <= app.body_scroll.get_global_rect().end.y + 1.5, "Style %d : dix lignes visibles" % taille_voulue.x)
		check(coupes(found("StyleCorps")).is_empty(), "Style %d : aucun texte coupé (%s)" % [taille_voulue.x, str(coupes(found("StyleCorps")).slice(0, 5))])
		var chiffres: Array = []
		for n: Node in found("StyleCorps").find_children("*", "Label", true, false):
			var texte := (n as Label).text.replace("2e ligne", "").replace("3e ligne", "").replace("2E LIGNE", "").replace("3E LIGNE", "")
			if RegEx.create_from_string("[0-9%?]").search(texte) != null: chiffres.append(texte)
		check(chiffres.is_empty(), "Style %d : ni chiffre ni « ? » (%s)" % [taille_voulue.x, str(chiffres.slice(0, 5))])
		await capture("effectif")
	# Recruter : la première ligne en manque de la colonne en avant ouvre la recherche sur son poste.
	var boutons: Array = app.find_children("StyleRecruter_*", "Button", true, false)
	var manques: Array = range(Style.RANGEES.size()).filter(func(i: int): return Style.ligne(app.model, Style.RANGEES[i], "conquete").etat == "manque")
	check(boutons.size() == manques.size() and not boutons.is_empty(), "« Recruter » sur les seules lignes en manque (%d / %d)" % [boutons.size(), manques.size()])
	if boutons.is_empty(): return
	var attendu: int = Style.ligne(app.model, Style.RANGEES[manques[0]], "conquete").plan
	(boutons[0] as Button).pressed.emit()
	await settle(20)
	var recherche: Variant = app.management_ui.get("recherche_ciblee_plan")
	check(app.route == "Recrutement" and recherche is Dictionary and int(recherche.get("poste", -1)) == attendu and bool(recherche.get("ouverte", false)), "Un clic : Recrutement filtré sur le poste (%s)" % str(recherche))
	await wait_worker()
	await onglet()
	await press("StyleTitulaire_0_0")
	check(app.selected_player == str(Style.titulaire(app.model, 1).get("id", "")) and found("CarnetSquad") == null, "Clic sur un nom : la fiche")

## Un onglet de plus : sur la page Planificateur (onglets à droite du titre), ils ne touchent pas les tuiles du haut.
func onglets_planificateur() -> void:
	for taille_voulue: Vector2i in TAILLES:
		await taille(taille_voulue)
		await onglet()
		await press("RosterTab4")
		var dernier := found("RosterTab5").get_global_rect()
		var tuile := found("EffectifTuileAptes").get_global_rect()
		check(not dernier.intersects(tuile), "Planificateur %d : onglets et tuiles sans chevauchement (%s / %s)" % [taille_voulue.x, dernier, tuile])
		await capture("planificateur")

func liste_recrutement() -> void:
	app._clear_dialogs()
	for cle in ["recherche_ciblee_plan", "recherche_ciblee", "fiche_joueur", "recrutement_page"]: app.management_ui.erase(cle)
	# Le Recrutement s'ouvre sur la Base des joueurs : ce parcours contrôle le tableau (vue détaillée).
	app.management_ui.market.immersive_tab = 0
	app._navigate("Recrutement", false)
	await wait_worker()
	await settle(16)

func recrutement() -> void:
	for taille_voulue: Vector2i in TAILLES:
		await taille(taille_voulue)
		await liste_recrutement()
		var cellules: Array = app.find_children("MarketNotreJeu", "Label", true, false)
		check(not cellules.is_empty() and cellules.all(func(n: Node): return str(n.get_meta("signe")) in ["▲▲", "▲", "=", "▼", "—"]), "Recrutement %d : colonne « Notre jeu » (%d)" % [taille_voulue.x, cellules.size()])
		var entete := found("MarketSort_Notre jeu") as Button
		check(entete != null, "Recrutement %d : colonne triable" % taille_voulue.x)
		if entete == null: continue
		var page := found("ImmersiveMarketTable").get_parent()
		var colonnes: Array = page.columns
		var chevauche: Array = []
		for i in range(1, colonnes.size()):
			if float(colonnes[i - 1].x) + float(colonnes[i - 1].w) > float(colonnes[i].x) + .5 and str(colonnes[i - 1].id) != "suivi": chevauche.append("%s/%s" % [colonnes[i - 1].id, colonnes[i].id])
		var obs: Array = colonnes.filter(func(c: Dictionary): return c.id == "obs")
		check(chevauche.is_empty() and float(obs[0].w) >= 120.0, "Recrutement %d : colonnes sans chevauchement, observation lisible (%s, %s)" % [taille_voulue.x, chevauche, obs[0].w])
		await capture("recrutement")
	await press("MarketSort_Notre jeu")
	var signes: Array = app.find_children("MarketNotreJeu", "Label", true, false).map(func(n: Node): return str(n.get_meta("signe")))
	var rang := {"▲▲": 4, "▲": 3, "=": 2, "▼": 1, "—": 0}
	var trie := true
	for i in range(1, signes.size()): trie = trie and int(rang[signes[i - 1]]) >= int(rang[signes[i]])
	check(trie and signes.size() > 3, "Tri « Notre jeu » : les meilleures d'abord (%s)" % str(signes.slice(0, 12)))

## Signes de la recrue tels que le bloc du rapport les écrit (le bloc est monté à part, sans changer d'écran).
func signes_rapport(p: Dictionary) -> Dictionary:
	var cadre := Control.new()
	root.add_child(cadre)
	Rapport._notre_jeu(app, cadre, Rapport.lire(app, p), Rect2(0, 0, 704, 786))
	var sortie := {}
	for s: Dictionary in Style.STYLES:
		var l := cadre.find_child("RapportJeuSigneRecrue_" + str(s.id), true, false) as Label
		sortie[s.id] = l.text if l != null else "absent"
	root.remove_child(cadre)
	cadre.free()
	return sortie

## Une seule référence : pour toutes les recrues et les quatre styles du plan, la liste dit ce que dit le rapport.
func liste_egale_rapport() -> void:
	var tactique: Dictionary = app.model.tactics
	var avant := str(tactique.get("attack", ""))
	var rapports := {}
	for p: Dictionary in app.model.market: rapports[str(p.id)] = signes_rapport(p)
	for s: Dictionary in Style.STYLES:
		tactique.attack = s.id
		var ecarts: Array = app.model.market.filter(func(p: Dictionary): return Style.recrue(app.model, p, s.id, Rapport._poste(p)).signe != rapports[str(p.id)][s.id])
		check(not rapports.is_empty() and ecarts.is_empty(), "%s : liste == rapport pour les %d recrues (%d écarts)" % [s.id, rapports.size(), ecarts.size()])
		await liste_recrutement()
		var cellules: Array = app.find_children("MarketNotreJeu", "Label", true, false)
		var faux: Array = cellules.filter(func(n: Node): return str(n.get_meta("signe")) != str(rapports.get(str(n.get_meta("joueur")), {}).get(s.id, "")))
		check(not cellules.is_empty() and faux.is_empty(), "%s : lignes affichées == rapport (%d lignes, %d écarts)" % [s.id, cellules.size(), faux.size()])
	tactique.attack = avant

func rapport() -> void:
	var marche: Array = app.model.get("market", [])
	var piste: Array = marche.filter(func(p: Dictionary): return Rapport._poste(p) == 9)
	var id := str((piste[0] if not piste.is_empty() else marche[0]).id)
	for taille_voulue: Vector2i in TAILLES:
		await taille(taille_voulue)
		await liste_recrutement()
		Pages.ouvrir(app, "recruteur", {"player_id": id})
		await wait_worker()
		await settle(16)
		var bloc := found("RapportRecruteurNotreJeu")
		check(bloc != null, "Rapport %d : bloc « Dans notre jeu »" % taille_voulue.x)
		if bloc == null: continue
		for s: Dictionary in Style.STYLES:
			check(found("RapportJeuSigneRecrue_" + s.id) != null and found("RapportJeuSigneTitulaire_" + s.id) != null, "Rapport : ligne " + s.id)
		check(found("RapportRecruteurPour_0") != null and found("RapportRecruteurLignePiste") != null and not app.find_children("RapportRecruteurQualite_*", "Label", true, false).is_empty(), "Rapport %d : pour/contre, qualités clés et notre effectif gardés" % taille_voulue.x)
		check(coupes(bloc).is_empty(), "Rapport %d : bloc sans texte coupé (%s)" % [taille_voulue.x, str(coupes(bloc))])
		var gauche := found("RapportRecruteurPour_0").get_global_rect()
		var droite := found("RapportRecruteurLignePiste").get_global_rect()
		check(not bloc.get_global_rect().intersects(gauche) and not bloc.get_global_rect().intersects(droite) and bloc.get_global_rect().end.x <= root.size.x, "Rapport %d : colonnes sans chevauchement" % taille_voulue.x)
		await capture("rapport")

func run() -> void:
	calculs()
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 60000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await carriere(29)
	bilan()
	await carriere(102)
	bilan()
	# Captures : sans les bulles de guidage, qui assombrissent l'écran.
	if not captures.is_empty():
		if app.coach.profile != null: app.coach.profile.data.enabled = false
		# Premier redimensionnement perdu par la fenêtre : on le consomme avant la première capture.
		await taille(TAILLES[0])
	await page_style()
	await onglets_planificateur()
	await recrutement()
	await liste_egale_rapport()
	await rapport()
	print("STYLE_DE_JEU %d controles, %d echec(s)" % [checks, failures.size()])
	quit(1 if not failures.is_empty() else 0)
