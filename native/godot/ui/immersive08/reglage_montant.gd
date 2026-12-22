extends RefCounted
## Réglage d'un montant « comme FM » (salaire, prime, clause ; demande de Léo du 07/12/2026) : − / + autour du montant
## (maintien : de plus en plus vite), clic sur le montant = saisie exacte (Entrée valide, bornée et ramenée au pas ; Échap
## ou clic ailleurs annule sans quitter l'écran ; saisie qui n'est pas un nombre : reste ouverte, contour rouge).
## Réutilisable : la valeur vit dans etat[cle] ; relâcher ou valider redessine la page (app._render) ; bornes {min, max, pas}
## du moteur ; zero = 0 permis sous le minimum (« Sans »). Nœuds : id, id+"_montant", id+"_moins"/"_plus" (Button),
## id+"_valeur" (Button de saisie), id+"_saisie" (LineEdit ouvert).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Ferme = preload("res://ui/ferme.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const T = preload("res://ui/immersive08/transfert_kit.gd")
const Salary = preload("res://ui/salary_display.gd")

## Couleurs par défaut (fond sombre « Ton offre ») ; palette : remplacements.
## Maintien sur − / + : au plus 5 crans par répétition, une répétition toutes les 0,08 s au plus vite (810 € ne doit
## pas devenir 60 910 € en 3 s).
const MAINTIEN_MAX := 5
const MAINTIEN_DELAI_MIN := 0.08
const DEFAUT := {"fond": Color("0b1517"), "trait": Color(0.949, 0.925, 0.863, 0.12), "survol": Color(0.949, 0.925, 0.863, 0.06),
	"texte": Color("f2ecdc"), "texte_2": Color("abb7b1"), "ferme": Color("ef5a50")}

## Geste en cours (− / + tenu, saisie ouverte) : le nœud qui le porte retient le rendu de la page (main.gd, _render). Une
## réponse du moteur (devis) arrivée pendant le geste ne reconstruit pas la page : elle est rendue à la fin du geste, une
## fois la souris relâchée (sinon le clic qui termine la saisie sur un autre montant serait perdu).
const RETENU := "reglage_rendu_retenu"
const EN_ATTENTE := "reglage_rendu_en_attente"

## Vrai si un geste retient le rendu (le rendu est alors noté en attente). Un porteur libéré ou sorti de l'arbre ne retient rien.
static func rendu_retenu(app: Node) -> bool:
	var porteur := instance_from_id(int(app.get_meta(RETENU, 0))) as Node if app.has_meta(RETENU) else null
	if porteur == null or not porteur.is_inside_tree() or porteur.is_queued_for_deletion():
		if app.has_meta(RETENU): app.remove_meta(RETENU)
		return false
	app.set_meta(EN_ATTENTE, true)
	return true

static func retenir(app: Node, porteur: Node) -> void:
	if is_instance_valid(app) and is_instance_valid(porteur): app.set_meta(RETENU, porteur.get_instance_id())

## Fin du geste porté par `porteur` : le rendu en attente part dès que la souris est relâchée et qu'aucun autre geste ne le
## retient.
static func liberer(app: Node, porteur: Node) -> void:
	if not is_instance_valid(app) or int(app.get_meta(RETENU, 0)) != porteur.get_instance_id(): return
	app.remove_meta(RETENU)
	if bool(app.get_meta(EN_ATTENTE, false)): _rendre_en_attente(app)

static func _rendre_en_attente(app: Node) -> void:
	if not is_instance_valid(app) or not app.is_inside_tree() or not bool(app.get_meta(EN_ATTENTE, false)): return
	if rendu_retenu(app): return
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		app.get_tree().process_frame.connect(func() -> void: _rendre_en_attente(app), CONNECT_ONE_SHOT)
		return
	app.remove_meta(EN_ATTENTE)
	app._render.call_deferred()

