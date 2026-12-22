extends SceneTree
## Accueil de Gabi sur le vrai jeu. CD_ACCUEIL_PHASE = premier, deja, revue ou ci (voir godot-accueil-gabi.cjs).
## CD_ACCUEIL_CAPTURES : dossier de captures (rendu fenêtré seulement).
var app: Control
var checks := 0
var failures: Array[String] = []
const Accueil = preload("res://ui/accueil_gabi.gd")

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func until(condition: Callable, limit: float) -> bool:
	var spent := 0.0
	while not condition.call() and spent < limit:
		await process_frame
		spent += 1.0 / 60.0
	return condition.call()

func ecran() -> Node:
	return app.get_node_or_null("AccueilGabi") if is_instance_valid(app) else null

func capture(label: String) -> void:
	var dossier := OS.get_environment("CD_ACCUEIL_CAPTURES")
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	await process_frame
	await process_frame
	DirAccess.make_dir_recursive_absolute(dossier)
	root.get_texture().get_image().save_png(dossier.path_join(label + ".png"))

func lire(nom: String) -> Variant:
	var chemin := OS.get_environment("CD_GODOT_DATA_DIR").path_join("PrototypeGodot").path_join(nom)
	return JSON.parse_string(FileAccess.get_file_as_string(chemin)) if FileAccess.file_exists(chemin) else null

func texte_ok(noeud: Node, plancher: int) -> bool:
	for enfant in noeud.get_children():
		if enfant is Label and enfant.visible and enfant.text != "":
			if enfant.get_theme_font_size("font_size") < plancher: return false
		if not texte_ok(enfant, plancher): return false
	return true

func infobulles(noeud: Node) -> int:
	var n := 0
	for enfant in noeud.get_children():
		if enfant is Control and enfant.tooltip_text != "": n += 1
		n += infobulles(enfant)
	return n

