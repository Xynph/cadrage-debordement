extends SceneTree
## Recette d'une carrière de club dans le vrai jeu (Godot réel + moteur réel, carrière Monde).
## Modes (CD_RECETTE_MODE) :
##  saison   : carrière neuve (ou CD_RECETTE_EXPORT), « Continuer » jusqu'à la fin de la première saison, matchs joués ;
##             audit de chaque arrivée, tour des écrans à intervalles, captures aux jalons, empreinte de l'état.
##  balayage : carrière importée, tour de tous les écrans du menu + clic sur chaque bouton sans danger, aux deux tailles.
##  reprise  : relit l'état du profil (CD_GODOT_DATA_DIR) laissé par un lancement « saison » et compare l'empreinte.
## Sortie : CD_RECETTE_OUT (findings.jsonl, jalons/*.png, empreinte.json). Profil jetable obligatoire (CD_GODOT_DATA_DIR).
const Flow = preload("helpers/contextual_flow.gd")
const Charte = preload("res://ui/charte.gd")
const SECURITE := ["signer", "vendre", "acheter", "licencier", "libérer", "liberer", "résili", "resili", "prêter", "preter", "engager", "recruter", "supprimer", "quitter", "démission", "demission", "continuer", "jouer", "coup d", "lancer", "valider", "confirmer", "accepter", "refuser", "envoyer", "offre", "proposer", "nommer", "renvoyer", "déléguer", "deleguer", "abandonner", "fermer la carrière", "nouvelle carrière", "importer", "exporter", "ouvrir le dossier", "retirer", "annuler", "vider", "effacer", "réinitialiser", "reinitialiser", "sauvegarde", "charger"]
var app: Control
var out := ""
var mode := "saison"
var findings: Dictionary = {}
var checks := 0
var shots := 0
var taille := Vector2i(1280, 720)
var contexte := ""

func _initialize() -> void:
	call_deferred("run")

func note(sev: String, kind: String, route: String, detail: String) -> void:
	var cle := "%s|%s|%s" % [kind, route, detail.left(90)]
	if findings.has(cle):
		findings[cle].n += 1
		return
	findings[cle] = {"sev": sev, "kind": kind, "route": route, "detail": detail.left(300), "ctx": contexte, "taille": "%dx%d" % [taille.x, taille.y], "n": 1}
	print("TROUVE ", JSON.stringify(findings[cle]))

func settle(frames := 6) -> void:
	for frame in frames: await process_frame

func moteur_libre(limite := 240000) -> void:
	var until := Time.get_ticks_msec() + limite
	while app.waiting and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle(4)

func fermer_aide() -> void:
	var coach: Variant = app.get("coach")
	if not is_instance_valid(coach): return
	if coach.has_method("fermer_bulle"): coach.fermer_bulle()
	if coach.get("expanded") == true and coach.has_method("close"): coach.close()

func fermer_fenetres() -> void:
	var fenetres: Array = []
	for parent: Node in [app, root]:
		for enfant in parent.get_children():
			if enfant is Window and enfant != root and (enfant as Window).visible: fenetres.append(enfant)
	for fenetre: Window in fenetres:
		fenetre.hide()
		if fenetre is AcceptDialog and fenetre != app.file_dialog: fenetre.queue_free()

func appliquer_taille(t: Vector2i) -> void:
	taille = t
	root.mode = Window.MODE_WINDOWED
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	root.borderless = true
	root.size = t
	DisplayServer.window_set_size(t)
	await create_timer(0.4).timeout
	await settle(10)

func capture(nom: String) -> void:
	fermer_aide()
	await settle(6)
	await create_timer(0.2).timeout
	var image := root.get_texture().get_image()
	if image == null: return
	var dossier := out.path_join("jalons")
	DirAccess.make_dir_recursive_absolute(dossier)
	image.save_png(dossier.path_join("%s-%d.png" % [nom, taille.x]))
	shots += 1

# ------------------------------------------------------------------------------------------------------------------
# Détecteurs
# ------------------------------------------------------------------------------------------------------------------

