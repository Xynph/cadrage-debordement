class_name MatchBancPastilles
extends RefCounted
## Pièces communes du banc des remplaçants : fenêtre Équipe (match_equipe_composition.gd) et banc de l'écran 2D.
## Fichier neutre : aucune dépendance vers un écran, aucune commande ; il lit un dictionnaire joueur du direct
## (`live.reserves[i]`, `live.lineup[i]` : `dispo`, `minutes`, `condition`, `injury`, `positionFamiliarityLevels`…).
## API (toutes statiques, `k` = échelle de l'écran, 1.0 par défaut ; polices : 13 px × k, jamais sous 13 px ; rien d'interactif :
## les pièces ignorent la souris, le clic revient à la tuile qui les porte) :
##  - etat_dispo(joueur, live, poste) -> {id, mot, couleur, icone, peut_entrer, aide} : état typé (Prêt, Blessé, Choc,
##    Carton, Exclu, Déjà sorti) et autorisation du moteur au poste demandé (ou à un poste quelconque).
##  - pastille_dispo(joueur, live, k, poste, court) -> Control « BancDispo » : icône + UN mot, à la couleur de l'état ;
##    `court` (banc étroit) : « Sorti » au lieu de « Déjà sorti ».
##  - fraicheur(joueur, k, largeur_jauge) -> Control « BancFraicheur » : jauge de condition + minutes jouées en petit
##    chiffre (« 12′ ») seulement si minutes > 0 ; ou séparément jauge_fraicheur(…) et minutes_jouees(…) (null si 0).
##    `une_seule` (banc étroit) : les minutes prennent la place de la jauge (l'anneau du visage dit déjà la fraîcheur).
##    Jamais le moindre effet du moteur.
##  - niveau_au_poste(joueur, numero) -> int : familiarité 0..4 au maillot `numero` (1-15), -1 si inconnue.
##  - classe_poste(niveau) -> « naturel » | « depanne » | « hors » | « » ; mot_poste, couleur_poste, icone_poste.
##  - marqueur_poste(niveau, k, avec_mot) -> Control « BancAuPoste » : ✓ vert « Au poste », ◐ orange « Dépanne »,
##    ✕ rouge « Hors poste » (icône dessinée + mot : la couleur n'est jamais seule).
##  - dessiner_marqueur(canvas, centre, rayon, niveau) : même marqueur en pastille ronde, à dessiner sur un médaillon.
##  - tracer_icone(canvas, genre, rect, couleur) : icônes « ok », « croix », « demi », « plus », « carton », « choc », « sorti ».
## Couleurs de la charte : gain vert, perte rouge, intensif orange, repos turquoise (`native/godot/ui/charte.gd`).
const Charte = preload("res://ui/charte.gd")
const C = preload("res://ui/immersive08/components.gd")
const Familiarite = preload("res://ui/familiarite_poste.gd")
const MenuJoueur = preload("res://ui/contextual/match_menu_joueur.gd")

## Un état par valeur de `dispo` du moteur (native/engine/model.cjs).
const ETATS := {
	"dispo": {"mot": "Prêt", "icone": "ok", "aide": "Prêt à entrer."},
	"blesse": {"mot": "Blessé", "icone": "plus", "aide": "Blessé : ne peut pas entrer."},
	"hia": {"mot": "Choc", "icone": "choc", "aide": "Contrôle commotion (HIA) : ne peut pas entrer."},
	"carton": {"mot": "Carton", "icone": "carton", "aide": "Carton : ne peut pas entrer."},
	"exclu": {"mot": "Exclu", "icone": "carton", "aide": "Exclu : ne peut plus entrer."},
	"sorti": {"mot": "Déjà sorti", "court": "Sorti", "icone": "sorti", "aide": "Déjà sorti."},
}

static func _couleur_etat(id: String) -> Color:
	match id:
		"dispo": return Charte.GAIN
		"blesse", "exclu": return Charte.PERTE
		"carton": return Charte.INTENSIF
		"hia": return Charte.REPOS
	return Charte.GRIS_VERT

