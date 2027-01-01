extends SceneTree
## Captures de la fin de saison (page 1) et de « Mes carrières » de l'Accueil (scripts/captures-saison.cjs). Le récap part des
## données de tests/godot-recap-saison.gd, avec le club, le classement et les joueurs (visages) de la vraie carrière ouverte.
## Signale aussi les textes sous 12 px réels, coupés, hors écran ou l'un sur l'autre.
const Flow = preload("../tests/helpers/contextual_flow.gd")
const Donnees = preload("../tests/godot-recap-saison.gd")
const Vue = preload("res://ui/contextual/recap_saison_view.gd")
const TAILLES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080)]
var app: Control
var sortie := OS.get_environment("CD_SAISON_OUTPUT")
var parties := OS.get_environment("CD_SAISON_PARTIES").split(",", false)
var prises := 0

## Ce que la vue du récap attend de son directeur.
class Directeur extends Node:
	var app: Control
	func passage_en_cours() -> bool: return false
	func nouvelle_saison() -> void: pass

func _initialize() -> void: call_deferred("run")

func dire(ok: bool, message: String) -> void:
	if not ok: print("SAISON-ALERTE : ", message)

func settle(n := 10) -> void:
	for i in n: await process_frame

func attendre(limite_ms := 300000) -> void:
	var fin := Time.get_ticks_msec() + limite_ms
	var calme := 0
	while calme < 6 and Time.get_ticks_msec() < fin:
		calme = 0 if app.waiting or app.model.is_empty() else calme + 1
		await process_frame
	app.timer.stop()
	await settle(6)

func noeud(nom: String) -> Control:
	for n: Node in app.find_children(nom, "", true, false):
		if n is Control and (n as Control).is_visible_in_tree(): return n
	return null

func appuyer(nom: String) -> bool:
	var b := noeud(nom) as BaseButton
	dire(b != null and not b.disabled, "bouton absent ou fermé " + nom)
	if b == null or b.disabled: return false
	b.pressed.emit()
	await settle()
	await attendre()
	return true

func gabi() -> void:
	if not is_instance_valid(app.coach): return
	app.coach.close()
	if app.coach.get("profile") != null: load("res://guide/gabi_premiers_pas.gd").masquer(app.coach.profile)
	var guidage := app.get_node_or_null("GabiGuidage")
	if guidage != null and guidage.has_method("lever_spot"): guidage.lever_spot()

func tailler(t: Vector2i) -> void:
	if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(t)
	root.size = t
	await settle(12)

