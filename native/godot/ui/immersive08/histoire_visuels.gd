extends RefCounted
## Club › Histoire, maquette validée par Léo (07/12/2026) : salle des trophées (compteurs et mur de coupes : or = gagnée,
## argent = finale, ombre à cadenas = à conquérir) et frise des saisons avec sa courbe ; un clic sur une saison déroule
## son ruban. « Comparer » met deux saisons côte à côte dans le ruban.
## Données : projection moteur `histoireClub` (docs/histoire-club-contrat.md), palmarès (`club.palmares`) et archives pour
## les faits du ruban. Aucun calcul de jeu ici ; donnée absente = tiret. Unités du gabarit (toile 2248 de large).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/game_skin.gd")
const Pastilles = preload("res://ui/immersive08/pastilles_club.gd")
const Palmares = preload("res://ui/immersive08/palmares_text.gd")
const World = preload("res://ui/immersive08/world_archive.gd")
const EntityLink = preload("res://ui/entity_link.gd")

const LARGEUR := 2248.0
const SALLE_H := 396.0
const FRISE_Y := 412.0
const FRISE_H := 468.0
const COLONNES := 10
const OR := Color("e8bd4f")
const ARGENT := Color("cdd8e0")
const EN_COURS := Charte.MORAL
const AFFLUENCE := Charte.CONFIANCE
const OBJECTIF := {"atteint": [Charte.GAIN, "Objectif atteint"], "moyen": [Charte.INTENSIF, "Moyen"], "rate": [Charte.PERTE, "Raté"]}
const DIVISIONS := [Color("4fd0c8"), Color("5cb0f0"), Color("b08cff"), Color("e0a04a")]
const KEY_SAISON := "club_history_season"
const KEY_COMPARE := "club_history_compare"
const KEY_SAISON_B := "club_history_season_b"

# --- Outils ----------------------------------------------------------------------------------------------------------

static func largeur_texte(texte: String, taille: float, poids: int = 700) -> float:
	return C.font(poids).get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(taille))).x / C.density

## Taille (unités) qui fait tenir `texte` dans `place`, sans descendre sous le plancher de lecture.
static func taille_pour(texte: String, taille: float, place: float, poids: int = 700, mini_: float = 18.0) -> int:
	var t := taille
	while t > mini_ and largeur_texte(texte, t, poids) > place: t -= 1.0
	return int(t)

