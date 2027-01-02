extends "res://ui/contextual/recap_saison_socle.gd"
## Récap de la saison passée : outils de pose, suite du socle (recap_saison_socle.gd) : écussons, portraits, photos
## voilées, zones cliquables et formats (montants, rangs, noms). Mêmes unités de la maquette (2560 × 1440).

# --- Images ---

## Écusson du club (sans lettres sous 140 px, règle de la charte).
func ecusson(parent: Node, x: float, y: float, taille: float, club: Variant) -> Control:
	var donnees: Dictionary = club if club is Dictionary else {}
	var sans_lettres := _badge_sans_lettres(donnees, px(taille)) if taille < 140.0 else null
	var c: Control
	if sans_lettres != null:
		var r := TextureRect.new()
		r.texture = sans_lettres
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.tooltip_text = str(donnees.get("name", ""))
		c = r
	else:
		c = G.crest(donnees, px(taille), 1000000.0 if taille < 140.0 else 11.0)
		contenir_sigle(c, float(px(taille)))
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.position = Vector2(pf(x), pf(y))
	c.size = Vector2(pf(taille), pf(taille))
	parent.add_child(c)
	return c

## Part de la largeur de l’écusson (cadre entier, marges comprises : le rond visible fait ~62 %) que le sigle peut occuper sans toucher le bord.
const SIGLE_LARGEUR_MAX := 0.42

## Largeur réelle d'un sigle (police et contour compris) en pixels.
static func largeur_sigle(l: Label) -> float:
	var f := l.get_theme_font("font")
	var t := l.get_theme_font_size("font_size")
	return f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x + 2.0 * l.get_theme_constant("outline_size")

## Réduit le sigle d'un écusson recoloré (« VMX », « WMM ») pour qu'il reste dans le rond, sans le sortir de ses bords.
## La mesure se fait une fois l'écusson dans l'arbre (la police du thème du jeu n'est connue qu'à ce moment).
static func contenir_sigle(ecusson_ctrl: Control, cote: float) -> void:
	var ajuster := func() -> void:
		if not is_instance_valid(ecusson_ctrl): return
		for l: Label in ecusson_ctrl.find_children("*", "Label", true, false):
			var t := l.get_theme_font_size("font_size")
			var w := largeur_sigle(l)
			var max_w := cote * SIGLE_LARGEUR_MAX
			if w > max_w and w > 0.0: l.add_theme_font_size_override("font_size", maxi(8, int(floorf(t * max_w / w))))
	ecusson_ctrl.tree_entered.connect(func() -> void: ajuster.call_deferred(), CONNECT_ONE_SHOT)
	ajuster.call()

## Écusson officiel du championnat (svg) sans ses initiales, pour les petites tailles ; null sans svg lisible.
static var _badges := {}
static func _badge_sans_lettres(club: Dictionary, cote: int) -> Texture2D:
	var slug := str(G.identity(club).get("slug", ""))
	var dossier := ""
	for prefixe: String in ["srp-", "jlo-", "nat-", "champ-"]:
		if slug.begins_with(prefixe): dossier = {"srp-":"pacific", "jlo-":"japan", "nat-":"nationale", "champ-":"champ"}[prefixe]
	if dossier.is_empty() or not str(G.identity(club).get("logoPath", club.get("logoPath", ""))).is_empty(): return null
	var cle := "%s|%d" % [slug, cote]
	if _badges.has(cle): return _badges[cle]
	var chemin := "res://art/%s/badges/%s.svg" % [dossier, slug]
	var svg := FileAccess.get_file_as_string(chemin) if FileAccess.file_exists(chemin) else ""
	var tex: Texture2D = null
	if not svg.is_empty():
		var re := RegEx.create_from_string(r"<text[\s\S]*?</text>")
		svg = re.sub(svg, "", true)
		var hauteur := 110.0
		var vb := RegEx.create_from_string(r'viewBox="[\d.\s-]+ ([\d.]+)"').search(svg)
		if vb != null: hauteur = float(vb.get_string(1))
		var img := Image.new()
		if img.load_svg_from_string(svg, maxf(0.5, cote * 2.0 / hauteur)) == OK: tex = ImageTexture.create_from_image(img)
	_badges[cle] = tex
	return tex