func texte_tronque(c: Control) -> bool:
	if c.size.x < 4.0: return false
	if c is Label:
		var l: Label = c
		var texte := l.text.to_upper() if l.uppercase else l.text
		if texte.strip_edges().is_empty(): return false
		if l.autowrap_mode != TextServer.AUTOWRAP_OFF: return l.get_line_count() > l.get_visible_line_count()
		if not l.clip_text and l.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING: return false
		var police: Font = l.get_theme_font("font")
		if police == null: return false
		var style: StyleBox = l.get_theme_stylebox("normal")
		var marge := style.get_minimum_size().x if style != null else 0.0
		return police.get_multiline_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x - marge + 1.0
	if c is Button:
		var b: Button = c
		if b.text.strip_edges().is_empty() or b.autowrap_mode != TextServer.AUTOWRAP_OFF: return false
		if not b.clip_text and b.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING: return false
		var police2: Font = b.get_theme_font("font")
		if police2 == null: return false
		var style2: StyleBox = b.get_theme_stylebox("normal")
		var marge2 := style2.get_minimum_size().x if style2 != null else 0.0
		var icone := 0.0
		if b.icon != null and not b.expand_icon: icone = b.icon.get_width() + b.get_theme_constant("h_separation")
		return police2.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x + icone > b.size.x - marge2 + 1.0
	return false

func texte_de(c: Control) -> String:
	if c is Label: return (c as Label).text
	if c is BaseButton and c is Button: return (c as Button).text
	if c is RichTextLabel: return (c as RichTextLabel).get_parsed_text()
	if c is LineEdit: return (c as LineEdit).text
	return ""

func taille_px(c: Control) -> float:
	var fs := c.get_theme_font_size("font_size")
	if c is RichTextLabel: fs = c.get_theme_font_size("normal_font_size")
	return fs * c.get_global_transform_with_canvas().get_scale().y

func est_or(couleur: Color) -> bool:
	if couleur.a < 0.5: return false
	for ref: Color in [Charte.OR, Charte.OR_VIF]:
		if absf(couleur.r - ref.r) < 0.03 and absf(couleur.g - ref.g) < 0.03 and absf(couleur.b - ref.b) < 0.03: return true
	return false

func ancetre_defile(c: Node) -> bool:
	var p := c.get_parent()
	while p != null and p != root:
		if p is ScrollContainer or (p is Control and (p as Control).clip_contents): return true
		p = p.get_parent()
	return false

