extends SceneTree
## Création du manager, écrans « Ton passé » et « Ta fiche » (images validées par Léo le 31/12/2026), Godot réel + moteur réel :
## homme et femme, les six passés, à 1280 × 720, 1920 × 1080 et 2560 × 1440 : chaque texte dans sa case et dans son panneau,
## aucun coupé, corps ≥ 12 px ; l'appui et le poids affichés sont ceux du choix ; textes les plus longs compris.
## Imprime CREATION_PASSE {checks, failures}. Captures : CD_CREATION_PASSE_CAPTURES=<dossier>.
const Entry = preload("res://ui/entry_screens.gd")
const Identite = preload("res://ui/immersive08/creation_identite.gd")
const Mots = preload("res://ui/immersive08/passe_manager_mots.gd")
const Visage = preload("res://ui/visage_manager.gd")
const Attributs = preload("res://ui/immersive08/attributs_manager.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var dossier := OS.get_environment("CD_CREATION_PASSE_CAPTURES")

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok: failures.append(message); printerr("FAIL: ", message)

func pause(n := 8) -> void:
	for i in n: await process_frame

func node(nom: String) -> Control:
	var n := app.root_content.find_child(nom, true, false) as Control
	return n if n != null and n.is_visible_in_tree() else null

func texte(nom: String) -> String:
	var n := node(nom)
	if n is Label: return (n as Label).text
	return " ".join(n.find_children("*", "Label", true, false).map(func(l: Node) -> String: return (l as Label).text)) if n != null else ""

func shot(nom: String) -> void:
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(dossier)
	await pause(6)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dossier.path_join(nom + ".png"))

func entier(contexte: String) -> void:
	var fenetre := root.get_visible_rect().grow(1)
	for c: Control in app.root_content.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree() or not (c is Label or c is Button): continue
		var r := c.get_global_rect()
		check(fenetre.encloses(r), "Dans la fenêtre : %s « %s » · %s" % [c.name, c.get("text"), contexte])
		var hote: Node = c.get_parent()
		while hote != null and not (hote is PanelContainer or hote is Button): hote = hote.get_parent()
		if hote != null: check((hote as Control).get_global_rect().grow(1).encloses(r), "Dans sa case : « %s » (%s / %s) · %s" % [c.get("text"), r, (hote as Control).get_global_rect(), contexte])
		if c is Label and not (c as Label).text.is_empty():
			check(c.get_theme_font_size("font_size") >= 12, "Corps lisible « %s » · %s" % [(c as Label).text, contexte])
			if (c as Label).autowrap_mode == TextServer.AUTOWRAP_OFF and not (c as Label).clip_text:
				check(c.get_combined_minimum_size().x <= c.size.x + 1, "Entier « %s » · %s" % [(c as Label).text, contexte])
	# Deux panneaux ne se touchent pas.
	for duo in [["CreationSheetFields", "CreationPastEffects"], ["CreationIdentityPortrait", "CreationSheetTable"], ["CreationSheetTable", "CreationSheetAttributes"]]:
		var a := node(duo[0]); var b := node(duo[1])
		if a != null and b != null: check(not a.get_global_rect().intersects(b.get_global_rect()), "%s et %s séparés · %s" % [duo[0], duo[1], contexte])

func aller(p: String) -> void:
	Identite.aller(app, p)
	await pause()

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var fin := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < fin: await process_frame
	app.timer.stop()
	Entry.begin_creation(app, true)
	await pause(20)
	fin = Time.get_ticks_msec() + 120000
	while app.waiting and Time.get_ticks_msec() < fin: await process_frame
	var e: Dictionary = Identite.etat(app)
	var clubs: Array = Identite._clubs(app).duplicate()
	clubs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.name).length() > str(b.name).length())
	for genre in ["h", "f"]:
		var f := 1 if genre == "f" else 0
		e.genre = genre
		e.prenom = ["Bastien", "Camille"][f]
		e.nom = ["Orvalle", "Arrabet"][f]
		e.visage = Visage.visages(genre, Visage.tranche(Identite.age(e)))[2]
		for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
			root.size = taille
			if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
			await pause(12)
			var k := 0
			for passe: String in Mots.PASSES:
				e.passe = passe
				e.poste = [1, 3, 5, 6, 9, 8][k]
				e.maillot = 0
				e.rugby = ["conquete", "large", "occupation", "equilibre"][k % 4]
				e.caractere = ["calme", "passionne", "methodique", "franc"][k % 4]
				e.club = int(clubs[k].id) if k % 2 == 0 else -1
				var contexte := "%s %s %d" % [passe, genre, taille.x]
				await aller("parcours")
				entier("passé " + contexte)
				check(texte("CreationPastTitle") == str(Mots.PASSES[passe][f]).to_upper(), "Titre · " + contexte)
				check(texte("CreationPastHelp").ends_with(Mots.PASSES[passe][3]) and texte("CreationPastWeight").ends_with(Mots.PASSES[passe][4]), "Appui et poids du choix · " + contexte)
				if taille.x != 2560 or k == 1: await shot("manager-passe-%s-%s-%d" % [passe, genre, taille.y])
				await aller("fiche")
				entier("fiche " + contexte)
				check(texte("CreationSheetRow_passe").contains(Mots.PASSES[passe][7]) and texte("CreationSheetRow_passe").contains(Mots.PASSES[passe][8]), "Ligne du passé · " + contexte)
				check(texte("CreationSheetRow_rugby").contains(Mots.RUGBY[e.rugby][0]) and texte("CreationSheetRow_caractere").contains(Mots.CARACTERES[e.caractere][0]), "Lignes du rugby et du caractère · " + contexte)
				var profil: Dictionary = Attributs.profil(e, Identite.passe_joueur(passe))
				var total := 0
				for a: String in profil:
					if not a in Attributs.reglages().sansEffet: total += int(profil[a])
				check(total == 153 + int(Attributs.reglages().diplome[e.diplome]), "Même total pour tous les passés · " + contexte)
				for a: String in profil: check((node("Attribut_" + a) as Label).text == str(profil[a]), "Attribut %s · %s" % [a, contexte])
				check((node("CreationSheetRow_poste") != null) == Identite.passe_joueur(passe) and (node("CreationSheetRow_coeur") != null) == (k % 2 == 0), "Lignes facultatives · " + contexte)
				if taille.x != 2560 or k == 1: await shot("manager-fiche-%s-%s-%d" % [passe, genre, taille.y])
				k += 1
	print("CREATION_PASSE ", JSON.stringify({"checks": checks, "failures": failures}))
	app.queue_free()
	await pause()
	quit(0 if failures.is_empty() else 1)
