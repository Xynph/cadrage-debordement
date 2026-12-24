extends Control
## Formation › « Suivi des jeunes » (sous-page), choix de Léo du 07/12/2026 (audit `formation-suivi` B « Classement de
## progression ») : une ligne par jeune posé sur l'échelle E → S (niveau du début de saison → niveau actuel, potentiel en
## pointillés), tri « qui progresse le plus », cases à cocher et barre du bas qui donne l'objectif d'un clic aux cochés.
## Données : `clubLife.youthDevelopment` (objectifs, bilans) et `decisions.development` (niveau du début de saison,
## flèches). Lettres du staff seulement, jamais les chiffres du moteur. Aucune règle ici : commandes existantes
## `youth_development_enable` et `youth_development_plan`, `youth_development_plans` quand plusieurs jeunes sont cochés (un seul envoi).
## La pastille d'objectif d'une ligne ouvre le suivi détaillé du jeune (petite fenêtre dans la page).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Ferme = preload("res://ui/ferme.gd")
const Champs = preload("res://ui/immersive08/champs_charte.gd")
const Notation = preload("res://ui/notation_staff.gd")
const K = preload("res://ui/player_knowledge_text.gd")
const U = preload("res://ui/management_state.gd")
const G = preload("res://ui/carnet_skin.gd")
const Pieces = preload("res://ui/immersive08/centre_compact_pieces.gd")
const CarteSurvol = preload("res://ui/carte_joueur_survol.gd")
const Jauges = preload("res://ui/jeune_jauges.gd")

const TEXTE_REMISE := "La progression ciblée en cours repart de zéro."
const LARGEUR := 2248.0
const HAUTEUR := 1244.0
const LIGNES := 14
const PAS_LIGNE := 66.0
const HAUT_LIGNES := 108.0
const ECHELLE_X := 566.0
const ECHELLE_L := 790.0
const VERT := Color("6fcf8a")
const JAUNE := Color("e8c24a")
const ROUGE := Color("e8605a")
const BLEU := Color("5b9bd5")
const ORANGE := Color("e0a04a")
const VIOLET := Color("a88bd6")
const TURQUOISE := Color("4fb3a9")
const TRIS := [["progression", "Qui progresse le plus"], ["potentiel", "Potentiel"], ["age", "Âge"], ["minutes", "Minutes"]]
## Objectifs de la barre : clé du moteur → [mot, couleur, dessin (maquette)].
const OBJECTIFS := {
	"general": ["Général", BLEU, '<circle cx="12" cy="12" r="8"/><circle cx="12" cy="12" r="4"/><circle cx="12" cy="12" r="1"/>'],
	"scrum": ["Mêlée", ORANGE, '<circle cx="8" cy="9" r="2.5"/><circle cx="16" cy="9" r="2.5"/><path d="M4 19c0-3 2-5 4-5s4 2 4 5M12 19c0-3 2-5 4-5s4 2 4 5"/>'],
	"lineout": ["Touche", TURQUOISE, '<path d="M12 21V9M8 13l4-4 4 4M7 5h10"/><circle cx="12" cy="4" r="1.5"/>'],
	"tackle": ["Plaquage", ROUGE, '<path d="M4 18l6-6 3 3 7-7M14 8h6v6"/>'],
	"pass": ["Passe", VERT, '<path d="M3 17C7 8 14 6 20 8M16 4l4 4-4 4"/>'],
	"kick": ["Pied", JAUNE, '<path d="M7 4v9l-3 4h9l2-3h5"/><circle cx="18" cy="8" r="2.5"/>'],
	"goal": ["But", JAUNE, '<path d="M6 3v18M18 3v18M6 12h12"/>'],
	"speed": ["Vitesse", VIOLET, '<path d="M3 12h7M5 8h8M5 16h8M15 6l6 6-6 6"/>'],
	"power": ["Puissance", VERT, '<path d="M6 15c0-4 2-9 6-9 2 0 3 1 3 3h-3M6 15c3 3 10 3 13-1-1-3-4-4-7-3"/>'],
	"stamina": ["Endurance", ROUGE, '<path d="M3 12h4l2-6 4 12 2-6h6"/>'],
	"mental": ["Mental", BLEU, '<path d="M12 3l8 6-8 12-8-12z"/>'],
	"discipline": ["Discipline", TURQUOISE, '<path d="M12 3l7 3v5c0 5-3 8-7 10-4-2-7-5-7-10V6z"/>'],
}
## Répartitions du moteur (part générale / ciblée) : [étiquette, plan, nom du plan].
const PARTS := [["100/0", "general", "Progression générale"], ["75/25", "integration", "Passage chez les professionnels"], ["50/50", "specialist", "Qualité au poste"]]

static var _dessins: Dictionary = {}

var app: Control
var etat: Dictionary
var jeunes: Array = []
var suites: Dictionary = {}
var liste: Control
var barre: Control
var entete: Control
var filtres: Control
var recherche: LineEdit

static func build(application: Control, page: Control, joueur: String = "") -> void:
	var vue: Control = new()
	vue.app = application
	vue.name = "FormationSubpage_suivi"
	vue.mouse_filter = Control.MOUSE_FILTER_PASS
	page.add_child(vue)
	D.place(vue, Rect2(0, 0, LARGEUR, HAUTEUR))
	vue._monter(joueur)

func _monter(joueur: String) -> void:
	if not app.management_ui.get("youth_development") is Dictionary:
		app.management_ui.youth_development = {"page": 0, "query": "", "stage": 0, "review": false}
	etat = app.management_ui.youth_development
	if not etat.get("selection") is Dictionary: etat.selection = {}
	if not etat.has("tri"): etat.tri = "progression"
	jeunes = _donnees().get("players", [])
	var developpement: Dictionary = app.model.get("decisions", {}).get("development", {})
	for groupe in ["academy", "professionals"]:
		for p: Dictionary in developpement.get(groupe, []): suites[str(p.get("id", ""))] = p
	var presents := {}
	for p: Dictionary in jeunes: presents[str(p.id)] = true
	for id: String in etat.selection.keys():
		if not presents.has(id): etat.selection.erase(id)
	# Page ouverte depuis un jeune précis : il est coché et sa page affichée, une seule fois.
	if not joueur.is_empty() and str(etat.get("vise", "")) != joueur:
		etat.vise = joueur
		etat.query = ""; etat.stage = 0; etat.review = false
		if presents.has(joueur):
			etat.selection = {joueur: true}
			var rang := _montres().map(func(p: Dictionary): return str(p.id)).find(joueur)
			etat.page = maxi(0, rang) / LIGNES
	entete = _calque(self, Rect2(0, 0, LARGEUR, 64))
	var cadre := D.rect(self, Rect2(0, 76, LARGEUR, HAUTEUR - 76), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	cadre.name = "YouthDevelopmentPanel"
	cadre.mouse_filter = Control.MOUSE_FILTER_PASS
	filtres = _calque(cadre, Rect2(0, 0, LARGEUR, 72))
	liste = _calque(cadre, Rect2(0, 72, LARGEUR, 982))
	liste.name = "YouthDevelopmentRows"
	barre = _calque(cadre, Rect2(18, 1060, LARGEUR - 36, 92))
	_dessiner_filtres()
	_dessiner()

func _donnees() -> Dictionary:
	return app.model.get("clubLife", {}).get("youthDevelopment", {})

## Pourquoi les objectifs sont fermés (clé ou mot de ui/ferme.gd), « » quand ils sont ouverts. Le moteur ne donne que
## `locked` (match en cours, séance déjà faite, ou hors saison régulière) : la cause se lit dans `meta`.
func _motif_plan() -> String:
	var data := _donnees()
	if not data.get("enabled", false): return "a_activer"
	if not data.get("locked", false): return ""
	var cle: String = Ferme.periode(app)
	if cle != "ferme": return cle
	var meta: Dictionary = app.model.get("meta", {}) if app.model.get("meta") is Dictionary else {}
	if meta.get("phase") != null and str(meta.get("phase")) != "league": return "Phase finale"
	return "seance_faite" if bool(meta.get("trained", false)) else "ferme"

# --- Briques ------------------------------------------------------------------------------------------------------------

func _calque(parent: Control, zone: Rect2) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	D.place(c, zone)
	return c

func _vider(noeud: Control) -> void:
	for enfant in noeud.get_children():
		noeud.remove_child(enfant)
		enfant.queue_free()

## Largeur d'un texte en unités du gabarit, plancher de police compris.
func _mesure(texte: String, taille: int, poids: int = 700) -> float:
	return C.font(poids).get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(taille)).x / C.density

