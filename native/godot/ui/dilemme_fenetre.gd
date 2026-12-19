extends Control
## Fenêtre d'un dilemme de gestion (chantier du 19/12/2026) : une situation, deux ou trois options qui coûtent toutes
## quelque chose et rapportent toutes quelque chose, jamais un chiffre d'effet. Un clic sur une option choisit
## (aucune confirmation) ; quand l'option a une marge de revirement, la fenêtre la montre (date visible) et un clic
## sur une autre option revient en arrière, au prix annoncé. Même grammaire que la fenêtre d'imprévu (ui/imprevu_fenetre.gd).
## Trois structures proposées, soumises à la relecture DA avant Léo : A cartes côte à côte, B tableau comparatif,
## C lettre sur papier et réponses empilées (réglage de proposition : variable CD_DILEMME_VARIANTE).
## Données : model.clubLife.dilemmes (native/engine/dilemmes-carriere.cjs) ; commandes dilemme_decider / dilemme_revenir.
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const GameSkin = preload("res://ui/game_skin.gd")
const Imp = preload("res://ui/imprevu_fenetre.gd")

const NOM := "DilemmeFenetre"
const BLEU := Color("5b9bd5")
const TURQUOISE := Color("4fb3a9")
const ORANGE := Color("e0a04a")

var app: Control
var variante := "A"
var _signature := ""
var _densite := 1.0

static func bloc(model: Dictionary) -> Dictionary:
	var vie: Variant = model.get("clubLife")
	var b: Variant = vie.get("dilemmes") if vie is Dictionary else null
	return b if b is Dictionary else {}

static func attente(model: Dictionary) -> Dictionary:
	var o: Variant = bloc(model).get("ouvert")
	return o if o is Dictionary else {}

static func ouvert(app_: Node) -> Control:
	var noeud := app_.get_node_or_null(NOM) as Control
	return noeud if noeud != null and not noeud.is_queued_for_deletion() else null

## Ouvre la fenêtre (avec le dilemme ouvert, ou le journal quand aucun n'est ouvert si `meme_vide`).
static func ouvrir(app_: Control, variante_ := "", meme_vide := false) -> bool:
	if not is_instance_valid(app_) or (attente(app_.model).is_empty() and not meme_vide): return false
	var fenetre := ouvert(app_)
	if fenetre == null:
		fenetre = load("res://ui/dilemme_fenetre.gd").new()
		fenetre.name = NOM
		fenetre.app = app_
		fenetre.variante = variante_ if not variante_.is_empty() else (OS.get_environment("CD_DILEMME_VARIANTE") if not OS.get_environment("CD_DILEMME_VARIANTE").is_empty() else "A")
		app_.add_child(fenetre)
		fenetre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	app_.move_child(fenetre, app_.get_child_count() - 1)
	return true

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 100
	preload("res://ui/petite_fenetre.gd").rendre_muet(self)

func _ready() -> void:
	_rendre()

func _process(_delta: float) -> void:
	if not is_instance_valid(app): return
	var signature := "%s|%s|%s|%s" % [JSON.stringify(bloc(app.model)), app.waiting, get_viewport_rect().size, variante]
	if signature != _signature: _rendre()

func _unhandled_key_input(event: InputEvent) -> void:
	var touche := event as InputEventKey
	if touche != null and touche.pressed and touche.keycode == KEY_ESCAPE and attente(app.model).is_empty():
		fermer()
		get_viewport().set_input_as_handled()

func fermer() -> void:
	if is_instance_valid(app): app.remove_child(self)
	queue_free()

# ---- Dessin -------------------------------------------------------------------------------------------------------

