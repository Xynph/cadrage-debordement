extends RefCounted
## Revue de presse : onglet de Compétitions, après « Dans le monde » (décision de Léo du 30/11/2026 ; remplace l'écran Presse).
## Visuel « quotidien à l'ancienne » (maquettes validées, option 1) : une feuille de papier crème dans l'écran sombre, manchette
## de la région du club, colonnes, filets, titres en capitales, lettrine, signatures ; photos de la banque passées à la trame.
## Deux vues : le Journal (le numéro de la semaine) et l'Historique (archives de la saison, par semaine).
## Clics : article → sa petite fenêtre anthracite (Échap la ferme avant le menu) ; nom du journaliste → sa fiche ; jamais de
## bouton de confirmation. Rien n'indique ce qu'un article touche : ni pastille d'effet, ni flèche, ni tonalité ; les quatre
## jauges du club restent une ambiance. Les données et les textes viennent de revue_de_presse_donnees.gd.

const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/game_skin.gd")
const A = preload("res://ui/immersive08/dans_le_monde_actus.gd")
const Donnees = preload("res://ui/immersive08/revue_de_presse_donnees.gd")
const ContinuerArrivee = preload("res://ui/continuer_arrivee.gd")
const Fenetre = preload("res://ui/immersive08/fenetre_visuelle.gd")
const TRAME := preload("res://ui/immersive08/canvas_presse_trame_papier.gdshader")

const W := 2248.0
const MARGE := 40.0
const INT := W - 2.0 * MARGE
const HAUT := 150.0
const ENCRE := Charte.ENCRE
const ENCRE_2 := Charte.ENCRE_2
const FILET := Color("8d8672")
const CRAIE := Color("cdc5b0")
const COULEURS_JAUGES := {"medias": Charte.REPOS, "supporters": Charte.CONDITION, "pression": Charte.INTENSIF, "direction": Charte.CONFIANCE}
const SPECIALITES := {"attaque": "Attaque", "defense": "Défense", "conquete": "Conquête", "rotation": "Rotation", "avant_match": "Avant-match", "classement": "Classement", "phase_finale": "Phase finale", "direction": "Direction", "carriere": "Carrière", "serie": "Série", "recrutement": "Recrutement", "contrats": "Contrats", "joueurs": "Joueurs", "vestiaire": "Vestiaire", "medias": "Médias", "crise": "Crise", "derby": "Derby", "discipline": "Discipline", "finances": "Finances", "calendrier": "Calendrier", "blessures": "Blessures", "victoire": "Victoire", "defaite": "Défaite", "supporters": "Supporters", "formation": "Formation", "tactique": "Tactique"}
const STYLES := {"technique": "Technique", "analyse": "Analyse", "interview": "Interview", "enquete": "Enquête", "editorial": "Éditorial"}
const CIBLES_FEUILLE := 24.0

## Silhouette de journaliste (dessinée, jamais une photo) : buste, tête, coiffure selon l'identifiant.
class Silhouette extends Control:
	var look := "short"
	var fond := Color("cdc5b0")
	var corps := Color("5a5c53")
	var cheveux := Color("26271f")
	var rayon := 3.0

	func _ellipse(centre: Vector2, rx: float, ry: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in 28: pts.append(centre + Vector2(cos(TAU * i / 28.0) * rx, sin(TAU * i / 28.0) * ry))
		return pts

	func _draw() -> void:
		var s := size.x / 48.0
		var cadre := StyleBoxFlat.new()
		cadre.bg_color = fond
		cadre.set_corner_radius_all(roundi(rayon * s))
		draw_style_box(cadre, Rect2(Vector2.ZERO, size))
		var buste := PackedVector2Array([Vector2(5, 49) * s, Vector2(8, 40) * s, Vector2(15, 35) * s, Vector2(24, 33.5) * s, Vector2(33, 35) * s, Vector2(40, 40) * s, Vector2(43, 49) * s])
		draw_colored_polygon(buste, corps)
		draw_rect(Rect2(Vector2(20.5, 27) * s, Vector2(7, 8) * s), corps)
		draw_colored_polygon(_ellipse(Vector2(24, 19.5) * s, 8.2 * s, 9.6 * s), corps)
		match look:
			"long": draw_colored_polygon(PackedVector2Array([Vector2(15.5, 21) * s, Vector2(16.5, 10) * s, Vector2(24, 6) * s, Vector2(31.5, 10) * s, Vector2(32.5, 21) * s, Vector2(36, 33) * s, Vector2(30, 33) * s, Vector2(29, 24) * s, Vector2(19, 24) * s, Vector2(18, 33) * s, Vector2(12, 33) * s]), cheveux)
			"bob": draw_colored_polygon(PackedVector2Array([Vector2(15, 22) * s, Vector2(16, 10) * s, Vector2(24, 6) * s, Vector2(32, 10) * s, Vector2(33, 22) * s, Vector2(32, 28) * s, Vector2(28, 28) * s, Vector2(27.2, 19) * s, Vector2(20.8, 19) * s, Vector2(20, 28) * s, Vector2(16, 28) * s]), cheveux)
			"cap":
				draw_colored_polygon(PackedVector2Array([Vector2(15, 16.5) * s, Vector2(17, 9) * s, Vector2(24, 6.5) * s, Vector2(31, 9) * s, Vector2(33, 16.5) * s]), cheveux)
				draw_rect(Rect2(Vector2(12.5, 16.5) * s, Vector2(23, 2.2) * s), cheveux)
			_: draw_colored_polygon(PackedVector2Array([Vector2(15.8, 17.5) * s, Vector2(17, 10) * s, Vector2(24, 6.5) * s, Vector2(31, 10) * s, Vector2(32.2, 17.5) * s, Vector2(28, 13) * s, Vector2(20, 13) * s]), cheveux)

## Marque d'un média : onde pour une radio, poteaux pour un journal.
class Marque extends Control:
	var genre := "quotidien"
	var couleur := Color.BLACK

	func _draw() -> void:
		var s := size.y / 36.0
		var ep := maxf(2.0, 3.0 * s)
		if genre == "radio":
			var pts := PackedVector2Array()
			var n := 9
			for i in n + 1:
				var amp: float = [0.2, 0.55, 0.95, 0.4, 0.8, 0.3, 0.9, 0.5, 0.2, 0.0][i]
				pts.append(Vector2(size.x * i / float(n), size.y * 0.5 + (amp * size.y * 0.42) * (1.0 if i % 2 == 0 else -1.0)))
			draw_polyline(pts, couleur, ep, true)
		else:
			var x0 := size.x * 0.18
			var x1 := size.x * 0.78
			draw_line(Vector2(x0, size.y * 0.05), Vector2(x0, size.y * 0.62), couleur, ep)
			draw_line(Vector2(x1, size.y * 0.05), Vector2(x1, size.y * 0.62), couleur, ep)
			draw_line(Vector2(x0, size.y * 0.62), Vector2(x1, size.y * 0.62), couleur, ep)
			draw_line(Vector2((x0 + x1) / 2.0, size.y * 0.62), Vector2((x0 + x1) / 2.0, size.y * 0.97), couleur, ep)

# ---- État ---------------------------------------------------------------------------------------------------------------

static func _etat(app: Control) -> Dictionary:
	if not app.management_ui.get("revue") is Dictionary: app.management_ui["revue"] = {"vue": "journal", "page": 0, "filtre": "", "recherche": ""}
	return app.management_ui.revue

static func preparer_arrivee(app: Control, articles: Array = []) -> void:
	if not app.management_ui.get("competition") is Dictionary: app.management_ui.competition = {}
	app.management_ui.competition.tab = "revue"
	app.management_ui.erase("competition_page")
	_etat(app).merge({"vue": "journal", "page": 0, "articles_arrivee": articles, "date_arrivee": app.model.get("meta", {}).get("calendarToday", "")}, true)

# ---- Outils de composition (coordonnées du gabarit 2248, puis × densité) ---------------------------------------------------

static func _lignes(police: Font, texte: String, px: int, largeur_px: float) -> int:
	if texte.strip_edges().is_empty(): return 1
	var taille := police.get_multiline_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, largeur_px, px, -1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE)
	return maxi(1, roundi(taille.y / police.get_height(px)))

## Texte à retour automatique posé à (x, y) sur `w` ; rend sa hauteur en unités du gabarit.
static func _t(parent: Node, x: float, y: float, w: float, texte: String, police: Font, taille: float, couleur: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, max_lignes: int = 0, ratio: float = 1.25, nom: String = "") -> float:
	var px := maxi(C.plancher, C.px(taille))
	var etiquette := Label.new()
	if not nom.is_empty(): etiquette.name = nom
	etiquette.text = texte
	etiquette.add_theme_font_override("font", police)
	etiquette.add_theme_font_size_override("font_size", px)
	etiquette.add_theme_color_override("font_color", couleur)
	etiquette.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	etiquette.horizontal_alignment = align
	etiquette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pas := float(roundi(px * ratio))
	etiquette.add_theme_constant_override("line_spacing", int(pas - police.get_height(px)))
	var largeur := float(C.px(w))
	var n := _lignes(police, texte, px, largeur)
	if align == HORIZONTAL_ALIGNMENT_FILL and n <= 2: etiquette.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if max_lignes > 0:
		n = mini(n, max_lignes)
		etiquette.max_lines_visible = max_lignes
	etiquette.position = Vector2(C.px(x), C.px(y))
	etiquette.size = Vector2(largeur, n * pas)
	etiquette.set_meta("revue_taille", taille)
	parent.add_child(etiquette)
	return n * pas / C.density

## Titre sur une ligne : la taille descend jusqu'à ce que le texte tienne dans `w` (plancher `mini`), puis deux lignes.
static func _titre_une_ligne(parent: Node, x: float, y: float, w: float, texte: String, police: Font, taille: float, mini: float, couleur: Color, nom: String = "") -> float:
	var t := taille
	while t > mini and police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(t))).x > C.px(w):
		t -= 2.0
	# Anton déborde sa ligne (hauteur de police ≈ 1,5 fois le corps) : on garde un peu d'air sous les capitales.
	return _t(parent, x, y, w, texte, police, t, couleur, HORIZONTAL_ALIGNMENT_LEFT, 2, 1.04, nom) + t * 0.18

static func _filet(parent: Node, x: float, y: float, w: float, epaisseur: float, couleur: Color = ENCRE) -> void:
	var f := ColorRect.new()
	f.color = couleur
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(f)
	f.position = Vector2(C.px(x), C.px(y))
	f.size = Vector2(C.px(w), maxf(1.0, C.px(epaisseur)))

static func _filet_v(parent: Node, x: float, y: float, h: float, couleur: Color = FILET) -> ColorRect:
	var f := ColorRect.new()
	f.color = couleur
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(f)
	f.position = Vector2(C.px(x), C.px(y))
	f.size = Vector2(maxf(1.0, C.px(1.0)), C.px(h))
	return f

static func _police_titre(g: int = 800) -> Font:
	return Charte.journal_titre(g)

static func _police_texte(g: int = 400) -> Font:
	return Charte.journal_texte(g)

static var _tex_cache: Dictionary = {}

## Photo de la banque dans un cadre, passée à la trame du papier (`papier` : trame sur la feuille) ou en couleur.
static func _image(parent: Node, id: String, zone: Rect2, papier: bool = true, nom: String = "") -> Control:
	var cadre := ColorRect.new()
	cadre.color = CRAIE if papier else Charte.PANNEAU_3
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.clip_contents = true
	if not nom.is_empty(): cadre.name = nom
	parent.add_child(cadre)
	D.place(cadre, zone)
	var tex: Texture2D = A.texture(id)
	cadre.set_meta("actu_image", id)
	cadre.set_meta("actu_image_ok", tex != null)
	if tex == null: return cadre
	var im := TextureRect.new()
	im.texture = tex
	im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	im.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if papier:
		var mat := ShaderMaterial.new()
		mat.shader = TRAME
		mat.set_shader_parameter("papier", Charte.PAPIER)
		mat.set_shader_parameter("encre", ENCRE)
		mat.set_shader_parameter("pas", maxf(3.0, 5.0 * C.density))
		im.material = mat
		im.set_meta("trame", true)
	cadre.add_child(im)
	im.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return cadre

static func _silhouette(parent: Node, jn: Dictionary, zone: Rect2, sombre: bool = false) -> Silhouette:
	var s := Silhouette.new()
	var id := str(jn.get("id", jn.get("name", "")))
	s.look = ["long", "bob", "short", "cap"][A.graine("look:" + id) % 4]
	if sombre:
		s.fond = Color("162021")
		s.corps = Color("aab6b0")
		s.cheveux = Color("5d6a65")
		s.rayon = 6.0
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(s)
	D.place(s, zone)
	return s

