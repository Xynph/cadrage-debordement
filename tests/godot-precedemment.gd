extends SceneTree
## Ligne « Précédemment » du Bureau (proposition A de Léo, 14/12/2026) : une seule ligne au-dessus de la rangée d'accès,
## à la reprise d'une carrière, jamais sur une carrière neuve, partie au premier « Continuer » ; 1280×720, 1920×1080 et
## 2560×1440 (et 1600×900) sans rien de coupé ni sous 12 px réels, sans bulle ni doré plein ; les courriers mènent à la Réception.
## Phase « recharger » : profil réel (match joué par le vrai moteur, sauvegardé) rouvert comme à la reprise ; phase « neuve » :
## carrière toute neuve. CD_PREC_ATTENDU=<json> : le dernier résultat attendu ; CD_PREC_CAPTURES=<dossier> : captures.
const Charte = preload("res://ui/charte.gd")
const ContextualFlow = preload("helpers/contextual_flow.gd")
const Ligne = preload("res://ui/immersive08/office_precedemment.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
var app: Control
var failures: Array[String] = []
var checks := 0

func _initialize() -> void:
	if OS.get_environment("CD_GODOT_DATA_DIR").is_empty():
		quit(2)
		return
	call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		printerr("FAIL: ", message)

func settle() -> void:
	for frame in 10: await process_frame

func wait_model(id: String) -> void:
	var deadline := Time.get_ticks_msec() + 30000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < deadline: await process_frame
	app.timer.stop()
	check(not app.waiting and not app.model.is_empty() and app.bridge.last_response_ok, "Réponse du vrai moteur " + id)
	await settle()

func page() -> Control:
	return app.find_child("ImmersiveOffice", true, false) as Control

## Depuis #1930 (20/12/2026), la bande « Reprise » prend la place de la ligne « Précédemment » dès que le moteur donne un dernier
## résultat (priorité : Premiers pas > Défi du conseil > Reprise). Pour continuer à contrôler la ligne elle-même, le décor fige son
## contenu (comme au premier dessin) puis retire le dernier résultat de la lecture de la bande ; la ligne, elle, garde le sien.
var sans_bande := false

var dernier_reel: Variant = null

func masquer_bande() -> bool:
	if not sans_bande or not Ligne.visible(app): return false
	Ligne.figer(app, a_repondre())
	dernier_reel = app.model.precedemment.get("dernier")
	app.model.precedemment["dernier"] = null
	return true

## Le moteur ne renvoie pas toujours `precedemment` : le modèle retrouve son dernier résultat dès que le Bureau est dessiné.
func rendre_dernier(masque: bool) -> void:
	if masque and app.model.get("precedemment") is Dictionary: app.model.precedemment["dernier"] = dernier_reel

func bureau() -> void:
	app.management_ui.erase("fiche_joueur")
	var masque := masquer_bande()
	app._navigate("Bureau")
	await settle()
	if is_instance_valid(app.coach) and app.coach.has_method("close") and app.coach.expanded: app.coach.close()
	if is_instance_valid(app.coach): app.coach.fermer_bulle()
	await settle()
	rendre_dernier(masque)

func capture(nom: String) -> void:
	var dossier := OS.get_environment("CD_PREC_CAPTURES")
	if dossier.is_empty(): return
	DirAccess.make_dir_recursive_absolute(dossier)
	await RenderingServer.frame_post_draw
	var image := root.get_viewport().get_texture().get_image()
	if image != null: image.save_png("%s/%s.png" % [dossier, nom])

func ligne() -> Control:
	return page().find_child("OfficePrecedemment", true, false) as Control if page() != null else null

func controles(nom: String) -> void:
	await bureau()
	var l := ligne()
	print("PRECEDEMMENT ", nom, " ligne=", l != null)
	check(l != null, "%s : la ligne est affichée" % nom)
	if l == null: return
	var rect := l.get_global_rect()
	var acces := page().find_child("OfficeAcces", true, false) as Control
	var journal := page().find_child("OfficeJournal", true, false) as Control
	check(acces != null and rect.end.y <= acces.get_global_rect().position.y + 1.0, "%s : la ligne est au-dessus de la rangée d'accès" % nom)
	check(journal != null and rect.end.y <= journal.get_global_rect().position.y + 1.0, "%s : la ligne ne recouvre aucun bloc" % nom)
	var vue: Rect2 = app.body_scroll.get_global_rect().grow(1.0)
	check(vue.encloses(rect), "%s : ligne dans la zone du Bureau" % nom)
	var barre: VScrollBar = app.body_scroll.get_v_scroll_bar()
	check(barre.max_value - barre.page <= 1.0, "%s : le Bureau tient sans défiler (%.0f / %.0f)" % [nom, barre.max_value, barre.page])
	# Rien de coupé, rien sous 12 px réels, tout dans la ligne.
	var defauts: Array[String] = []
	var nb_textes := 0
	for n: Node in l.find_children("*", "Label", true, false):
		var t := n as Label
		if t.text.strip_edges().is_empty(): continue
		nb_textes += 1
		var px := t.get_theme_font_size("font_size") * t.get_global_transform_with_canvas().get_scale().y
		if px < 11.9: defauts.append("« %s » %.1f px" % [t.text, px])
		if not rect.grow(1.0).encloses(t.get_global_rect()): defauts.append("« %s » hors de la ligne %s / %s" % [t.text, t.get_global_rect(), rect])
		var police: Font = t.get_theme_font("font")
		if police.get_string_size(t.text, HORIZONTAL_ALIGNMENT_LEFT, -1, t.get_theme_font_size("font_size")).x > t.size.x + 1.0: defauts.append("« %s » coupé" % t.text)
	check(nb_textes >= 2, "%s : la ligne porte du texte (%d)" % [nom, nb_textes])
	check(defauts.is_empty(), "%s : textes de 12 px réels au moins, rien de coupé %s" % [nom, str(defauts.slice(0, 5))])
	# Pas de bulle, pas de phrase explicative, un seul aplat doré par écran : aucun aplat doré dans la ligne.
	for b: Node in l.find_children("*", "Button", true, false): check((b as Button).tooltip_text.is_empty(), "%s : pas de bulle au survol" % nom)
	for n: Node in l.find_children("*", "ColorRect", true, false): check(not (n as ColorRect).color.is_equal_approx(Charte.DORE), "%s : aucun aplat doré dans la ligne" % nom)
	for n: Node in l.find_children("*", "Panel", true, false):
		var sb := (n as Panel).get_theme_stylebox("panel")
		if sb is StyleBoxFlat: check(not (sb as StyleBoxFlat).bg_color.is_equal_approx(Charte.DORE), "%s : aucun aplat doré dans la ligne" % nom)
	# Le reste du Bureau reste lisible : colonnes, classement et infirmerie gardent leur place sous la ligne.
	for id: String in ["OfficeJournal", "OfficeXv", "OfficeStandings", "OfficeCalendar", "OfficeFixture"]:
		var bloc := page().find_child(id, true, false) as Control
		check(bloc != null and bloc.get_global_rect().position.y >= rect.end.y - 1.0 and vue.encloses(bloc.get_global_rect()), "%s : %s sous la ligne et entier" % [nom, id])

## L'infirmerie garde au moins un nom (et « +N » quand elle est plus longue) : la ligne ne la fait pas disparaître.
func controle_infirmerie(nom: String) -> void:
	var liste: Array = load("res://ui/immersive08/office_canvas.gd").infirmerie(app.model)
	if liste.is_empty(): return
	var premier := page().find_child("OfficeInfirmerie1", true, false) as Control
	check(premier != null, "%s : l'infirmerie montre au moins un nom (%d absents ou diminués)" % [nom, liste.size()])
	if liste.size() > 1 and premier != null:
		var vue: Rect2 = app.body_scroll.get_global_rect().grow(1.0)
		check(vue.encloses(premier.get_global_rect()), "%s : le nom de l'infirmerie est entier" % nom)

func par_tailles(nom: String) -> void:
	for taille: Vector2i in TAILLES:
		root.size = taille
		await settle()
		await controles("%s %dx%d" % [nom, taille.x, taille.y])
		controle_infirmerie("%s %dx%d" % [nom, taille.x, taille.y])
		await capture("%s-%dx%d" % [nom.replace(" ", "-"), taille.x, taille.y])
	root.size = Vector2i(1920, 1080)
	await settle()

func ouvrir_app() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await wait_model("snapshot initial")
	var maximize := Callable(app, "_keep_filled_display")
	if root.size_changed.is_connected(maximize): root.size_changed.disconnect(maximize)
	if root.focus_entered.is_connected(maximize): root.focus_entered.disconnect(maximize)
	root.mode = Window.MODE_WINDOWED

func fin() -> void:
	print("PRECEDEMMENT : ", checks, " contrôles ; ", failures.size(), " échec(s)")
	app.bridge.stop()
	app.queue_free()
	await settle()
	quit(0 if failures.is_empty() else 1)

func run() -> void:
	await ouvrir_app()
	if OS.get_environment("CD_PREC_PHASE") == "recharger": await recharger()
	else: await neuve()
	await fin()

func textes() -> Array[String]:
	var liste: Array[String] = []
	if ligne() == null: return liste
	for n: Node in ligne().find_children("*", "Label", true, false): liste.append((n as Label).text)
	return liste

func a_repondre() -> int:
	return load("res://ui/immersive08/office_canvas.gd").messages_essentiels(app).a_faire.size()

## Carrière toute neuve : rien, ni à la création ni quand la ligne est armée.
func neuve() -> void:
	check(app._command("new_career", {"club": 29, "mode": "world-champ"}), "Commande publique new_career")
	await wait_model("new_career")
	await ContextualFlow.settle_club_meetings(app, self, check)
	check(not app.has_meta(Ligne.META_ARMEE), "Nouvelle carrière : la ligne n'est pas armée")
	await bureau()
	check(ligne() == null, "Carrière neuve : rien du tout")
	Ligne.armer(app, true, str(app.model.meta.calendarToday))
	await bureau()
	check(ligne() == null or a_repondre() > 0, "Carrière neuve armée : rien si ni match ni courrier à traiter")

## Reprise réelle : le profil contient un match joué (vrai moteur), la semaine n'est pas close.
func recharger() -> void:
	var attendu: Variant = JSON.parse_string(OS.get_environment("CD_PREC_ATTENDU"))
	check(attendu is Dictionary, "Dernier résultat attendu fourni")
	if not attendu is Dictionary: return
	check(app._has_career(), "Rechargement : la carrière existante est reprise")
	check(app.has_meta(Ligne.META_ARMEE), "Rechargement : la ligne est armée au chargement")
	sans_bande = true
	await bureau()
	check(page().find_child("OfficeReprise", true, false) == null, "La bande « Reprise » est masquée dans ce contrôle de la ligne")
	var l := ligne()
	check(l != null, "Reprise : la ligne est affichée")
	if l == null: return
	var tous := " | ".join(textes())
	print("PRECEDEMMENT reprise : ", tous)
	check(str(attendu.adversaire) in tous and str(attendu.score).replace(" – ", " ") .length() > 0, "Le dernier résultat est le match réellement joué (« %s » dans « %s »)" % [attendu.adversaire, tous])
	check(OS.get_environment("CD_PREC_ESSAIS") in tous, "Les essais du match joué sont là, semaine pas close (« %s » dans « %s »)" % [OS.get_environment("CD_PREC_ESSAIS"), tous])
	check(str(attendu.score) in tous, "Score du match joué « %s » dans « %s »" % [attendu.score, tous])
	check(not "null" in tous.to_lower(), "Aucune donnée absente écrite (« %s »)" % tous)
	check(not RegEx.create_from_string("\\b(semi|final|league|pool|quarter)\\b").search(tous), "Aucun identifiant brut à l'écran (« %s »)" % tous)
	var n := a_repondre()
	if n > 0:
		check(("%d courrier" % n) in tous, "Un seul compte : « %d à répondre » du Bureau = %d courriers de la ligne (« %s »)" % [n, n, tous])
	else:
		check(not "courrier" in tous, "Aucun courrier à traiter : aucun courrier dans la ligne")
	await par_tailles("reprise")
	# Un snapshot du moteur après la reprise ne change rien (contenu figé, rien ne disparaît).
	await bureau()
	var avant := textes()
	check(app._command("snapshot", {}), "Snapshot après la reprise")
	await wait_model("snapshot après la reprise")
	await bureau()
	check(app.has_meta(Ligne.META_ARMEE) and textes() == avant, "Après un snapshot, la ligne est identique (%s / %s)" % [str(avant), str(textes())])
	# Une réponse en Réception baisse « N à répondre » ET la ligne : le résultat reste figé, les courriers sont recomptés.
	if n > 0:
		var reel_avant: Dictionary = app.model
		var baisse := false
		for lettre: Dictionary in load("res://ui/immersive08/office_canvas.gd").messages_essentiels(app).a_faire:
			var copie: Dictionary = reel_avant.duplicate(true)
			var boite: Variant = copie.get("clubLife", {}).get("clubMail", {})
			if not boite is Dictionary: break
			var mails: Array = (boite.get("mails", []) as Array).filter(func(m: Variant): return not (m is Dictionary and str(m.get("id", "")) == str(lettre.get("id", "")) and str(lettre.get("id", "")) != ""))
			boite["mails"] = mails
			app.model = copie
			if a_repondre() < n:
				baisse = true
				break
		check(baisse, "Un courrier traité fait baisser le compte du Bureau (essai de recompte)")
		if baisse:
			var n2 := a_repondre()
			await bureau()
			var apres := " | ".join(textes())
			check(app.has_meta(Ligne.META_ARMEE), "Après une réponse, la ligne est toujours armée")
			check(n2 == 0 or ("%d courrier" % n2) in apres, "Après une réponse : la ligne dit %d courrier(s), comme « %d à répondre » (« %s »)" % [n2, n2, apres])
			check(str(attendu.score) in apres, "Après une réponse, le résultat reste figé (« %s »)" % apres)
		app.model = reel_avant
		await bureau()
	# Sélectionneur sans club : pas de ligne.
	var reel: Dictionary = app.model
	var selecteur: Dictionary = reel.duplicate(true)
	selecteur["international"] = {"role": "nation"}
	app.model = selecteur
	check(not Ligne.visible(app), "Sélectionneur sans club : pas de ligne (ni résultat ni courriers de l'ancien club)")
	app.model = reel
	# Variantes d'affichage (contenu posé : défaite, nul, nombreux courriers, courriers seuls, résultat seul).
	var variantes := {
		"defaite": {"dernier": {"issue": "defaite", "resultat": "Défaite", "adversaire": "Clermont-Ferrand Volcans XV", "score": "10 – 12", "competition": "Élite française · J12", "essaisTexte": "1 essai à 2"}, "n": 8},
		"nul-un-courrier": {"dernier": {"issue": "nul", "resultat": "Match nul", "adversaire": "Montpellier Garrigues Hérault XV", "score": "15 – 15", "competition": "Élite française · Demi-finale", "essaisTexte": "2 essais à 2"}, "n": 1},
		"courriers-seuls": {"dernier": {}, "n": 27},
		"resultat-seul": {"n": 0},
	}
	var modeles: Dictionary = app.model.precedemment.modeles
	var reel_fige: Dictionary = app.get_meta(Ligne.META_FIGE)
	for nom: String in variantes:
		var fige: Dictionary = {"dernier": reel_fige.dernier, "n": 0, "signature": reel_fige.signature, "modeles": modeles, "titre": "Précédemment"}
		for k: String in variantes[nom]: fige[k] = variantes[nom][k]
		Ligne.n_force = int(fige.n)
		Ligne.armer(app, true, str(app.model.meta.calendarToday))
		app.set_meta(Ligne.META_FIGE, fige)
		await par_tailles(nom)
	Ligne.n_force = -1
	# Retour à la vraie reprise : les courriers de la ligne mènent à la Réception, sans rien bloquer.
	Ligne.armer(app, true, str(app.model.meta.calendarToday))
	await bureau()
	if n > 0:
		var bouton := ligne().find_child("OfficePrecedemmentOuvrir", true, false) as Button
		check(bouton != null, "Courriers à traiter : entrée vers la Réception")
		if bouton != null: bouton.pressed.emit()
		await settle()
		check(app.route == "Réception", "Les courriers à traiter mènent à la Réception (%s)" % app.route)
		await bureau()
	# Dès qu'on avance (jour suivant), la ligne part ; le modèle de la carrière n'est pas écrit par la ligne.
	check(ligne() != null, "Avant d'avancer : la ligne est là")
	var date_avant := str(app.model.meta.calendarToday)
	var accepte: bool = app._command("advance_day", {"fromDate": date_avant})
	if accepte:
		await wait_model("jour suivant")
		check(not app.has_meta(Ligne.META_ARMEE), "Jour suivant : la ligne est retirée")
		await bureau()
		check(ligne() == null, "Après avoir avancé d'un jour : plus de ligne")
	else:
		print("PRECEDEMMENT avance d'un jour refusée par le jeu (action obligatoire) : repli sur « Continuer »")
		app._continue_payload(date_avant)
		check(not app.has_meta(Ligne.META_ARMEE), "Premier « Continuer » : la ligne est retirée")
		await bureau()
		check(ligne() == null, "Après « Continuer » : plus de ligne")