static func _fond(couleur: Color, rayon: int, marge_x: int = 0, marge_y: int = 0, contour: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	return Imp._fond(couleur, rayon, marge_x, marge_y, contour)

static func _panneau(style: StyleBox) -> PanelContainer:
	return Imp._panneau(style)

static func _texte(texte: String, taille: int, couleur: Color = Charte.IVOIRE, graisse: int = 800) -> Label:
	return Imp._texte(texte, taille, couleur, graisse)

static func _pastille(texte: String, teinte: Color, nom: String = "") -> PanelContainer:
	return Imp._pastille(texte, teinte, nom)

static func _vide(largeur: bool = true) -> Control:
	var v := Control.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if largeur: v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v

func _rendre() -> void:
	for enfant in get_children():
		remove_child(enfant)
		enfant.queue_free()
	var d := bloc(app.model)
	_signature = "%s|%s|%s|%s" % [JSON.stringify(d), app.waiting, get_viewport_rect().size, variante]
	var avant := C.density
	var taille := get_viewport_rect().size
	C.configure(taille.y, taille.x)
	_densite = C.density
	var voile := ColorRect.new()
	voile.color = Color(0, 0, 0, .72)
	voile.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(voile)
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centre := CenterContainer.new()
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var style := _fond(Charte.NOIR_PANNEAU, 18, 30, 24, Charte.FILET)
	style.set_border_width_all(maxi(1, C.px(2)))
	var carte := _panneau(style)
	carte.name = NOM + "Carte"
	carte.mouse_filter = Control.MOUSE_FILTER_STOP
	carte.custom_minimum_size = Vector2(minf(C.px(1860), taille.x - 24.0), 0)
	centre.add_child(carte)
	var colonne := C.v(20)
	carte.add_child(colonne)
	var o: Dictionary = attente(app.model)
	if o.is_empty():
		colonne.add_child(_entete_vide(d))
		colonne.add_child(_chiffres(d))
		colonne.add_child(_suivi(d, 5, false))
	else:
		colonne.add_child(_entete(o))
		match variante:
			"B": _corps_b(colonne, o, d)
			"C": _corps_c(colonne, o, d)
			_: _corps_a(colonne, o, d)
	C.density = avant

# ---- Pièces communes ----------------------------------------------------------------------------------------------

func _entete(o: Dictionary) -> Control:
	var rangee := C.h(20)
	rangee.add_child(_texte("DILEMME", 50))
	rangee.add_child(_pastille(str(o.cause), ORANGE, NOM + "Cause"))
	rangee.add_child(_vide())
	var grace := str(o.get("etat", "")) == "grace"
	var quand := _texte(("MARGE JUSQU’AU " if grace else "RÉPONSE AVANT ") + Imp.date_courte(str(o.finGrace if grace else o.echeance)), 40, TURQUOISE if grace else Charte.OR)
	quand.name = NOM + "Echeance"
	rangee.add_child(quand)
	return rangee

func _entete_vide(d: Dictionary) -> Control:
	var rangee := C.h(20)
	rangee.add_child(_texte("DILEMMES", 50))
	rangee.add_child(_pastille("Aucun en cours", Charte.GRIS_VERT, NOM + "Aucun"))
	return rangee

## Trois tuiles chiffres (comme l'Effectif) : en cours, décidés, suites attendues.
func _chiffres(d: Dictionary) -> Control:
	var suivi: Array = d.get("suivi", [])
	var attendues := 0
	var decides := 0
	for s: Variant in suivi:
		if s is Dictionary:
			decides += 1
			if str(s.get("etat", "")) == "engage": attendues += 1
	var rangee := C.h(18)
	for t: Array in [["EN COURS", 0, Charte.GRIS_VERT], ["DÉCIDÉS", decides, Charte.IVOIRE], ["SUITES ATTENDUES", attendues, Charte.OR]]:
		var tuile := _panneau(_fond(Charte.PANNEAU_2, 12, 26, 14))
		tuile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var col := C.v(0)
		col.add_child(_texte(str(t[0]), 22, Charte.IVOIRE_2, 700))
		col.add_child(_texte(str(t[1]), 64, t[2]))
		tuile.add_child(col)
		rangee.add_child(tuile)
	return rangee

func _acteur_joueur(model_acteur: Dictionary) -> Dictionary:
	var club: Variant = app.model.get("club")
	var liste: Variant = club.get("players") if club is Dictionary else null
	if liste is Array:
		for p: Variant in liste:
			if p is Dictionary and str(p.get("id", "")) == str(model_acteur.get("id", "")): return p
	return {"name": str(model_acteur.get("name", "")), "portraitIndex": int(model_acteur.get("portraitIndex", 0))}

## Portraits et noms des personnes du dilemme (rôles : joueur, autre).
func _acteurs(o: Dictionary, cote: int) -> Control:
	var rangee := C.h(22)
	for a: Variant in o.get("acteurs", []):
		if not (a is Dictionary): continue
		var fiche := _acteur_joueur(a)
		var bloc_ := C.h(14)
		var photo := GameSkin.portrait(int(fiche.get("portraitIndex", 0)), C.px(cote), fiche)
		photo.name = NOM + "Portrait_" + str(a.role)
		photo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bloc_.add_child(photo)
		var noms := C.v(0)
		noms.add_child(_texte(str(a.name).to_upper(), 34))
		noms.add_child(_texte("%s · %d ans" % [str(a.pos), int(a.age)], 24, Charte.IVOIRE_2, 600))
		bloc_.add_child(noms)
		rangee.add_child(bloc_)
	return rangee

## Pastille d'effet : forme + couleur + axe + mot (▲ bénéfice vert, ▼ coût rouge).
func _effet(e: Dictionary, gain: bool, taille: int = 30, nom: String = "") -> Control:
	var teinte: Color = Charte.GAIN if gain else Charte.PERTE
	var col := C.v(0)
	col.add_child(_texte(("▲ " if gain else "▼ ") + str(e.axeLibelle).to_upper(), 22, teinte, 700))
	var mot := _texte(str(e.mot), taille, Charte.IVOIRE)
	if not nom.is_empty(): mot.name = nom
	col.add_child(mot)
	return col

func _marge(opt: Dictionary, grace: bool, o: Dictionary) -> String:
	if grace and bool(opt.get("choisi", false)): return "CHOISI"
	if int(opt.get("marge", 0)) > 0: return "MARGE %d J" % int(opt.marge)
	return "FERME"

func _bouton_option(o: Dictionary, opt: Dictionary, grace: bool) -> Button:
	var bouton := Button.new()
	bouton.name = NOM + "Choix_" + str(opt.id)
	bouton.disabled = app.waiting
	bouton.focus_mode = Control.FOCUS_ALL
	var choisi := bool(opt.get("choisi", false))
	for etat: Array in [["normal", Charte.SELECTION if choisi else Charte.PANNEAU_2], ["hover", Charte.PANNEAU_3], ["pressed", Charte.SELECTION], ["disabled", Charte.PANNEAU_2]]:
		var s := _fond(etat[1], 12)
		s.border_color = Charte.FILET
		s.set_border_width_all(1)
		bouton.add_theme_stylebox_override(etat[0], s)
	var focus := _fond(Color(0, 0, 0, 0), 12, 0, 0, Charte.OR)
	focus.set_border_width_all(2)
	bouton.add_theme_stylebox_override("focus", focus)
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.pressed.connect(_choisir.bind(str(o.id), str(opt.id), grace))
	return bouton

func _pastilles_marge(o: Dictionary, opt: Dictionary, grace: bool) -> Control:
	var rangee := C.h(10)
	var m := _marge(opt, grace, o)
	rangee.add_child(_pastille(m, TURQUOISE if m.begins_with("MARGE") or m == "CHOISI" else Charte.GRIS_VERT))
	if bool(opt.get("parDefaut", false)): rangee.add_child(_pastille("Si tu attends", ORANGE))
	return rangee

# ---- Variante A : trois cartes côte à côte ------------------------------------------------------------------------

func _corps_a(colonne: VBoxContainer, o: Dictionary, d: Dictionary) -> void:
	var haut := _panneau(_fond(Charte.PANNEAU_2, 14, 28, 18))
	var ligne := C.h(30)
	haut.add_child(ligne)
	var titre := C.v(2)
	var t := _texte(str(o.titre).to_upper(), 70)
	t.name = NOM + "Titre"
	titre.add_child(t)
	var acc := _texte(str(o.accroche), 34, Charte.IVOIRE_2, 600)
	acc.name = NOM + "Accroche"
	titre.add_child(acc)
	titre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ligne.add_child(titre)
	ligne.add_child(_acteurs(o, 92))
	colonne.add_child(haut)
	var grace := str(o.etat) == "grace"
	var cartes := C.h(18)
	for opt: Dictionary in o.options:
		var b := _bouton_option(o, opt, grace)
		b.custom_minimum_size = Vector2(0, C.px(400))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var marge := MarginContainer.new()
		for cote in ["left", "right"]: marge.add_theme_constant_override("margin_" + cote, C.px(26))
		for cote in ["top", "bottom"]: marge.add_theme_constant_override("margin_" + cote, C.px(20))
		marge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(marge)
		marge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var c := C.v(12)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marge.add_child(c)
		c.add_child(_texte(str(opt.libelle), 44))
		var p := C.label(str(opt.precision), 24, Charte.IVOIRE_2, false)
		p.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c.add_child(p)
		var filet := ColorRect.new()
		filet.color = Charte.FILET
		filet.custom_minimum_size = Vector2(0, maxi(1, C.px(2)))
		filet.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(filet)
		c.add_child(_effet(opt.benefice, true, 36, NOM + "Benefice_" + str(opt.id)))
		c.add_child(_effet(opt.cout, false, 36, NOM + "Cout_" + str(opt.id)))
		var ressort := _vide(false)
		ressort.size_flags_vertical = Control.SIZE_EXPAND_FILL
		c.add_child(ressort)
		c.add_child(_pastilles_marge(o, opt, grace))
		cartes.add_child(b)
	colonne.add_child(cartes)
	if grace: colonne.add_child(_revirement(o))
	colonne.add_child(_suivi(d, 3, true))

# ---- Variante B : tableau comparatif ------------------------------------------------------------------------------

func _corps_b(colonne: VBoxContainer, o: Dictionary, d: Dictionary) -> void:
	var situation := _panneau(_fond(Charte.PANNEAU_2, 14, 28, 18))
	var ligne := C.h(30)
	situation.add_child(ligne)
	var titre := C.v(2)
	titre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var t := _texte(str(o.titre).to_upper(), 70)
	t.name = NOM + "Titre"
	titre.add_child(t)
	var acc := _texte(str(o.accroche), 34, Charte.IVOIRE_2, 600)
	acc.name = NOM + "Accroche"
	titre.add_child(acc)
	ligne.add_child(titre)
	ligne.add_child(_acteurs(o, 92))
	colonne.add_child(situation)
	var grace := str(o.etat) == "grace"
	var table := _panneau(_fond(Charte.PANNEAU_2, 14, 0, 0, Charte.FILET))
	table.name = NOM + "Tableau"
	var lignes := C.v(0)
	table.add_child(lignes)
	var tete := _panneau(_fond(Color(0, 0, 0, 0), 6, 24, 8))
	var tr := C.h(18)
	tete.add_child(tr)
	for c: Array in [["QUE FAIS-TU ?", Charte.IVOIRE_2, 4.0], ["BÉNÉFICE", Charte.GAIN, 3.0], ["COÛT", Charte.PERTE, 3.0], ["MARGE", TURQUOISE, 1.6]]:
		var l := _texte(str(c[0]), 22, c[1], 700)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.size_flags_stretch_ratio = float(c[2])
		tr.add_child(l)
	lignes.add_child(tete)
	for opt: Dictionary in o.options:
		var b := _bouton_option(o, opt, grace)
		b.custom_minimum_size = Vector2(0, C.px(118))
		var m := MarginContainer.new()
		m.add_theme_constant_override("margin_left", C.px(24))
		m.add_theme_constant_override("margin_right", C.px(24))
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(m)
		m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var r := C.h(18)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.add_child(r)
		var nom := C.v(0)
		nom.add_child(_texte(str(opt.libelle), 36))
		nom.add_child(C.label(str(opt.precision), 22, Charte.IVOIRE_2, false))
		var celles: Array = [[nom, 4.0], [_effet(opt.benefice, true, 30, NOM + "Benefice_" + str(opt.id)), 3.0], [_effet(opt.cout, false, 30, NOM + "Cout_" + str(opt.id)), 3.0], [_pastilles_marge(o, opt, grace), 1.6]]
		for cel: Array in celles:
			var w := C.v(0)
			w.mouse_filter = Control.MOUSE_FILTER_IGNORE
			w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			w.size_flags_stretch_ratio = float(cel[1])
			w.alignment = BoxContainer.ALIGNMENT_CENTER
			w.add_child(cel[0])
			r.add_child(w)
		lignes.add_child(b)
	colonne.add_child(table)
	if grace: colonne.add_child(_revirement(o))
	colonne.add_child(_suivi(d, 3, true))

# ---- Variante C : lettre sur papier et réponses empilées ----------------------------------------------------------

func _corps_c(colonne: VBoxContainer, o: Dictionary, d: Dictionary) -> void:
	var rangee := C.h(26)
	var papier := _panneau(_fond(Charte.PAPIER, 14, 40, 30))
	papier.name = NOM + "Lettre"
	papier.custom_minimum_size = Vector2(C.px(780), 0)
	var l := C.v(16)
	papier.add_child(l)
	l.add_child(_texte(str(o.cause).to_upper(), 24, Charte.OR_ENCRE, 800))
	var t := _texte(str(o.titre).to_upper(), 68, Charte.ENCRE)
	t.name = NOM + "Titre"
	l.add_child(t)
	var acc := _texte(str(o.accroche), 44, Charte.ENCRE_2, 600)
	acc.name = NOM + "Accroche"
	acc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_child(acc)
	var vide := _vide(false)
	vide.size_flags_vertical = Control.SIZE_EXPAND_FILL
	l.add_child(vide)
	l.add_child(_acteurs_papier(o))
	rangee.add_child(papier)
	var droite := C.v(14)
	droite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var grace := str(o.etat) == "grace"
	droite.add_child(_texte("TA RÉPONSE", 28, Charte.OR, 800))
	for opt: Dictionary in o.options:
		var b := _bouton_option(o, opt, grace)
		b.custom_minimum_size = Vector2(0, C.px(150))
		var m := MarginContainer.new()
		m.add_theme_constant_override("margin_left", C.px(24))
		m.add_theme_constant_override("margin_right", C.px(24))
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(m)
		m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var r := C.v(4)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.alignment = BoxContainer.ALIGNMENT_CENTER
		m.add_child(r)
		var tete := C.h(14)
		tete.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tete.add_child(_texte(str(opt.libelle), 36))
		tete.add_child(_vide())
		tete.add_child(_pastilles_marge(o, opt, grace))
		r.add_child(tete)
		var chips := C.h(40)
		chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chips.add_child(_effet(opt.benefice, true, 28, NOM + "Benefice_" + str(opt.id)))
		chips.add_child(_effet(opt.cout, false, 28, NOM + "Cout_" + str(opt.id)))
		r.add_child(chips)
		droite.add_child(b)
	if grace: droite.add_child(_revirement(o))
	rangee.add_child(droite)
	colonne.add_child(rangee)
	colonne.add_child(_suivi(d, 3, true))

func _acteurs_papier(o: Dictionary) -> Control:
	var rangee := C.v(14)
	for a: Variant in o.get("acteurs", []):
		if not (a is Dictionary): continue
		var fiche := _acteur_joueur(a)
		var bloc_ := C.h(16)
		var photo := GameSkin.portrait(int(fiche.get("portraitIndex", 0)), C.px(130), fiche)
		photo.name = NOM + "Portrait_" + str(a.role)
		bloc_.add_child(photo)
		var noms := C.v(0)
		noms.add_child(_texte(str(a.name).to_upper(), 36, Charte.ENCRE))
		noms.add_child(_texte("%s · %d ans" % [str(a.pos), int(a.age)], 26, Charte.ENCRE_2, 600))
		bloc_.add_child(noms)
		rangee.add_child(bloc_)
	return rangee

# ---- Revirement et suivi ------------------------------------------------------------------------------------------

## Coût annoncé du revirement (pastilles ▼) : visible avant de cliquer.
func _revirement(o: Dictionary) -> Control:
	var rangee := C.h(14)
	rangee.name = NOM + "Revirement"
	rangee.add_child(_texte("REVENIR SUR SON CHOIX", 24, Charte.IVOIRE_2, 700))
	for e: Variant in o.get("revirementCout", []):
		if e is Dictionary: rangee.add_child(_pastille("▼ " + str(e.axeLibelle), Charte.PERTE))
	return rangee

## Décisions de la saison : titre, ce qui a été choisi, état en pastille (mot + couleur).
func _suivi(d: Dictionary, max_lignes: int, compact: bool) -> Control:
	var pave := _panneau(_fond(Charte.PANNEAU_2, 14, 24, 14, Charte.FILET if compact else Color.TRANSPARENT))
	pave.name = NOM + "Suivi"
	pave.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := C.v(6)
	pave.add_child(col)
	col.add_child(_texte("DÉCISIONS DE LA SAISON", 22, Charte.IVOIRE_2, 700))
	var suivi: Array = d.get("suivi", [])
	var debut := maxi(0, suivi.size() - max_lignes)
	var n := 0
	for i in range(suivi.size() - 1, debut - 1, -1):
		var s: Dictionary = suivi[i]
		var r := C.h(16)
		var attendu := str(s.get("etat", "")) == "engage"
		r.add_child(_pastille("Suites attendues" if attendu else "Clos", Charte.OR if attendu else Charte.GRIS_VERT))
		var t := _texte(str(s.titre), 28)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.clip_text = true
		r.add_child(t)
		r.add_child(_texte(str(s.choisi) + (" · par défaut" if bool(s.get("parDefaut", false)) else ""), 24, Charte.IVOIRE_2, 600))
		col.add_child(r)
		n += 1
	if n == 0: col.add_child(_texte("—", 28, Charte.IVOIRE_2, 600))
	return pave

## Un clic décide (ouvert) ou revient en arrière (marge) ; aucune confirmation.
func _choisir(id: String, choix: String, grace: bool) -> void:
	if not is_instance_valid(app) or app.waiting or str(attente(app.model).get("id", "")) != id: return
	if grace and bool(_option(choix).get("choisi", false)): return
	app._command("dilemme_revenir" if grace else "dilemme_decider", {"id": id, "choix": choix})

func _option(id: String) -> Dictionary:
	for opt: Variant in attente(app.model).get("options", []):
		if opt is Dictionary and str(opt.get("id", "")) == id: return opt
	return {}
