extends SceneTree
# Alternance des lignes partout (choix de Léo du 22/12/2026 : on garde le réglage actuel, une ligne sur deux plus claire,
# composant commun ui/survol_ligne.gd) : carrière Monde réelle, chaque écran principal ouvert à 1920 × 1080 et 1280 × 720 ;
# toute liste de 4 lignes ou plus (ui/audit_alternance.gd) doit avoir la rayure commune, sinon elle figure dans EXCEPTIONS
# (avec la raison). Imprime ALTERNANCE checks=… failures=… et, pour le suivi, une ligne ALTERNANCE_LISTE par liste hors règle.
const Flow = preload("helpers/contextual_flow.gd")
const Audit = preload("res://ui/audit_alternance.gd")
const ROUTES := ["Réception","Bureau","Effectif","Composition","Préparation","Plan de jeu","Vestiaire","Recrutement","Formation","Centre","Suivi des jeunes","Club","Staff","Travail du club","Stratégie","Finances","Calendrier","Classements","Rivalités","Carrière","Sélections","Presse"]
## Listes qui n'ont pas à être rayées : un fragment du chemin du parent de la liste, puis la raison.
const EXCEPTIONS := {
	"ImmersiveSidebar": "menu de gauche : navigation, pas une liste de données",
	"LockerWeeklyEvent": "carte « décision de la semaine » : ses lignes sont des blocs de texte, pas des lignes de liste",
	"CentreWorkbench": "carte de l'établi du centre : blocs de lecture, pas une liste",
	"CentreStatus": "carte « tableau du centre » : chiffres clés, pas une liste",
	"CentreDevelopment": "carte de l'académie à l'équipe première : blocs de lecture",
	"FollowUpChiffres": "bloc de chiffres clés (icône, libellé, chiffre) façon Groupe de l'Effectif : pas une liste de lignes",
	"InternationalColonneGauche": "colonne de quatre cartes (chiffres clés, groupe, à venir, résultats) en 1280 × 720 : ses lignes sont des cartes",
	"InterclubNosPostes": "huit cartes de poste de 80 px (liste de choix en cartes)",
}
var app: Control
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
	for fragment in EXCEPTIONS: if chemin.contains(str(fragment)): return true
	return false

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
			if is_instance_valid(app.coach): app.coach.close()
			var listes := Audit.auditer(app)
			var nb := 0
			for liste in listes:
				nb += 1
				if liste.en_regle: continue
				var chemin: String = str(liste.chemin)
				print("ALTERNANCE_LISTE %s %s|%s|%d lignes|%d rayées|%s" % [taille, route, chemin, liste.lignes, liste.rayees, str(liste.rect)])
				if excepte(chemin): continue
				check(false, "Liste sans alternance : %s %s %s (%d lignes, %d rayées)" % [taille, route, chemin, liste.lignes, liste.rayees])
			print("ALTERNANCE_ECRAN %s %s listes=%d" % [taille, route, nb])
	print("ALTERNANCE checks=%d failures=%d" % [checks, failures.size()])
	await app._close(0 if failures.is_empty() else 1)