static func _shader(nom: String, code: String) -> Shader:
	if not _shaders.has(nom):
		var s := Shader.new()
		s.code = code
		_shaders[nom] = s
	return _shaders[nom]

## Masque rond sur une image (tient compte d'une planche découpée).
static func arrondir(image: TextureRect) -> void:
	var m := ShaderMaterial.new()
	m.shader = _shader("masque", MASQUE)
	var atlas := image.texture as AtlasTexture
	if atlas != null and atlas.atlas != null:
		var tout := atlas.atlas.get_size()
		m.set_shader_parameter("region", Vector4(atlas.region.position.x / tout.x, atlas.region.position.y / tout.y, atlas.region.size.x / tout.x, atlas.region.size.y / tout.y))
	image.material = m

## Portrait rond d'un joueur (anneau facultatif), en (x, y) coin haut gauche du visage.
func portrait(parent: Node, x: float, y: float, taille: float, joueur: Dictionary, anneau: Color = Color.TRANSPARENT, ep: float = 0.0) -> Control:
	if anneau.a > 0.0 and ep > 0.0: rond(parent, x + taille * 0.5, y + taille * 0.5, taille + ep * 2.0, anneau)
	rond(parent, x + taille * 0.5, y + taille * 0.5, taille, Charte.PANNEAU_3)
	var index := int(joueur.get("portraitIndex", posmod(hash(str(joueur.get("id", ""))), 32)))
	var r := G.portrait(index, px(taille), joueur)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.position = Vector2(pf(x), pf(y))
	r.size = Vector2(pf(taille), pf(taille))
	arrondir(r)
	parent.add_child(r)
	return r

## Photo de la banque (id) ou ressource (res://…), rond, avec anneau.
func photo_ronde(parent: Node, x: float, y: float, taille: float, source: String, anneau: Color = Color.TRANSPARENT, ep: float = 0.0) -> void:
	if anneau.a > 0.0 and ep > 0.0: rond(parent, x + taille * 0.5, y + taille * 0.5, taille + ep * 2.0, anneau)
	rond(parent, x + taille * 0.5, y + taille * 0.5, taille, Charte.PANNEAU_3)
	var tex := image(source)
	if tex == null: return
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.position = Vector2(pf(x), pf(y))
	r.size = Vector2(pf(taille), pf(taille))
	arrondir(r)
	parent.add_child(r)

## Image de la banque (id) ou d'une ressource (chemin res://) ; null si absente (repli sans image).
static func image(source: String) -> Texture2D:
	if source.is_empty(): return null
	if source.begins_with("res://"): return load(source) as Texture2D if ResourceLoader.exists(source) else null
	return Banque.texture(source)

## Plan photo plein cadre, peu voilé (désaturé selon la maquette, jamais teinté) ; sans image : fond nuit uni.
## `cadrage_x` : part de la photo montrée en largeur (0 gauche, 1 droite) ; `nous` : maillots de la photo à la couleur du club.
func photo(parent: Node, x: float, y: float, w: float, h: float, source: String, voile_kind: String = "normal",
		saturation: float = 0.85, cadrage_y: float = 0.5, nom: String = "RecapPhoto", cadrage_x: float = 0.5, nous: Color = Color.TRANSPARENT) -> Control:
	var cadre := boite(parent, x, y, w, h, nom)
	cadre.clip_contents = true
	var fond := ColorRect.new()
	fond.color = NUIT_PHOTO
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.size = cadre.size
	cadre.add_child(fond)
	var tex := image(source)
	if tex != null:
		var r := TextureRect.new()
		r.texture = tex
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_SCALE
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var t := tex.get_size()
		var echelle := maxf(cadre.size.x / t.x, cadre.size.y / t.y)
		r.size = t * echelle
		r.position = Vector2((cadre.size.x - r.size.x) * cadrage_x, (cadre.size.y - r.size.y) * cadrage_y)
		var m := ShaderMaterial.new()
		m.shader = _shader("photo", PHOTO)
		m.set_shader_parameter("saturation", saturation)
		r.material = m
		if nous.a > 0.0: Banque.recolorer(r, source, nous)
		cadre.add_child(r)
	var arrets: Array = {
		"normal": [[0.0, 0.55], [0.28, 0.12], [0.6, 0.18], [1.0, 0.86]],
		"leger": [[0.0, 0.55], [0.3, 0.18], [0.7, 0.18], [1.0, 0.55]],
		"mi": [[0.0, 0.5], [0.45, 0.3], [1.0, 0.55]],
	}.get(voile_kind, [[0.0, 0.55], [1.0, 0.86]])
	_degrade(cadre, arrets, true)
	if voile_kind == "normal": _degrade(cadre, [[0.0, 0.5], [0.55, 0.0], [1.0, 0.0]], false)
	elif voile_kind == "mi": _degrade(cadre, [[0.0, 0.8], [0.3, 0.35], [1.0, 0.2]], false)
	return cadre

