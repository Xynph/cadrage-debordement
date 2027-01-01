extends RefCounted
## Notation façon FM (planche du 24/11/2026, choix de Léo) : le Niveau et le Potentiel restent CACHÉS ; l'écran montre
## l'estimation du STAFF, dont la justesse dépend de son jugement :
##   • une LETTRE E- à S+ relative à NOTRE effectif (référence = moyenne estimée de nos 15 meilleurs : B ; 1 cran = 2 pts) ;
##   • un PALIER absolu, volontairement vague, en 6 noms (Amateur → Classe mondiale) : toujours UN seul nom, celui de
##     l'estimation centrale du staff (décision de Léo, 03/12) ;
##   • le potentiel en PHRASE par cran de marge (beaucoup / de la marge / peu / en déclin / staff incertain), tournure
##     tirée selon le staff et le joueur (empreinte fixe, jamais de hasard à l'affichage).
## Aucun chiffre du moteur n'est affiché. Le calcul du Niveau par poste et rôle (native/engine/niveau-calcule.cjs) n'est
## branché à l'écran (projection `niveauCalcule`) : l'estimation part du Niveau au meilleur rôle du poste principal.
## Affichage choisi par Léo (24/11, option B) : lettre dans une pastille ronde, palier écrit dans une pilule.
## Note au poste et note au rôle (décision de Léo du 24/11) : même échelle E- à S+, même référence, même palette ;
## jamais de chiffre. Staff pas sûr (joueur pas encore observé, qualités en fourchette) : une seule lettre, son estimation (04/12/2026).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const K = preload("res://ui/player_knowledge_text.gd")
const Familiarite = preload("res://ui/familiarite_poste.gd")
const PersonName = preload("res://ui/person_name.gd")

const LETTRES := ["E-", "E", "E+", "D-", "D", "D+", "C-", "C", "C+", "B-", "B", "B+", "A-", "A", "A+", "S-", "S", "S+"]
## Palette validée par Léo : « - » sourd et sombre, lettre = couleur franche, « + » poussée à fond.
const COULEURS := ["5A2020", "9C2A2A", "E5201F", "8A4A1E", "CC6A1E", "FF7A00", "8E7516", "D4AA1C", "FFD000",
	"245E33", "2F9A47", "14D24A", "1E4780", "2A72CC", "0A8BFF", "45237F", "7440CC", "9B30FF"]
const REFERENCE := 10   ## B = niveau moyen estimé de nos 15 meilleurs
const PAS := 2.0        ## points de Niveau par cran
const INCONNU := Color("3a4446")

## Paliers absolus (Niveau caché, échelle actuelle 15-99) : seuils calés sur les XV du Monde (docs/notation-fm-20261124.md).
const PALIERS := ["Amateur", "Semi-pro", "Professionnel", "Haut niveau", "Élite", "Classe mondiale"]
const SEUILS := [57.0, 69.0, 77.5, 84.5, 88.0]

const PHRASES := {
	"beaucoup": ["Peut aller beaucoup plus haut", "Un gros potentiel à faire éclore", "Le staff le voit bien plus haut"],
	"marge": ["Peut encore grandir", "A encore de la marge", "Progression attendue", "Encore du chemin à faire"],
	"peu": ["Proche de son meilleur niveau", "Peu de marge"],
	"declin": ["Commence à décliner", "Sur la pente descendante", "Ses meilleures années sont derrière lui"],
	"incertain": ["Le staff hésite", "Difficile à cerner", "À revoir avant de juger"],
}
const COULEUR_PHRASE := {"beaucoup": Color("14D24A"), "marge": Color("7fbf7a"), "peu": Color("d4aa1c"), "declin": Color("d9634f"), "incertain": Color("abb7b1")}

static func _empreinte(texte: String) -> float:
	# FNV-1a 32 bits → [-1, 1] : fixe pour un couple (staff, joueur), comme l'erreur du jugement du staff.
	var h := 2166136261
	for i in texte.length():
		h = ((h ^ texte.unicode_at(i)) * 16777619) & 0xFFFFFFFF
	return float(h % 20001) / 10000.0 - 1.0

## Jugement du staff (45-85) : moyenne des membres de notre staff qui ont une note ; 60 sans projection.
static func jugement(model: Dictionary) -> float:
	var club_id := int(model.get("club", {}).get("id", -1))
	for team: Variant in model.get("staff", {}).get("teams", []):
		if not team is Dictionary or int(team.get("id", -2)) != club_id: continue
		var total := 0.0
		var n := 0
		for m: Variant in team.get("members", []):
			if not m is Dictionary: continue
			var v: Variant = m.get("rating", m.get("level"))
			if K.number(v):
				total += float(v)
				n += 1
		if n > 0: return clampf(total / n, 45.0, 85.0)
	return 60.0

## Erreur maximale du staff en points : 1,5 (staff de 85) à 6 (staff de 45).
static func erreur(model: Dictionary) -> float:
	return lerpf(6.0, 1.5, (jugement(model) - 45.0) / 40.0)

static func _milieu(b: Dictionary) -> Variant:
	if b.is_empty(): return null
	return (float(b.min) + float(b.max)) / 2.0

## Estimation du staff : {niveau, potentiel, largeur} (null si inconnu). Notre joueur : valeur cachée + erreur fixe ;
## autre joueur : milieu de la fourchette d'observation (player-knowledge) + même erreur.
static func estimation(model: Dictionary, p: Dictionary, notre: bool) -> Dictionary:
	var e := erreur(model)
	var cle := str(model.get("club", {}).get("id", "")) + "|" + str(p.get("id", ""))
	var bn := K.bounds(p, "rating", notre)
	# Niveau calculé selon le poste et le rôle (niveau-calcule.cjs, projection `niveauCalcule`) : il remplace la valeur
	# posée quand le staff connaît les qualités ; en mode fourchette il part déjà du milieu des fourchettes.
	var calcule: Variant = p.get("niveauCalcule", {}).get("niveau") if p.get("niveauCalcule") is Dictionary else null
	if K.number(calcule): bn = {"min": float(calcule) - qualites_largeur(p) / 2.0, "max": float(calcule) + qualites_largeur(p) / 2.0}
	var bp := K.bounds(p, "potential", notre)
	var n: Variant = _milieu(bn)
	var pot: Variant = _milieu(bp)
	var largeur_n := e + (float(bn.max) - float(bn.min)) / 2.0 if not bn.is_empty() else 99.0
	var largeur_p := e + (float(bp.max) - float(bp.min)) / 2.0 if not bp.is_empty() else 99.0
	if n != null: n = float(n) + e * _empreinte(cle + "|n")
	if pot != null: pot = maxf(float(pot) + e * _empreinte(cle + "|p"), float(n) if n != null else 0.0)
	return {"niveau": n, "potentiel": pot, "largeur": largeur_n, "largeur_p": largeur_p}