static func ecrire(parent: Control, x: float, ligne: float, valeur: String, taille: float, couleur: Color, poids: int, largeur: float, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	# Centré : `x` est le bord gauche de la case (D.text attend le centre). À droite : `x` est le bord droit.
	var ancre := x + largeur / 2.0 if align == HORIZONTAL_ALIGNMENT_CENTER else x
	return D.text(parent, ancre, ligne, valeur, int(taille), couleur, poids, largeur, align)

static func image_svg(corps: String, largeur: float, hauteur: float, vue: String = "0 0 24 24") -> TextureRect:
	var w := maxi(4, C.px(largeur))
	var h := maxi(4, C.px(hauteur))
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="%s">%s</svg>' % [w * 2, h * 2, vue, corps]
	var image := Image.new()
	var vignette := TextureRect.new()
	if image.load_svg_from_string(svg) == OK: vignette.texture = ImageTexture.create_from_image(image)
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return vignette

static func trait_svg(parent: Control, zone: Rect2, chemin: String, couleur: Color) -> void:
	var vignette := image_svg('<path d="%s" fill="none" stroke="#%s" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>' % [chemin, couleur.to_html(false)], zone.size.x, zone.size.y)
	parent.add_child(vignette)
	D.place(vignette, zone)

static func picto(parent: Control, zone: Rect2, id: String, couleur: Color) -> TextureRect:
	var vignette := C.icon(id, int(zone.size.x), couleur)
	vignette.custom_minimum_size = Vector2.ZERO
	parent.add_child(vignette)
	D.place(vignette, zone)
	return vignette

static func panneau(parent: Control, zone: Rect2, id: String, bord: Color = Color.TRANSPARENT) -> Panel:
	var p := D.rect(parent, zone, Charte.PANNEAU, 24, bord)
	p.name = id
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	return p

static func titre(parent: Control, x: float, ligne: float, icone: String, texte: String, largeur: float, taille: int = 30) -> Label:
	picto(parent, Rect2(x, ligne - 24, 26, 26), icone, OR)
	var t := ecrire(parent, x + 36, ligne, texte.to_upper(), taille_pour(texte.to_upper(), taille, largeur - 36), Charte.IVOIRE, 700, largeur - 36)
	t.name = "CardTitle"
	return t

## Bouton transparent posé sur une zone : survol clair, focus visible, main.
static func zone_cliquable(parent: Control, zone: Rect2, id: String, bulle: String, rayon: int = 10) -> Button:
	var b := Button.new()
	b.name = id
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = bulle
	b.accessibility_name = bulle
	styler(b, Color.TRANSPARENT, Color.TRANSPARENT, rayon)
	parent.add_child(b)
	D.place(b, zone)
	return b

static func styler(b: Button, fond: Color, bord: Color, rayon: int = 10, epaisseur: int = 0) -> void:
	var repos := StyleBoxFlat.new()
	repos.bg_color = fond
	repos.border_color = bord
	repos.set_border_width_all(epaisseur)
	repos.set_corner_radius_all(maxi(3, C.px(rayon)))
	repos.anti_aliasing = true
	var survol := repos.duplicate() as StyleBoxFlat
	survol.bg_color = fond.blend(Color(Charte.IVOIRE, .08))
	var focus := repos.duplicate() as StyleBoxFlat
	focus.bg_color = Color.TRANSPARENT
	focus.border_color = Charte.IVOIRE
	focus.set_border_width_all(2)
	for etat: String in ["normal", "disabled"]: b.add_theme_stylebox_override(etat, repos)
	for etat: String in ["hover", "pressed"]: b.add_theme_stylebox_override(etat, survol)
	b.add_theme_stylebox_override("focus", focus)
	b.set_meta("immersive_style_applied", true)

## Pastille pleine (or, argent) ou voilée, centrée sur `centre` ; rend le panneau.
static func puce(parent: Control, centre: float, haut: float, texte: String, fond: Color, encre: Color, icone: String = "", taille: int = 22, hauteur: float = 34, id: String = "", maximum: float = 0.0) -> Panel:
	var cote := float(taille) if not icone.is_empty() else 0.0
	var l := largeur_texte(texte, taille) + (cote + 8 if cote > 0 else 0.0) + 28
	if maximum > 0 and l > maximum:
		cote = 0.0
		taille = taille_pour(texte, taille, maximum - 16)
		l = minf(maximum, largeur_texte(texte, taille) + 16)
	var p := D.rect(parent, Rect2(centre - l / 2.0, haut, l, hauteur), fond, 999)
	if not id.is_empty(): p.name = id
	if cote > 0: picto(p, Rect2(14, (hauteur - cote) / 2.0, cote, cote), icone, encre)
	ecrire(p, 14 + (cote + 8 if cote > 0 else -6.0), hauteur / 2.0 + float(taille) * .36, texte, taille, encre, 700, minf(largeur_texte(texte, taille) + 4, l - 8))
	return p

static func aller_classements(app: Control, onglet: String = "") -> Callable:
	return func():
		if not onglet.is_empty():
			if not app.management_ui.get("competition") is Dictionary: app.management_ui.competition = {}
			app.management_ui.competition.tab = onglet
		app._navigate("Classements")

static func aller_archives(app: Control) -> Callable:
	return func():
		app._navigate("Classements")
		var lien := app.find_child("OpenArchives", true, false) as Button
		if lien != null: lien.pressed.emit()

static func milliers(valeur: Variant) -> String:
	if valeur == null: return "—"
	var chiffres := str(absi(int(valeur)))
	var groupe := ""
	for i in chiffres.length():
		if i > 0 and (chiffres.length() - i) % 3 == 0: groupe += " "
		groupe += chiffres[i]
	return groupe

static func rang_texte(rang: Variant) -> String:
	if rang == null: return "—"
	return "%d%s" % [int(rang), "er" if int(rang) == 1 else "e"]

# --- Faits d'une saison (palmarès et archives) ----------------------------------------------------------------------------

## « 2026-2027 » -> « 2026-27 », comme les saisons du palmarès.
static func saison_courte(saison: String) -> String:
	var parts := saison.split("-")
	return "%s-%s" % [parts[0], parts[1].right(2)] if parts.size() == 2 and parts[1].length() == 4 else saison

static func _archives_frise(model: Dictionary, years: Array) -> Array:
	var faits := {}
	var annees_documentees := {}
	# Palmarès complet (toutes les saisons archivées) ; à défaut, les lignes récentes.
	var palmares: Dictionary = model.get("club", {}).get("palmares", {})
	for ligne: Dictionary in palmares.get("timeline", palmares.get("recent", [])):
		var annee := int(ligne.get("year", 0))
		_fait_frise(faits, model, annee, str(ligne.get("season", "")), str(ligne.get("competition", "")), str(ligne.get("kind", "")), str(ligne.get("text", "")))
		annees_documentees[annee] = true
	for year: Dictionary in years:
		var saison := G.season_label(year.season)
		var annee := int(saison.right(4))
		var courte := saison_courte(saison)
		var titres: Array = year.get("titles", [])
		var division := str(year.get("league_id", ""))
		for competition: String in titres:
			_fait_frise(faits, model, annee, courte, competition, "titre", "Champion")
		if year.rank != null and not titres.has(division):
			var rang := int(year.rank)
			var place := "1re place" if rang == 1 else "%se place" % G.n(rang)
			_fait_frise(faits, model, annee, courte, division, "rang", place)
		elif titres.is_empty() and not annees_documentees.has(annee):
			_fait_frise(faits, model, annee, courte, "", "", "—")
	var etapes := faits.values()
	etapes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.annee) != int(b.annee): return int(a.annee) < int(b.annee)
		return str(a.cle) < str(b.cle))
	return etapes

static func _fait_frise(faits: Dictionary, model: Dictionary, annee: int, saison: String, competition: String, nature: String, mot: String) -> void:
	var cle := "%d:%s:%s:%s" % [annee, competition, nature, mot]
	if faits.has(cle): return
	faits[cle] = {"cle": cle, "annee": annee, "saison": saison, "mot": mot, "nature": nature,
		"comp": Palmares.competition(model, competition) if not competition.is_empty() else ""}

## Faits du ruban d'une saison : titres, finales, place, montée ou descente, barrages ; la saison en cours dit « En cours ».
static func faits_de(app: Control, saison: Dictionary, years: Array, archives: Array) -> Array:
	var nom := str(saison.get("saison", ""))
	var faits: Array = []
	for fait: Dictionary in archives:
		if str(fait.saison) == nom and str(fait.mot) != "—": faits.append(fait)
	if saison.get("enCours", false):
		var rang: Variant = saison.get("rang")
		faits.append({"mot": "En cours" + (" · " + rang_texte(rang) if rang != null else ""), "comp": "", "nature": "cours"})
	elif faits.is_empty():
		if saison.get("terminee", false) and saison.get("rang") != null: faits.append({"mot": rang_texte(saison.rang), "comp": "", "nature": "rang"})
		if saison.get("titre", false): faits.append({"mot": "Champion", "comp": "", "nature": "titre"})
		elif saison.get("finale", false): faits.append({"mot": "Finaliste", "comp": "", "nature": "final"})
	for year: Dictionary in years:
		if saison_courte(G.season_label(year.season)) != nom: continue
		var division := str(year.get("league_id", ""))
		for ligne: String in World.movement_lines(app.model, division, bool(year.get("promoted", false)), false): faits.append({"mot": ligne, "comp": "", "nature": "montee"})
		for ligne: String in World.movement_lines(app.model, division, false, bool(year.get("relegated", false))): faits.append({"mot": ligne, "comp": "", "nature": "descente"})
		for ligne: String in year.get("nationale_lines", []): faits.append({"mot": ligne, "comp": "", "nature": "barrage"})
		for barrage: Dictionary in year.get("japan_barrages", []):
			for ligne: String in World.japan_lines(app, barrage): faits.append({"mot": ligne, "comp": "", "nature": "barrage"})
	return faits