## Pas suivant d'un réglage : ±pas × multiplicateur, borné ; `zero` : 0 permis sous le minimum (« Sans »).
static func pas_suivant(v: int, sens: int, bornes: Dictionary, zero: bool, mult: int = 1) -> int:
	var mn := int(bornes.min)
	var mx := int(bornes.max)
	if zero and v <= 0: return mn if sens > 0 else 0
	if zero and sens < 0 and v <= mn: return 0
	return clampi(v + sens * int(bornes.pas) * maxi(1, mult), mn, mx)

## Salaire affiché au mois ou à l'année (`unite` de salary_display.gd, demande de Léo du 07/12/2026) : la valeur reste
## hebdomadaire (celle du moteur), le montant écrit, les − / + et la saisie suivent l'unité affichée. "" ou "weekly" : aucun
## changement d'unité.
static func facteur(unite: String) -> float:
	return 1.0 if unite.is_empty() else Salary.factor(unite)

## Cran affiché des − / + : le pas du moteur converti, ramené à un chiffre rond (1, 2 ou 5 × 10^n) : 100 €/sem., 500 €/mois,
## 5 000 €/an.
static func pas_affiche(bornes: Dictionary, unite: String) -> int:
	var brut := float(bornes.pas) * facteur(unite)
	var dix := pow(10.0, floorf(log(maxf(1.0, brut)) / log(10.0)))
	for m: float in [1.0, 2.0, 5.0, 10.0]:
		if brut <= m * dix * 1.25: return maxi(1, roundi(m * dix))
	return maxi(1, roundi(10.0 * dix))

## Montant affiché d'une valeur hebdomadaire : celui qui part au moteur (salary_display.exact_value).
static func affiche(v: int, unite: String) -> float:
	return float(v) if unite.is_empty() else Salary.exact_value(float(v), unite)

## Pas suivant dans l'unité affichée : le montant affiché va au cran rond suivant (ou précédent), puis redevient hebdomadaire
## (borné) ; jamais deux fois la même valeur.
static func pas_suivant_unite(v: int, sens: int, bornes: Dictionary, zero: bool, unite: String, mult: int = 1) -> int:
	var f := facteur(unite)
	if is_equal_approx(f, 1.0): return pas_suivant(v, sens, bornes, zero, mult)
	if zero and v <= 0: return int(bornes.min) if sens > 0 else 0
	if zero and sens < 0 and v <= int(bornes.min): return 0
	var p := float(pas_affiche(bornes, unite))
	var aff := affiche(v, unite)
	var cible := ((floorf(aff / p + .001) + 1.0) if sens > 0 else (ceilf(aff / p - .001) - 1.0)) * p + sens * (maxi(1, mult) - 1) * p
	var w := clampi(roundi(cible / f), int(bornes.min), int(bornes.max))
	if w == v: w = clampi(v + sens, int(bornes.min), int(bornes.max))
	return w

## Saisie dans l'unité affichée : le nombre lu (comme lire_saisie, bornes converties) redevient hebdomadaire, borné.
static func lire_saisie_unite(texte: String, bornes: Dictionary, pas_saisie: int, zero: bool, unite: String) -> int:
	var f := facteur(unite)
	if is_equal_approx(f, 1.0): return lire_saisie(texte, bornes, pas_saisie, zero)
	var aff := lire_saisie(texte, {"min": floori(float(bornes.min) * f), "max": ceili(float(bornes.max) * f), "pas": 1}, 1, zero)
	if aff <= 0: return aff
	return clampi(roundi(float(aff) / f), int(bornes.min), int(bornes.max))

## Montant saisi : chiffres seuls (espaces et « € » ignorés), borné et ramené au pas de saisie depuis le minimum ; -1 si
## la saisie n'est pas un nombre. `zero` : 0 = « Sans ».
static func lire_saisie(texte: String, bornes: Dictionary, pas_saisie: int, zero: bool) -> int:
	var t := texte.strip_edges().replace(" ", "").replace(" ", "").replace(" ", "").replace("€", "").replace(".", "")
	if zero and t.to_lower() == "sans": return 0
	if t.is_empty() or not t.is_valid_int(): return -1
	var v := int(t)
	if zero and v <= 0: return 0
	if v < 0: return -1
	var mn := int(bornes.min)
	var mx := int(bornes.max)
	v = clampi(v, mn, mx)
	if pas_saisie > 1: v = clampi(mn + roundi(float(v - mn) / float(pas_saisie)) * pas_saisie, mn, mx)
	return v

