extends RefCounted
## Tactique › Finisseurs (maquette B « Les vagues », choix de Léo du 07/12/2026) : à gauche la pelouse avec les
## titulaires relevés et leur finisseur pastillé du numéro de vague ; à droite un panneau par vague, puis les
## remplaçants hors vagues et l'avis du staff. Glisser-déposer, ou clic sur un finisseur puis sur la cible (Entrée au
## clavier, Échap annule, Suppr retire de la vague). Un geste = une commande `finisseurs_plan` ; rien n'est calculé ici
## sur le résultat. Données : `app.model.clubLife.finisseurs` (native/engine/finisseurs.cjs).
## Exemple : `Finisseurs.build(app, page)` ; dans un test, `app.management_ui.tactique_onglet = 5` puis `app._render()`.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Entete = preload("res://ui/immersive08/tactics_entete.gd")
const Selection = preload("res://ui/immersive08/tactics_selection.gd")
const Vertical = preload("res://ui/immersive08/tactics_vertical.gd")
const Visuels = preload("res://ui/contextual/training_visuels.gd")
const Notation = preload("res://ui/notation_staff.gd")
const FocusLater = preload("res://ui/focus_later.gd")
const Fin = preload("res://ui/finisseurs_commun.gd")

const HAUT := 188.0
const TERRAIN_L := 770.0
const PANNEAUX_X := 794.0
const PANNEAUX_L := 1454.0
const TETE_VAGUE := 82.0
## Place de chaque numéro sur la pelouse (fractions), comme la maquette.
const PLACES := {1: Vector2(.2, .115), 2: Vector2(.5, .115), 3: Vector2(.8, .115), 4: Vector2(.35, .27), 5: Vector2(.65, .27),
	6: Vector2(.17, .42), 8: Vector2(.5, .42), 7: Vector2(.83, .42), 9: Vector2(.35, .57), 10: Vector2(.62, .64),
	11: Vector2(.12, .78), 12: Vector2(.37, .78), 13: Vector2(.63, .78), 14: Vector2(.88, .78), 15: Vector2(.5, .915)}
const TONS := {"bon": Color("7fd48a"), "alerte": Color("ff8670"), "neutre": Charte.IVOIRE_2}

## Source de glisser (finisseur `banc`) et cible de dépôt : mêmes retours visuels que la Composition.
class Zone extends Selection.PlayerButton:
	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		if target_slot < 0 or not accepts_payload.is_valid() or not data is Dictionary or data.get("kind") != "finisseur": return false
		var ok: bool = accepts_payload.call(data, target_slot)
		if str(data.get("banc")) != str(get_meta("banc", -1)): _etat(2 if ok else -1, data)
		return ok

# --- Données et état -------------------------------------------------------------------------------------------------

static func donnees(app: Control) -> Dictionary:
	var vie: Variant = app.model.get("clubLife", {})
	var d: Variant = vie.get("finisseurs") if vie is Dictionary else null
	return d if d is Dictionary else {}

## L'onglet existe : carrière hors match, jamais sur la feuille de la sélection.
static func disponible(app: Control) -> bool:
	return not Selection.nation(app) and not donnees(app).is_empty()

static func etat(app: Control) -> Dictionary:
	if not app.management_ui.get("tactique_finisseurs") is Dictionary:
		app.management_ui.tactique_finisseurs = {"plan": "base", "pris": -1, "focus": ""}
	return app.management_ui.tactique_finisseurs

static func _plan(app: Control) -> String:
	var p := str(etat(app).get("plan", "base"))
	return p if p in ["base", "mene", "devant"] else "base"

static func _vagues(app: Control) -> Array:
	return donnees(app).get("plans", {}).get(_plan(app), [])

## Copie envoyable d'un plan (sans le champ `nom`).
static func _copie(vagues: Array) -> Array:
	var rendu: Array = []
	for v: Dictionary in vagues:
		var lignes: Array = []
		for l: Dictionary in v.get("lignes", []): lignes.append({"slot": int(l.get("slot", -1)), "banc": int(l.get("banc", -1))})
		rendu.append({"minute": int(v.get("minute", 60)), "quand": str(v.get("quand", "toujours")), "lignes": lignes})
	return rendu

## Titulaires que le remplaçant `banc` sait relever.
static func _postes(app: Control, banc: int) -> Array[int]:
	var rendu: Array[int] = []
	var tous: Array = donnees(app).get("postes", [])
	if banc >= 0 and banc < tous.size():
		for s: Variant in tous[banc]: rendu.append(int(s))
	return rendu

## [vague, ligne] du finisseur `banc`, ou [-1, -1].
static func _ou(vagues: Array, banc: int) -> Array:
	for i in vagues.size():
		var lignes: Array = vagues[i].lignes
		for k in lignes.size():
			if int(lignes[k].banc) == banc: return [i, k]
	return [-1, -1]

