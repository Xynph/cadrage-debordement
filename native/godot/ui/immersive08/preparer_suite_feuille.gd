extends RefCounted
## « Préparer la suite » : le XV sur la pelouse de la Composition et le banc. Chaque place est un bouton, redessiné seulement
## quand son joueur, son état ou le choix change. Un absent garde sa place, son état écrit dessous en rouge.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Vertical = preload("res://ui/immersive08/tactics_vertical.gd")
const Selection = preload("res://ui/immersive08/tactics_selection.gd")
const Poste = preload("res://ui/immersive08/tactics_poste.gd")
const Visuels = preload("res://ui/contextual/training_visuels.gd")
const Sante = preload("res://ui/pastilles_sante.gd")
const HAUT := 212.0

var page: Control
var couche: Control
var zones: Array[Rect2] = []
var places: Array = []
var resume: Label
var banc: Label

func construire(ecran: Control, h: float) -> void:
	page = ecran
	var bas := HAUT + 46.0
	Kit.titre(page, 0, HAUT + 32, "XV de départ", 28, 240).add_theme_font_override("font", Charte.TITRE_FICHE)
	Kit.titre(page, 794, HAUT + 32, "Banc", 28, 120).add_theme_font_override("font", Charte.TITRE_FICHE)
	resume = Kit.texte(page, 770, HAUT + 31, "15 / 15 · 15 changements", Charte.IVOIRE_2, 460, 18, HORIZONTAL_ALIGNMENT_RIGHT)
	resume.name = "SuiteResume"
	banc = Kit.texte(page, 1074, HAUT + 31, "8 / 8", Charte.IVOIRE_2, 140, 18, HORIZONTAL_ALIGNMENT_RIGHT)
	banc.name = "SuiteResumeBanc"
	var pelouse := Vertical._pelouse(page, Rect2(0, bas, 770, h - bas))
	# Petite fenêtre : cartes un peu moins hautes que dans la Composition, la pelouse est plus courte.
	var taille := Vector2(Vertical.CARTE_COMPACTE.x, 121) if C.dense() else Vertical.CARTE
	for numero in range(1, 16):
		var f: Vector2 = Vertical.PLACES[numero]
		if C.dense(): f.x = float(Vertical.PLACES_COMPACTES.get(numero, f.x))
		var centre := pelouse.point(f.x * Vertical.LARGEUR, (f.y - .035) * Vertical.LONGUEUR) / C.density + Vector2(0, bas)
		zones.append(Rect2(centre - taille / 2.0, taille))
	var pas := (h - bas + 8.0) / 8.0
	for k in 8: zones.append(Rect2(794, bas + k * pas, 280, pas - 8))
	couche = Control.new()
	couche.name = "SuitePlaces"
	couche.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(couche)
	couche.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	places.resize(23)

func maj() -> void:
	var s: Array = page.slots(page.e.match)
	var xv: Array = s.slice(0, 15)
	var titulaires := xv.filter(func(id: Variant): return id != null).size()
	var texte := "%d / 15" % titulaires
	if page.e.match > 0:
		var avant: Array = page.slots(page.e.match - 1).slice(0, 15)
		var n := xv.filter(func(id: Variant): return id != null and not avant.has(id)).size()
		if avant.any(func(id: Variant): return id != null): texte += " · %d changement%s" % [n, "s" if n > 1 else ""] if n > 0 else " · même XV" if titulaires == 15 else ""
	resume.text = texte
	banc.text = "%d / 8" % (page.remplis(page.e.match) - titulaires)
	for slot in 23: _place(slot, s)

func focus_place(slot: int) -> void:
	if is_instance_valid(places[slot]): places[slot].grab_focus()

## Joueurs libres dont c'est le métier (1er ou 2e poste) et présents ce jour-là ; n° 19 à 23 : tous les postes conviennent.
func _combien(slot: int, s: Array) -> String:
	if slot >= 18: return "Tous postes"
	var n := 0
	for id: String in page.admis:
		if page.joueurs.has(id) and page.peut_jouer(id, slot) and not s.has(id) and not page.absent(page.e.match, id) and (slot >= 15 or Selection.familiarite(page.app.model, page.joueurs[id], slot) >= 2): n += 1
	return "%d au poste" % n

