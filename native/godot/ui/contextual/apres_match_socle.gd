extends Control
## Après-match (apres_match.gd), morceau : préchargements, dessin de la charte (`Trace`), variables, lecture du modèle du direct (issue, compétition, clubs) et petits formats de texte.
## Chaîne d'héritage de l'écran : socle ← outils ← joueurs ← bandeau ← verdict ← bilan ← classement ← apres_match.gd.
## `_reconstruire` n'y est qu'un point d'entrée vide : la vraie construction vit dans apres_match.gd (qui la redéfinit).

const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/game_skin.gd")
const P = preload("res://ui/immersive08/projection.gd")
const Zones = preload("res://ui/immersive08/standings_zones.gd")
const Amicaux = preload("res://ui/amicaux.gd")
const CompetitionTag = preload("res://ui/competition_tag.gd")
const MenuJoueur = preload("res://ui/contextual/match_menu_joueur.gd")
const MiniFiche = preload("res://ui/immersive08/mini_fiche.gd")
const CarteSurvol = preload("res://ui/carte_joueur_survol.gd")
const Blason = preload("res://ui/contextual/blason_club.gd")
const MenuIcones = preload("res://ui/contextual/menu_icones.gd")
const PORTRAIT = preload("res://guide/coach_portrait.gd")

## Dessin de la charte finale : forme arrondie droite (`pave` : écusson et sigle de club à 6 px, pastille V/N/D et bouton
## doré en pilule, liseré) ou triangle (▲ ▼ : aucune police du jeu n'a ces glyphes), avec un contour facultatif.
class Trace extends Control:
	var forme := "pave"
	var couleur := Color.WHITE
	var bord := Color(0, 0, 0, 0)
	## Rayon des coins ; négatif : pilule (demi-hauteur).
	var rayon := -1.0
	var epaisseur := 2.0
	func _init(f: String = "pave", c: Color = Color.WHITE, r: float = -1.0) -> void:
		forme = f
		couleur = c
		rayon = r
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if r.size.x < 1 or r.size.y < 1: return
		match forme:
			"haut", "bas":
				var pointes := PackedVector2Array([Vector2(r.size.x / 2.0, 0), r.end, Vector2(0, r.end.y)]) if forme == "haut" else PackedVector2Array([Vector2.ZERO, Vector2(r.end.x, 0), Vector2(r.size.x / 2.0, r.end.y)])
				draw_colored_polygon(pointes, couleur)
				# Contour facultatif : un triangle de la couleur du panneau reste lisible grâce à lui.
				if bord.a > 0.0:
					pointes.append(pointes[0])
					draw_polyline(pointes, bord, maxf(1.5, epaisseur), true)
			_:
				var s := StyleBoxFlat.new()
				s.bg_color = couleur
				s.draw_center = couleur.a > 0.0
				s.set_corner_radius_all(roundi(minf(r.size.x, r.size.y) / 2.0 if rayon < 0.0 else rayon))
				s.border_color = bord
				s.set_border_width_all(roundi(epaisseur) if bord.a > 0.0 else 0)
				s.anti_aliasing = true
				draw_style_box(s, r)

var app: Control
var director: Node
var model: Dictionary = {}
## Sous-page « le match en détail » (statistiques, notes de ton XV, journal) à la place du bilan, avec retour.
var detail := false
## Sous-page « Les finisseurs » (apres_match_finisseurs.gd), à la place de tout le verdict, avec retour.
var page_finisseurs := false
var bouton_valider: Button
var _cle := ""
var _e := 1.0
var _clubs: Dictionary = {}
var _droite: VBoxContainer
var _gauche: VBoxContainer
## Fil du score (panneau de la courbe en escalier) et panneau du classement.
var _fil_cadre: Control
var _tableau_cadre: Control
var _autres: Control
static var _gras: FontVariation

## DM Sans graisse 700 : les valeurs des lignes d'information (classement, essais).
static func texte_gras() -> Font:
	if _gras == null:
		_gras = FontVariation.new()
		_gras.base_font = Charte.TEXTE
		_gras.variation_opentype = {"wght": 700}
	return _gras

func _live() -> Dictionary:
	return model.get("live", {}) if model.get("live") is Dictionary else {}

func _direct() -> Dictionary:
	var live := _live()
	return live.get("direct", {}) if live.get("direct") is Dictionary else {}

func _camp() -> int:
	var camp := int(_direct().get("camp", -1))
	if camp in [0, 1]: return camp
	var equipes: Array = _live().get("teams", [])
	var nous: Variant = model.get("club", {}).get("id") if model.get("club") is Dictionary else null
	for k in mini(2, equipes.size()):
		if equipes[k] is Dictionary and nous != null and equipes[k].get("id") == nous: return k
	return 0

