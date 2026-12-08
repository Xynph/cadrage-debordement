extends RefCounted
## Récap de la saison passée : socle des outils de pose (polices, textes, formes, notes, pictogrammes) à la toise de la maquette de Léo (30/11/2026, 2560 × 1440), mis à
## l'échelle de l'écran (`k` = 0,75 en 1920 × 1080). Toutes les positions et tailles passées ici sont en unités de la
## maquette ; les textes ne sont jamais coupés (la taille baisse jusqu'à tenir dans leur case).
## Exemple : `var o := Outils.new(0.75); o.texte(page, "LA SAISON", o.ANTON, 150, Charte.CREME, 72, 130)`.

const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/game_skin.gd")
const Banque = preload("res://ui/banque_images.gd")
const Notation = preload("res://ui/notation_staff.gd")

const ANTON = Charte.TITRE_FICHE
const BARLOW = Charte.TITRE_EXTRA
const BARLOW_GRAS = Charte.TITRE_GRAS
const DM = Charte.TEXTE
## Bandeaux du haut et du bas, verre posé sur les photos, page de bulletin (couleurs de la maquette).
const BANDEAU := Color(0.024, 0.043, 0.047, 0.97)
const VERRE := Color(0.031, 0.059, 0.063, 0.82)
const NUIT_PHOTO := Color(0.02, 0.039, 0.043)
const ETAPE := Color(0.086, 0.125, 0.129, 0.9)
const POINT_FAIT := Color("26302f")
const POINT_BORD := Color("3a4645")
const CONTOUR := Color("6d7a75")
## Notes-lettres : A vert, B citron, C rouge, D rouge foncé (toujours avec la lettre écrite).
const LETTRE_A := Color("7fbf7a")
const LETTRE_B := Color("d4e35c")
const LETTRE_C := Color("d9634f")
const LETTRE_D := Color("a3392b")
## Pictogrammes (tracés 24 × 24 au trait).
const ICONES := {
	"maison": "M3 10.5 12 3l9 7.5V21H3z M9.5 21v-6h5v6",
	"bus": "M6 3h12a2 2 0 0 1 2 2v12H4V5a2 2 0 0 1 2-2z M4 11h16 M7 17v3 M17 17v3 M7.5 14h1 M15.5 14h1",
	"trophee": "M8 21h8 M12 16v5 M7 3h10v6a5 5 0 0 1-10 0z M7 5H4a3 3 0 0 0 3 5 M17 5h3a3 3 0 0 1-3 5",
	"check": "M5 12.5l4.5 4.5L19 7",
	"etoile": "M12 3l2.7 5.6 6.1.9-4.4 4.3 1 6.1L12 17l-5.4 2.9 1-6.1-4.4-4.3 6.1-.9z",
	"piece": "M4 6c0-1.7 3.6-3 8-3s8 1.3 8 3-3.6 3-8 3-8-1.3-8-3z M4 6v6c0 1.7 3.6 3 8 3s8-1.3 8-3V6 M4 12v6c0 1.7 3.6 3 8 3s8-1.3 8-3v-6",
	"gens": "M9 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8z M2 21v-1a7 7 0 0 1 14 0v1 M16 3.5a4 4 0 0 1 0 7.5 M22 21v-1a6 6 0 0 0-4-5.7",
	"bouclier": "M12 3l8 3v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V6z M8.5 12l2.5 2.5 4.5-4.5",
	"alerte": "M12 3 2 20h20z M12 9v5 M12 17h.01",
	"croix": "M12 5v14 M5 12h14",
	"fermer": "M6 6l12 12 M18 6L6 18",
	"calendrier": "M4 6h16v15H4z M4 10h16 M8 3v5 M16 3v5",
	"toque": "M2 9l10-5 10 5-10 5z M6 11v5c3 2 9 2 12 0v-5",
	"contrat": "M6 3h9l4 4v14H6z M14 3v5h5 M9 13h7 M9 17h5",
	"droite": "M4 12h16 M14 6l6 6-6 6",
	"gauche": "M20 12H4 M10 6l-6 6 6 6",
	"souris": "M12 2.5a6 6 0 0 1 6 6v7a6 6 0 0 1-12 0v-7a6 6 0 0 1 6-6z M12 6.5v4",
	"haut": "M12 20V4 M6 10l6-6 6 6",
	"bas": "M12 4v16 M6 14l6 6 6-6",
	"egal": "M5 9h14 M5 15h14",
	"monde": "M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18z M3 12h18 M12 3c2.5 2.5 3.5 5.5 3.5 9s-1 6.5-3.5 9 M12 3c-2.5 2.5-3.5 5.5-3.5 9s1 6.5 3.5 9",
}
const MASQUE := "shader_type canvas_item;
uniform vec4 region = vec4(0.0, 0.0, 1.0, 1.0);
void fragment() {
	vec2 p = (UV - region.xy) / region.zw - 0.5;
	float d = length(p) - 0.5;
	float aa = max(fwidth(d), 0.001);
	COLOR.a *= 1.0 - smoothstep(-aa, aa, d);
}"
const PHOTO := "shader_type canvas_item;
uniform float saturation = 0.85;
uniform float lumiere = 0.8;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float gris = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(mix(vec3(gris), c.rgb, saturation) * lumiere, c.a);
}"
static var _polices := {}
static var _pictos := {}
static var _shaders := {}

