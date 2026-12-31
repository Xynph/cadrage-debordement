extends SceneTree
## ESQUISSE JETABLE (étape 1 des attributs, 31/12/2026) : la vraie fiche du staff et la vraie « Ta fiche », avec la proposition posée
## par-dessus. Aucun fichier du jeu modifié ; valeurs calculées par scripts/esquisse-attributs.cjs. Captures : CD_ATTRIBUTS_CAPTURES.
const Flow = preload("helpers/contextual_flow.gd")
const Entry = preload("res://ui/entry_screens.gd")
const I = preload("res://ui/immersive08/creation_identite.gd")
const P = preload("res://ui/immersive08/creation_passe.gd")
const Visage = preload("res://ui/visage_manager.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Fiche = preload("res://ui/immersive08/player_canvas.gd")
const StaffFiche = preload("res://ui/immersive08/staff_fiche.gd")
const GROUPES := {"terrain": "Terrain", "mental": "Mental", "oeil": "Œil et réseau", "specialite": "Spécialités"}
const PLUS := {
	"attaque": ["Lancements et jeu de ligne : le groupe y progresse %s", 1], "defense": ["Plaquage et placement : le groupe y progresse %s", 1],
	"conquete": ["Mêlée et touche : tes avants y progressent %s", 1], "pied": ["Jeu au pied : tes botteurs y progressent %s", 1],
	"technique": ["Mains : tes jeunes progressent %s", 1], "physique": ["Force et vitesse : le groupe y progresse %s", 1],
	"motivation": ["Portera %s la causerie si tu lui laisses le match", 0], "niveau": ["Se trompe %s en jugeant tes joueurs", -1],
	"tactique": ["Lit %s juste le plan de l’adversaire", 0], "jeunes": ["Tes jeunes du centre y gagnent %s", 0],
	"soins": ["Tes blessés soignés %s vite", 0], "analyse": ["Dossier de l’adversaire %s fiable", 0], "potentiel": ["Se trompe %s sur l’avenir d’un joueur", -1],
	"discipline": ["Oublie %s de détails dans la semaine", -1], "gestion": ["Tes jeunes apprennent %s avec lui", 0], "nego": ["Estime %s juste les prix", 0],
	"adaptation": ["À l’aise %s vite dans un nouveau club", 0], "jugeStaff": ["Se trompe %s sur les candidats", -1]}
const FORTS := {"attaque": "les séances d’attaque font un peu plus progresser", "defense": "les séances de défense font un peu plus progresser",
	"conquete": "mêlée et touche progressent un peu plus vite", "pied": "tes botteurs progressent un peu plus vite", "technique": "passes et mains progressent un peu plus vite",
	"physique": "force et vitesse progressent un peu plus vite", "tactique": "ton staff lit plus juste le plan adverse", "jeunes": "tes jeunes progressent un peu plus vite",
	"determination": "une défaite pèse un peu moins sur le groupe", "discipline": "exiger lasse moins tes joueurs", "adaptation": "un nouveau joueur te fait confiance plus tôt",
	"motivation": "tes causeries portent un peu plus", "gestion": "tes entretiens passent mieux", "niveau": "premier rapport plus précis", "potentiel": "tu te trompes moins sur l’avenir d’un joueur",
	"jugeStaff": "tu lis mieux les candidats du staff", "nego": "les agents te demandent un peu moins"}
var app: Control
var failures: Array[String] = []
var dossier := OS.get_environment("CD_ATTRIBUTS_CAPTURES")

func _initialize() -> void: call_deferred("run")
func pause(n := 10) -> void:
	for i in n: await process_frame
func moteur() -> void:
	var fin := Time.get_ticks_msec() + 240000
	await process_frame
	while (app.waiting or not app.queued_action.is_empty()) and Time.get_ticks_msec() < fin: await process_frame
	app.timer.stop()
	await pause()

func calculer(donnees: Dictionary) -> Dictionary:
	var f := OS.get_environment("CD_GODOT_DATA_DIR").path_join("esquisse.json")
	var w := FileAccess.open(f, FileAccess.WRITE)
	w.store_string(JSON.stringify(donnees)); w.close()
	var sortie: Array = []
	OS.execute(OS.get_environment("CD_NODE_EXECUTABLE"), [OS.get_environment("CD_ESQUISSE"), "calcul", f], sortie, true)
	for l: String in str(sortie[0]).split("\n"):
		if l.begins_with("ATTRIBUTS "): return JSON.parse_string(l.trim_prefix("ATTRIBUTS "))
	failures.append("calcul : " + str(sortie[0]).left(600))
	return {}

func shot(nom: String, taille: Vector2i) -> void:
	await pause(10)
	entier(app, nom)
	if dossier.is_empty() or DisplayServer.get_name() == "headless": return
	DirAccess.make_dir_recursive_absolute(dossier)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dossier.path_join("%s-%d.png" % [nom, taille.y]))

