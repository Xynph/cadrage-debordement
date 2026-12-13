extends SceneTree
## Premiers pas guidés par Gabi, sur une vraie carrière Monde (moteur réel) :
## - la carte « Premiers pas » est présente au Bureau dès le début de la pré-saison ;
## - un objectif ne se coche que sur l'action réelle (écran ouvert, stage arrêté, composition acceptée), jamais
##   par un simple passage au Bureau ;
## - la carte disparaît une fois les objectifs faits et le profil s'en souvient (guide.json, hors carrière) ;
## - une nouvelle carrière ne la montre plus ; « Masquer » la retire aussi pour de bon.
const ContextualFlow = preload("helpers/contextual_flow.gd")
const PremiersPas = preload("res://guide/gabi_premiers_pas.gd")
var app: Control
var checks := 0
var failures: Array[String] = []

func _initialize() -> void: call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1
	if not value: failures.append(message); printerr("FAIL: ", message)

func wait_model() -> void:
	var until := Time.get_ticks_msec() + 90000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	check(not app.waiting and not app.model.is_empty(), "Moteur réel disponible")

func settle() -> void:
	for i in 6: await process_frame

func bureau() -> void:
	app._navigate("Bureau"); await settle()
	if app.coach.expanded: app.coach.close(); await settle()

func carte() -> Control:
	return app.root_content.find_child("GabiPremiersPas", true, false)

func libelle() -> String:
	var label: Control = app.root_content.find_child("GabiPremiersPas_libelle", true, false)
	return label.text if label is Label else ""

func faits() -> int:
	return PremiersPas.faits(PremiersPas.objectifs(app.model, app.coach.profile.data))

func run() -> void:
	app = load("res://main.tscn").instantiate(); root.add_child(app); await wait_model(); app.timer.stop()
	# Mêmes contrôles à trois tailles (le guide doit rester posé, carte du match entière, aussi à 1280×720).
	for taille: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720), Vector2i(2560, 1440)]:
		await scenario(taille)
	# Carte du prochain match colorée (jour de match proche) : le guide et ses boutons restent entiers, comme la carte.
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		await carte_coloree(taille)
	print("PREMIERS_PAS ", checks, " controles, ", failures.size(), " echec", "s" if failures.size() > 1 else "")
	quit(1 if failures.size() > 0 else 0)

func carte_coloree(taille: Vector2i) -> void:
	var suffixe := " (carte colorée %d×%d)" % [taille.x, taille.y]
	root.size = taille
	DisplayServer.window_set_size(taille)
	app.coach.profile.data.erase(PremiersPas.CLE)
	app._command("new_career", {"club": 0, "mode": "world-champ", "start": "premiers-clubs"}); await wait_model()
	await ContextualFlow.settle_club_meetings(app, self, check)
	var proche := false
	for tour in 40:
		await ContextualFlow.settle_club_meetings(app, self, check)
		var aujourdhui := str(app.model.get("meta", {}).get("calendarToday", ""))
		# Un amical arrête « Continuer » : « Jour suivant » le confie au staff.
		if ContextualFlow.friendly_day(app.model):
			if not await ContextualFlow.pass_friendly(app, self, check): break
			continue
		if aujourdhui >= "2026-08-29": proche = true; break
		if not await ContextualFlow.command_wait(app, self, check, "advance_until_event", {"fromDate": aujourdhui}): break
	check(proche, "Jour de match proche atteint" + suffixe)
	await bureau(); await settle()
	var fenetre := Rect2(Vector2.ZERO, Vector2(root.size))
	var guide: Control = app.root_content.find_child("GabiPremiersPasCarte", true, false)
	var carte_match: Control = app.root_content.find_child("OfficeFixture", true, false)
	var classement: Control = app.root_content.find_child("OfficeStandings", true, false)
	check(guide != null and fenetre.encloses(guide.get_global_rect()), "Le guide est entier dans la fenêtre" + suffixe)
	check(carte_match != null and guide != null and guide.get_global_rect().end.y <= carte_match.get_global_rect().position.y + 1.0, "Le guide est posé au-dessus de la carte du match" + suffixe)
	check(classement != null and fenetre.encloses(classement.get_global_rect()), "Le Bureau tient dans la fenêtre, sans défilement" + suffixe)
	for nom: String in ["GabiPremiersPasAction", "GabiPremiersPasMasquer"]:
		var bouton: Control = app.root_content.find_child(nom, true, false)
		check(bouton != null and guide != null and guide.get_global_rect().grow(.5).encloses(bouton.get_global_rect()), nom + " reste dans le guide" + suffixe)
		check(bouton != null and bouton.get_global_rect().size.y >= 24.0 - .01, nom + " fait au moins 24 px de haut" + suffixe)
	if carte_match != null:
		for noeud: Node in carte_match.find_children("*", "BaseButton", true, false):
			var commande := noeud as Control
			if commande.is_visible_in_tree():
				check(carte_match.get_global_rect().grow(.5).encloses(commande.get_global_rect()), "Commande « " + str(commande.name) + " » entière dans la carte du match" + suffixe + " " + str(commande.get_global_rect()) + " dans " + str(carte_match.get_global_rect()))