func _boite(fond: Color, contour: Color = Color.TRANSPARENT, rayon: float = 12.0, epaisseur: float = 1.5) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fond
	s.border_color = contour
	if contour.a > 0.0: s.set_border_width_all(maxi(1, C.px(epaisseur)))
	s.set_corner_radius_all(C.px(rayon))
	s.anti_aliasing = true
	return s

## Bouton nu posé en absolu : fond, survol et focus ; le contenu est dessiné par-dessus (souris ignorée).
func _bouton(parent: Control, zone: Rect2, id: String, action: Callable, fond: Color = Color.TRANSPARENT, contour: Color = Color.TRANSPARENT, rayon: float = 12.0, survol: Color = Color(1, 1, 1, 0.06)) -> Button:
	var b := Button.new()
	b.name = id
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal", _boite(fond, contour, rayon))
	b.add_theme_stylebox_override("disabled", _boite(fond, contour, rayon))
	var dessus := _boite(fond.blend(survol), contour, rayon)
	for cle in ["hover", "pressed", "hover_pressed"]: b.add_theme_stylebox_override(cle, dessus)
	b.add_theme_stylebox_override("focus", _boite(Color.TRANSPARENT, Charte.OR, rayon, 2.0))
	b.set_meta("style_charte", true)
	b.set_meta("immersive_style_applied", true)
	if action.is_valid(): b.pressed.connect(action)
	parent.add_child(b)
	D.place(b, zone)
	return b

