extends SceneTree
# Alternance des lignes partout (choix de Léo du 22/12/2026 : on garde le réglage actuel, une ligne sur deux plus claire,
# composant commun ui/survol_ligne.gd) : carrière Monde réelle, chaque écran principal ouvert à 1920 × 1080 et 1280 × 720 ;
# toute liste de 4 lignes ou plus (ui/audit_alternance.gd) doit avoir la rayure commune, sinon elle figure dans EXCEPTIONS
# (avec la raison). Imprime ALTERNANCE checks=… failures=… et, pour le suivi, une ligne ALTERNANCE_LISTE par liste hors règle.
const Flow = preload("helpers/contextual_flow.gd")
const Audit = preload("res://ui/audit_alternance.gd")
const ROUTES := ["Réception","Bureau","Effectif","Composition","Préparation","Plan de jeu","Vestiaire","Recrutement","Formation","Centre","Suivi des jeunes","Club","Staff","Travail du club","Stratégie","Finances","Calendrier","Classements","Rivalités","Carrière","Sélections","Presse"]
## Listes qui n'ont pas à être rayées : le nom exact du nœud qui porte la liste (dernier nom posé par le code), puis la raison.
const EXCEPTIONS := {
	"ImmersiveSidebarColumn": "menu de gauche : navigation, pas une liste de données",
	"ImmersiveSidebarDock": "bas du menu de gauche : navigation",
	"LockerWeeklyEvent": "carte « décision de la semaine » : ses lignes sont des blocs de texte, pas des lignes de liste",
	"CentreWorkbench": "carte de l'établi du centre : blocs de lecture, pas une liste",
	"CentreStatus": "carte « tableau du centre » : chiffres clés, pas une liste",
	"CentreDevelopment": "carte de l'académie à l'équipe première : blocs de lecture",
	"FollowUpChiffres": "bloc de chiffres clés (icône, libellé, chiffre) façon Groupe de l'Effectif : pas une liste de lignes",
	"InternationalColonneGauche": "colonne de quatre cartes (chiffres clés, groupe, à venir, résultats) en 1280 × 720 : ses lignes sont des cartes",
	"InterclubNosPostes": "huit cartes de poste de 80 px (liste de choix en cartes)",
}
## Nœuds qui ne sont pas des lignes de liste : ni rayure ni bande commune, ils gardent leur survol en aplat. La clé est le
## début du nom du nœud ; chaque famille doit avoir été rencontrée, sinon le contrôle ne garde plus rien.
const NON_LISTES := {
	"RadarAxe": "étiquettes d'axe du radar du Comparateur",
	"ClubMorale": "tuile du vestiaire",
	"ClubAvailable": "tuile du vestiaire",
	"ClubObjectiveRow0": "rang au classement, en tête des Objectifs",
	"ClubSeasonMark": "repères de la frise des jalons",
	"StaffGroupMorale": "tuile « Avec le groupe » (entraîneurs)",
	"StaffGroupTired": "tuile « Avec le groupe » (autres services)",
	"StaffGroupCondition": "tuile « Avec le groupe »",
	"StaffGroupInjured": "tuile « Avec le groupe »",
	"ConseilJeuFamille_": "en-têtes de famille de Notre jeu",
}
var app: Control
var vus := {}
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: " + message)
	return ok

func settle(frames := 10) -> void:
	for frame in frames: await process_frame

func wait_idle() -> void:
	var until := Time.get_ticks_msec() + 240000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle()

func excepte(chemin: String) -> bool:
	var noms: Array = Array(chemin.split("/")).filter(func(nom: String) -> bool: return not nom.begins_with("@"))
	return EXCEPTIONS.has(noms[-1])

func controler(taille: Vector2i, ecran: String) -> void:
	if is_instance_valid(app.coach): app.coach.close()
	var nb := 0
	for liste in Audit.auditer(app):
		nb += 1
		if liste.en_regle: continue
		var chemin: String = str(liste.chemin)
		print("ALTERNANCE_LISTE %s %s|%s|%d lignes|%d rayées|%s" % [taille, ecran, chemin, liste.lignes, liste.rayees, str(liste.rect)])
		if excepte(chemin): continue
		check(false, "Liste sans alternance : %s %s %s (%d lignes, %d rayées)" % [taille, ecran, chemin, liste.lignes, liste.rayees])
	for chemin: String in Audit.hors_liste(app): check(false, "Rayure hors liste : %s %s %s" % [taille, ecran, chemin])
	var objectifs := app.find_children("ClubObjectiveRow*", "Button", true, false).size() - 1
	for noeud: Node in app.find_children("*", "Button", true, false):
		var bouton := noeud as Button
		if not bouton.is_visible_in_tree(): continue
		for prefixe: String in NON_LISTES:
			var peu: bool = objectifs < 4 and str(bouton.name).begins_with("ClubObjectiveRow")
			if not str(bouton.name).begins_with(prefixe) and not (peu and prefixe == "ClubObjectiveRow0"): continue
			vus[prefixe] = true
			check(not bouton.has_node("SurvolLigne"), "Non-liste rayée : %s %s %s (%s)" % [taille, ecran, bouton.name, NON_LISTES[prefixe]])
			var normal := bouton.get_theme_stylebox("normal")
			var survol := bouton.get_theme_stylebox("hover")
			check(survol is StyleBoxFlat and survol != normal, "Non-liste : survol changé, %s %s %s" % [taille, ecran, bouton.name])
	print("ALTERNANCE_ECRAN %s %s listes=%d" % [taille, ecran, nb])

