extends RefCounted
## Club › Direction › Projet sportif en « Feuille de route » (choix n° 29 A de Léo, 07/12/2026) : frise du plan sur 5 ans
## (une couleur par objectif, saison en cours encadrée d'or, saisons suivantes en pointillés), jalon du conseil posé sur
## la règle des semaines, cap en quatre boutons, « Structurer le club » en liste avec la barre des coûts face à la
## trésorerie. Aucune donnée propre : tout vient de `clubLife.clubStrategy`. Page sans défilement.
const SemaineDate = preload("res://ui/semaine_date.gd")
const C = preload("res://ui/immersive08/components.gd")
const Ferme = preload("res://ui/ferme.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/carnet_skin.gd")
const Tuile = preload("res://ui/tuile_choix.gd")
const Visuel = preload("res://ui/strategy_visuals.gd")
const LienZone = preload("res://ui/lien_zone.gd")
const Lignes = preload("res://ui/supporters_camembert.gd")
const Copy = preload("res://ui/management_copy.gd")
const Proj = preload("res://ui/immersive08/projection.gd")

## Priorités du cap : [mot, pictogramme, couleur de donnée].
const CAP := {"performance": ["Résultats", "trophy", Visuel.VIOLET], "stabilite": ["Stabilité", "target", Visuel.TURQUOISE],
	"finances": ["Finances", "money", Visuel.VERT], "effectif": ["Effectif", "people", Visuel.BLEU]}
## Types de jalon acceptés par le moteur (club_board_objective) : [mot, pictogramme, couleur, sens de la cible].
const JALONS := {"wins": ["Victoires", "trophy", Visuel.VIOLET, "≥"], "points": ["Points", "rating", Visuel.BLEU, "≥"],
	"rank": ["Classement", "flag", Visuel.TURQUOISE, "≤"], "cash": ["Trésorerie", "money", Visuel.VERT, "≥"]}
## Lignes du plan : [nom, pictogramme, couleur].
const OBJECTIFS := {"rank": ["Classement", "flag", Visuel.TURQUOISE], "cash": ["Trésorerie positive", "money", Visuel.VERT],
	"youth": ["Lancer un jeune du centre", "school", Visuel.ORANGE], "wins": ["Victoires", "trophy", Visuel.VIOLET],
	"points": ["Points", "rating", Visuel.BLEU]}
const STATUTS := {"pending": ["À suivre", "clock"], "met": ["Atteint", "check"], "missed": ["Manqué", "warning"],
	"unverified": ["Non vérifiable", "info"]}
## Projets d'organisation : [pictogramme, couleur de la ligne et de sa part dans la barre des coûts].
const PROJETS := {"video": ["video", Visuel.BLEU], "medical": ["croix", Charte.PERTE], "logistique": ["camion", Visuel.ORANGE]}
## Colonnes de la frise (repère 2248) : importance, saison en cours, saisons suivantes.
const L_IMPORTANCE := 220.0
const L_ACTUELLE := 300.0
const L_SAISON := 228.0
const L_TETE := 230.0

## `appliquer(commande, données, engage)` envoie la décision ; `organisation()` ouvre la petite fenêtre du score.
static func construire(app: Control, page: Container, data: Dictionary, locked: bool, appliquer: Callable, organisation: Callable) -> void:
	var b: Dictionary = data.board
	_plan(app, page, data, locked, appliquer)
	var bas := C.h(14)
	bas.name = "ProjetBas"
	C.fill(bas, true)
	page.add_child(bas)
	_cap(app, bas, b, locked, appliquer, organisation)
	_projets(app, bas, data, locked, appliquer, organisation)

static func _panneau(parent: Container, nom: String) -> VBoxContainer:
	var cadre := PanelContainer.new()
	cadre.name = nom
	C.fill(cadre)
	var style := C.box(Charte.PANNEAU, Color.TRANSPARENT, Charte.RAYON_PANNEAU, 22)
	style.content_margin_top = C.px(12)
	style.content_margin_bottom = C.px(12)
	cadre.add_theme_stylebox_override("panel", style)
	parent.add_child(cadre)
	var colonne := C.v(10)
	cadre.add_child(colonne)
	return colonne

static func _titre(parent: Container, icone: String, texte: String, detail: String = "") -> HBoxContainer:
	var ligne := C.h(10)
	parent.add_child(ligne)
	var image := C.icon(icone, 28, Charte.DORE)
	image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ligne.add_child(image)
	ligne.add_child(C.label(texte.to_upper(), 30, Charte.IVOIRE, true, 700))
	if not detail.is_empty(): ligne.add_child(Tuile.info(detail))
	return ligne

static func _carre(icone: String, couleur: Color, cote: float = 52.0) -> PanelContainer:
	var cadre := PanelContainer.new()
	cadre.custom_minimum_size = Vector2(C.px(cote), C.px(cote))
	cadre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cadre.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_theme_stylebox_override("panel", Charte.sans_ombre(C.box(Color(couleur, .15), Color.TRANSPARENT, Charte.RAYON_CARTE, 0)))
	var image := Visuel.picto(icone, int(cote * .56), couleur)
	image.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cadre.add_child(image)
	return cadre