# --- Salle des trophées ----------------------------------------------------------------------------------------------

## Saisons qui ont une colonne dans la frise (les COLONNES plus récentes).
static func saisons_frise(saisons: Array) -> Array:
	return saisons.slice(maxi(0, saisons.size() - COLONNES)).map(func(s: Dictionary) -> String: return str(s.get("saison", "")))

## `rangs` : [légende, valeur, icône, couleur]. `choisir(saison)` : un trophée gagné montre sa saison dans la frise ; sans
## colonne pour son année (`colonnes`), le trophée n'est pas cliquable.
static func salle(app: Control, page: Control, rangs: Array, coupes: Array, choisir: Callable, colonnes: Array) -> void:
	var carte := panneau(page, Rect2(0, 0, LARGEUR, SALLE_H), "ClubHistorySummary", Color(OR, .45))
	titre(carte, 24, 44, "trophy", "Salle des trophées", 320)
	var haut := 60.0
	var pas := (SALLE_H - haut - 8) / rangs.size()
	for i in rangs.size():
		var r: Array = rangs[i]
		var y := haut + i * pas
		var couleur: Color = r[3]
		D.line(carte, Vector2(24, y), Vector2(340, y), Charte.FILET)
		var rond := D.rect(carte, Rect2(24, y + (pas - 44) / 2.0, 44, 44), Color(couleur, .16), 999)
		if str(r[2]) == "rang": trait_svg(rond, Rect2(9, 9, 26, 26), "M5 15L12 8L19 15", couleur)
		else: picto(rond, Rect2(10, 10, 24, 24), str(r[2]), couleur)
		var valeur := str(r[1])
		var chiffre := ecrire(carte, 80, y + pas / 2.0 + 15, valeur, taille_pour(valeur, 42, 108, 800), couleur if valeur != "—" else Charte.IVOIRE_3, 800, 110)
		chiffre.name = "ClubHistoryCount%d" % i
		var mots := str(r[0]).to_upper().split(" ", false, 1)
		if mots.size() == 1: ecrire(carte, 196, y + pas / 2.0 + 7, mots[0], 19, Charte.IVOIRE_2, 700, 152)
		else:
			ecrire(carte, 196, y + pas / 2.0 - 4, mots[0], 19, Charte.IVOIRE_2, 700, 152)
			ecrire(carte, 196, y + pas / 2.0 + 21, mots[1], 19, Charte.IVOIRE_2, 700, 152)
	_mur(app, carte, coupes, choisir, colonnes)

static func _degrade(parent: Control, zone: Rect2, couleurs: Array, positions: Array, radial: bool = false) -> TextureRect:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array(positions)
	gradient.colors = PackedColorArray(couleurs)
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 64
	texture.height = 128
	if radial:
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(.5, .42)
		texture.fill_to = Vector2(.5, .98)
	else:
		texture.fill_from = Vector2.ZERO
		texture.fill_to = Vector2(0, 1)
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	D.place(rect, zone)
	return rect

static func _metal(id: String, bords: Array) -> String:
	return '<defs><linearGradient id="%s" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="%s"/><stop offset="0.42" stop-color="%s"/><stop offset="0.6" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient></defs>' % [id, bords[0], bords[1], bords[2], bords[3]]

## Coupe, bouclier ou plateau (viewBox 80 × 96).
static func _trophee(forme: String, matiere: String, hauteur: float) -> TextureRect:
	var f := "#050b0b"
	var defs := ""
	var contour := ' stroke="#4a5552" stroke-width="1"' if matiere == "ombre" else ""
	if matiere == "or":
		f = "url(#m)"
		defs = _metal("m", ["#a8761a", "#fff0ad", "#f4c850", "#b07d1f"])
	elif matiere == "argent":
		f = "url(#m)"
		defs = _metal("m", ["#75828d", "#ffffff", "#cdd8e0", "#808e99"])
	var corps := ""
	match forme:
		"bouclier":
			corps = '<path d="M40 4L72 15V42C72 66 57 83 40 94C23 83 8 66 8 42V15Z" fill="%s"/><path d="M40 17L60 24V42C60 56 51 67 40 75C29 67 20 56 20 42V24Z" fill="none" stroke="#000000" stroke-opacity="0.28" stroke-width="3"/>' % f
		"plat":
			corps = '<circle cx="40" cy="46" r="38" fill="%s"/><circle cx="40" cy="46" r="26" fill="none" stroke="#000000" stroke-opacity="0.28" stroke-width="3"/><circle cx="40" cy="46" r="10" fill="#000000" fill-opacity="0.14"/><path d="M30 82H50L55 96H25Z" fill="%s"/>' % [f, f]
		_:
			corps = '<path d="M18 6H62V28C62 45 52 56 40 56C28 56 18 45 18 28Z" fill="{f}"{c}/><path d="M18 12H7V20C7 30 13 36 20 36M62 12H73V20C73 30 67 36 60 36" fill="none" stroke="{s}" stroke-width="5.5"/><rect x="35" y="55" width="10" height="18" fill="{f}"/><path d="M25 72H55L60 85H20Z" fill="{f}"{c}/><rect x="15" y="84" width="50" height="12" rx="2" fill="{f}"{c}/><rect x="15" y="4" width="50" height="5" rx="2" fill="{f}"{c}/>'.format({"f": f, "c": contour, "s": "#141d1c" if matiere == "ombre" else f})
	return image_svg(defs + corps, hauteur * 80.0 / 96.0, hauteur, "0 0 80 96")