## Référence de l'effectif : moyenne estimée de nos 15 meilleurs (mémorisée par modèle).
static var _cache_effectif: Variant = null
static var _cache_reference := 65.0

static func reference_effectif(model: Dictionary) -> float:
	var squad: Variant = model.get("squad", [])
	if model.has("squad"): modele = model
	if _cache_effectif != null and is_same(_cache_effectif, squad): return _cache_reference
	var valeurs: Array[float] = []
	for p: Variant in model.get("squad", []):
		if p is Dictionary:
			var v: Variant = estimation(model, p, true).niveau
			if v != null: valeurs.append(float(v))
	valeurs.sort()
	valeurs.reverse()
	var top := valeurs.slice(0, 15)
	var r := 65.0
	if not top.is_empty():
		r = 0.0
		for v in top: r += v
		r /= top.size()
	# Repère relatif (validé 20/12) : 70 % notre effectif, 30 % la division (lecture seule du moteur, absent = effectif seul).
	var div: Variant = model.get("meta", {}).get("niveauDivision") if model.get("meta") is Dictionary else null
	if K.number(div) and not top.is_empty(): r = 0.7 * r + 0.3 * float(div)
	_cache_effectif = squad
	_cache_reference = r
	return r

## À quoi la lettre se compare, en quelques mots (décision de Léo, 30/12/2026) : recruter relève nos quinze meilleurs, donc
## fait baisser les autres lettres. [phrase entière, phrase courte si la place manque].
static func explication(model: Dictionary) -> Array[String]:
	var court := "Niveau : comparé à nos 15 meilleurs"
	var division: Variant = model.get("meta", {}).get("niveauDivision") if model.get("meta") is Dictionary else null
	return [court + " et à la division" if K.number(division) else court, court]

static func indice(valeur: Variant, ref: float) -> int:
	if valeur == null: return -1
	return clampi(REFERENCE + roundi((float(valeur) - ref) / PAS), 0, LETTRES.size() - 1)

static func couleur(i: int) -> Color:
	return Color(COULEURS[i]) if i >= 0 else INCONNU

## Texte : clair sur les sombres, foncé sur C, C+, B+ ; blanc sur E+, D+, A+, S+.
static func couleur_texte(i: int) -> Color:
	if i in [7, 8, 11]: return Color("15191a")
	if i in [2, 5, 14, 17]: return Color.WHITE
	return Charte.CREME

static func _famille(v: float) -> int:
	var f := 0
	for s in SEUILS:
		if v >= s: f += 1
	return f

## Palier : {texte, bas, haut} (famille 0-5 de l'estimation centrale ; bas = haut, un seul nom).
static func palier(est: Dictionary) -> Dictionary:
	if est.niveau == null: return {"texte": "Palier inconnu", "bas": -1, "haut": -1}
	var famille := _famille(float(est.niveau))
	return {"texte": PALIERS[famille], "bas": famille, "haut": famille}

## Phrase de potentiel : {cran, texte, couleur}.
static func potentiel(model: Dictionary, p: Dictionary, est: Dictionary) -> Dictionary:
	var cran := "incertain"
	if est.niveau != null and est.potentiel != null and float(est.largeur_p) <= 9.0:
		var marge := float(est.potentiel) - float(est.niveau)
		var age := int(p.get("age", 25))
		if age >= 31 and marge < 2.0: cran = "declin"
		elif marge >= 9.0: cran = "beaucoup"
		elif marge >= 3.5: cran = "marge"
		else: cran = "peu"
	var liste: Array = PHRASES[cran]
	var tirage := absf(_empreinte(str(jugement(model)) + "|" + str(p.get("id", "")) + "|phrase"))
	return {"cran": cran, "texte": str(liste[mini(int(tirage * liste.size()), liste.size() - 1)]), "couleur": COULEUR_PHRASE[cran]}

## Tout ce que l'écran montre d'un joueur.
static func resume(model: Dictionary, p: Dictionary, notre: bool) -> Dictionary:
	var est := estimation(model, p, notre)
	var ref := reference_effectif(model)
	var ln := lettre_niveau(model, p, notre)
	# Lettre du Niveau = source unique (même lettre que la pastille, « son rôle », les tris et les filtres) ; l'estimation
	# brute ne sert que si la lettre est inconnue.
	var i_niveau := int(ln.bas) if int(ln.bas) >= 0 else indice(est.niveau, ref)
	# Potentiel jamais sous le Niveau montré (même plancher que l'estimation).
	var pn := potentiel_note(model, p, est, ln, ref)
	var i_potentiel := int(pn.bas)
	return {"niveau": i_niveau, "niveau_note": ln, "potentiel": i_potentiel, "potentiel_note": pn, "palier": palier(est), "phrase": potentiel(model, p, est)}

## Potentiel montré : UNE lettre (ou rangée d'étoiles) relative, comme le Niveau. Il rejoint le Niveau avec l'âge
## (≥ 25 ans : potentiel = niveau), n'est jamais sous le Niveau, et prend la confiance du staff (pleine / pâle / « ? »).
static func potentiel_note(model: Dictionary, p: Dictionary, est: Dictionary, ln: Dictionary, ref: float) -> Dictionary:
	var inconnu := {"bas": -1, "haut": -1, "u": 0.0, "conf": "inconnue"}
	if int(ln.get("bas", -1)) < 0 or est.niveau == null or est.potentiel == null: return inconnu
	var w := clampf((float(p.get("age", 25)) - 21.0) / 4.0, 0.0, 1.0)
	var v := lerpf(float(est.potentiel), float(est.niveau), w)
	var demi := lerpf(float(est.largeur_p), float(est.largeur), w)
	var l := paire(v, demi, ref)
	if str(l.conf) == "inconnue": return inconnu
	if int(l.bas) < int(ln.bas) or float(l.u) < float(ln.get("u", 0.0)):
		l.bas = maxi(int(l.bas), int(ln.bas))
		l.haut = l.bas
		l.u = maxf(float(l.u), float(ln.get("u", 0.0)))
	return l