static func _etiquette(texte: String, couleur: Color = Charte.IVOIRE_3, largeur: float = 0.0, taille: int = 18) -> Label:
	var l := C.label(texte.to_upper(), taille, couleur, true, 700)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if largeur > 0: l.custom_minimum_size.x = C.px(largeur)
	return l

# --- Plan sur 5 ans ---------------------------------------------------------------------------------------------------

static func _court(o: Dictionary) -> String:
	match str(o.get("label", "")):
		"rank": return "≤ %s" % G.n(o.target)
		"wins", "points": return "≥ %s" % G.n(o.target)
		"cash": return "≥ 0 €" if float(o.get("target", 0)) <= 0 else "≥ " + G.euros(o.target)
		"youth": return "%s jeune" % G.n(o.target)
	return "—"

static func _ouvrir_objectif(app: Control, genre: String) -> void:
	match genre:
		"cash": app._navigate("Finances")
		"youth": app._navigate("Centre")
		_: app._navigate("Classements")

## Colonne de la saison en cours : voile et filets dorés sur toute la hauteur de la frise, calés sur son en-tête.
class Colonne extends Control:
	var repere: Control
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE
	func suivre(cible: Control) -> void:
		repere = cible
		cible.item_rect_changed.connect(queue_redraw)
		resized.connect(queue_redraw)
	func _draw() -> void:
		if repere == null or not is_inside_tree(): return
		var x := repere.global_position.x - global_position.x
		var echelle := get_global_transform().get_scale().x
		if echelle > 0: x /= echelle
		var style := StyleBoxFlat.new()
		style.bg_color = Color(Charte.DORE, .08)
		style.border_color = Color(Charte.DORE, .5)
		style.set_border_width_all(2)
		style.set_corner_radius_all(C.px(12))
		draw_style_box(style, Rect2(x - C.px(10), 0, repere.size.x + C.px(12), size.y))

## Cible d'une saison à venir : pilule en pointillés de la couleur de l'objectif.
class Pointillee extends PanelContainer:
	var teinte := Color.WHITE
	func _init(texte: String, couleur: Color) -> void:
		teinte = couleur
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var vide := StyleBoxEmpty.new()
		vide.content_margin_left = C.px(16)
		vide.content_margin_right = C.px(16)
		vide.content_margin_top = C.px(4)
		vide.content_margin_bottom = C.px(4)
		add_theme_stylebox_override("panel", vide)
		add_child(C.label(texte, 26, couleur, true, 700))
	func _draw() -> void:
		var r := size.y / 2.0
		var points := PackedVector2Array()
		for i in 9: points.append(Vector2(size.x - r, r) + Vector2.from_angle(-PI / 2.0 + PI * i / 8.0) * (r - 1))
		for i in 9: points.append(Vector2(r, r) + Vector2.from_angle(PI / 2.0 + PI * i / 8.0) * (r - 1))
		points.append(points[0])
		var plein := maxf(3.0, C.px(9))
		var pas := plein + maxf(2.0, C.px(6))
		var parcouru := 0.0
		var couleur := Color(teinte, .6)
		for i in points.size() - 1:
			var a := points[i]
			var long := a.distance_to(points[i + 1])
			var sens := a.direction_to(points[i + 1])
			var t := 0.0
			while t < long - 0.01:
				var phase := fmod(parcouru + t, pas)
				var reste := (plein - phase) if phase < plein else (pas - phase)
				var fin := minf(long, t + maxf(0.5, reste))
				if phase < plein: draw_line(a + sens * t, a + sens * fin, couleur, maxf(1.0, C.px(2)), true)
				t = fin
			parcouru += long

## Cible de la saison en cours. `compacte` : deux jalons du même genre côte à côte (conseil en aplat, manager en
## contour), échéance dans la pilule.
static func _pleine(o: Dictionary, couleur: Color, compacte: bool = false, contour: bool = false, model: Dictionary = {}) -> PanelContainer:
	var statut := str(o.get("status", "pending"))
	var teinte := Charte.PERTE if statut == "missed" else couleur
	var encre := teinte if contour else Charte.PANNEAU
	var cadre := PanelContainer.new()
	cadre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := C.box(Color.TRANSPARENT if contour else teinte, teinte if contour else Color.TRANSPARENT, Charte.RAYON_PILULE, 0)
	style.set_border_width_all(maxi(1, C.px(2)) if contour else 0)
	style.content_margin_left = C.px(12 if compacte else 12)
	style.content_margin_right = C.px(12 if compacte else 16)
	style.content_margin_top = C.px(4)
	style.content_margin_bottom = C.px(4)
	cadre.add_theme_stylebox_override("panel", Charte.sans_ombre(style))
	var ligne := C.h(6)
	cadre.add_child(ligne)
	if not compacte or statut != "pending":
		var image := C.icon(STATUTS.get(statut, STATUTS.pending)[1], 22, encre)
		image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ligne.add_child(image)
	ligne.add_child(C.label(_court(o), 24 if compacte else 26, encre, true, 800))
	if compacte and o.has("deadline"):
		var semaine := C.label(SemaineDate.echeance(model, int(o.deadline)), 17, encre, true, 700)
		semaine.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ligne.add_child(semaine)
	return cadre