static func _mur(app: Control, carte: Control, coupes: Array, choisir: Callable, colonnes: Array) -> void:
	var mur := D.rect(carte, Rect2(366, 12, LARGEUR - 378, SALLE_H - 24), Color("121c1a"), 18)
	mur.name = "ClubHistoryWall"
	mur.mouse_filter = Control.MOUSE_FILTER_PASS
	mur.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var l := LARGEUR - 378.0
	var h := SALLE_H - 24.0
	_degrade(mur, Rect2(0, 0, l, h), [Color("22302c"), Color("121c1a"), Color("0d1514")], [0.0, 0.7, 1.0])
	var vitrine: Array = coupes.slice(0, 5)
	if vitrine.is_empty():
		for i in 5: vitrine.append({"id": "", "nom": "", "etat": "aucune", "saison": null, "nombre": 0})
	var parts := 0.0
	for i in vitrine.size(): parts += 1.2 if i == 0 else 1.0
	var unite := l / maxf(parts, 5.2)
	var x := (l - unite * parts) / 2.0
	for i in vitrine.size():
		var coupe: Dictionary = vitrine[i]
		var w := unite * (1.2 if i == 0 else 1.0)
		var etat := str(coupe.get("etat", "aucune"))
		var matiere := "or" if etat == "titre" else "argent" if etat == "finale" else "ombre"
		var case_ := Control.new()
		case_.name = "ClubHistoryTrophy%d" % i
		case_.set_meta("etat", etat)
		case_.mouse_filter = Control.MOUSE_FILTER_PASS
		mur.add_child(case_)
		D.place(case_, Rect2(x, 0, w, h))
		if matiere != "ombre":
			var lueur := Color(1.0, .84, .39, .34) if matiere == "or" else Color(.84, .91, .96, .18)
			_degrade(case_, Rect2(0, 0, w, h - 90), [lueur, Color(lueur, 0.0), Color(lueur, 0.0)], [0.0, 0.7, 1.0], true)
		var forme := "coupe" if matiere == "ombre" or i % 3 == 0 else "bouclier" if i % 3 == 1 else "plat"
		var haut_objet := 232.0 if matiere == "or" else 196.0 if matiere == "argent" else 168.0
		var objet := _trophee(forme, matiere, haut_objet)
		case_.add_child(objet)
		D.place(objet, Rect2((w - haut_objet * .84) / 2.0, 262 - haut_objet, haut_objet * .84, haut_objet))
		D.rect(case_, Rect2((w - minf(190, w * .6)) / 2.0, 262, minf(190, w * .6), 12), Color("3a3225"), 6)
		_degrade(case_, Rect2(0, 274, w, 14), [Color("6b5a3a"), Color("2e2617")], [0.0, 1.0])
		if matiere == "ombre":
			var rond := D.rect(case_, Rect2(w / 2.0 - 23, 262 - haut_objet * .66, 46, 46), Color("0b1517"), 999, Color(Charte.IVOIRE, .22))
			rond.name = "ClubHistoryLock%d" % i
			picto(rond, Rect2(11, 11, 24, 24), "lock", Charte.IVOIRE_2)
		var nom := str(coupe.get("nom", ""))
		var encre := Color("f4c850") if matiere == "or" else Color("e6edf2") if matiere == "argent" else Charte.IVOIRE_3
		if not nom.is_empty():
			var t := taille_pour(nom.to_upper(), 26, w - 12, 800, 22)
			var etiquette := ecrire(case_, 4, 320, nom.to_upper(), t, encre, 800, w - 8, HORIZONTAL_ALIGNMENT_CENTER)
			etiquette.name = "ClubHistoryTrophyName%d" % i
		var saison: Variant = coupe.get("saison")
		var nombre := int(coupe.get("nombre", 0))
		var mention := "—"
		if etat == "titre": mention = ("×%d · " % nombre if nombre > 1 else "") + (str(saison) if saison != null else "Titre")
		elif etat == "finale": mention = "Finale" + (" " + str(saison) if saison != null else "")
		var fond := OR if matiere == "or" else ARGENT if matiere == "argent" else Color(Charte.IVOIRE, .07)
		puce(case_, w / 2.0, 328, mention.to_upper(), fond, Charte.ENCRE if matiere != "ombre" else Charte.IVOIRE_3, "trophy" if matiere == "or" else "star" if matiere == "argent" else "", 22, 34, "ClubHistoryTrophyTag%d" % i, w - 6)
		if matiere != "ombre" and saison != null and colonnes.has(str(saison)):
			var bouton := zone_cliquable(case_, Rect2(6, 6, w - 12, h - 10), "ClubHistoryTrophyOpen%d" % i, "%s · %s" % [nom, mention])
			bouton.pressed.connect(func(): choisir.call(str(saison)))
		x += w
	var competitions := Button.new()
	competitions.name = "ClubHistoryCompetitions"
	competitions.text = "Compétitions"
	competitions.focus_mode = Control.FOCUS_ALL
	competitions.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	competitions.add_theme_font_override("font", C.BOLD)
	competitions.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(22)))
	competitions.add_theme_color_override("font_color", Charte.IVOIRE)
	styler(competitions, Color(Charte.PANNEAU, .85), Charte.FILET, 999, 1)
	mur.add_child(competitions)
	# Pictogramme à gauche du mot (maquette) : le texte garde sa place à droite.
	for nom: String in ["normal", "hover", "pressed", "disabled"]:
		var boite := competitions.get_theme_stylebox(nom).duplicate() as StyleBoxFlat
		boite.content_margin_left = C.px(34)
		competitions.add_theme_stylebox_override(nom, boite)
	var largeur := largeur_texte("Compétitions", 22) + 78
	D.place(competitions, Rect2(l - largeur - 14, 12, largeur, 44))
	picto(competitions, Rect2(16, 10, 24, 24), "trophy", Charte.IVOIRE)
	competitions.pressed.connect(func(): app._navigate("Classements"))

# --- Frise des saisons -----------------------------------------------------------------------------------------------

## Courbe des rangs (premier en haut) posée sur les colonnes ; point creux pour la saison en cours.
class Courbe extends Control:
	var points: Array = []   ## [x, ratio 0..1 ou -1, couleur, creux]
	func _draw() -> void:
		var marge := size.y * .12
		for ratio: float in [0.0, .33, .66, 1.0]:
			var y := marge + ratio * (size.y - 2 * marge)
			draw_dashed_line(Vector2(0, y), Vector2(size.x, y), Color(Charte.IVOIRE, .07), 1.0, 5.0)
		var precedent := Vector2.INF
		for p: Array in points:
			if float(p[1]) < 0:
				precedent = Vector2.INF
				continue
			var ici := Vector2(float(p[0]), marge + float(p[1]) * (size.y - 2 * marge))
			if precedent != Vector2.INF: draw_line(precedent, ici, Color(Charte.IVOIRE, .45), maxf(1.5, size.y * .035), true)
			precedent = ici
		var rayon := size.y * .11
		for p: Array in points:
			if float(p[1]) < 0: continue
			var ici := Vector2(float(p[0]), marge + float(p[1]) * (size.y - 2 * marge))
			draw_circle(ici, rayon, Charte.PANNEAU if bool(p[3]) else p[2])
			draw_arc(ici, rayon, 0, TAU, 24, p[2], maxf(1.5, size.y * .035), true)

