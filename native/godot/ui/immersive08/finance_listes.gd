extends RefCounted
## Finances : onglet Salaires (Transferts : finance_mercato.gd ; Classement des clubs : finance_classement.gd).
const FocusLater = preload("res://ui/focus_later.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const P = preload("res://ui/immersive08/projection.gd")
const Link = preload("res://ui/entity_link.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const CarteSurvol = preload("res://ui/carte_joueur_survol.gd")
const U = preload("res://ui/immersive08/club_ui.gd")
const Budget = preload("res://ui/transfer_budget.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const F = preload("res://ui/immersive08/finance_canvas.gd")
const Brique = preload("res://ui/immersive08/finance_briques.gd")
const Journal = preload("res://ui/immersive08/finance_journal.gd")

static func _wage_sort(app: Control, key: String) -> void:
	var due_only: bool = app.management_ui.get(F.WAGES_SCOPE_KEY,false)
	var state: Dictionary = app.management_ui.get("finance_wage_sort",{"key":"contractEnd" if due_only else "salary","descending":not due_only})
	app.management_ui.finance_wage_sort = {"key":key,"descending":not bool(state.get("descending",false)) if state.get("key") == key else key == "salary"}
	app.management_ui["finance_wage_scroll"] = 0
	app._render()
	var button := app.find_child("FinanceSort_"+key,true,false)
	if button != null: FocusLater.grab(button)

## Onglet Salaires : « Échéancier » (finance_echeancier.gd).
static func _wages(app: Control, canvas: Control, zone: Rect2, finance: Dictionary) -> void:
	load("res://ui/immersive08/finance_echeancier.gd").construire(app, canvas, zone, finance)

## Fin de contrat : orange + horloge pour un contrat qui s'achève cette saison, ivoire la saison suivante, gris ensuite.
static func _echeance(parent: Control, x: float, y: float, player: Dictionary, saison: int) -> void:
	var fin: Variant = player.get("contractEnd")
	var proche := fin != null and int(fin) <= saison
	var couleur := Pieces.ORANGE if proche else Charte.IVOIRE if fin != null and int(fin) == saison + 1 else Charte.IVOIRE_2
	if proche: U.icon(parent, "clock", Vector2(x, y + 7), couleur, 20)
	D.text(parent, x + (28 if proche else 0), y + 23, G.contract_year(fin), 18, couleur, 700 if proche else 500, 230, HORIZONTAL_ALIGNMENT_LEFT, true)

## Salaire : jauge bleue (part du plus gros salaire de la liste) puis le montant.
static func _salaire(parent: Control, x: float, y: float, montant: float, plus_haut: float) -> void:
	D.bar(parent, Rect2(x, y + 14, 80, 7), clampf(montant * 100.0 / maxf(1.0, plus_haut), 0.0, 100.0), Pieces.BLEU)
	D.text(parent, x + 200, y + 23, G.salary_amount(montant), 18, Charte.IVOIRE, 700, 110, HORIZONTAL_ALIGNMENT_RIGHT)

static func _open_player(app: Control, player_id: String) -> void:
	app.navigation_controller.open_entity({"kind":"player","id":player_id,"section":"contract"})