func _texte(parent: Control, x: float, centre_y: float, valeur: String, taille: int, couleur: Color = Charte.IVOIRE, poids: int = 700, largeur: float = 0.0, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := C.label(valeur, taille, couleur, true, poids)
	var police: Font = C.font(poids)
	var corps := C.font_px(taille)
	var large := largeur if largeur > 0.0 else _mesure(l.text, taille, poids) + 4.0
	var gauche := x - large if align == HORIZONTAL_ALIGNMENT_RIGHT else x - large / 2.0 if align == HORIZONTAL_ALIGNMENT_CENTER else x
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(l)
	l.position = Vector2(C.px(gauche), C.px(centre_y) - police.get_height(corps) / 2.0)
	l.size = Vector2(C.px(large), police.get_height(corps))
	return l

static func _dessin(cle: String, couleur: Color) -> Texture2D:
	var id := cle + couleur.to_html()
	if _dessins.has(id): return _dessins[id]
	var corps: String = OBJECTIFS[cle][2]
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 24 24" fill="none" stroke="#%s" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">%s</svg>' % [couleur.to_html(false), corps]
	var image := Image.new()
	if image.load_svg_from_string(svg) != OK: return null
	_dessins[id] = ImageTexture.create_from_image(image)
	return _dessins[id]

func _image(parent: Control, texture: Texture2D, zone: Rect2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = texture
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	D.place(t, zone)
	return t

func _symbole(parent: Control, id: String, zone: Rect2, couleur: Color) -> void:
	var icone := C.icon(id, C.px(zone.size.x), couleur)
	icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icone.custom_minimum_size = Vector2.ZERO
	parent.add_child(icone)
	D.place(icone, zone)

## Pastille colorée (voile + mot), largeur au texte ; renvoie [nœud, largeur].
func _pastille(parent: Control, x: float, centre_y: float, texte: String, couleur: Color, id: String, bulle: String = "", symbole: String = "") -> Array:
	var large := _mesure(texte, 20) + 28.0 + (30.0 if not symbole.is_empty() else 0.0)
	var fond := D.rect(parent, Rect2(x, centre_y - 19, large, 38), Color(couleur, 0.16), 9)
	fond.name = id
	if not symbole.is_empty(): _symbole(fond, symbole, Rect2(12, 8, 22, 22), couleur)
	_texte(fond, 14 + (30.0 if not symbole.is_empty() else 0.0), 19, texte, 20, couleur)
	if not bulle.is_empty():
		fond.tooltip_text = bulle
		fond.mouse_filter = Control.MOUSE_FILTER_PASS
	return [fond, large]

## Puce de tri ou de filtre (active : aplat ivoire) ; renvoie sa largeur.
func _puce(parent: Control, x: float, y: float, texte: String, nombre: String, couleur: Color, active: bool, id: String, action: Callable) -> float:
	var large := _mesure(texte, 22) + (_mesure(nombre, 22, 800) + 10.0 if not nombre.is_empty() else 0.0) + 36.0
	var b := _bouton(parent, Rect2(x, y, large, 48), id, action, Charte.IVOIRE if active else Color.TRANSPARENT, Color.TRANSPARENT if active else Charte.FILET, 24.0, Color(0.5, 0.5, 0.5, 0.15))
	b.toggle_mode = false
	b.set_meta("active", active)
	b.accessibility_name = texte + (" " + nombre if not nombre.is_empty() else "")
	_texte(b, 18, 24, texte, 22, Charte.ENCRE if active else Charte.IVOIRE)
	if not nombre.is_empty(): _texte(b, large - 18, 24, nombre, 22, Charte.ENCRE if active else couleur, 800, 0, HORIZONTAL_ALIGNMENT_RIGHT)
	return large

# --- En-tête ------------------------------------------------------------------------------------------------------------

func _dessiner_entete(montres: int) -> void:
	_vider(entete)
	var retour := _bouton(entete, Rect2(0, 6, 52, 52), "FormationRetour", func(): load("res://ui/immersive08/formation_pages.gd").fermer(app), Charte.PANNEAU, Charte.FILET, 26.0)
	retour.accessibility_name = "Retour à la formation"
	_texte(retour, 26, 25, "←", 28, Charte.IVOIRE, 700, 0, HORIZONTAL_ALIGNMENT_CENTER)
	var titre := _texte(entete, 70, 32, "SUIVI DES JEUNES", 54, Charte.IVOIRE, 800)
	titre.add_theme_font_override("font", Charte.TITRE_EXTRA)
	titre.size.x = Charte.TITRE_EXTRA.get_string_size(titre.text, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(54)).x + 4
	titre.name = "FormationSubpageTitle"
	var x := titre.position.x / C.density + titre.size.x / C.density + 12.0
	var info := C.icon("info", C.px(24), Charte.IVOIRE_2)
	info.name = "YouthDevelopmentInfo"
	var Vue: Script = load("res://ui/youth_development_view.gd")
	info.tooltip_text = "%s\n\n%s\n%s" % [Vue.TEXTE_REGLES, Vue.TEXTE_TRAVAIL, Vue.TEXTE_ANNUEL]
	info.mouse_filter = Control.MOUSE_FILTER_STOP
	info.mouse_default_cursor_shape = Control.CURSOR_HELP
	# Plus d'infobulle au survol (Léo, 08/12/2026) : ce « i » n'ouvrirait rien.
	info.visible = false
	info.custom_minimum_size = Vector2.ZERO
	entete.add_child(info)
	D.place(info, Rect2(x, 20, 24, 24))
	x += 44.0
	var academie := jeunes.filter(func(p: Dictionary): return str(p.get("stage", "")) == "academy").size()
	var a_revoir := jeunes.filter(_a_revoir).size()
	for t: Array in [["YouthTileCount", montres, "jeunes" if montres > 1 else "jeune", Charte.IVOIRE, 0, false], ["YouthTileAcademy", academie, "académie", VERT, 1, false],
			["YouthTilePro", jeunes.size() - academie, "pros" if jeunes.size() - academie > 1 else "pro", BLEU, 2, false], ["YouthTileReview", a_revoir, "à revoir", ORANGE, 0, true]]:
		var nombre := str(t[1])
		var mot := str(t[2]).to_upper()
		var large := _mesure(nombre, 34, 800) + _mesure(mot, 20) + 38.0
		var tuile := _bouton(entete, Rect2(x, 6, large, 52), str(t[0]), _filtrer.bind(int(t[4]), bool(t[5])), Charte.PANNEAU)
		tuile.accessibility_name = "%s %s" % [nombre, str(t[2])]
		var chiffre := _texte(tuile, 14, 26, nombre, 34, t[3], 800)
		chiffre.name = "YouthTileNumber"
		_texte(tuile, large - 14, 29, mot, 20, Charte.IVOIRE_2, 700, 0, HORIZONTAL_ALIGNMENT_RIGHT)
		x += large + 14.0
	x += 8.0
	var data := _donnees()
	var actif: bool = data.get("enabled", false)
	x += float(_pastille(entete, x, 32, "SUIVI ACTIF" if actif else "SUIVI À DÉMARRER", VERT if actif else ORANGE, "YouthTrackingState", "", "check" if actif else "clock")[1]) + 12.0
	if actif and data.get("locked", false):
		Ferme.entete(entete, Rect2(x, 13, 0, 38), _motif_plan(), "YouthDevelopmentLocked", "Ils se révisent avant la séance, hors match et pendant la saison régulière.")
	if data.get("canEnable", false):
		var envoye: bool = etat.get("suivi_envoye", false) and app.waiting
		var mot := "✓  Suivi démarré" if envoye else "Démarrer le suivi"
		var large := _mesure(mot, 26, 800) + 60.0
		var demarrer := _bouton(entete, Rect2(LARGEUR - large, 4, large, 56), "YouthDevelopmentEnable", Callable(), Charte.OR, Color.TRANSPARENT, 28.0, Color(1, 1, 1, 0.18))
		demarrer.disabled = app.waiting
		demarrer.accessibility_name = "Démarrer le suivi des jeunes"
		var libelle := _texte(demarrer, large / 2.0, 28, mot, 26, Charte.ENCRE, 800, 0, HORIZONTAL_ALIGNMENT_CENTER)
		demarrer.pressed.connect(func():
			etat.suivi_envoye = true
			demarrer.disabled = true
			libelle.text = "✓  Suivi démarré"
			app._command("youth_development_enable", {"confirmed": true, "context": _donnees().get("context", {}).duplicate(true)}))

# --- Tri et filtres -----------------------------------------------------------------------------------------------------

func _dessiner_filtres() -> void:
	var texte := recherche.text if recherche != null else str(etat.get("query", ""))
	var avait := recherche != null and recherche.has_focus()
	_vider(filtres)
	var x := 18.0
	for t: Array in TRIS:
		var cle := str(t[0])
		x += _puce(filtres, x, 12, ("↑  " if etat.tri == cle else "") + str(t[1]), "", Charte.IVOIRE, etat.tri == cle, "YouthSort_" + cle, func():
			etat.tri = cle; etat.page = 0
			_dessiner_filtres(); _dessiner()) + 8.0
	D.line(filtres, Vector2(x + 6, 20), Vector2(x + 6, 52), Charte.FILET)
	x += 22.0
	var academie := jeunes.filter(func(p: Dictionary): return str(p.get("stage", "")) == "academy").size()
	var a_revoir := jeunes.filter(_a_revoir).size()
	var revue := bool(etat.get("review", false))
	var stade := int(etat.get("stage", 0))
	for f: Array in [["YouthStage_0", "Tous", jeunes.size(), Charte.IVOIRE, 0], ["YouthStage_1", "Académie", academie, VERT, 1], ["YouthStage_2", "Jeunes pros", jeunes.size() - academie, BLEU, 2]]:
		x += _puce(filtres, x, 12, str(f[1]), str(f[2]), f[3], not revue and stade == int(f[4]), str(f[0]), _filtrer.bind(int(f[4]), false)) + 8.0
	_puce(filtres, x, 12, "À revoir", str(a_revoir), ORANGE, revue, "YouthReviewFilter", func(): _filtrer(0, not bool(etat.get("review", false))))
	recherche = LineEdit.new()
	recherche.name = "YouthDevelopmentSearch"
	recherche.placeholder_text = "Nom ou poste"
	recherche.text = texte
	recherche.caret_column = texte.length()
	filtres.add_child(recherche)
	Champs.champ(recherche)
	D.place(recherche, Rect2(LARGEUR - 318, 12, 300, 48))
	recherche.text_changed.connect(func(valeur: String):
		etat.query = valeur; etat.page = 0
		_dessiner())
	if avait: recherche.grab_focus.call_deferred()

func _filtrer(stade: int, revue: bool) -> void:
	etat.stage = stade; etat.review = revue; etat.query = ""; etat.page = 0
	if recherche != null: recherche.text = ""
	_dessiner_filtres()
	_dessiner()

func _a_revoir(p: Dictionary) -> bool:
	return str(p.get("review", {}).get("status", "")) in ["review", "context"]

func _indice(p: Dictionary, champ: String) -> int:
	return int(Notation.lettre_champ(p, champ, K.owned(p, champ == "rating")).get("bas", -1))

func _depart(p: Dictionary) -> int:
	var valeur: Variant = suites.get(str(p.id), {}).get("development", {}).get("seasonStart")
	if not K.number(valeur): return -1
	return int(Notation.lettre_passee(app.model, p, valeur, K.owned(p, true)).get("bas", -1))

## Cran des flèches de progression, ramené au langage ▲▲ ▲ = ▼ ▼▼.
func _cran(p: Dictionary) -> int:
	var f: Variant = suites.get(str(p.id), {}).get("fleches")
	return clampi(int(f.get("n", 0)), -2, 2) if f is Dictionary else 0

## Jeunes retenus par la recherche et les filtres, dans l'ordre du tri choisi (valeurs montrées seulement).
func _montres() -> Array:
	var mots := U.fold(str(etat.get("query", ""))).strip_edges()
	var stade := int(etat.get("stage", 0))
	var montres := jeunes.filter(func(p: Dictionary):
		if not mots.is_empty() and not U.fold(str(p.name) + " " + str(p.pos)).contains(mots): return false
		if stade > 0 and str(p.stage) != ["", "academy", "professional"][stade]: return false
		return not etat.get("review", false) or _a_revoir(p))
	var cles := {}
	for p: Dictionary in montres:
		var niveau := _indice(p, "rating")
		var depart := _depart(p)
		var gain := niveau - depart if niveau >= 0 and depart >= 0 else 0
		match str(etat.tri):
			"potentiel": cles[str(p.id)] = [_indice(p, "potential"), niveau]
			"age": cles[str(p.id)] = [-int(p.get("age", 0)), niveau]
			"minutes": cles[str(p.id)] = [int(p.get("careerMinutes", 0)), niveau]
			_: cles[str(p.id)] = [gain * 10 + _cran(p), niveau]
	montres.sort_custom(func(a: Dictionary, b: Dictionary):
		var ka: Array = cles[str(a.id)]
		var kb: Array = cles[str(b.id)]
		if ka[0] != kb[0]: return ka[0] > kb[0]
		if ka[1] != kb[1]: return ka[1] > kb[1]
		return Notation.nom_avant(a, b))
	return montres

# --- Liste --------------------------------------------------------------------------------------------------------------

func _dessiner() -> void:
	var montres := _montres()
	var pages := maxi(1, ceili(float(montres.size()) / LIGNES))
	etat.page = clampi(int(etat.get("page", 0)), 0, pages - 1)
	_dessiner_entete(montres.size())
	_vider(liste)
	_colonnes(montres, pages)
	var debut := int(etat.page) * LIGNES
	var rang := 0
	for p: Dictionary in montres.slice(debut, debut + LIGNES):
		_ligne(p, debut + rang + 1, HAUT_LIGNES - 72.0 + rang * PAS_LIGNE)
		rang += 1
	if montres.is_empty():
		var vide := _texte(liste, LARGEUR / 2.0, 420, "Aucun jeune", 30, Charte.IVOIRE_2, 700, 0, HORIZONTAL_ALIGNMENT_CENTER)
		vide.name = "YouthDevelopmentEmpty"
	_dessiner_barre()

func _echelle(i: float) -> float:
	return ECHELLE_X + 20.0 + i / float(Notation.LETTRES.size() - 1) * (ECHELLE_L - 70.0)

func _colonnes(montres: Array, pages: int) -> void:
	var ids := montres.map(func(p: Dictionary): return str(p.id))
	var tous: bool = not ids.is_empty() and ids.all(func(id: String): return etat.selection.has(id))
	_case(liste, Rect2(22, 3, 30, 30), tous, "YouthSelectAll", func():
		for id: String in ids:
			if tous: etat.selection.erase(id)
			else: etat.selection[id] = true
		_dessiner())
	_texte(liste, 112, 18, "#", 20, Charte.IVOIRE_3, 700, 0, HORIZONTAL_ALIGNMENT_RIGHT)
	_texte(liste, 198, 18, "JOUEUR", 20, Charte.IVOIRE_3)
	for famille: String in ["E", "D", "C", "B", "A", "S"]:
		var i := Notation.LETTRES.find(famille) if famille != "S" else Notation.LETTRES.find("S")
		var lettre := _texte(liste, _echelle(i), 18, famille, 22, Notation.couleur(i), 800, 0, HORIZONTAL_ALIGNMENT_CENTER)
		lettre.name = "YouthAxis_" + famille
	if pages > 1:
		var precedent := _bouton(liste, Rect2(1372, 0, 36, 36), "YouthDevelopmentPrevious", func(): etat.page -= 1; _dessiner(), Color.TRANSPARENT, Charte.FILET, 18.0)
		precedent.disabled = int(etat.page) == 0
		precedent.accessibility_name = "Page précédente"
		_texte(precedent, 18, 17, "‹", 28, Charte.IVOIRE_3 if precedent.disabled else Charte.IVOIRE, 700, 0, HORIZONTAL_ALIGNMENT_CENTER)
		var numero := _texte(liste, 1448, 18, "%d/%d" % [int(etat.page) + 1, pages], 20, Charte.IVOIRE_2, 700, 70, HORIZONTAL_ALIGNMENT_CENTER)
		numero.name = "YouthDevelopmentPage"
		var suivant := _bouton(liste, Rect2(1488, 0, 36, 36), "YouthDevelopmentNext", func(): etat.page += 1; _dessiner(), Color.TRANSPARENT, Charte.FILET, 18.0)
		suivant.disabled = int(etat.page) >= pages - 1
		suivant.accessibility_name = "Page suivante"
		_texte(suivant, 18, 17, "›", 28, Charte.IVOIRE_3 if suivant.disabled else Charte.IVOIRE, 700, 0, HORIZONTAL_ALIGNMENT_CENTER)
	_texte(liste, 1556, 18, "CONDITION", 20, Charte.IVOIRE_3)
	_texte(liste, 1710, 18, "FATIGUE", 20, Charte.IVOIRE_3)
	_texte(liste, 1920, 18, "BLESSURE", 20, Charte.IVOIRE_3, 700, 0, HORIZONTAL_ALIGNMENT_CENTER)
	_texte(liste, 2040, 18, "OBJ.", 20, Charte.IVOIRE_3, 700, 0, HORIZONTAL_ALIGNMENT_CENTER)
	_texte(liste, 2212, 18, "MINUTES", 20, Charte.IVOIRE_3, 700, 0, HORIZONTAL_ALIGNMENT_RIGHT)

func _case(parent: Control, zone: Rect2, cochee: bool, id: String, action: Callable) -> Button:
	var b := _bouton(parent, zone, id, action, Charte.OR if cochee else Color.TRANSPARENT, Charte.OR if cochee else Color(Charte.IVOIRE, 0.35), 8.0)
	b.set_meta("cochee", cochee)
	b.accessibility_name = "Décocher" if cochee else "Cocher"
	if cochee: _symbole(b, "check", Rect2(4, 4, 22, 22), Charte.ENCRE)
	return b

func _basculer(id: String) -> void:
	if etat.selection.has(id): etat.selection.erase(id)
	else: etat.selection[id] = true
	_dessiner()
	var case_ := find_child("YouthSelect_" + id.validate_node_name(), true, false) as Control
	if case_ != null: case_.grab_focus.call_deferred()

func _ligne(p: Dictionary, rang: int, y: float) -> void:
	var id := str(p.id)
	var choisi: bool = etat.selection.has(id)
	var ligne := _calque(liste, Rect2(18, y, LARGEUR - 36, PAS_LIGNE))
	ligne.name = "YouthRow_" + id.validate_node_name()
	ligne.set_meta("player_id", id)
	load("res://ui/survol_ligne.gd").rayer_ligne(ligne, rang)
	var fond := _bouton(ligne, Rect2(0, 1, LARGEUR - 36, PAS_LIGNE - 2), "YouthRowArea", _basculer.bind(id), Color(Charte.OR, 0.08) if choisi else Color.TRANSPARENT, Color.TRANSPARENT, 6.0, Color(1, 1, 1, 0.05))
	fond.focus_mode = Control.FOCUS_NONE
	if choisi: D.rect(ligne, Rect2(0, 1, 5, PAS_LIGNE - 2), Charte.OR, 2)
	D.line(ligne, Vector2(0, PAS_LIGNE), Vector2(LARGEUR - 36, PAS_LIGNE), Charte.FILET)
	var m := PAS_LIGNE / 2.0
	_case(ligne, Rect2(4, m - 15, 30, 30), choisi, "YouthSelect_" + id.validate_node_name(), _basculer.bind(id))
	var numero := _texte(ligne, 94, m, str(rang), 28, Charte.IVOIRE_3, 800, 0, HORIZONTAL_ALIGNMENT_RIGHT)
	numero.add_theme_font_override("font", Charte.TITRE_EXTRA)
	_portrait(ligne, p, Rect2(114, m - 27, 54, 54))
	_nom(ligne, p, Rect2(180, 3, 360, 36))
	_texte(ligne, 180, 49, "%s · %s ans" % [str(p.pos), G.n(p.age)], 18, Charte.IVOIRE_2, 600, 360)
	_progression(ligne, p, m)
	var cran := _cran(p)
	var tendance := _texte(ligne, 1420, m, "▲▲" if cran == 2 else "▲" if cran == 1 else "▼▼" if cran == -2 else "▼" if cran == -1 else "=", 24, VERT if cran > 0 else ROUGE if cran < 0 else Charte.IVOIRE_2, 800, 90, HORIZONTAL_ALIGNMENT_CENTER)
	tendance.name = "YouthTrend"
	var condition := float(p.get("condition", 0))
	var fatigue := float(p.get("fatigue", 0))
	_jauge(ligne, p, "YouthCondition", 1536, condition, VERT if condition >= 80 else JAUNE if condition >= 60 else ROUGE)
	_jauge(ligne, p, "YouthFatigue", 1690, fatigue, VERT if fatigue <= 25 else JAUNE if fatigue <= 50 else ROUGE)
	var blesse := _bouton(ligne, Rect2(1838, 10, 128, PAS_LIGNE - 20), "YouthInjury", _fiche.bind(p, 0))
	blesse.accessibility_name = "Disponibilité"
	var semaines := int(p.get("injury", 0))
	if semaines > 0:
		var large := _mesure("+ %d SEM." % semaines, 20) + 24.0
		var rouge := D.rect(blesse, Rect2(64 - large / 2.0, 6, large, 34), Color(ROUGE, 0.2), 9)
		_texte(rouge, large / 2.0, 17, "+ %d SEM." % semaines, 20, ROUGE, 700, 0, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		D.rect(blesse, Rect2(46, 5, 36, 36), Color(VERT, 0.14), 18)
		_symbole(blesse, "check", Rect2(53, 12, 22, 22), VERT)
	_objectif_ligne(ligne, p, m)
	var minutes := _bouton(ligne, Rect2(2068, 10, 140, PAS_LIGNE - 20), "YouthMinutes", _fiche.bind(p, 2))
	minutes.tooltip_text = "Minutes de carrière"
	# « min » au plancher (1280 × 720) est plus large : le chiffre recule pour ne pas le toucher.
	var fin_chiffre := minf(98.0, 136.0 - _mesure("min", 18, 600) - 8.0) if C.plancher > C.px(18) else 98.0
	_texte(minutes, fin_chiffre, 23, G.n(p.get("careerMinutes", 0)), 26, TURQUOISE, 800, 0, HORIZONTAL_ALIGNMENT_RIGHT)
	_texte(minutes, 136, 25, "min", 18, Charte.IVOIRE_3, 600, 0, HORIZONTAL_ALIGNMENT_RIGHT)

## Visage rond (maquette) : le disque sert de masque à l'image.
func _portrait(parent: Control, p: Dictionary, zone: Rect2) -> void:
	var porte := D.rect(parent, zone, Charte.PANNEAU_3, ceili(zone.size.x / 2.0))
	porte.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var image := Pieces._portrait(porte, p, C.px(zone.size.x))
	image.position = Vector2.ZERO
	image.size = Vector2.ONE * C.px(zone.size.x)

## Nom : clic = fiche complète ; (i) juste après = mini-fiche.
func _nom(parent: Control, p: Dictionary, zone: Rect2) -> void:
	var id := str(p.id)
	var cible := {"kind": "player" if str(p.get("stage", "")) == "professional" else "academy", "id": id}
	if not app.navigation_controller.entity_available(cible):
		_texte(parent, zone.position.x, zone.position.y + zone.size.y / 2.0, str(p.name), 26, Charte.IVOIRE, 700, zone.size.x)
		return
	var lien := Button.new()
	lien.name = "YouthName_" + id.validate_node_name()
	lien.text = str(p.name)
	lien.flat = true
	lien.focus_mode = Control.FOCUS_ALL
	lien.accessibility_name = "Ouvrir la fiche · " + lien.text
	C.style_bouton_lien(lien, 26, true)
	for cle in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := lien.get_theme_stylebox(cle).duplicate() as StyleBox
		style.content_margin_left = 0; style.content_margin_right = 0
		style.content_margin_top = 0; style.content_margin_bottom = 0
		lien.add_theme_stylebox_override(cle, style)
	lien.set_meta("style_charte", true)
	lien.set_meta("immersive_style_applied", true)
	lien.pressed.connect(func(): app.navigation_controller.open_entity(cible))
	parent.add_child(lien)
	lien.position = zone.position * C.density
	lien.size = Vector2(minf(lien.get_combined_minimum_size().x, C.px(zone.size.x - 40)), C.px(zone.size.y))
	lien.clip_text = false
	CarteSurvol.lier_info(app, lien, id, "squad" if str(p.get("stage", "")) == "professional" else "academy")

func _fiche(p: Dictionary, onglet: int) -> void:
	var professionnel := str(p.get("stage", "")) == "professional"
	var cible := {"kind": "player" if professionnel else "academy", "id": str(p.id)}
	if not app.navigation_controller.entity_available(cible): return
	app.management_ui.immersive_player_tab = onglet if professionnel or onglet in [0, 4] else 0
	app.navigation_controller.open_entity(cible)

## Échelle E → S : départ de saison (cercle), chemin parcouru, niveau actuel (lettre), potentiel (lettre cerclée).
func _progression(ligne: Control, p: Dictionary, m: float) -> void:
	var zone := _bouton(ligne, Rect2(ECHELLE_X - 18, 4, ECHELLE_L, PAS_LIGNE - 8), "YouthLevelRange", _fiche.bind(p, 4), Color.TRANSPARENT, Color.TRANSPARENT, 8.0, Color(1, 1, 1, 0.03))
	zone.accessibility_name = "Niveau et potentiel"
	var niveau := _indice(p, "rating")
	var depart := _depart(p)
	var potentiel := _indice(p, "potential")
	var base := ECHELLE_X - 18
	var y := m - 4.0
	var trace := Trace.new()
	trace.name = "YouthTrack"
	for i in Notation.LETTRES.size(): trace.crans.append(C.px(_echelle(i) - base))
	trace.y = C.px(y)
	if niveau >= 0:
		trace.niveau = C.px(_echelle(niveau) - base)
		trace.couleur = Notation.couleur(niveau)
		if depart >= 0: trace.depart = C.px(_echelle(depart) - base)
	var x_potentiel := -1.0
	if potentiel >= 0:
		x_potentiel = _echelle(potentiel)
		if niveau >= 0: x_potentiel = maxf(x_potentiel, _echelle(niveau) + 46.0)
		trace.potentiel = C.px(x_potentiel - base)
	zone.add_child(trace)
	D.place(trace, Rect2(0, 0, ECHELLE_L, PAS_LIGNE - 8))
	trace.set_meta("depart", depart)
	trace.set_meta("niveau", niveau)
	if potentiel >= 0:
		var rond := Panel.new()
		rond.name = "YouthPotentialLettre"
		rond.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rond.add_theme_stylebox_override("panel", _boite(Charte.PANNEAU, Notation.couleur(potentiel), 18.0, 2.5))
		rond.set_meta("lettre", Notation.texte_lettre(potentiel))
		zone.add_child(rond)
		D.place(rond, Rect2(x_potentiel - base - 18, y - 18, 36, 36))
		Notation.lettre_centree(rond, Vector2(18, 18), Notation.texte_lettre(potentiel), 20, Notation.couleur(potentiel))
	if niveau >= 0:
		Notation.pastille(zone, _echelle(niveau) - base - 22, y, niveau, 44, "YouthLevelLettre")

class Trace extends Control:
	var crans: Array = []
	var y := 0.0
	var depart := -1.0
	var niveau := -1.0
	var potentiel := -1.0
	var couleur := Color.WHITE

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if crans.is_empty(): return
		var u := size.y / 58.0
		draw_line(Vector2(crans[0], y), Vector2(crans[-1], y), Color(1, 1, 1, 0.08), maxf(1.0, 2.0 * u))
		for x: float in crans: draw_line(Vector2(x, y - 7 * u), Vector2(x, y + 7 * u), Color(1, 1, 1, 0.14), 1.0)
		if niveau < 0: return
		if potentiel >= 0:
			var debut := maxf(niveau, depart) + 24 * u
			if potentiel - 18 * u > debut: draw_dashed_line(Vector2(debut, y), Vector2(potentiel - 18 * u, y), Color(1, 1, 1, 0.32), maxf(1.0, 2.0 * u), maxf(3.0, 8.0 * u))
		if depart >= 0:
			if depart != niveau:
				var teinte := couleur if niveau > depart else Color("e8605a")
				draw_line(Vector2(depart, y), Vector2(niveau, y), Color(teinte, 0.55), maxf(3.0, 12.0 * u))
			# À niveau égal, le départ dépasse à gauche de la lettre.
			var x := depart if absf(niveau - depart) > 28 * u else niveau - 28 * u
			draw_circle(Vector2(x, y), 8 * u, Color("0b1517"))
			draw_arc(Vector2(x, y), 8 * u, 0, TAU, 24, Color(1, 1, 1, 0.55), maxf(1.0, 2.5 * u), true)

func _jauge(ligne: Control, p: Dictionary, id: String, x: float, valeur: float, couleur: Color) -> void:
	var zone := _bouton(ligne, Rect2(x - 8, 10, 138, PAS_LIGNE - 20), id, _fiche.bind(p, 0))
	zone.accessibility_name = "%s %d" % ["Condition" if id == "YouthCondition" else "Fatigue", roundi(valeur)]
	var m := (PAS_LIGNE - 20) / 2.0
	D.rect(zone, Rect2(8, m - 5, 72, 10), Charte.PANNEAU_3, 5)
	if valeur > 0.0: D.rect(zone, Rect2(8, m - 5, maxf(10.0, 72.0 * clampf(valeur / 100.0, 0.0, 1.0)), 10), couleur, 5)
	_texte(zone, 90, m, G.n(roundi(valeur)), 22, couleur, 800)

## Objectif en cours (icône) ; il ouvre le suivi détaillé du jeune. Point orange : parcours à revoir ou plan à réviser.
func _cle_objectif(p: Dictionary) -> String:
	var focus: Variant = p.get("focus") if p.get("plan") != null else p.get("activeFocus")
	return str(focus) if focus != null and OBJECTIFS.has(str(focus)) else "general"

func _plan_a_reviser(p: Dictionary) -> bool:
	return str(p.get("planReason", "")).begins_with("Objectif individuel")

func _objectif_ligne(ligne: Control, p: Dictionary, m: float) -> void:
	var cle := _cle_objectif(p)
	var regle: bool = p.get("plan") != null
	var teinte: Color = OBJECTIFS[cle][1] if regle or cle != "general" else Charte.IVOIRE_3
	var b := _bouton(ligne, Rect2(1996, m - 22, 44, 44), "YouthGoal_" + str(p.id).validate_node_name(), _detail.bind(p), Color(teinte, 0.16), Color.TRANSPARENT, 22.0)
	b.tooltip_text = "%s · suivi détaillé" % str(OBJECTIFS[cle][0])
	b.accessibility_name = b.tooltip_text
	_image(b, _dessin(cle, teinte), Rect2(9, 9, 26, 26))
	if _a_revoir(p) or _plan_a_reviser(p):
		var point := D.rect(b, Rect2(31, 0, 13, 13), ORANGE, 7)
		point.name = "YouthGoalAlert"

# --- Barre du bas : un clic donne l'objectif aux jeunes cochés -----------------------------------------------------------

func _choisis() -> Array:
	return jeunes.filter(func(p: Dictionary): return etat.selection.has(str(p.id)))

## Plan et qualité qu'un clic donnerait à ce jeune ; {} s'il ne peut pas les recevoir. `qualite` vide : la répartition
## seule est choisie, chacun garde sa qualité (ou prend celle que le staff conseille).
func _cible(p: Dictionary, plan: String, qualite: String = "") -> Dictionary:
	if plan not in p.get("availablePlans", []): return {}
	if plan == "general": return {"plan": plan, "focus": null}
	var options: Array = p.get("focusOptions", []).map(func(o: Dictionary): return str(o.key))
	if not qualite.is_empty(): return {"plan": plan, "focus": qualite} if qualite in options else {}
	if options.is_empty(): return {"plan": plan, "focus": null} if plan == "integration" else {}
	for focus: Variant in [p.get("focus"), p.get("activeFocus"), p.get("defaultFocus")]:
		if focus != null and str(focus) in options: return {"plan": plan, "focus": str(focus)}
	return {"plan": plan, "focus": options[0]}

## La progression ciblée en cours repartirait de zéro (même règle que le moteur).
func _remet_a_zero(p: Dictionary, cible: Dictionary) -> bool:
	if cible.is_empty() or str(p.get("model", "")) == "annual-v11" or p.get("activeFocus") == null: return false
	var vise := "equilibre" if cible.focus == null else str(cible.focus)
	return float(p.get("current", {}).get("focusedXP", 0)) > 0.0 and vise != str(p.activeFocus)

## Envoie l'objectif à tous les jeunes concernés (ceux qui l'ont déjà ne reçoivent rien).
func _appliquer(personnes: Array, plan: String, qualite: String = "") -> void:
	if app.waiting: return
	var contexte: Dictionary = _donnees().get("context", {})
	var lot: Array = []
	for p: Dictionary in personnes:
		var cible := _cible(p, plan, qualite)
		if cible.is_empty() or not p.get("canPlan", false): continue
		if str(p.get("plan")) == str(cible.plan) and str(p.get("focus")) == str(cible.focus) and not _plan_a_reviser(p): continue
		lot.append({"playerId": str(p.id), "plan": cible.plan, "focus": cible.focus})
	if lot.is_empty(): return
	var envoi := {"confirmed": true, "context": contexte.duplicate(true)}
	if lot.size() == 1:
		envoi.merge(lot[0])
		app._command("youth_development_plan", envoi)
	else:
		envoi.plans = lot
		app._command("youth_development_plans", envoi)

func _part_courante() -> String:
	return str(etat.get("part", "integration"))

func _dessiner_barre() -> void:
	_vider(barre)
	var choisis := _choisis()
	var large_barre := LARGEUR - 36
	var fond := D.rect(barre, Rect2(0, 0, large_barre, 92), Charte.ARDOISE, 16, Color(Charte.OR, 0.55))
	fond.name = "YouthDevelopmentBar"
	var n := choisis.size()
	var chiffre := _texte(barre, 22, 46, str(n), 34, Charte.OR if n > 0 else Charte.IVOIRE_3, 800)
	chiffre.name = "YouthSelectionCount"
	var x := 30.0 + _mesure(str(n), 34, 800)
	var mot := "SÉLECTIONNÉS" if n > 1 else "SÉLECTIONNÉ"
	_texte(barre, x, 46, mot, 28, Charte.IVOIRE if n > 0 else Charte.IVOIRE_3, 800)
	x += _mesure("SÉLECTIONNÉS", 28, 800) + 18.0
	var visages := mini(n, 3)
	for i in visages: _portrait(barre, choisis[i], Rect2(x + i * 34.0, 22, 48, 48))
	x += 130.0
	D.line(barre, Vector2(x, 18), Vector2(x, 74), Charte.FILET)
	x += 16.0
	var actif: bool = n > 0 and not app.waiting and _donnees().get("enabled", false) and not _donnees().get("locked", false) and choisis.any(func(p: Dictionary): return p.get("canPlan", false))
	# Qualités proposées : celles du poste des jeunes cochés (de tous les jeunes tant que rien n'est coché).
	var base: Array = choisis if n > 0 else jeunes
	var cles: Array = ["general"]
	for cle: String in OBJECTIFS:
		if cle != "general" and base.any(func(p: Dictionary): return p.get("focusOptions", []).any(func(o: Dictionary): return str(o.key) == cle)): cles.append(cle)
	# Objectif et répartition communs à tous les cochés : ils sont allumés.
	var commun_cle := ""
	var commun_plan := ""
	if n > 0 and choisis.all(func(p: Dictionary): return p.get("plan") != null):
		commun_cle = _cle_objectif(choisis[0])
		commun_plan = str(choisis[0].plan)
		for p: Dictionary in choisis:
			if _cle_objectif(p) != commun_cle: commun_cle = ""
			if str(p.plan) != commun_plan: commun_plan = ""
	var part := commun_plan if not commun_plan.is_empty() and commun_plan != "general" else _part_courante()
	var large_parts := 0.0
	for r: Array in PARTS: large_parts += _mesure(str(r[0]), 22) + 36.0 + 8.0
	var place := large_barre - x - large_parts - 24.0
	var cote_a_cote := 0.0
	for cle: String in cles: cote_a_cote += _mesure(str(OBJECTIFS[cle][0]).to_upper(), 20) + 70.0 + 10.0
	var empile := cote_a_cote > place
	var pas := minf(138.0, floorf(place / cles.size()))
	for cle: String in cles:
		var nom := str(OBJECTIFS[cle][0]).to_upper()
		var large := pas - 8.0 if empile else _mesure(nom, 20) + 70.0
		var allume := cle == commun_cle
		var concernes := choisis.filter(func(p: Dictionary): return not _cible(p, "general" if cle == "general" else part, "" if cle == "general" else cle).is_empty())
		var b := _bouton(barre, Rect2(x, 9 if empile else 17, large, 74 if empile else 58), "YouthObjective_" + cle, func():
			_appliquer(_choisis(), "general" if cle == "general" else part, "" if cle == "general" else cle)
			_dessiner_barre(), Color(Charte.OR, 0.14) if allume else Color(Charte.IVOIRE, 0.05), Charte.OR if allume else Color.TRANSPARENT, 12.0, Color(1, 1, 1, 0.09))
		# Suivi à démarrer ou objectifs verrouillés : la pastille de tête dit pourquoi, la barre reste dessinée.
		Ferme.si(b, not _motif_plan().is_empty(), _motif_plan(), "", Ferme.ECRAN)
		Ferme.occupe(b, not actif or concernes.is_empty())
		b.set_meta("allume", allume)
		b.accessibility_name = nom.capitalize()
		var teinte: Color = OBJECTIFS[cle][1] if n == 0 or not concernes.is_empty() else Charte.IVOIRE_3
		if empile:
			_image(b, _dessin(cle, teinte), Rect2(large / 2.0 - 17, 7, 34, 34))
			_texte(b, large / 2.0, 56, nom, 18, Charte.IVOIRE, 700, 0, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			D.rect(b, Rect2(8, 8, 42, 42), Color(teinte, 0.16), 12)
			_image(b, _dessin(cle, teinte), Rect2(15, 15, 28, 28))
			_texte(b, 58, 29, nom, 20, Charte.IVOIRE)
		if b.disabled: b.modulate = Color(1, 1, 1, 0.45)
		# Enjeu montré avant le clic : cet objectif remettrait à zéro une progression ciblée en cours.
		elif concernes.any(func(p: Dictionary): return _remet_a_zero(p, _cible(p, "general" if cle == "general" else part, "" if cle == "general" else cle))):
			_alerte_remise(b, large)
		if not b.disabled and concernes.size() < n:
			# Combien des cochés peuvent le recevoir : au coin bas de l'icône, à l'écart du mot.
			_texte(b, large - 6 if empile else 52.0, 14 if empile else 47, "%d/%d" % [concernes.size(), n], 16, Charte.IVOIRE, 800, 0, HORIZONTAL_ALIGNMENT_RIGHT)
		x += large + (8.0 if empile else 10.0)
	x = large_barre - large_parts - 10.0
	for r: Array in PARTS:
		var plan := str(r[1])
		var allume := (plan == "general" and commun_plan == "general") or (plan == part and commun_plan != "general")
		var large := _puce(barre, x, 22, str(r[0]), "", Charte.IVOIRE, allume, "YouthShare_" + plan, func():
			if plan != "general": etat.part = plan
			_appliquer(_choisis(), plan)
			_dessiner_barre())
		var puce := barre.get_node("YouthShare_" + plan) as Button
		puce.tooltip_text = "%s · %s générale / ciblée" % [str(r[2]), str(r[0])]
		Ferme.si(puce, not _motif_plan().is_empty(), _motif_plan(), "", Ferme.ECRAN)
		Ferme.occupe(puce, not actif)
		if puce.disabled: puce.modulate = Color(1, 1, 1, 0.45)
		elif choisis.any(func(p: Dictionary): return p.get("canPlan", false) and _remet_a_zero(p, _cible(p, plan))):
			_alerte_remise(puce, large)
		x += large + 8.0

## Enjeu montré avant le clic (décision du 29/11) : il remettrait à zéro une progression ciblée en cours.
func _alerte_remise(bouton: Button, largeur: float) -> void:
	var alerte := D.rect(bouton, Rect2(largeur - 18, 0, 16, 16), ORANGE, 8)
	alerte.name = "YouthPlanReset"
	bouton.tooltip_text = TEXTE_REMISE

# --- Suivi détaillé d'un jeune (petite fenêtre dans la page) -------------------------------------------------------------

func _detail(p: Dictionary) -> void:
	_fermer_detail()
	var calque := _calque(self, Rect2(0, 0, LARGEUR, HAUTEUR))
	calque.name = "YouthDetail"
	calque.set_meta("player_id", str(p.id))
	calque.z_index = 30
	var voile := _bouton(calque, Rect2(0, 0, LARGEUR, HAUTEUR), "YouthDetailVoile", _fermer_detail, Color(0, 0, 0, 0.6), Color.TRANSPARENT, 18.0, Color.TRANSPARENT)
	voile.focus_mode = Control.FOCUS_NONE
	voile.mouse_default_cursor_shape = Control.CURSOR_ARROW
	var cadre := PanelContainer.new()
	cadre.name = "YouthDetailPanel"
	cadre.add_theme_stylebox_override("panel", Charte.ombrer(Charte.style_panneau(Charte.PANNEAU, Charte.RAYON_PANNEAU, C.px(26))))
	cadre.set_meta("style_charte", true)
	cadre.set_meta("immersive_style_applied", true)
	cadre.mouse_filter = Control.MOUSE_FILTER_STOP
	calque.add_child(cadre)
	var corps := C.v(C.px(14))
	cadre.add_child(corps)
	# Mêmes faits, bilan et actions que la fenêtre de suivi d'origine, construits par elle.
	var vue: AcceptDialog = load("res://ui/youth_development_view.gd").new()
	vue.app = app
	vue.en_page = true
	vue.state = etat
	cadre.tree_exited.connect(func(): if is_instance_valid(vue): vue.free())
	var tete := C.h(C.px(16))
	corps.add_child(tete)
	var porte := Control.new()
	porte.custom_minimum_size = Vector2.ONE * C.px(84)
	tete.add_child(porte)
	_portrait(porte, p, Rect2(0, 0, 84, 84))
	var identite := C.v(0)
	identite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tete.add_child(identite)
	var nom := C.label(str(p.name), 38, Charte.IVOIRE, true, 800)
	identite.add_child(nom)
	identite.add_child(C.label("%s · %s ans · %s min en carrière" % [str(p.pos), G.n(p.age), G.n(p.get("careerMinutes", 0))], 22, Charte.IVOIRE_2, true, 600))
	var pastilles := C.h(C.px(10))
	identite.add_child(pastilles)
	var annuel := str(p.get("model", "")) == "annual-v11"
	var modele := Jauges.pastille("Progression annuelle" if annuel else "Progression par le travail", Charte.IVOIRE_2, "calendar" if annuel else "train", 18)
	modele.tooltip_text = str(vue.TEXTE_ANNUEL if annuel else vue.TEXTE_TRAVAIL)
	pastilles.add_child(modele)
	if _plan_a_reviser(p):
		var reviser := Jauges.pastille("Objectif à réviser", ORANGE, "warning", 18)
		reviser.name = "YouthPlanReason"
		reviser.tooltip_text = str(p.planReason)
		reviser.mouse_filter = Control.MOUSE_FILTER_STOP
		pastilles.add_child(reviser)
	var croix := Button.new()
	croix.name = "YouthDetailClose"
	croix.text = "✕"
	croix.accessibility_name = "Fermer"
	croix.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	croix.focus_mode = Control.FOCUS_ALL
	C.style_bouton_lien(croix, 30)
	croix.pressed.connect(_fermer_detail)
	tete.add_child(croix)
	var colonnes := C.h(C.px(28))
	corps.add_child(colonnes)
	var gauche := C.v(C.px(7))
	gauche.custom_minimum_size.x = C.px(640)
	colonnes.add_child(gauche)
	var droite := C.v(C.px(7))
	droite.custom_minimum_size.x = C.px(640)
	colonnes.add_child(droite)
	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", C.px(10))
	var statut := C.h(6)
	gauche.add_child(statut)
	vue._review(gauche, p, actions, statut)
	if not annuel: _progression_detail(gauche, p)
	vue._faits(droite, p)
	vue._suites(droite, p)
	var conseille: Variant = p.get("review", {}).get("recommendation", {}).get("suggestedPlan")
	if conseille != null and str(conseille) != str(p.get("plan", "")) and not _cible(p, str(conseille)).is_empty():
		var libelle := ""
		for r: Dictionary in _donnees().get("plans", []):
			if str(r.key) == str(conseille): libelle = str(r.label)
		var suivre: Button = vue._b("OBJECTIF CONSEILLÉ : " + libelle.to_upper(), func():
			_appliquer([p], str(conseille))
			_fermer_detail())
		suivre.text = "Objectif conseillé : %s →" % libelle
		suivre.name = "YouthReviewApply"
		Ferme.si(suivre, not p.get("canPlan", false), _motif_plan() if not _motif_plan().is_empty() else "ferme")
		Ferme.occupe(suivre, app.waiting)
		actions.add_child(suivre)
		if _remet_a_zero(p, _cible(p, str(conseille))):
			var remise := Jauges.pastille("Progression ciblée remise à zéro", ORANGE, "warning", 18)
			remise.name = "YouthPlanReset"
			actions.add_child(remise)
	corps.add_child(actions)
	var centrer := func():
		if not is_instance_valid(cadre): return
		cadre.reset_size()
		cadre.position = ((Vector2(LARGEUR, HAUTEUR) * C.density - cadre.size) / 2.0).max(Vector2.ZERO).round()
	cadre.minimum_size_changed.connect(centrer, CONNECT_DEFERRED)
	centrer.call_deferred()
	croix.grab_focus.call_deferred()

## Progression du travail en cours : part générale (barre) et ciblée ; un clic ouvre la fiche.
func _progression_detail(parent: Container, p: Dictionary) -> void:
	var courant: Dictionary = p.get("current", {})
	var bloc := C.v(C.px(4))
	bloc.name = "YouthProgressBlock"
	bloc.mouse_filter = Control.MOUSE_FILTER_STOP
	bloc.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bloc.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed: _fiche(p, 4))
	parent.add_child(bloc)
	var libelle := C.h(8)
	libelle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bloc.add_child(libelle)
	var legende := Jauges.legende("Progression générale")
	legende.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	libelle.add_child(legende)
	var parts := Jauges.legende("%d %% · ciblée %d %%" % [roundi(float(courant.get("generalXP", 0)) * 100), roundi(float(courant.get("focusedXP", 0)) * 100)], 18, Charte.IVOIRE_2)
	parts.name = "YouthProgressShares"
	libelle.add_child(parts)
	var barre_generale := Jauges.BarreFine.new()
	barre_generale.name = "YouthGeneralProgress"
	barre_generale.part = float(courant.get("generalXP", 0))
	barre_generale.couleur = Jauges.BLEU
	barre_generale.custom_minimum_size = Vector2(0, maxi(4, C.px(8)))
	barre_generale.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bloc.add_child(barre_generale)

## Échap ferme le suivi détaillé et rien d'autre : la touche est consommée avant le menu de la carrière.
func _shortcut_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and get_node_or_null("YouthDetail") != null:
		get_viewport().set_input_as_handled()
		_fermer_detail()

func _fermer_detail() -> void:
	var ouvert := get_node_or_null("YouthDetail")
	if ouvert == null: return
	remove_child(ouvert)
	ouvert.queue_free()