static func texte_lettre(i: int) -> String:
	return LETTRES[i] if i >= 0 else "?"

## Pastille lettre ronde (choix B de Léo). Renvoie la largeur posée.
## Rayon arrondi au-dessus (ceili) : avec int() une taille non entière (36,8) donnait un rayon sous la demi-hauteur,
## D.rect y voyait une tuile et lui posait l'ombre portée, interdite sur les pastilles par la charte.
static func pastille(parent: Control, x: float, centre_y: float, i: int, taille: float, nom: String = "") -> float:
	var fond := D.rect(parent, Rect2(x, centre_y - taille / 2.0, taille, taille), couleur(i), ceili(taille / 2.0))
	if not nom.is_empty(): fond.name = nom
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.set_meta("lettre", texte_lettre(i))
	caler_rond(fond, [lettre_centree(fond, Vector2(taille, taille) / 2.0, texte_lettre(i), int(taille * 0.6), couleur_texte(i))], [Vector2(0.5, 0.5)])
	return taille

# --- Lettre centrée dans son rond (demande de Léo du 04/12/2026 : « la lettre est souvent un peu basse ») ----------
# Avant : ligne de base posée à 74 % du rond avec l'ascent de Barlow (D.text) alors que la lettre est en Anton, dont
# l'ascent est plus grand : la lettre tombait sous le centre. Désormais le centre de l'ENCRE réelle des glyphes (boîte
# des glyphes rendus par le TextServer, « + » et « - » compris) est posé sur le centre voulu : même rendu pour « B »,
# « B+ », « C- », à toute taille de rond et à toute résolution.

static var _encres: Dictionary = {}

## Boîte d'encre de `texte` (glyphes rendus, en pixels de police), relative à l'origine du tracé : x depuis le début
## de la ligne, y négatif au-dessus de la ligne de base.
static func boite_encre(police: Font, texte: String, corps: int) -> Rect2:
	var cle := "%d|%d|%s" % [police.get_instance_id(), corps, texte]
	if _encres.has(cle): return _encres[cle]
	var ts := TextServerManager.get_primary_interface()
	var ligne := TextLine.new()
	ligne.add_string(texte, police, corps)
	var x := 0.0
	var boite := Rect2()
	var vide := true
	for g: Dictionary in ts.shaped_text_get_glyphs(ligne.get_rid()):
		var rid: RID = g.get("font_rid", RID())
		var cran := Vector2i(int(g.get("font_size", corps)), 0)
		var index := int(g.get("index", 0))
		for n in maxi(1, int(g.get("repeat", 1))):
			if rid.is_valid():
				var r := encre_glyphe(ts, rid, cran, index)
				if r.size.x > 0.0 and r.size.y > 0.0:
					r.position += Vector2(x + float(g.get("x_off", 0.0)), float(g.get("y_off", 0.0)))
					boite = r if vide else boite.merge(r)
					vide = false
			x += float(g.get("advance", 0.0))
	if vide: boite = Rect2(0.0, -police.get_ascent(corps), x, police.get_height(corps))
	if _encres.size() > 2000: _encres.clear()
	_encres[cle] = boite
	return boite

## Encre d un glyphe rendu, au sous-pixel, relative à l origine du tracé : bords lus dans son image (couverture la plus
## forte de la première et de la dernière rangée ou colonne touchées), pas la boîte de l image entière, dont le
## liseré anticrénelé n est pas symétrique (jusqu à un demi-pixel d écart). Repli : boîte de l image.
static func encre_glyphe(ts: TextServer, rid: RID, cran: Vector2i, index: int) -> Rect2:
	var dim := ts.font_get_glyph_size(rid, cran, index)
	if dim.x <= 0.0 or dim.y <= 0.0: return Rect2()
	var boite := Rect2(ts.font_get_glyph_offset(rid, cran, index), dim)
	var n := ts.font_get_glyph_texture_idx(rid, cran, index)
	var image: Image = ts.font_get_texture_image(rid, cran, n) if n >= 0 else null
	var uv := Rect2i(ts.font_get_glyph_uv_rect(rid, cran, index))
	if image == null or image.is_empty() or uv.size.x <= 0 or uv.size.y <= 0 or not Rect2i(Vector2i.ZERO, image.get_size()).encloses(uv): return boite
	var rangees := PackedFloat32Array()
	var colonnes := PackedFloat32Array()
	rangees.resize(uv.size.y)
	colonnes.resize(uv.size.x)
	for y in uv.size.y:
		for x in uv.size.x:
			var a := image.get_pixel(uv.position.x + x, uv.position.y + y).a
			rangees[y] = maxf(rangees[y], a)
			colonnes[x] = maxf(colonnes[x], a)
	var bords := func(profil: PackedFloat32Array) -> Vector2:
		var premier := -1
		var dernier := -1
		for i in profil.size():
			if profil[i] > 0.04:
				if premier < 0: premier = i
				dernier = i
		return Vector2(-1, -1) if premier < 0 else Vector2(premier + 1.0 - profil[premier], dernier + profil[dernier])
	var bv: Vector2 = bords.call(rangees)
	var bh: Vector2 = bords.call(colonnes)
	if bv.x < 0.0 or bh.x < 0.0: return boite
	var echelle := Vector2(dim.x / uv.size.x, dim.y / uv.size.y)
	return Rect2(boite.position + Vector2(bh.x, bv.x) * echelle, Vector2(bh.y - bh.x, bv.y - bv.x) * echelle)

## Origine du tracé (draw_string) qui pose le centre de l'encre de `texte` sur `centre` (mêmes unités que `centre`).
static func origine_centree(police: Font, texte: String, corps: int, centre: Vector2) -> Vector2:
	return centre - boite_encre(police, texte, corps).get_center()