func _place(slot: int, s: Array) -> void:
	var id := str(s[slot]) if s[slot] != null else ""
	var p: Dictionary = page.fiche(id) if not id.is_empty() else {}
	var a: Dictionary = page.absence(page.e.match, id) if not id.is_empty() else {}
	var choisie: bool = page.e.slot == slot
	var cible: bool = page.e.echange and not choisie
	var cle := [id, choisie, cible, a, p.get("condition"), _combien(slot, s) if id.is_empty() else ""]
	var ancienne: Button = places[slot]
	if ancienne != null and ancienne.get_meta("cle") == cle: return
	var focus := ancienne != null and ancienne.has_focus()
	if ancienne != null:
		couche.remove_child(ancienne)
		ancienne.queue_free()
	var zone := zones[slot]
	var b := Button.new()
	places[slot] = b
	b.name = "SuitePlace%02d" % (slot + 1)
	b.set_meta("cle", cle)
	b.set_meta("player_id", id)
	var fond := C.box(Color.TRANSPARENT if slot < 15 else Charte.PANNEAU, Charte.DORE if choisie else Color(Charte.IVOIRE, .55) if cible else Color.TRANSPARENT, Charte.RAYON_CARTE, 0)
	fond.set_border_width_all(3 if choisie else 2 if cible else 0)
	if slot < 15: Charte.sans_ombre(fond)
	var survol := fond.duplicate() as StyleBoxFlat
	survol.bg_color = Color(1, 1, 1, .1) if slot < 15 else Charte.PANNEAU_2
	for etat in ["normal", "pressed", "hover_pressed"]: b.add_theme_stylebox_override(etat, fond)
	b.add_theme_stylebox_override("hover", survol)
	b.add_theme_stylebox_override("focus", page.cadre_focus())
	Kit.focus_clavier(b)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.accessibility_name = "N° %d, %s" % [slot + 1, "à choisir" if id.is_empty() else page.nom(id) + (", " + page.phrase_absence(a) if not a.is_empty() else "")]
	b.pressed.connect(func(): page.choisir_place(slot))
	b.gui_input.connect(_clavier.bind(b, slot))
	couche.add_child(b)
	D.place(b, zone)
	if slot < 15: _maillot(b, zone.size, slot, id, p, a, s)
	else: _remplacant(b, zone.size.y, slot, id, p, a, s)
	if focus: b.grab_focus()

## Entrée : la place, puis ses joueurs. Suppr : la place se vide.
func _clavier(event: InputEvent, b: Button, slot: int) -> void:
	if not event is InputEventKey or not event.is_pressed() or event.is_echo(): return
	if event.is_action_pressed("ui_accept") and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		b.accept_event()
		page.choisir_place(slot, not page.e.echange)
	elif event.keycode in [KEY_DELETE, KEY_BACKSPACE]:
		b.accept_event()
		page.retirer(slot)

## Nom du joueur, toujours entier : « S. Leclerc » ; trop long, le nom seul, puis en lettres étroites, puis resserré.
## `x` : bord gauche, ou milieu si `centre`.
static func ecrire_nom(parent: Control, x: float, base: float, nom: String, largeur: float, centre: bool, couleur: Color) -> Label:
	var texte := nom
	if Kit.largeur(texte, 18) > largeur and texte.find(". ") > 0: texte = texte.substr(texte.find(". ") + 2)
	var align := HORIZONTAL_ALIGNMENT_CENTER if centre else HORIZONTAL_ALIGNMENT_LEFT
	var label := Kit.texte(parent, x, base, texte, couleur, largeur, 18, align)
	label.name = "SuiteNom"
	if Kit.largeur(texte, 18) <= largeur: return label
	var corps := maxi(C.plancher, C.px(19))
	var police: Font = C.DISPLAY
	label.add_theme_font_override("font", police)
	label.add_theme_font_size_override("font_size", corps)
	label.position.y = C.px(base) - police.get_ascent(corps)
	var vrai := ceilf(police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x) + 1.0
	var place := largeur * C.density
	if vrai > place:
		label.size.x = vrai
		label.scale.x = place / vrai
		label.position.x = x * C.density - (place / 2.0 if centre else 0.0)
	return label

## Ligne du dessous : la condition d'aujourd'hui, ou l'absence.
func _etat(p: Dictionary, a: Dictionary) -> Array:
	if not a.is_empty(): return [page.mot_absence(a), Charte.PERTE if a.get("sur", false) else Charte.INTENSIF]
	var forme := float(p.get("condition", 0))
	return ["%d %%" % roundi(forme), Visuels.couleur_condition(forme)]

