extends SceneTree
## Solutions à la blessure sous la carte du blessé (courrier du médecin). Voir godot-blessure-solutions.cjs.
const ClubMail = preload("res://ui/club_mail.gd")
const Fam = preload("res://ui/familiarite_poste.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Etat = preload("res://ui/management_state.gd")
const TAILLES := [Vector2i(1280, 720), Vector2i(2560, 1440), Vector2i(1920, 1080)]
var app: Control
var checks := 0
var failures: Array[String] = []
var captures := OS.get_environment("CD_BLESSURE_CAPTURES")
var mail := {}
var blesse := {}

func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures.append(message)
		printerr("FAIL: ", message)
	return ok
func settle(frames := 12) -> void:
	for frame in frames: await process_frame
func wait_worker() -> void:
	var until := Time.get_ticks_msec() + 90000
	while (app.waiting or app.model.is_empty()) and Time.get_ticks_msec() < until: await process_frame
	app.timer.stop()
	await settle(16)
func found(id: String) -> Control:
	return app.root_content.find_child(id, true, false) as Control if is_instance_valid(app.root_content) else null

func lettre() -> void:
	app._reset_reception(str(mail.id))
	app._navigate("Réception", false)
	await settle(30)

func redessiner() -> void:
	app._render(false)
	await settle(30)

func lignes(prefixe: String) -> Array:
	var bloc := found("BlessureSolutions")
	if bloc == null: return []
	return bloc.find_children(prefixe + "*", "Button", true, false).map(func(n: Node): return str(n.get_meta("player_id", "")))

## Attendu, recalculé ici : aisance au poste d'abord, puis la lettre de niveau affichée.
func attendus(source: Array, seuil: int) -> Array:
	var numero := int(blesse.get("primaryPosition", 10))
	var choisis := source.filter(func(p: Dictionary): return str(p.id) != str(blesse.id) and Etat.indisponibilite(p).is_empty() and Fam.niveau(p, numero) >= seuil)
	var cle := func(p: Dictionary) -> int:
		var l: Dictionary = Notation.lettre_niveau(app.model, p, true)
		return Fam.niveau(p, numero) * 1000 + int(l.get("bas", -1)) + int(l.get("haut", -1))
	choisis.sort_custom(func(a: Dictionary, b: Dictionary): return cle.call(a) > cle.call(b) if cle.call(a) != cle.call(b) else str(a.name) < str(b.name))
	return choisis.slice(0, 3).map(func(p: Dictionary): return str(p.id))

## Tout le bloc tient dans la colonne de lecture, textes d'au moins 11 px, aucun aplat doré.
func tient(taille: Vector2i) -> void:
	var bloc := found("BlessureSolutions")
	var scroll := found("InboxReadingScroll")
	if not check(bloc != null and scroll != null, "bloc présent à %d" % taille.x): return
	var zone := scroll.get_global_rect()
	for n: Node in bloc.find_children("*", "Control", true, false):
		var c := n as Control
		var r := c.get_global_rect()
		if not (r.position.x >= zone.position.x - 1 and r.end.x <= zone.end.x + 1): check(false, "%s dépasse en largeur à %d (%s, %s)" % [c.name, taille.x, str(r), str(zone)])
		if c is Label and c.get_theme_font_size("font_size") < 11: check(false, "texte trop petit à %d : %s" % [taille.x, (c as Label).text])
	var recruter := found("BlessureRecruter")
	var joker := found("BlessureJoker")
	if recruter != null and joker != null: check(joker.get_global_rect().position.x >= recruter.get_global_rect().end.x + 1, "boutons sans chevauchement à %d (%s, %s)" % [taille.x, str(recruter.get_global_rect()), str(joker.get_global_rect())])
	check(recruter != null and recruter.get_global_rect().end.y <= zone.end.y + 1, "boutons visibles sans défiler à %d (%s, %s)" % [taille.x, str(recruter.get_global_rect() if recruter != null else Rect2()), str(zone)])

func run() -> void:
	root.size = Vector2i(1920, 1080)
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(root.size)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	await wait_worker()
	for m: Dictionary in ClubMail.mails(app.model):
		if str(m.get("type", "")) == "blessure": mail = m
	if not check(not mail.is_empty(), "courrier de blessure"): return finir()
	for p: Dictionary in app.model.get("squad", []):
		if str(p.id) == str(mail.joueur): blesse = p
	await lettre()
	if not check(found("BlessureSolutions") != null, "solutions sous la lettre de blessure"): return finir()
	var bloc := found("BlessureSolutions")
	check(bloc.get_global_rect().position.y < found("InboxMessageText").get_global_rect().position.y, "les solutions passent avant le texte du médecin")
	var doublures := attendus(app.model.squad, 1)
	check(not doublures.is_empty() and lignes("BlessureDoublure_") == doublures, "doublures classées par aisance puis note : %s / %s" % [str(lignes("BlessureDoublure_")), str(doublures)])
	var espoirs := attendus(app.model.decisions.development.academy, 3)
	check(not espoirs.is_empty() and lignes("BlessureEspoir_") == espoirs, "espoirs du centre au poste : %s / %s" % [str(lignes("BlessureEspoir_")), str(espoirs)])
	check(found("BlessureJoker") != null, "joker médical ouvert : bouton")
	for taille: Vector2i in TAILLES:
		root.size = taille
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
		await settle(6)
		await redessiner()
		tient(taille)
		if not captures.is_empty() and DisplayServer.get_name() != "headless":
			check(root.get_texture().get_image().save_png(captures.path_join("blessure-%d.png" % taille.x)) == OK, "capture")

	# Suspendu ou en sélection : jamais proposé, dans l'effectif comme au centre (règle de l'Effectif).
	for cas: Array in [["BlessureDoublure_", app.model.squad, 1], ["BlessureEspoir_", app.model.decisions.development.academy, 3]]:
		for motif: String in ["suspendu", "selection"]:
			var vise := str(lignes(cas[0])[0])
			var joueur := {}
			for p: Dictionary in cas[1]:
				if str(p.id) == vise: joueur = p
			var avant := joueur.duplicate(true)
			if motif == "suspendu": joueur.suspension = 3
			else:
				var faits: Dictionary = joueur.get("playerFacts", {}).duplicate()
				faits.onInternationalDuty = true
				joueur.playerFacts = faits
			await redessiner()
			check(not lignes(cas[0]).is_empty() and not vise in lignes(cas[0]), "%s %s : pas proposé (%s)" % [str(joueur.name), motif, cas[0]])
			joueur.clear()
			joueur.merge(avant)
	await redessiner()

	# Joueurs libres fermés : bouton grisé avec la date de réouverture.
	var mutations: Dictionary = app.model.get("mutations", {}).duplicate(true)
	app.model.mutations = {"available": true, "freeAgents": {"open": false, "reopens": "2027-05-01"}}
	await redessiner()
	var recruter := found("BlessureRecruter") as Button
	check(recruter != null and recruter.disabled and str(recruter.text).contains("1 MAI"), "fermé : grisé, daté (%s)" % (recruter.text if recruter != null else "absent"))
	if not captures.is_empty() and DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png(captures.path_join("blessure-ferme-1920.png"))
	app.model.mutations = mutations

	# Sans joker médical : pas de bouton.
	var joker: Dictionary = app.model.clubLife.jokerMedical
	app.model.clubLife.erase("jokerMedical")
	await redessiner()
	check(found("BlessureSolutions") != null and found("BlessureJoker") == null, "sans joker : pas de bouton")
	app.model.clubLife.jokerMedical = joker

	# « Recruter » ouvre le Recrutement filtré sur le poste.
	app.management_ui.market["poste_groupe"] = "avants"
	await redessiner()
	recruter = found("BlessureRecruter") as Button
	if check(recruter != null and not recruter.disabled and str(recruter.text).begins_with("RECRUTER UN OUVREUR"), "recruter ouvert"):
		recruter.pressed.emit()
		await settle(30)
		check(app.route == "Recrutement" and str(app.management_ui.market.get("position")) == str(blesse.pos) and str(app.management_ui.market.get("poste_groupe", "")).is_empty(), "recrutement filtré sur %s (%s)" % [str(blesse.pos), str(app.management_ui.market.get("position"))])

	# Le joker ouvre son onglet sur le blessé.
	await lettre()
	var bouton := found("BlessureJoker") as Button
	if check(bouton != null, "bouton joker"):
		bouton.pressed.emit()
		await settle(30)
		check(app.route == "Recrutement" and found("JokerTable") != null, "onglet Joker médical")

	# Une doublure cliquée ouvre sa fiche.
	await lettre()
	var ligne := found("BlessureSolutions").find_children("BlessureDoublure_*", "Button", true, false)
	if check(not ligne.is_empty(), "ligne cliquable"):
		(ligne[0] as Button).pressed.emit()
		await settle(30)
		check(app.route != "Réception", "la ligne ouvre la fiche (%s)" % app.route)

	# Blessé guéri : la vieille lettre ne propose plus rien.
	blesse.injury = 0
	await lettre()
	check(found("BlessureSolutions") == null, "guéri : plus de bloc")
	finir()

func finir() -> void:
	print("BLESSURE_SOLUTIONS %d controles, %d echec(s)" % [checks, failures.size()])
	app.closing = true
	app.bridge.stop()
	quit(0 if failures.is_empty() else 1)