## Plan obtenu en déposant le finisseur `banc` sur `cible` : {type: ligne|titulaire, slot}, {type: vague, i},
## {type: nouvelle} ou {type: hors}. null : dépôt interdit ou sans effet.
static func _apres(app: Control, banc: int, cible: Dictionary) -> Variant:
	if banc < 0 or cible.is_empty() or Selection.occupant(app.model, 15 + banc).is_empty(): return null
	var vagues := _copie(_vagues(app))
	var place := _ou(vagues, banc)
	var iv := int(place[0])
	var il := int(place[1])
	var postes := _postes(app, banc)
	match str(cible.type):
		"hors":
			if iv < 0: return null
			(vagues[iv].lignes as Array).remove_at(il)
		"ligne", "titulaire":
			var slot := int(cible.slot)
			if slot not in postes: return null
			var occupee: Dictionary = {}
			for v: Dictionary in vagues:
				for l: Dictionary in v.lignes:
					if int(l.slot) == slot: occupee = l
			if not occupee.is_empty():
				var ancien := int(occupee.banc)
				if ancien == banc: return null
				occupee.banc = banc
				# Le finisseur délogé reprend l'ancienne place s'il sait la tenir, sinon il sort des vagues.
				if iv >= 0:
					var libre: Dictionary = vagues[iv].lignes[il]
					if int(libre.slot) in _postes(app, ancien): libre.banc = ancien
					else: (vagues[iv].lignes as Array).remove_at(il)
			elif iv >= 0:
				vagues[iv].lignes[il].slot = slot
			else:
				if vagues.is_empty(): vagues.append(_vague_neuve(app, vagues))
				(vagues[vagues.size() - 1].lignes as Array).append({"slot": slot, "banc": banc})
		"vague", "nouvelle":
			var i := int(cible.get("i", -1))
			if str(cible.type) == "nouvelle":
				if vagues.size() >= int(donnees(app).get("maxVagues", 4)): return null
				vagues.append(_vague_neuve(app, vagues))
				i = vagues.size() - 1
			if i < 0 or i >= vagues.size() or i == iv: return null
			var ligne: Dictionary
			if iv >= 0:
				ligne = vagues[iv].lignes[il]
				(vagues[iv].lignes as Array).remove_at(il)
			else:
				var slot := _poste_libre(app, vagues, banc)
				if slot < 0: return null
				ligne = {"slot": slot, "banc": banc}
			(vagues[i].lignes as Array).append(ligne)
		_:
			return null
	for v: Dictionary in vagues:
		(v.lignes as Array).sort_custom(func(a: Dictionary, b: Dictionary): return int(a.slot) < int(b.slot))
	return vagues

## Titulaire proposé à un remplaçant venu de « Hors vagues » : son poste principal s'il est libre, sinon le premier.
static func _poste_libre(app: Control, vagues: Array, banc: int) -> int:
	var pris: Array[int] = []
	for v: Dictionary in vagues:
		for l: Dictionary in v.lignes: pris.append(int(l.slot))
	var libres := _postes(app, banc).filter(func(s: int): return s not in pris)
	if libres.is_empty(): return -1
	var principal: Variant = Selection.occupant(app.model, 15 + banc).get("primaryPosition")
	if (principal is int or principal is float) and (int(principal) - 1) in libres: return int(principal) - 1
	return int(libres[0])

static func _vague_neuve(app: Control, vagues: Array) -> Dictionary:
	var d := donnees(app)
	var minute := int(vagues[vagues.size() - 1].minute) + 6 if not vagues.is_empty() else 55
	return {"minute": clampi(minute, int(d.get("minuteMin", 30)), int(d.get("minuteMax", 78))), "quand": "toujours", "lignes": []}

static func _envoyer(app: Control, payload: Dictionary) -> void:
	if not app._live().is_empty(): return
	if not app._command("finisseurs_plan", payload): app._render()

static func _envoyer_plan(app: Control, vagues: Array) -> void:
	etat(app).pris = -1
	_envoyer(app, {"plan": _plan(app), "vagues": vagues})

# --- Gestes ----------------------------------------------------------------------------------------------------------

## Clic (ou Entrée) : prend le finisseur de la zone, ou pose celui déjà pris sur la cible. Rend true si traité.
static func _toucher(app: Control, banc: int, cible: Dictionary, nom: String) -> bool:
	var e := etat(app)
	var pris := int(e.get("pris", -1))
	e.focus = nom
	if pris >= 0:
		var neuf: Variant = _apres(app, pris, cible)
		if neuf != null:
			_envoyer_plan(app, neuf)
			return true
		if banc == pris: e.pris = -1
		elif banc >= 0: e.pris = banc
		else: return true
	elif banc >= 0:
		e.pris = banc
	else:
		return false
	app._render()
	return true

static func _touche(app: Control, event: InputEvent, banc: int, zone: Control) -> void:
	var touche := event as InputEventKey
	if touche == null or not touche.pressed or touche.echo: return
	var e := etat(app)
	if touche.keycode == KEY_ESCAPE and int(e.get("pris", -1)) >= 0:
		zone.accept_event()
		e.pris = -1
		e.focus = str(zone.name)
		app._render()
	elif touche.keycode == KEY_DELETE and banc >= 0:
		var neuf: Variant = _apres(app, banc, {"type": "hors"})
		if neuf == null: return
		zone.accept_event()
		_envoyer_plan(app, neuf)