func _degrade(cadre: Control, arrets: Array, vertical: bool) -> void:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([])
	g.colors = PackedColorArray([])
	for a: Array in arrets: g.add_point(float(a[0]), Color(NUIT_PHOTO, float(a[1])))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 4 if vertical else 256
	tex.height = 256 if vertical else 4
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1) if vertical else Vector2(1, 0)
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size = cadre.size
	cadre.add_child(r)

# --- Zones cliquables ---

## Zone cliquable transparente (le contenu se pose dedans, en coordonnées locales) ; survol : léger éclaircissement.
func zone(parent: Node, x: float, y: float, w: float, h: float, action: Callable, nom: String, rayon: float = 12.0,
		survol: Color = Color(0.949, 0.925, 0.863, 0.07)) -> Button:
	var b := Button.new()
	b.name = nom
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	for etat in ["hover", "pressed", "hover_pressed"]:
		var st := StyleBoxFlat.new()
		st.bg_color = survol
		st.set_corner_radius_all(px(rayon) if rayon < 900 else 9999)
		b.add_theme_stylebox_override(etat, st)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.position = Vector2(pf(x), pf(y))
	b.size = Vector2(pf(w), pf(h))
	b.pressed.connect(action)
	parent.add_child(b)
	return b

# --- Formats ---


## Lectures sûres face à null (le moteur donne null pour une moyenne sans match, etc.).
static func nb(valeur: Variant, defaut: float = 0.0) -> float:
	return float(valeur) if valeur is float or valeur is int else defaut

static func ent(valeur: Variant, defaut: int = 0) -> int:
	return int(valeur) if valeur is float or valeur is int else defaut

## La valeur est un nombre (un null ou un texte n'en est pas un).
static func est_nombre(valeur: Variant) -> bool:
	return valeur is int or valeur is float

## Le champ existe et n'est pas null.
static func a(d: Dictionary, cle: String) -> bool:
	return d.get(cle) != null

## Montant court : « 612 k€ », « 4,82 M€ », « 850 € » ; `signe` : « +310 k€ ».
static func euros(valeur: Variant, signe: bool = false) -> String:
	var v := float(valeur) if valeur is float or valeur is int else 0.0
	var a := absf(v)
	var corps := ""
	if a >= 1000000.0: corps = virgule(a / 1000000.0, 2) + " M€"
	elif a >= 1000.0: corps = str(int(round(a / 1000.0))) + " k€"
	else: corps = str(int(round(a))) + " €"
	if v < 0.0: return "−" + corps
	return ("+" if signe and v > 0.0 else "") + corps