## Textes de la proposition : entiers, dans leur carte, au moins 12 px.
func entier(ou: Node, contexte: String) -> void:
	for carte: Control in ou.find_children("Esquisse*", "Control", true, false):
		if carte.name == "EsquisseBarre": continue
		var zone := carte.get_global_rect().grow(1)
		for l: Label in carte.find_children("*", "Label", true, false):
			if not l.is_visible_in_tree() or l.text.is_empty(): continue
			var echelle := l.get_global_transform().get_scale().y
			if l.get_theme_font_size("font_size") * echelle < 11.9: failures.append("Petit « %s » %s" % [l.text, contexte])
			if not zone.encloses(l.get_global_rect()): failures.append("Hors carte « %s » %s" % [l.text, contexte])
			if l.autowrap_mode == TextServer.AUTOWRAP_OFF:
				var large := l.get_theme_font("font").get_string_size(l.text.to_upper() if l.uppercase else l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
				if large > l.size.x + 2: failures.append("Coupé « %s » %s" % [l.text, contexte])
		var vus: Array = carte.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.is_visible_in_tree() and not l.text.is_empty())
		var encre := func(l: Label) -> Rect2:
			var r := l.get_global_rect()
			if l.autowrap_mode != TextServer.AUTOWRAP_OFF: return r
			var w := l.get_theme_font("font").get_string_size(l.text.to_upper() if l.uppercase else l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x * l.get_global_transform().get_scale().x
			return Rect2(r.end.x - w if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT else r.position.x, r.position.y + r.size.y * .22, w, r.size.y * .56)
		for i in vus.size():
			for j in range(i + 1, vus.size()):
				if (encre.call(vus[i]) as Rect2).intersects(encre.call(vus[j])): failures.append("Chevauche « %s » / « %s » %s" % [vus[i].text, vus[j].text, contexte])

# ---------------------------------------------------------------- fiche d'un membre du staff
func barre(card: Control, x: float, y: float, l: float, v: float, h: float, repere := -1.0) -> void:
	D.rect(card, Rect2(x, y, l, h), Charte.PANNEAU_3, int(h / 2))
	D.rect(card, Rect2(x, y, maxf(h, l * v / 20.0), h), Charte.couleur_attribut(v * 5.0), int(h / 2))
	if repere >= 0.0: D.rect(card, Rect2(x + l * repere / 20.0 - 1.5, y - 6, 3, h + 12), Charte.IVOIRE, 0)

func carte_staff(page: Control, a: Dictionary, moyennes: Dictionary, attr: Array) -> void:
	var ancien := page.find_child("StaffQualitiesCard", true, false) as Control
	ancien.get_parent().remove_child(ancien); ancien.queue_free()
	var card := D.panel(page, Rect2(0, 332, 1420, 430), "", "", "", "EsquisseStaff")
	Fiche._titre(card, "ATTRIBUTS")
	D.rect(card, Rect2(1130, 22, 3, 20), Charte.IVOIRE, 0)
	D.text(card, 1142, 38, "MOYENNE DU MÉTIER", 17, Charte.IVOIRE_2, 700, 254)
	var noms := {}
	for t: Array in attr: noms[t[0]] = t[1]
	var cles: Array = a.cles.slice(0, 5)
	var haut := 366.0 / cles.size()
	for i in cles.size():
		var k: String = cles[i]
		var v := float(a.v[k])
		var m := float(moyennes[k])
		var y := 60.0 + i * haut + (haut - 62.0) / 2.0
		D.text(card, 24, y + 27, noms[k], 25, Charte.IVOIRE, 700, 300, HORIZONTAL_ALIGNMENT_LEFT, true)
		barre(card, 330, y + 13, 262, v, 10, m)
		Fiche._anton(D.text(card, 676, y + 33, str(int(v)), 36, Charte.couleur_attribut(v * 5.0), 800, 70, HORIZONTAL_ALIGNMENT_RIGHT))
		var mot := ""
		var e := v - m
		var sens := int(PLUS[k][1])
		if sens == 1:
			var pc := clampf(e * .4, -3.0, 3.0)
			mot = "comme ailleurs" if absf(pc) < .3 else ("%.1f %% " % absf(pc)).replace(".", ",") + ("plus vite" if pc > 0 else "moins vite")
		else: mot = "autant" if absf(e) < .75 else ("plus" if (e > 0) == (sens == 0) else "moins")
		D.text(card, 24, y + 58, str(PLUS[k][0]) % mot, 19, Charte.IVOIRE_2, 500, 650, HORIZONTAL_ALIGNMENT_LEFT, true)
	D.line(card, Vector2(708, 70), Vector2(709, 416), Color(Charte.FILET, .9))
	var colonnes := [["terrain", "specialite"], ["mental", "oeil"]]
	for c in 2:
		var x := 732.0 + c * 346.0
		var y := 84.0
		for g: String in colonnes[c]:
			D.text(card, x, y, str(GROUPES[g]).to_upper(), 17, Charte.OR, 700, 300)
			y += 12.0
			for t: Array in attr:
				if t[2] != g or t[0] in cles: continue
				var v := float(a.v[t[0]])
				D.text(card, x, y + 22, t[1], 19, Charte.IVOIRE_2, 500, 252, HORIZONTAL_ALIGNMENT_LEFT, true)
				D.text(card, x + 318, y + 22, str(int(v)), 22, Charte.couleur_attribut(v * 5.0), 700, 50, HORIZONTAL_ALIGNMENT_RIGHT)
				y += 31.0
			y += 26.0

func staff() -> void:
	app._command("new_career", {"mode": "world-champ", "club": 102, "start": "veille"})
	await moteur()
	await Flow.settle_club_meetings(app, self, func(ok: bool, m: String) -> void: if not ok: failures.append(m))
	await Flow.settle_mandatory_actions(app, self, func(ok: bool, m: String) -> void: if not ok: failures.append(m))
	await moteur()
	if load("res://ui/dilemme_fenetre.gd").obligatoire(app.model): failures.append("Un dilemme recouvre la fiche")
	var equipes: Array = app.model.get("staff", {}).get("teams", [])
	var club := int(app.model.club.id)
	var tous: Array = []
	var choisi := {}
	for t: Dictionary in equipes:
		for m: Dictionary in t.members:
			if m.get("level") == null: continue
			tous.append({"id": m.id, "level": m.level, "age": m.get("age", 45), "role": m.get("role", ""), "roleLabel": m.get("roleLabel", ""), "club": t.id, "invente": str(m.get("sourceKind", "")) == "generated"})
	var calcul := calculer({"staff": tous})
	if calcul.is_empty(): return
	for fonction in ["forwards", "backs", "defence", "formation", "analyst"]:
		for i in tous.size():
			if choisi.is_empty() and int(tous[i].club) == club and tous[i].invente and calcul.staff[i].fonction == fonction: choisi = {"p": tous[i], "a": calcul.staff[i]}
	if choisi.is_empty(): failures.append("personne à montrer"); return
	var memes: Array = calcul.staff.filter(func(x: Dictionary) -> bool: return x.fonction == choisi.a.fonction)
	var moyennes := {}
	for t: Array in calcul.attr: moyennes[t[0]] = memes.reduce(func(n: float, x: Dictionary) -> float: return n + float(x.v[t[0]]), 0.0) / memes.size()
	print("STAFF ", JSON.stringify({"tous": tous.size(), "memes": memes.size(), "choisi": choisi, "moyennes": moyennes}))
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = taille
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
		await pause(12)
		app.navigation_controller.open_entity({"kind": "staff", "id": choisi.p.id})
		await pause(20)
		var page := app.find_child("StaffProfile", true, false) as Control
		if page == null: failures.append("fiche absente"); return
		carte_staff(page, choisi.a, moyennes, calcul.attr)
		await shot("attributs-staff", taille)

# ---------------------------------------------------------------- « Ta fiche »
func rang_attribut(a: Dictionary, t: Array) -> Control:
	var r := P._rangee(.7)
	var sans: bool = t[0] in ["soins", "analyse"]
	var n := I._t(t[1], 1.12, Charte.IVOIRE_3 if sans else Charte.CREME, I._police(Charte.TEXTE, 0, I._fs(1.12), 500))
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(n)
	var d := int(a.choix.get(t[0], 0))
	var delta := I._t(("+%d" % d if d > 0 else "−%d" % -d) if d != 0 else "", 1.0, Charte.VERT_CLAIR if d > 0 else Charte.DORE, Charte.TITRE_GRAS)
	delta.custom_minimum_size.x = I._r(1.8)
	delta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r.add_child(delta)
	var v := int(a.v[t[0]])
	var chiffre := I._t(str(v), 1.55, Charte.IVOIRE_3 if sans else Charte.couleur_attribut(v * 5.0), Charte.TITRE_EXTRA)
	chiffre.custom_minimum_size.x = I._r(2.0)
	chiffre.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r.add_child(chiffre)
	return r

func fiche_manager(scene: Control, e: Dictionary, a: Dictionary, attr: Array) -> void:
	var ancien := scene.find_child("CreationSheetTable", true, false) as Control
	ancien.get_parent().remove_child(ancien); ancien.queue_free()
	var cadre := I._panneau("EsquisseManager", .93, 2.0, 1.4)
	I._poser(scene, cadre, 30.5, 7, 47, 45.2)
	var col := P._pile(0)
	cadre.add_child(col)
	var tete := P._rangee(.6)
	col.add_child(tete)
	tete.add_child(I._sur("Tes attributs"))
	tete.add_child(C.fill(Control.new()))
	tete.add_child(I._t("DIPLÔME %s : JUSQU’À %d" % [_diplome(e), int(a.plafond)], .95, Charte.DORE, Charte.TITRE_EXTRA, .06))
	I._ressort(col)
	var deux := P._rangee(2.6)
	col.add_child(deux)
	for groupes: Array in [["terrain", "specialite"], ["mental", "oeil"]]:
		var pile := P._pile(.18)
		deux.add_child(pile)
		for k in groupes.size():
			if k > 0: I._ressort(pile)
			pile.add_child(I._t(str(GROUPES[groupes[k]]).to_upper(), .95, Charte.DORE, Charte.TITRE_EXTRA, .08))
			for t: Array in attr:
				if t[2] == groupes[k]: pile.add_child(rang_attribut(a, t))
	I._ressort(col)
	var filet := ColorRect.new()
	filet.color = Charte.FILET
	filet.custom_minimum_size.y = 1
	col.add_child(filet)
	I._ressort(col)
	var tri: Array = attr.filter(func(t: Array) -> bool: return FORTS.has(t[0]))
	tri.sort_custom(func(x: Array, y: Array) -> bool: return a.v[x[0]] > a.v[y[0]] or a.v[x[0]] == a.v[y[0]] and str(x[0]) < str(y[0]))
	for i in 3:
		var r := P._rangee(.7)
		col.add_child(r)
		var n := I._t(str(tri[i][1]).to_upper(), 1.1, Charte.VERT_CLAIR, Charte.TITRE_EXTRA, .03)
		n.custom_minimum_size.x = I._r(12.0)
		r.add_child(n)
		r.add_child(P._phrase(FORTS[tri[i][0]], 1.08, Charte.CREME))
	var droite := I._panneau("EsquisseChoix", .93, 2.0, 1.4)
	I._poser(scene, droite, 79.5, 7, 38, 45.2)
	var pile := P._pile(0)
	droite.add_child(pile)
	pile.add_child(I._sur("Ce que tes choix changent aussi"))
	for l: Array in P.lignes(app, e):
		I._ressort(pile)
		var b := P._pile(.1)
		pile.add_child(b)
		b.add_child(I._t(str(l[0]).to_upper(), 1.3, l[4], Charte.TITRE_EXTRA, .03))
		for k in 2:
			var r := P._rangee(.5)
			b.add_child(r)
			var signe := I._t(["+", "−"][k], 1.3, [Charte.VERT_CLAIR, Charte.DORE][k], Charte.TITRE_EXTRA)
			signe.custom_minimum_size.x = I._r(1.0)
			signe.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			r.add_child(signe)
			r.add_child(P._phrase(l[1 + k], 1.08, Charte.CREME))

func _diplome(e: Dictionary) -> String:
	for d: Array in I.DIPLOMES:
		if d[0] == str(e.diplome): return str(d[1]).to_upper()
	return ""

func manager() -> void:
	Entry.begin_creation(app, true)
	await pause(20)
	await moteur()
	var e: Dictionary = I.etat(app)
	e.genre = "h"; e.prenom = "Bastien"; e.nom = "Orvalle"; e.passe = "pro"; e.poste = 6; e.maillot = 0
	e.rugby = "large"; e.caractere = "methodique"; e.diplome = "confirme"; e.club = -1
	e.visage = Visage.visages("h", Visage.tranche(I.age(e)))[2]
	for cle in ["passe", "poste", "diplome", "rugby", "caractere"]: I._marquer(e, cle)
	var calcul := calculer({"manager": {"passe": e.passe, "poste": e.poste, "rugby": e.rugby, "caractere": e.caractere, "diplome": e.diplome}})
	if calcul.is_empty(): return
	print("MANAGER ", JSON.stringify(calcul.manager))
	for taille: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = taille
		if DisplayServer.get_name() != "headless": DisplayServer.window_set_size(taille)
		await pause(12)
		I.aller(app, "fiche")
		await pause()
		var table := app.find_child("CreationSheetTable", true, false) as Control
		if table == null: failures.append("« Ta fiche » absente"); return
		fiche_manager(table.get_parent(), e, calcul.manager, calcul.attr)
		await shot("attributs-manager", taille)

func run() -> void:
	root.size = Vector2i(1920, 1080)
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var fin := Time.get_ticks_msec() + 120000
	while app.model.is_empty() and Time.get_ticks_msec() < fin: await process_frame
	app.timer.stop()
	await manager()
	await staff()
	print("ESQUISSE ", JSON.stringify({"failures": failures}))
	app.queue_free()
	await pause()
	quit(0 if failures.is_empty() else 1)