## Audit de l'écran affiché ; `etiquette` : route ou fenêtre.
func audit(etiquette: String) -> void:
	checks += 1
	var vue := Rect2(Vector2.ZERO, Vector2(root.size))
	var ors: Array[String] = []
	var longs: Array[String] = []
	var texte_ecran := ""
	for noeud: Node in app.find_children("*", "Control", true, false):
		var c := noeud as Control
		if c == null or not c.is_visible_in_tree(): continue
		var r := c.get_global_rect()
		var texte := texte_de(c).strip_edges()
		var visible_utile := r.size.x > 1.0 and r.size.y > 1.0
		# Fenêtre active (dialogue) : suivie plus bas.
		if texte != "":
			texte_ecran += texte + "\n"
			if texte.to_lower().contains("fictif"): note("haute", "mot-fictif", etiquette, "« %s » (%s)" % [texte.left(100), c.name])
			var px := taille_px(c)
			if visible_utile and px < 10.95 and not (c is LineEdit and texte == ""):
				note("moyenne" if px >= 9.0 else "haute", "texte-petit", etiquette, "%s « %s » %.1f px" % [c.name, texte.left(40), px])
			if visible_utile and (c is Label or c is Button or c is RichTextLabel) and texte_tronque(c) and vue.intersects(r):
				note("moyenne", "texte-coupe", etiquette, "%s « %s » (%dx%d)" % [c.name, texte.left(60), roundi(r.size.x), roundi(r.size.y)])
			if c is Label and texte.split(" ").size() >= 9 and (texte.ends_with(".") or texte.contains(". ")) and not c.is_in_group(&"courrier"):
				longs.append("%s « %s »" % [c.name, texte.left(110)])
		if false and c.tooltip_text.strip_edges() != "" and c.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			note("moyenne", "bulle-survol", etiquette, "%s : « %s »" % [c.name, c.tooltip_text.left(80)])
		if visible_utile and not ancetre_defile(c) and (c is BaseButton or c is Label) and (c.name != "" ):
			var depasse := maxf(maxf(vue.position.x - r.position.x, vue.position.y - r.position.y), maxf(r.end.x - vue.end.x, r.end.y - vue.end.y))
			if depasse > 1.5 and r.size.x < root.size.x * 1.5: note("haute", "hors-ecran", etiquette, "%s %s dépasse de %d px" % [c.name, c.get_class(), roundi(depasse)])
		# Aplats dorés : fond plein, assez grand pour être un aplat.
		if visible_utile and r.size.x >= 20 and r.size.y >= 14:
			for cle in ["normal", "panel", "hover"]:
				if not c.has_theme_stylebox_override(cle): continue
				var box := c.get_theme_stylebox(cle) as StyleBoxFlat
				if box != null and est_or(box.bg_color):
					ors.append("%s%s" % [c.name, "" if cle == "normal" else ":" + cle])
					break
		if c is BaseButton and visible_utile and not (c as BaseButton).disabled and c.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			var b := c as BaseButton
			var vivant := b.pressed.get_connections().size() > 0 or b.toggled.get_connections().size() > 0 or b.button_group != null or b.button_down.get_connections().size() > 0 or b.button_up.get_connections().size() > 0 or b.gui_input.get_connections().size() > 0 or b is OptionButton or b is MenuButton or b is CheckBox or b is LinkButton
			if not vivant: note("haute", "bouton-mort", etiquette, "%s « %s »" % [b.name, texte.left(40)])
	var uniques: Array[String] = []
	for nom in ors:
		if not uniques.has(nom): uniques.append(nom)
	if uniques.size() > 1: note("moyenne", "aplats-dores", etiquette, "%d : %s" % [uniques.size(), ", ".join(uniques)])
	if longs.size() > 0: note("info", "phrases-explicatives?", etiquette, " | ".join(longs.slice(0, 3)))
	if str(app.last_error) != "": note("haute", "erreur-affichee", etiquette, str(app.last_error))
	# Deux notes pour un joueur / chiffres cachés : motif « 12/20 » ou « ? » dans l'écran.
	if etiquette in ["Effectif", "fiche"] and texte_ecran.contains("???"): note("moyenne", "chiffre-cache?", etiquette, "« ??? » affiché")

func aller(route: String) -> bool:
	fermer_fenetres()
	fermer_aide()
	app.management_ui.erase("fiche_joueur")
	app.set_meta("immersive08_full_player", false)
	var avant: String = app.route
	app._navigate(route)
	await settle(8)
	await moteur_libre(60000)
	fermer_aide()
	if app.route != route:
		note("info", "redirige", route, "%s → %s" % [route, app.route])
	return true

func routes_menu() -> Array:
	var liste: Array = []
	for chapitre: Dictionary in app.NAV_CHAPTERS:
		for r: String in chapitre.routes:
			if r != "Match" and not liste.has(r): liste.append(r)
	for extra in ["Presse", "Sélections"]:
		if not liste.has(extra): liste.append(extra)
	var filtre := OS.get_environment("CD_RECETTE_ROUTES")
	if filtre != "": liste = liste.filter(func(r: String): return r in filtre.split(","))
	return liste

func tour(avec_clics: bool, jalon: String) -> void:
	for route: String in routes_menu():
		await aller(route)
		if app.route == "Accueil": continue
		await audit(route)
		if jalon != "": await capture("%s-%s" % [jalon, route.replace(" ", "_")])
		if avec_clics: await balayer(route)

func dangereux(texte: String, nom: String) -> bool:
	var t := (texte + " " + nom).to_lower()
	for mot: String in SECURITE:
		if t.contains(mot): return true
	return false