## Réglage d'un montant (salaire, prime, clause) : − / + (maintien : de plus en plus vite), clic sur le montant = saisie.
## La valeur vit dans `etat[cle]` ; relâcher ou valider redessine la page (le devis du moteur suit).
static func poser(app: Control, parent: Control, zone: Rect2, id: String, etat: Dictionary, cle: String, bornes: Dictionary, couleur: Color, formater: Callable, zero: bool, pas_saisie: int, palette: Dictionary = {}, unite: String = "") -> Panel:
	var P := DEFAUT.merged(palette, true)
	var fond := D.rect(parent, zone, Color.TRANSPARENT, Charte.RAYON_CARTE, P.trait)
	fond.name = id
	fond.set_meta("valeur", int(etat[cle]))
	fond.set_meta("bornes", bornes)
	fond.set_meta("unite", unite)
	fond.set_meta("app", app)
	var b := 64.0
	var valeur_l := T.chiffre(fond, zone.size.x / 2.0, zone.size.y / 2.0 + 13, str(formater.call(int(etat[cle]))), couleur, 34, zone.size.x - 2.0 * b - 12.0, HORIZONTAL_ALIGNMENT_CENTER)
	valeur_l.name = id + "_montant"
	var appliquer := func(v: int) -> void:
		etat[cle] = v
		if is_instance_valid(valeur_l): valeur_l.text = str(formater.call(v))
	var redessiner := func() -> void:
		if not is_instance_valid(app): return
		# Ce rendu remplace celui qu'un geste retenait.
		if app.has_meta(EN_ATTENTE): app.remove_meta(EN_ATTENTE)
		app._render.call_deferred()
	for sens: int in [-1, 1]:
		var porte := D.rect(fond, Rect2(0.0 if sens < 0 else zone.size.x - b, 0, b, zone.size.y), P.survol, Charte.RAYON_CARTE)
		porte.name = id + ("_moins_fond" if sens < 0 else "_plus_fond")
		var signe := D.text(porte, b / 2.0, zone.size.y / 2.0 + 13, "−" if sens < 0 else "+", 36, P.texte, 800, b, HORIZONTAL_ALIGNMENT_CENTER)
		signe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Le bouton n'existe pas encore quand l'action est créée (une lambda capture la valeur du moment) : il est lu dans `ref`.
		var ref := {}
		var action := func() -> void:
			var porteur_bouton: Button = ref.get("bouton")
			if porteur_bouton == null or int(porteur_bouton.get_meta("repete", 0)) == 0: appliquer.call(pas_suivant_unite(int(etat[cle]), sens, bornes, zero, unite))
			if porteur_bouton != null: porteur_bouton.set_meta("repete", 0)
			redessiner.call()
		var bouton := Pieces.rendre_cliquable(porte, Vector2(b, zone.size.y), action, id + ("_moins" if sens < 0 else "_plus"), "Moins" if sens < 0 else "Plus", "", Charte.RAYON_CARTE)
		ref["bouton"] = bouton
		var minuteur := Timer.new()
		minuteur.name = "Maintien"
		bouton.add_child(minuteur)
		bouton.button_down.connect(func() -> void:
			bouton.set_meta("repete", 0)
			retenir(app, bouton)
			minuteur.wait_time = 0.4
			minuteur.start())
		bouton.button_up.connect(func() -> void:
			minuteur.stop()
			liberer(app, bouton))
		minuteur.timeout.connect(func() -> void:
			var n := int(bouton.get_meta("repete", 0)) + 1
			bouton.set_meta("repete", n)
			appliquer.call(pas_suivant_unite(int(etat[cle]), sens, bornes, zero, unite, 1 if n < 12 else MAINTIEN_MAX))
			minuteur.wait_time = maxf(MAINTIEN_DELAI_MIN, 0.14 * pow(0.88, float(n))))
	var zone_valeur := Rect2(b, 0, zone.size.x - 2.0 * b, zone.size.y)
	var porteur := Control.new()
	porteur.name = id + "_valeur_zone"
	fond.add_child(porteur)
	D.place(porteur, zone_valeur)
	Pieces.rendre_cliquable(porteur, zone_valeur.size, func() -> void: _saisie(fond, zone_valeur, id, etat, cle, bornes, pas_saisie, zero, appliquer, redessiner, valeur_l, P, unite), id + "_valeur", "Saisir le montant", "", Charte.RAYON_CARTE)
	return fond