static func _importance(niveau: int, couleur: Color) -> Control:
	var bloc := Lignes.importance(niveau, 120.0)
	(bloc.get_child(0) as Label).add_theme_color_override("font_color", couleur)
	(bloc.get_child(1) as Control).set("teinte", couleur)
	return bloc

static func _trait(parent: Container) -> void:
	var filet := ColorRect.new()
	filet.color = Charte.FILET
	filet.custom_minimum_size.y = 1
	filet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(filet)

static func _plan(app: Control, page: Container, data: Dictionary, locked: bool, appliquer: Callable) -> void:
	var b: Dictionary = data.board
	var plan: Array = b.get("plan", [])
	var card := _panneau(page, "ProjetPlan")
	var vide := "Fixe un premier jalon. Les objectifs servent au suivi du projet ; la confiance du président dépend du bilan du club."
	if plan.is_empty():
		_titre(card, "flag", "Les rendez-vous du conseil", "Objectifs suivis depuis les résultats de ta carrière." + ("\n\n" + vide if b.objectives.is_empty() else ""))
		# Jalons sans plan : une ligne par jalon, un clic ouvre l'écran qui le juge.
		for goal: Dictionary in b.objectives:
			var genre := str(goal.type)
			var j: Array = JALONS.get(genre, [genre, "target", Charte.IVOIRE_2, "≥"])
			var nom := C.h(12)
			nom.add_child(C.icon(str(j[1]), 26, j[2]))
			nom.add_child(Lignes._texte("%s %s %s · %s" % [j[0], j[3], G.euros(goal.target) if genre == "cash" else G.n(goal.target), SemaineDate.echeance(app.model, int(goal.deadline))], 22))
			var s: Array = STATUTS.get(str(goal.status), [str(goal.status), "info"])
			card.add_child(Lignes.ligne("BoardGoal_" + genre, [[nom, 0], [Tuile.pastille(s[0], Charte.GRIS_VERT, s[1]), 200]], func(): _ouvrir_objectif(app, genre), 52))
	else:
		_titre(card, "flag", "Plan sur 5 ans", "Saison en cours : jalons du conseil. Saisons suivantes : projection vers l’objectif du club.")
		_frise(app, card, data, plan)
	_jalon_bloc(app, card, data, locked, appliquer)

static func _frise(app: Control, card: VBoxContainer, data: Dictionary, plan: Array) -> void:
	var cadre := MarginContainer.new()
	cadre.name = "PlanCinqAns"
	card.add_child(cadre)
	var colonne := Colonne.new()
	colonne.name = "PlanSaisonActuelle"
	cadre.add_child(colonne)
	var bloc := C.v(0)
	cadre.add_child(bloc)
	var colonnes: Array = [["Objectif", 0], ["Importance", L_IMPORTANCE]]
	for saison: Dictionary in plan:
		if saison.get("current", false):
			colonnes.append(["Saison actuelle · S%d / %d" % [maxi(1, Proj.semaine_affichee(data.context.week)), int(data.finance.weeksPerSeason)], L_ACTUELLE])
		else:
			colonnes.append([G.season_label(saison.season), L_SAISON])
	var tete := Lignes.entete(colonnes)
	tete.custom_minimum_size.y = C.px(36)
	bloc.add_child(tete)
	var cellules_tete := tete.get_child(0).get_child(0)
	for i in plan.size():
		var etiquette := cellules_tete.get_child(i + 2) as Label
		etiquette.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		etiquette.clip_text = true
		if plan[i].get("current", false):
			etiquette.add_theme_color_override("font_color", Charte.DORE)
			colonne.suivre(etiquette)
	var genres: Array = []
	for saison: Dictionary in plan:
		for o: Dictionary in saison.get("objectives", []):
			if not genres.has(str(o.label)): genres.append(str(o.label))
	# Les lignes se resserrent quand les jalons posés en ajoutent (cinq au plus).
	var hauteur := 74.0 if genres.size() <= 3 else (62.0 if genres.size() == 4 else 52.0)
	for genre: String in genres:
		var o_genre: Array = OBJECTIFS.get(genre, [genre, "target", Charte.IVOIRE_2])
		var importance := 0
		var cellules: Array = []
		var jalon_pose := false
		for saison: Dictionary in plan:
			var actuelle: bool = saison.get("current", false)
			var trouves: Array = []
			for o: Dictionary in saison.get("objectives", []):
				if str(o.label) == genre: trouves.append(o)
			# Saison en cours : les jalons posés (avec échéance) priment sur le repère automatique du même genre ; celui
			# du conseil d'abord (importance la plus haute), puis celui du manager.
			var dates: Array = trouves.filter(func(o: Dictionary): return o.has("deadline"))
			if actuelle:
				jalon_pose = not dates.is_empty()
				if jalon_pose:
					dates.sort_custom(func(x: Dictionary, y: Dictionary): return int(x.get("importance", 0)) > int(y.get("importance", 0)))
					trouves = dates
			var trouve: Dictionary = {} if trouves.is_empty() else trouves[0]
			if not trouve.is_empty() and importance == 0: importance = int(trouve.get("importance", 0))
			var cellule := C.h(8)
			if trouve.is_empty(): cellule.add_child(C.label("—", 26, Charte.IVOIRE_3, true, 700))
			elif not actuelle: cellule.add_child(Pointillee.new(_court(trouve), o_genre[2]))
			elif trouves.size() > 1:
				for i in trouves.size():
					var pilule := _pleine(trouves[i], o_genre[2], true, i > 0, app.model)
					pilule.name = "PlanActuel_%s_%d" % [genre, i]
					cellule.add_child(pilule)
			else:
				var pilule := _pleine(trouve, o_genre[2])
				pilule.name = "PlanActuel_%s_0" % genre
				cellule.add_child(pilule)
				if trouve.has("deadline"):
					cellule.add_theme_constant_override("separation", C.px(8))
					var semaine := C.label(SemaineDate.echeance(app.model, int(trouve.deadline)), 18, Charte.IVOIRE_2, true, 700)
					semaine.size_flags_vertical = Control.SIZE_SHRINK_CENTER
					cellule.add_child(semaine)
			cellules.append([cellule, L_ACTUELLE if actuelle else L_SAISON])
		var nom := C.h(14)
		nom.add_child(_carre(o_genre[1], o_genre[2], minf(48.0, hauteur - 12.0)))
		var intitule: String = "Trésorerie" if genre == "cash" and jalon_pose else str(o_genre[0])
		nom.add_child(Lignes._texte(intitule, 26, Charte.IVOIRE, 700))
		var rangee: Array = [[nom, 0], [_importance(importance, o_genre[2]), L_IMPORTANCE]]
		rangee.append_array(cellules)
		_trait(bloc)
		bloc.add_child(Lignes.ligne("PlanObjectif_" + genre, rangee, func(): _ouvrir_objectif(app, genre), hauteur))