static func _nombre(valeur: Variant, defaut: float) -> float:
	return float(valeur) if valeur is int or valeur is float else defaut

## État de disponibilité du joueur. Sans `dispo` (ancien modèle), seul `injury` parle.
static func etat_dispo(joueur: Dictionary, live: Dictionary = {}, poste: int = -1) -> Dictionary:
	var id := str(joueur.get("dispo", ""))
	if not ETATS.has(id): id = "blesse" if int(joueur.get("injury", 0)) > 0 else "dispo"
	var def: Dictionary = ETATS[id]
	var peut := id == "dispo"
	var aide := str(def.aide)
	var options: Variant = live.get("substitutions")
	# Ancien direct (sans banc v1) : disponibilité de main.
	if options is Array and not bool(live.get("ancienBanc", false)):
		var joueur_id := str(joueur.get("id", ""))
		peut = false
		for option: Variant in options:
			if not option is Dictionary or (poste >= 0 and int(option.get("slot", -1)) != poste): continue
			var entrants: Variant = option.get("eligibleIds", option.get("inIds"))
			if entrants is Array and entrants.any(func(entrant: Variant) -> bool: return str(entrant) == joueur_id):
				peut = true
				break
		if id == "sorti": aide = "Déjà sorti : retour possible." if peut else "Déjà sorti : retour indisponible."
		elif id == "dispo" and not peut: aide = "Aucun changement autorisé." if poste < 0 else "Ne peut pas entrer à ce poste."
	else:
		if id == "sorti":
			peut = _nombre(live.get("retoursTactiquesRestants"), 0.0) > 0.0
			aide = "Déjà sorti : retour tactique possible." if peut else "Déjà sorti : ne peut plus entrer."
		var restants: Variant = live.get("remplacementsRestants", live.get("substitutionsLeft"))
		if (restants is int or restants is float) and int(restants) <= 0:
			peut = false
			aide += " Plus aucun changement."
	return {"id": id, "mot": str(def.mot), "court": str(def.get("court", def.mot)), "couleur": _couleur_etat(id), "icone": str(def.icone), "peut_entrer": peut, "aide": aide}

# --- Icônes dessinées (aucune dépendance aux glyphes de la police) ----------------------------------------------------

class Trace extends RefCounted:
	## Dessine l'icône `genre` dans `rect` sur n'importe quel CanvasItem (Control ou calque de médaillon).
	static func tracer(canvas: CanvasItem, genre: String, rect: Rect2, couleur: Color) -> void:
		var s := minf(rect.size.x, rect.size.y)
		var o := rect.position + (rect.size - Vector2(s, s)) / 2.0
		var epais := maxf(1.6, s * 0.15)
		var p := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * s
		match genre:
			"ok":
				canvas.draw_polyline(PackedVector2Array([p.call(0.12, 0.54), p.call(0.4, 0.82), p.call(0.88, 0.2)]), couleur, epais, true)
			"croix":
				canvas.draw_line(p.call(0.18, 0.18), p.call(0.82, 0.82), couleur, epais, true)
				canvas.draw_line(p.call(0.82, 0.18), p.call(0.18, 0.82), couleur, epais, true)
			"demi":
				canvas.draw_arc(p.call(0.5, 0.5), s * 0.4, 0.0, TAU, 32, couleur, maxf(1.4, s * 0.12), true)
				var pts := PackedVector2Array()
				for i in 13: pts.append(p.call(0.5, 0.5) + Vector2.from_angle(-PI / 2.0 + PI * i / 12.0) * s * 0.4)
				canvas.draw_colored_polygon(pts, couleur)
			"plus":
				canvas.draw_line(p.call(0.5, 0.12), p.call(0.5, 0.88), couleur, epais * 1.2)
				canvas.draw_line(p.call(0.12, 0.5), p.call(0.88, 0.5), couleur, epais * 1.2)
			"carton":
				canvas.draw_rect(Rect2(p.call(0.24, 0.1), Vector2(0.52, 0.8) * s), couleur)
			"choc":
				canvas.draw_arc(p.call(0.5, 0.5), s * 0.42, 0.0, TAU, 32, couleur, maxf(1.4, s * 0.12), true)
				canvas.draw_line(p.call(0.5, 0.26), p.call(0.5, 0.58), couleur, epais)
				canvas.draw_circle(p.call(0.5, 0.76), s * 0.08 + 0.5, couleur)
			"sorti":
				canvas.draw_line(p.call(0.1, 0.5), p.call(0.8, 0.5), couleur, epais)
				canvas.draw_polyline(PackedVector2Array([p.call(0.55, 0.22), p.call(0.88, 0.5), p.call(0.55, 0.78)]), couleur, epais, true)