## Presse chaque bouton sans danger de l'écran, audite le résultat (fenêtre, sous-page), puis revient.
func balayer(route: String) -> void:
	var cibles: Array[Dictionary] = []
	var vus := {}
	for noeud: Node in app.find_children("*", "BaseButton", true, false):
		var b := noeud as BaseButton
		if b == null or not b.is_visible_in_tree() or b.disabled or b.mouse_filter == Control.MOUSE_FILTER_IGNORE: continue
		if b is Button and ((b as Button).text.strip_edges() == "" and b.accessibility_name == "") and b.get_global_rect().size.x < 6: continue
		var texte: String = (b as Button).text if b is Button else ""
		if texte.strip_edges() == "": texte = b.accessibility_name
		if dangereux(texte, str(b.name)): continue
		var cle := "%s|%s" % [b.name, texte]
		if vus.has(cle): continue
		vus[cle] = true
		cibles.append({"chemin": app.get_path_to(b), "texte": texte, "nom": str(b.name)})
	var limite := mini(cibles.size(), 40)
	for i in limite:
		var cible: Dictionary = cibles[i]
		await aller(route)
		var n := app.get_node_or_null(cible.chemin)
		if n == null or not (n is BaseButton) or not (n as BaseButton).is_visible_in_tree(): continue
		var avant_route: String = app.route
		var avant_modele := str(app.model.get("meta", {}).get("calendarToday", ""))
		contexte = "clic « %s » (%s)" % [str(cible.texte).left(30), cible.nom]
		(n as BaseButton).pressed.emit()
		await settle(8)
		await moteur_libre(60000)
		fermer_aide()
		var apres := str(app.model.get("meta", {}).get("calendarToday", ""))
		if str(app.last_error) != "": note("haute", "erreur-apres-clic", route, "%s → %s" % [cible.texte, str(app.last_error).left(120)])
		var ouvert := false
		for enfant in app.get_children():
			if enfant is Window and (enfant as Window).visible: ouvert = true
		await audit(route + "→" + cible.nom)
		fermer_fenetres()
		contexte = ""

func texte_ecran() -> String:
	var s := ""
	for noeud: Node in app.find_children("*", "Label", true, false):
		var l := noeud as Label
		if l != null and l.is_visible_in_tree(): s += l.text + "\n"
	return s

# ------------------------------------------------------------------------------------------------------------------
# Saison
# ------------------------------------------------------------------------------------------------------------------

func commande(id: String, payload: Dictionary = {}) -> bool:
	if not app._command(id, payload):
		note("haute", "commande-refusee", id, "commande non acceptée")
		return false
	await moteur_libre()
	if not app.bridge.last_response_ok: note("haute", "moteur-erreur", id, app.last_error)
	return app.bridge.last_response_ok

func faux_check(ok: bool, message: String) -> void:
	if not ok: note("haute", "flux", app.route, message)

func empreinte() -> Dictionary:
	var m: Dictionary = app.model
	var meta: Dictionary = m.get("meta", {})
	var club: Dictionary = m.get("club", {}) if m.get("club") is Dictionary else {}
	var plan: Variant = m.get("finance", m.get("finances", {}))
	return {"date": str(meta.get("calendarToday", "")), "saison": str(meta.get("season", "")), "phase": str(meta.get("phase", "")),
		"club": str(club.get("name", "")), "id": str(club.get("id", "")), "route": app.route, "joueurs": (m.get("roster", []) as Array).size() if m.get("roster") is Array else -1,
		"finance": JSON.stringify(plan).sha256_text().left(12), "lineup": JSON.stringify(m.get("selection", {}).get("lineup", m.get("lineup", []))).sha256_text().left(12)}

func ecrire(nom: String, contenu: String) -> void:
	var f := FileAccess.open(out.path_join(nom), FileAccess.WRITE)
	if f != null: f.store_string(contenu)

func rapport() -> void:
	var lignes: Array[String] = []
	for cle in findings: lignes.append(JSON.stringify(findings[cle]))
	ecrire("findings.jsonl", "\n".join(lignes))
	print("RECETTE_FIN ", JSON.stringify({"mode": mode, "audits": checks, "captures": shots, "trouvailles": findings.size()}))