# --- Jalon du conseil -------------------------------------------------------------------------------------------------

## Cibles proposées pour un type de jalon (trois crans) ; la trésorerie part de la trésorerie actuelle.
static func _cibles(type: String, cash: float) -> Array:
	match type:
		"points": return [20, 40, 60]
		"rank": return [1, 4, 8]
		"cash":
			var base := maxf(0.0, snappedf(cash, 50000.0))
			return [0, int(base), int(snappedf(base * 1.5, 50000.0))] if base > 0 else [0, 250000, 500000]
	return [5, 10, 15]

## Pilule de choix : repos = contour et texte de la couleur ; choisie = aplat de la couleur, texte sombre.
static func _pilule(texte: String, icone: String, couleur: Color, action: Callable, choisie: bool, taille: int = 22, hauteur: float = 46.0) -> Button:
	var button := C.button(texte, action)
	button.set_meta("style_charte", true)
	button.set_meta("immersive_style_applied", true)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size.y = maxf(28.0, float(C.px(hauteur)))
	button.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(taille)))
	var rayon := Charte.RAYON_PILULE if hauteur < 60.0 else 14
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var fond := couleur if choisie else (Charte.PANNEAU_3 if state == "hover" else Charte.PANNEAU)
		var style := C.box(fond, Color.TRANSPARENT if choisie else Color(couleur, .55), rayon, 14)
		style.content_margin_top = C.px(2)
		style.content_margin_bottom = C.px(2)
		style.set_border_width_all(0 if choisie else maxi(1, C.px(2)))
		if state == "focus":
			style.draw_center = false
			style.border_color = Charte.IVOIRE
			style.set_border_width_all(2)
		button.add_theme_stylebox_override(state, Charte.sans_ombre(style))
	var encre := Charte.PANNEAU if choisie else couleur
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(key, encre)
	for key in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		button.add_theme_color_override(key, Color.WHITE)
	button.icon = Visuel.picto_texture(icone, encre)
	button.add_theme_constant_override("icon_max_width", C.px(taille))
	button.add_theme_constant_override("h_separation", C.px(8))
	return button