## Branche une zone : `banc` = finisseur qu'on y prend (-1 aucun), `cible` = ce qu'un dépôt y change ({} aucune).
static func _brancher(app: Control, zone: Zone, banc: int, cible: Dictionary, action_vide: Callable = Callable()) -> void:
	zone.set_meta("banc", banc)
	var person: Dictionary = {}
	if banc >= 0: person = Selection.occupant(app.model, 15 + banc)
	if not person.is_empty():
		zone.drag_player = str(person.get("id", ""))
		zone.make_payload = func(_id: String, _from: int):
			if not app._live().is_empty(): return null
			return {"kind": "finisseur", "banc": banc}
		zone.make_preview = func(): return Vertical.apercu_glisser(person, app.model)
	if not cible.is_empty():
		zone.target_slot = 0
		zone.accepts_payload = func(data: Variant, _t: int): return data is Dictionary and data.get("kind") == "finisseur" and _apres(app, int(data.get("banc", -1)), cible) != null
		zone.apply_payload = func(data: Variant, _t: int):
			var neuf: Variant = _apres(app, int(data.get("banc", -1)), cible)
			if neuf != null: _envoyer_plan(app, neuf)
	zone.pressed.connect(func():
		if not _toucher(app, banc, cible, str(zone.name)) and action_vide.is_valid(): action_vide.call())
	zone.gui_input.connect(func(event: InputEvent): _touche(app, event, banc, zone))

## Marques du geste au clavier ou au clic : contour du finisseur pris, trait vert sous les cibles permises.
static func _marques(app: Control, zone: Control, taille: Vector2, banc: int, cible: Dictionary) -> void:
	var pris := int(etat(app).get("pris", -1))
	if pris < 0: return
	if banc == pris:
		var cadre := D.rect(zone, Rect2(Vector2.ZERO, taille), Color.TRANSPARENT, Charte.RAYON_CARTE, Charte.IVOIRE)
		cadre.name = "FinisseursPris"
	elif _apres(app, pris, cible) != null:
		D.rect(zone, Rect2(8, taille.y - 4, taille.x - 16, 4), Charte.CONDITION, Charte.RAYON_PILULE).name = "FinisseursCible"

static func _zone(parent: Control, rect: Rect2, nom: String, fond: Color, rayon: int, survol: Color) -> Zone:
	var z := Zone.new()
	z.name = nom
	var normal := C.box(fond, Color.TRANSPARENT, rayon, 0)
	var dessus := C.box(survol, Color.TRANSPARENT, rayon, 0)
	if fond.a <= 0.0:
		Charte.sans_ombre(normal)
		Charte.sans_ombre(dessus)
	var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, rayon, 0)
	focus.set_border_width_all(2)
	for s in ["normal", "pressed", "disabled"]: z.add_theme_stylebox_override(s, normal)
	for s in ["hover", "hover_pressed"]: z.add_theme_stylebox_override(s, dessus)
	z.add_theme_stylebox_override("focus", focus)
	z.focus_mode = Control.FOCUS_ALL
	z.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.add_child(z)
	D.place(z, rect)
	return z

# --- Pièces ----------------------------------------------------------------------------------------------------------

static func _large(texte: String, taille: int) -> float:
	return C.BOLD.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(taille))).x / C.density

## Pilule de choix : pleine de sa couleur si retenue, sinon contour et texte colorés.
static func _choix(parent: Control, rect: Rect2, texte: String, nom: String, choisi: bool, couleur: Color, action: Callable, taille: int = 18, tirets: bool = false) -> Button:
	var b := Button.new()
	b.name = nom
	b.text = texte.to_upper()
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", C.BOLD)
	b.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(taille)))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, Charte.ENCRE if choisi else couleur)
	var normal := C.box(couleur if choisi else Color.TRANSPARENT, couleur if choisi or tirets else Charte.FILET, Charte.RAYON_PILULE, 0)
	normal.set_border_width_all(1)
	var survol := normal.duplicate() as StyleBoxFlat
	survol.bg_color = couleur if choisi else Charte.PANNEAU_3
	var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_PILULE, 0)
	focus.set_border_width_all(2)
	focus.set_expand_margin_all(2)
	for s in [normal, survol, focus]: Charte.sans_ombre(s)
	for s in ["normal", "pressed", "disabled"]: b.add_theme_stylebox_override(s, normal)
	for s in ["hover", "hover_pressed"]: b.add_theme_stylebox_override(s, survol)
	b.add_theme_stylebox_override("focus", focus)
	b.set_meta("choisi", choisi)
	b.pressed.connect(action)
	parent.add_child(b)
	D.place(b, rect)
	return b

