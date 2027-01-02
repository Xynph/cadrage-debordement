extends SceneTree
## Courriers d'arrivée dans un club : chaque type donne sa fiche aux quatre tailles, rien de coupé ni hors de sa carte ;
## une valeur null retire sa tuile, un champ indispensable absent rend la lettre ; joueurs et clubs cliquables.
## CD_ARRIVEE_CAPTURES=<dossier> : captures arrivee-<type>-<hauteur>.jpg.
const Flow = preload("helpers/contextual_flow.gd")
const Arrivee = preload("res://ui/immersive08/reception_arrivee.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
## Titres des cas dérivés des exemples (mot long, valeurs absentes) en plus d'un exemple par type.
const LONG := "On a perdu beaucoup de monde cet été et le banc était vide depuis un mois. Je ne te promets pas la lune, mais je serai là chaque semaine, et tu"
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_ARRIVEE_CAPTURES")
var numero := 0

func _initialize() -> void: call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)

func settle(frames := 8) -> void:
	for frame in frames: await process_frame

func found(id: String) -> Control: return app.root_content.find_child(id, true, false) as Control

func attendre() -> void:
	var fin := Time.get_ticks_msec() + 180000
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < fin: await process_frame
	app.timer.stop()
	await settle(4)

## Repères de l'exemple (« @effectif3 », « @centre1 », « @club7 ») remplacés par de vraies personnes de la carrière.
func placer(v: Variant) -> Variant:
	if v is Array: return v.map(placer)
	if v is Dictionary:
		var o := {}
		for cle: String in v: o[cle] = placer(v[cle])
		if o.get("joueur") is String and o.get("nom") == "@nom":
			var p := Arrivee._joueur(app, o.joueur)
			o.nom = str(p.get("name", "Un joueur"))
		return o
	if v is float and v == floorf(v): return int(v)
	if not v is String or not v.begins_with("@"): return v
	var effectif: Array = app.model.squad
	if v.begins_with("@effectif"): return str(effectif[int(v.trim_prefix("@effectif")) % effectif.size()].id)
	var jeunes: Array = app.model.clubLife.academyPathways.players
	if v.begins_with("@centre"): return str(jeunes[int(v.trim_prefix("@centre")) % jeunes.size()].id)
	if v.begins_with("@libre"): return str(app.model.market[int(v.trim_prefix("@libre"))].id)
	if v.begins_with("@club"):
		for l: Dictionary in app.model.leagues:
			if (l.rows as Array).any(func(r: Dictionary): return int(r.id) == int(app.model.club.id)):
				var autres: Array = (l.rows as Array).filter(func(r: Dictionary): return int(r.id) != int(app.model.club.id))
				return int(autres[int(v.trim_prefix("@club")) % autres.size()].id)
	return v

func taille(v: Vector2i) -> void:
	if root.size == v: return
	root.mode = Window.MODE_WINDOWED
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		root.borderless = true
	root.size = v
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_size(v)
		await create_timer(0.5).timeout
	await settle(8)

func ouvrir(exemple: Dictionary) -> Dictionary:
	numero += 1
	var attend := not (exemple.get("reponses", []) as Array).is_empty()
	var mail := {"id": "mail-%d" % (90000 + numero), "date": app.model.meta.calendarToday, "categorieLabel": "Club", "arret": false, "nature": "action" if attend else "info",
		"importance": 90, "status": "nouveau" if attend else "info", "choice": null, "resultat": null, "reponses": [], "delegue": false, "reponse": null, "adjoint": null, "joueur": null, "club": null, "affaireId": null}
	mail.merge(exemple, true)
	app.model.clubLife.clubMail.mails = [mail]
	app._clear_dialogs()
	if is_instance_valid(app.coach): app.coach.close()
	app._reset_reception(str(mail.id))
	app._navigate("Réception", false)
	await settle(6)
	app._render()
	await settle(10)
	return mail