static func _marque(parent: Node, genre: String, x: float, y: float, h: float, couleur: Color) -> void:
	var m := Marque.new()
	m.genre = genre
	m.couleur = couleur
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(m)
	D.place(m, Rect2(x, y, h * (1.7 if genre == "radio" else 1.0), h))

## Zone cliquable transparente sur du papier : voile d'encre au survol, contour au focus, main.
static func _zone(parent: Node, zone: Rect2, action: Callable, id: String, aide: String, sombre: bool = false) -> Button:
	var b := Button.new()
	b.name = id
	b.flat = true
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = aide
	b.accessibility_name = aide
	b.set_meta("immersive_style_applied", true)
	var teinte := Charte.IVOIRE if sombre else ENCRE
	for etat: String in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(teinte, {"normal": 0.0, "hover": 0.08, "pressed": 0.14, "focus": 0.0, "hover_pressed": 0.14}[etat])
		style.set_corner_radius_all(maxi(2, C.px(4)))
		if etat == "focus":
			style.border_color = teinte
			style.set_border_width_all(2)
		b.add_theme_stylebox_override(etat, style)
	b.pressed.connect(action)
	parent.add_child(b)
	D.place(b, C.reach_rect(zone))
	return b

# ---- Page ---------------------------------------------------------------------------------------------------------------

## Construit l'onglet sur la page de Compétitions (`page`) ; rend le bas du contenu (unités du gabarit).
static func construire(page) -> float:
	var app: Control = page.app
	var etat := _etat(app)
	if not Donnees.disponible(app.model):
		var vide := D.rect(page, Rect2(0, HAUT + 20, W, 300), Charte.PANNEAU, Charte.RAYON_PANNEAU)
		vide.name = "RevueVide"
		D.text(vide, 40, 90, "REVUE DE PRESSE INDISPONIBLE", 34, Charte.IVOIRE, 800, 900).add_theme_font_override("font", Charte.TITRE_FICHE)
		D.text(vide, 40, 150, "La revue de presse sera disponible après création d’une carrière.", 22, Charte.IVOIRE_2, 500, 1400, HORIZONTAL_ALIGNMENT_LEFT, true)
		return 1240.0
	var articles: Array = etat.get("articles_arrivee", []) if etat.get("date_arrivee") == app.model.get("meta", {}).get("calendarToday", "") else []
	var numero := Donnees.numero(app.model, articles)
	var archives := Donnees.archives(app.model)
	var ctx := {"page": page, "app": app, "numero": numero, "archives": archives, "etat": etat, "gens": numero.signatures}
	_sous_barre(page, ctx)
	if str(etat.get("vue", "journal")) == "historique": return _historique(page, ctx)
	return _journal(page, ctx)

static func _pilule(page: Control, zone: Rect2, texte: String, choisi: bool, action: Callable, id: String) -> Button:
	var b := Button.new()
	b.name = id
	b.text = texte
	b.focus_mode = Control.FOCUS_ALL
	b.set_meta("immersive_style_applied", true)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	for etat: String in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Charte.IVOIRE if choisi else (Charte.PANNEAU_2 if etat == "hover" else Charte.PANNEAU)
		style.set_corner_radius_all(Charte.RAYON_PILULE)
		style.anti_aliasing = true
		style.border_color = Charte.OR
		if etat == "focus": style.set_border_width_all(2)
		style.content_margin_left = C.px(12)
		style.content_margin_right = C.px(12)
		b.add_theme_stylebox_override(etat, style)
	for cle in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(cle, Charte.PANNEAU if choisi else Charte.IVOIRE_2)
	b.add_theme_color_override("font_hover_color", Charte.PANNEAU if choisi else Charte.IVOIRE)
	b.add_theme_font_override("font", C.BOLD)
	b.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(24)))
	b.pressed.connect(action)
	page.add_child(b)
	D.place(b, C.reach_rect(zone))
	load("res://ui/retour_tuile.gd").brancher(b, b, Charte.RAYON_PILULE)
	return b

## Ligne sous les onglets de Compétitions : Journal / Historique à gauche, quatre jauges du club à droite.
static func _sous_barre(page: Control, ctx: Dictionary) -> void:
	var etat: Dictionary = ctx.etat
	var vue := str(etat.get("vue", "journal"))
	var changer := func(v: String):
		etat["vue"] = v
		etat["page"] = 0
		page.app._render(false)
	_pilule(page, Rect2(0, HAUT + 4, 190, 52), "Journal", vue == "journal", func(): changer.call("journal"), "RevueVueJournal")
	_pilule(page, Rect2(198, HAUT + 4, 230, 52), "Historique", vue == "historique", func(): changer.call("historique"), "RevueVueHistorique")
	var x0 := 1120.0
	var i := 0
	for j: Dictionary in Donnees.jauges(ctx.app.model):
		var gx := x0 + i * 282.0
		i += 1
		var couleur: Color = COULEURS_JAUGES.get(str(j.id), Charte.IVOIRE_2)
		var groupe := Control.new()
		groupe.name = "RevueJauge_" + str(j.id)
		groupe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page.add_child(groupe)
		D.place(groupe, Rect2(gx, HAUT - 2, 270, 60))
		D.text(groupe, 0, 16, str(j.titre).to_upper(), 15, couleur, 800, 140)
		D.rect(groupe, Rect2(0, 26, 108, 8), Color(Charte.IVOIRE, 0.16), 4)
		var valeur := float(j.valeur)
		if valeur >= 0.0:
			D.rect(groupe, Rect2(0, 26, maxf(8.0, 108.0 * clampf(valeur / 100.0, 0.0, 1.0)), 8), couleur, 4)
			var nombre := D.text(groupe, 124, 50, str(roundi(valeur)), 44, Charte.IVOIRE, 800, 70)
			nombre.name = "Valeur"
			D.text(groupe, 124 + 14.0 + 25.0 * str(roundi(valeur)).length(), 48, str(j.mot), 22, Charte.IVOIRE_2, 600, 140)
		else:
			D.text(groupe, 124, 50, "—", 36, Charte.IVOIRE_2, 800, 70)

# ---- Le Journal -----------------------------------------------------------------------------------------------------------

static func _feuille(page: Control, y: float, nom: String) -> Panel:
	var feuille := D.rect(page, Rect2(0, y, W, 600), Charte.PAPIER, Charte.RAYON_PANNEAU)
	feuille.name = nom
	return feuille

static func _signature(feuille: Control, ctx: Dictionary, a: Dictionary, x: float, y: float, taille_portrait: float, cle: String, largeur: float = 440.0, date: bool = true) -> float:
	var jn: Dictionary = a.get("journaliste", {})
	if jn.is_empty(): return 0.0
	# Rangée de 52 unités au moins : cible cliquable de 26 px dès 720p, sans recouvrir l'article voisin.
	var hz0 := maxf(52.0, taille_portrait)
	_silhouette(feuille, jn, Rect2(x, y + (hz0 - taille_portrait) / 2.0, taille_portrait, taille_portrait))
	var tx := x + taille_portrait + 12.0
	var nom := "PAR " + str(jn.get("name", "")).to_upper()
	var h1 := _t(feuille, tx, y + 3, largeur - taille_portrait - 12, nom, C.BOLD, 18, ENCRE, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.15, "Signature")
	var suite := str(jn.get("outlet", ""))
	if date: suite += " · " + str(a.get("date_courte", ""))
	var h2 := _t(feuille, tx, y + 3 + h1, largeur - taille_portrait - 12, suite, _police_texte(400), 16, ENCRE_2, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.2, "Media")
	# Petites fenêtres : les textes ne descendent pas sous 12 px, la rangée s'allonge de ce qu'il faut.
	var hz := maxf(hz0, h1 + h2 + 8.0)
	_zone(feuille, Rect2(x, y, largeur, hz), func(): _ouvrir_journaliste(ctx, jn), "RevueJournaliste_" + cle, "Journaliste : " + str(jn.get("name", "")))
	return hz

static func _ouvrir(ctx: Dictionary, a: Dictionary) -> void:
	var lecture: Array = ctx.lecture if ctx.has("lecture") else ctx.numero.ordre
	_article(ctx, a, lecture)