## Portrait rond à anneau de la couleur donnée.
static func _portrait(parent: Control, person: Dictionary, x: float, y: float, cote: float, anneau: Color) -> Control:
	if person.is_empty():
		return D.rect(parent, Rect2(x, y, cote, cote), Charte.PANNEAU_3, Charte.RAYON_PILULE)
	var p := Vertical._portrait(person, cote)
	for enfant in p.get_children():
		if enfant is Visuels.Anneau:
			enfant.valeur = 100.0
			enfant.couleur = anneau
	parent.add_child(p)
	p.position = Vector2(x, y) * C.density
	p.size = Vector2(cote, cote) * C.density
	return p

static func _numero(parent: Control, x: float, y: float, numero: int, fond: Color) -> void:
	var p := D.rect(parent, Rect2(x, y, 44, 26), fond, Charte.RAYON_PILULE)
	D.text(p, 22, 20, str(numero), 17, Charte.ENCRE, 800, 42, HORIZONTAL_ALIGNMENT_CENTER)

static func _niveau(app: Control, parent: Control, x: float, centre: float, person: Dictionary, slot: int, nom: String) -> void:
	var note: Dictionary = {"bas": -1, "haut": -1}
	if not person.is_empty(): note = Selection.lettre(app.model, person, slot) if slot >= 0 else Selection.lettre_principale(app.model, person)
	if int(note.get("bas", -1)) >= 0: Notation.pastille_note(parent, x, centre, note, 30, nom)
	else: D.text(parent, x + 8, centre + 6, "—", 18, Charte.IVOIRE_3, 700, 24, HORIZONTAL_ALIGNMENT_LEFT, true)

## Barre de condition colorée, repère à 80 %, puis la valeur.
static func _condition(parent: Control, x: float, centre: float, person: Dictionary, barre: float) -> void:
	var v: Variant = person.get("condition")
	if not (v is int or v is float):
		D.text(parent, x, centre + 6, "—", 18, Charte.IVOIRE_3, 600, 40, HORIZONTAL_ALIGNMENT_LEFT, true)
		return
	var valeur := clampf(float(v), 0, 100)
	var couleur := Visuels.couleur_condition(valeur)
	D.rect(parent, Rect2(x, centre - 4, barre, 8), Charte.PANNEAU_3, Charte.RAYON_PILULE)
	if valeur > 0: D.rect(parent, Rect2(x, centre - 4, barre * valeur / 100.0, 8), couleur, Charte.RAYON_PILULE)
	D.rect(parent, Rect2(x + barre * .8, centre - 9, 2, 18), Charte.IVOIRE_3, 0)
	D.text(parent, x + barre + 12, centre + 7, "%d %%" % roundi(valeur), 19, couleur, 700, 76)

static func _nom_court(person: Dictionary) -> String:
	return Kit.casse(str(person.get("name", "—")), true)

static func _famille(person: Dictionary) -> String:
	var court := _nom_court(person)
	var i := court.find(". ")
	return court.substr(i + 2) if i > 0 else court

static func _place_info() -> float:
	return (maxf(14.0, C.px(18)) + 8.0) / C.density

static func _nom(app: Control, parent: Control, x: float, centre: float, largeur: float, person: Dictionary, nom: String, couleur: Color = Charte.IVOIRE) -> void:
	if person.is_empty():
		D.text(parent, x, centre + 6, "—", 18, Charte.IVOIRE_3, 600, 30, HORIZONTAL_ALIGNMENT_LEFT, true)
		return
	var texte := _nom_court(person)
	# Place du (i) gardée après le nom.
	var libre := largeur - _place_info()
	if Kit.largeur(texte, 18) > libre: texte = _famille(person)
	Kit.nom(app, parent, Rect2(x, centre - 15, minf(libre, Kit.largeur(texte, 18) + 6), 30), texte, str(person.get("id", "")), nom, couleur, 18)

# --- En-tête et plans ------------------------------------------------------------------------------------------------

## Ligne 1, à droite : « Auto / Me demander » et « Proposition du staff ».
static func entete(app: Control, page: Control) -> void:
	var d := donnees(app)
	var staff := Entete.bouton(page, 2248, "Proposition du staff", "people", func():
		etat(app).pris = -1
		etat(app).focus = "FinisseursStaff"
		_envoyer(app, {"staff": true}), "FinisseursStaff")
	var x := 2248.0 - staff.size.x / C.density - 28.0
	var demander := bool(d.get("demander", false))
	for choix: Array in [["Me demander", true, "FinisseursDemander"], ["Auto", false, "FinisseursAuto"]]:
		var valeur: bool = choix[1]
		var nom: String = choix[2]
		var w := _large(str(choix[0]).to_upper(), 19) + 40
		x -= w
		_choix(page, Rect2(x, Entete.LIGNE_1, w, 40), str(choix[0]), nom, demander == valeur, Charte.IVOIRE, func():
			if demander == valeur: return
			etat(app).focus = nom
			_envoyer(app, {"demander": valeur}), 19)
		x -= 8