## Textes d'une ligne plus larges que leur boîte, textes courants plus hauts que la leur, ou sortis de leur carte.
func defauts(bloc: Control) -> Array:
	var sortie: Array = []
	var cadre := bloc.get_global_rect().grow(2.0)
	for n: Node in bloc.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text.is_empty(): continue
		if l.autowrap_mode != TextServer.AUTOWRAP_OFF:
			if l.get_line_count() > l.get_visible_line_count() or l.get_minimum_size().y > l.size.y + 1.5: sortie.append("haut : " + l.text)
		elif l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x + 1.5: sortie.append("coupé : " + l.text)
		if l.get_theme_font_size("font_size") < 12: sortie.append("petit : " + l.text)
		var boite := l.get_global_rect()
		if not cadre.encloses(boite): sortie.append("hors fiche : " + l.text)
		var parent := l.get_parent() as Control
		if parent is Panel and str(parent.name).begins_with("Arrivee") and not parent.get_global_rect().grow(2.0).encloses(boite): sortie.append("hors carte : " + l.text)
	return sortie

func controler(exemple: Dictionary, nom: String) -> Control:
	await ouvrir(exemple)
	var bloc := found("InboxArrivee")
	check(bloc != null, nom + " : la fiche remplace la lettre")
	if bloc == null: return null
	check(found("InboxLetter") == null, nom + " : plus de lettre rédigée")
	var defile := found("InboxReadingScroll") as ScrollContainer
	check(bloc.size.x <= defile.size.x + 1.5, nom + " : fiche dans la largeur")
	var d := defauts(bloc)
	check(d.is_empty(), nom + " : textes " + str(d))
	return bloc

## Un nom, un visage : le petit visage de l'en-tête est la personne de la fiche, jamais un collègue du même métier.
func signe(x: Dictionary, nom: String) -> void:
	var tete := found("InboxSenderFace")
	for cle: String in x.arrivee:
		var qui: Variant = x.arrivee[cle]
		if cle == "president" or not qui is Dictionary or not qui.has("id") or not str(x.expediteur).contains(str(qui.get("name", qui.get("nom", "@")))): continue
		check(tete != null and str(tete.get_meta("person_id", "")) == str(qui.id), nom + " : le visage de l'en-tête est celui de " + str(x.expediteur))

## Les réponses et « Déléguer à Gabi » tiennent entières dans la bande, qui ne couvre pas la fiche.
func reponses(x: Dictionary, nom: String, bloc: Control) -> void:
	var bande := found("InboxReplyBand")
	check(bande != null, nom + " : bande de réponses")
	if bande == null: return
	for r: Dictionary in x.reponses:
		var b := bande.find_child("InboxClubMailReply_" + str(r.id), true, false) as Button
		check(b != null and not b.disabled, nom + " : réponse " + str(r.id))
	check(defauts(bande).is_empty(), nom + " : réponses entières " + str(defauts(bande)))
	var defile := found("InboxReadingScroll")
	check(defile.get_global_rect().end.y <= bande.get_global_rect().position.y + 1.0 and bloc.size.y <= defile.size.y + 1.0, nom + " : la fiche tient au-dessus des réponses")

func prendre(nom: String) -> void:
	if captures.is_empty(): return
	if is_instance_valid(app.coach): app.coach.visible = false
	await settle(20)
	await create_timer(1.5).timeout
	for passe in 2: RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg(captures.path_join("arrivee-%s-%d.jpg" % [nom, root.size.y]), .93)
	print("CAPTURE ", nom, " ", root.size)