## Entiers du model : le vrai jeu les transmet par JSON, donc en flottants (24 devient 24.0 et s'écrirait « 24.0 »).
## Tout nombre sans partie décimale redevient entier, dans tout le récap (dictionnaires et tableaux imbriqués).
static func entiers(valeur: Variant) -> Variant:
	if valeur is float:
		var f: float = valeur
		return int(f) if is_finite(f) and f == floorf(f) and absf(f) < 9.0e15 else f
	if valeur is Dictionary:
		var d: Dictionary = {}
		for k: Variant in valeur: d[k] = entiers(valeur[k])
		return d
	if valeur is Array:
		var a: Array = []
		for x: Variant in valeur: a.append(entiers(x))
		return a
	return valeur

## Nombre suivi de son nom, accordé : « 0 match », « 1 match », « 2 matchs » (singulier donné).
static func accord(n: Variant, mot: String) -> String:
	var k := absi(int(n))
	return "%d %s%s" % [int(n), mot, "s" if k > 1 else ""]

## Nombre de matchs d'un joueur, toujours avec son périmètre (règle unique du récap) : « champ » (championnat, XV de la
## saison) ou « tout » (toutes compétitions, feuilles de match). Long : « 35 matchs · toutes compét. » ; court : « 26 m. champ. ».
const PERIMETRES := {"champ":"champ.", "tout":"toutes compét."}
static func matchs(n: Variant, perimetre: String, court: bool = false) -> String:
	var p: String = PERIMETRES.get(perimetre, PERIMETRES.tout)
	if court: return "%d m. %s" % [ent(n), p]
	return accord(ent(n), "match") + " · " + p

## Légende d'une tuile de matchs d'un joueur (« M. CHAMP. », « M. TOUTES COMPÉT. »).
static func legende_matchs(perimetre: String) -> String:
	return "M. " + str(PERIMETRES.get(perimetre, PERIMETRES.tout))

## Matchs connus d'un joueur, chacun avec son périmètre : [[n, "champ"], [n, "tout"]] (les deux quand les deux existent).
## `matchsChamp` : XV de la saison (championnat) ; `matchs` : liste des joueurs (toutes compétitions).
static func matchs_connus(j: Dictionary) -> Array:
	var sortie: Array = []
	if a(j, "matchsChamp"): sortie.append([ent(j.matchsChamp), "champ"])
	if a(j, "matchs"): sortie.append([ent(j.matchs), "tout"])
	return sortie

## Postes abrégés (table des postes) pour tenir sans ellipse : du plus long au plus court.
const POSTES_COURTS := {"Pilier gauche":["Pilier G.", "Pil. G."], "Pilier droit":["Pilier D.", "Pil. D."], "Deuxième ligne":["2e ligne", "2e l."],
	"Troisième ligne aile":["3e ligne aile", "3e ligne", "3e l."], "Troisième ligne centre":["3e ligne centre", "Numéro 8", "N° 8"],
	"Troisième ligne":["3e ligne", "3e l."], "Numéro 8":["N° 8"], "Demi de mêlée":["Demi mêlée", "Mêlée"], "Demi d’ouverture":["Ouvreur"],
	"Demi d'ouverture":["Ouvreur"], "Talonneur":["Talon."], "Arrière":["Arr."], "2e ligne":["2e l."], "3e ligne aile":["3e ligne", "3e l."],
	"3e ligne centre":["Numéro 8", "N° 8"]}

static func postes_possibles(poste: String) -> Array:
	var sortie: Array = [poste]
	for p: Variant in POSTES_COURTS.get(poste, []): sortie.append(str(p))
	return sortie

## Prénom court : « Jean-Baptiste » → « J.-B. », « Marc » → « M. ».
static func initiales(prenom_txt: String) -> String:
	var morceaux: Array = []
	for mot: String in prenom_txt.split(" ", false):
		var parts: Array = []
		for p: String in mot.split("-", false): parts.append(p.left(1) + ".")
		morceaux.append("-".join(parts))
	return " ".join(morceaux)

## Formes d'un sous-titre « prénom · poste », de la plus complète à la plus courte : poste abrégé d'abord, puis prénom en initiales.
## `idx_force` ≥ 0 : poste imposé (indice dans `postes_possibles`), pour qu'un même poste s'écrive pareil sur toutes les cartes.
static func formes_prenom_poste(prenom_txt: String, poste: String, suite: String = "", idx_force: int = -1) -> Array:
	return _formes_idx(prenom_txt, poste, suite, idx_force).map(func(f: Array) -> String: return f[0])