## Dessine l'icône `genre` dans `rect` sur n'importe quel CanvasItem (Control ou calque de médaillon).
static func tracer_icone(canvas: CanvasItem, genre: String, rect: Rect2, couleur: Color) -> void:
	Trace.tracer(canvas, genre, rect, couleur)

class Icone extends Control:
	var genre := "ok"
	var couleur := Color.WHITE
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		Trace.tracer(self, genre, Rect2(Vector2.ZERO, size), couleur)

static func _icone(genre: String, couleur: Color, cote: int) -> Icone:
	var i := Icone.new()
	i.genre = genre
	i.couleur = couleur
	i.custom_minimum_size = Vector2(cote, cote)
	i.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return i

static var _gras: FontVariation

## DM Sans en 700 : plus lisible à 13 px que le condensé, qui paraît petit en bas de corps.
static func _police_gras() -> Font:
	if _gras == null:
		_gras = FontVariation.new()
		_gras.base_font = C.BODY
		_gras.variation_opentype = {"wght": 700}
	return _gras

## Corps d'un mot de pastille ou de minutes : 13 px à 1080p (plancher de la charte), puis 13 px × k, donc ≥ 13 px
## équivalents 1080p à toute échelle (k = 1,35 à 2560 × 1440 : 18 px réels ; relevé du vérificateur : 16 px = 12 équivalents).
static func taille_mot(k: float = 1.0) -> int:
	return maxi(13, roundi(13.0 * k))

## Hauteur réelle (px) d'une pastille ou des minutes : une ligne de texte de la taille du mot (marges verticales nulles).
static func hauteur_pilule(k: float = 1.0) -> int:
	return ceili(_police_gras().get_height(taille_mot(k)))

## Mot d'une pastille : jamais sous 13 px réels (plancher de la charte au corps de 1080p), et 13 px × k au-delà.
static func _etiquette(texte: String, couleur: Color, k: float, poids: int = 700) -> Label:
	var l := Label.new()
	l.text = texte
	l.add_theme_font_override("font", _police_gras() if poids >= 700 else C.font(poids))
	l.add_theme_font_size_override("font_size", taille_mot(k))
	l.add_theme_color_override("font_color", couleur)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l