## Ligne des onglets, à droite : les trois plans.
static func plans(app: Control, page: Control) -> void:
	var seuils: Dictionary = donnees(app).get("seuils", {})
	var actuel := _plan(app)
	var liste := [["base", "A · de base", Charte.IVOIRE], ["mene", "B · si mené de %d" % int(seuils.get("mene", 7)), TONS.alerte],
		["devant", "C · si devant de %d" % int(seuils.get("devant", 14)), TONS.bon]]
	var x := 2248.0
	for k in range(liste.size() - 1, -1, -1):
		var plan: String = liste[k][0]
		var w := _large(str(liste[k][1]).to_upper(), 19) + 36
		x -= w
		_choix(page, Rect2(x, 134, w, 38), str(liste[k][1]), "FinisseursPlan_" + plan, actuel == plan, liste[k][2], func():
			var e := etat(app)
			e.plan = plan
			e.pris = -1
			e.focus = "FinisseursPlan_" + plan
			app._render(), 19)
		x -= 8
	var l := _large("PLAN", 16)
	D.text(page, x - l - 4, 159, "PLAN", 16, Charte.IVOIRE_2, 700, l + 4)

# --- Page ------------------------------------------------------------------------------------------------------------

static func build(app: Control, page: Control) -> void:
	if donnees(app).is_empty(): return
	var e := etat(app)
	if int(e.get("pris", -1)) >= 0 and Selection.occupant(app.model, 15 + int(e.pris)).is_empty(): e.pris = -1
	var bas := page.custom_minimum_size.y / C.density - 4.0
	var vagues := _vagues(app)
	_terrain(app, page, Rect2(0, HAUT, TERRAIN_L, bas - HAUT), vagues)
	# Remplaçants hors vagues, en pastilles sur une ou deux rangées.
	var hors: Array[int] = []
	for banc in 8:
		if not Selection.occupant(app.model, 15 + banc).is_empty() and int(_ou(vagues, banc)[0]) < 0: hors.append(banc)
	var places: Array[Rect2] = []
	var x := 20.0
	var rang := 0
	for banc in hors:
		# Numéro et portrait, nom entier avec son (i), puis la note.
		var w := 148.0 + Kit.largeur(_nom_court(Selection.occupant(app.model, 15 + banc)), 18) + _place_info()
		if x > 20.0 and x + w > PANNEAUX_L - 20:
			x = 20.0
			rang += 1
		places.append(Rect2(x, 56 + rang * 48, w, 42))
		x += w + 8
	var rangees := rang + 1 if not hors.is_empty() else 0
	var bas_h := 60.0 + rangees * 48 + 48
	var lignes := 0
	for v: Dictionary in vagues: lignes += maxi(1, (v.get("lignes", []) as Array).size())
	var haut_ligne := 52.0
	if lignes > 0: haut_ligne = clampf(floorf((bas - HAUT - bas_h - vagues.size() * (TETE_VAGUE + 18.0)) / lignes), 38.0, 52.0)
	var y := HAUT
	for i in vagues.size():
		var h := TETE_VAGUE + maxi(1, (vagues[i].get("lignes", []) as Array).size()) * haut_ligne + 8.0
		_panneau_vague(app, page, Rect2(PANNEAUX_X, y, PANNEAUX_L, h), i, vagues[i], haut_ligne)
		y += h + 10.0
	_pied(app, page, Rect2(PANNEAUX_X, y, PANNEAUX_L, maxf(bas_h, bas - y)), vagues, hors, places, rangees)
	var focus := str(e.get("focus", ""))
	if not focus.is_empty(): _rendre_focus.call_deferred(app, focus)

static func _rendre_focus(app: Control, nom: String) -> void:
	var cible: Control = app.root_content.find_child(nom, true, false)
	if cible != null: FocusLater.grab(cible)

# --- Terrain ---------------------------------------------------------------------------------------------------------