## Écrans hors menu : radar du Comparateur, fiches du staff, Club › Notre jeu.
func ecrans_annexes(taille: Vector2i) -> void:
	var effectif: Array = app.model.get("squad", [])
	app.management_ui.compare = [str(effectif[0].id), str(effectif[1].id)]
	app._navigate("Effectif")
	await settle(10)
	load("res://ui/immersive08/comparateur_canvas.gd").ouvrir(app)
	await settle(14)
	check(app.route == "Comparateur", "Comparateur ouvert")
	controler(taille, "Comparateur")
	var groupes := 0
	for equipe: Dictionary in app.model.get("staff", {}).get("teams", []):
		if int(equipe.get("id", -1)) != int(app.model.club.id): continue
		for membre: Dictionary in equipe.get("members", []):
			if groupes >= 2: break
			app.management_ui["staff_services_vue"] = "tous"
			app.StaffViews.reading(app).navigation_id = str(membre.get("id", ""))
			app._navigate("Staff")
			await settle(14)
			if app.find_child("StaffGroupCard", true, false) == null: continue
			groupes += 1
			controler(taille, "Fiche staff " + str(membre.get("role", "")))
	check(groupes > 0, "Fiche staff avec « Avec le groupe » ouverte")
	app.StaffViews.reading(app).navigation_id = ""
	# Onglet Groupes de l'Entraînement : lignes en grille, rayées par cellule.
	app.management_ui.immersive_training = {"tab": 1}
	app.Immersive.open_training(app)
	await settle(14)
	var entrainement: Node = app.find_child("ImmersiveTraining", true, false)
	check(entrainement != null, "Entraînement ouvert")
	if entrainement != null:
		entrainement._open_tab(1)
		await settle(14)
		check(app.find_child("TrainingRow_*", true, false) != null, "Onglet Groupes ouvert")
		controler(taille, "Entraînement Groupes")
	var vie: Dictionary = app.model.get("clubLife", {})
	var avant: Variant = vie.get("conseilJeu")
	vie["conseilJeu"] = fixture_jeu()
	app.management_ui.erase("club_page")
	app.management_ui[app.Immersive.ClubCanvas.KEY] = "jeu"
	app._navigate("Club")
	await settle(14)
	check(app.find_child("ConseilJeuFamille_plan", true, false) != null, "Notre jeu ouvert")
	controler(taille, "Notre jeu")
	vie["conseilJeu"] = avant
	app.management_ui.erase(app.Immersive.ClubCanvas.KEY)

## Deux familles et quatre chiffres (forme de clubLife.conseilJeu, voir godot-club-da.gd).
func fixture_jeu() -> Dictionary:
	var indicateurs := {}
	for id in ["victoires", "ecart", "melee", "touche"]:
		indicateurs[id] = {"id": id, "nom": id.capitalize(), "unite": "", "sens": 1, "nous": 10.0, "moyenne": 9.0, "rang": 3, "clubs": 14, "note": 60.0, "avis": "up", "matchs": 1}
	var familles := [{"id": "plan", "nom": "Plan de jeu", "picto": "tactic", "indicateurs": ["victoires", "ecart"], "note": 40.0, "attente": 2},
		{"id": "conquete", "nom": "Conquête", "picto": "people", "indicateurs": ["melee", "touche"], "note": 50.0, "attente": 1}]
	return {"available": true, "saison": 1, "courante": true, "competition": "elite", "profil": "spectacle", "identite": "Spectacle", "matchs": [{"journee": 1, "valeurs": {}}], "indicateurs": indicateurs, "familles": familles, "note": 55.0, "dernierBilan": null}

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await wait_idle()
	app._command("new_career", {"mode": "world-champ", "club": 102})
	await wait_idle()
	check(app.bridge.last_response_ok, "Carrière Monde créée")
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach): app.coach.close()
	var vues := {}
	for taille in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		root.size = taille
		await settle()
		for route: String in ROUTES:
			app._navigate(route)
			await settle(14)
			controler(taille, route)
		await ecrans_annexes(taille)
	for prefixe: String in NON_LISTES: check(vus.has(prefixe), "Non-liste jamais rencontrée : %s (%s)" % [prefixe, NON_LISTES[prefixe]])
	print("ALTERNANCE checks=%d failures=%d" % [checks, failures.size()])
	await app._close(0 if failures.is_empty() else 1)