## − / + autour d'un champ salarial existant (prolongation : `OfferSalary` reste le porteur de la valeur, la saisie au clavier
## et Tab restent les siens). Boutons créés une fois (ils survivent aux redessins : le maintien continue), placés par
## `placer_champ`. Bornes hebdomadaires du champ (metas salary_minimum_weekly / salary_maximum_weekly), `pas` hebdomadaire,
## unité affichée du champ (meta salary_period) : mêmes crans que `poser`. Nœuds id+"_moins" / id+"_plus" (Button).
static func equiper_champ(parent: Control, champ: SpinBox, id: String, pas: int, palette: Dictionary = {}) -> Array:
	var P := DEFAUT.merged(palette, true)
	var boutons: Array = []
	for sens: int in [-1, 1]:
		var b := Button.new()
		b.name = id + ("_moins" if sens < 0 else "_plus")
		b.text = "−" if sens < 0 else "+"
		b.accessibility_name = "Moins" if sens < 0 else "Plus"
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var normal := C.box(P.survol, Color.TRANSPARENT, Charte.RAYON_CARTE, 0)
		var survol := C.box(Color(P.texte, .14), Color.TRANSPARENT, Charte.RAYON_CARTE, 0)
		var focus := C.box(Color.TRANSPARENT, P.texte, Charte.RAYON_CARTE, 0)
		focus.set_border_width_all(2)
		for s: StyleBox in [normal, survol, focus]: Charte.sans_ombre(s)
		b.add_theme_stylebox_override("normal", normal)
		b.add_theme_stylebox_override("hover", survol)
		b.add_theme_stylebox_override("pressed", survol)
		b.add_theme_stylebox_override("disabled", normal)
		b.add_theme_stylebox_override("focus", focus)
		for nom in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(nom, P.texte)
		b.add_theme_color_override("font_disabled_color", Color(P.texte, .3))
		var cran := func(mult: int) -> void:
			if not champ.editable: return
			var bornes := {"min": roundi(float(champ.get_meta("salary_minimum_weekly", champ.min_value))),
				"max": roundi(float(champ.get_meta("salary_maximum_weekly", champ.max_value))), "pas": pas}
			var unite := str(champ.get_meta("salary_period", Salary.period))
			Salary.set_input_weekly(champ, float(pas_suivant_unite(Salary.input_weekly(champ), sens, bornes, false, unite, mult)))
		var minuteur := Timer.new()
		minuteur.name = "Maintien"
		b.add_child(minuteur)
		b.pressed.connect(func() -> void:
			if int(b.get_meta("repete", 0)) == 0: cran.call(1)
			b.set_meta("repete", 0))
		b.button_down.connect(func() -> void:
			b.set_meta("repete", 0)
			minuteur.wait_time = 0.4
			minuteur.start())
		b.button_up.connect(func() -> void: minuteur.stop())
		minuteur.timeout.connect(func() -> void:
			var n := int(b.get_meta("repete", 0)) + 1
			b.set_meta("repete", n)
			cran.call(1 if n < 12 else MAINTIEN_MAX)
			minuteur.wait_time = maxf(MAINTIEN_DELAI_MIN, 0.14 * pow(0.88, float(n))))
		parent.add_child(b)
		boutons.append(b)
	return boutons