var k := 1.0

func _init(echelle: float = 1.0) -> void:
	k = echelle

func px(v: float) -> int:
	return int(round(v * k))

func pf(v: float) -> float:
	return v * k

# --- Polices et textes ---

## Plus petite police affichée, en pixels réels (13 px à 1080p : décision de Léo, lisibilité).
const PLANCHER_PX := 13

## Police avec espacement des lettres (px réels) et/ou italique simulé ; mise en cache.
static func police(base: Font, espacement: int = 0, italique: bool = false) -> Font:
	if espacement == 0 and not italique: return base
	var cle := "%s|%d|%s" % [base.resource_path, espacement, italique]
	if _polices.has(cle): return _polices[cle]
	var f := FontVariation.new()
	f.base_font = base
	if espacement != 0: f.set_spacing(TextServer.SPACING_GLYPH, espacement)
	if italique: f.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.18, 1), Vector2.ZERO)
	_polices[cle] = f
	return f

## Largeur d'un texte en unités de la maquette.
func largeur(txt: String, base: Font, taille: float, esp: float = 0.0) -> float:
	var t := maxi(1, px(taille))
	return police(base, px(esp)).get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x / k

## Hauteur de ligne d'une police en unités de la maquette.
func hauteur(base: Font, taille: float) -> float:
	return base.get_height(maxi(1, px(taille))) / k

## Texte posé en (x, y) (haut de la ligne). `w` > 0 : case de cette largeur (alignement `align`) où la taille baisse
## jusqu'à ce que le texte tienne. Renvoie le Label.
func texte(parent: Node, txt: String, base: Font, taille: float, couleur: Color, x: float, y: float, w: float = 0.0,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, esp: float = 0.0, italique: bool = false) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := maxi(PLANCHER_PX, px(taille))
	var f := police(base, px(esp), italique)
	if w > 0.0:
		while t > PLANCHER_PX and f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x > pf(w): t -= 1
		# Au plancher et toujours trop long : coupé proprement par « … » (jamais une police illisible).
		if f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x > pf(w):
			while txt.length() > 1 and f.get_string_size(txt + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, t).x > pf(w): txt = txt.substr(0, txt.length() - 1)
			txt = txt.strip_edges() + "…"
	# Police posée avant le texte : sinon la taille minimale est calculée avec la police par défaut et le Label grandit.
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", t)
	l.add_theme_color_override("font_color", couleur)
	l.text = txt
	l.horizontal_alignment = align
	var large := pf(w) if w > 0.0 else f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x + 2.0
	var y_reel := pf(y)
	# Texte centré verticalement sur une hauteur de ligne voulue quand la taille a baissé.
	if t != px(taille): y_reel += (f.get_height(px(taille)) - f.get_height(t)) * 0.5
	l.position = Vector2(pf(x), y_reel)
	l.size = Vector2(large, f.get_height(t))
	parent.add_child(l)
	l.size = Vector2(large, f.get_height(t))
	return l

## Texte sur photo : ombre douce pour rester lisible sans voile fort.
func ombre_texte(l: Label) -> Label:
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", maxi(1, px(4)))
	l.add_theme_constant_override("shadow_outline_size", maxi(1, px(10)))
	return l

## Texte sur plusieurs lignes dans une case (w, lignes max) : la taille baisse jusqu'à tenir en `lignes` lignes.
func paragraphe(parent: Node, txt: String, base: Font, taille: float, couleur: Color, x: float, y: float, w: float,
		lignes: int = 2, italique: bool = false) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var f := police(base, 0, italique)
	var t := maxi(PLANCHER_PX, px(taille))
	while t > PLANCHER_PX and f.get_multiline_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, pf(w), t).y > f.get_height(t) * lignes + 1.0: t -= 1
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", t)
	l.add_theme_color_override("font_color", couleur)
	l.text = txt
	l.position = Vector2(pf(x), pf(y))
	l.size = Vector2(pf(w), f.get_multiline_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, pf(w), t).y)
	parent.add_child(l)
	return l