static func _journal(page: Control, ctx: Dictionary) -> float:
	var n: Dictionary = ctx.numero
	var y0 := HAUT + 66.0
	var feuille := _feuille(page, y0, "RevuePapier")
	if bool(n.vide):
		_t(feuille, MARGE, 60, INT, "Aucun fait sportif enregistré.", _police_texte(500), 28, ENCRE)
		feuille.size.y = C.px(200)
		return y0 + 220.0
	var y := 18.0
	# Édition : numéro, date, club
	var club := G.club_name(ctx.app.model.club).to_upper()
	var saison := G.season_label(n.saison) if str(n.saison) != "" else ""
	_t(feuille, MARGE, y, 700, "N° %d · SAISON %s" % [int(n.numero), saison], C.BOLD, 18, ENCRE, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.2)
	_t(feuille, MARGE + 700, y, INT - 1400, Donnees.date_longue(str(n.date)).to_upper(), C.BOLD, 18, ENCRE, HORIZONTAL_ALIGNMENT_CENTER, 1, 1.2)
	_t(feuille, W - MARGE - 700, y, 700, "%s · REVUE DE PRESSE" % club, C.BOLD, 18, ENCRE, HORIZONTAL_ALIGNMENT_RIGHT, 1, 1.2, "Club")
	_filet(feuille, MARGE, y + 26, INT, 1, FILET)
	# Manchette
	y += 36
	var journaux: Array = n.journaux
	var hm := 92.0
	if journaux.size() > 0: _manchette_media(feuille, ctx, journaux[0], MARGE, y + 10, false)
	if journaux.size() > 1: _manchette_media(feuille, ctx, journaux[1], W - MARGE - 440.0, y + 10, true)
	_t(feuille, MARGE + 440, y - 6, INT - 880, "Revue de presse", _police_titre(900), 78, ENCRE, HORIZONTAL_ALIGNMENT_CENTER, 1, 1.15, "Manchette")
	y += hm
	_filet(feuille, MARGE, y, INT, 4)
	_filet(feuille, MARGE, y + 7, INT, 1.5)
	y += 16
	# La une
	var une: Dictionary = n.une
	_t(feuille, MARGE, y, 900, ("À LA UNE · " + str(une.rubrique)).to_upper(), C.BOLD, 16, ENCRE, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.2, "UneRubrique")
	_t(feuille, W - MARGE - 600, y, 600, str(une.date_courte), C.BOLD, 16, ENCRE, HORIZONTAL_ALIGNMENT_RIGHT, 1, 1.2)
	_filet(feuille, MARGE, y - 5, INT, 3)
	y += 22
	var ht := _titre_une_ligne(feuille, MARGE, y, INT, str(une.titre).to_upper(), Charte.TITRE_FICHE, 98, 66, ENCRE, "UneTitre")
	y += ht + 4
	var hc := _t(feuille, MARGE, y, 1640, str(une.chapo), _police_texte(650), 25, ENCRE, HORIZONTAL_ALIGNMENT_LEFT, 0, 1.28, "UneChapo")
	var hs := _signature(feuille, ctx, une, W - MARGE - 420, y, 48, "une", 420)
	# Écussons et noms des deux clubs de l'article, sous le chapeau : clic = fiche du club.
	var hcl := 0.0
	var cx_club := MARGE
	for kc in mini(2, une.clubs.size()):
		var hh_club := _club_lien(feuille, ctx, une.clubs[kc], cx_club, y + hc + 2, 360.0)
		hcl = maxf(hcl, hh_club)
		cx_club += 380.0
	for j: Dictionary in _joueurs_lies(ctx, une).slice(0, 2):
		hcl = maxf(hcl, _joueur_lien(feuille, ctx, j, cx_club, y + hc + 2, 420.0))
		cx_club += 430.0
	_filet_v(feuille, W - MARGE - 440, y, maxf(hc + hcl, hs))
	var h_une := maxf(hc + hcl, hs)
	_zone(feuille, Rect2(MARGE, y - ht - 4, 1640, ht + 4 + hc), func(): _ouvrir(ctx, une), "RevueUne", "Ouvrir l'article : " + str(une.titre))
	y += h_une + 12
	# Un seul article (avant-saison) : photo en grand et programme du club, sans colonne blanche.
	if (n.ordre as Array).size() == 1:
		y = _numero_mince(feuille, ctx, y)
		feuille.size.y = C.px(y)
		ContinuerArrivee.marquer_journal(ctx.app, n.ordre, n.eligibles)
		return y0 + y + 10.0
	# Trois colonnes
	var col_w := (INT - 48.0) / 3.0
	var x1 := MARGE
	var x2 := MARGE + col_w + 24.0
	var x3 := MARGE + 2.0 * (col_w + 24.0)
	var haut_cols := y
	# Colonne 1 : photo, légende, début du texte avec lettrine
	var hy := y
	_image(feuille, str(une.image), Rect2(x1, hy, col_w, 214), true, "UneImage")
	hy += 220
	hy += _t(feuille, x1, hy, col_w, _legende(une), _police_texte(400), 15, ENCRE_2, HORIZONTAL_ALIGNMENT_LEFT, 2, 1.2, "UneLegende") + 4
	_filet(feuille, x1, hy, col_w, 1, FILET)
	hy += 10
	var corps: Array = une.corps
	if corps.size() > 0: hy += _lettrine(feuille, x1, hy, col_w, str(corps[0]), 19.0)
	if corps.size() > 1: hy += _t(feuille, x1, hy, col_w, str(corps[1]), _police_texte(400), 19, ENCRE, HORIZONTAL_ALIGNMENT_FILL, 0, 1.34, "UneCorps2") + 10
	var bas1 := hy
	# Colonne 3 : article du terrain avec photo
	var sep3 := _filet_v(feuille, x3 - 12, haut_cols, 380)
	var t3: Dictionary = n.terrain
	var ty := y
	if not t3.is_empty():
		ty += _article_papier(feuille, ctx, t3, x3, ty, col_w, true, "terrain")
	var bas3 := ty
	# Colonne 2 : suite du texte, citation, en bref
	var sep2 := _filet_v(feuille, x2 - 12, haut_cols, 380)
	var cy := y
	for k in range(2, mini(corps.size(), 4)):
		cy += _t(feuille, x2, cy, col_w, str(corps[k]), _police_texte(400), 19, ENCRE, HORIZONTAL_ALIGNMENT_FILL, 0, 1.34, "UneCorps%d" % (k + 1)) + 10
	var jn: Dictionary = une.get("journaliste", {})
	var cit_h := _t(feuille, x2 + 18, cy + 14, col_w - 36, "« %s »" % str(une.citation), _police_titre(700), 25, ENCRE, HORIZONTAL_ALIGNMENT_LEFT, 0, 1.15, "UneCitation")
	var sig_h := _t(feuille, x2 + 18, cy + 14 + cit_h + 6, col_w - 36, ("%s, %s" % [str(jn.get("name", "")), str(jn.get("outlet", ""))]).to_upper(), C.BOLD, 15, ENCRE_2, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.2)
	var boite := Rect2(x2, cy, col_w, cit_h + sig_h + 32)
	var cadre := Panel.new()
	cadre.name = "UneEncadre"
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0, 0, 0, 0)
	st.border_color = ENCRE
	st.set_border_width_all(maxi(2, C.px(2)))
	cadre.add_theme_stylebox_override("panel", st)
	feuille.add_child(cadre)
	D.place(cadre, boite)
	_zone(feuille, boite, func(): _ouvrir(ctx, une), "RevueCitation", "Ouvrir l'article : " + str(une.titre))
	cy += boite.size.y + 14
	var breves: Array = n.breves
	var breves_affichees: Array = []
	if not breves.is_empty():
		_filet(feuille, x2, cy, col_w, 3)
		cy += 6
		cy += _t(feuille, x2, cy, col_w, "EN BREF", C.BOLD, 16, ENCRE, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.2) + 4
		for k in breves.size():
			var b: Dictionary = breves[k]
			# Les brèves comblent la place laissée par les autres colonnes, sans la dépasser (au moins une).
			if k > 0 and cy + 56.0 > maxf(bas1, bas3) + 16.0: break
			var hb := _t(feuille, x2, cy + 6, col_w, "%s  %s" % [str(b.date_courte).to_upper(), str(b.titre)], _police_texte(450), 17, ENCRE, HORIZONTAL_ALIGNMENT_LEFT, 2, 1.25, "Breve%d" % k)
			var pas_b := maxf(hb + 14.0, 56.0)
			_filet(feuille, x2, cy + pas_b - 2, col_w, 1, FILET)
			var cible := b
			_zone(feuille, Rect2(x2, cy, col_w, pas_b - 3), func(): _ouvrir(ctx, cible), "RevueBreve%d" % k, "Ouvrir l'article : " + str(b.titre))
			breves_affichees.append(b)
			cy += pas_b
	var bas2 := cy
	y = maxf(bas1, maxf(bas2, bas3)) + 6.0
	sep2.size.y = C.px(y - haut_cols)
	sep3.size.y = C.px(y - haut_cols)
	# Rang du bas : deux articles et les signatures
	_filet(feuille, MARGE, y, INT, 3)
	y += 12
	var b0: Dictionary = n.bas[0] if n.bas.size() > 0 else {}
	var b1: Dictionary = n.bas[1] if n.bas.size() > 1 else {}
	var h0 := 0.0
	var h1 := 0.0
	if not b0.is_empty(): h0 = _article_papier(feuille, ctx, b0, x1, y, col_w, false, "bas0")
	var sep4 := _filet_v(feuille, x2 - 12, y, 150)
	if not b1.is_empty(): h1 = _article_papier(feuille, ctx, b1, x2, y, col_w, false, "bas1")
	var sep5 := _filet_v(feuille, x3 - 12, y, 150)
	# Pas assez d'articles pour le rang du bas : le programme du club prend la place libre.
	if b0.is_empty(): h0 = _programme(feuille, ctx, x1, y, col_w, 4)
	if b1.is_empty() and not b0.is_empty(): h1 = _programme(feuille, ctx, x2, y, col_w, 4)
	elif b1.is_empty(): h1 = _programme(feuille, ctx, x2, y, col_w, 4, 4)
	var sy := _signatures(feuille, ctx, x3, y, col_w)
	var fin_bas := maxf(y + maxf(h0, h1), sy)
	sep4.size.y = C.px(fin_bas - y)
	sep5.size.y = C.px(fin_bas - y)
	y = fin_bas + 14.0
	feuille.size.y = C.px(y)
	ContinuerArrivee.marquer_journal(ctx.app, n.ordre.slice(0, 2 + Donnees.BAS) + breves_affichees, n.eligibles)
	return y0 + y + 10.0

## Colonne des signatures : chaque nom ouvre la fiche du journaliste ; rend le bas de la colonne.
static func _signatures(feuille: Control, ctx: Dictionary, x: float, y: float, col_w: float) -> float:
	var sy := y
	sy += _t(feuille, x, sy, col_w, "LES SIGNATURES", C.BOLD, 16, ENCRE, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.2) + 6
	var gens: Array = ctx.gens
	for g: Dictionary in gens.slice(0, 4):
		_silhouette(feuille, g, Rect2(x, sy + 6, 38, 38))
		var ha := _t(feuille, x + 52, sy + 4, col_w - 60, str(g.name).to_upper(), C.BOLD, 18, ENCRE, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.15)
		var hb2 := _t(feuille, x + 52, sy + 4 + ha, col_w - 60, str(g.outlet), _police_texte(400), 15, ENCRE_2, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.15)
		var pas_g := maxf(52.0, ha + hb2 + 10.0)
		_filet(feuille, x, sy + pas_g - 1, col_w, 1, FILET)
		var gg := g
		_zone(feuille, Rect2(x, sy, col_w, pas_g - 2), func(): _ouvrir_journaliste(ctx, gg), "RevueSignature_" + str(g.id).validate_node_name(), "Journaliste : " + str(g.name))
		sy += pas_g
	return sy

## Prochaines rencontres du club au calendrier, de la plus proche à la plus lointaine.
static func _a_jouer(ctx: Dictionary) -> Array:
	var aujourdhui := A._aujourdhui(ctx.app.model)
	var out: Array = (ctx.app.model.get("calendar", []) as Array).filter(func(f): return f is Dictionary and not f.get("played", false) and f.get("home") is Dictionary and f.get("away") is Dictionary and str(f.get("date", "")) >= aujourdhui)
	out.sort_custom(func(a, b): return str(a.date) < str(b.date))
	return out

## Encadré « Le programme » : une ligne par rencontre à venir ; clic = la fiche de l'adversaire. Rend sa hauteur.
static func _programme(feuille: Control, ctx: Dictionary, x: float, y: float, w: float, nombre: int, depuis: int = 0) -> float:
	var matchs := _a_jouer(ctx).slice(depuis, depuis + nombre)
	if matchs.is_empty(): return 0.0
	var page: Control = ctx.page
	var nous := A._cle_id(ctx.app.model.club.get("id"))
	var h := _t(feuille, x, y, w, "LE PROGRAMME" if depuis == 0 else "ET ENSUITE", C.BOLD, 18, ENCRE, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.2) + 6
	for i in matchs.size():
		var f: Dictionary = matchs[i]
		var chez_nous := A._cle_id(f.home.get("id")) == nous
		var adverse: Dictionary = f.away if chez_nous else f.home
		var cle := A._cle_id(adverse.get("id"))
		var ecusson := G.crest(adverse, C.px(44))
		ecusson.mouse_filter = Control.MOUSE_FILTER_IGNORE
		feuille.add_child(ecusson)
		D.place(ecusson, Rect2(x + 4, y + h + 7, 44, 46))
		var haut := _t(feuille, x + 62, y + h + 5, w - 190, G.club_name(adverse), C.BOLD, 22, ENCRE, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.12, "ProgrammeNom%d" % (depuis + i))
		var lieu := "Terrain neutre" if f.get("neutral", false) else "À domicile" if chez_nous else "À l’extérieur"
		var bas := _t(feuille, x + 62, y + h + 5 + haut, w - 190, lieu, _police_texte(400), 17, ENCRE_2, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.15)
		_t(feuille, x + w - 124, y + h + 14, 120, str(f.date).substr(8, 2) + "/" + str(f.date).substr(5, 2), _police_titre(800), 27, ENCRE, HORIZONTAL_ALIGNMENT_RIGHT, 1, 1.15)
		var pas := maxf(61.0, haut + bas + 12.0)
		_filet(feuille, x, y + h + pas - 1, w, 1, FILET)
		_zone(feuille, Rect2(x, y + h, w, pas - 2), func(): page.open_target(page.app, "club", cle), "RevueProgramme%d" % (depuis + i), "Fiche du club : " + G.club_name(adverse))
		h += pas
	return h

## Numéro à un seul article : photo sur deux colonnes, texte et citation dessous ; à droite le programme puis les signatures.
static func _numero_mince(feuille: Control, ctx: Dictionary, y: float) -> float:
	var une: Dictionary = ctx.numero.une
	var col_w := (INT - 48.0) / 3.0
	var large := col_w * 2.0 + 24.0
	var x3 := MARGE + large + 24.0
	# Petites fenêtres : textes au plancher de 12 px, lignes plus hautes ; moins de rencontres pour tenir sans défiler.
	var droite := y + _programme(feuille, ctx, x3, y, col_w, 5 if C.px(17) >= C.plancher else 3) + 14.0
	droite = _signatures(feuille, ctx, x3, droite, col_w)
	# Le texte d'abord, mesuré sous la photo : elle prend la hauteur laissée par la colonne de droite.
	var h_texte := 125.0
	var h_photo := clampf(droite - y - h_texte - 40.0, 300.0, 620.0)
	_image(feuille, str(une.image), Rect2(MARGE, y, large, h_photo), true, "UneImage")
	_zone(feuille, Rect2(MARGE, y, large, h_photo), func(): _ouvrir(ctx, une), "RevueUnePhoto", "Ouvrir l'article : " + str(une.titre))
	var hy := y + h_photo + 6.0
	hy += _t(feuille, MARGE, hy, large, _legende(une), _police_texte(400), 15, ENCRE_2, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.2, "UneLegende") + 4
	_filet(feuille, MARGE, hy, large, 1, FILET)
	hy += 12
	var gauche := hy
	for k in (une.corps as Array).size():
		if k == 0 and str(une.corps[0]).length() >= 120: gauche += _lettrine(feuille, MARGE, gauche, col_w, str(une.corps[0]), 25.0)
		elif k == 0: gauche += _t(feuille, MARGE, gauche, col_w - 20, str(une.corps[0]), _police_texte(400), 30, ENCRE, HORIZONTAL_ALIGNMENT_LEFT, 0, 1.3, "UneCorps1") + 10
		else: gauche += _t(feuille, MARGE, gauche, col_w, str(une.corps[k]), _police_texte(400), 22, ENCRE, HORIZONTAL_ALIGNMENT_LEFT, 0, 1.34) + 10
	var jn: Dictionary = une.get("journaliste", {})
	var x2 := MARGE + col_w + 24.0
	_filet(feuille, x2, hy, col_w, 4)
	var cite := hy + 12
	cite += _t(feuille, x2, cite, col_w, "« %s »" % str(une.citation), _police_titre(700), 34, ENCRE, HORIZONTAL_ALIGNMENT_LEFT, 0, 1.15, "UneCitation") + 4
	cite += _t(feuille, x2, cite, col_w, ("%s, %s" % [str(jn.get("name", "")), str(jn.get("outlet", ""))]).to_upper(), C.BOLD, 17, ENCRE_2, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.2)
	_zone(feuille, Rect2(x2, hy, col_w, cite - hy), func(): _ouvrir(ctx, une), "RevueCitation", "Ouvrir l'article : " + str(une.titre))
	var fin := maxf(droite, maxf(gauche, cite)) + 14.0
	_filet_v(feuille, x3 - 12, y, fin - y - 14.0)
	return fin