## Place un Label (une ligne, aligné en haut à gauche) pour que le centre de l'encre de son texte tombe sur `centre`
## (pixels du parent). Le Label trace sa ligne de base à « marge haute du style + ascent de sa police ».
static func centrer_encre(label: Label, centre: Vector2) -> Label:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.clip_text = false
	var police := label.get_theme_font("font")
	var corps := label.get_theme_font_size("font_size")
	var style := label.get_theme_stylebox("normal")
	var marge := style.get_offset() if style != null else Vector2.ZERO
	var bords := style.get_minimum_size() if style != null else Vector2.ZERO
	label.size = Vector2(police.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x + 2.0, police.get_height(corps)) + bords
	label.position = origine_centree(police, label.text, corps, centre) - Vector2(0.0, police.get_ascent(corps)) - marge
	return label

## Lettre de Niveau (Anton, gras) centrée sur `centre` (unités du gabarit, dans `parent`, son rond). Renvoie le Label.
static func lettre_centree(parent: Control, centre: Vector2, texte: String, taille_police: int, encre: Color, police: Font = Charte.TITRE_FICHE) -> Label:
	var t := C.label(texte, taille_police, encre, true, 800)
	t.add_theme_font_override("font", police)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.tooltip_text = t.text
	parent.add_child(t)
	centrer_encre(t, centre * C.density)
	t.set_meta("centre_encre", t.position)
	t.position = t.position.round()
	return t

## Calage au pixel. Le moteur arrondit la position de chaque Control dans son parent (réglage
## gui/common/snap_controls_to_pixels) : la lettre ne tombe que sur un pixel entier de son rond, jusqu'à un
## demi-pixel du centre voulu. Le rond grandit ou rapetisse donc d'au plus un pixel, autant en largeur qu'en hauteur
## (il reste rond), pour que son centre rejoigne au mieux celui de l'encre ; chaque lettre est posée sur son pixel.
## `parts` : place voulue du centre de chaque lettre, en fraction de la taille du rond. Renvoie l'écart de taille.
static func caler_rond(fond: Control, lettres: Array, parts: Array) -> float:
	var ideal: Array = lettres.map(func(t: Label) -> Vector2: return t.get_meta("centre_encre", t.position))
	var meilleur := 0.0
	var pire_meilleur := INF
	for pas in range(-32, 33):
		var delta := float(pas) / 32.0
		var pire := 0.0
		for k in lettres.size():
			var p: Vector2 = (ideal[k] as Vector2) + (parts[k] as Vector2) * delta
			pire = maxf(pire, maxf(absf(p.x - roundf(p.x)), absf(p.y - roundf(p.y))))
		if pire < pire_meilleur - 0.001 or (absf(pire - pire_meilleur) <= 0.001 and absf(delta) < absf(meilleur)):
			pire_meilleur = pire
			meilleur = delta
	fond.size += Vector2(meilleur, meilleur)
	# Le rond reste rond : rayon d'au moins la demi-hauteur nouvelle.
	var style := fond.get_theme_stylebox("panel") as StyleBoxFlat
	if style and fond.has_theme_stylebox_override("panel"):
		var rayon := ceili(minf(fond.size.x, fond.size.y) / 2.0)
		if style.corner_radius_top_left < rayon and style.corner_radius_top_left * 2 + 2 >= int(minf(fond.size.x, fond.size.y)):
			style.set_corner_radius_all(rayon)
	for k in lettres.size():
		var t: Label = lettres[k]
		t.position = ((ideal[k] as Vector2) + (parts[k] as Vector2) * meilleur).round()
	return meilleur

## Palier écrit dans une pilule (choix B de Léo). Renvoie la largeur posée.
static func poser_palier(parent: Control, x: float, centre_y: float, pal: Dictionary, taille: int, largeur_max: float, nom: String = "") -> float:
	var texte := str(pal.texte)
	var police: Font = C.font(700)
	var lt := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(taille + 3))).x / C.density + 32
	lt = minf(lt, largeur_max)
	var h := taille * 1.9
	var fond := D.rect(parent, Rect2(x, centre_y - h / 2.0, lt, h), Charte.PANNEAU_2, int(h / 2.0), Color(Charte.CREME, .35))
	if not nom.is_empty(): fond.name = nom
	fond.set_meta("palier", texte)
	D.text(fond, lt / 2.0, h * 0.70, texte, taille + 3, Charte.CREME, 700, lt, HORIZONTAL_ALIGNMENT_CENTER)
	return lt

## Palier d'un groupe (création de carrière, XV de l'Effectif) : même échelle absolue que celui d'un joueur, à partir
## du niveau moyen de son XV. Aucun chiffre montré.
static func palier_groupe(moyenne: Variant) -> Dictionary:
	if not K.number(moyenne) or float(moyenne) <= 0.0: return {"texte": "Palier inconnu", "bas": -1, "haut": -1}
	# Au dixième comme le moteur (world-model.cjs) : un même XV porte le même nom partout.
	return palier({"niveau": roundf(float(moyenne) * 10.0) / 10.0})

# --- Note au poste et note au rôle en lettre (décision de Léo, 24/11/2026) -----------------------------------------

## Largeur des fourchettes de qualités (option de carrière « En fourchette ») : 0 si précises.
static func qualites_largeur(p: Dictionary) -> float:
	var k: Variant = p.get("knowledge")
	# Appelable estimé par le sélectionneur : sa lettre vient de sa fourchette de Niveau, pas de ses attributs.
	var l: Variant = k.get("qualitesLargeur") if k is Dictionary and k.get("estime", false) != true else null
	return float(l) if K.number(l) else 0.0