## Mêmes formes, chacune avec l'indice du poste utilisé : [[texte, indice], …].
static func _formes_idx(prenom_txt: String, poste: String, suite: String, idx_force: int) -> Array:
	var postes := postes_possibles(poste)
	var prenoms: Array = [prenom_txt, initiales(prenom_txt)] if not prenom_txt.is_empty() else [""]
	var ordre: Array = []
	if idx_force >= 0:
		for pi in prenoms.size(): ordre.append([pi, mini(idx_force, postes.size() - 1)])
	else:
		for i in mini(2, postes.size()): ordre.append([0, i])
		if prenoms.size() > 1:
			for i in mini(2, postes.size()): ordre.append([1, i])
		for i in range(2, postes.size()):
			for pi in prenoms.size(): ordre.append([pi, i])
	var sortie: Array = []
	for o_: Array in ordre:
		var pre: String = prenoms[o_[0]]
		var po: String = postes[o_[1]]
		var morceaux: Array = []
		for m: String in [pre, po, suite]:
			if not m.is_empty(): morceaux.append(m)
		sortie.append([" · ".join(morceaux), o_[1]])
	return sortie

## Indice du poste de la première forme qui tient dans `w` (la plus courte sinon).
func idx_poste_requis(prenom_txt: String, poste: String, suite: String, base: Font, taille: float, w: float) -> int:
	var formes := _formes_idx(prenom_txt, poste, suite, -1)
	for f: Array in formes:
		if largeur(str(f[0]), base, taille) <= w: return int(f[1])
	return int(formes[-1][1])

## Un indice de poste par poste (le plus abrégé exigé par une des cartes) : [{"nom", "poste", "suite"}] → {poste: indice}.
func postes_communs(cartes: Array, base: Font, taille: float, w: float) -> Dictionary:
	var sortie := {}
	for c: Dictionary in cartes:
		var po := str(c.poste)
		sortie[po] = maxi(int(sortie.get(po, 0)), idx_poste_requis(str(c.nom), po, str(c.get("suite", "")), base, taille, w))
	return sortie

## Première forme qui tient en entier dans `w` à la taille donnée (jamais d'ellipse) ; la plus courte sinon.
func premier_qui_tient(formes: Array, base: Font, taille: float, w: float) -> String:
	for f: Variant in formes:
		if largeur(str(f), base, taille) <= w: return str(f)
	return str(formes[-1]) if not formes.is_empty() else ""

## Plus grande taille (≤ `taille`) où tous les textes tiennent dans `w` : une seule taille pour une série de cartes.
func taille_commune(textes: Array, base: Font, taille: float, w: float) -> float:
	var t := taille
	var plancher := float(PLANCHER_PX) / k
	while t > plancher:
		var ok := true
		for s: Variant in textes:
			if largeur(str(s), base, t) > w:
				ok = false
				break
		if ok: return t
		t -= 1.0
	return plancher

## Étiquette neutre (pictogramme + texte, sans fond) : l'apparence d'une information, pas d'un bouton (règle de Léo :
## une pastille pleine se clique ; sans destination, apparence neutre).
func etiquette(parent: Node, x: float, y: float, txt: String, encre: Color, taille: float = 21.0, icone_nom: String = "",
		h: float = 40.0, droite: bool = false, base: Font = DM) -> float:
	return pilule(parent, x, y, txt, Color.TRANSPARENT, encre, taille, icone_nom, h, droite, base)

const PLURIELS := ["matchs", "essais", "points", "blessures", "semaines", "minutes", "victoires", "défaites", "nuls", "hommes"]

## Légende d'un chiffre (« MATCHS », « Blessures ») : au singulier quand le chiffre vaut 0 ou 1.
static func legende(valeur: Variant, texte: String) -> String:
	var v := str(valeur).strip_edges()
	if not (v == "1" or v == "0"): return texte
	var mots := texte.split(" ")
	if mots.is_empty() or not PLURIELS.has(mots[0].to_lower()): return texte
	mots[0] = mots[0].substr(0, mots[0].length() - 1)
	return " ".join(mots)