static func _manchette_media(feuille: Control, ctx: Dictionary, j: Dictionary, x: float, y: float, droite: bool) -> void:
	var genre := str(j.genre)
	var kick: String = {"radio": "RADIO", "hebdomadaire": "HEBDOMADAIRE"}.get(genre, "QUOTIDIEN")
	_t(feuille, x, y - 2, 440, kick, C.BOLD, 13, ENCRE_2, HORIZONTAL_ALIGNMENT_RIGHT if droite else HORIZONTAL_ALIGNMENT_LEFT, 1, 1.2)
	var police: Font = C.BOLD if genre == "radio" else _police_titre(700)
	var nom := str(j.nom).to_upper()
	var taille := 30.0 if genre == "radio" else 25.0
	var largeur := police.get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(taille))).x / C.density
	var h_marque := 34.0
	var l_marque := h_marque * (1.7 if genre == "radio" else 1.0)
	var total := l_marque + 14.0 + largeur + 6.0
	var gx := x if not droite else x + 440.0 - total
	_marque(feuille, genre, gx, y + 24, h_marque, ENCRE)
	_t(feuille, gx + l_marque + 14.0, y + 20, largeur + 8.0, nom, police, taille, ENCRE, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.2, "Media_" + str(j.nom).validate_node_name())
	var zone := Rect2(gx - 6, y - 4, total + 12, 62)
	var nom_media := str(j.nom)
	_zone(feuille, zone, func(): _ouvrir_media(ctx, nom_media), "RevueMedia_" + nom_media.validate_node_name(), "Média : " + nom_media)

## Écusson et nom d'un club de l'article : clic = fiche du club (même navigation que « Dans le monde »).
static func _club_lien(feuille: Control, ctx: Dictionary, id: Variant, x: float, y: float, w: float, sombre: bool = false) -> float:
	var page: Control = ctx.page
	var club: Dictionary = page._target_club(page.app, A._cle_id(id))
	if club.is_empty(): return 0.0
	var h := 52.0
	var nom := G.club_name(club)
	var cr := G.crest(club, C.px(36))
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	feuille.add_child(cr)
	D.place(cr, Rect2(x + 4, y + 8, 36, 36))
	var couleur := Charte.IVOIRE if sombre else ENCRE
	_t(feuille, x + 50, y + 13, w - 56, nom, C.BOLD, 19, couleur, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.15, "ClubNom")
	var cle := A._cle_id(id)
	var bouton := _zone(feuille, Rect2(x, y, w, h), func(): page.open_target(page.app, "club", cle), "RevueClub_" + ("fen_" if sombre else "") + cle.validate_node_name(), "Fiche du club : " + nom, sombre)
	bouton.set_meta("entity_kind", "club")
	return h

## Joueurs nommés dans l'article dont la fiche s'ouvre encore (un joueur parti n'a plus de lien).
static func _joueurs_lies(ctx: Dictionary, a: Dictionary) -> Array:
	var nav: Variant = ctx.app.navigation_controller
	if not is_instance_valid(nav): return []
	return (a.get("joueurs", []) as Array).filter(func(j): return nav.entity_available({"kind": "player", "id": str(j.id)}))

## Portrait et nom d'un joueur de l'article : clic = sa fiche (même navigation que les fiches des autres écrans).
static func _joueur_lien(feuille: Control, ctx: Dictionary, j: Dictionary, x: float, y: float, w: float, sombre: bool = false) -> float:
	var fiche := {}
	for p: Variant in ctx.app.model.get("squad", []):
		if p is Dictionary and str(p.get("id")) == str(j.id): fiche = p
	var portrait := G.portrait_lazy(int(fiche.get("portraitIndex", 0)), C.px(36), fiche)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.custom_minimum_size = Vector2.ZERO
	feuille.add_child(portrait)
	D.place(portrait, Rect2(x + 4, y + 8, 36, 36))
	_t(feuille, x + 50, y + 13, w - 56, str(j.nom), C.BOLD, 19, Charte.IVOIRE if sombre else ENCRE, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.15, "JoueurNom")
	var cible := {"kind": "player", "id": str(j.id)}
	var bouton := _zone(feuille, Rect2(x, y, w, 52), func(): ctx.app.navigation_controller.open_entity(cible), "RevueJoueur_" + ("fen_" if sombre else "") + str(j.id).validate_node_name(), "Fiche du joueur : " + str(j.nom), sombre)
	bouton.set_meta("entity_kind", "player")
	return 52.0

static func _legende(a: Dictionary) -> String:
	var noms: Array = a.get("noms", [])
	if noms.size() > 1: return "%s – %s. Illustration." % [noms[0], noms[1]]
	if noms.size() == 1: return "%s. Illustration." % noms[0]
	return "Illustration."

## Article de la feuille : rubrique, titre en Playfair, photo éventuelle, chapeau, signature ; rend sa hauteur.
static func _article_papier(feuille: Control, ctx: Dictionary, a: Dictionary, x: float, y: float, w: float, avec_image: bool, cle: String) -> float:
	var h := 0.0
	h += _t(feuille, x, y + h, w, str(a.rubrique).to_upper(), C.BOLD, 15, ENCRE_2, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.2, "Rubrique_" + cle) + 2
	h += _t(feuille, x, y + h, w, str(a.titre), _police_titre(800), 31, ENCRE, HORIZONTAL_ALIGNMENT_LEFT, 3, 1.1, "Titre_" + cle) + 8
	if avec_image:
		_image(feuille, str(a.image), Rect2(x, y + h, w, 160), true, "Image_" + cle)
		h += 168
	h += _t(feuille, x, y + h, w, str(a.chapo), _police_texte(450), 18.5, ENCRE, HORIZONTAL_ALIGNMENT_LEFT, 6, 1.32, "Chapo_" + cle) + 8
	var hs := _signature(feuille, ctx, a, x, y + h + 4, 42, cle, w)
	var bloc := Rect2(x, y, w, h)
	_zone(feuille, bloc, func(): _ouvrir(ctx, a), "RevueArticle_" + cle, "Ouvrir l'article : " + str(a.titre))
	return h + 4.0 + hs + 8.0

## Premier paragraphe à lettrine : grande initiale sur trois lignes, texte justifié autour puis pleine largeur.
static func _lettrine(parent: Control, x: float, y: float, w: float, texte: String, taille: float) -> float:
	var premier := texte.substr(0, 1)
	# Pas de lettrine devant un chiffre ou un signe : un « 4 » géant ne se lit pas comme une initiale.
	if texte.length() < 2 or premier.to_upper() == premier.to_lower(): return _t(parent, x, y, w, texte, _police_texte(400), taille, ENCRE, HORIZONTAL_ALIGNMENT_FILL, 0, 1.34) + 10.0
	var police := _police_texte(400)
	var px := maxi(C.plancher, C.px(taille))
	var pas := roundi(px * 1.34)
	var cap_police := _police_titre(900)
	var cap_px := roundi(pas * 3.0 * 0.98)
	var lettre := texte.substr(0, 1).to_upper()
	var cap_w := cap_police.get_string_size(lettre, HORIZONTAL_ALIGNMENT_LEFT, -1, cap_px).x / C.density + 10.0
	var cap := Label.new()
	cap.name = "Lettrine"
	cap.text = lettre
	cap.add_theme_font_override("font", cap_police)
	cap.add_theme_font_size_override("font_size", cap_px)
	cap.add_theme_color_override("font_color", ENCRE)
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.position = Vector2(C.px(x), C.px(y) - cap_police.get_ascent(cap_px) * 0.06 - cap_px * 0.12)
	cap.size = Vector2(C.px(cap_w), cap_px * 1.4)
	parent.add_child(cap)
	var reste := texte.substr(1)
	var para := TextParagraph.new()
	para.width = float(C.px(w - cap_w))
	para.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	para.add_string(reste, police, px)
	var n := para.get_line_count()
	var coupe := reste.length()
	if n > 3: coupe = para.get_line_range(2).y
	var tete := reste.substr(0, coupe).strip_edges()
	var queue := reste.substr(coupe).strip_edges()
	var h := _t(parent, x + cap_w, y, w - cap_w, tete, police, taille, ENCRE, HORIZONTAL_ALIGNMENT_FILL, 0, 1.34, "LettrineTexte")
	h = maxf(h, 3.0 * pas / C.density)
	if not queue.is_empty():
		h += _t(parent, x, y + h, w, queue, police, taille, ENCRE, HORIZONTAL_ALIGNMENT_FILL, 0, 1.34, "LettrineSuite")
	return h + 10.0

# ---- L'Historique ---------------------------------------------------------------------------------------------------------
## Choix 46 de Léo (mélange validé du 07/12/2026) : les archives se lisent comme un vrai journal. À gauche le kiosque de la
## région (médias, signatures, part de chaque rubrique) ; à droite l'en-tête « Les archives » (recherche, rubriques), la bande des
## semaines et la page de la semaine choisie : la une et sa photo, deux articles, puis la colonne « En kiosque » du numéro en cours.
## Recherche, média et rubrique portent sur toutes les archives ; `page` est la semaine choisie (0 = la plus récente).
## Petite fenêtre (densité < 0,75) : sans la colonne « En kiosque », sans dates ni médias secondaires (maquette 1280).

## Feuille + en-tête de Compétitions ≤ 1240 unités (hauteur minimale de la page) : aucun défilement, même en 1280 × 720.
const HAUT_FEUILLE := 1000.0
const PAPIER_CARTE := Color("fbf7ec")
const ROUGE_KIOSQUE := Color("b8432f")
const ORDRE_RUBRIQUES := ["Match", "Terrain", "Mercato", "Le club", "Affiche", "Classement", "Infirmerie", "Coulisses"]
const COULEURS_RUBRIQUES := {"Match": Color("c0392b"), "Terrain": Color("1f7a5a"), "Mercato": Color("7b4fb0"), "Le club": Color("1f5fa0"),
	"Affiche": Color("1f5fa0"), "Classement": Color("8a5d10"), "Infirmerie": Color("b8432f"), "Coulisses": Color("4a5a66")}

static func _couleur_rubrique(r: String) -> Color:
	return COULEURS_RUBRIQUES.get(r, ENCRE_2)

## « 12 sept. » : la date courte sans le jour de la semaine.
static func _jour_mois(d: String) -> String:
	var morceaux := Donnees.date_courte(d).split(" ")
	return " ".join(morceaux.slice(1)) if morceaux.size() > 1 else ""

## Largeur d'un texte sur une ligne, en unités du gabarit (plancher de 12 px compris).
static func _largeur(texte: String, police: Font, taille: float) -> float:
	return police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(taille))).x / C.density

## Hauteur que prendrait `_t` pour ce texte, sans rien poser.
static func _haut(texte: String, police: Font, taille: float, w: float, max_lignes: int = 0, ratio: float = 1.25) -> float:
	var px := maxi(C.plancher, C.px(taille))
	var n := _lignes(police, texte, px, float(C.px(w)))
	if max_lignes > 0: n = mini(n, max_lignes)
	return n * float(roundi(px * ratio)) / C.density