func scenario(taille: Vector2i) -> void:
	var suffixe := " (%d×%d)" % [taille.x, taille.y]
	root.size = taille
	DisplayServer.window_set_size(taille)
	if app.coach != null and app.coach.profile != null: app.coach.profile.data.erase(PremiersPas.CLE)
	app._command("new_career", {"club": 0, "mode": "world-champ", "start": "premiers-clubs"}); await wait_model()
	await ContextualFlow.settle_club_meetings(app, self, check)
	check(str(app.model.meta.get("mode")) == "world", "Carrière Monde")
	var coach: Control = app.coach
	var liste: Array = PremiersPas.objectifs(app.model, coach.profile.data)
	check(liste.size() >= 3 and liste.size() <= 5, "Trois à cinq objectifs (%d)" % liste.size())
	var avec_amicaux := liste.any(func(o: Dictionary) -> bool: return o.cle == "amicaux")
	check(avec_amicaux, "Les matchs amicaux font partie des objectifs")
	check(liste.any(func(o: Dictionary) -> bool: return o.cle == "stage"), "Le stage de préparation fait partie des objectifs")
	await bureau()
	check(carte() != null, "Carte « Premiers pas » présente au début de la carrière")
	check(libelle().begins_with("PREMIERS PAS · 0 SUR"), "Progression à zéro au départ : " + libelle())
	check(faits() == 0, "Aucun objectif coché avant d'agir")
	# Mise en page à cette taille : guide et carte du match entiers dans la fenêtre, Continuer entier dans la carte, cibles de 24 px.
	var fenetre := Rect2(Vector2.ZERO, Vector2(root.size))
	var guide: Control = app.root_content.find_child("GabiPremiersPasCarte", true, false)
	var carte_match: Control = app.root_content.find_child("OfficeFixture", true, false)
	# Bureau C2 : « Continuer » est celui de la barre (toujours entier dans la fenêtre) ; la porte d'avant-match, quand il y en a
	# une (pas pour un amical), est en pied du XV et reste entière dans son bloc.
	var continuer: Control = app.find_child("ImmersiveContinue", true, false)
	var porte_match: Control = app.root_content.find_child("OfficePreparationAction", true, false)
	var carte_xv: Control = app.root_content.find_child("OfficeXv", true, false)
	var classement: Control = app.root_content.find_child("OfficeStandings", true, false)
	check(guide != null and fenetre.encloses(guide.get_global_rect()), "Le guide est entier dans la fenêtre" + suffixe)
	check(carte_match != null and guide != null and guide.get_global_rect().end.y <= carte_match.get_global_rect().position.y + 1.0, "Le guide est posé au-dessus de la carte du match" + suffixe)
	check(continuer != null and fenetre.encloses(continuer.get_global_rect()), "Le bouton Continuer est entier dans la fenêtre" + suffixe)
	check(porte_match == null or (carte_xv != null and carte_xv.get_global_rect().grow(.5).encloses(porte_match.get_global_rect())), "La porte d'avant-match est entière dans le bloc du XV" + suffixe)
	check(classement != null and fenetre.encloses(classement.get_global_rect()), "Le Bureau tient dans la fenêtre, sans défilement" + suffixe)
	var cible: Control = app.root_content.find_child("GabiPremiersPasAction", true, false)
	check(cible != null and cible.get_global_rect().size.y >= 24.0 - .01, "Le bouton du guide fait au moins 24 px de haut" + suffixe)
	# Passer au Bureau ne coche rien ; le bouton mène au bon écran.
	await bureau()
	check(faits() == 0, "Rester au Bureau ne coche rien")
	var bouton: Button = app.root_content.find_child("GabiPremiersPasAction", true, false)
	check(bouton != null and not bouton.disabled, "Bouton d'action du premier objectif")
	if bouton != null: bouton.pressed.emit(); await settle()
	check(str(app.route) == "Club", "Le bouton mène au Club (objectifs de la saison)")
	check(faits() == 1, "Club ouvert : premier objectif coché")
	await bureau()
	check(libelle().begins_with("PREMIERS PAS · 1 SUR"), "Au retour, un seul objectif de fait : " + libelle())
	# Stage : coché par la décision réelle du moteur.
	check(app._command("reprise_decide", {"decision": "stage", "option": "staff"}), "Commande de stage envoyée")
	await wait_model(); await settle()
	check(faits() == 2, "Stage arrêté : deuxième objectif coché")
	# Amicaux : cochés par la décision réelle du moteur.
	if avec_amicaux:
		check(app._command("reprise_decide", {"decision": "amicaux", "option": "staff"}), "Commande des amicaux envoyée")
		await wait_model(); await settle()
		check(faits() == 3, "Amicaux arrêtés : troisième objectif coché")
	var base := faits()
	# Composition : coché par la commande acceptée.
	check(app._command("auto_lineup", {}), "Commande de composition envoyée")
	await wait_model(); await settle()
	check(faits() == base + 1, "Composition acceptée : objectif coché")
	await bureau()
	check(carte() != null, "Un objectif reste : la carte est encore là")
	app._navigate("Recrutement"); await settle()
	await bureau()
	check(carte() == null, "Tout est fait : la carte a disparu")
	var etat := PremiersPas.etat(coach.profile.data)
	check(etat.fin == "termine", "Profil : premiers pas terminés")
	var sur_disque: Variant = JSON.parse_string(FileAccess.get_file_as_string(coach.profile.directory.path_join("guide.json")))
	check(sur_disque is Dictionary and sur_disque.get("premiers_pas", {}).get("fin") == "termine", "guide.json (hors carrière) garde la fin")
	# Nouvelle carrière : la carte ne revient pas.
	app._command("new_career", {"club": 1, "mode": "world-champ", "start": "premiers-clubs"}); await wait_model()
	await ContextualFlow.settle_club_meetings(app, self, check)
	await bureau()
	check(carte() == null, "Nouvelle carrière : pas de carte")
	check(not PremiersPas.visible(app.model, coach.profile.data), "Nouvelle carrière : premiers pas non proposés")
	# Masquer : retire la carte pour de bon (profil réinitialisé pour l'essai).
	coach.profile.data.erase(PremiersPas.CLE)
	await bureau(); await settle()
	check(carte() != null, "Profil sans mémoire : la carte revient")
	var masquer: Button = app.root_content.find_child("GabiPremiersPasMasquer", true, false)
	check(masquer != null, "Bouton « Masquer »")
	if masquer != null: masquer.pressed.emit(); await settle(); await settle()
	check(carte() == null and PremiersPas.etat(coach.profile.data).fin == "masque", "Masquée : plus de carte, état enregistré")