## Lettre d'une note sur l'échelle du Niveau : {bas, haut} (indices de LETTRES, -1 si inconnue ; bas == haut
## toujours depuis le 04/12/2026 : une seule lettre, l'estimation du staff). `note` : valeur cachée (note au poste, Niveau au rôle) ou -1 si le staff ne la connaît pas ; il l'estime
## alors d'après la fourchette d'observation du joueur, aux postes qu'il connaît seulement (`familiarite` ≥ Confirmé).
## `cle` : nom de la note (sans effet sur l'erreur : une seule erreur fixe du staff par joueur, celle du Niveau).
static func lettre_note(model: Dictionary, p: Dictionary, note: float, notre: bool, cle: String, familiarite: int = Familiarite.NATUREL) -> Dictionary:
	var e := erreur(model)
	var ref := reference_effectif(model)
	# Une seule erreur du staff par joueur (celle du Niveau) : son meilleur rôle au poste principal a la même lettre que
	# son Niveau, et les écarts entre postes et rôles restent ceux du moteur. `cle` reste pour les appels existants.
	var graine := str(model.get("club", {}).get("id", "")) + "|" + str(p.get("id", "")) + "|n"
	var q := qualites_largeur(p) / 2.0
	var v := 0.0
	var demi := q
	if note >= 0.0:
		v = note + e * _empreinte(graine) + (decalage_poste(p) if cle.begins_with("poste:") else 0.0)
	else:
		if familiarite < Familiarite.CONFIRME: return {"bas": -1, "haut": -1}
		var bn := K.bounds(p, "rating", notre)
		if bn.is_empty(): return {"bas": -1, "haut": -1}
		v = (float(bn.min) + float(bn.max)) / 2.0 + e * _empreinte(graine)
		demi = maxf(q, (float(bn.max) - float(bn.min)) / 2.0)
	return paire(v, e + demi, ref)

## Une seule note, toujours (décision de Léo, 04/12/2026, remplace la pastille double du 25/11) : la lettre de
## l'estimation du staff, même quand il connaît mal le joueur (« c'est normal »), sans « ? » ni signe. Elle peut être
## fausse (erreur fixe du staff, milieu d'une fourchette d'observation décalé par le moteur) et se corrige quand le
## staff apprend. `demi` (incertitude) ne change plus la lettre ; gardé pour les appels existants. Rendu {bas, haut}
## avec bas == haut.
static func paire(v: float, demi: float, ref: float) -> Dictionary:
	var seule := indice(v, ref)
	return {"bas": seule, "haut": seule, "u": position(v, ref), "conf": confiance(demi), "marge": demi / (2.0 * PAS * float(LETTRES.size() - 1))}

## Réglage « Niveau et potentiel » (Paramètres) : "lettres" (défaut) ou "etoiles". Posé par user_preferences.gd.
static var affichage := "lettres"

static func configurer(valeur: String) -> void:
	affichage = valeur if valeur in ["lettres", "etoiles"] else "lettres"

static func en_etoiles() -> bool:
	return affichage == "etoiles"

## Position continue sur l'échelle des 18 crans, de 0 (plancher) à 1 (plafond) : sert aux étoiles.
static func position(valeur: float, ref: float) -> float:
	return clampf((float(REFERENCE) + (valeur - ref) / PAS) / float(LETTRES.size() - 1), 0.0, 1.0)

## Confiance du staff selon la demi-largeur de doute (points) : pleine ≤ 4,5, pâle jusqu'à 9, au-delà « inconnue ».
static func confiance(demi: float) -> String:
	return "pleine" if demi <= 4.5 else "pale" if demi <= 9.0 else "inconnue"

## Étoiles pleines (demi-étoiles, 1 à 10) d'une position 0-1 : 0,5 à 5 étoiles.
static func demi_etoiles(u: float) -> int:
	return 1 + roundi(clampf(u, 0.0, 1.0) * 9.0)

## Niveau du joueur en lettre {bas, haut} (bas == haut) : même calcul que « son rôle » (Niveau calculé, même erreur du
## staff) ; une seule lettre même quand le staff connaît mal le joueur (qualités en fourchette, observé de loin).
## `evolution` : points de Niveau gagnés ou perdus d'ici une saison à venir (Plan d'effectif sur 2 ou 3 saisons) ; 0 = aujourd'hui.
static func lettre_niveau(model: Dictionary, p: Dictionary, notre: bool, evolution: float = 0.0) -> Dictionary:
	var nc: Variant = p.get("niveauCalcule")
	var note := -1.0
	if nc is Dictionary and K.number(nc.get("niveau")): note = float(nc.niveau)
	elif K.exact(p, notre) and K.number(p.get("rating")): note = float(p.rating)
	if note >= 0.0: note = clampf(note + evolution, 1.0, 99.0)
	var l := lettre_note(model, p, note, notre, "niveau")
	# Doute trop large : « ? » seul (état « inconnue »), jamais une lettre devinée.
	if str(l.get("conf", "")) == "inconnue": return {"bas": -1, "haut": -1, "u": 0.0, "conf": "inconnue"}
	return l

## LA note d'un joueur, partout où le Recrutement la montre (Base des joueurs, Plan d'effectif, Meilleur XV, fiche) :
## la lettre de son Niveau, jamais une lettre « au poste » (règle de Léo : une seule note par joueur, jamais deux).
## Se montre avec `pastille_note` (réglage Lettres ou Étoiles du profil, lettre pâle quand le staff doute).
static func note_affichee(model: Dictionary, p: Dictionary, notre: bool, evolution: float = 0.0) -> Dictionary:
	return lettre_niveau(model, p, notre, evolution)

# --- Modèle courant (posé par main.gd à chaque réponse du moteur) : textes et tris des vues qui n'ont pas le modèle ---
static var modele: Dictionary = {}

static func _modele(model: Dictionary = {}) -> Dictionary:
	return model if not model.is_empty() else modele

## Niveau ou Potentiel d'un joueur en texte de lettre (« B », « ? »), jamais un chiffre du moteur.
static func texte_champ(p: Dictionary, champ: String, notre: bool, model: Dictionary = {}) -> String:
	var m := _modele(model)
	if champ == "potential": return texte_lettre(int(resume(m, p, notre).potentiel))
	return texte_note(lettre_niveau(m, p, notre))

## Lettre {bas, haut} du Niveau ou du Potentiel (pastille_note).
static func lettre_champ(p: Dictionary, champ: String, notre: bool, model: Dictionary = {}) -> Dictionary:
	var m := _modele(model)
	if champ == "potential":
		var i := int(resume(m, p, notre).potentiel)
		return {"bas": i, "haut": i}
	return lettre_niveau(m, p, notre)