## Pastille arrondie (nombre, score) ; rend sa largeur.
static func _pastille(parent: Control, x: float, y: float, h: float, texte: String, fond: Color, encre: Color, taille: float = 18.0, nom: String = "") -> float:
	var w := maxf(h, _largeur(texte, C.BOLD, taille) + h * 0.8)
	var rond := D.rect(parent, Rect2(x, y, w, h), fond, ceili(h / 2.0))
	if not nom.is_empty(): rond.name = nom
	var ht := _haut(texte, C.BOLD, taille, w, 1, 1.2)
	_t(parent, x, y + (h - ht) / 2.0, w, texte, C.BOLD, taille, encre, HORIZONTAL_ALIGNMENT_CENTER, 1, 1.2)
	return w

static func _historique(page: Control, ctx: Dictionary) -> float:
	var etat: Dictionary = ctx.etat
	var archives: Array = ctx.archives
	var tous: Array = []
	for s: Dictionary in archives: tous.append_array(s.articles)
	ctx["lecture"] = tous
	var dense := C.dense()
	var y0 := HAUT + 66.0
	var feuille := _feuille(page, y0, "RevueArchives")
	feuille.size.y = C.px(HAUT_FEUILLE)
	var p := 28.0
	var kw := 400.0 if dense else 430.0
	_kiosque_gauche(feuille, ctx, tous, Rect2(p, 18, kw, HAUT_FEUILLE - 36))
	_filet_v(feuille, p + kw + 20, 18, HAUT_FEUILLE - 36)
	var rx := p + kw + 40.0
	var rw := W - p - rx
	ctx["zone_droite"] = Rect2(rx, 0, rw, HAUT_FEUILLE)
	# En-tête : saison, « Les archives », recherche, nombre d'articles, rubriques.
	var saison := G.season_label(ctx.numero.saison) if str(ctx.numero.saison) != "" else ""
	if not dense: _t(feuille, rx, 12, 500, "SAISON %s" % saison, C.BOLD, 16, ENCRE_2, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.2, "ArchivesSaison")
	var titre_w := _largeur("Les archives", _police_titre(900), 58) + 12.0
	_t(feuille, rx, 30, titre_w, "Les archives", _police_titre(900), 58, ENCRE, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.15, "ArchivesTitre")
	var sx := rx + titre_w + 24.0
	var sw := 420.0 if dense else 520.0
	var champ := LineEdit.new()
	champ.name = "RevueRecherche"
	champ.placeholder_text = "Rechercher un titre"
	champ.text = str(etat.get("recherche", ""))
	champ.clear_button_enabled = true
	champ.add_theme_font_override("font", _police_texte(400))
	champ.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(22)))
	champ.add_theme_color_override("font_color", ENCRE)
	champ.add_theme_color_override("font_placeholder_color", Color(ENCRE, 0.55))
	champ.add_theme_color_override("caret_color", ENCRE)
	champ.add_theme_color_override("clear_button_color", ENCRE)
	champ.add_theme_color_override("clear_button_color_pressed", ENCRE_2)
	var sc := StyleBoxFlat.new()
	sc.bg_color = Color(ENCRE, 0.06)
	sc.border_color = Color(ENCRE, 0.32)
	sc.set_border_width_all(maxi(1, C.px(2)))
	sc.set_corner_radius_all(Charte.RAYON_PILULE)
	sc.content_margin_left = C.px(24)
	sc.content_margin_right = C.px(12)
	var sf := sc.duplicate() as StyleBoxFlat
	sf.border_color = ENCRE
	champ.add_theme_stylebox_override("normal", sc)
	champ.add_theme_stylebox_override("read_only", sc)
	champ.add_theme_stylebox_override("focus", sf)
	feuille.add_child(champ)
	D.place(champ, C.reach_rect(Rect2(sx, 40, sw, 54)))
	ctx["compte_x"] = sx + sw + 14.0
	_rubriques(feuille, ctx, tous, rx + rw)
	var tenir := Control.new()
	tenir.name = "RevueArchivesContenu"
	tenir.mouse_filter = Control.MOUSE_FILTER_IGNORE
	feuille.add_child(tenir)
	var dessiner := func():
		for e in tenir.get_children():
			tenir.remove_child(e)
			e.queue_free()
		_dessiner_archives(feuille, tenir, ctx)
	champ.text_changed.connect(func(t: String):
		etat["recherche"] = t
		etat["page"] = 0
		dessiner.call())
	dessiner.call()
	return y0 + HAUT_FEUILLE + 10.0

## Pastilles des rubriques présentes dans les archives, alignées à droite de l'en-tête : un clic garde la rubrique, un second l'ôte.
static func _rubriques(feuille: Control, ctx: Dictionary, tous: Array, droite: float) -> void:
	var etat: Dictionary = ctx.etat
	var presentes: Array = []
	for r: String in ORDRE_RUBRIQUES:
		if tous.any(func(a: Dictionary): return str(a.rubrique) == r): presentes.append(r)
	for a: Dictionary in tous:
		if not presentes.has(str(a.rubrique)): presentes.append(str(a.rubrique))
	var choisie := str(etat.get("type", ""))
	var x := droite
	for i in range(presentes.size() - 1, -1, -1):
		var r := str(presentes[i])
		var lib := r.to_upper()
		var w := _largeur(lib, C.BOLD, 16) + 50.0
		x -= w
		var couleur := _couleur_rubrique(r)
		var on := choisie == r
		D.rect(feuille, Rect2(x, 46, w, 40), couleur if on else Color(0, 0, 0, 0), 20, couleur)
		D.rect(feuille, Rect2(x + 14, 62, 9, 9), Charte.PAPIER if on else couleur, 5)
		_t(feuille, x + 30, 46 + (40 - _haut(lib, C.BOLD, 16, w, 1, 1.2)) / 2.0, w - 34, lib, C.BOLD, 16, Charte.PAPIER if on else couleur, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.2)
		var garder := r
		var basculer := func():
			etat["type"] = "" if str(etat.get("type", "")) == garder else garder
			etat["page"] = 0
			ctx.app._render(false)
		_zone(feuille, Rect2(x, 46, w, 40), basculer, "RevueType_" + r.validate_node_name(), "Rubrique : " + r)
		x -= 10.0

## Colonne de gauche : les médias de la région (clic = leurs seuls articles), les signatures, la part de chaque rubrique.
static func _kiosque_gauche(feuille: Control, ctx: Dictionary, tous: Array, zone: Rect2) -> void:
	var dense := C.dense()
	var etat: Dictionary = ctx.etat
	var filtre := str(etat.get("filtre", ""))
	var par_media := {}
	var par_auteur := {}
	for a: Dictionary in tous:
		var jn: Dictionary = a.get("journaliste", {})
		var o := str(jn.get("outlet", ""))
		if not o.is_empty(): par_media[o] = int(par_media.get(o, 0)) + 1
		var k := str(jn.get("id", "")) if str(jn.get("id", "")) != "" else str(jn.get("name", ""))
		if not k.is_empty(): par_auteur[k] = int(par_auteur.get(k, 0)) + 1
	var gens: Array = ctx.gens
	var compte_de := func(g: Dictionary) -> int: return int(par_auteur.get(str(g.id) if str(g.id) != "" else str(g.name), 0))
	var medias: Array = []
	for g: Dictionary in gens:
		if not str(g.outlet).is_empty() and not medias.has(str(g.outlet)): medias.append(str(g.outlet))
	for o: Variant in par_media.keys():
		if not medias.has(str(o)): medias.append(str(o))
	medias.sort_custom(func(a, b): return int(par_media.get(a, 0)) > int(par_media.get(b, 0)) or (int(par_media.get(a, 0)) == int(par_media.get(b, 0)) and str(a) < str(b)))
	var x := zone.position.x
	var y := zone.position.y
	var w := zone.size.x - 10.0
	for o: String in medias.slice(0, 2):
		var hc := 64.0 if dense else 166.0
		var choisi := filtre == o
		# Pile de journaux : deux feuilles décalées sous la carte.
		D.rect(feuille, Rect2(x + 8, y + 8, w, hc), Color("e9e0ca"), 10, Color(ENCRE, 0.12))
		D.rect(feuille, Rect2(x + 4, y + 4, w, hc), Color("efe7d3"), 10, Color(ENCRE, 0.14))
		D.rect(feuille, Rect2(x, y, w, hc), PAPIER_CARTE, 10, ENCRE if choisi else Color(ENCRE, 0.16))
		var garder := o
		var basculer := func():
			etat["filtre"] = "" if str(etat.get("filtre", "")) == garder else garder
			etat["page"] = 0
			ctx.app._render(false)
		_zone(feuille, Rect2(x, y, w, hc), basculer, "RevueFiltre_" + o.validate_node_name(), "Média : " + o)
		var genre := Donnees.genre_du_media(o)
		var lm := 28.0 * (1.7 if genre == "radio" else 1.0)
		_marque(feuille, genre, x + 16, y + 18, 28, ENCRE)
		var pw := _pastille(feuille, x + w - 16 - maxf(40.0, _largeur(str(int(par_media.get(o, 0))), C.BOLD, 20) + 32.0), y + 14, 36, str(int(par_media.get(o, 0))), ENCRE if int(par_media.get(o, 0)) > 0 else Color(ENCRE, 0.12), Charte.PAPIER if int(par_media.get(o, 0)) > 0 else ENCRE, 20)
		_t(feuille, x + 16 + lm + 10, y + 16, w - 32 - lm - 10 - pw - 8, o.to_upper(), C.BOLD, 22, ENCRE, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.2, "Media_" + o.validate_node_name())
		if dense:
			y += hc + 22.0
			continue
		var kick: String = {"radio": "RADIO", "hebdomadaire": "HEBDOMADAIRE"}.get(genre, "QUOTIDIEN")
		_t(feuille, x + 16, y + 60, w - 32, kick, C.BOLD, 15, ENCRE_2, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.2)
		# Les journalistes du média et leur nombre d'articles archivés : clic = leur fiche.
		var cx := x + 16
		for g: Dictionary in gens.filter(func(gg: Dictionary): return str(gg.outlet) == o).slice(0, 3):
			var n := int(compte_de.call(g))
			var lw := 44.0 + 8.0 + maxf(34.0, _largeur(str(n), C.BOLD, 18) + 27.0) + 10.0
			if cx + lw > x + w - 10: break
			D.rect(feuille, Rect2(cx, y + 98, lw, 54), Color(ENCRE, 0.07), 27)
			_silhouette(feuille, g, Rect2(cx + 5, y + 103, 44, 44))
			_pastille(feuille, cx + 57, y + 108, 34, str(n), ENCRE if n > 0 else Color(ENCRE, 0.12), Charte.PAPIER if n > 0 else ENCRE, 18)
			var gg := g
			_zone(feuille, Rect2(cx, y + 98, lw, 54), func(): _ouvrir_journaliste(ctx, gg), "RevueArchAuteur_" + str(g.id).validate_node_name(), "Journaliste : " + str(g.name))
			cx += lw + 10.0
		y += hc + 22.0
	# Signatures : tous les journalistes de la région, les plus lus d'abord.
	var bas_sig := zone.end.y - (0.0 if dense else 96.0)
	_t(feuille, x, y, w, "SIGNATURES", C.BOLD, 16, ENCRE_2, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.2)
	y += 28.0
	var tries := gens.duplicate()
	tries.sort_custom(func(a: Dictionary, b: Dictionary): return int(compte_de.call(a)) > int(compte_de.call(b)) or (int(compte_de.call(a)) == int(compte_de.call(b)) and str(a.name) < str(b.name)))
	var pas := 56.0 if dense else 66.0
	for g: Dictionary in tries:
		if y + pas > bas_sig: break
		var n := int(compte_de.call(g))
		_silhouette(feuille, g, Rect2(x, y + (pas - 44.0) / 2.0, 44, 44))
		var npw := maxf(34.0, _largeur(str(n), C.BOLD, 18) + 27.0)
		_pastille(feuille, x + w - npw, y + (pas - 34.0) / 2.0, 34, str(n), ENCRE if n > 0 else Color(ENCRE, 0.12), Charte.PAPIER if n > 0 else ENCRE, 18)
		var tw := w - 56 - npw - 10
		if dense:
			_t(feuille, x + 56, y + (pas - _haut("A", C.BOLD, 19, tw, 1, 1.15)) / 2.0, tw, str(g.name).to_upper(), C.BOLD, 19, ENCRE, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.15)
		else:
			_t(feuille, x + 56, y + 10, tw, str(g.name).to_upper(), C.BOLD, 19, ENCRE, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.15)
			_t(feuille, x + 56, y + 34, tw, str(g.outlet), _police_texte(400), 15, ENCRE_2, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.2)
		_filet(feuille, x, y + pas - 1, w, 1, Color(ENCRE, 0.14))
		var gg := g
		_zone(feuille, Rect2(x, y, w, pas - 2), func(): _ouvrir_journaliste(ctx, gg), "RevueArchSignature_" + str(g.id).validate_node_name(), "Journaliste : " + str(g.name))
		y += pas
	if dense or tous.is_empty(): return
	# Part de chaque rubrique dans les archives de la saison.
	var compte := {}
	for a: Dictionary in tous: compte[str(a.rubrique)] = int(compte.get(str(a.rubrique), 0)) + 1
	var rubs: Array = ORDRE_RUBRIQUES.filter(func(r: String): return compte.has(r))
	for r: Variant in compte.keys():
		if not rubs.has(r): rubs.append(r)
	var yb := zone.end.y - 80.0
	_t(feuille, x, yb, w, "PAR RUBRIQUE", C.BOLD, 16, ENCRE_2, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.2)
	D.rect(feuille, Rect2(x, yb + 30, w, 14), Color(ENCRE, 0.08), 7)
	var bx := x
	for r: Variant in rubs:
		var part := w * int(compte[r]) / float(tous.size())
		D.rect(feuille, Rect2(bx, yb + 30, part, 14), _couleur_rubrique(str(r)), 0)
		bx += part
	var lx := x
	var pas_l := w / maxf(1.0, rubs.size())
	for r: Variant in rubs:
		var lib := "%s %d" % [str(r).to_upper(), int(compte[r])]
		D.rect(feuille, Rect2(lx, yb + 60, 9, 9), _couleur_rubrique(str(r)), 5)
		_t(feuille, lx + 14, yb + 52, pas_l - 16, lib, C.BOLD, 15, _couleur_rubrique(str(r)), HORIZONTAL_ALIGNMENT_LEFT, 1, 1.2)
		lx += pas_l

