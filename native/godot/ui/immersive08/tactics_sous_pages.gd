extends RefCounted
## Sous-pages de la Composition (décision de Léo du 19/11/2026 : jamais de petite fenêtre, un clic change d'écran) :
## « Tireurs et lanceur », « Appeler un espoir », « Renforts d'urgence ». Chacune garde la coque, un retour
## « ← Retour à la composition » (Échap) et une étape d'historique Précédent / Suivant
## (`management_ui.composition_page`, voir navigation_controller.gd). Les choix passent par les commandes du moteur.
## Exemple : `SousPages.ouvrir(app, "roles")`.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Roles = preload("res://ui/immersive08/tactics_roles.gd")
const Espoir = preload("res://ui/espoir_appel.gd")
const Cover = preload("res://ui/lineup_cover.gd")
const G = preload("res://ui/carnet_skin.gd")
const P = preload("res://ui/immersive08/projection.gd")
const Rotation = preload("res://ui/immersive08/tactics_rotation.gd")
const Selection = preload("res://ui/immersive08/tactics_selection.gd")
const Candidats = preload("res://ui/immersive08/tactics_candidats.gd")
const Visuel = preload("res://ui/immersive08/centre_visuel.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Tenue = preload("res://ui/tenue_club.gd")
const HabitJeu = preload("res://ui/game_skin.gd")
const HAUTEUR_COURTE := 480.0
const PAGES := ["roles", "espoir", "renforts", "rotation"]
const TITRES := {"roles":"Tireurs et lanceur", "espoir":"Appeler un espoir", "renforts":"Renforts d’urgence", "rotation":"Rotation première ligne"}

## Sous-page demandée et encore pertinente (sinon "").
static func actuelle(app: Control) -> String:
	var page := str(app.management_ui.get("composition_page", ""))
	if page not in PAGES: return ""
	if page == "roles" and Roles.view(app.model).is_empty(): return ""
	if page == "espoir" and Espoir.offer(app.model).is_empty(): return ""
	if page == "renforts" and Cover.data(app).is_empty(): return ""
	if page == "rotation" and rotation(app).is_empty(): return ""
	return page

static func rotation(app: Control) -> Dictionary:
	return app.model.get("selection", {}).get("frontRowRotation", {})

static func ouvrir(app: Control, page: String) -> void:
	app.management_ui.composition_page = page
	app._navigate("Composition", true, true)
	if page == "rotation":
		app.coach.close()
	var cible := app.root_content.find_child("CompositionRetour", true, false) as Control
	if cible != null: cible.grab_focus.call_deferred()

static func fermer(app: Control) -> void:
	app.management_ui.erase("composition_page")
	app._navigate("Composition", true, true)

static func build(app: Control, page: Control, kind: String) -> void:
	var retour := Kit.lien(page, Rect2(0, 4, 0, 38), "← Retour à la composition", func(): fermer(app), "CompositionRetour", 20)
	retour.tooltip_text = "Retour à la composition · Échap"
	Kit.touche(page, retour.size.x / C.density + 10, 32, "Échap")
	var avec_jeunes := kind == "renforts" and not Cover.jeunes(Cover.data(app)).is_empty()
	var titre := Kit.titre_page(page, 0, 98, "Feuille incomplète" if avec_jeunes else str(TITRES.get(kind, "")), 38, 1400)
	titre.name = "CompositionSubpageTitle"
	D.line(page, Vector2(0, 122), Vector2(2248, 122), Charte.FILET)
	if kind == "rotation":
		var donnees := rotation(app)
		var hauteur := Rotation.hauteur(donnees)
		page.custom_minimum_size.y = maxf(page.custom_minimum_size.y, C.px(hauteur + 146.0))
		var atelier := D.rect(page, Rect2(0, 146, 2248, hauteur), Charte.PANNEAU, Charte.RAYON_PANNEAU)
		atelier.name = "CompositionSubpage_rotation"
		Rotation.build(app, atelier, donnees, func(poste: int):
			app.selected_slot = poste - 1
			var lecture := Selection.state(app)
			lecture.vue = "doublures"
			lecture.scroll = 0
			lecture.focus = "TacticsCandidateSearch"
			var filtres := Candidats.lecture(app)
			filtres.recherche = ""
			filtres.hors_feuille = false
			fermer(app))
		return
	# Les pages courtes (espoir, renforts) n'ont pas à dérouler un grand panneau vide : hauteur au contenu.
	var hauteur_bloc := 640.0 if kind == "roles" else _hauteur_jeunes(app) if avec_jeunes else HAUTEUR_COURTE
	page.custom_minimum_size.y = maxf(page.custom_minimum_size.y, C.px(hauteur_bloc + 146.0))
	# Feuille incomplète : pleine largeur, les cartes portent leur propre fond.
	var bloc := D.rect(page, Rect2(0, 146, 2248 if avec_jeunes else 1500, hauteur_bloc), Color.TRANSPARENT if avec_jeunes else Charte.PANNEAU, Charte.RAYON_PANNEAU)
	bloc.name = "CompositionSubpage_" + kind
	bloc.mouse_filter = Control.MOUSE_FILTER_PASS
	match kind:
		"roles": _roles(app, bloc)
		"espoir": _espoir(app, bloc)
		"renforts": _renforts(app, bloc)

static func _corps(bloc: Control) -> VBoxContainer:
	var corps := C.v(14)
	corps.name = "CompositionSubpageBody"
	bloc.add_child(corps)
	D.place(corps, Rect2(24, 24, 1452, 700))
	return corps

static func _paragraphe(corps: Control, texte: String, couleur: Color = Charte.IVOIRE, taille: int = 24) -> Label:
	var label := C.wrap(texte, taille, couleur)
	label.add_theme_font_override("font", Charte.TEXTE)
	corps.add_child(label)
	return label

## Tireurs et lanceur : une liste déroulante par rôle (choix du staff par défaut) ; chaque choix part au moteur.
static func _roles(app: Control, bloc: Control) -> void:
	var corps := _corps(bloc)
	var contenu := Roles.body(app.model, func(data: Dictionary): app._command("set_tactics", data))
	contenu.name = "TacticsRoles"
	corps.add_child(contenu)

## Appel d'un espoir du centre (feuille incomplète) : choix du jeune, puis la commande espoir_appeler.
static func _espoir(app: Control, bloc: Control) -> void:
	var corps := _corps(bloc)
	_paragraphe(corps, Espoir.vacancy_text(app.model), Charte.IVOIRE).name = "LineupEspoirVacancy"
	var choix := Espoir.add_choices(corps, app.model, false)
	_charte(corps)
	_paragraphe(corps, "Comme en vrai, le jeune est prêté à l’équipe première pour ce match seulement : pas de contrat professionnel, il retourne au centre ensuite et gagne de l’expérience.", Charte.IVOIRE_2, 22)
	var valider := Kit.bouton_ivoire(bloc, Rect2(24, HAUTEUR_COURTE - 80, 308, 48), "Appeler le jeune", func():
		if app.waiting or not choix.is_valid(): return
		var entree: Dictionary = choix.call()
		if not entree.get("payload", {}).has("espoirs"): return
		app.management_ui.erase("composition_page")
		app._command("espoir_appeler", {"assignments": entree.payload.espoirs}), "LineupEspoirConfirm")
	valider.disabled = not choix.is_valid()
	Kit.lien(bloc, Rect2(360, HAUTEUR_COURTE - 76, 0, 40), "Annuler", func(): fermer(app), "LineupEspoirCancel", 20)

## Renforts d'urgence : places, salaires ; « Signer les renforts » envoie promote_cover (confirmé).
static func _renforts(app: Control, bloc: Control) -> void:
	var quote := Cover.data(app)
	if not Cover.jeunes(quote).is_empty():
		_jeunes(app, bloc, quote)
		return
	var corps := _corps(bloc)
	_paragraphe(corps, Cover.caption(quote), Charte.IVOIRE_2, 22).name = "LineupCoverCaption"
	_paragraphe(corps, Cover.detail(quote, str(app.model.get("meta", {}).get("feuilleMode", "")))).name = "LineupCoverDetail"
	var signer := Kit.bouton_ivoire(bloc, Rect2(24, HAUTEUR_COURTE - 80, 328, 48), "Signer les renforts", func():
		if app.waiting: return
		app.management_ui.erase("composition_page")
		Cover.sign(app, quote), "LineupCoverConfirm")
	signer.disabled = int(quote.get("places", 0)) < (quote.get("slots", []) as Array).size()
	if signer.disabled: _paragraphe(corps, "Le groupe professionnel compte trop peu de places libres.", Charte.D, 18)
	Kit.lien(bloc, Rect2(380, HAUTEUR_COURTE - 76, 0, 40), "Annuler", func(): fermer(app), "LineupCoverCancel", 20)

# --- Feuille incomplète : une carte par place vide, le jeune à gauche, le renfort proposé en face -----------------

const LIGNE := 128.0
const PAS := 140.0
const DROITE := 1188.0

## Lignes de la page, dans l'ordre des maillots : {numero, jeune, renfort}. Un renfort qui remplace un jeune est sur la
## ligne de ce jeune ; les autres sont sur la leur.
static func _lignes(quote: Dictionary) -> Array:
	var lignes: Array = []
	var libres: Array = Cover.renforts(quote).duplicate()
	for j: Dictionary in Cover.jeunes(quote):
		var renfort := {}
		for c: Dictionary in libres:
			if str(c.get("remplaceId", "")) == str(j.id) or (not c.has("remplaceId") and int(c.slot) == int(j.slot) + 1):
				renfort = c
				break
		if not renfort.is_empty(): libres.erase(renfort)
		lignes.append({"numero": int(j.slot) + 1, "jeune": j, "renfort": renfort})
	for c: Dictionary in libres:
		lignes.append({"numero": int(c.slot), "jeune": {}, "renfort": c})
	lignes.sort_custom(func(a, b): return int(a.numero) < int(b.numero))
	return lignes

static func _hauteur_jeunes(app: Control) -> float:
	return _lignes(Cover.data(app)).size() * PAS + 200.0

static func _jeunes(app: Control, bloc: Control, quote: Dictionary) -> void:
	var feuille := str(app.model.get("meta", {}).get("feuilleMode", ""))
	var lignes := _lignes(quote)
	var renforts := Cover.renforts(quote)
	var corps := Control.new()
	corps.name = "CompositionSubpageBody"
	corps.mouse_filter = Control.MOUSE_FILTER_PASS
	bloc.add_child(corps)
	var fin := lignes.size() * PAS
	corps.custom_minimum_size = Vector2(C.px(2248), C.px(fin - (PAS - LIGNE)))
	D.place(corps, Rect2(0, 0, 2248, fin - (PAS - LIGNE)))
	for i in lignes.size():
		_ligne(app, corps, i * PAS, lignes[i])
	var phrase := D.text(bloc, 4, fin + 30, Cover.phrase_jeunes(quote, feuille), 25, Charte.IVOIRE_2, 500, 2200, HORIZONTAL_ALIGNMENT_LEFT, true)
	phrase.name = "LineupYouthDetail"

	var bas := fin + 62.0
	var monter := _pilule(bloc, Rect2(0, bas, 430, 66), "Faire monter les jeunes", "LineupCoverYouth", true, func():
		if app.waiting: return
		app.management_ui.erase("composition_page")
		Cover.monter(app, quote))
	var x := monter.size.x / C.density + 24.0
	if not renforts.is_empty():
		var libelle := "Signer les renforts · +%s" % G.salary(Cover.renforts_total(quote))
		var signer := _pilule(bloc, Rect2(x, bas, 560, 66), libelle, "LineupCoverConfirm", false, func():
			if app.waiting: return
			app.management_ui.erase("composition_page")
			Cover.signer_renforts(app, quote))
		Cover.configure(signer, {"places": quote.get("places", 0), "slots": renforts}, feuille)
		x += signer.size.x / C.density + 36.0
		if signer.disabled: D.text(bloc, 4, bas + 104, "Le groupe professionnel compte trop peu de places libres.", 24, Charte.PERTE, 600, 1400)
	if P.reduced_bench_number(app.model) != 0:
		var a22 := Kit.lien(bloc, Rect2(x, bas + 13, 0, 40), "Jouer à 22", func():
			app.management_ui.erase("composition_page")
			app._navigate("Match"), "LineupCoverReduced", 20)
		x += a22.size.x / C.density + 36.0
	var annuler := Kit.lien(bloc, Rect2(x, bas + 13, 0, 40), "Annuler", func(): fermer(app), "LineupCoverCancel", 20)
	annuler.modulate.a = 0.7

static func _pilule(parent: Control, zone: Rect2, libelle: String, id: String, principal: bool, action: Callable) -> Button:
	var b := Button.new()
	b.name = id
	b.text = libelle
	if principal: C.style_bouton_ivoire_plein(b, 24)
	else: C.style_bouton_contour(b, 24)
	b.pressed.connect(action)
	parent.add_child(b)
	D.place(b, zone)
	return b

static func _ligne(app: Control, corps: Control, y: float, ligne: Dictionary) -> void:
	var numero := int(ligne.numero)
	var jeune: Dictionary = ligne.jeune
	var renfort: Dictionary = ligne.renfort
	var carte := D.rect(corps, Rect2(0, y, 2248 if not renfort.is_empty() else DROITE - 24.0, LIGNE), Charte.PANNEAU, Charte.RAYON_CARTE)
	carte.name = "LineupRow%d" % numero
	_maillot(app, carte, numero)
	if jeune.is_empty():
		D.text(carte, 160, LIGNE / 2.0 + 10, "Aucun jeune à ce poste", 26, Charte.IVOIRE_2, 500, 700, HORIZONTAL_ALIGNMENT_LEFT, true)
	else:
		Visuel.portrait(carte, Rect2(156, 12, 104, 104), jeune, Charte.VERT_CLAIR, true)
		var nom := D.text(carte, 286, 60, str(jeune.name), 36, Charte.IVOIRE, 700, 650)
		nom.name = "LineupYouthName%d" % numero
		D.text(carte, 286, 100, "%d ans · %s · centre de formation" % [int(jeune.age), str(jeune.pos).to_lower()], 25, Charte.IVOIRE_2, 500, 680, HORIZONTAL_ALIGNMENT_LEFT, true)
		_niveau(app, carte, 1076 if not renfort.is_empty() else 1064, jeune.get("rating"), "LineupYouthLevel%d" % numero)
	if renfort.is_empty(): return
	D.text(carte, 1124, LIGNE / 2.0 + 18, "→", 52, Charte.GAIN, 700, 90, HORIZONTAL_ALIGNMENT_CENTER)
	_niveau(app, carte, 1200, renfort.get("niveau"), "LineupRenfortLevel%d" % numero)
	var connu := bool(renfort.get("joker", false))
	if connu: Visuel.portrait(carte, Rect2(1290, 12, 104, 104), renfort, Charte.DORE, true)
	else: D.rect(carte, Rect2(1290, 12, 104, 104), Charte.PANNEAU_3, 999, Charte.DORE)
	var qui := D.text(carte, 1420, 52, str(renfort.get("name", "")) if connu else "Un espoir à engager", 34, Charte.IVOIRE, 700, 470)
	qui.name = "LineupRenfortName%d" % numero
	var infos := str(renfort.get("poste", "")).to_lower()
	if renfort.has("age"): infos = "%d ans · %s" % [int(renfort.age), infos]
	if renfort.has("remplaceNom"): infos += " · à la place de %s" % renfort.remplaceNom
	var detail := D.text(carte, 1420, 94, infos, 24, Charte.IVOIRE_2, 500, 800, HORIZONTAL_ALIGNMENT_LEFT, true)
	detail.name = "LineupRenfortDetail%d" % numero
	D.text(carte, 1900, 54, G.salary(renfort.salary), 32, Charte.DORE, 700, 324, HORIZONTAL_ALIGNMENT_RIGHT)
	D.text(carte, 1900, 94 if not renfort.has("remplaceNom") else 118, "jusqu’en fin de saison", 23, Charte.IVOIRE_2, 500, 324, HORIZONTAL_ALIGNMENT_RIGHT, true)

## Maillot du club, numéro de la place par-dessus.
static func _maillot(app: Control, carte: Control, numero: int) -> void:
	var maillot: TextureRect = Tenue.maillot(HabitJeu.identity(app.model.get("club", {})))
	if maillot == null:
		Kit.ovale(carte, Rect2(32, 34, 88, 60), str(numero), app.accent)
		return
	maillot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	maillot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	maillot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	carte.add_child(maillot)
	D.place(maillot, Rect2(22, 10, 108, 108))
	var chiffre := D.text(carte, 22, 82, str(numero), 40, Color.WHITE, 700, 108, HORIZONTAL_ALIGNMENT_CENTER)
	chiffre.name = "LineupRowNumber%d" % numero
	chiffre.add_theme_color_override("font_outline_color", Color(0, 0, 0, .85))
	chiffre.add_theme_constant_override("outline_size", maxi(3, C.px(8)))

## Pastille habituelle du Niveau.
static func _niveau(app: Control, carte: Control, x: float, valeur: Variant, id: String) -> void:
	Notation.pastille_note(carte, x, LIGNE / 2.0, Notation.lettre_niveau(app.model, {"rating": valeur}, true), 60, id)

## Habille les contrôles génériques d'une sous-page aux jetons de la charte (pas de thème historique) : listes
## déroulantes, cases et boutons radio, textes en DM Sans.
static func _charte(racine: Node) -> void:
	for noeud in racine.find_children("*", "", true, false):
		if noeud is OptionButton: Kit.styler_liste(noeud)
		elif noeud is CheckBox:
			Kit.styler_case(noeud)
			(noeud as CheckBox).add_theme_font_size_override("font_size", maxi(C.plancher, C.px(24)))
		elif noeud is Label:
			(noeud as Label).add_theme_font_override("font", Charte.TEXTE)