# --- Formes ---

func boite(parent: Node, x: float, y: float, w: float, h: float, nom: String = "") -> Control:
	var c := Control.new()
	if not nom.is_empty(): c.name = nom
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.position = Vector2(pf(x), pf(y))
	c.size = Vector2(pf(w), pf(h))
	parent.add_child(c)
	return c

## Aplat arrondi (rayon de la charte, en unités de la maquette) ; ombre de la charte seulement sur panneau et carte.
func aplat(parent: Node, x: float, y: float, w: float, h: float, couleur: Color, rayon: float = 0.0, ombre: bool = false,
		bord: Color = Color.TRANSPARENT, epaisseur: float = 0.0) -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = couleur
	st.draw_center = couleur.a > 0.0
	st.set_corner_radius_all(px(rayon) if rayon < 900 else 9999)
	st.anti_aliasing = true
	if bord.a > 0.0 and epaisseur > 0.0:
		st.border_color = bord
		st.set_border_width_all(maxi(1, px(epaisseur)))
	if ombre: Charte.ombrer_droit(st)
	p.add_theme_stylebox_override("panel", st)
	p.position = Vector2(pf(x), pf(y))
	p.size = Vector2(pf(w), pf(h))
	parent.add_child(p)
	return p

## Rond plein (centre, diamètre).
func rond(parent: Node, cx: float, cy: float, d: float, couleur: Color, bord: Color = Color.TRANSPARENT, epaisseur: float = 0.0) -> Panel:
	return aplat(parent, cx - d * 0.5, cy - d * 0.5, d, d, couleur, 999, false, bord, epaisseur)

## Filet horizontal.
func filet(parent: Node, x: float, y: float, w: float, couleur: Color = Charte.FILET) -> void:
	var r := ColorRect.new()
	r.color = couleur
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.position = Vector2(pf(x), pf(y))
	r.size = Vector2(pf(w), maxf(1.0, pf(1)))
	parent.add_child(r)

## Pilule (pictogramme facultatif) posée en (x, y), ou finissant en x si `droite`. Renvoie sa largeur (maquette).
func pilule(parent: Node, x: float, y: float, txt: String, fond: Color, encre: Color, taille: float = 21.0, icone_nom: String = "",
		h: float = 40.0, droite: bool = false, base: Font = DM) -> float:
	var pad := h * 0.4
	var ico := taille * 0.95 if not icone_nom.is_empty() else 0.0
	var w := pad * 2.0 + largeur(txt, base, taille) + (ico + taille * 0.4 if ico > 0.0 else 0.0)
	var x0 := x - w if droite else x
	aplat(parent, x0, y, w, h, fond, 999)
	var tx := x0 + pad
	if ico > 0.0:
		icone(parent, icone_nom, tx, y + (h - ico) * 0.5, ico, encre)
		tx += ico + taille * 0.4
	texte(parent, txt, base, taille, encre, tx, y + (h - hauteur(base, taille)) * 0.5)
	return w

## Voile d'une couleur de donnée sur le fond (pilule teintée : fond 16 %, texte franc).
static func voile(couleur: Color, alpha: float = 0.16) -> Color:
	return Color(couleur, alpha)

## Fond d'une pilule posée sur une photo : la teinte assombrie, presque opaque (lisible sans voile fort).
static func sur_photo(couleur: Color) -> Color:
	return Color(couleur.darkened(0.72), 0.92)

## Barre de jauge (rail + remplissage), fraction 0..1.
func barre(parent: Node, x: float, y: float, w: float, h: float, frac: float, couleur: Color, rail: Color = Charte.PANNEAU_3) -> void:
	if rail.a > 0.0: aplat(parent, x, y, w, h, rail, 999)
	var f := clampf(frac, 0.0, 1.0)
	if f > 0.0: aplat(parent, x, y, maxf(h, w * f), h, couleur, 999)

# --- Notes ---

static func couleur_lettre(note: String) -> Color:
	match note.left(1):
		"A": return LETTRE_A
		"B": return LETTRE_B
		"C": return LETTRE_C
	return LETTRE_D