## Valeur MONTRÉE d'un Niveau ou d'un Potentiel sur l'échelle 15-99 : centre de la lettre affichée,
## d'après la référence de l'effectif. Pour poser une jauge ou une couleur sans trahir le chiffre du moteur ; null si inconnue.
static func valeur_montree(p: Dictionary, champ: String, notre: bool, model: Dictionary = {}) -> Variant:
	var m := _modele(model)
	var r := rang_lettre(lettre_champ(p, champ, notre, m))
	if r < 0.0: return null
	return reference_effectif(m) + (r - REFERENCE) * PAS

## Valeur de tri d'un Niveau ou d'un Potentiel : la lettre MONTRÉE, null si inconnue. À lettre égale,
## les listes départagent par nom ou identifiant : l'ordre ne trahit jamais le chiffre caché.
static func tri_champ(p: Dictionary, champ: String, notre: bool, model: Dictionary = {}) -> Variant:
	var r := rang_lettre(lettre_champ(p, champ, notre, model))
	return r if r >= 0.0 else null

## Rang de tri de la lettre MONTRÉE (Niveau ou Potentiel) : entier, -1 si inconnue (les inconnus finissent derniers).
static func rang_tri(p: Dictionary, champ: String, notre: bool, model: Dictionary = {}) -> float:
	var r: Variant = tri_champ(p, champ, notre, model)
	return float(r) if r != null else -1.0

## Départage à lettre égale (04/12/2026) : le nom de famille, donnée affichée sur toutes les listes (seul nom montré
## sur certaines), puis le nom complet ; l'identifiant ne sert que de dernier recours pour deux homonymes (ordre stable,
## jamais une valeur cachée). Vrai si `a` passe avant `b`.
static func nom_avant(a: Dictionary, b: Dictionary) -> bool:
	var na := cle_nom(a)
	var nb := cle_nom(b)
	if na != nb: return na < nb
	return str(a.get("id", "")) < str(b.get("id", ""))

## Clé de départage par nom : patronyme puis nom complet, en minuscules. `name` partout, `nom` pour les joueurs connus
## de la recherche ciblée ; accepte aussi un nom seul.
static func cle_nom(p: Variant) -> String:
	var nom := str(p.get("name", p.get("nom", ""))) if p is Dictionary else str(p)
	return (PersonName.surname(nom) + " " + nom).to_lower()

## Ordre d'une liste triée sur une lettre montrée, la meilleure d'abord : rangs `ra` et `rb` (rang_tri), puis le nom.
static func avant_lettre(ra: float, rb: float, a: Dictionary, b: Dictionary) -> bool:
	if ra != rb: return ra > rb
	return nom_avant(a, b)

## Notes au poste calées sur le Niveau calculé : au poste principal, la note au poste vaut le Niveau (poste + rôle) ;
## aux autres postes, les écarts du moteur (familiarité, qualités du poste) restent. 0 sans Niveau calculé.
static func decalage_poste(p: Dictionary) -> float:
	var nc: Variant = p.get("niveauCalcule")
	var notes: Variant = p.get("positionRatings")
	var principaux: Variant = p.get("primaryPositions", [p.get("primaryPosition")])
	if not (nc is Dictionary and K.number(nc.get("niveau")) and notes is Dictionary and principaux is Array and not (principaux as Array).is_empty()): return 0.0
	var base: Variant = (notes as Dictionary).get(str(int(principaux[0]))) if K.number(principaux[0]) else null
	return float(nc.niveau) - float(base) if K.number(base) else 0.0

## Écart entre le Niveau calculé et la valeur posée du moteur (`rating`) : recale une valeur passée (niveau de juillet)
## sur l'échelle du Niveau montré. 0 sans Niveau calculé.
static func decalage_niveau(p: Dictionary) -> float:
	var nc: Variant = p.get("niveauCalcule")
	if nc is Dictionary and K.number(nc.get("niveau")) and K.number(p.get("rating")): return float(nc.niveau) - float(p.rating)
	return 0.0

## Niveau d'une date passée (niveau de juillet, bilan annuel) en lettre {bas, haut}, recalé sur l'échelle du Niveau montré.
static func lettre_passee(model: Dictionary, p: Dictionary, valeur: Variant, notre: bool = true) -> Dictionary:
	if not K.number(valeur): return {"bas": -1, "haut": -1}
	return lettre_note(model, p, float(valeur) + decalage_niveau(p), notre, "niveau")

## Niveau passé en texte de lettre (« B »), « — » si inconnu.
static func texte_passe(model: Dictionary, p: Dictionary, valeur: Variant, notre: bool = true) -> String:
	var l := lettre_passee(model, p, valeur, notre)
	return "—" if int(l.bas) < 0 else texte_note(l)

## Sens ▲ ▼ = du Niveau montré depuis une date passée, d'après les lettres (jamais un écart chiffré).
static func sens_depuis(model: Dictionary, p: Dictionary, valeur: Variant, notre: bool = true) -> String:
	var avant := rang_lettre(lettre_passee(model, p, valeur, notre))
	var maintenant := rang_lettre(lettre_niveau(model, p, notre))
	return "=" if avant < 0.0 or maintenant < 0.0 else sens(maintenant - avant)

## Empreinte de l'erreur du staff au poste : une par famille de poste (11 et 14, même note → même lettre).
static func cle_poste(numero: int) -> String:
	return "poste:%d" % (Familiarite.FAMILLES[numero - 1] if numero >= 1 and numero <= 15 else 0)

## Note au poste `numero` (positionRatings du moteur) en lettre.
static func lettre_poste(model: Dictionary, p: Dictionary, numero: int, notre: bool) -> Dictionary:
	var note := -1.0
	var notes: Variant = p.get("positionRatings")
	if notes is Dictionary:
		var x: Variant = (notes as Dictionary).get(str(numero))
		if K.number(x) and float(x) >= 0.0: note = float(x)
	return lettre_note(model, p, note, notre, cle_poste(numero), Familiarite.niveau(p, numero))