static func _terrain(app: Control, page: Control, zone: Rect2, vagues: Array) -> void:
	var pelouse := Vertical._pelouse(page, zone)
	pelouse.name = "FinisseursPelouse"
	for numero in range(1, 16):
		var slot := numero - 1
		var titulaire := Selection.occupant(app.model, slot)
		var banc := -1
		var vague := -1
		for i in vagues.size():
			for l: Dictionary in vagues[i].get("lignes", []):
				if int(l.get("slot", -1)) == slot:
					banc = int(l.get("banc", -1))
					vague = i
		var f: Vector2 = PLACES[numero]
		var centre := pelouse.point(f.x * Vertical.LARGEUR, f.y * Vertical.LONGUEUR) / C.density + zone.position
		var w := 180.0 if C.dense() else 168.0
		var h := 144.0 if banc >= 0 else 112.0
		var carte := _zone(page, Rect2(centre.x - w / 2.0, centre.y - h / 2.0, w, h), "FinisseursTerrain%02d" % numero, Color.TRANSPARENT, Charte.RAYON_CARTE, Color(1, 1, 1, .1))
		var cible := {"type": "titulaire", "slot": slot}
		var fiche := Callable()
		if banc < 0 and not titulaire.is_empty():
			var id := str(titulaire.get("id", ""))
			fiche = func(): app.navigation_controller.open_entity({"kind": "player", "id": id})
		_brancher(app, carte, banc, cible, fiche)
		if banc < 0:
			var fond := Control.new()
			fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
			fond.modulate = Color(1, 1, 1, .55)
			carte.add_child(fond)
			D.place(fond, Rect2(0, 0, w, h))
			_portrait(fond, titulaire, (w - 62) / 2.0, 8, 62, Color("dfe6dc"))
			var plaque := D.rect(fond, Rect2(6, 74, w - 12, 32), Color(Charte.PANNEAU, .94), Charte.RAYON_PETIT)
			D.text(plaque, (w - 12) / 2.0, 22, "%d · %s" % [numero, _famille(titulaire)], 15, Charte.IVOIRE, 600, w - 16, HORIZONTAL_ALIGNMENT_CENTER, true)
			carte.accessibility_name = "n° %d %s, reste jusqu’au bout" % [numero, str(titulaire.get("name", ""))]
		else:
			var finisseur := Selection.occupant(app.model, 15 + banc)
			var couleur := Fin.couleur(vague)
			var ancien := _portrait(carte, titulaire, w / 2.0 - 68, 0, 54, Color("dfe6dc"))
			ancien.modulate = Color(1, 1, 1, .75)
			_portrait(carte, finisseur, w / 2.0 - 30, 2, 74, couleur)
			var badge := D.rect(carte, Rect2(w / 2.0 + 32, 0, 30, 30), couleur, Charte.RAYON_PILULE)
			badge.name = "FinisseursBadge%02d" % numero
			D.text(badge, 15, 22, str(vague + 1), 19, Charte.ENCRE, 800, 28, HORIZONTAL_ALIGNMENT_CENTER)
			var plaque := D.rect(carte, Rect2(0, 76, w, 66), Color(Charte.PANNEAU, .94), Charte.RAYON_PETIT)
			D.rect(plaque, Rect2(0, 61, w, 5), couleur, 0)
			D.text(plaque, w / 2.0, 26, "%d · %s" % [16 + banc, _famille(finisseur)], 17, Charte.IVOIRE, 700, w - 4, HORIZONTAL_ALIGNMENT_CENTER, true)
			# Petite fenêtre (corps au plancher) : sans le point médian, « ↑ 1 Nom » tient dans la plaque.
			var sortant := D.text(plaque, w / 2.0, 54, ("↑ %d %s" if C.dense() else "↑ %d · %s") % [numero, _famille(titulaire)], 15, Charte.IVOIRE_2, 600, w - 4, HORIZONTAL_ALIGNMENT_CENTER, true)
			# Un nom un peu trop long reste dans la plaque (coupé) plutôt que d'en déborder.
			if sortant.size.x > w * C.density:
				sortant.size.x = w * C.density
				sortant.position.x = 0.0
			carte.accessibility_name = "Vague %d : n° %d %s relève le n° %d %s" % [vague + 1, 16 + banc, str(finisseur.get("name", "")), numero, str(titulaire.get("name", ""))]
		_marques(app, carte, Vector2(w, h), banc, cible)

# --- Panneaux des vagues ---------------------------------------------------------------------------------------------