## Largeur réelle (px) de la plus large pilule « icône + mot » (état ou poste) : cellule de colonne alignée d'une ligne à l'autre.
static func largeur_pilule(k: float = 1.0) -> int:
	var police := _police_gras()
	var taille := taille_mot(k)
	var plus_large := 0.0
	for mot: String in ["Hors poste", "Déjà sorti", "Dépanne", "Au poste", "Blessé", "Carton", "Exclu", "Choc", "Prêt"]:
		plus_large = maxf(plus_large, police.get_string_size(mot, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x)
	return ceili(plus_large + roundi(13.0 * k) + 3.0 * k + 9.0 * k) + 2

## Largeur réelle (px) de la jauge de fraîcheur et de ses minutes (« 88′ »).
static func largeur_fraicheur(k: float = 1.0, largeur_jauge: float = 40.0) -> int:
	var taille := taille_mot(k)
	return ceili(largeur_jauge * k + 3.0 * k + _police_gras().get_string_size("88′", HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x) + 2

# --- Pastille de disponibilité ----------------------------------------------------------------------------------------

## Pilule teintée (fond à 40 % de la couleur de l'état) : le texte y est clair, seule l'icône prend la couleur franche.
static func _pilule(couleur: Color, k: float) -> PanelContainer:
	var pilule := PanelContainer.new()
	pilule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pilule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var style := StyleBoxFlat.new()
	style.bg_color = Color(couleur, 0.4)
	style.set_corner_radius_all(Charte.RAYON_PILULE)
	style.content_margin_left = 4.0 * k
	style.content_margin_right = 5.0 * k
	style.content_margin_top = 0.0
	style.content_margin_bottom = 0.0
	pilule.add_theme_stylebox_override("panel", style)
	return pilule

## Pilule teintée : icône + un mot. Méta : `etat`, `mot`, `peut_entrer`.
static func pastille_dispo(joueur: Dictionary, live: Dictionary = {}, k: float = 1.0, poste: int = -1, court: bool = false) -> Control:
	var e := etat_dispo(joueur, live, poste)
	var ecrit := str(e.court if court else e.mot)
	var pilule := _pilule(e.couleur, k)
	pilule.name = "BancDispo"
	var rangee := HBoxContainer.new()
	rangee.add_theme_constant_override("separation", roundi(3.0 * k))
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rangee.add_child(_icone(str(e.icone), e.couleur, roundi(13.0 * k)))
	rangee.add_child(_etiquette(ecrit, Charte.IVOIRE, k))
	pilule.add_child(rangee)
	pilule.tooltip_text = str(e.aide)
	pilule.set_meta("etat", str(e.id))
	pilule.set_meta("mot", ecrit)
	pilule.set_meta("peut_entrer", bool(e.peut_entrer))
	return pilule

# --- Fraîcheur --------------------------------------------------------------------------------------------------------

class Jauge extends Control:
	const Charte = preload("res://ui/charte.gd")
	var valeur := 100.0
	var teinte := Color.WHITE
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var piste := StyleBoxFlat.new()
		piste.bg_color = Charte.FILET
		piste.set_corner_radius_all(roundi(size.y / 2.0))
		draw_style_box(piste, Rect2(Vector2.ZERO, size))
		var l := size.x * clampf(valeur / 100.0, 0.0, 1.0)
		if l < 1.0: return
		var plein := StyleBoxFlat.new()
		plein.bg_color = teinte
		plein.set_corner_radius_all(roundi(size.y / 2.0))
		draw_style_box(plein, Rect2(Vector2.ZERO, Vector2(maxf(l, size.y), size.y)))

## Jauge seule (condition 0-100, couleur de MenuJoueur.teinte_energie). Méta : `condition`.
static func jauge_fraicheur(joueur: Dictionary, k: float = 1.0, largeur: float = 40.0) -> Control:
	var condition := clampf(_nombre(joueur.get("condition"), 100.0), 0.0, 100.0)
	var jauge := Jauge.new()
	jauge.name = "BancFraicheurJauge"
	jauge.valeur = condition
	jauge.teinte = MenuJoueur.teinte_energie(condition)
	jauge.custom_minimum_size = Vector2(largeur, maxf(5.0, 6.0 * k))
	jauge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	jauge.tooltip_text = "Fraîcheur %d %%" % roundi(condition)
	jauge.set_meta("condition", roundi(condition))
	return jauge

## Minutes jouées en petit chiffre (« 12′ ») ; null si le joueur n'a pas encore joué.
static func minutes_jouees(joueur: Dictionary, k: float = 1.0) -> Label:
	var minutes := int(_nombre(joueur.get("minutes"), 0.0))
	if minutes <= 0: return null
	var m := _etiquette("%d′" % minutes, Charte.IVOIRE_2, k, 700)
	m.name = "BancMinutes"
	m.tooltip_text = "%d′ jouées" % minutes
	m.set_meta("minutes", minutes)
	return m

## Jauge + minutes jouées côte à côte (pièce d'un seul tenant, pour le banc de l'écran 2D). Méta : `condition`, `minutes`.
static func fraicheur(joueur: Dictionary, k: float = 1.0, largeur_jauge: float = 40.0, une_seule: bool = false) -> Control:
	var rangee := HBoxContainer.new()
	rangee.name = "BancFraicheur"
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rangee.add_theme_constant_override("separation", roundi(3.0 * k))
	rangee.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var jauge := jauge_fraicheur(joueur, k, largeur_jauge * k)
	var condition := int(jauge.get_meta("condition"))
	var m := minutes_jouees(joueur, k)
	if une_seule and m != null: jauge.free()
	else: rangee.add_child(jauge)
	if m != null: rangee.add_child(m)
	rangee.set_meta("condition", condition)
	rangee.set_meta("minutes", int(m.get_meta("minutes")) if m != null else 0)
	rangee.tooltip_text = "Fraîcheur %d %%%s" % [condition, (" · %d′ jouées" % int(m.get_meta("minutes"))) if m != null else ""]
	return rangee

# --- Au poste ---------------------------------------------------------------------------------------------------------

## Familiarité (0 Inadapté … 4 Naturel) du joueur au maillot `numero` ; -1 si inconnue.
static func niveau_au_poste(joueur: Dictionary, numero: int) -> int:
	return Familiarite.niveau(joueur, numero)

## « naturel » (Confirmé, Naturel), « depanne » (Correct, Dépanne : même ligne ou famille voisine), « hors » (Inadapté).
static func classe_poste(niveau: int) -> String:
	if niveau < 0: return ""
	if niveau >= Familiarite.CONFIRME: return "naturel"
	return "depanne" if niveau >= Familiarite.DEPANNE else "hors"

static func mot_poste(niveau: int) -> String:
	return {"naturel": "Au poste", "depanne": "Dépanne", "hors": "Hors poste"}.get(classe_poste(niveau), "")

static func couleur_poste(niveau: int) -> Color:
	return {"naturel": Charte.GAIN, "depanne": Charte.INTENSIF, "hors": Charte.PERTE}.get(classe_poste(niveau), Charte.GRIS_VERT)

static func icone_poste(niveau: int) -> String:
	return {"naturel": "ok", "depanne": "demi", "hors": "croix"}.get(classe_poste(niveau), "")

## Marqueur de tuile : pilule icône + mot (ou icône seule). Rien (Control vide) si la familiarité est inconnue.
static func marqueur_poste(niveau: int, k: float = 1.0, avec_mot: bool = true) -> Control:
	var classe := classe_poste(niveau)
	var racine: Control
	if classe.is_empty():
		racine = HBoxContainer.new()
		racine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	else:
		# Même pilule teintée que la disponibilité : texte clair, icône à la couleur franche (la couleur n'est jamais seule).
		var couleur := couleur_poste(niveau)
		racine = _pilule(couleur, k)
		var rangee := HBoxContainer.new()
		rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rangee.add_theme_constant_override("separation", roundi(3.0 * k))
		rangee.add_child(_icone(icone_poste(niveau), couleur, roundi(13.0 * k)))
		if avec_mot: rangee.add_child(_etiquette(mot_poste(niveau), Charte.IVOIRE, k))
		racine.add_child(rangee)
		racine.tooltip_text = "%s : %s" % [mot_poste(niveau), Familiarite.mot(niveau)]
	racine.name = "BancAuPoste"
	racine.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	racine.set_meta("niveau", niveau)
	racine.set_meta("classe", classe)
	racine.set_meta("mot", mot_poste(niveau))
	return racine

## Même marqueur en pastille ronde sur fond sombre, à dessiner sur un médaillon du terrain.
static func dessiner_marqueur(canvas: CanvasItem, centre: Vector2, rayon: float, niveau: int) -> void:
	if classe_poste(niveau).is_empty(): return
	var couleur := couleur_poste(niveau)
	canvas.draw_circle(centre, rayon, Charte.FOND)
	canvas.draw_arc(centre, rayon - 1.0, 0.0, TAU, 32, couleur, 2.0, true)
	tracer_icone(canvas, icone_poste(niveau), Rect2(centre - Vector2.ONE * rayon * 0.62, Vector2.ONE * rayon * 1.24), couleur)