static func encre_lettre(note: String) -> Color:
	return Charte.CREME if note.left(1) == "D" else Charte.ENCRE

## Note-lettre ronde (A+ … D) centrée en (cx, cy) ; `anneau` : cercle fin autour (en-tête du bulletin).
func lettre(parent: Node, cx: float, cy: float, d: float, note: String, anneau: bool = false, fond: Color = Color.TRANSPARENT) -> Control:
	var teinte := couleur_lettre(note) if fond.a <= 0.0 else fond
	if anneau: rond(parent, cx, cy, d * 1.1, Color.TRANSPARENT, teinte, maxf(2.0, d * 0.02))
	var disque := rond(parent, cx, cy, d, teinte)
	var encre := encre_lettre(note) if fond.a <= 0.0 else Charte.CREME
	var base := note.left(1)
	var suite := note.substr(1)
	var tb := d * 0.6 if suite.is_empty() else d * 0.56
	var wb := largeur(base, ANTON, tb)
	var ts := tb * 0.8
	var ws := largeur(suite, ANTON, ts) if not suite.is_empty() else 0.0
	var x0 := (d - wb - ws) * 0.5
	var hb := hauteur(ANTON, tb)
	texte(disque, base, ANTON, tb, encre, x0, (d - hb) * 0.5)
	if not suite.is_empty(): texte(disque, suite, ANTON, ts, encre, x0 + wb, d * 0.5 - hauteur(ANTON, ts) * 0.5 - tb * 0.03)
	return disque

## Pastille de note de match (sur 10, virgule) aux couleurs du barème de Léo.
func note_match(parent: Node, x: float, y: float, note: Variant, w: float = 56.0, h: float = 34.0, taille: float = 23.0) -> void:
	if not (note is float or note is int):
		texte(parent, "—", BARLOW, taille, Charte.IVOIRE_3, x, y + (h - hauteur(BARLOW, taille)) * 0.5, w, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var n := float(note)
	aplat(parent, x, y, w, h, Charte.couleur_note(n), 6)
	texte(parent, virgule(n), BARLOW, taille, Charte.encre_note(n), x, y + (h - hauteur(BARLOW, taille)) * 0.5, w, HORIZONTAL_ALIGNMENT_CENTER)

## Case de note générale (sur 100) aux couleurs du barème des attributs.
func note_cent(parent: Node, x: float, y: float, valeur: Variant, w: float = 66.0, h: float = 40.0, taille: float = 26.0) -> void:
	aplat(parent, x, y, w, h, Charte.couleur_attribut(valeur), 6)
	texte(parent, str(int(valeur)), BARLOW, taille, Charte.ENCRE, x, y + (h - hauteur(BARLOW, taille)) * 0.5, w, HORIZONTAL_ALIGNMENT_CENTER)

## Lettre du staff (E- à S+) dans un aplat de sa couleur : même gabarit que `note_cent`, jamais un chiffre du moteur.
func lettre_cent(parent: Node, x: float, y: float, indice: int, w: float = 66.0, h: float = 40.0, taille: float = 26.0) -> void:
	aplat(parent, x, y, w, h, Notation.couleur(indice), 6)
	texte(parent, Notation.texte_lettre(indice), BARLOW, taille, Notation.couleur_texte(indice), x, y + (h - hauteur(BARLOW, taille)) * 0.5, w, HORIZONTAL_ALIGNMENT_CENTER)

## Pictogramme au trait (ICONES), à la taille voulue.
func icone(parent: Node, nom: String, x: float, y: float, taille: float, couleur: Color, epaisseur: float = 2.0) -> TextureRect:
	var r := TextureRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.position = Vector2(pf(x), pf(y))
	r.size = Vector2(pf(taille), pf(taille))
	var cote := maxi(8, px(taille) * 2)
	var cle := "%s|%d|%s|%s" % [nom, cote, couleur.to_html(), epaisseur]
	if not _pictos.has(cle) and ICONES.has(nom):
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path d="%s" fill="none" stroke="#%s" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round"/></svg>' % [ICONES[nom], couleur.to_html(false), epaisseur]
		var img := Image.new()
		if img.load_svg_from_string(svg, cote / 24.0) == OK: _pictos[cle] = ImageTexture.create_from_image(img)
	r.texture = _pictos.get(cle)
	r.modulate.a = couleur.a
	parent.add_child(r)
	return r

## Nombre à virgule (« 7,4 »).
static func virgule(valeur: float, decimales: int = 1) -> String:
	return (("%." + str(decimales) + "f") % valeur).replace(".", ",")