## Colonne fantôme (saison qui n'existe pas) : cadre en pointillé, tiret.
class Fantome extends Control:
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size).grow(-3.0)
		for bord: Array in [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.end.x, r.position.y), r.end], [r.end, Vector2(r.position.x, r.end.y)], [Vector2(r.position.x, r.end.y), r.position]]:
			draw_dashed_line(bord[0], bord[1], Color(Charte.IVOIRE, .16), 1.0, 5.0)

static func _couleur_rang(saison: Dictionary) -> Color:
	if saison.get("titre", false): return OR
	if saison.get("enCours", false) and saison.get("objectif") == null: return EN_COURS
	var objectif: Variant = saison.get("objectif")
	return OBJECTIF[objectif][0] if objectif != null and OBJECTIF.has(objectif) else Charte.IVOIRE

static func _choix_initial(app: Control, saisons: Array) -> int:
	var memoire := str(app.management_ui.get(KEY_SAISON, ""))
	for i in saisons.size():
		if str(saisons[i].get("saison", "")) == memoire: return i
	for i in range(saisons.size() - 1, -1, -1):
		if saisons[i].get("titre", false): return i
	for i in range(saisons.size() - 1, -1, -1):
		if not saisons[i].get("enCours", false): return i
	return saisons.size() - 1

## Construit la frise et rend `choisir(saison)` pour les trophées de la salle.
static func frise(app: Control, page: Control, saisons: Array, years: Array) -> Callable:
	var carte := panneau(page, Rect2(0, FRISE_Y, LARGEUR, FRISE_H), "ClubHistoryTimeline")
	titre(carte, 24, 46, "calendar", "Les saisons du club", 420)
	var visibles: Array = saisons.slice(maxi(0, saisons.size() - COLONNES)).map(func(s: Dictionary) -> Dictionary: return _ouvrable(s, years))
	var archives := _archives_frise(app.model, years)
	var pas := (LARGEUR - 40.0) / COLONNES
	var vides := COLONNES - visibles.size()
	var etat := {"a": _choix_initial(app, visibles) if not visibles.is_empty() else -1, "b": -1, "compare": false, "colonnes": []}
	# Divisions de la frise : une couleur chacune, dans l'ordre d'apparition.
	var divisions := {}
	var plus_grand := 2.0
	var objectifs := {}
	for saison: Dictionary in visibles:
		var division: Variant = saison.get("division")
		if division is Dictionary and not divisions.has(str(division.get("id", ""))): divisions[str(division.get("id", ""))] = [division, DIVISIONS[divisions.size() % DIVISIONS.size()]]
		if saison.get("nbClubs") != null: plus_grand = maxf(plus_grand, float(saison.nbClubs))
		if saison.get("rang") != null: plus_grand = maxf(plus_grand, float(saison.rang))
		if saison.get("objectif") != null: objectifs[saison.objectif] = true
	var comparables := visibles.size() >= 2
	etat.compare = comparables and bool(app.management_ui.get(KEY_COMPARE, false))
	if etat.compare:
		var memoire := str(app.management_ui.get(KEY_SAISON_B, ""))
		for i in visibles.size():
			if str(visibles[i].get("saison", "")) == memoire and i != etat.a: etat.b = i
		if etat.b < 0: etat.b = etat.a - 1 if etat.a > 0 else 1
	var comparer := _legende(carte, divisions, objectifs, comparables)
	var courbe := Courbe.new()
	courbe.name = "ClubHistoryCurve"
	courbe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for v in vides:
		var fantome := Fantome.new()
		fantome.name = "ClubHistoryGhost%d" % v
		fantome.mouse_filter = Control.MOUSE_FILTER_IGNORE
		carte.add_child(fantome)
		D.place(fantome, Rect2(20 + v * pas, 62, pas, 322))
		ecrire(fantome, 0, 214, "—", 44, Color(Charte.IVOIRE, .22), 800, pas, HORIZONTAL_ALIGNMENT_CENTER)
	var ruban := D.rect(carte, Rect2(20, 392, LARGEUR - 40, 66), Color(OR, .09), 16)
	ruban.name = "ClubHistoryRibbon"
	ruban.mouse_filter = Control.MOUSE_FILTER_PASS
	var peindre := func():
		for i in etat.colonnes.size():
			var choisi: bool = i == etat.a
			var second: bool = etat.compare and i == etat.b
			var fond := Color(OR, .10) if choisi else Color(EN_COURS, .10) if second else Color(Charte.IVOIRE, .025 if (i + vides) % 2 == 1 else 0.0)
			styler(etat.colonnes[i], fond, OR if choisi else EN_COURS, 16, maxi(2, C.px(3)) if choisi or second else 0)
		for enfant in ruban.get_children():
			ruban.remove_child(enfant)
			enfant.queue_free()
		if etat.a < 0: return
		if etat.compare: _ruban_compare(app, ruban, visibles[etat.a], visibles[etat.b], years, archives)
		else: _ruban(app, ruban, visibles[etat.a], years, archives)
	var prendre := func(i: int):
		if etat.compare and i != etat.a:
			etat.b = i
			app.management_ui[KEY_SAISON_B] = str(visibles[i].get("saison", ""))
		elif not etat.compare:
			etat.a = i
			app.management_ui[KEY_SAISON] = str(visibles[i].get("saison", ""))
		peindre.call()
	for i in visibles.size():
		var saison: Dictionary = visibles[i]
		var x := 20 + (vides + i) * pas
		var colonne := Button.new()
		colonne.name = "ClubHistoryStep_%s_%d" % [str(saison.get("saison", "")).validate_node_name(), i]
		colonne.set_meta("saison", str(saison.get("saison", "")))
		colonne.focus_mode = Control.FOCUS_ALL
		colonne.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		colonne.accessibility_name = "Saison %s · %s" % [str(saison.get("saison", "")), rang_texte(saison.get("rang"))]
		carte.add_child(colonne)
		D.place(colonne, Rect2(x + 3, 62, pas - 6, 322))
		colonne.pressed.connect(prendre.bind(i))
		etat.colonnes.append(colonne)
		_colonne(colonne, saison, divisions, pas - 6)
		var ratio := -1.0
		if saison.get("rang") != null: ratio = clampf((float(saison.rang) - 1.0) / (plus_grand - 1.0), 0.0, 1.0)
		courbe.points.append([(i + vides + .5) * pas * C.density, ratio, _couleur_rang(saison), bool(saison.get("enCours", false))])
	carte.add_child(courbe)
	D.place(courbe, Rect2(20, 140, LARGEUR - 40, 80))
	if comparer != null:
		comparer.button_pressed = etat.compare
		comparer.toggled.connect(func(actif: bool):
			etat.compare = actif
			app.management_ui[KEY_COMPARE] = actif
			if actif and (etat.b < 0 or etat.b == etat.a): etat.b = etat.a - 1 if etat.a > 0 else 1
			peindre.call())
	peindre.call()
	return func(nom: String):
		for i in visibles.size():
			if str(visibles[i].get("saison", "")) == nom:
				prendre.call(i)
				etat.colonnes[i].grab_focus()
				return