## Niveau au rôle (niveau-calcule.cjs : poids du poste + qualités clés et utiles du rôle) en lettre ; `numero` : maillot
## du rôle (familiarité pour l'estimation d'un joueur pas observé).
static func lettre_role(model: Dictionary, p: Dictionary, role_id: String, numero: int, notre: bool) -> Dictionary:
	var nc: Variant = p.get("niveauCalcule")
	var note := -1.0
	if nc is Dictionary and nc.get("roles") is Dictionary and K.number(nc.roles.get(role_id)): note = float(nc.roles[role_id])
	return lettre_note(model, p, note, notre, "role:" + role_id, Familiarite.niveau(p, numero) if numero > 0 else Familiarite.NATUREL)

## Lettre au milieu (tri, comparaisons) ; -1 si inconnue.
static func rang_lettre(l: Dictionary) -> float:
	var b := int(l.get("bas", -1))
	var h := int(l.get("haut", -1))
	return -1.0 if b < 0 else (b + h) / 2.0

static func texte_note(l: Dictionary) -> String:
	var b := int(l.get("bas", -1))
	var h := int(l.get("haut", -1))
	if b < 0: return "?"
	if en_etoiles() and l.has("u"):
		if str(l.get("conf", "")) == "pale":
			var br := bornes_etoiles(l)
			return "de %s à %s étoiles" % [str(maxi(br.x, 1) / 2.0).replace(".", ","), str(br.y / 2.0).replace(".", ",")]
		return texte_etoiles(int(demi_etoiles(float(l.u))))
	return texte_lettre(b) if b == h else texte_lettre(b) + "/" + texte_lettre(h)

## « 3,5 étoiles » : lecture d'une rangée d'étoiles (demi-étoiles 1 à 10).
static func texte_etoiles(demi: int) -> String:
	var n := demi / 2.0
	return ("%s étoile" % str(n).replace(".", ",")) + ("s" if n > 1.0 else "")

## Largeur que prend `pastille_note` pour une `taille`.
static func largeur_note(l: Dictionary, taille: float) -> float:
	if en_etoiles() and l.has("u"): return largeur_etoiles(taille)
	return taille * (1.9 if int(l.get("bas", -1)) >= 0 and int(l.get("bas", -1)) != int(l.get("haut", -1)) else 1.0)

## Pastille de la note : ronde, même dessin que le Niveau (la forme double « B/A » ne sert plus
## depuis le 04/12/2026 : `paire` rend toujours une seule lettre). Méta « lettre » = texte_note. Renvoie le nœud posé.
static func pastille_note(parent: Control, x: float, centre_y: float, l: Dictionary, taille: float, nom: String = "") -> Control:
	var b := int(l.get("bas", -1))
	var h := int(l.get("haut", -1))
	if en_etoiles() and l.has("u"):
		return rangee_etoiles(parent, x, centre_y, l, taille, nom)
	if b == h or b < 0:
		pastille(parent, x, centre_y, b, taille, nom)
		var rond := parent.get_child(parent.get_child_count() - 1) as Control
		rond.set_meta("lettre", texte_note(l))
		rond.set_meta("confiance", str(l.get("conf", "pleine")))
		if str(l.get("conf", "")) == "pale": rond.modulate.a = 0.4   # doute du staff : même lettre, estompée
		return rond
	var w := largeur_note(l, taille)
	var fond := D.rect(parent, Rect2(x, centre_y - taille / 2.0, w, taille), couleur(h), ceili(taille / 2.0))
	if not nom.is_empty(): fond.name = nom
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.set_meta("lettre", texte_note(l))
	fond.set_meta("incertaine", true)
	var gauche := D.rect(fond, Rect2(0, 0, w / 2.0 + taille * 0.25, taille), couleur(b), ceili(taille / 2.0))
	gauche.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var milieu := D.rect(fond, Rect2(w / 2.0, 0, taille * 0.3, taille), couleur(b))
	milieu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	D.rect(fond, Rect2(w / 2.0 - 1.0, taille * 0.18, 2.0, taille * 0.64), Color(Charte.ENCRE, .55)).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lettres: Array = []
	for k in 2:
		var i := b if k == 0 else h
		lettres.append(lettre_centree(fond, Vector2(w * (0.27 + 0.46 * k), taille / 2.0), texte_lettre(i), int(taille * 0.56), couleur_texte(i)))
	var delta := caler_rond(fond, lettres, [Vector2(0.27, 0.5), Vector2(0.73, 0.5)])
	gauche.size.y += delta
	milieu.size.y += delta
	return fond

## Diamètre minimal d'une étoile en pixels réels (lisible dès 1280×720).
const ETOILE_MIN_PX := 10.75

## Taille d'une rangée centrée à la place d'un rond de `taille` : 1,5 fois sa largeur, sans jamais descendre sous des
## étoiles d'ETOILE_MIN_PX.
static func taille_etoiles_centrees(taille: float) -> float:
	return maxf(taille * 1.5 / largeur_etoiles(1.0), ETOILE_MIN_PX * 2.0 / C.density)

## Demi-largeur et demi-hauteur (unités du gabarit) de ce que `pastille_centree` dessine vraiment : la rangée d'étoiles,
## ou l'encre de la lettre. Sert à poser un signal à côté sans jamais la toucher.
static func demi_encre(l: Dictionary, taille: float) -> Vector2:
	if en_etoiles() and l.has("u"):
		var t := taille_etoiles_centrees(taille)
		return Vector2(largeur_etoiles(t), t * 0.5) / 2.0
	var corps := maxi(C.plancher, C.px(int(taille * 0.6)))
	return boite_encre(Charte.TITRE_FICHE, texte_lettre(int(l.get("bas", -1))), corps).size / 2.0 / C.density

## Note posée dans un rond de `taille` centré en (`cx`, `centre_y`) : le rond en lettres, une rangée d'étoiles de 1,5 fois
## sa largeur en étoiles (les cinq étoiles tiennent là où tenait la lettre). Renvoie le nœud posé.
static func pastille_centree(parent: Control, cx: float, centre_y: float, l: Dictionary, taille: float, nom: String = "") -> Control:
	if en_etoiles() and l.has("u"):
		var t := taille_etoiles_centrees(taille)
		return rangee_etoiles(parent, cx - largeur_etoiles(t) / 2.0, centre_y, l, t, nom)
	return pastille_note(parent, cx - taille / 2.0, centre_y, l, taille, nom)