func jouer_saison() -> void:
	var export_path := OS.get_environment("CD_RECETTE_EXPORT")
	var club := int(OS.get_environment("CD_RECETTE_CLUB")) if OS.get_environment("CD_RECETTE_CLUB").is_valid_int() else 102
	if export_path != "":
		var texte := FileAccess.get_file_as_string(export_path)
		if texte == "": note("haute", "flux", "import", "export illisible"); return
		await commande("import", {"text": texte})
	else:
		await commande("new_career", {"mode": "world-champ", "club": club, "start": "premiers-clubs"})
	await Flow.settle_club_meetings(app, self, faux_check)
	fermer_aide()
	await aller("Bureau")
	var nouvelle_saison_vue := false
	var matchs := 0
	var dernier_jalon := ""
	var clics := 0
	var deja_vus := {}
	var immobile := 0
	var dernier_date := ""
	var maxclics := int(OS.get_environment("CD_RECETTE_CLICS")) if OS.get_environment("CD_RECETTE_CLICS").is_valid_int() else 700
	while clics < maxclics:
		clics += 1
		await Flow.settle_club_meetings(app, self, faux_check)
		if Flow.friendly_day(app.model):
			await Flow.pass_friendly(app, self, faux_check)
			await Flow.settle_club_meetings(app, self, faux_check)
		var meta: Dictionary = app.model.get("meta", {})
		var cadence: Dictionary = meta.get("calendarCadence", {})
		var date := str(meta.get("calendarToday", ""))
		contexte = "jour %s phase %s" % [date, str(meta.get("phase", ""))]
		if cadence.get("matchReady", false):
			matchs += 1
			if matchs in [1, 3, 8, 14, 20]:
				for t: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
					await appliquer_taille(t)
					await aller("Préparation")
					await audit("Préparation@jour-de-match")
					await capture("match%02d-preparation" % matchs)
				await appliquer_taille(Vector2i(1280, 720))
			var ok := await Flow.play_to_result(app, self, faux_check)
			if not ok: note("haute", "flux", "match", "match du %s non joué jusqu'au résultat" % date)
			await Flow.settle_club_meetings(app, self, faux_check)
			await settle(4)
			await audit("Après-match@" + str(app.route))
			if matchs in [1, 8, 20]: await capture("match%02d-apres" % matchs)
			await aller("Bureau")
		# Tour complet des écrans à jalons (début, tiers, mi-saison, fin).
		var jalon := ""
		if clics == 3: jalon = "debut"
		elif matchs in [4, 10, 18, 24] and not deja_vus.has("m%d" % matchs): jalon = "m%d" % matchs; deja_vus[jalon] = true
		if str(meta.get("phase", "")) == "ended" and not deja_vus.has("fin"): jalon = "fin"; deja_vus["fin"] = true
		if jalon != "":
			dernier_jalon = jalon
			for t: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
				await appliquer_taille(t)
				await tour(false, jalon)
			await appliquer_taille(Vector2i(1280, 720))
			await aller("Bureau")
			if jalon == "m10": ecrire("empreinte.json", JSON.stringify(empreinte()))
		# Arrivée ordinaire : audit de l'écran où Continuer a déposé.
		await audit("Arrivée@" + str(app.route))
		meta = app.model.get("meta", {})
		cadence = meta.get("calendarCadence", {})
		if str(meta.get("phase", "")) == "ended" and meta.get("canAdvanceSeason", false):
			nouvelle_saison_vue = true
			break
		if not cadence.get("canAdvance", false) and not cadence.get("matchReady", false):
			note("haute", "flux", "Continuer", "calendrier bloqué le %s (canAdvance faux, pas de match)" % date)
			break
		if cadence.get("matchReady", false): continue
		var bouton := app.find_child("ImmersiveContinue", true, false) as Button
		if bouton == null or bouton.disabled:
			note("haute", "bouton-mort", "Continuer", "bouton Continuer absent ou grisé le %s (%s)" % [date, app.route])
			break
		var etiquette_c := bouton.find_child("ContinueLabel", true, false) as Label
		print("CLIC ", clics, " ", date, " ", app.route, " [", etiquette_c.text if etiquette_c != null else "?", "] ", app.continue_name())
		if date == dernier_date:
			immobile += 1
		else:
			immobile = 0
			dernier_date = date
		if immobile >= 2 and (etiquette_c != null and etiquette_c.text.begins_with("ACTION")):
			var d2 := app.find_child("InboxClubMailDelegate", true, false) as BaseButton
			if d2 != null and d2.is_visible_in_tree(): d2.pressed.emit()
			await settle(6)
			await moteur_libre()
		if immobile >= 4:
			var delegue := app.find_child("InboxClubMailDelegate", true, false) as BaseButton
			print("IMMOBILE ", immobile, " ", date, " ", app.route, " delegue=", delegue != null, " nom=", app.continue_name())
			if immobile == 4: note("haute", "flux", "Continuer", "bloqué le %s sur %s (bouton « %s », arrêt « %s »)" % [date, app.route, etiquette_c.text if etiquette_c != null else "?", app.continue_name()])
			var candidats: Array[BaseButton] = []
			for nb: Node in app.find_children("*", "BaseButton", true, false):
				var bb := nb as BaseButton
				if bb != null and bb.is_visible_in_tree() and not bb.disabled and not str(bb.name).begins_with("Nav_") and not str(bb.name).begins_with("Immersive") and not str(bb.name).begins_with("Gabi") and not str(bb.name).begins_with("Navigation"): candidats.append(bb)
			if immobile == 4:
				await capture("bloque-" + date)
				var noms: Array[String] = []
				for bb: BaseButton in candidats: noms.append("%s«%s»" % [bb.name, (bb as Button).text.left(30) if bb is Button else ""])
				print("BLOQUE_BOUTONS ", ", ".join(noms).left(1500))
			if delegue != null and delegue.is_visible_in_tree(): delegue.pressed.emit()
			elif immobile >= 5 and candidats.size() > 0:
				var cible_b: BaseButton = candidats[(immobile - 5) % candidats.size()]
				print("ESSAI_BOUTON ", cible_b.name)
				cible_b.pressed.emit()
			elif immobile >= 40: break
			await settle(6)
			await moteur_libre()
		app.primary_action()
		await moteur_libre()
		if is_instance_valid(app.continue_progress): app.continue_progress.dismiss()
		await settle(3)
		var date_apres := str(app.model.get("meta", {}).get("calendarToday", ""))
		if date_apres < date: note("haute", "flux", "Continuer", "le calendrier recule %s → %s" % [date, date_apres])
	contexte = "fin de saison"
	ecrire("empreinte-fin.json", JSON.stringify(empreinte()))
	print("SAISON ", JSON.stringify({"clics": clics, "matchs": matchs, "fin": nouvelle_saison_vue, "empreinte": empreinte()}))
	if nouvelle_saison_vue:
		for t: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
			await appliquer_taille(t)
			await tour(false, "fin")
		await appliquer_taille(Vector2i(1280, 720))
		await aller("Bureau")
		# Saison suivante comme le joueur : passe à la saison 2, puis tour rapide.
		var avant := empreinte()
		if await commande("next_season", {"confirmed": true}):
			await Flow.settle_club_meetings(app, self, faux_check)
			var apres := empreinte()
			if apres.saison == avant.saison: note("haute", "flux", "Saison suivante", "la saison ne change pas (%s)" % apres.saison)
			await tour(false, "saison2")
	await appliquer_taille(Vector2i(1280, 720))