static func _colonne(colonne: Button, saison: Dictionary, divisions: Dictionary, w: float) -> void:
	var en_cours: bool = saison.get("enCours", false)
	var nom := ecrire(colonne, 0, 30, str(saison.get("saison", "—")), 30, EN_COURS if en_cours else Charte.IVOIRE, 800, w, HORIZONTAL_ALIGNMENT_CENTER)
	nom.name = "StepSeason"
	var division: Variant = saison.get("division")
	if division is Dictionary:
		var teinte: Color = divisions[str(division.get("id", ""))][1]
		puce(colonne, w / 2.0, 40, str(division.get("court", "—")), Color(teinte, .14), teinte, "", 21, 30, "StepDivision", w - 10)
	var couleur := _couleur_rang(saison)
	var rang: Variant = saison.get("rang")
	var nombre := str(int(rang)) if rang != null else "—"
	var suffixe := ("er" if int(rang) == 1 else "e") if rang != null else ""
	var total := largeur_texte(nombre, 66, 800) + (largeur_texte(suffixe, 28, 800) + 2 if not suffixe.is_empty() else 0.0)
	var x := (w - total) / 2.0
	var chiffre := ecrire(colonne, x, 224, nombre, 66, couleur if rang != null else Charte.IVOIRE_3, 800, largeur_texte(nombre, 66, 800) + 2)
	chiffre.name = "StepRank"
	if not suffixe.is_empty(): ecrire(colonne, x + largeur_texte(nombre, 66, 800) + 2, 198, suffixe, 28, couleur, 800, largeur_texte(suffixe, 28, 800) + 2)
	var clubs: Variant = saison.get("nbClubs")
	ecrire(colonne, 0, 253, "sur %d" % int(clubs) if clubs != null else "—", 20, Charte.IVOIRE_3, 600, w, HORIZONTAL_ALIGNMENT_CENTER)
	if saison.get("titre", false): puce(colonne, w / 2.0, 272, "TITRE", OR, Charte.ENCRE, "trophy", 22, 34, "StepMark", w - 6)
	elif saison.get("finale", false): puce(colonne, w / 2.0, 272, "FINALE", ARGENT, Charte.ENCRE, "star", 22, 34, "StepMark", w - 6)
	elif en_cours: puce(colonne, w / 2.0, 272, "EN COURS", Color(EN_COURS, .16), EN_COURS, "clock", 22, 34, "StepMark", w - 6)
	elif saison.get("terminee", false): puce(colonne, w / 2.0, 272, "TERMINÉE", Color(Charte.IVOIRE, .12), Charte.IVOIRE, "check", 22, 34, "StepMark", w - 6)

## Légende de droite : divisions rencontrées, couleurs d'objectif, bouton « Comparer » (deux saisons dans le ruban).
static func _legende(carte: Control, divisions: Dictionary, objectifs: Dictionary, comparables: bool) -> Button:
	var droite := LARGEUR - 20.0
	var puces: Array = []
	for cle: String in divisions:
		var division: Dictionary = divisions[cle][0]
		puces.append([str(division.get("court", "")), str(division.get("nom", "")), divisions[cle][1], "ClubHistoryDivision"])
	if not objectifs.is_empty():
		for cle: String in OBJECTIF: puces.append(["", str(OBJECTIF[cle][1]), OBJECTIF[cle][0], "ClubHistoryLegend_" + cle])
	var libelles: Array = []
	var total := 0.0
	for p: Array in puces:
		var texte := str(p[1]) if str(p[0]).is_empty() or str(p[0]) == str(p[1]) else "%s · %s" % [p[0], p[1]]
		libelles.append(texte.to_upper())
		total += largeur_texte(texte.to_upper(), 21) + 38
	# Trop long : les divisions gardent leur sigle (nom entier au survol de la colonne).
	var court := total > LARGEUR - 660
	var x := droite
	for i in range(puces.size() - 1, -1, -1):
		var texte: String = libelles[i]
		if court and not str(puces[i][0]).is_empty(): texte = str(puces[i][0]).to_upper()
		var l := largeur_texte(texte, 21) + 28
		var teinte: Color = puces[i][2]
		var p := puce(carte, x - l / 2.0, 14, texte, Color(teinte, .14), teinte, "", 21, 34)
		p.tooltip_text = str(puces[i][1])
		p.mouse_filter = Control.MOUSE_FILTER_PASS
		x -= l + 10
	if not comparables: return null
	var comparer := Button.new()
	comparer.name = "ClubHistoryCompare"
	comparer.text = "Comparer"
	comparer.toggle_mode = true
	comparer.focus_mode = Control.FOCUS_ALL
	comparer.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	comparer.add_theme_font_override("font", C.BOLD)
	comparer.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(21)))
	for nom: String in ["font_color", "font_hover_color", "font_focus_color"]: comparer.add_theme_color_override(nom, Charte.IVOIRE)
	for nom: String in ["font_pressed_color", "font_hover_pressed_color"]: comparer.add_theme_color_override(nom, EN_COURS)
	styler(comparer, Color.TRANSPARENT, Charte.FILET, 999, 1)
	var actif := comparer.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
	actif.bg_color = Color(EN_COURS, .16)
	actif.border_color = EN_COURS
	comparer.add_theme_stylebox_override("pressed", actif)
	comparer.add_theme_stylebox_override("hover_pressed", actif)
	carte.add_child(comparer)
	D.place(comparer, Rect2(440, 12, largeur_texte("Comparer", 21) + 40, 40))
	return comparer