## Pastille dans un conteneur (HBox, VBox) : « porte » à la taille de la pastille (ronde), pastille dedans.
static func porte_pastille(l: Dictionary, taille: float, nom: String = "") -> Control:
	var porte := Control.new()
	porte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	porte.custom_minimum_size = Vector2(C.px(largeur_note(l, taille)), C.px(taille))
	porte.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var rond := pastille_note(porte, 0, taille / 2.0, l, taille, nom)
	porte.set_meta("lettre", rond.get_meta("lettre", ""))
	# Couleurs de la palette des lettres : les re-teintures des vues héritées (recruitment_pages._teindre,
	# legacy_style) ne doivent pas les griser.
	for noeud: Node in [porte] + porte.find_children("*", "", true, false):
		noeud.set_meta("style_charte", true)
		noeud.set_meta("immersive_style_applied", true)
	return porte

## Sens d'une évolution de Niveau sans chiffre : ▲, ▼ ou =.
static func sens(valeur: Variant) -> String:
	if not (valeur is int or valeur is float): return "="
	return "▲" if float(valeur) > 0.0 else "▼" if float(valeur) < 0.0 else "="

## Pastille ronde posée, renvoie le nœud (flèche de progression du Niveau).
static func pastille_noeud(parent: Control, x: float, centre_y: float, i: int, taille: float, nom: String = "") -> Control:
	pastille(parent, x, centre_y, i, taille, nom)
	return parent.get_child(parent.get_child_count() - 1) as Control


# --- Étoiles (réglage « Niveau et potentiel » = Étoiles) : 0,5 à 5 étoiles dorées, comme dans FM ------------------------
# Pleine : étoiles dorées pleines jusqu'à la position estimée, contours vides au-delà. Pâle : dorées jusqu'au plancher
# du doute, pâles jusqu'au plafond du doute. Inconnue : cinq contours vides (« ? » en lettre).
## Taille à donner à une note quand la place est comptée : les cinq étoiles tiennent dans 0,85 de la pastille.
static func taille_note(taille: float) -> float:
	return taille * 0.85 if en_etoiles() else taille

static func largeur_etoiles(taille: float) -> float:
	return taille * 0.5 * 5.0 + taille * 0.05 * 4.0

class RangeeEtoiles extends Control:
	var demi_pleines := 0   # demi-étoiles dorées pleines
	var demi_pales := 0     # demi-étoiles dorées pâles (jusqu'au plafond du doute)
	var inconnue := false
	var pale := false
	const OR_ETOILE := Color("d7aa5a")
	static func _polygone(c: Vector2, r: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for k in 10:
			var ang := -PI / 2.0 + k * PI / 5.0
			pts.append(c + Vector2(cos(ang), sin(ang)) * (r if k % 2 == 0 else r * 0.45))
		return pts
	func _draw() -> void:
		var h := size.y
		var pas := size.x / 5.0
		if inconnue:
			# Joueur mal connu du staff : « ? » doré sur des contours à peine visibles (jamais confondu avec un très faible).
			var corps := int(h * 2.2)
			draw_string(ThemeDB.fallback_font, Vector2(0.0, h * 0.5 + corps * 0.36), "?", HORIZONTAL_ALIGNMENT_CENTER, size.x, corps, OR_ETOILE)
		var r := minf(pas, h) * 0.5
		for k in 5:
			var c := Vector2(pas * (k + 0.5), h / 2.0)
			var poly := _polygone(c, r)
			draw_polyline(poly + PackedVector2Array([poly[0]]), Color(OR_ETOILE, 0.2 if inconnue else 0.3), 1.4, true)
			for moitie in 2:
				var idx := k * 2 + moitie + 1
				var couleur := Color(0, 0, 0, 0)
				if not inconnue:
					if idx <= demi_pleines: couleur = OR_ETOILE
					elif idx <= demi_pales: couleur = Color(OR_ETOILE, 0.5)
				if couleur.a <= 0.0: continue
				var x0 := c.x - r if moitie == 0 else c.x
				var x1 := c.x if moitie == 0 else c.x + r
				var part := PackedVector2Array()
				for pt in Geometry2D.intersect_polygons(poly, PackedVector2Array([Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, h), Vector2(x0, h)])):
					part = pt
					draw_colored_polygon(part, couleur)

## Doute du staff en demi-étoiles {x: dorées pleines (plancher estimé), y: jusqu'où va le pâle (maximum estimé)} :
## au moins une demi-étoile pâle de chaque côté de l'estimation, pour que la zone se voie.
static func bornes_etoiles(l: Dictionary) -> Vector2i:
	var u := float(l.get("u", 0.0))
	var m := float(l.get("marge", 0.12))
	var d := demi_etoiles(u)
	var bas := mini(d - 1, demi_etoiles(maxf(0.0, u - m)) - 1)
	var haut := maxi(d + 1, demi_etoiles(minf(1.0, u + m)))
	return Vector2i(clampi(bas, 0, 10), clampi(haut, 1, 10))

## Rangée de cinq étoiles pour la note `l` ({bas, u, conf, marge}) ; renvoie le nœud posé.
static func rangee_etoiles(parent: Control, x: float, centre_y: float, l: Dictionary, taille: float, nom: String = "") -> Control:
	var r := RangeeEtoiles.new()
	var w := largeur_etoiles(taille)
	parent.add_child(r)
	D.place(r, Rect2(x, centre_y - taille * 0.25, w, taille * 0.5))
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not nom.is_empty(): r.name = nom
	var conf := str(l.get("conf", "pleine"))
	var connu := int(l.get("bas", -1)) >= 0
	r.inconnue = not connu
	if connu:
		var u := float(l.u)
		var d := demi_etoiles(u)
		if conf == "pale":
			var br := bornes_etoiles(l)
			r.demi_pleines = br.x
			r.demi_pales = br.y
			r.pale = true
		else:
			r.demi_pleines = d
	r.set_meta("lettre", texte_note(l))
	r.set_meta("confiance", conf)
	r.set_meta("style_charte", true)
	r.set_meta("immersive_style_applied", true)
	return r