func run() -> void:
	out = OS.get_environment("CD_RECETTE_OUT")
	mode = OS.get_environment("CD_RECETTE_MODE") if OS.get_environment("CD_RECETTE_MODE") != "" else "saison"
	if OS.get_environment("CD_GODOT_DATA_DIR").is_empty() or out == "":
		printerr("CD_GODOT_DATA_DIR et CD_RECETTE_OUT obligatoires")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	var until := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await appliquer_taille(Vector2i(1280, 720))
	match mode:
		"saison": await jouer_saison()
		"balayage":
			var texte := FileAccess.get_file_as_string(OS.get_environment("CD_RECETTE_EXPORT"))
			await commande("import", {"text": texte})
			await Flow.settle_club_meetings(app, self, faux_check)
			var tailles_env := OS.get_environment("CD_RECETTE_TAILLES")
			var tailles: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080)]
			if tailles_env != "":
				tailles = []
				for part: String in tailles_env.split(","): tailles.append(Vector2i(int(part.split("x")[0]), int(part.split("x")[1])))
			for t: Vector2i in tailles:
				await appliquer_taille(t)
				await tour(true, OS.get_environment("CD_RECETTE_JALON"))
		"reprise":
			var attendu: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("CD_RECETTE_ATTENDU")))
			var vu := empreinte()
			print("REPRISE vu=", JSON.stringify(vu), " attendu=", JSON.stringify(attendu))
			for cle in ["date", "saison", "phase", "club", "id", "joueurs", "finance", "lineup"]:
				if str(vu.get(cle)) != str(attendu.get(cle)): note("haute", "reprise-incoherente", cle, "après rechargement %s ≠ %s" % [str(vu.get(cle)), str(attendu.get(cle))])
			await tour(false, "reprise")
	rapport()
	app.closing = true
	app.bridge.stop()
	quit(0)