func run() -> void:
	var phase := OS.get_environment("CD_ACCUEIL_PHASE")
	var dossier := OS.get_environment("CD_GODOT_DATA_DIR").path_join("PrototypeGodot")
	var flag := dossier.path_join("accueil-gabi.json")
	check(not OS.get_environment("CD_GODOT_DATA_DIR").is_empty(), "profil de test posé")
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	await until(func(): return app.get("sound_profile_loaded") == true, 60.0)
	var prefs_avant: Variant = lire("interface.json")
	var sons_avant: Variant = lire("sound.json")
	var parole = app.coach.speech
	check(parole.charger_supplement("res://guide/assets/voice/accueil-manifest.json") == 9, "Les 9 clips de Gabi de l'accueil sont chargés (empreintes vérifiées)")
	var cfg: Dictionary = Accueil.charger_textes()
	for cle in cfg.enregistrees:
		check(parole.has_recording(str(cfg.lignes[cle])), "Clip exact pour la ligne " + str(cle))
	check(not parole.has_recording(str(cfg.lignes.sans_son)) and not parole.has_recording(str(cfg.lignes.voix_off)), "Lignes sans voix : aucun clip (texte seul)")
	if phase == "ci":
		check(ecran() == null, "CI : aucun accueil sans variable de harnais")
		check(not Accueil.enabled(OS.get_environment("CD_GODOT_DATA_DIR")), "CI : enabled() faux")
	elif phase == "deja":
		check(FileAccess.file_exists(flag), "drapeau présent d'un lancement précédent")
		check(ecran() == null, "Drapeau présent : aucun accueil")
	elif phase == "premier":
		check(not FileAccess.file_exists(flag), "profil neuf : pas de drapeau")
		var s := ecran()
		check(s != null, "Premier lancement : accueil à l'écran")
		if s == null: await finir(); return
		check(await until(func(): return s.pret(), 60.0), "Réglages chargés par le moteur")
		check(s.find_child("AccueilGabiListe", true, false) != null, "Liste des réglages construite")
		check(s.find_child("AccueilGabiCommencer", true, false) != null, "Bouton Commencer présent")
		check(infobulles(s) == 0, "Aucune infobulle")
		check(texte_ok(s, 11), "Textes de 11 px au moins")
		check(lire("interface.json") == prefs_avant and lire("sound.json") == sons_avant, "Ouverture : aucun réglage réécrit")
		# Valeurs reprises
		var v: int = s.etat("effets").valeur
		check(v == app.soundscape.preferences.get_value("interface_volume"), "Valeur des effets reprise des réglages")
		var taille := OS.get_environment("CD_ACCUEIL_TAILLE").split("x")
		if taille.size() == 2 and DisplayServer.get_name() != "headless":
			root.size = Vector2i(int(taille[0]), int(taille[1]))
			DisplayServer.window_set_size(root.size)
			for i in 12: await process_frame
		await process_frame
		await capture("accueil-premier")
		check(s.find_child("AccueilGabiListe", true, false) != null, "Liste toujours présente après changement de taille")
		# Un geste s'enregistre tout de suite
		check(s.regler("effets", 60), "Curseur Effets enregistré")
		check(app.soundscape.preferences.get_value("interface_volume") == 60, "Volume des effets à 60")
		check(s.musique_presente(), "Ligne Musique présente (réglages de #1939)")
		check(s.regler("musique", 45) and app.soundscape.preferences.get_value("music_volume") == 45, "Volume de la musique à 45")
		check(s.basculer("musique", false) and not app.soundscape.preferences.get_flag("music_on"), "Musique coupée enregistrée")
		check(s.basculer("musique", true) and app.soundscape.preferences.get_flag("music_on"), "Musique rétablie")
		s.essai("musique")
		check(s.essais.courant == "musique" and s.essais.titre_musique != "", "Essai musique : une piste de la liste joue")
		check(app.soundscape.music().is_paused(), "Essai musique : la musique du Bureau se tait pendant l'essai")
		s.essais.arreter()
		check(not app.soundscape.music().is_paused(), "Essai fini : la musique du Bureau reprend")
		check(s.basculer("voix", false), "Voix de Gabi coupée")
		check(app.user_preferences.data.gabi_voice == false, "Voix coupée dans les réglages")
		check(s.bulle_texte == s.textes.lignes.voix_off, "Gabi répond à la voix coupée")
		check(s.basculer("voix", true), "Voix rétablie")
		check(s.notation_reelle(), "Niveau et potentiel : réglage réel (#1945)")
		check(s.etat("notation").mode == "lettres", "Niveau et potentiel : lettres par défaut")
		check(s.choisir_notation("etoiles") and s.notation() == "etoiles", "Choix Étoiles pris (réglage simulé tant que #1940 n'est pas fusionné : %s)" % s.CLE_NOTATION)
		check(s.bulle_texte == s.textes.lignes.notation, "Gabi commente le choix lettres/étoiles")
		check(s.find_child("Choix_notation_lettres", true, false) != null and s.find_child("Choix_notation_etoiles", true, false) != null, "Boutons Lettres et Étoiles avec leur exemple")
		check(s.etat("attributs").mode == "100", "Attributs : sur 100 par défaut")
		check(s.echelle_reelle(), "Échelle des attributs : réglage réel (#1944)")
		check(s.choisir_echelle("20") and s.echelle() == "20" and s.bulle_texte == s.textes.lignes.attributs, "Attributs sur 20 pris, Gabi répond")
		check(app.user_preferences.data.get("attributs_echelle", "") == "20" and preload("res://ui/echelle_attributs.gd").sur_20(), "Échelle enregistrée et appliquée tout de suite")
		await process_frame
		await capture("accueil-etoiles-sur20")
		check(not s.choisir_echelle("50"), "Échelle inconnue refusée")
		check(s.find_child("Choix_attributs_100", true, false) != null and s.find_child("Choix_attributs_20", true, false) != null, "Boutons Sur 100 et Sur 20 avec leur exemple")
		check(not s.choisir_notation("autre"), "Choix inconnu refusé")
		check(not FileAccess.file_exists(flag), "Pas de drapeau avant « Commencer »")
		s.terminer()
		await until(func(): return ecran() == null, 5.0)
		check(ecran() == null, "Accueil refermé")
		var lu: Variant = lire("accueil-gabi.json")
		check(lu is Dictionary and lu.get("fait") == true, "Drapeau écrit à « Commencer »")
		check(app.soundscape.preferences.get_value("interface_volume") == 60, "Réglage du geste conservé")
	elif phase == "revue":
		check(FileAccess.file_exists(flag), "drapeau présent")
		var avant := FileAccess.get_file_as_string(flag)
		var s := ecran()
		check(s != null, "Revue forcée : écran présent")
		if s == null: await finir(); return
		check(not s.revue, "Montage de lancement : pas en revue")
		s.queue_free()
		await process_frame
		var r: CanvasLayer = Accueil.new()
		app.add_child(r)
		r.setup(app, true)
		await process_frame
		check(r.revue and r.find_child("AccueilGabiCommencer", true, false).text == "Terminé", "Revoir : bouton « Terminé »")
		await capture("accueil-revue")
		r.terminer()
		await until(func(): return ecran() == null, 5.0)
		check(FileAccess.get_file_as_string(flag) == avant, "Revoir ne réécrit pas le drapeau")
	await finir()

func finir() -> void:
	print("ACCUEIL %d contrôles, %d échecs" % [checks, failures.size()])
	quit(1 if not failures.is_empty() else 0)