func controler(nom: String, racine: Node) -> void:
	var cadre := Rect2(Vector2.ZERO, Vector2(root.size)).grow(1.0)
	var textes: Array = []
	for n: Node in racine.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or not (c is Label or c is Button): continue
		var texte := str(c.get("text")).strip_edges()
		if texte.is_empty(): continue
		var qui := "[%s %s] « %s »" % [nom, root.size, texte.left(40)]
		dire(c.get_theme_font_size("font_size") >= 12, "petit " + qui)
		dire(cadre.encloses(c.get_global_rect()), "hors écran %s %s" % [qui, c.get_global_rect()])
		if not c is Label: continue
		var l := c as Label
		dire(not texte.ends_with("…"), "abrégé " + qui)
		if l.autowrap_mode == TextServer.AUTOWRAP_OFF:
			var vu := l.text.to_upper() if l.uppercase else l.text
			var w := l.get_theme_font("font").get_string_size(vu, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
			dire(w <= l.size.x + 1.5, "coupé " + qui)
			# Hauteur d'encre (les polices d'affiche ont de grandes marges vides).
			var r := l.get_global_rect()
			var x := r.position.x + (0.0 if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT else (r.size.x - w) * (0.5 if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER else 1.0))
			textes.append([Rect2(x, r.position.y + r.size.y * .3, w, r.size.y * .45), qui])
	for i in textes.size():
		for j in range(i + 1, textes.size()):
			dire(not (textes[i][0] as Rect2).intersects(textes[j][0]), "superposés %s et %s" % [textes[i][1], textes[j][1]])

func prendre(nom: String, racine: Node) -> void:
	gabi()
	await settle(14)
	controler(nom, racine)
	if DisplayServer.get_name() == "headless": return
	for passe in 2: RenderingServer.force_draw(false)
	if root.get_texture().get_image().save_jpg(sortie.path_join("%s-%d.jpg" % [nom, root.size.y]), .92) == OK: prises += 1

func veut(partie: String) -> bool: return parties.is_empty() or partie in parties

func run() -> void:
	DirAccess.make_dir_recursive_absolute(sortie)
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	if is_instance_valid(app.coach): app.coach.speech.set_muted(true)
	await attendre()
	if DisplayServer.get_name() != "headless": RenderingServer.render_loop_enabled = false
	if veut("carrieres"): await carrieres("zero")
	await carriere(102)
	if veut("soiree"): await soirees()
	if veut("carrieres"): await plusieurs()
	print("SAISON : ", prises, " captures")
	app.closing = true
	app.bridge.stop()
	quit(0)

func carriere(club: int) -> void:
	await Flow.command_wait(app, self, dire, "new_career", {"mode": "world-champ", "club": club, "start": "premiers-clubs"})
	await attendre()
	await Flow.settle_club_meetings(app, self, dire)
	gabi()

# --- Mes carrières ---

func carrieres(nom: String) -> void:
	for t: Vector2i in TAILLES:
		await tailler(t)
		app._navigate("Accueil")
		await settle()
		load("res://ui/immersive08/accueil_pages.gd").ouvrir(app, "carrieres")
		await settle()
		await attendre()
		await prendre("carrieres-" + nom, app.root_content)

func plusieurs() -> void:
	await carrieres("une")
	# Nouvelle carrière depuis la page : la création s'ouvre, l'ancienne est rangée et prend la grande place.
	await appuyer("CareerSlotsNew")
	dire(app.route == "Création", "Nouvelle carrière mène à la création (écran %s)" % app.route)
	await carrieres("rangee")
	var club := noeud("CareerSlotsClub_*")
	dire(club != null, "Mes carrières propose des clubs")
	if club != null:
		var id := int(str(club.name).trim_prefix("CareerSlotsClub_"))
		await appuyer(club.name)
		dire(app.route == "Création" and int(app.management_ui.get("creation_selection", -1)) == id, "Un club proposé mène à la création, club choisi (%s)" % app.route)
	await carriere(12)
	app._navigate("Accueil")
	await settle()
	load("res://ui/immersive08/accueil_pages.gd").ouvrir(app, "carrieres")
	await attendre()
	await appuyer("CareerSlotsNew")
	await carriere(33)
	await carrieres("plusieurs")
	var ligne := noeud("CareerSlotsRemove_*")
	if ligne != null:
		await appuyer(ligne.name)
		dire(noeud("CareerSlotsConfirm") != null, "Suppression : confirmation demandée")
		await prendre("carrieres-supprimer", app.root_content)
	await appuyer("CareerSlotsResume")
	dire(app.route == "Réception", "Reprendre ouvre la carrière (écran %s)" % app.route)

# --- Soirée ---

## Données de la suite, habillées des vrais clubs et des vrais joueurs de la carrière ouverte.
func habiller(r: Dictionary) -> Dictionary:
	r.club = app.model.club
	var ligue: Array = []
	for l: Variant in app.model.get("leagues", []):
		if l is Dictionary and l.get("id") == app.model.meta.get("leagueId"): ligue = (l.get("rows", []) as Array).map(func(x: Dictionary) -> Variant: return x.get("club", x))
	ligue = ligue.filter(func(c: Variant) -> bool: return c is Dictionary and c.get("id") != app.model.club.id)
	var k := 0
	for s: Dictionary in r.standings:
		if s.mine: s.club = app.model.club
		elif k < ligue.size():
			s.club = ligue[k]
			k += 1
	for j: Variant in r.soiree.departs + r.soiree.arrivees:
		for cle: String in ["vers", "de"]:
			if j is Dictionary and j.has(cle) and not ligue.is_empty(): j[cle] = str(ligue[hash(str(j.id)) % ligue.size()].get("name", ""))
	if r.highlight is Dictionary and not ligue.is_empty(): r.highlight.opponent = ligue[0]
	var effectif: Array = app.model.get("squad", [])
	var n := 0
	for liste: Array in [[r.players.get("seasonPlayer"), r.soiree.get("revelation")], r.soiree.departs, r.soiree.arrivees]:
		for j: Variant in liste:
			if not j is Dictionary or n >= effectif.size(): continue
			var vrai: Dictionary = effectif[n * 3 % effectif.size()]
			n += 1
			for cle: String in ["id", "name", "portraitIndex", "portrait", "country", "origin", "photoPath"]:
				if vrai.has(cle): j[cle] = vrai[cle]
	return r

func soirees() -> void:
	var source := Donnees.new()
	var champion: Dictionary = source.reussie()
	var relegue: Dictionary = source.ratee()
	var milieu: Dictionary = source.reussie()
	var montee: Dictionary = source.reussie()
	source.free()
	milieu.verdict = {"code": "maintained", "word": "MAINTENU", "regularRank": 8}
	milieu.trophies = []
	for s: Dictionary in milieu.standings: s.mine = false
	milieu.standings[7].mine = true
	milieu.record.merge({"won": 11, "drawn": 2, "lost": 13, "points": 53, "diff": -90}, true)
	milieu.soiree.arrivees = []
	milieu.board.objectives = [{"type":"rank", "label":"Rang", "target":6, "achieved":8, "status":"missed"}, {"type":"wins", "label":"Victoires", "target":10, "achieved":11, "status":"met"},
		{"type":"points", "label":"Points", "target":50, "achieved":53, "status":"met"}, {"type":"cash", "label":"Trésorerie", "target":500000, "achieved":612000, "status":"met"}]
	milieu.highlight = {"label":"Journée 9", "reason":"Plus large victoire", "opponent":{}, "home":true, "neutral":false, "score":[38, 9], "won":true, "venue":""}
	montee.verdict = {"code": "promoted", "word": "PROMU", "regularRank": 1}
	montee.trophies = []
	for s: Dictionary in montee.standings: s.mine = false
	montee.standings[0].mine = true
	# Saison maigre : ni révélation, ni départ, ni arrivée, ni « Ce qui t'attend ».
	var maigre: Dictionary = milieu.duplicate(true)
	maigre.soiree = {"revelation": null, "departs": [], "arrivees": [], "prochaine": milieu.soiree.prochaine}
	maigre.verdict = {"code": "eliminated", "word": "NON QUALIFIÉ", "regularRank": 8}
	for cas: Array in [["champion", champion], ["milieu", milieu], ["relegue", relegue], ["montee", montee], ["maigre", maigre]]:
		var directeur := Directeur.new()
		directeur.app = app
		root.add_child(directeur)
		var vue: Control = Vue.new()
		vue.director = directeur
		vue.z_index = 200
		root.add_child(vue)
		vue.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var modele: Dictionary = app.model.duplicate()
		modele["seasonRecap"] = habiller((cas[1] as Dictionary).duplicate(true))
		vue.update_frame(modele)
		for t: Vector2i in TAILLES:
			await tailler(t)
			await prendre("soiree-" + str(cas[0]), vue)
		root.remove_child(vue)
		vue.free()
		directeur.free()