static func _panneau_vague(app: Control, page: Control, rect: Rect2, i: int, vague: Dictionary, haut_ligne: float) -> void:
	var couleur := Fin.couleur(i)
	var w := rect.size.x
	var cible := {"type": "vague", "i": i}
	var panneau := _zone(page, rect, "FinisseursVague%d" % i, Charte.PANNEAU, Charte.RAYON_CARTE, Charte.PANNEAU)
	var pris := int(etat(app).get("pris", -1))
	if pris < 0 or _apres(app, pris, cible) == null:
		panneau.focus_mode = Control.FOCUS_NONE
		panneau.mouse_default_cursor_shape = Control.CURSOR_ARROW
	_brancher(app, panneau, -1, cible)
	D.rect(panneau, Rect2(0, 0, 7, rect.size.y), couleur, 0)
	var nommee := vague.duplicate()
	nommee["i"] = i
	var titre := Fin.titre(nommee)
	panneau.accessibility_name = titre
	var large := _large(titre, 26)
	D.text(panneau, 24, 40, titre, 26, couleur, 700, large + 6).name = "FinisseursTitre%d" % i
	# Minute de la vague : ◀ ▶, minute par minute.
	var d := donnees(app)
	var minute := int(vague.get("minute", 60))
	var x := maxf(380.0, 24 + large + 30)
	for sens: int in [-1, 1]:
		var nom := "FinisseursMinute%s%d" % ["Moins" if sens < 0 else "Plus", i]
		var bouton := _choix(panneau, Rect2(x if sens < 0 else x + 136, 10, 48, 38), "◀" if sens < 0 else "▶", nom, false, Charte.IVOIRE, func():
			var vagues := _copie(_vagues(app))
			vagues[i].minute = minute + sens
			etat(app).focus = nom
			_envoyer_plan(app, vagues), 18)
		bouton.disabled = minute + sens < int(d.get("minuteMin", 30)) or minute + sens > int(d.get("minuteMax", 78))
		bouton.accessibility_name = "%s : %s" % [titre, "plus tôt" if sens < 0 else "plus tard"]
		if bouton.disabled: bouton.add_theme_color_override("font_disabled_color", Charte.IVOIRE_3)
	D.text(panneau, x + 92, 42, "%d′" % minute, 36, Charte.IVOIRE, 700, 84, HORIZONTAL_ALIGNMENT_CENTER).name = "FinisseursMinute%d" % i
	var lignes: Array = vague.get("lignes", [])
	if lignes.is_empty():
		var retirer := _choix(panneau, Rect2(x + 204, 10, 48, 38), "✕", "FinisseursSupprimerVague%d" % i, false, TONS.alerte, func():
			var vagues := _copie(_vagues(app))
			vagues.remove_at(i)
			etat(app).focus = ""
			_envoyer_plan(app, vagues), 18)
		retirer.accessibility_name = "Supprimer la " + titre.to_lower()
	# Condition d'entrée.
	var droite := w - 14.0
	for k in range(Fin.QUAND.size() - 1, -1, -1):
		var q: Array = Fin.QUAND[k]
		var valeur: String = q[0]
		var lq := _large(str(q[1]).to_upper(), 17) + 28
		droite -= lq
		var nom := "FinisseursQuand%d_%s" % [i, valeur]
		var choisi := str(vague.get("quand", "toujours")) == valeur
		_choix(panneau, Rect2(droite, 12, lq, 34), str(q[1]), nom, choisi, q[2], func():
			if choisi: return
			var vagues := _copie(_vagues(app))
			vagues[i].quand = valeur
			etat(app).focus = nom
			_envoyer_plan(app, vagues), 17)
		droite -= 6
	for col: Array in [[24, "Entre"], [412, "Niv."], [470, "Condition"], [764, "Sort"], [1090, "Niv."], [1160, "Condition"]]:
		D.text(panneau, float(col[0]), 74, str(col[1]).to_upper(), 14, Charte.IVOIRE_2, 700, 150)
	if lignes.is_empty():
		var vide := D.rect(panneau, Rect2(14, TETE_VAGUE, w - 24, haut_ligne - 4), Charte.PANNEAU_2, Charte.RAYON_PETIT)
		D.text(vide, (w - 24) / 2.0, haut_ligne / 2.0 + 5, "—", 20, Charte.IVOIRE_3, 700, 40, HORIZONTAL_ALIGNMENT_CENTER)
		return
	for k in lignes.size():
		_ligne(app, panneau, Rect2(12, TETE_VAGUE + k * haut_ligne, w - 22, haut_ligne - 4), i, lignes[k], k)

static func _ligne(app: Control, panneau: Control, rect: Rect2, i: int, ligne: Dictionary, rang: int) -> void:
	var slot := int(ligne.get("slot", -1))
	var banc := int(ligne.get("banc", -1))
	var couleur := Fin.couleur(i)
	var zone := _zone(panneau, rect, "FinisseursLigne%d_%02d" % [i, slot + 1], Color.TRANSPARENT, Charte.RAYON_PETIT, Charte.PANNEAU_3)
	load("res://ui/survol_ligne.gd").rayer_ligne(zone, rang)
	var cible := {"type": "ligne", "slot": slot}
	_brancher(app, zone, banc, cible)
	var entre := Selection.occupant(app.model, 15 + banc)
	var sort := Selection.occupant(app.model, slot)
	var c := rect.size.y / 2.0
	var ox := rect.position.x
	D.text(zone, 22 - ox, c + 7, "⋮⋮", 18, Charte.IVOIRE_3, 700, 20)
	_numero(zone, 46 - ox, c - 13, 16 + banc, couleur)
	_portrait(zone, entre, 98 - ox, c - 19, 38, Color("dfe6dc"))
	_nom(app, zone, 146 - ox, c, 258, entre, "FinisseursNomEntre%d" % banc)
	# Niveau du finisseur au poste qu'il reprend.
	_niveau(app, zone, 412 - ox, c, entre, slot, "FinisseursNivEntre%d" % banc)
	_condition(zone, 470 - ox, c, entre, 150)
	D.text(zone, 730 - ox, c + 7, "⇄", 22, TONS.alerte, 800, 24, HORIZONTAL_ALIGNMENT_LEFT, true)
	_numero(zone, 764 - ox, c - 13, slot + 1, Charte.IVOIRE)
	_portrait(zone, sort, 818 - ox, c - 17, 34, Color("dfe6dc"))
	_nom(app, zone, 862 - ox, c, 222, sort, "FinisseursNomSort%02d" % (slot + 1), Color("c9d2cd"))
	_niveau(app, zone, 1090 - ox, c, sort, slot, "FinisseursNivSort%02d" % (slot + 1))
	_condition(zone, 1160 - ox, c, sort, 170)
	zone.accessibility_name = "n° %d %s relève le n° %d %s" % [16 + banc, str(entre.get("name", "")), slot + 1, str(sort.get("name", ""))]
	_marques(app, zone, rect.size, banc, cible)