# --- Ruban -----------------------------------------------------------------------------------------------------------

static func _rangee(ruban: Control, zone: Rect2, ecart: int) -> HBoxContainer:
	var rangee := C.h(ecart)
	rangee.mouse_filter = Control.MOUSE_FILTER_PASS
	ruban.add_child(rangee)
	D.place(rangee, zone)
	return rangee

static func _centre(controle: Control) -> Control:
	controle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return controle

## Saison pas encore archivée (en cours, ou close avant le passage) : sa page est celle des Classements.
static func _au_classement(saison: Dictionary) -> bool:
	return bool(saison.get("enCours", false)) or bool(saison.get("terminee", false))

## La saison a-t-elle une page à ouvrir : en cours (Classements) ou jouée en carrière (archives) ? Les saisons d'avant
## carrière n'en ont pas.
static func _ouvrable(saison: Dictionary, years: Array) -> Dictionary:
	var out := saison.duplicate()
	out["ouvrable"] = _au_classement(saison) or years.any(func(y: Dictionary) -> bool: return saison_courte(G.season_label(y.season)) == str(saison.get("saison", "")))
	return out

## Saison en titre : elle ouvre ses archives (Classements pour la saison en cours) ; simple titre sans page à ouvrir.
static func _titre_saison(app: Control, saison: Dictionary, couleur: Color, id: String) -> Control:
	if not saison.get("ouvrable", false):
		var seul := C.label(str(saison.get("saison", "—")), 34, couleur, true, 800)
		seul.name = id + "Season"
		return seul
	var b := Button.new()
	b.name = id
	b.text = str(saison.get("saison", "—")) + "  ›"
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = "Classements" if _au_classement(saison) else "Archives"
	b.add_theme_font_override("font", C.EXTRA_BOLD)
	b.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(34)))
	for nom: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(nom, couleur)
	styler(b, Color.TRANSPARENT, Color.TRANSPARENT, 8)
	var action := aller_classements(app) if _au_classement(saison) else aller_archives(app)
	b.pressed.connect(action)
	return b

static func _puce_fait(fait: Dictionary, bref: bool, i: int) -> Control:
	var nature := str(fait.get("nature", ""))
	var couleur := OR if nature == "titre" else ARGENT if nature in ["final", "finale", "finaliste"] else EN_COURS if nature == "cours" else Charte.GAIN if nature == "montee" else Charte.PERTE if nature == "descente" else Charte.IVOIRE
	var mot := str(fait.get("mot", ""))
	var comp := str(fait.get("comp", ""))
	var texte := mot if comp.is_empty() or nature == "rang" or bref else "%s · %s" % [mot, comp]
	var icone := "trophy" if nature == "titre" else "star" if nature in ["final", "finale", "finaliste"] else "clock" if nature == "cours" else ""
	var p := Pastilles.pastille(texte, couleur, icone, mot if comp.is_empty() else "%s · %s" % [mot, comp], 22, "ClubHistoryFact%d" % i)
	return _centre(p)

static func _bilan_puces(rangee: HBoxContainer, saison: Dictionary) -> void:
	var bilan: Variant = saison.get("bilan")
	if not bilan is Dictionary:
		rangee.add_child(_centre(Pastilles.pastille("V N D —", Charte.IVOIRE_3, "", "Bilan non conservé", 22, "ClubHistoryRecordUnknown")))
		return
	var groupe := C.h(6)
	groupe.name = "ClubHistoryRecord"
	var perimetre := C.label("OFFICIELS", 18, Charte.IVOIRE_3, true, 700)
	perimetre.name = "ClubHistoryRecordScope"
	perimetre.tooltip_text = "Championnat, phases finales et coupes"
	perimetre.mouse_filter = Control.MOUSE_FILTER_PASS
	groupe.add_child(_centre(perimetre))
	for t: Array in [["V", "v", Charte.GAIN], ["N", "n", OR], ["D", "d", Charte.PERTE]]:
		groupe.add_child(Pastilles.pastille("%d %s" % [int(bilan.get(t[1], 0)), t[0]], t[2], "", "", 22))
	rangee.add_child(_centre(groupe))

static func _joueur(app: Control, id: Variant) -> Dictionary:
	var cle := str(int(id)) if id is float else str(id)
	for joueur: Dictionary in app.model.get("squad", []):
		if str(joueur.get("id", "")) == cle: return joueur
	return {}