## « victoire », « defaite » ou « nul » (le moteur le dit dans `pourquoi.issue`, sinon le score).
func issue() -> String:
	var decision: Variant = _live().get("decision")
	var paire: Array = _live().get("pair", [])
	if decision is Dictionary and paire.size() == 2 and decision.get("winner") in paire:
		return "victoire" if decision.winner == paire[_camp()] else "defaite"
	var bloc: Variant = _direct().get("pourquoi")
	if bloc is Dictionary and str(bloc.get("issue", "")) in ["victoire", "defaite", "nul"]: return str(bloc.issue)
	var score: Array = _live().get("score", [0, 0])
	var c := _camp()
	if score.size() < 2: return "nul"
	return "victoire" if int(score[c]) > int(score[1 - c]) else ("defaite" if int(score[c]) < int(score[1 - c]) else "nul")

## Banc de finisseurs du match (`live.finisseurs`, absent pour les anciens matchs).
func _finisseurs() -> Dictionary:
	var f: Variant = _live().get("finisseurs")
	return f if f is Dictionary else {}

## Nos remplaçants entrés en jeu ; vide : la sous-page « Les finisseurs » n'est proposée nulle part.
func _entres() -> Array:
	var e: Variant = _finisseurs().get("entres")
	return e if e is Array else []

func _journee() -> Dictionary:
	var j: Variant = _direct().get("journee")
	return j if j is Dictionary else {}

func _classement() -> Array:
	var c: Variant = _journee().get("classement")
	return c if c is Array else []

func _fixture() -> Dictionary:
	var next: Variant = model.get("next")
	return next if next is Dictionary else {}

## Compétition de la rencontre (projection `leagues` du modèle), {} si inconnue.
func _ligue() -> Dictionary:
	var id := str(_fixture().get("competitionId", model.get("meta", {}).get("leagueId", "")))
	for ligue: Variant in model.get("leagues", []):
		if ligue is Dictionary and str(ligue.get("id", "")) == id: return ligue
	return {}

func _nom_competition() -> String:
	var ligue := _ligue()
	if not ligue.is_empty(): return str(ligue.get("name", ""))
	return str(_fixture().get("label", "")).get_slice(" · ", 0)

## Étape de la rencontre (« Journée 9 ») lue dans son libellé.
func _etape() -> String:
	var label := str(_fixture().get("label", ""))
	var competition := _nom_competition()
	if label.is_empty(): return ""
	return label.trim_prefix(competition + " · ") if label.begins_with(competition + " · ") else ""

## « J9 » depuis « Journée 9 », sinon l'étape telle quelle.
func _etape_courte() -> String:
	var m := RegEx.create_from_string("(\\d+)").search(_etape())
	return "J" + m.get_string(1) if m != null and _etape().to_lower().begins_with("journ") else _etape()

func _club(id: Variant) -> Dictionary:
	return _clubs.get(_cle_id(id), {})

static func _cle_id(id: Variant) -> String:
	return str(int(id)) if id is float or id is int else str(id)

func _indexer_clubs() -> void:
	_clubs = {}
	for ligue: Variant in model.get("leagues", []):
		if ligue is Dictionary:
			for club: Variant in ligue.get("rows", []):
				if club is Dictionary and club.get("id") != null: _clubs[_cle_id(club.id)] = club
	for club: Variant in (model.get("league", []) if model.get("league") is Array else []):
		if club is Dictionary and club.get("id") != null and not _clubs.has(_cle_id(club.id)): _clubs[_cle_id(club.id)] = club
	for club: Variant in _live().get("teams", []):
		if not club is Dictionary or club.get("id") == null: continue
		# Le direct ne porte pas toujours le logo du pack : il vient de la fiche du classement.
		var fiche: Dictionary = (_clubs.get(_cle_id(club.id), {}) as Dictionary).duplicate()
		var identite: Variant = fiche.get("presentation")
		fiche.merge(club, true)
		if identite is Dictionary and not club.get("presentation") is Dictionary: fiche.presentation = identite
		_clubs[_cle_id(club.id)] = fiche

## Club du match d'un côté (0 : recevant, 1 : visiteur), complété par sa fiche ; {} si inconnu.
func _equipe(cote: int) -> Dictionary:
	var equipes: Array = _live().get("teams", [])
	var club: Dictionary = equipes[cote] if cote >= 0 and cote < equipes.size() and equipes[cote] is Dictionary else {}
	return _clubs.get(_cle_id(club.get("id")), club) if club.get("id") != null else club

## Vraie couleur du club (identité), sinon neutre.
func _couleur(club: Dictionary) -> Color:
	var texte := str(G.identity(club).get("color", club.get("color", "")))
	if texte.begins_with("#") and (texte.length() == 7 or texte.length() == 9): return Color(texte)
	return Color(0, 0, 0, 0)

static func ordinal(rang: int) -> String:
	return "1er" if rang == 1 else "%de" % rang

static func signe(n: int) -> String:
	return ("+%d" % n) if n > 0 else ("−%d" % -n if n < 0 else "0")

static func note_texte(note: Variant) -> String:
	return ("%.1f" % float(note)).replace(".", ",") if note is float or note is int else ""

func _reconstruire() -> void: pass

## Navigation au clavier en cours (dernière entrée : une touche), pour le cadre de focus du bouton or.
var clavier := false