## La fiche existe-t-elle pour ce type ? Une fiche pas encore dessinée garde sa lettre.
func dessinee(type: String) -> bool:
	var fiche: Array = Arrivee.FICHES[type]
	return fiche[0] == Arrivee.CLUB or FileAccess.get_file_as_string(Arrivee.GROUPE).contains("\"" + type + "\"")

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 90000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	check(app._command("new_career", {"mode": "world-champ", "club": 100, "start": "veille"}), "Carrière créée")
	await attendre()
	await Flow.settle_club_meetings(app, self, check)
	if is_instance_valid(app.coach):
		if app.coach.profile != null: app.coach.profile.data.enabled = false
		app.coach.close()
	var bruts: Array = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../../tests/fixtures/courriers-arrivee.json")))
	var exemples: Array = bruts.map(placer)
	check(exemples.size() == Arrivee.FICHES.size(), "un exemple par type")
	for v: Vector2i in TAILLES:
		await taille(v)
		for x: Dictionary in exemples:
			var type := str(x.type)
			var nom := "%s %d" % [type, v.y]
			if not dessinee(type):
				await ouvrir(x)
				check(found("InboxArrivee") == null and found("InboxLetter") != null, nom + " : sans fiche, la lettre")
				continue
			var bloc: Control = await controler(x, nom)
			if bloc == null: continue
			var bouton := found("InboxClubMailOpen") as Button
			if Arrivee.bouton(x).is_empty():
				check(bouton == null, nom + " : les réponses sont l'action")
				await reponses(x, nom, bloc)
			else: check(bouton != null and bouton.text == Arrivee.bouton(x) and bouton.get_meta("principal_dore", false), nom + " : bouton principal doré")
			signe(x, nom)
			await prendre(type.trim_prefix("arrivee_"))
	await variantes(exemples)
	await liens(exemples)
	print("COURRIER_ARRIVEE %d controles, %d echec(s)" % [checks, failures.size()])
	app.closing = true
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)