## Règle des semaines : avancement de la saison, repère de la semaine en cours, échéances posées à leur place.
class Regle extends Control:
	var semaines := 46
	var semaine := 1
	## Calendrier du club : les repères de la règle s'écrivent en dates.
	var model: Dictionary = {}
	var echeances: Array = []
	var pilules: Array = []
	func _init(total: int, courante: int) -> void:
		semaines = maxi(2, total)
		semaine = clampi(courante, 1, semaines)
		custom_minimum_size.y = C.px(78)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func poser(valeur: int, pilule: Button) -> void:
		echeances.append(valeur)
		pilules.append(pilule)
		add_child(pilule)
	func _x(valeur: float) -> float:
		var marge := C.px(60)
		return marge + (size.x - marge * 2.0) * (valeur - 1.0) / float(semaines - 1)
	func _notification(what: int) -> void:
		if what != NOTIFICATION_RESIZED: return
		# De la dernière à la première : les échéances serrées de fin de saison s'écartent sans se recouvrir.
		var limite := size.x
		for i in range(pilules.size() - 1, -1, -1):
			var p: Button = pilules[i]
			p.reset_size()
			var largeur := p.get_combined_minimum_size().x
			var hauteur := maxf(p.get_combined_minimum_size().y, p.custom_minimum_size.y)
			var gauche := clampf(_x(echeances[i]) - largeur / 2.0, 0.0, maxf(0.0, limite - largeur))
			p.size = Vector2(largeur, hauteur)
			p.position = Vector2(gauche, C.px(36) - hauteur / 2.0)
			limite = gauche - C.px(6)
		queue_redraw()
	func _draw() -> void:
		var y := float(C.px(36))
		draw_line(Vector2(_x(1), y), Vector2(_x(semaines), y), Color(Charte.IVOIRE, .16), maxf(2.0, C.px(4)))
		draw_line(Vector2(_x(1), y), Vector2(_x(semaine), y), Charte.DORE, maxf(3.0, C.px(7)))
		var fonte := C.font(700)
		var taille := maxi(C.plancher, C.px(17))
		var reperes: Array = [1]
		for s in range(10, semaines - 4, 10): reperes.append(s)
		for s: int in reperes:
			draw_line(Vector2(_x(s), y - C.px(7)), Vector2(_x(s), y + C.px(7)), Color(Charte.IVOIRE, .3), 1.0)
			var mot := SemaineDate.echeance(model, s)
			draw_string(fonte, Vector2(_x(s) - fonte.get_string_size(mot, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x / 2.0, size.y - 2), mot, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, Charte.IVOIRE_3)
		var ici := "▼ " + SemaineDate.echeance(model, semaine)
		draw_string(fonte, Vector2(_x(semaine) - C.px(7), fonte.get_ascent(taille)), ici, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, Charte.DORE)

## Jalon en clic direct : le type et l'échéance se choisissent (rien n'est envoyé), puis UN clic sur une cible pose le
## jalon.
static func _jalon_bloc(app: Control, card: VBoxContainer, data: Dictionary, locked: bool, appliquer: Callable) -> void:
	var cadre := PanelContainer.new()
	var style := C.box(Charte.PANNEAU_2, Color.TRANSPARENT, 16, 16)
	style.content_margin_top = C.px(8)
	style.content_margin_bottom = C.px(6)
	cadre.add_theme_stylebox_override("panel", Charte.sans_ombre(style))
	card.add_child(cadre)
	var bloc := C.v(4)
	bloc.name = "BoardObjectiveDraft"
	cadre.add_child(bloc)
	_jalon(app, bloc, data, locked, appliquer)

static func _jalon(app: Control, bloc: VBoxContainer, data: Dictionary, locked: bool, appliquer: Callable) -> void:
	for enfant in bloc.get_children():
		bloc.remove_child(enfant)
		enfant.queue_free()
	var semaines := int(data.finance.weeksPerSeason)
	var semaine := int(data.context.week)
	var season_over: bool = semaine >= semaines
	var type := str(app.management_ui.get("strategy_jalon_type", "wins"))
	if not JALONS.has(type): type = "wins"
	var premiere := mini(semaine + 1, semaines)
	var echeances: Array = []
	for valeur in [premiere + int((semaines - premiere) / 3.0), premiere + int((semaines - premiere) * 2 / 3.0), semaines]:
		if not echeances.has(valeur) and valeur >= premiere: echeances.append(valeur)
	var echeance := int(app.management_ui.get("strategy_jalon_semaine", semaines))
	if not echeances.has(echeance): echeance = semaines
	var refaire := func(): _jalon(app, bloc, data, locked, appliquer)
	# Le moteur n'accepte qu'un jalon du manager par type et par saison : celui posé est marqué, les cibles se grisent.
	var pose: Dictionary = {}
	for o: Dictionary in data.board.objectives:
		if str(o.type) == type and str(o.get("id", "")).begins_with("goal:"): pose = o
	var haut := C.h(10)
	bloc.add_child(haut)
	var plus := C.icon("target", 24, Visuel.VIOLET)
	plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tete := C.h(8)
	tete.custom_minimum_size.x = C.px(L_TETE)
	tete.add_child(plus)
	tete.add_child(_etiquette("Jalon du conseil", Visuel.VIOLET))
	haut.add_child(tete)
	for cle: String in JALONS:
		var j: Array = JALONS[cle]
		var bouton := _pilule(j[0], j[1], j[2], func():
			app.management_ui.strategy_jalon_type = cle
			refaire.call(), cle == type)
		bouton.name = "BoardObjectiveType_" + cle
		Ferme.si(bouton, (locked and not app.waiting) or season_over, "saison_finie" if season_over else Ferme.periode(app), "", Ferme.ECRAN)
		Ferme.occupe(bouton, locked)
		haut.add_child(bouton)
	var vide := Control.new()
	C.fill(vide)
	haut.add_child(vide)
	if season_over: haut.add_child(Tuile.pastille("Saison terminée", Charte.GRIS_VERT, "clock"))
	elif not pose.is_empty():
		var marque := Tuile.pastille("Posé · %s" % SemaineDate.echeance(app.model, int(pose.deadline)), Charte.V, "check")
		marque.name = "BoardObjectivePose"
		haut.add_child(marque)
	haut.add_child(_etiquette("Cible"))
	var j: Array = JALONS[type]
	var cibles := _cibles(type, float(data.finance.cash))
	for i in cibles.size():
		var valeur: int = cibles[i]
		var mot := "%s %s" % [j[3], G.euros(valeur) if type == "cash" else G.n(valeur)]
		var retenue: bool = not pose.is_empty() and int(pose.target) == valeur
		var bouton := _pilule(mot, j[1], j[2], func(): appliquer.call("club_board_objective", {"type":type, "target":valeur, "deadline":echeance}), retenue)
		bouton.name = "BoardObjectiveTarget_%d" % i
		Ferme.si(bouton, (locked and not app.waiting) or season_over or not pose.is_empty(), "saison_finie" if season_over else "deja_fait" if not pose.is_empty() else Ferme.periode(app), "", Ferme.ECRAN)
		Ferme.occupe(bouton, locked)
		if not pose.is_empty() and not retenue: bouton.modulate.a = .4
		haut.add_child(bouton)
	var bas := C.h(10)
	bloc.add_child(bas)
	bas.add_child(_etiquette("Échéance", Charte.IVOIRE_3, L_TETE))
	var regle := Regle.new(semaines, Proj.semaine_affichee(semaine))
	regle.name = "BoardObjectiveRuler"
	regle.model = app.model
	bas.add_child(regle)
	for valeur: int in echeances:
		var bouton := _pilule(SemaineDate.echeance(app.model, valeur), "calendar", j[2], func():
			app.management_ui.strategy_jalon_semaine = valeur
			refaire.call(), valeur == echeance and pose.is_empty(), 19, 38.0)
		bouton.name = "BoardObjectiveWeek_%d" % valeur
		Ferme.si(bouton, (locked and not app.waiting) or season_over or not pose.is_empty(), "saison_finie" if season_over else "deja_fait" if not pose.is_empty() else Ferme.periode(app), "", Ferme.ECRAN)
		Ferme.occupe(bouton, locked)
		if not pose.is_empty(): bouton.modulate.a = .4
		regle.poser(valeur, bouton)

# --- Donner un cap ----------------------------------------------------------------------------------------------------

## Grand bouton : pictogramme et mot centrés ensemble (l'icône d'un Button reste collée à son bord).
static func _centrer(bouton: Button, texte: String, icone: String, encre: Color) -> void:
	bouton.icon = null
	bouton.accessibility_name = texte
	var centre := CenterContainer.new()
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bouton.add_child(centre)
	var ligne := C.h(10)
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centre.add_child(ligne)
	var image := Visuel.picto(icone, 30, encre)
	ligne.add_child(image)
	ligne.add_child(C.label(texte, 28, encre, true, 800))
	Tuile.proteger(centre)

static func _chiffre(parent: Container, icone: String, couleur: Color, valeur: String, legende: String, nom: String, destination: String, action: Callable) -> void:
	var zone := HBoxContainer.new()
	zone.add_theme_constant_override("separation", C.px(12))
	C.fill(zone)
	parent.add_child(zone)
	zone.add_child(_carre(icone, couleur))
	var colonne := C.v(0)
	colonne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zone.add_child(colonne)
	colonne.add_child(C.label(valeur, 40, couleur, true, 800))
	colonne.add_child(C.label(legende.to_upper(), 16, Charte.IVOIRE_3, true, 700))
	var fleche := C.icon("arrow", 20, Charte.IVOIRE_3)
	fleche.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	zone.add_child(fleche)
	LienZone.relier(zone, nom, destination, action)

static func _cap(app: Control, parent: Container, b: Dictionary, locked: bool, appliquer: Callable, organisation: Callable) -> void:
	var card := _panneau(parent, "ProjetCap")
	(card.get_parent() as Control).size_flags_stretch_ratio = 1.25
	_titre(card, "target", "Donner un cap", "Une priorité claire pour arbitrer les décisions.\n\n" + Copy.notice("strategy", b.notice))
	var row := C.h(10)
	card.add_child(row)
	for key: String in CAP:
		var cap: Array = CAP[key]
		var choisie: bool = b.priority == key
		var button := _pilule("", cap[1], cap[2], func(): appliquer.call("club_board_priority", {"key":key}), choisie, 25, 100.0)
		_centrer(button, str(cap[0]).to_upper(), cap[1], Charte.PANNEAU if choisie else cap[2])
		button.name = "BoardPriority_" + key
		Ferme.si(button, locked and not app.waiting, Ferme.periode(app), "", Ferme.ECRAN)
		Ferme.occupe(button, locked)
		C.fill(button)
		row.add_child(button)
	var air := Control.new()
	C.fill(air, true)
	card.add_child(air)
	var health := C.h(24)
	card.add_child(health)
	var effectif := func(): app._navigate("Effectif")
	_chiffre(health, "people", Charte.IVOIRE, G.n(Proj.aptes(app.model)), "Joueurs disponibles", "DirectionLien_Disponibles", "Effectif", effectif)
	_chiffre(health, "shield", Charte.CONDITION, "%d %%" % b.readiness.coverage, "Condition satisfaisante", "DirectionLien_Condition", "Effectif", effectif)
	_chiffre(health, "target", Charte.REPOS, "%d / 100" % b.organizationScore, "Organisation", "DirectionLien_Organisation", "Organisation du club", organisation)
	var air_bas := Control.new()
	C.fill(air_bas, true)
	card.add_child(air_bas)
	var jauge := C.v(6)
	jauge.custom_minimum_size.y = C.px(C.reach(46))
	card.add_child(jauge)
	var ligne := C.h(10)
	jauge.add_child(ligne)
	ligne.add_child(C.fill(_etiquette("Disponibilité du groupe", Charte.IVOIRE_3, 0.0, 17)))
	ligne.add_child(C.label("%d / 100" % b.readiness.coverage, 22, Charte.CONDITION, true, 700))
	var barre := ProgressBar.new()
	barre.show_percentage = false
	barre.max_value = 100
	barre.value = float(b.readiness.coverage)
	barre.custom_minimum_size.y = C.px(14)
	barre.add_theme_stylebox_override("background", Charte.sans_ombre(C.box(Charte.PANNEAU_3, Color.TRANSPARENT, Charte.RAYON_PILULE, 0)))
	barre.add_theme_stylebox_override("fill", Charte.sans_ombre(C.box(Charte.CONDITION, Color.TRANSPARENT, Charte.RAYON_PILULE, 0)))
	jauge.add_child(barre)
	LienZone.relier(jauge, "DirectionLien_Jauge", "Effectif", effectif)

# --- Structurer le club -----------------------------------------------------------------------------------------------

## Barre des coûts face à la trésorerie, strictement à l'échelle : une part par projet encore à engager. Quand les
## coûts dépassent la caisse, la barre vaut le total, un trait marque la trésorerie à sa place et ce qui dépasse pâlit.
class BarreCouts extends Control:
	var parts: Array = []
	var tresorerie := 0.0
	func _init(valeurs: Array, caisse: float) -> void:
		parts = valeurs
		tresorerie = caisse
		custom_minimum_size.y = C.px(30) + maxi(C.plancher, C.px(16)) + C.px(12)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func total() -> float:
		var somme := 0.0
		for part: Array in parts: somme += float(part[0])
		return somme
	## Valeur du bout droit de la barre.
	func echelle() -> float:
		return maxf(1.0, maxf(total(), tresorerie))
	## [abscisse, largeur] de chaque part pour une barre de `largeur` pixels.
	func segments(largeur: float) -> Array:
		var rendus: Array = []
		var x := 0.0
		for part: Array in parts:
			var w := largeur * float(part[0]) / echelle()
			rendus.append([x, w])
			x += w
		return rendus
	## Abscisse de la trésorerie (le bout droit quand elle couvre les coûts).
	func repere(largeur: float) -> float:
		return largeur * clampf(tresorerie / echelle(), 0.0, 1.0)
	func _draw() -> void:
		var haut := float(C.px(30))
		var limite := repere(size.x)
		var depasse := total() > tresorerie
		draw_rect(Rect2(0, 0, size.x, haut), Charte.PANNEAU_3)
		draw_rect(Rect2(0, 0, limite, haut), Color(Charte.GAIN, .22))
		var places := segments(size.x)
		for i in parts.size():
			var x: float = places[i][0]
			var w: float = places[i][1]
			var plein := clampf(limite - x, 0.0, w)
			if plein > 0: draw_rect(Rect2(x, 0, plein, haut), parts[i][2])
			if w - plein > 0: draw_rect(Rect2(x + plein, 0, w - plein, haut), Color(parts[i][2], .4))
			if i > 0 and w > 3: draw_rect(Rect2(x, 0, 1, haut), Charte.PANNEAU)
			var cote := haut * .75
			var image := Visuel.picto_texture(parts[i][1], Charte.PANNEAU)
			if image != null and w > cote + 4: draw_texture_rect(image, Rect2(x + (w - cote) / 2.0, (haut - cote) / 2.0, cote, cote), false)
		var fonte := C.font(700)
		var taille := maxi(C.plancher, C.px(16))
		var ligne := size.y - fonte.get_descent(taille)
		var large := func(mot: String) -> float: return fonte.get_string_size(mot, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
		var caisse := G.euros(tresorerie)
		var couleur: Color = Charte.GAIN if tresorerie >= 0 else Charte.PERTE
		if not depasse:
			draw_string(fonte, Vector2(0, ligne), "0", HORIZONTAL_ALIGNMENT_LEFT, -1, taille, Charte.IVOIRE_3)
			draw_string(fonte, Vector2(size.x - large.call(caisse), ligne), caisse, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, couleur)
			return
		draw_rect(Rect2(clampf(limite - 2, 0.0, size.x - 4), -3, 4, haut + 6), Charte.IVOIRE)
		var bout := G.euros(total())
		var debut_bout: float = size.x - large.call(bout)
		draw_string(fonte, Vector2(debut_bout, ligne), bout, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, Charte.PERTE)
		var x_caisse := clampf(limite - large.call(caisse) / 2.0, 0.0, maxf(0.0, debut_bout - large.call(caisse) - C.px(12)))
		draw_string(fonte, Vector2(x_caisse, ligne), caisse, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, couleur)
		if x_caisse > large.call("0") + C.px(12): draw_string(fonte, Vector2(0, ligne), "0", HORIZONTAL_ALIGNMENT_LEFT, -1, taille, Charte.IVOIRE_3)

static func _projets(app: Control, parent: Container, data: Dictionary, locked: bool, appliquer: Callable, organisation: Callable) -> void:
	var b: Dictionary = data.board
	var cash := float(data.finance.cash)
	var card := _panneau(parent, "ProjetStructure")
	var tete := _titre(card, "home", "Structurer le club", "Projets d’organisation, sans bonus de match automatique.")
	var vide := Control.new()
	C.fill(vide)
	tete.add_child(vide)
	var caisse := C.h(6)
	var piece := C.icon("money", 20, Charte.IVOIRE_2)
	piece.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	caisse.add_child(piece)
	caisse.add_child(C.label(G.euros(cash), 22, Charte.IVOIRE_2, true, 700))
	tete.add_child(caisse)
	var liste := C.v(0)
	card.add_child(liste)
	var finances := func(): app._navigate("Finances")
	var parts: Array = []
	for project: Dictionary in b.projectOptions:
		var id := str(project.id)
		var style: Array = PROJETS.get(id, ["settings", Visuel.ORANGE])
		var short: bool = cash < project.cost
		var state: Control = Control.new()
		if project.used: state = Tuile.pastille("Engagé", Charte.V, "check")
		elif short: state = LienZone.relier(Tuile.pastille("Trésorerie insuffisante", Visuel.ORANGE, "warning"), "DirectionLien_Projet_" + id, "Finances", finances)
		if not project.used: parts.append([project.cost, style[0], style[1]])
		var bloque: bool = locked or project.used or short
		var pilule := Tuile.pilule("Engager  →", "club_board_project_" + id, not bloque, "Déjà engagé" if project.used else "Trésorerie insuffisante" if short else "", func(): appliquer.call("club_board_project", {"kind":project.id}, true))
		pilule.add_theme_color_override("font_color", Charte.DORE)
		# Déjà engagé ou trop cher : la pastille voisine le dit ; sinon le verrou s'écrit à la place du bouton.
		Ferme.si(pilule, locked and not app.waiting and not project.used and not short, Ferme.apres_seance(app))
		Ferme.occupe(pilule, bloque)
		var montant := C.label(G.euros(project.cost), 28, Visuel.ORANGE if short else Charte.DORE, true, 800)
		montant.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var ouvrir := finances if short else organisation
		_trait(liste)
		var ligne := Lignes.ligne("StrategieProjet_" + id, [[_carre(style[0], style[1]), 52], [Lignes._texte(str(project.label), 26, Charte.IVOIRE, 700), 0],
			[state, 0 if short else 130], [montant, 150], [pilule, 150]], func():
				if not pilule.disabled: pilule.pressed.emit()
				else: ouvrir.call(), 88)
		# La pilule active reste un vrai bouton (survol, clic, clavier) ; grisée, le clic passe à la ligne.
		if not pilule.disabled: pilule.mouse_filter = Control.MOUSE_FILTER_STOP
		if short: state.mouse_filter = Control.MOUSE_FILTER_STOP
		liste.add_child(ligne)
	var air := Control.new()
	C.fill(air, true)
	card.add_child(air)
	var barre := BarreCouts.new(parts, cash)
	barre.name = "ProjetBarreCouts"
	card.add_child(barre)
	# Légende : les montants restent lisibles même quand leur part n'est qu'un trait.
	var legende := C.h(22)
	legende.name = "ProjetLegendeCouts"
	card.add_child(legende)
	for part: Array in parts:
		var entree := C.h(6)
		entree.add_child(Visuel.picto(part[1], 20, part[2]))
		entree.add_child(C.label(G.euros(part[0]), 18, part[2], true, 700))
		legende.add_child(entree)
	LienZone.relier(barre, "ProjetBarreCouts", "Finances", finances)