func _portrait(b: Button, p: Dictionary, x: float, y: float, cote: float, a: Dictionary) -> void:
	var portrait := Vertical._portrait(p, cote)
	b.add_child(portrait)
	portrait.position = Vector2(x, y) * C.density
	portrait.size = Vector2(cote, cote) * C.density
	if a.get("sur", false): portrait.modulate = Color(1, 1, 1, .45)

func _maillot(b: Button, taille: Vector2, slot: int, id: String, p: Dictionary, a: Dictionary, s: Array) -> void:
	var w := taille.x
	var bas := taille.y - 58.0
	var cote := bas - 4.0
	var plaque := D.rect(b, Rect2(2, bas, w - 4, 56), Color(Charte.PANNEAU, .9), Charte.RAYON_CARTE)
	if id.is_empty():
		var vide := D.rect(b, Rect2((w - cote) / 2.0, 2, cote, cote), Color(Charte.PANNEAU, .7), Charte.RAYON_PILULE, Charte.DORE)
		D.text(vide, cote / 2.0, cote / 2.0 + 9, str(slot + 1), 26, Charte.IVOIRE, 700, cote, HORIZONTAL_ALIGNMENT_CENTER, true)
		D.text(plaque, (w - 4) / 2.0, 22, "À choisir", 18, Charte.D, 600, w - 8, HORIZONTAL_ALIGNMENT_CENTER, true)
		D.text(plaque, (w - 4) / 2.0, 47, _combien(slot, s), 17, Charte.IVOIRE_2, 500, w - 8, HORIZONTAL_ALIGNMENT_CENTER, true)
		return
	var px := w / 2.0 - cote + 10.0
	_portrait(b, p, px, 2, cote, a)
	Kit.ovale(b, Rect2(px - 12, cote - 20, 36, 24), str(slot + 1), page.app.accent)
	ecrire_nom(plaque, (w - 4) / 2.0, 22, page.nom(id), w - 12, true, Charte.IVOIRE)
	var etat := _etat(p, a)
	page.gras(D.text(plaque, (w - 4) / 2.0, 48, etat[0], 17, etat[1], 700, w - 8, HORIZONTAL_ALIGNMENT_CENTER, true)).name = "SuiteEtat"
	if page.joueurs.has(id):
		Poste.poser(b, Rect2(w / 2.0 + 8.0, (cote - 30) / 2.0 + 2.0, 48, 30), Selection.lettre(page.app.model, p, slot), 3, "SuiteNote%02d" % (slot + 1))
		Sante.une(page.app, b, maxf(2.0, px - Sante.taille().x + 8.0), 6.0, p)

func _remplacant(b: Button, hh: float, slot: int, id: String, p: Dictionary, a: Dictionary, s: Array) -> void:
	var cote := 76.0
	var y := (hh - cote) / 2.0
	if id.is_empty():
		var vide := D.rect(b, Rect2(12, y, cote, cote), Charte.PANNEAU_2, Charte.RAYON_PILULE, Charte.DORE)
		D.text(vide, cote / 2.0, cote / 2.0 + 9, str(slot + 1), 26, Charte.IVOIRE, 700, cote, HORIZONTAL_ALIGNMENT_CENTER, true)
		Kit.texte(b, 104, hh / 2.0 - 6, "À choisir", Charte.D, 168, 18)
		Kit.texte(b, 104, hh / 2.0 + 24, _combien(slot, s), Charte.IVOIRE_2, 168, 17)
		return
	_portrait(b, p, 12, y, cote, a)
	Kit.ovale(b, Rect2(4, y + cote - 22, 36, 24), str(slot + 1), page.app.accent)
	ecrire_nom(b, 104, hh / 2.0 - 14, page.nom(id), 168, false, Charte.IVOIRE)
	var etat := _etat(p, a)
	page.gras(Kit.texte(b, 104, hh / 2.0 + 28, etat[0], etat[1], 80 if a.is_empty() else 172, 17)).name = "SuiteEtat"
	if not page.joueurs.has(id): return
	if a.is_empty(): Poste.poser(b, Rect2(196, hh / 2.0 + 10, 44, 27.5), Selection.lettre_principale(page.app.model, p), 3, "SuiteNoteBanc%02d" % (slot + 1))
	Sante.une(page.app, b, 60, y - 4, p)
