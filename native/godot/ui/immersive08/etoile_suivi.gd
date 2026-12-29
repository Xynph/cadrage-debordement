extends RefCounted
## Étoile de la liste de suivi (maquette A du 14/12/2026) : même geste partout (Recrutement, Effectif, Statistiques, fiche,
## Ctrl K, touche Y). État lu dans `model.clubLife.listeSuivi` (moteur `liste-suivi.cjs`), qui réunit les joueurs épinglés,
## l'ancienne étoile du Recrutement (`manager.watch`) et celle du Marché entre clubs. Commandes : `suivi_epingler`
## {playerId, categorie} et `suivi_retirer` {playerId}. Aucune phrase à l'écran, aucune bulle.
const C = preload("res://ui/immersive08/components.gd")
const Ferme = preload("res://ui/ferme.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")

const CATEGORIES := ["cibles", "jeunes", "a_vendre", "adversaires"]
const NOMS := {"cibles": "Cibles", "jeunes": "Jeunes", "a_vendre": "À vendre", "adversaires": "Adversaires"}

static func donnees(app) -> Dictionary:
	var d: Variant = app.model.get("clubLife", {}).get("listeSuivi")
	return d if d is Dictionary else {}

## Identifiants suivis (toutes sources).
static func ids(app) -> Array:
	var l: Variant = donnees(app).get("ids")
	return l if l is Array else []

static func suivi(app, id: String) -> bool:
	return id in ids(app)

## Lignes de la liste (ordre du moteur : épinglés, anciennes étoiles du Recrutement, Marché entre clubs).
static func lignes(app) -> Array:
	var l: Variant = donnees(app).get("rows")
	return l if l is Array else []

static func plein(app) -> bool:
	return ids(app).size() >= int(donnees(app).get("max", 60))

## Bloquée pendant un match, une commande en cours, ou liste pleine pour un joueur pas encore suivi.
static func bloquee(app, id: String) -> bool:
	return app.waiting or not app._live().is_empty() or (plein(app) and not suivi(app, id))

## Pourquoi les étoiles sont fermées sur tout l’écran (clé de ui/ferme.gd), « » si elles sont ouvertes. L’écran qui pose
## des étoiles le dit une fois : Ferme.entete(parent, zone, EtoileSuivi.motif(app)).
static func motif(app) -> String:
	if not app._live().is_empty(): return "match"
	return "liste_pleine" if plein(app) else ""

## Suit ou ne suit plus ce joueur. `categorie` : celle de l'écran d'où part le geste (changeable dans la liste).
## Un joueur de l'ancienne étoile du Recrutement se retire par la même commande de retrait (`suivi_retirer` la retire des
## trois sources), un joueur nouveau est épinglé.
static func basculer(app, id: String, categorie: String) -> void:
	if id.is_empty() or bloquee(app, id): return
	if suivi(app, id): app._command("suivi_retirer", {"playerId": id})
	else: app._command("suivi_epingler", {"playerId": id, "categorie": categorie})

## Change la catégorie d'un joueur déjà suivi (épingle de nouveau avec l'autre catégorie).
static func classer(app, id: String, categorie: String) -> void:
	if id.is_empty() or app.waiting or not app._live().is_empty() or not categorie in CATEGORIES: return
	app._command("suivi_epingler", {"playerId": id, "categorie": categorie})

static func categorie_suivante(courante: String) -> String:
	var i := CATEGORIES.find(courante)
	return CATEGORIES[(i + 1) % CATEGORIES.size()]

## Étoile de tête de ligne (☆ / ★), bouton enfant de `parent` posé à `rect` (unités de la page). Même habillage que
## l'étoile du Recrutement : crème quand suivi, gris-vert sinon, contour crème au focus.
static func poser(app, parent: Control, id: String, nom: String, categorie: String, rect: Rect2) -> Button:
	var oui := suivi(app, id)
	var etoile := Button.new()
	etoile.name = "Suivi_" + id.replace(":", "_")
	etoile.flat = true
	etoile.add_theme_font_override("font", Charte.TITRE_GRAS)
	etoile.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(20)))
	for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		etoile.add_theme_color_override(etat, Charte.IVOIRE if oui else Charte.IVOIRE_3)
	etoile.add_theme_stylebox_override("normal", C.box(Color.TRANSPARENT, Color.TRANSPARENT, 8, 0))
	etoile.add_theme_stylebox_override("hover", C.box(Charte.PANNEAU_3, Color.TRANSPARENT, 8, 0))
	var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, 8, 0)
	focus.set_border_width_all(2)
	etoile.add_theme_stylebox_override("focus", focus)
	etoile.accessibility_name = ("Retirer du suivi : " if oui else "Suivre : ") + nom
	etoile.tooltip_text = ""
	# Liste pleine ou match en cours : cadenas seul, le motif est dit une fois en tête de l’écran (Ferme.entete).
	if app.waiting: etoile.disabled = true
	else: Ferme.si(etoile, bloquee(app, id), motif(app), "", Ferme.ICONE)
	etoile.set_meta("player_id", id)
	etoile.set_meta("suivi", oui)
	etoile.pressed.connect(func(): basculer(app, id, categorie))
	parent.add_child(etoile)
	# Posée en dernier : l'étoile n'est pas dans nos polices, chaque mise en forme du texte va la chercher dans celles du
	# système (≈ 1,5 ms), et une liste en montre une par ligne.
	etoile.text = "★" if oui else "☆"
	D.place(etoile, rect)
	return etoile

## Touche Y sur une ligne portant la méta `player_id` (Effectif, Recrutement, Statistiques, Suivi) : suit ou retire.
## `categorie` : catégorie posée à l'épinglage. Rend vrai si la touche a été prise.
static func touche_y(app, event: InputEvent, ligne: Control, categorie: String) -> bool:
	if not (event is InputEventKey) or not event.pressed or event.echo: return false
	if event.keycode != KEY_Y or event.ctrl_pressed or event.alt_pressed or event.meta_pressed: return false
	if not ligne.has_meta("player_id"): return false
	basculer(app, str(ligne.get_meta("player_id")), categorie)
	return true