## Visage rond du joueur de l'effectif ; initiale pour un joueur parti (aucun visage inventé).
static func visage(app: Control, parent: Control, zone: Rect2, id: Variant, nom: String, anneau: Color) -> void:
	var fond := D.rect(parent, zone, Color("2b3d3a"), 999)
	fond.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var joueur := _joueur(app, id)
	if joueur.is_empty():
		var corps := maxi(28, int(zone.size.y * .4))
		ecrire(fond, 0, zone.size.y / 2.0 + corps * .36, nom.left(1).to_upper() if not nom.is_empty() else "—", corps, Charte.IVOIRE_2, 700, zone.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		var image: TextureRect = G.portrait_lazy(int(joueur.get("portraitIndex", 0)), C.px(zone.size.x), joueur)
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		image.custom_minimum_size = Vector2.ZERO
		fond.add_child(image)
		D.place(image, Rect2(-zone.size.x * .04, 0, zone.size.x * 1.08, zone.size.y * 1.12))
	if anneau.a > 0.0:
		var bague := D.rect(parent, zone, Color.TRANSPARENT, 999, anneau)
		(bague.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(1, C.px(3)))

## Bloc « légende + valeur » du ruban, avec visage ou pictogramme ; un joueur connu ouvre sa fiche.
static func _bloc(app: Control, legende: String, valeur: String, personne: Variant, icone: String, couleur: Color, avec_visage: bool, id: String) -> Control:
	var bloc := C.h(10)
	var cote := 52.0
	if icone.is_empty() and avec_visage:
		var cadre := Control.new()
		cadre.custom_minimum_size = Vector2(cote, cote) * C.density
		cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if personne is Dictionary: visage(app, cadre, Rect2(0, 0, cote, cote), personne.get("id"), str(personne.get("nom", "")), couleur)
		else: D.rect(cadre, Rect2(0, 0, cote, cote), Color.TRANSPARENT, 999, Color(Charte.IVOIRE, .22))
		bloc.add_child(_centre(cadre))
	elif not icone.is_empty(): bloc.add_child(_centre(C.icon(icone, 34, couleur)))
	var textes := C.v(0)
	textes.alignment = BoxContainer.ALIGNMENT_CENTER
	textes.add_child(C.label(legende.to_upper(), 18, Charte.IVOIRE_3, true, 700))
	textes.add_child(C.label(valeur, 26, Charte.IVOIRE if valeur != "—" else Charte.IVOIRE_3, true, 700))
	bloc.add_child(textes)
	bloc.name = id
	var cible := EntityLink.target("player", personne.get("id")) if personne is Dictionary else {}
	if cible.is_empty() or _joueur(app, personne.get("id")).is_empty() or not EntityLink.available(app, "player", cible.id): return _centre(bloc)
	var boite := MarginContainer.new()
	boite.name = id
	bloc.name = "Contenu"
	boite.add_child(bloc)
	Pastilles._ignorer(bloc)
	var bouton := Button.new()
	bouton.name = id + "Open"
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	styler(bouton, Color.TRANSPARENT, Color.TRANSPARENT, 8)
	EntityLink.bind(bouton, app, cible, str(personne.get("nom", "")))
	boite.add_child(bouton)
	return _centre(boite)

## Contenu du ruban ; `niveau` resserre quand la place manque (compétitions des finales, puis visages, puis tout bref).
static func _remplir(app: Control, rangee: HBoxContainer, saison: Dictionary, faits: Array, niveau: int) -> void:
	rangee.add_child(_centre(_titre_saison(app, saison, OR, "ClubHistoryRibbonOpen")))
	for i in faits.size():
		rangee.add_child(_puce_fait(faits[i], niveau >= 3 or (niveau >= 1 and str(faits[i].get("nature", "")) != "titre"), i))
	_bilan_puces(rangee, saison)
	var capitaine: Variant = saison.get("capitaine")
	var marqueur: Variant = saison.get("marqueur")
	var buteur := "—"
	if marqueur is Dictionary: buteur = "%s · %d pts" % [str(marqueur.get("nom", "—")), int(marqueur.get("points", 0))]
	rangee.add_child(_bloc(app, "Capitaine", str(capitaine.get("nom", "—")) if capitaine is Dictionary else "—", capitaine, "", OR, niveau < 2, "ClubHistoryCaptain"))
	rangee.add_child(_bloc(app, "Meilleur marqueur", buteur, marqueur, "", Charte.GAIN, niveau < 2, "ClubHistoryScorer"))
	rangee.add_child(_bloc(app, "Affluence moyenne", milliers(saison.get("affluence")), null, "people", AFFLUENCE, true, "ClubHistoryCrowd"))

static func _ruban(app: Control, ruban: Control, saison: Dictionary, years: Array, archives: Array) -> void:
	var faits := faits_de(app, saison, years, archives)
	var place := (LARGEUR - 40 - 32) * C.density
	var rangee: HBoxContainer
	for niveau in 4:
		if rangee != null:
			ruban.remove_child(rangee)
			rangee.queue_free()
		rangee = _rangee(ruban, Rect2(16, 0, LARGEUR - 72, 66), 22 if niveau < 2 else 14)
		rangee.name = "ClubHistoryRibbonRow"
		_remplir(app, rangee, saison, faits, niveau)
		if rangee.get_combined_minimum_size().x <= place: return

## Deux saisons côte à côte : faits, bilan et affluence de chacune.
static func _ruban_compare(app: Control, ruban: Control, a: Dictionary, b: Dictionary, years: Array, archives: Array) -> void:
	var moitie := (LARGEUR - 40) / 2.0
	var paires := [[a, OR, "ClubHistoryCompareA"], [b, EN_COURS, "ClubHistoryCompareB"]]
	for i in 2:
		var saison: Dictionary = paires[i][0]
		var faits := faits_de(app, saison, years, archives)
		var place := (moitie - 24) * C.density
		var rangee: HBoxContainer
		for niveau in 4:
			if rangee != null:
				ruban.remove_child(rangee)
				rangee.queue_free()
			rangee = _rangee(ruban, Rect2(i * moitie + 12, 0, moitie - 24, 66), 10)
			rangee.name = str(paires[i][2])
			rangee.add_child(_centre(_titre_saison(app, saison, paires[i][1], str(paires[i][2]) + "Open")))
			if niveau < 3:
				for f in faits.size():
					if niveau < 2 or f == 0: rangee.add_child(_puce_fait(faits[f], niveau >= 1, f))
			_bilan_puces(rangee, saison)
			var affluence := _centre(C.h(6))
			affluence.add_child(_centre(C.icon("people", 24, AFFLUENCE)))
			affluence.add_child(C.label(milliers(saison.get("affluence")), 24, Charte.IVOIRE, true, 700))
			rangee.add_child(affluence)
			if rangee.get_combined_minimum_size().x <= place: break
	D.line(ruban, Vector2(moitie, 10), Vector2(moitie, 56), Charte.FILET)
