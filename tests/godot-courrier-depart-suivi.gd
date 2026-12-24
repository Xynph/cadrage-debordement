extends SceneTree
## Lettre « départ du suivi » (version B de Léo, 14/12/2026) : Godot réel + worker réel, partie préparée par
## tests/godot-courrier-depart-suivi.cjs (une lettre à trois cartes, une lettre à une carte). La Réception montre une carte par
## joueur (portrait, poste, âge, une seule note), sans bulle ni lien, texte ≥ 11 px, rien de coupé à 1280×720 et 1920×1080 ;
## la lettre ne retient pas « Continuer » (règle du courrier). CD_DEPART_SUIVI_CAPTURES=<dossier> (hors --headless) : captures.
const Flow = preload("helpers/contextual_flow.gd")
const Mail = preload("res://ui/club_mail.gd")
const Regle = preload("res://ui/regle_courrier.gd")
const Charte = preload("res://ui/charte.gd")
var app: Control
var checks := 0
var failures: Array[String] = []
var sortie := OS.get_environment("CD_DEPART_SUIVI_CAPTURES")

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
func taille(t: Vector2i) -> void:
	root.size = t
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(t)
	await settle(6)
func capture(nom: String) -> void:
	if sortie.is_empty() or DisplayServer.get_name() == "headless": return
	await settle(40)
	if app.coach.has_method("fermer_bulle"): app.coach.fermer_bulle()
	var guidage: Node = app.get_node_or_null("GabiGuidage")
	if guidage != null: guidage.free()
	await settle(12)
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(sortie.path_join(nom + ".png")) == OK, "Capture " + nom)
## Deux couleurs à moins de 0,06 par canal.
func _proche(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.06 and absf(a.g - b.g) < 0.06 and absf(a.b - b.b) < 0.06

func ouvrir_courrier(id: String) -> void:
	app._reset_reception(id)
	app._navigate("Réception")
	await settle(25)
	# Portraits chargés à la demande : on attend que chaque visage de carte ait sa texture (4 s au plus).
	var until := Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < until:
		var sans: Array = app.root_content.find_children("InboxDepartVisage", "Control", true, false).filter(func(v: Node) -> bool:
			return not (v.get_children().any(func(e: Node) -> bool: return e is TextureRect and (e as TextureRect).texture != null)))
		if sans.is_empty(): break
		await settle(5)

## Une carte par joueur : dans la fenêtre, une seule note, pas de bulle, pas de potentiel, texte ≥ 11 px, aucun aplat doré.
func controler(cle: String, lettre: Dictionary) -> void:
	var cartes: Array = lettre.cartes
	var noeuds: Array = app.root_content.find_children("InboxDepartCarte_*", "Control", true, false).filter(func(n: Node) -> bool: return (n as Control).is_visible_in_tree())
	check(noeuds.size() == cartes.size(), "%s : %d carte(s) pour %d joueur(s)" % [cle, noeuds.size(), cartes.size()])
	var fenetre := Rect2(Vector2.ZERO, Vector2(root.size)).grow(1)
	var vus := {}
	for n: Control in noeuds:
		var id := str(n.get_meta("player_id", ""))
		vus[id] = true
		check(n.find_children("InboxDepartNote", "", true, false).size() == 1, "%s : une seule note pour %s" % [cle, id])
		check(n.find_children("InboxPlayerPotential", "", true, false).is_empty(), cle + " : pas de potentiel")
		check(n.find_children("InboxDepartNom", "Label", true, false).size() == 1 and n.find_children("InboxDepartRole", "Label", true, false).size() == 1, cle + " : nom, poste et âge")
		check(n.find_children("*", "Button", true, false).is_empty(), cle + " : aucun lien ni bouton dans la carte")
		for c: Control in n.find_children("*", "Control", true, false):
			# Une infobulle ne s'affiche que sur un contrôle qui reçoit la souris : ici aucun (le chargeur de portrait en pose une après coup).
			check(c.tooltip_text.is_empty() or c.mouse_filter == Control.MOUSE_FILTER_IGNORE, "%s : pas de bulle (%s)" % [cle, c.name])
			check(c.mouse_filter == Control.MOUSE_FILTER_IGNORE or c is ScrollContainer, "%s : %s sans survol" % [cle, c.name])
		for l: Label in n.find_children("*", "Label", true, false):
			if l.is_visible_in_tree() and not str(l.text).is_empty():
				check(l.get_theme_font_size("font_size") >= 11, "%s : texte « %s » ≥ 11 px" % [cle, l.text])
				check(not str(l.text).to_lower().contains("fictif"), cle + " : jamais « fictif »")
		for p: Panel in n.find_children("*", "Panel", true, false):
			var style := p.get_theme_stylebox("panel") as StyleBoxFlat
			if style != null: check(style.bg_color.a < 0.05 or not _proche(style.bg_color, Charte.DORE), "%s : aucun aplat doré dans la carte (%s)" % [cle, p.name])
	for carte: Dictionary in cartes: check(vus.has(str(carte.id)), "%s : carte de %s" % [cle, carte.name])
	var scroll := app.root_content.find_child("InboxReadingScroll", true, false) as Control
	if scroll != null and not noeuds.is_empty():
		var zone := scroll.get_global_rect()
		check(Rect2(Vector2.ZERO, Vector2(root.size)).grow(2).encloses(zone), cle + " : lecture dans la fenêtre")
		var premiere := (noeuds[0] as Control).get_global_rect()
		check(premiere.position.x >= zone.position.x - 1.0 and premiere.end.x <= zone.end.x + 1.0, "%s : carte dans la colonne de lecture (%s / %s)" % [cle, str(premiere), str(zone)])
	var texte := app.root_content.find_child("InboxMessageText", true, false) as RichTextLabel
	var lignes: PackedStringArray = texte.get_parsed_text().split("\n", false) if texte != null else PackedStringArray()
	# Deux lignes de lettre, puis la signature que la Réception ajoute à tout courrier du club.
	check(texte != null and lignes.size() == 3 and lignes[2].begins_with("—"), "%s : deux lignes de lettre et la signature (%d : %s)" % [cle, lignes.size(), str(lignes)])
	check(texte != null and lignes.size() == 3 and not lignes[0].contains("\n") and lignes[0].length() < 160 and lignes[1].length() < 160, cle + " : lignes courtes")
	for n: Control in noeuds:
		var nom := n.find_child("InboxDepartNom", true, false) as Label
		check(nom != null and nom.is_visible_in_tree() and not nom.text.is_empty() and nom.get_global_rect().size.x > 40.0 and n.get_global_rect().encloses(nom.get_global_rect().grow(-1)), "%s : nom du joueur lisible dans sa carte" % cle)
	check(app.root_content.find_child("InboxPlayerBanner", true, false) == null, cle + " : pas de bandeau de joueur existant")

func run() -> void:
	if not sortie.is_empty(): DirAccess.make_dir_recursive_absolute(sortie)
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate(); root.add_child(app)
	app.coach.speech.set_muted(true)
	await attendre()
	if not await Flow.settle_club_meetings(app, self, check): finish(); return
	app.coach.close()
	var lettres: Array = Mail.mails(app.model).filter(func(m: Dictionary) -> bool: return str(m.get("type", "")) == "depart_suivi")
	check(lettres.size() == 2, "Deux lettres de départ reçues (%d)" % lettres.size())
	if lettres.size() != 2: finish(); return
	var une: Dictionary = lettres.filter(func(m: Dictionary) -> bool: return (m.cartes as Array).size() == 1)[0]
	var plusieurs: Dictionary = lettres.filter(func(m: Dictionary) -> bool: return (m.cartes as Array).size() == 3)[0]
	check(str(une.expediteur) == "Le responsable du recrutement" and not bool(une.get("arret", true)) and une.reponses.is_empty(), "Signée du responsable du recrutement, sans réponse ni arrêt")
	# Règle du courrier : la lettre ne retient pas « Continuer » (la règle est active ici, comme en jeu).
	OS.set_environment(Regle.HARNAIS, "0")
	var retenus: Array = Regle.non_lus(app).filter(func(m: Dictionary) -> bool: return str(m.get("club_mail", {}).get("type", "")) == "depart_suivi")
	check(retenus.is_empty(), "La lettre ne retient pas Continuer (%d retenue)" % retenus.size())
	for t: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		var cle := "%d" % t.x
		await taille(t)
		await ouvrir_courrier(str(une.id))
		await controler(cle + " une carte", une)
		await capture("depart-suivi-un-" + cle)
		await ouvrir_courrier(str(plusieurs.id))
		await controler(cle + " trois cartes", plusieurs)
		await capture("depart-suivi-plusieurs-" + cle)
	finish()

func finish() -> void:
	print("COURRIER DEPART SUIVI : %d contrôles, %d échec(s)" % [checks, failures.size()])
	for f in failures: print(" - ", f)
	quit(0 if failures.is_empty() else 1)
