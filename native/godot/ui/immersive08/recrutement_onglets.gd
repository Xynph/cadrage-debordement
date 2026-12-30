extends RefCounted
## Recrutement « façon FM » (16/12/2026) : le titre et la rangée d'onglets communs. Base des joueurs, Plan d'effectif,
## Meilleur XV, Recherches, Suivis, En cours, Joker médical, Prêts. Les anciens contenus gardent leurs numéros
## d'onglet (0 Besoins du club, 1 Recherche, 2 Joueurs suivis, 3 Rapports, 4 Joker, 5 Prêts) : les nouveaux suivent.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Commun = preload("res://ui/immersive08/tableau_commun.gd")

const SUIVIS := 2
const JOKER := 4
const PRETS := 5
const BASE := 6
const PLAN := 7
const XV := 8
const RECHERCHES := 9
const LARGEUR := 2248.0
## Haut du contenu sous la rangée d’onglets : celui de la bande de filtres commune (titre, puis onglets dessous, comme l'Effectif).
const HAUT := Commun.Y_BANDE
const TAILLE := Commun.CORPS_ONGLET

static func nouveau(onglet: int) -> bool:
	return onglet >= BASE

## Change d'onglet (un clic, sans confirmation).
static func aller(app: Control, onglet: int, focus: String = "") -> void:
	var etat: Dictionary = app.management_ui.market
	etat.immersive_tab = onglet
	etat.navigation_id = ""
	etat.source = ""
	etat.followed = onglet == SUIVIS
	etat.page = 0
	etat.scroll = 0
	etat.focus = focus
	app.management_ui.erase("recrutement_page")
	app._render(false)

## Les quatre onglets « façon FM » en petit, à droite du titre d'une ancienne vue (le tableau détaillé, les rapports).
static func construire_compact(page: Control, app: Control, y: float, x: float) -> void:
	for entree: Array in [["MarketTabBase", "Base des joueurs", BASE], ["MarketTabPlan", "Plan d’effectif", PLAN], ["MarketTabXV", "Meilleur XV", XV], ["MarketTabRecherches", "Recherches", RECHERCHES]]:
		var onglet: int = entree[2]
		var id: String = entree[0]
		# 720p : le texte est au plancher (plus gros que le corps 22), les onglets se resserrent pour ne pas toucher la tuile du budget.
		x = _onglet(page, x, y, id, str(entree[1]), false, func(): aller(app, onglet, id), 22, 22.0 if C.plancher > C.px(22) else 40.0) + 4.0

## Titre « Recrutement » (seulement avec `titre`) et rangée des onglets, centrée sur `y`.
static func construire(page: Control, app: Control, actif: int, y: float = Commun.Y_ONGLETS + Commun.HAUT_ONGLET / 2.0, titre: bool = true) -> void:
	var x := 0.0
	if titre: Commun.titre(page, "Recrutement", "RecruitmentTitle")
	var Joker: Script = load("res://ui/immersive08/joker_medical_page.gd")
	var Emprunts: Script = load("res://ui/immersive08/prets_entrants_page.gd")
	var suivis: int = app.management_ui.shortlist.size()
	var entrees: Array = [
		["MarketTabBase", "Base des joueurs", BASE, func(): aller(app, BASE, "MarketTabBase")],
		["MarketTabPlan", "Plan d’effectif", PLAN, func(): aller(app, PLAN, "MarketTabPlan")],
		["MarketTabXV", "Meilleur XV", XV, func(): aller(app, XV, "MarketTabXV")],
		["MarketTabRecherches", "Recherches", RECHERCHES, func(): aller(app, RECHERCHES, "MarketTabRecherches")],
		["MarketFollowed", "Suivi" + ("  %d" % suivis if suivis > 0 else ""), SUIVIS, func(): aller(app, SUIVIS, "MarketFollowed")],
		["MarketTabEnCours", "En cours", -1, func(): load("res://ui/immersive08/transfert_kit.gd").ouvrir_liste(app, "tous")],
	]
	if Joker.disponible(app.model):
		var n: int = Joker.a_pourvoir(app.model)
		entrees.append(["MarketTabJoker", "✚  Joker médical" + ("  %d" % n if n > 0 else ""), JOKER, func():
			Joker.preparer(app, str(app.management_ui.market.get("joker_blesse", "")))
			app._render(false)])
	if Emprunts.disponible(app):
		var pretes: int = Emprunts.en_cours(app.model)
		entrees.append(["MarketTabPrets", "⇄  Prêts" + ("  %d" % pretes if pretes > 0 else ""), PRETS, func():
			Emprunts.preparer(app)
			app._render(false)])
	for entree: Array in entrees:
		x = _onglet(page, x, y, str(entree[0]), str(entree[1]), int(entree[2]) == actif, entree[3]) + 8.0
	if actif == BASE: Commun.explication_niveau(page, app.model, x + 12.0, Commun.LARGEUR - 12.0)

static func _onglet(page: Control, x: float, y: float, id: String, libelle: String, choisi: bool, action: Callable, taille: int = TAILLE, marge: float = 36.0) -> float:
	var largeur := Commun.largeur(libelle, taille) + marge
	var h := C.reach(Commun.HAUT_ONGLET)
	var bouton := Button.new()
	bouton.name = id
	bouton.text = libelle
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	Commun.habiller_onglet(bouton, Vector2(largeur, h), choisi, taille)
	bouton.set_meta(&"onglet_actif", choisi)
	bouton.toggle_mode = true
	bouton.button_pressed = choisi
	bouton.pressed.connect(func():
		bouton.button_pressed = choisi
		action.call())
	page.add_child(bouton)
	D.place(bouton, Rect2(x, y - h / 2.0, largeur, h))
	return x + largeur