## Redessine le nombre d'articles, la bande des semaines et la page de la semaine choisie (vidé avant chaque frappe de recherche).
static func _dessiner_archives(feuille: Control, tenir: Control, ctx: Dictionary) -> float:
	var etat: Dictionary = ctx.etat
	var dense := C.dense()
	var zd: Rect2 = ctx.zone_droite
	var rx := zd.position.x
	var rw := zd.size.x
	var archives: Array = Donnees.filtrer(ctx.archives, str(etat.get("filtre", "")), str(etat.get("recherche", "")), str(etat.get("type", "")))
	var page_i := clampi(int(etat.get("page", 0)), 0, maxi(0, archives.size() - 1))
	etat["page"] = page_i
	var total := 0
	for s: Dictionary in archives: total += (s.articles as Array).size()
	_pastille(tenir, float(ctx.compte_x), 44, 46, str(total), ENCRE, Charte.PAPIER, 22, "ArchivesNombre")
	var y := 118.0
	_filet(tenir, rx, y, rw, 4)
	_filet(tenir, rx, y + 7, rw, 1.5)
	y += 16.0
	_bande_semaines(tenir, ctx, archives, page_i, Rect2(rx, y, rw, 60))
	y += 66.0
	_filet(tenir, rx, y, rw, 1.5)
	y += 16.0
	var bas := HAUT_FEUILLE - 22.0
	var kq_w := 0.0 if dense else 330.0
	if not dense:
		var kx := rx + rw - kq_w
		_filet_v(tenir, kx - 20, y, bas - y)
		_en_kiosque(tenir, ctx, Rect2(kx, y, kq_w, bas - y))
	var pw := rw - (0.0 if dense else kq_w + 40.0)
	if total == 0:
		_t(tenir, rx, y + 60, pw, "Aucun article archivé.", _police_texte(500), 28, ENCRE_2, HORIZONTAL_ALIGNMENT_CENTER, 1, 1.25, "ArchivesVide")
		return HAUT_FEUILLE
	var s: Dictionary = archives[page_i]
	var liste: Array = s.articles
	var une_w := pw if liste.size() == 1 else roundf((pw - 40.0) * 0.57)
	_une_archive(tenir, ctx, liste[0], s, Rect2(rx, y, une_w, bas - y))
	if liste.size() > 1:
		var mx := rx + une_w + 40.0
		var mw := pw - une_w - 40.0
		_filet_v(tenir, mx - 20, y, bas - y)
		var n := mini(liste.size() - 1, 2)
		var hh := (bas - y - (n - 1) * 28.0) / n
		for k in n:
			var yy := y + k * (hh + 28.0)
			if k > 0: _filet(tenir, mx, yy - 14, mw, 1, FILET)
			_article_archive(tenir, ctx, liste[1 + k], s, 1 + k, Rect2(mx, yy, mw, hh))
	return HAUT_FEUILLE

## Bande des semaines : les plus anciennes à gauche ; la semaine choisie en noir avec son nombre d'articles ; au bout, le numéro
## en kiosque (clic = le Journal). Flèches : semaine précédente ou suivante.
static func _bande_semaines(parent: Control, ctx: Dictionary, archives: Array, page_i: int, zone: Rect2) -> void:
	var etat: Dictionary = ctx.etat
	var dense := C.dense()
	var n := archives.size()
	var choisir := func(i: int):
		etat["page"] = clampi(i, 0, maxi(0, n - 1))
		ctx.app._render(false)
	var yz := zone.position.y + 4.0
	var anc := _fleche(parent, Rect2(zone.position.x, yz, 52, 52), "‹", page_i < n - 1, func(): choisir.call(page_i + 1), "RevueArchivesAnciennes", "Semaine précédente")
	var rec := _fleche(parent, Rect2(zone.end.x - 52, yz, 52, 52), "›", page_i > 0, func(): choisir.call(page_i - 1), "RevueArchivesRecentes", "Semaine suivante")
	anc.set_meta("revue_fleche", true)
	rec.set_meta("revue_fleche", true)
	var x0 := zone.position.x + 62.0
	var x1 := zone.end.x - 62.0
	var numero := int(ctx.numero.numero)
	var lib_k := "S%d" % numero
	var lib_k2 := "KIOSQUE"
	var kiosque_w := _largeur(lib_k, C.BOLD, 22) + 10.0 + _largeur(lib_k2, C.BOLD, 15) + 36.0
	var kr := Rect2(x1 - kiosque_w, yz, kiosque_w, 52)
	D.rect(parent, kr, Color(0, 0, 0, 0), 8, ROUGE_KIOSQUE)
	var hk := _haut(lib_k, C.BOLD, 22, kiosque_w, 1, 1.2)
	_t(parent, kr.position.x + 18, yz + (52 - hk) / 2.0, kiosque_w, lib_k, C.BOLD, 22, ROUGE_KIOSQUE, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.2)
	_t(parent, kr.position.x + 18 + _largeur(lib_k, C.BOLD, 22) + 10.0, yz + (52 - _haut(lib_k2, C.BOLD, 15, 200, 1, 1.2)) / 2.0, 200, lib_k2, C.BOLD, 15, ROUGE_KIOSQUE, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.2)
	_zone(parent, kr, func(): _vers_journal(ctx), "RevueSemaineKiosque", "Numéro de la semaine")
	if n == 0: return
	var largeur := kr.position.x - 10.0 - x0
	var visibles := 6 if dense else 8
	var fin := maxi(0, page_i - int(visibles / 2.0))
	var debut := mini(n - 1, fin + visibles - 1)
	fin = maxi(0, debut - visibles + 1)
	var nb := debut - fin + 1
	var poids := 1.9
	# Peu de semaines : des cases de taille normale, serrées à gauche (pas d'étirement sur toute la bande).
	var unite := minf(largeur / (nb - 1 + poids), 190.0)
	var x := x0
	for i in range(debut, fin - 1, -1):
		var s: Dictionary = archives[i]
		var on := i == page_i
		var cw := unite * (poids if on else 1.0) - 6.0
		var r := Rect2(x, yz, cw, 52)
		if on: D.rect(parent, r, ENCRE, 8)
		var lib := "S%d" % int(s.numero)
		var date := _jour_mois(str(s.date)).to_upper()
		var nbr := str((s.articles as Array).size())
		var w1 := _largeur(lib, C.BOLD, 22)
		var w2 := _largeur(date, C.BOLD, 14) + 8.0
		var w3 := maxf(30.0, _largeur(nbr, C.BOLD, 16) + 24.0) + 8.0 if on else 0.0
		if (dense and not on) or w1 + w2 + w3 > cw - 12.0: w2 = 0.0
		var tx := x + (cw - w1 - w2 - w3) / 2.0
		var encre := Charte.PAPIER if on else ENCRE
		_t(parent, tx, yz + (52 - _haut(lib, C.BOLD, 22, w1 + 4, 1, 1.2)) / 2.0, w1 + 4, lib, C.BOLD, 22, encre, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.2, "Semaine_%d" % int(s.numero))
		if w2 > 0.0: _t(parent, tx + w1 + 8.0, yz + (52 - _haut(date, C.BOLD, 14, w2, 1, 1.2)) / 2.0 + 1.0, w2, date, C.BOLD, 14, Color(encre, 0.7), HORIZONTAL_ALIGNMENT_LEFT, 1, 1.2)
		if on: _pastille(parent, tx + w1 + w2 + 8.0, yz + 11, 30, nbr, Charte.PAPIER, ENCRE, 16)
		var ii := i
		_zone(parent, r, func(): choisir.call(ii), "RevueSemaine_%d" % int(s.numero), "Semaine %d" % int(s.numero))
		x += cw + 6.0

## Rubrique dans son bandeau de couleur, puis la date ; rend la hauteur.
static func _kick(parent: Control, a: Dictionary, x: float, y: float) -> float:
	var lib := str(a.rubrique).to_upper()
	var w := _largeur(lib, C.BOLD, 17) + 18.0
	D.rect(parent, Rect2(x, y, w, 30), _couleur_rubrique(str(a.rubrique)), 3)
	_t(parent, x, y + (30 - _haut(lib, C.BOLD, 17, w, 1, 1.2)) / 2.0, w, lib, C.BOLD, 17, Charte.PAPIER, HORIZONTAL_ALIGNMENT_CENTER, 1, 1.2)
	var d := str(a.date_courte).to_upper()
	_t(parent, x + w + 12.0, y + (30 - _haut(d, C.BOLD, 16, 300, 1, 1.2)) / 2.0, 300, d, C.BOLD, 16, ENCRE_2, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.2)
	return 30.0

## Écussons et score d'un compte rendu (notre club d'abord, V/D/N de notre point de vue) ; `x` est le bord droit si `droite`.
## Rend la largeur posée (0 sans score).
static func _score(parent: Control, ctx: Dictionary, a: Dictionary, x: float, y: float, h: float, droite: bool, cadre: bool) -> float:
	var r: Dictionary = a.get("resultat", {})
	var sc: Variant = r.get("score")
	var paire: Variant = r.get("pair")
	if not sc is Array or (sc as Array).size() < 2 or not paire is Array or (paire as Array).size() < 2: return 0.0
	var nous := A._cle_id(ctx.app.model.get("club", {}).get("id", "-"))
	var k := 1 if A._cle_id(paire[1]) == nous else 0
	var pa := int(A._n(sc[k]))
	var pb := int(A._n(sc[1 - k]))
	var texte := "%d-%d" % [pa, pb]
	var fond := Color(ENCRE, 0.1)
	var encre := ENCRE
	if A._cle_id(paire[k]) == nous:
		texte = ("V " if pa > pb else "D " if pa < pb else "N ") + texte
		fond = Color("2f7d4a") if pa > pb else Color("c0392b") if pa < pb else Color("8a5d10")
		encre = Charte.PAPIER
	var page: Control = ctx.page
	var cs := h * 0.78
	var taille := h * 0.42
	var pw := maxf(h, _largeur(texte, C.BOLD, taille) + h * 0.8)
	var marge := 12.0 if cadre else 0.0
	var total := marge + cs + 8.0 + pw + 8.0 + cs + marge
	var x0 := x - total if droite else x
	if cadre: D.rect(parent, Rect2(x0, y, total, h), Charte.PAPIER, 0)
	var cx := x0 + marge
	for j in 2:
		var club: Dictionary = page._target_club(page.app, A._cle_id(paire[k if j == 0 else 1 - k]))
		if not club.is_empty():
			var cr := G.crest(club, C.px(cs))
			cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			parent.add_child(cr)
			D.place(cr, Rect2(cx, y + (h - cs) / 2.0, cs, cs))
		cx += cs + 8.0
		if j == 0:
			_pastille(parent, cx, y + (h - h * 0.72) / 2.0, h * 0.72, texte, fond, encre, taille)
			cx += pw + 8.0
	return total