## Place − / champ / + dans `zone` (unités du gabarit, repère du parent des boutons) ; boutons grisés si le champ est figé.
static func placer_champ(boutons: Array, champ: SpinBox, zone: Rect2, visible: bool) -> void:
	var b := 64.0
	for i in boutons.size():
		var bouton := boutons[i] as Button
		bouton.visible = visible
		# Champ figé : toute la négociation est fermée, l’écran appelant dit pourquoi une fois (clé posée sur le champ).
		Ferme.si(bouton, not champ.editable, str(champ.get_meta("ferme_cle", "ferme")), "", Ferme.ECRAN)
		bouton.add_theme_font_size_override("font_size", C.font_px(36))
		D.place(bouton, Rect2(zone.position.x + (0.0 if i == 0 else zone.size.x - b), zone.position.y, b, zone.size.y))
	D.place(champ, Rect2(zone.position.x + b + 6, zone.position.y, zone.size.x - 2.0 * b - 12, zone.size.y))

## Saisie directe d'un montant : Entrée valide (borné, ramené au pas), Échap ou clic ailleurs annule sans quitter l'écran ;
## une saisie qui n'est pas un nombre reste ouverte, contour rouge.
static func _saisie(fond: Control, zone: Rect2, id: String, etat: Dictionary, cle: String, bornes: Dictionary, pas_saisie: int, zero: bool, appliquer: Callable, redessiner: Callable, valeur_l: Label, P: Dictionary, unite: String = "") -> void:
	if fond.get_node_or_null(id + "_saisie") != null: return
	var champ := LineEdit.new()
	champ.name = id + "_saisie"
	# Montant de départ dans l'unité affichée (celui qui est écrit), sans séparateur.
	champ.text = ("%.0f" % affiche(int(etat[cle]), unite)) if int(etat[cle]) > 0 else ""
	champ.alignment = HORIZONTAL_ALIGNMENT_CENTER
	champ.add_theme_font_size_override("font_size", C.font_px(30))
	champ.add_theme_color_override("font_color", P.texte)
	var style := C.box(P.fond, P.texte_2, Charte.RAYON_CARTE, 8)
	champ.add_theme_stylebox_override("normal", style)
	champ.add_theme_stylebox_override("focus", style)
	fond.add_child(champ)
	D.place(champ, zone.grow(-4))
	valeur_l.visible = false
	# Saisie ouverte : une réponse du moteur ne reconstruit pas la page pendant la frappe (rendue à la fermeture).
	var hote: Node = fond.get_meta("app") if fond.has_meta("app") else null
	retenir(hote, champ)
	var fermer := func() -> void:
		if is_instance_valid(hote) and is_instance_valid(champ): liberer(hote, champ)
		if is_instance_valid(champ): champ.queue_free()
		if is_instance_valid(valeur_l): valeur_l.visible = true
	champ.text_submitted.connect(func(texte: String) -> void:
		var v := lire_saisie_unite(texte, bornes, pas_saisie, zero, unite)
		if v < 0:
			champ.set_meta("invalide", true)
			var rouge := C.box(P.fond, P.ferme, Charte.RAYON_CARTE, 8)
			rouge.set_border_width_all(2)
			champ.add_theme_stylebox_override("normal", rouge)
			champ.add_theme_stylebox_override("focus", rouge)
			return
		appliquer.call(v)
		# Rendu demandé d'abord : il remplace celui que la saisie retenait (un seul rendu).
		redessiner.call()
		fermer.call())
	champ.gui_input.connect(func(e: InputEvent) -> void:
		var touche := e as InputEventKey
		if touche != null and touche.pressed and touche.keycode == KEY_ESCAPE:
			champ.accept_event()
			fermer.call())
	champ.focus_exited.connect(func() -> void: fermer.call_deferred())
	champ.grab_focus.call_deferred()
	champ.select_all.call_deferred()