# --- Hors vagues, compteurs et avis du staff -------------------------------------------------------------------------

static func _pied(app: Control, page: Control, rect: Rect2, vagues: Array, hors: Array[int], places: Array[Rect2], rangees: int) -> void:
	var cible := {"type": "hors"}
	var pied := _zone(page, rect, "FinisseursHorsVagues", Charte.PANNEAU, Charte.RAYON_CARTE, Charte.PANNEAU)
	var pris := int(etat(app).get("pris", -1))
	if pris < 0 or _apres(app, pris, cible) == null:
		pied.focus_mode = Control.FOCUS_NONE
		pied.mouse_default_cursor_shape = Control.CURSOR_ARROW
	_brancher(app, pied, -1, cible)
	pied.accessibility_name = "Hors vagues"
	var w := rect.size.x
	var titre_l := _large("HORS VAGUES", 22)
	D.text(pied, 24, 36, "HORS VAGUES", 22, Charte.IVOIRE_2, 700, titre_l + 6)
	_marques(app, pied, rect.size, -2, cible)
	if vagues.size() < int(donnees(app).get("maxVagues", 4)):
		var texte := "+ Vague %d" % (vagues.size() + 1)
		var ajout := _choix(pied, Rect2(maxf(200.0, 24 + titre_l + 26), 10, _large(texte.to_upper(), 18) + 36, 36), texte, "FinisseursAjouterVague", false, Charte.IVOIRE_2, func():
			var p := int(etat(app).get("pris", -1))
			var neuf: Variant = _apres(app, p, {"type": "nouvelle"}) if p >= 0 else null
			if neuf == null:
				neuf = _copie(_vagues(app))
				neuf.append(_vague_neuve(app, neuf))
			etat(app).focus = "FinisseursAjouterVague"
			_envoyer_plan(app, neuf), 18, true)
		ajout.accessibility_name = "Ajouter une vague"
	# Compteurs : postes de première ligne relevés, remplaçants placés.
	var premiere := 0
	var places_n := 0
	for v: Dictionary in vagues:
		for l: Dictionary in v.get("lignes", []):
			places_n += 1
			if int(l.get("slot", 99)) <= 2: premiere += 1
	var x := w - 16.0
	for compteur: Array in [["%d / 8" % places_n, TONS.bon if places_n >= 8 else Charte.IVOIRE_2, "FinisseursCompte"],
		["1re ligne %d / 3%s" % [premiere, " ✓" if premiere >= 3 else ""], Fin.couleur(0) if premiere >= 3 else TONS.alerte, "FinisseursPremiereLigne"]]:
		var lc := _large(str(compteur[0]).to_upper(), 18) + 32
		x -= lc
		var p := D.rect(pied, Rect2(x, 11, lc, 34), Color.TRANSPARENT, Charte.RAYON_PILULE, compteur[1])
		p.name = compteur[2]
		D.text(p, lc / 2.0, 24, str(compteur[0]).to_upper(), 18, compteur[1], 700, lc - 6, HORIZONTAL_ALIGNMENT_CENTER)
		x -= 10
	for k in hors.size():
		var banc := hors[k]
		var person := Selection.occupant(app.model, 15 + banc)
		var puce := _zone(pied, places[k], "FinisseursHors%d" % banc, Charte.PANNEAU_2, Charte.RAYON_PETIT, Charte.PANNEAU_3)
		_brancher(app, puce, banc, cible)
		_numero(puce, 8, 8, 16 + banc, Charte.IVOIRE)
		_portrait(puce, person, 58, 4, 34, Color("dfe6dc"))
		_nom(app, puce, 98, 21, places[k].size.x - 142, person, "FinisseursNomHors%d" % banc)
		_niveau(app, puce, places[k].size.x - 36, 21, person, -1, "FinisseursNivHors%d" % banc)
		puce.accessibility_name = "n° %d %s, hors vagues" % [16 + banc, str(person.get("name", ""))]
		_marques(app, puce, places[k].size, banc, cible)
	var y := 56.0 + rangees * 48
	var libelle_l := _large("AVIS DU STAFF", 16)
	D.text(pied, 24, y + 26, "AVIS DU STAFF", 16, Charte.IVOIRE_2, 700, libelle_l + 6)
	var ax := maxf(150.0, 24 + libelle_l + 20)
	var avis: Array = donnees(app).get("avis", {}).get(_plan(app), [])
	for k in avis.size():
		var a: Dictionary = avis[k]
		var texte := str(a.get("texte", ""))
		var la := Kit.largeur(texte, 17) + 32
		if ax + la > w - 16: break
		var couleur: Color = TONS.get(str(a.get("ton", "neutre")), TONS.neutre)
		var p := D.rect(pied, Rect2(ax, y + 4, la, 32), Charte.PANNEAU_2, Charte.RAYON_PILULE)
		p.name = "FinisseursAvis%d" % k
		D.text(p, la / 2.0, 22, texte, 17, couleur, 700, la - 8, HORIZONTAL_ALIGNMENT_CENTER, true)
		ax += la + 10