## La une de la semaine : rubrique, grand titre, photo tramée avec le score, chapeau, signature.
static func _une_archive(parent: Control, ctx: Dictionary, a: Dictionary, s: Dictionary, zone: Rect2) -> void:
	var x := zone.position.x
	var y := zone.position.y
	var w := zone.size.x
	var bas := zone.end.y
	var kk := "%d_0" % int(s.numero)
	var yy := y + _kick(parent, a, x, y) + 8.0
	# Titre et chapeau en entier (jamais coupés en pleine phrase) : c'est la photo qui prend la place restante.
	yy += _t(parent, x, yy, w, str(a.titre), _police_titre(800), 54, ENCRE, HORIZONTAL_ALIGNMENT_LEFT, 0, 1.08, "ArchTitre_" + kk) + 12.0
	var y_sig := bas - 54.0
	var chapo := str(a.chapo)
	var hc := _haut(chapo, _police_texte(400), 24, w, 0, 1.3)
	var y_chapo := y_sig - 10.0 - hc
	_t(parent, x, y_chapo, w, chapo, _police_texte(400), 24, ENCRE, HORIZONTAL_ALIGNMENT_LEFT, 0, 1.3, "ArchChapo_" + kk)
	var img_h := y_chapo - 12.0 - yy
	if img_h >= 120.0:
		_image(parent, str(a.get("image", "")), Rect2(x, yy, w, img_h), true, "ArchImage_" + kk)
		_score(parent, ctx, a, x, yy + img_h - 66.0, 66.0, false, true)
	_zone(parent, Rect2(x, y, w, y_chapo + hc - y), func(): _ouvrir(ctx, a), "RevueArchive_" + kk, "Ouvrir l'article : " + str(a.titre))
	_signature(parent, ctx, a, x, y_sig, 44, "arch_" + kk, minf(w, 620.0))

## Article secondaire de la semaine : rubrique, titre, photo, chapeau (grande fenêtre), signature et score.
static func _article_archive(parent: Control, ctx: Dictionary, a: Dictionary, s: Dictionary, j: int, zone: Rect2) -> void:
	var dense := C.dense()
	var x := zone.position.x
	var y := zone.position.y
	var w := zone.size.x
	var bas := zone.end.y
	var kk := "%d_%d" % [int(s.numero), j]
	var yy := y + _kick(parent, a, x, y) + 6.0
	yy += _t(parent, x, yy, w, str(a.titre), _police_titre(800), 32, ENCRE, HORIZONTAL_ALIGNMENT_LEFT, 0, 1.1, "ArchTitre_" + kk) + 8.0
	# Petite fenêtre : nom et média au plancher de 12 px, la signature remonte pour rester dans la feuille.
	var y_sig := bas - (64.0 if dense else 52.0)
	var hc := 0.0
	# Chapeau en entier ou pas du tout (petite fenêtre) : jamais coupé en pleine phrase.
	if not dense:
		hc = _haut(str(a.chapo), _police_texte(400), 18, w, 0, 1.3)
		_t(parent, x, y_sig - 6.0 - hc, w, str(a.chapo), _police_texte(400), 18, ENCRE, HORIZONTAL_ALIGNMENT_LEFT, 0, 1.3, "ArchChapo_" + kk)
	var y_ch := y_sig - 6.0 - hc
	var img_h := y_ch - 8.0 - yy
	if img_h >= 70.0: _image(parent, str(a.get("image", "")), Rect2(x, yy, w, img_h), true, "ArchImage_" + kk)
	_zone(parent, Rect2(x, y, w, y_ch - y), func(): _ouvrir(ctx, a), "RevueArchive_" + kk, "Ouvrir l'article : " + str(a.titre))
	var sw := _score(parent, ctx, a, x + w, y_sig + 6.0, 40.0, true, false)
	_signature(parent, ctx, a, x, y_sig, 40, "arch_" + kk, w - sw - 16.0, false)

## Colonne « En kiosque » : les premiers titres du numéro en cours (clic = l'article), puis le bouton du Journal.
static func _en_kiosque(parent: Control, ctx: Dictionary, zone: Rect2) -> void:
	var n: Dictionary = ctx.numero
	var x := zone.position.x
	var y := zone.position.y
	var w := zone.size.x
	var bas := zone.end.y
	D.rect(parent, Rect2(x, y, w, 40), ROUGE_KIOSQUE, 0)
	var hb := _haut("EN KIOSQUE", C.BOLD, 20, w, 1, 1.2)
	_t(parent, x + 12, y + (40 - hb) / 2.0, w / 2.0, "EN KIOSQUE", C.BOLD, 20, Charte.PAPIER, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.2)
	_t(parent, x + w / 2.0, y + (40 - hb) / 2.0, w / 2.0 - 12.0, "SEM. %d" % int(n.numero), C.BOLD, 20, Charte.PAPIER, HORIZONTAL_ALIGNMENT_RIGHT, 1, 1.2)
	var ordre: Array = n.get("ordre", [])
	var y_btn := bas - 54.0
	var items := ordre.slice(0, 3)
	var top := y + 52.0
	var hh := (y_btn - 14.0 - top) / maxf(1.0, items.size())
	for k in items.size():
		var a: Dictionary = items[k]
		var ty := top + k * hh
		_t(parent, x, ty + 10, w - 80, str(a.rubrique).to_upper(), C.BOLD, 15, _couleur_rubrique(str(a.rubrique)), HORIZONTAL_ALIGNMENT_LEFT, 1, 1.2)
		var cx := x + w
		var page: Control = ctx.page
		for c: Variant in (a.get("clubs", []) as Array).slice(0, 2):
			var club: Dictionary = page._target_club(page.app, A._cle_id(c))
			if club.is_empty(): continue
			cx -= 32.0
			var cr := G.crest(club, C.px(28))
			cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			parent.add_child(cr)
			D.place(cr, Rect2(cx, ty + 6, 28, 28))
		var ht := _t(parent, x, ty + 40, w, str(a.titre), _police_titre(800), 25, ENCRE, HORIZONTAL_ALIGNMENT_LEFT, 0, 1.12, "KiosqueTitre_%d" % k)
		var cible := a
		_zone(parent, Rect2(x, ty, w, 40 + ht), func(): _article(ctx, cible, ordre), "RevueKiosque_%d" % k, "Ouvrir l'article : " + str(a.titre))
		if ty + 40 + ht + 8 + 52 <= ty + hh: _signature(parent, ctx, a, x, ty + 40 + ht + 8, 34, "kiosque_%d" % k, w, false)
		if k < items.size() - 1: _filet(parent, x, ty + hh - 1, w, 1, Color(ENCRE, 0.3))
	var br := Rect2(x, y_btn, w, 50)
	D.rect(parent, br, ENCRE, 25)
	var lib := "Journal · %d" % ordre.size()
	_t(parent, x, y_btn + (50 - _haut(lib, C.BOLD, 22, w, 1, 1.2)) / 2.0, w, lib, C.BOLD, 22, Charte.PAPIER, HORIZONTAL_ALIGNMENT_CENTER, 1, 1.2, "KiosqueJournal")
	_zone(parent, br, func(): _vers_journal(ctx), "RevueKiosqueJournal", "Le Journal de la semaine", true)

static func _vers_journal(ctx: Dictionary) -> void:
	ctx.etat["vue"] = "journal"
	ctx.etat["page"] = 0
	ctx.app._render(false)

static func _fleche(parent: Control, zone: Rect2, glyphe: String, actif: bool, action: Callable, id: String, aide: String) -> Button:
	var b := Button.new()
	b.name = id
	b.text = glyphe
	b.disabled = not actif
	b.focus_mode = Control.FOCUS_ALL if actif else Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = aide
	b.accessibility_name = aide
	b.set_meta("immersive_style_applied", true)
	for etat: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(ENCRE, {"normal": 0.0, "hover": 0.08, "pressed": 0.14, "focus": 0.0, "disabled": 0.0}[etat])
		style.set_corner_radius_all(maxi(3, C.px(8)))
		style.border_color = ENCRE if etat != "disabled" else Color(ENCRE, 0.25)
		style.set_border_width_all(maxi(1, C.px(2)))
		b.add_theme_stylebox_override(etat, style)
	for cle in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(cle, ENCRE)
	b.add_theme_color_override("font_disabled_color", Color(ENCRE, 0.3))
	b.add_theme_font_override("font", C.EXTRA_BOLD)
	b.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(30)))
	b.pressed.connect(action)
	parent.add_child(b)
	D.place(b, C.reach_rect(zone))
	return b

# ---- Petites fenêtres -----------------------------------------------------------------------------------------------------

static func _ouvrir_media(ctx: Dictionary, nom: String) -> void:
	# Un média ouvre sa fenêtre de signatures : ses journalistes et leurs articles.
	var gens: Array = ctx.gens.filter(func(g): return g.outlet == nom)
	if gens.is_empty(): return
	_ouvrir_journaliste(ctx, gens[0])

static func _tous_articles(ctx: Dictionary) -> Array:
	var out: Array = []
	out.append_array(ctx.numero.ordre)
	for s: Dictionary in ctx.archives: out.append_array(s.articles)
	return out

static func _article(ctx: Dictionary, a: Dictionary, lecture: Array) -> void:
	var page: Control = ctx.page
	var lw := 1340.0
	# Première passe hors de l'arbre pour mesurer le texte : la fenêtre prend la hauteur de son contenu.
	var bas := _mesurer_article(ctx, a, lecture, lw)
	# Petite fenêtre : un article trop long perd ses derniers chiffres (jamais sa fin), plutôt que de passer sous la navigation.
	while bas > 950.0 and (a.corps as Array).size() > 3:
		var court := a.duplicate()
		court.corps = (a.corps as Array).duplicate()
		court.corps.remove_at(court.corps.size() - 2)
		var bas_court := _mesurer_article(ctx, court, lecture, lw)
		if bas_court >= bas: break  # c'est la colonne de gauche qui fait la hauteur
		a = court
		bas = bas_court
	# Seul article du numéro : aucun pied (précédent, suivant) à loger.
	var lh := clampf(bas + (150.0 if lecture.size() > 1 else 36.0), 620.0, 1060.0)
	var jn: Dictionary = a.get("journaliste", {})
	var fond := Fenetre.ouvrir(page, "RevueArticle", str(a.rubrique).to_upper(), "globe", lw, lh)
	_composer_article(fond, ctx, a, lecture, lw, lh, true)
	_voile_plein(page, "RevueArticle")
	# Média à droite, à côté de la croix
	var genre := Donnees.genre_du_media(str(jn.get("outlet", "")))
	var nom_media := str(jn.get("outlet", "")).to_upper()
	var f_media: Font = C.BOLD if genre == "radio" else _police_titre(700)
	var tm := 26.0
	var wm := f_media.get_string_size(nom_media, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(tm))).x / C.density
	var mx := lw - 128.0 - wm
	_marque(fond, genre, mx - 52.0, 26, 30, Charte.IVOIRE)
	_t(fond, mx, 28, wm + 10, nom_media, f_media, tm, Charte.IVOIRE, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.2, "ArticleMedia")
	var eligibles: Array = ctx.numero.eligibles
	if Donnees.cle_lecture(a) in eligibles: ContinuerArrivee.marquer_journal(ctx.app, [a], eligibles)

static func _mesurer_article(ctx: Dictionary, a: Dictionary, lecture: Array, lw: float) -> float:
	var essai := Control.new()
	var bas := _composer_article(essai, ctx, a, lecture, lw, 0.0, false)
	essai.free()
	return bas