## Un champ à la fois : absent ou null. Indispensable → la lettre, avec le texte du moteur ; facultatif → la fiche sans lui.
func variantes(exemples: Array) -> void:
	await taille(Vector2i(1280, 720))
	for x: Dictionary in exemples:
		var type := str(x.type)
		if not dessinee(type): continue
		var requis: Array = Arrivee.FICHES[type][1]
		for cle: String in x.arrivee:
			var y := x.duplicate(true)
			y.arrivee[cle] = null
			if cle in requis:
				await ouvrir(y)
				var texte := found("InboxMessageText")
				check(found("InboxArrivee") == null and texte != null and (texte as RichTextLabel).get_parsed_text().contains(str(x.corps).left(40)), "%s sans %s : le texte du courrier" % [type, cle])
			else: await controler(y, "%s sans %s" % [type, cle])
		# Tout ce qui est facultatif manque à la fois.
		var nu := x.duplicate(true)
		for cle: String in x.arrivee:
			if not cle in requis: nu.arrivee.erase(cle)
		await controler(nu, type + " réduit à l'indispensable")
		if x.arrivee.get("mot") is String:
			var long := x.duplicate(true)
			long.arrivee.mot = LONG + " peux frapper à ma porte quand ça ne va pas."
			await controler(long, type + " au mot long")
	var par := {}
	for x: Dictionary in exemples: par[str(x.type)] = x
	# Bilan d'une parole rompue ; légende au poste connu ; centre présenté par son responsable ; match à gagner.
	var rompu: Dictionary = par.arrivee_bilan.duplicate(true)
	rompu.arrivee.merge({"tenue": false, "choix": "garder", "effet": {"jauge": "confiance", "valeur": -2}, "apres": {"rang": 13, "moral": 66, "confiance": 58}}, true)
	rompu.arrivee.detail[1].fait = false
	var poste: Dictionary = par.arrivee_legende.duplicate(true)
	poste.arrivee.legende.merge({"periode": "1998-2009", "poste": "Demi de mêlée"}, true)
	poste.arrivee.merge({"raconte": par.arrivee_visite.arrivee.guide, "mot": "Il habite à deux rues du stade. Les soirs de match, il est toujours le dernier à partir."}, true)
	var centre: Dictionary = par.arrivee_visite.duplicate(true)
	centre.arrivee.responsableCentre = {"id": "essai-centre", "name": "Axel Castagné", "age": 47, "appearanceId": "essai-centre"}
	var gagner: Dictionary = par.arrivee_promesse.duplicate(true)
	gagner.arrivee.options[2] = {"id": "domicile", "titre": "Gagner à la maison", "mesure": "Le prochain match ici", "joueurs": [], "match": {"club": placer("@club3"), "nom": "Marcq Métropole XV", "date": "2026-09-11"}, "tenue": "confiance +2", "rompue": "−2"}
	gagner.reponses[2].merge({"id": "domicile", "libelle": "On gagnera à la maison"}, true)
	# Deux options seulement ; match promis perdu ; jeune lancé ; retour dans un ancien club, au texte long.
	var deux: Dictionary = gagner.duplicate(true)
	deux.arrivee.options.remove_at(1)
	deux.reponses.remove_at(1)
	var perdu: Dictionary = par.arrivee_bilan.duplicate(true)
	perdu.arrivee.merge({"tenue": false, "choix": "domicile", "texte": "Battus chez nous par Marcq Métropole XV, 17 à 24.", "effet": {"jauge": "confiance", "valeur": -2},
		"detail": [{"club": placer("@club3"), "nom": "Marcq Métropole XV", "date": "2026-09-11", "pour": 17, "contre": 24, "fait": false}]}, true)
	var jeune: Dictionary = par.arrivee_bilan.duplicate(true)
	jeune.arrivee.merge({"choix": "jeunes", "texte": "Meunier a joué 34 minutes contre Marcq Métropole XV.", "effet": {"jauge": "supporters", "valeur": 2},
		"detail": [{"joueur": placer("@centre0"), "nom": "Un jeune", "poste": "Centre", "age": 18, "minutes": 34, "club": placer("@club3"), "adversaire": "Marcq Métropole XV", "fait": true}]}, true)
	var retour: Dictionary = centre.duplicate(true)
	retour.arrivee.changement = "installations au niveau 5 (elles étaient au niveau 2), stade à 6 200 places (4 500 à ton départ)"
	for v: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		await taille(v)
		for cas: Array in [[rompu, "bilan-rompu"], [poste, "legende-poste"], [centre, "visite-centre"], [gagner, "promesse-match"], [deux, "promesse-deux"], [perdu, "bilan-domicile"], [jeune, "bilan-jeune"], [retour, "visite-retour"]]:
			var fiche: Control = await controler(cas[0], "%s %d" % [cas[1], v.y])
			if cas[1] in ["promesse-match", "bilan-domicile"]: check(fiche != null and fiche.find_child("ArriveeAdversaire", true, false) != null, "%s %d : l'adversaire montré" % [cas[1], v.y])
			await prendre(cas[1])
	# Joueur parti depuis : le courrier garde son nom, sans lien.
	var parti: Dictionary = par.arrivee_bilan.duplicate(true)
	parti.arrivee.detail = [{"joueur": "parti-1", "nom": "Hugo LE-GOFF", "poste": "Centre", "age": 30, "fait": true}]
	var bloc: Control = await controler(parti, "joueur parti")
	if bloc != null: check(bloc.find_child("ArriveeOuvrir", true, false) == null and bloc.find_children("*", "Label", true, false).any(func(l: Label): return l.text == "Le-Goff"), "joueur parti : nommé, sans lien")

func liens(exemples: Array) -> void:
	await taille(Vector2i(1920, 1080))
	for x: Dictionary in exemples:
		if str(x.type) != "arrivee_promesse": continue
		var bloc: Control = await controler(x, "liens")
		if bloc == null: return
		var boutons := bloc.find_children("ArriveeOuvrir*", "Button", true, false)
		check(boutons.size() == 9, "neuf joueurs cliquables (%d)" % boutons.size())
		if boutons.is_empty(): return
		(boutons[0] as Button).pressed.emit()
		await attendre()
		check(app.route == "Effectif", "clic sur un joueur : sa fiche (" + str(app.route) + ")")