## Nombre avec espaces des milliers (« 3 850 »).
static func milliers(valeur: Variant) -> String:
	if not (valeur is int or valeur is float or (valeur is String and str(valeur).is_valid_int())): return "—"
	var chiffres := str(absi(int(valeur)))
	var sortie := ""
	for i in chiffres.length():
		if i > 0 and (chiffres.length() - i) % 3 == 0: sortie += " "
		sortie += chiffres[i]
	return ("−" if int(valeur) < 0 else "") + sortie

static func signe(valeur: int) -> String:
	return ("+" if valeur > 0 else ("−" if valeur < 0 else "")) + str(absi(valeur))

static func rang(r: Variant) -> String:
	var n := int(r)
	return "1er" if n == 1 else str(n) + "e"

## Nom de famille (dernier mot en capitales, sinon le dernier mot) et prénom.
## Mot écrit surtout en capitales (« PENDLETON », « McKEOWN ») : le nom de famille.
static func _capitales(mot: String) -> bool:
	var hautes := 0
	var basses := 0
	for c in mot:
		if c != c.to_lower(): hautes += 1
		elif c != c.to_upper(): basses += 1
	return hautes >= 2 and hautes > basses

static func nom_famille(nom: String) -> String:
	var mots := nom.strip_edges().split(" ", false)
	if mots.is_empty(): return nom
	var capitales: Array = []
	for m in mots:
		if _capitales(m): capitales.append(m)
	return " ".join(capitales) if not capitales.is_empty() else str(load("res://ui/person_name.gd").surname(nom.strip_edges())).to_upper()

static func prenom(nom: String) -> String:
	var mots := nom.strip_edges().split(" ", false)
	var restes: Array = []
	for m in mots:
		if not _capitales(m): restes.append(m)
	if restes.size() == mots.size() and mots.size() > 1: restes = Array(mots).slice(0, mots.size() - 1)
	return " ".join(restes)

# --- Progression de saison en LETTRES (décision de Léo, 04/12/2026) : jamais un chiffre d'estimation à l'écran ---

## Lettres de départ et d'arrivée d'une ligne du bilan (`ratingStart`, `rating`), recalées sur le Niveau montré comme la
## fiche du joueur : {debut, fin, crans} (indices de LETTRES, -1 si inconnues ; crans = crans de lettre gagnés, 0 si inconnus).
static func lettres_saison(j: Dictionary) -> Dictionary:
	var modele: Dictionary = Notation.modele
	var base: Dictionary = j
	for p: Variant in modele.get("squad", []):
		if p is Dictionary and str(p.get("id", "")) == str(j.get("id", "")) and not str(j.get("id", "")).is_empty():
			base = p
			break
	var debut := -1
	var fin := -1
	if j.get("ratingStart") is int or j.get("ratingStart") is float: debut = int(Notation.lettre_passee(modele, base, j.ratingStart, true).bas)
	if j.get("rating") is int or j.get("rating") is float: fin = int(Notation.lettre_passee(modele, base, j.rating, true).bas)
	return {"debut": debut, "fin": fin, "crans": fin - debut if debut >= 0 and fin >= 0 else 0}

## Sens ▲ ▼ ou = d'après les crans de lettre.
static func fleche_crans(j: Dictionary) -> String:
	return Notation.sens(float(lettres_saison(j).crans))

## Tri du bilan : plus de crans de lettre gagnés d'abord, puis le nom.
static func avant_crans(a: Dictionary, b: Dictionary) -> bool:
	var ca := int(lettres_saison(a).crans)
	var cb := int(lettres_saison(b).crans)
	if ca != cb: return ca > cb
	return Notation.nom_avant(a, b)

## « +1 autre », « +3 autres » : accord du reste d'une liste tronquée.
static func plus_autres(n: int) -> String:
	return "+%d autre%s" % [n, "s" if n > 1 else ""]