## Pose le titre, la signature, le chapeau, la photo et le texte de l'article dans `fond` ; rend le bas du contenu.
## `avec_nav` : ajoute aussi la navigation (précédent, suivant, à lire aussi) au pied de la fenêtre de hauteur `lh`.
static func _composer_article(fond: Control, ctx: Dictionary, a: Dictionary, lecture: Array, lw: float, lh: float, avec_nav: bool) -> float:
	var jn: Dictionary = a.get("journaliste", {})
	var marge := 44.0
	var y := 92.0
	_filet(fond, 0, y - 4, lw, 1, Color(Charte.IVOIRE, 0.08))
	y += 18
	var ht := _titre_une_ligne(fond, marge, y, lw - 2 * marge, str(a.titre).to_upper(), Charte.TITRE_FICHE, 80, 50, Charte.IVOIRE, "ArticleTitre")
	y += ht + 12
	_filet(fond, marge, y, lw - 2 * marge, 3, Charte.IVOIRE)
	y += 14
	if not jn.is_empty():
		_silhouette(fond, jn, Rect2(marge, y, 58, 58), true)
		var tnom := _t(fond, marge + 72, y + 2, 700, "PAR " + str(jn.get("name", "")).to_upper(), C.BOLD, 24, Charte.IVOIRE, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.15, "ArticleSignature")
		var nom_w := C.BOLD.get_string_size("PAR " + str(jn.get("name", "")).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(24))).x / C.density
		_filet(fond, marge + 72, y + 2 + tnom - 3, nom_w, 2, Charte.IVOIRE)
		_t(fond, marge + 72, y + 4 + tnom, 700, str(jn.get("outlet", "")), _police_texte(400), 19, Charte.IVOIRE_2, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.2)
		_zone(fond, Rect2(marge, y, 560, 62), func(): _ouvrir_journaliste(ctx, jn), "ArticleJournaliste", "Journaliste : " + str(jn.get("name", "")), true)
	_t(fond, lw - marge - 520, y + 2, 520, str(a.date_courte), _police_texte(400), 21, Charte.IVOIRE, HORIZONTAL_ALIGNMENT_RIGHT, 1, 1.2)
	if a.has("semaine"):
		var saison := G.season_label(ctx.numero.saison) if str(ctx.numero.saison) != "" else ""
		_t(fond, lw - marge - 520, y + 34, 520, ("SEMAINE %d · %s" % [int(a.semaine), saison]).trim_suffix(" · "), C.BOLD, 15, Charte.IVOIRE_2, HORIZONTAL_ALIGNMENT_RIGHT, 1, 1.2)
	y += 72
	_filet(fond, marge, y, lw - 2 * marge, 1, Color(Charte.IVOIRE, 0.22))
	y += 16
	y += _t(fond, marge, y, lw - 2 * marge, str(a.chapo), _police_texte(650), 28, Charte.IVOIRE, HORIZONTAL_ALIGNMENT_LEFT, 0, 1.28, "ArticleChapo") + 18
	# Article d'une phrase : photo pleine largeur, puis le texte et les deux clubs côte à côte.
	if (a.corps as Array).size() == 1 and str(a.corps[0]).length() < 120:
		var pleine := lw - 2 * marge
		_image(fond, str(a.image), Rect2(marge, y, pleine, 340), false, "ArticleImage")
		y += 356.0
		y += _t(fond, marge, y, pleine, str(a.corps[0]), _police_texte(400), 30, Color("ebe6d6"), HORIZONTAL_ALIGNMENT_LEFT, 0, 1.35) + 14.0
		_filet(fond, marge, y, pleine, 1, Color(Charte.IVOIRE, 0.22))
		y += 12.0
		var xc := marge
		for kc in mini(2, a.clubs.size()):
			_club_lien(fond, ctx, a.clubs[kc], xc, y, 420.0, true)
			xc += 440.0
		for j: Dictionary in _joueurs_lies(ctx, a).slice(0, 1): _joueur_lien(fond, ctx, j, xc, y, 360.0, true)
		y += 56.0
		if avec_nav: _pied_article(fond, ctx, a, lecture, lw, lh, marge)
		return y
	var iw := 360.0
	var h_image := 290.0
	_image(fond, str(a.image), Rect2(marge, y, iw, h_image), false, "ArticleImage")
	var h_leg := _t(fond, marge, y + h_image + 6, iw, _legende(a), _police_texte(400), 15, Charte.IVOIRE_2, HORIZONTAL_ALIGNMENT_LEFT, 2, 1.25)
	var cx := marge + iw + 34.0
	var cw := lw - marge - cx
	var cy := y
	var corps: Array = a.corps
	if corps.size() > 0: cy += _lettrine_sombre(fond, cx, cy, cw, str(corps[0]), 22.0)
	for k in range(1, corps.size()):
		cy += _t(fond, cx, cy, cw, str(corps[k]), _police_texte(400), 22, Color("ebe6d6"), HORIZONTAL_ALIGNMENT_LEFT, 0, 1.4) + 10
	# Sous la photo : les clubs, puis les joueurs nommés par l'article ; clic = leur fiche.
	var yc := y + h_image + 6.0 + h_leg + 6.0
	for kc in mini(2, a.clubs.size()): yc += _club_lien(fond, ctx, a.clubs[kc], marge, yc, iw, true)
	for j: Dictionary in _joueurs_lies(ctx, a).slice(0, 2):
		if yc + 52.0 > 950.0: break
		yc += _joueur_lien(fond, ctx, j, marge, yc, iw, true)
	var bas := maxf(cy, yc)
	if not avec_nav: return bas
	_pied_article(fond, ctx, a, lecture, lw, lh, marge)
	return bas

static func _pied_article(fond: Control, ctx: Dictionary, a: Dictionary, lecture: Array, lw: float, lh: float, marge: float) -> void:
	# Navigation : précédent, suivant, rang ; à lire aussi
	var idx := -1
	for k in lecture.size():
		if lecture[k].cle == a.cle: idx = k
	var by := lh - 100.0
	if idx >= 0 and lecture.size() > 1:
		var aller := func(d: int): _article(ctx, lecture[posmod(idx + d, lecture.size())], lecture)
		_bouton_nav(fond, Rect2(marge, by, 60, 52), "‹", func(): aller.call(-1), "ArticlePrecedent", "Article précédent")
		_bouton_nav(fond, Rect2(marge + 68, by, 60, 52), "›", func(): aller.call(1), "ArticleSuivant", "Article suivant")
		D.text(fond, marge + 146, by + 36, "%d / %d" % [idx + 1, lecture.size()], 24, Charte.IVOIRE_2, 700, 100)
		var lx := lw - marge
		var autres: Array = []
		for k in range(1, lecture.size()):
			var cand: Dictionary = lecture[posmod(idx + k, lecture.size())]
			autres.append(cand)
			if autres.size() == 2: break
		autres.reverse()
		for n in autres.size():
			var cand: Dictionary = autres[n]
			var lbw := 480.0
			lx -= lbw
			_t(fond, lx + 16, by - 6, lbw - 30, "À LIRE AUSSI", C.BOLD, 14, Charte.IVOIRE_2, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.1)
			_t(fond, lx + 16, by + 14, lbw - 30, str(cand.titre), _police_titre(700), 19, Charte.IVOIRE, HORIZONTAL_ALIGNMENT_LEFT, 2, 1.15)
			_filet_v(fond, lx, by - 4, 62, Color(Charte.IVOIRE, 0.25))
			var cible := cand
			_zone(fond, Rect2(lx, by - 4, lbw - 6, 62), func(): _article(ctx, cible, lecture), "ArticleLireAussi%d" % n, "Lire : " + str(cand.titre), true)
			lx -= 14.0

## Le voile de la petite fenêtre couvre toute la page (la feuille dépasse le gabarit 2248 × 1230 en petites fenêtres).
static func _voile_plein(page: Control, nom: String) -> void:
	var voile := page.find_child(nom + "Voile", true, false) as Control
	if voile != null: voile.size = Vector2(maxf(voile.size.x, page.size.x), maxf(voile.size.y, page.size.y))

static func _lettrine_sombre(parent: Control, x: float, y: float, w: float, texte: String, taille: float) -> float:
	# Même mise en page que la feuille, en crème sur l'anthracite.
	var avant := parent.get_child_count()
	var h := _lettrine(parent, x, y, w, texte, taille)
	for k in range(avant, parent.get_child_count()):
		var e := parent.get_child(k)
		if e is Label:
			var ancien: Color = (e as Label).get_theme_color("font_color")
			if ancien == ENCRE: (e as Label).add_theme_color_override("font_color", Color("ebe6d6") if e.name != "Lettrine" else Charte.IVOIRE)
	return h

static func _bouton_nav(parent: Control, zone: Rect2, glyphe: String, action: Callable, id: String, aide: String) -> void:
	var b := Button.new()
	b.name = id
	b.text = glyphe
	b.focus_mode = Control.FOCUS_ALL
	b.tooltip_text = aide
	b.accessibility_name = aide
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.set_meta("immersive_style_applied", true)
	for etat: String in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Charte.PANNEAU_3 if etat != "hover" else Charte.PANNEAU_2
		style.set_corner_radius_all(Charte.RAYON_CARTE)
		style.border_color = Charte.IVOIRE
		if etat == "focus": style.set_border_width_all(2)
		b.add_theme_stylebox_override(etat, style)
	for cle in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(cle, Charte.IVOIRE)
	b.add_theme_font_override("font", C.EXTRA_BOLD)
	b.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(34)))
	b.pressed.connect(action)
	parent.add_child(b)
	D.place(b, C.reach_rect(zone))

## Fiche d'un journaliste : portrait, média, genre d'articles, sujets suivis, et ses articles (clic = l'article).
static func _ouvrir_journaliste(ctx: Dictionary, jn: Dictionary) -> void:
	var page: Control = ctx.page
	var g := Donnees.journaliste_de(ctx.gens, jn)
	var lw := 1000.0
	var tous := _tous_articles(ctx)
	var siens: Array = []
	var vus := {}
	for a: Dictionary in tous:
		var j: Dictionary = a.get("journaliste", {})
		if (str(j.get("id", "")) != "" and str(j.get("id", "")) == str(g.id)) or str(j.get("name", "")) == str(g.name):
			if vus.has(a.cle): continue
			vus[a.cle] = true
			siens.append(a)
	var lignes := mini(siens.size(), 6)
	var lh := 330.0 + maxf(1.0, float(lignes)) * 74.0
	var fond := Fenetre.ouvrir(page, "RevueJournaliste", "LA PLUME", "people", lw, lh)
	_voile_plein(page, "RevueJournaliste")
	_silhouette(fond, g, Rect2(36, 96, 150, 150), true)
	var nom_h := _t(fond, 214, 98, lw - 250, str(g.name).to_upper(), Charte.TITRE_FICHE, 50, Charte.IVOIRE, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.1, "JournalisteNom")
	_t(fond, 214, 104 + nom_h, lw - 250, str(g.outlet), _police_texte(450), 26, Charte.IVOIRE_2, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.2, "JournalisteMedia")
	var py := 104 + nom_h + 44.0
	var etiquettes: Array[String] = []
	if STYLES.has(str(g.style)): etiquettes.append(str(STYLES[str(g.style)]))
	for s: Variant in g.get("specialites", []):
		var brut := str(s).replace("_", " ")
		var lab: String = SPECIALITES.get(str(s), brut.substr(0, 1).to_upper() + brut.substr(1))
		if not etiquettes.has(lab) and etiquettes.size() < 5: etiquettes.append(lab)
	var px := 214.0
	for e: String in etiquettes:
		var pw := C.BOLD.get_string_size(e, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(20))).x / C.density + 28.0
		if px + pw > lw - 36: break
		var pastille := D.rect(fond, Rect2(px, py, pw, 34), Charte.PANNEAU_3, 17)
		pastille.name = "JournalistePastille"
		D.text(pastille, pw / 2.0, 25, e, 20, Charte.IVOIRE, 700, pw, HORIZONTAL_ALIGNMENT_CENTER)
		px += pw + 8.0
	var ay := 276.0
	D.line(fond, Vector2(36, ay - 14), Vector2(lw - 36, ay - 14), Charte.FILET)
	if siens.is_empty():
		D.text(fond, 36, ay + 40, "Pas encore d'article cette saison.", 24, Charte.IVOIRE_2, 500, lw - 72)
	for k in lignes:
		var a: Dictionary = siens[k]
		var ry := ay + k * 74.0
		var carte := D.rect(fond, Rect2(36, ry, lw - 72, 64), Charte.PANNEAU_3, Charte.RAYON_CARTE)
		carte.name = "JournalisteArticle%d" % k
		_t(carte, 24, 8, lw - 72 - 48, str(a.titre), _police_titre(700), 22, Charte.IVOIRE, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.15)
		_t(carte, 24, 36, 700, ("%s · %s" % [str(a.rubrique), str(a.date_courte)]).to_upper(), C.BOLD, 15, Charte.IVOIRE_2, HORIZONTAL_ALIGNMENT_LEFT, 1, 1.2)
		var cible := a
		var lecture := siens
		var ouvrir := func(): _article(ctx, cible, lecture)
		_zone(carte, Rect2(0, 0, lw - 72, 64), ouvrir, "JournalisteArticleLien%d" % k, "Lire : " + str(a.titre), true)
