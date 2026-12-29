extends RefCounted
## Club › Travail du club, « Ta semaine en 5 gestes » (maquette « travail-du-club » B, choix de Léo du 08/12/2026).
## À gauche cinq étapes numérotées (réunion, charges, infirmerie, briefing, agents) avec leur état fait / pas fait : chaque
## option est un bouton qui agit d'un clic, sans confirmation. À droite l'encadrement en liste et « Confié au staff ».
## Règle « incertitude » : aucune flèche ni chiffre sur l'effet d'un choix avant d'agir ; seul l'avis du staff est écrit
## (clubSupport.advice du moteur, native/engine/club-support.cjs).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const P = preload("res://ui/immersive08/projection.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const G = preload("res://ui/game_skin.gd")
const LienZone = preload("res://ui/lien_zone.gd")
const Tuile = preload("res://ui/tuile_choix.gd")
const Etat = preload("res://ui/management_state.gd")
const StaffServices = preload("res://ui/immersive08/staff_services.gd")
const FeuilleMatch = preload("res://ui/feuille_match.gd")
const Ferme = preload("res://ui/ferme.gd")
const IntensiteAuto = preload("res://ui/immersive08/intensite_auto.gd")

const W := 2248.0
const H := 1136.0
## Colonne des cinq gestes, puis colonne du staff.
const GAUCHE := 1516.0
const DROITE_X := 1532.0
const MARGE := 24.0
## Début du contenu d'une étape (à droite de son numéro).
const X := 104.0
const L := GAUCHE - X - MARGE
const H_CARTE := 112.0
const H_RANG := 66.0
const TEINTES_ETAPES := [Charte.MORAL, Charte.REPOS, Charte.PERTE, Charte.CONDITION, Charte.INTENSIF]

## Petit anneau de lecture (condition, moral, confiance) : le chiffre et son mot à droite.
class Anneau extends Control:
	var valeur := 0.0
	var mot := ""
	var couleur := Charte.IVOIRE
	func _draw() -> void:
		var d := size.y
		var e := maxf(3.0, d * .13)
		var centre := Vector2(d * .5, d * .5)
		draw_arc(centre, d * .5 - e * .5, 0.0, TAU, 48, Charte.PANNEAU_3, e, true)
		draw_arc(centre, d * .5 - e * .5, -PI * .5, -PI * .5 + TAU * clampf(valeur / 100.0, 0.0, 1.0), 48, couleur, e, true)
		var corps := maxi(14, C.px(40))
		var petit := maxi(C.plancher, C.px(17))
		var x := d + float(C.px(12))
		draw_string(C.EXTRA_BOLD, Vector2(x, d * .55), str(roundi(valeur)), HORIZONTAL_ALIGNMENT_LEFT, -1, corps, couleur)
		draw_string(C.BOLD, Vector2(x, d * .55 + petit + 1.0), mot.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, petit, Charte.IVOIRE_2)

## Bascule « Confié au staff ».
class Bascule extends Button:
	var allume := false
	func _draw() -> void:
		var h := minf(size.y, float(maxi(18, C.px(30))))
		var l := h * 1.8
		var y := (size.y - h) * .5
		var fond := StyleBoxFlat.new()
		fond.bg_color = Charte.CONDITION if allume else Charte.PANNEAU_3
		fond.set_corner_radius_all(ceili(h * .5))
		draw_style_box(fond, Rect2(0, y, l, h))
		var r := h * .5 - 3.0
		draw_circle(Vector2(l - h * .5 if allume else h * .5, y + h * .5), r, Charte.PANNEAU if allume else Charte.IVOIRE_2)
		if has_focus(): draw_rect(Rect2(-2, y - 2, l + 4, h + 4), Charte.IVOIRE, false, 2.0)

static func build(app: Control, page: Control, data: Dictionary, liens: Dictionary) -> void:
	var gauche := _panneau(page, Rect2(0, 0, GAUCHE, H), "SemaineGestes")
	var qui := _porteurs(app)
	var faits: Array[bool] = []
	var y := 112.0
	for etape: Callable in [_reunion, _charges, _infirmerie, _briefing, _agents]:
		var i := faits.size()
		D.line(gauche, Vector2(MARGE, y), Vector2(GAUCHE - MARGE, y), Charte.FILET)
		var resultat: Array = etape.call(app, gauche, data, qui, y + 8.0, liens)
		faits.append(bool(resultat[0]))
		_numero(gauche, Vector2(MARGE, y + 16.0), i, bool(resultat[0]))
		y += float(resultat[1]) + 8.0
	_diagnostic(app, gauche, data, faits)
	_encadrement(app, _panneau(page, Rect2(DROITE_X, 0, W - DROITE_X, 776), "SemaineEncadrement"))
	_confie(app, _panneau(page, Rect2(DROITE_X, 792, W - DROITE_X, H - 792), "SemaineConfie"), data, qui)

# --- Pièces ------------------------------------------------------------------------------------------------------------

static func _panneau(parent: Control, zone: Rect2, id: String) -> Panel:
	var p := D.rect(parent, zone, Charte.PANNEAU, 24)
	p.add_theme_stylebox_override("panel", Charte.style_panneau())
	p.name = id
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	return p

static func _police(taille: int) -> int:
	return maxi(C.plancher, C.px(taille))

static func _large(texte: String, taille: int, police: Font = C.DISPLAY) -> float:
	return police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, _police(taille)).x / C.density

## Texte posé par son centre vertical (unités du gabarit).
static func _texte(parent: Control, x: float, centre: float, largeur: float, valeur: String, taille: int, couleur: Color = Charte.IVOIRE, gras: bool = false, droite: bool = false) -> Label:
	var l := C.label(valeur, taille, couleur, true, 800 if gras else 600)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if droite: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	var h := maxf(float(taille) * 1.3, 17.0 / C.density)
	D.place(l, Rect2(x - (largeur if droite else 0.0), centre - h * .5, largeur, h))
	return l

## Pastille d'état : voile et texte de la couleur. Rend sa largeur.
static func _pastille(parent: Control, x: float, centre: float, texte: String, couleur: Color, id: String = "") -> float:
	var largeur := _large(texte.to_upper(), 18, C.BOLD) + 22.0
	var h := maxf(28.0, 17.0 / C.density)
	var fond := D.rect(parent, Rect2(x, centre - h * .5, largeur, h), Color(couleur, .16), 6)
	if not id.is_empty(): fond.name = id
	var l := _texte(fond, 0, h * .5, largeur, texte.to_upper(), 18, couleur, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return largeur

static func _bouton(parent: Control, zone: Rect2, texte: String, id: String, action: Callable, couleur: Color = Charte.IVOIRE, choisi: bool = false, taille: int = 20) -> Button:
	var b := Button.new()
	b.name = id.replace(":", "_")
	b.text = texte
	b.clip_text = true
	b.add_theme_font_override("font", C.DISPLAY)
	b.add_theme_font_size_override("font_size", _police(taille))
	for etat: String in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		var fond: Color = {"hover": Charte.PANNEAU_2, "pressed": Charte.PANNEAU_3, "hover_pressed": Charte.PANNEAU_3}.get(etat, Color.TRANSPARENT)
		if choisi: fond = Color(Charte.OR, .20)
		var s := C.box(fond, Charte.OR if choisi else Color(couleur, .35), Charte.RAYON_PILULE, 4)
		b.add_theme_stylebox_override(etat, s)
	var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_PILULE, 4)
	focus.set_border_width_all(2)
	b.add_theme_stylebox_override("focus", focus)
	for etat: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(etat, couleur)
	b.add_theme_color_override("font_disabled_color", Charte.IVOIRE if choisi else Charte.IVOIRE_3)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.accessibility_name = texte
	b.pressed.connect(action)
	parent.add_child(b)
	var h := C.reach(zone.size.y)
	D.place(b, Rect2(zone.position.x, zone.position.y - (h - zone.size.y) * .5, zone.size.x, h))
	return b

static func _lien(parent: Control, x_droite: float, centre: float, texte: String, id: String, action: Callable) -> Button:
	# Largeur du texte réel du lien (Kit), calée à droite : jamais coupé en « … ».
	return Kit.lien(parent, Rect2(x_droite, centre - 20.0, 0, 40), texte, action, id, 20, true)

## Carte d'option : un bouton entier ; icône, titre, une ligne libre (retour : le calque où la dessiner).
static func _carte(parent: Control, zone: Rect2, id: String, titre: String, icone: String, teinte: Color, choisie: bool, active: bool, action: Callable) -> Button:
	var b := Button.new()
	b.name = id.replace(":", "_")
	Ferme.si(b, not active, "ferme", "", Ferme.ECRAN)
	for etat: String in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		var fond: Color = Charte.PANNEAU_2 if etat in ["hover", "pressed"] else Color.TRANSPARENT
		if choisie: fond = Color(Charte.OR, .12)
		var s := C.box(fond, Charte.OR if choisie else Charte.FILET, Charte.RAYON_CARTE, 0)
		b.add_theme_stylebox_override(etat, s)
	var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_CARTE, 0)
	focus.set_border_width_all(2)
	b.add_theme_stylebox_override("focus", focus)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if active else Control.CURSOR_ARROW
	b.accessibility_name = titre
	b.pressed.connect(action)
	parent.add_child(b)
	D.place(b, zone)
	var boite := D.rect(b, Rect2(12, 14, 44, 44), Color(teinte, .20), 10)
	var image := C.icon(icone, 28, teinte)
	boite.add_child(image)
	D.place(image, Rect2(8, 8, 28, 28))
	var place := zone.size.x - 68.0 - (52.0 if choisie else 8.0)
	var corps := 25
	while corps > 18 and _large(titre, corps, C.EXTRA_BOLD) > place: corps -= 1
	_texte(b, 68, 28, place, titre, corps, Charte.IVOIRE if active or choisie else Charte.IVOIRE_3, true)
	if choisie:
		var coche := D.rect(b, Rect2(zone.size.x - 46, 12, 34, 34), Charte.OR, 17)
		coche.name = "SemaineCoche"
		var signe := C.icon("check", 22, Charte.PANNEAU)
		coche.add_child(signe)
		D.place(signe, Rect2(6, 6, 22, 22))
	return b

## « ★ Conseillé · Nom » : l'avis du staff, jamais l'effet.
static func _avis(parent: Control, x: float, centre: float, nom: String, largeur: float, id: String) -> void:
	var texte := "★ Conseillé" if nom.is_empty() else "★ Conseillé · " + nom
	var l := _texte(parent, x, centre, largeur, texte, 19, Charte.OR, true)
	l.name = id

static func _numero(parent: Control, at: Vector2, i: int, fait: bool) -> void:
	var rond := D.rect(parent, Rect2(at.x, at.y, 56, 56), Color.TRANSPARENT if fait else TEINTES_ETAPES[i], 28, Charte.CONDITION if fait else Color.TRANSPARENT)
	rond.name = "SemaineEtape%d" % (i + 1)
	rond.set_meta("fait", fait)
	var l := _texte(rond, 0, 28, 56, "✓" if fait else str(i + 1), 32, Charte.CONDITION if fait else Charte.PANNEAU, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

## Titre d'étape ; rend l'abscisse libre après le titre.
static func _titre(parent: Control, y: float, texte: String) -> float:
	var l := _texte(parent, X, y + 24.0, _large(texte.to_upper(), 29, C.EXTRA_BOLD) + 8.0, texte.to_upper(), 29, Charte.IVOIRE, true)
	return X + l.size.x / C.density + 12.0

## « MÉDECIN » → « Médecin » (intitulés écrits en capitales dans les données).
static func _casse(texte: String) -> String:
	return texte.substr(0, 1) + texte.substr(1).to_lower() if texte == texte.to_upper() else texte

static func _nom_court(p: Dictionary) -> String:
	var nom := str(p.get("name", ""))
	var coupe := nom.find(" ")
	return nom if coupe < 0 else nom.substr(0, 1) + ". " + nom.substr(coupe + 1)

## Personnes qui portent l'avis et les délégations : adjoint, préparateur, médecin.
static func _porteurs(app: Control) -> Dictionary:
	var par := StaffServices.repartition(app) if not StaffServices.projection(app).is_empty() else {}
	var un := func(cle: String) -> Dictionary:
		var gens: Array = par.get(cle, [])
		return gens[0] if not gens.is_empty() else {}
	return {"adjoint": un.call("assistant"), "preparateur": un.call("fitnessLead"), "medecin": un.call("doctor")}

static func _joueur(app: Control, id: Variant) -> Dictionary:
	for p: Dictionary in app.model.get("squad", []):
		if p.id == id: return p
	return {}

static func _visage(parent: Control, zone: Rect2, p: Dictionary, staff: bool = false) -> void:
	var visage := p.duplicate()
	if staff: visage.portraitRole = "staff"
	var image := G.portrait_lazy(int(p.get("portraitIndex", posmod(str(p.get("id", "")).hash(), 32))) if not staff else 0, C.px(zone.size.x), visage)
	image.custom_minimum_size = Vector2.ZERO
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	D.place(image, zone)

# --- Bandeau du diagnostic ---------------------------------------------------------------------------------------------

static func _diagnostic(app: Control, p: Panel, data: Dictionary, faits: Array[bool]) -> void:
	var d: Dictionary = data.diagnostic
	var titre := "TA SEMAINE EN 5 GESTES"
	_texte(p, MARGE, 56, _large(titre, 36, C.EXTRA_BOLD) + 8.0, titre, 36, Charte.IVOIRE, true)
	var x := MARGE + _large(titre, 36, C.EXTRA_BOLD) + 40.0
	for anneau: Array in [[float(d.mean), "Condition", Charte.CONDITION, "Condition", "Effectif › Condition", vers_condition.bind(app, "Tous")],
			[float(d.morale), "Moral", Charte.MORAL, "Moral", "Vestiaire", func(): app._navigate("Vestiaire")],
			[float(d.trust), "Conseil", Charte.CONFIANCE, "Conseil", "Club › Direction", vers_direction.bind(app)]]:
		var a := Anneau.new()
		a.valeur = anneau[0]
		a.mot = anneau[1]
		a.couleur = anneau[2]
		p.add_child(a)
		D.place(a, Rect2(x, 22, 190, 68))
		LienZone.relier(a, "SupportLien_" + str(anneau[3]), anneau[4], anneau[5])
		x += 200.0
	var comptes := [[int(d.fatigue), "sous 65", Charte.PERTE, "Sous65", "Sous 65"]]
	if d.has("tired"): comptes.append([int(d.tired), "sous 85", Charte.INTENSIF, "Sous85", "Sous 85"])
	for compte: Array in comptes:
		var zone := Control.new()
		p.add_child(zone)
		D.place(zone, Rect2(x, 24, 128, 64))
		_texte(zone, 4, 22, 124, str(compte[0]), 40, compte[2] if int(compte[0]) > 0 else Charte.IVOIRE, true)
		_texte(zone, 4, 52, 124, str(compte[1]).to_upper(), 18, Charte.IVOIRE_2, true)
		LienZone.relier(zone, "SupportLien_" + str(compte[3]), "Effectif · " + str(compte[1]), vers_condition.bind(app, str(compte[4])))
		x += 134.0
	var total := faits.count(true)
	var bilan := _texte(p, GAUCHE - MARGE, 56, 150, "%d / 5 fait" % total, 22, Charte.CONDITION if total == 5 else Charte.IVOIRE_2, true, true)
	bilan.name = "SemaineBilan"

# --- Les cinq gestes ---------------------------------------------------------------------------------------------------
# Chaque étape rend [fait, hauteur].

static func _reunion(app: Control, p: Panel, data: Dictionary, qui: Dictionary, y: float, _liens: Dictionary) -> Array:
	var d: Dictionary = data.diagnostic
	var reunion: Dictionary = data.meeting
	var recu: Variant = reunion.receipt
	var derniere: Variant = reunion.get("lastDecision")
	var courante: bool = derniere is Dictionary and derniere.get("context") == data.context
	var tenue: bool = recu is Dictionary or courante
	var x := _titre(p, y, "Réunir le staff")
	var etat := "Tenue" if tenue else "1 par semaine"
	if not tenue and not reunion.available: etat = _verrou(app)
	_pastille(p, x, y + 24, etat, Charte.CONDITION if tenue else Charte.IVOIRE_2, "SemaineReunionEtat")
	var adjoint: Dictionary = qui.adjoint
	if not adjoint.is_empty():
		var lien := _lien(p, GAUCHE - MARGE, y + 24, "Voir le coordinateur →", "SemaineAdjoint", func(): parler(app, adjoint))
		lien.accessibility_name = "Voir le coordinateur · " + str(adjoint.get("name", ""))
	var largeur := (L - 24.0) / 3.0
	var i := 0
	for option: Dictionary in reunion.options:
		var cle := str(option.key)
		# Un reçu importé de l’ancienne version peut précéder le contexte natif.
		var meme_recu: bool = recu is Dictionary and recu.get("title") == "Réunion de staff : " + str(option.label)
		var appliquee: bool = derniere.get("plan") == cle if courante else meme_recu
		var icone: String = {"recuperation": "heart", "cohesion": "people", "exigence": "target"}.get(cle, "people")
		var teinte: Color = {"recuperation": Charte.RECUPERATION, "cohesion": Charte.MORAL, "exigence": Charte.CONFIANCE}.get(cle, Charte.GRIS_VERT)
		var carte := _carte(p, Rect2(X + i * (largeur + 12.0), y + 52, largeur, H_CARTE), "SupportMeeting_" + cle, str(option.label), icone, teinte, appliquee, reunion.available,
			func(): app._command("staff_meeting", {"context": data.context, "plan": cle}))
		if appliquee and meme_recu: carte.tooltip_text = str(recu.body)
		# Avant d'agir : ni flèche ni chiffre, seulement l'avis du staff.
		if not tenue and str(d.get("recommended", "")) == cle:
			_avis(carte, 68, 76, _nom_court(adjoint) if not adjoint.is_empty() else "", largeur - 76, "SemaineAvisReunion")
		i += 1
	return [tenue, 52.0 + H_CARTE + 8.0]

## Les charges se commandent dans Entraînement (audit du 28/12) : ici, l'état en place et une carte qui y mène.
static func _charges(app: Control, p: Panel, data: Dictionary, qui: Dictionary, y: float, liens: Dictionary) -> Array:
	var seance: Dictionary = data.training.get("session", {})
	var faite: bool = seance.get("status", "pending") == "applied"
	var confiee: bool = data.get("delegation", {}).get("training", false)
	var responsabilites: Variant = app.model.get("clubLife", {}).get("responsabilites")
	var au_kine: bool = responsabilites is Dictionary and responsabilites.get("valeurs", {}).get("charges", false) == true
	var en_place: Dictionary = {}
	var conseil := str(data.get("advice", {}).get("training", ""))
	var conseille: Dictionary = {}
	for plan: Dictionary in data.training.plans:
		if en_place.is_empty() and plan.get("inPlace", false): en_place = plan
		if conseil == str(plan.key): conseille = plan
	var x := _titre(p, y, "Répartir les charges")
	var etat := "Séance faite" if faite else "Au staff" if au_kine else "En place" if not en_place.is_empty() else "Au préparateur" if confiee else "Par joueur"
	var fait := faite or au_kine or confiee or not en_place.is_empty()
	var l_etat := _pastille(p, x, y + 24, etat, Charte.CONDITION if fait else Charte.INTENSIF, "SemaineChargesEtat")
	x += l_etat + 24.0
	for repere: Array in [["repos", Charte.REPOS], ["normal", Charte.NORMAL], ["intensif", Charte.INTENSIF]]:
		D.rect(p, Rect2(x, y + 18, 12, 12), repere[1], 6)
		_texte(p, x + 18, y + 24, _large(str(repere[0]), 18) + 8.0, str(repere[0]), 18, Charte.IVOIRE_2)
		x += _large(str(repere[0]), 18) + 44.0
	_lien(p, GAUCHE - MARGE, y + 24, "Entraînement →", "SemaineGroupes", liens.groupes)
	if not faite and not data.training.available and not data.training.plans.is_empty(): Ferme.etiquette(p, Rect2(x, y + 4, 200, 40), _cle_verrou(app), "SemaineChargesFerme")
	# Ce que chaque joueur fera à la prochaine séance, comme dans les trois listes.
	var parts := [0, 0, 0]
	for joueur: Dictionary in app.model.get("squad", []):
		parts[maxi(0, IntensiteAuto.MODES.find(IntensiteAuto.intensite(app, joueur)))] += 1
	var titre := str(en_place.get("label", "Joueur par joueur"))
	var carte := _carte(p, Rect2(X, y + 52, L, H_CARTE), "SemaineChargesCarte", titre, "train", Charte.NORMAL, false, true, liens.groupes)
	carte.accessibility_name = "Charges : %s · %d repos, %d normal, %d intensif · ouvrir l'Entraînement" % [titre, parts[0], parts[1], parts[2]]
	var total := maxi(1, parts[0] + parts[1] + parts[2])
	var xb := 68.0
	var couleurs := [Charte.REPOS, Charte.NORMAL, Charte.INTENSIF]
	for k in 3:
		var l_part: float = (L - 88.0) * float(parts[k]) / float(total)
		if l_part > 0: D.rect(carte, Rect2(xb, 52, maxf(0.0, l_part - 2.0), 10), couleurs[k], 3)
		xb += l_part
	_texte(carte, 68, 82, 440, "%d repos · %d normal · %d intensif" % parts, 19, Charte.IVOIRE_2)
	if not conseille.is_empty() and not bool(conseille.get("inPlace", false)):
		_avis(carte, 540, 82, str(conseille.label), L - 560, "SemaineAvisCharges")
	return [fait, 52.0 + H_CARTE + 8.0]

static func _infirmerie(app: Control, p: Panel, data: Dictionary, qui: Dictionary, y: float, liens: Dictionary) -> Array:
	var medical: Dictionary = data.medical
	var commotions: Array = medical.get("commotions", [])
	var suivis: Array = medical.players
	var confie: bool = data.get("delegation", {}).get("medical", false)
	var a_traiter := suivis.filter(func(j: Dictionary): return str(j.get("stage", "")) == "reprise" or not j.get("chosen", false)).size()
	var total := suivis.size() + commotions.size()
	var x := _titre(p, y, "Infirmerie")
	var etat := "Personne" if total == 0 else "%d à suivre" % total
	var l_etat := _pastille(p, x, y + 24, etat, Charte.CONDITION if total == 0 else Charte.PERTE, "SemaineInfirmerieEtat")
	if confie: _pastille(p, x + l_etat + 10.0, y + 24, "Au médecin", Charte.CONDITION, "SemaineInfirmerieConfiee")
	if not medical.available and total > 0: Ferme.etiquette(p, Rect2(x + l_etat + 24.0 + (_large("AU MÉDECIN", 18, C.BOLD) + 32.0 if confie else 0.0), y + 4, 200, 40), _cle_verrou(app), "SemaineInfirmerieFerme")
	_lien(p, GAUCHE - MARGE, y + 24, "Cellule médicale →", "SemaineCellule", liens.medical)
	var yr := y + 52.0
	var montres := 0
	var medecin: Dictionary = qui.medecin
	for c: Dictionary in commotions:
		if montres >= 3: break
		_ligne_joueur(app, p, yr, c.id, "Soin")
		_pastille(p, X + 420, yr + H_RANG * .5, "Commotion · retour %s" % _date(c.retour), Charte.PERTE)
		yr += H_RANG
		montres += 1
	for j: Dictionary in suivis:
		if montres >= 3: break
		var id: Variant = j.id
		_ligne_joueur(app, p, yr, id, "Soin")
		var blesse := int(j.injury) > 0
		# Pastille et forme serrées contre le nom : les trois choix de soin gardent leur libellé entier à 1280 × 720.
		_pastille(p, X + 375, yr + H_RANG * .5, "%d sem." % int(j.injury) if blesse else "Reprise", Charte.PERTE if blesse else Charte.INTENSIF)
		_texte(p, X + 475, yr + H_RANG * .5, 160, "cond. %d · ch. %d" % [roundi(float(j.condition)), roundi(float(j.fatigue))], 18, Charte.IVOIRE_2)
		var choix: Array = []
		if blesse:
			for protocole: Dictionary in medical.protocols:
				var cle := str(protocole.key)
				choix.append({"id": "SemaineSoin_%s_%s" % [id, cle], "texte": str(protocole.label), "actif": j.get("chosen", false) and cle == str(j.protocol),
					"conseil": cle == str(data.get("advice", {}).get("medical", "")), "bulle": str(protocole.description), "couleur": Charte.IVOIRE,
					"action": func(): app._command("medical_protocol", {"context": data.context, "id": id, "protocol": cle})})
		else:
			for retour: Array in [["progressif", "Reprise progressive", Charte.IVOIRE], ["complet", "Retour complet à risque", Charte.PERTE]]:
				var cle := str(retour[0])
				choix.append({"id": "SemaineRetour_%s_%s" % [id, cle], "texte": str(retour[1]), "actif": false,
					"conseil": cle == str(data.get("advice", {}).get("medicalReturn", "")), "bulle": "", "couleur": retour[2],
					"action": func(): app._command("medical_return", {"context": data.context, "id": id, "choice": cle})})
		var l_choix := 242.0
		var xc := GAUCHE - MARGE - choix.size() * (l_choix + 8.0) + 8.0
		for c: Dictionary in choix:
			var marque := "✓ " if c.actif else "★ " if c.conseil else ""
			var b := _bouton(p, Rect2(xc, yr + 11, l_choix, 44), marque + str(c.texte), c.id, c.action, c.couleur, c.actif, 19)
			Ferme.si(b, not medical.available, _cle_verrou(app), "Suivi indisponible cette semaine", Ferme.ECRAN)
			var bulle := str(c.bulle)
			if c.conseil: bulle = ("Conseillé · " + str(medecin.get("name", "le médecin"))) + ("\n" + bulle if not bulle.is_empty() else "")
			b.tooltip_text = bulle if medical.available else ""
			xc += l_choix + 8.0
		yr += H_RANG
		montres += 1
	if montres == 0:
		_texte(p, X, yr + H_RANG * .5, L, "Aucun joueur à suivre", 22, Charte.IVOIRE_2, true)
		yr += H_RANG
	return [confie or a_traiter == 0, yr - y + 6.0]

static func _ligne_joueur(app: Control, p: Panel, y: float, id: Variant, prefixe: String) -> void:
	var j := _joueur(app, id)
	_visage(p, Rect2(X, y + 9, 48, 48), j)
	var nom := Kit.nom(app, p, Rect2(X + 60, y + 1, 300, 30), str(j.get("name", id)), str(id), "Semaine%sNom_%s" % [prefixe, str(id).replace(":", "_")], Charte.IVOIRE, 21)
	nom.clip_text = true
	_texte(p, X + 60, y + 50, 300, str(j.get("pos", "")), 18, Charte.IVOIRE_2)

static func _briefing(app: Control, p: Panel, data: Dictionary, qui: Dictionary, y: float, liens: Dictionary) -> Array:
	var b: Dictionary = data.briefing
	var confie: bool = data.get("delegation", {}).get("briefing", false)
	var manuel: bool = b.get("manual", false)
	var fait: bool = not b.available or manuel or confie
	var x := _titre(p, y, "Briefing du match")
	if b.available:
		var etat := "Choisi" if manuel else "Au staff" if confie else "À choisir"
		x += _pastille(p, x, y + 24, etat, Charte.CONDITION if fait else Charte.INTENSIF, "SemaineBriefingEtat") + 16.0
		var affiche := _adversaire(app)
		if b.evidence is Dictionary:
			var lecture := _texte(p, x, y + 24, GAUCHE - MARGE - x - 220.0, "%s · avants %+d · passe/vitesse %+d · danger %+d" % [affiche, int(b.evidence.pack), int(b.evidence.backs), int(b.evidence.danger)], 20, Charte.IVOIRE_2)
			lecture.name = "SemaineBriefingLecture"
			lecture.mouse_filter = Control.MOUSE_FILTER_STOP
		_lien(p, GAUCHE - MARGE, y + 24, "Dossier adverse →", "SemaineDossier", liens.dossier)
	else:
		_pastille(p, x, y + 24, "Pas de match", Charte.IVOIRE_2, "SemaineBriefingEtat")
	var largeur := (L - 36.0) / 4.0
	var i := 0
	var adjoint: Dictionary = qui.adjoint
	for plan: Dictionary in b.plans:
		var cle := str(plan.key)
		var icone: String = {"neutre": "globe", "pack": "shield", "espaces": "arrow", "couverture": "target"}.get(cle, "tactic")
		var teinte: Color = {"neutre": Charte.IVOIRE, "pack": Charte.MORAL, "espaces": Charte.CONDITION, "couverture": Charte.CONFIANCE}.get(cle, Charte.GRIS_VERT)
		var choisie: bool = b.available and (manuel or confie) and str(b.selected) == cle
		var carte := _carte(p, Rect2(X + i * (largeur + 12.0), y + 52, largeur, H_CARTE), "SupportBriefing_" + cle, str(plan.label), icone, teinte, choisie, b.available,
			func(): app._command("strategic_briefing", {"context": data.context, "fixture": b.fixture, "plan": cle}))
		carte.tooltip_text = str(plan.desc)
		if b.available and str(data.get("advice", {}).get("briefing", "")) == cle:
			_avis(carte, 14, 82, _nom_court(adjoint) if not adjoint.is_empty() else "", largeur - 22, "SemaineAvisBriefing")
		i += 1
	return [fait, 52.0 + H_CARTE + 8.0]

## Adversaire de la rencontre à préparer.
static func _adversaire(app: Control) -> String:
	var rencontre := P.next_fixture(app.model)
	for cote: String in ["home", "away"]:
		var club: Variant = rencontre.get(cote)
		if club is Dictionary and club.get("id") != app.model.get("club", {}).get("id"): return G.club_name(club)
	return ""

## Demandes en cours : accords à signer puis fins de contrat de la saison.
static func _agents(app: Control, p: Panel, data: Dictionary, _qui: Dictionary, y: float, liens: Dictionary) -> Array:
	var demandes: Array = []
	var vus := {}
	for talk: Dictionary in data.agents.talks:
		if talk.status in ["ready", "counter"]:
			demandes.append({"id": talk.id, "talk": talk})
			vus[talk.id] = true
	var saison := int(data.context.season)
	for joueur: Dictionary in data.agents.players:
		if not vus.has(joueur.id) and joueur.get("contractEnd") != null and int(joueur.contractEnd) <= saison:
			demandes.append({"id": joueur.id, "talk": null, "fin": joueur.contractEnd})
	var x := _titre(p, y, "Agents")
	_pastille(p, x, y + 24, "Aucune demande" if demandes.is_empty() else "%d demande%s" % [demandes.size(), "s" if demandes.size() > 1 else ""], Charte.CONDITION if demandes.is_empty() else Charte.INTENSIF, "SemaineAgentsEtat")
	_lien(p, GAUCHE - MARGE, y + 24, "Toutes les demandes →", "SemaineDemandes", liens.agents)
	var yr := y + 52.0
	for i in mini(3, demandes.size()):
		var demande: Dictionary = demandes[i]
		var id: Variant = demande.id
		_ligne_joueur(app, p, yr, id, "Agent")
		var cle := str(id).replace(":", "_")
		if demande.talk != null:
			var talk: Dictionary = demande.talk
			_pastille(p, X + 420, yr + H_RANG * .5, ("Accord" if talk.status == "ready" else "Contre-offre") + " · %d an%s" % [int(talk.years), "s" if int(talk.years) > 1 else ""], Charte.CONDITION if talk.status == "ready" else Charte.INTENSIF)
			_bouton(p, Rect2(GAUCHE - MARGE - 400, yr + 11, 260, 44), "Examiner la signature", "SemaineSigner_" + cle, liens.signer.bind(talk), Charte.OR)
		else:
			_pastille(p, X + 420, yr + H_RANG * .5, "Fin de contrat", Charte.INTENSIF)
			_bouton(p, Rect2(GAUCHE - MARGE - 340, yr + 11, 200, 44), "Négocier", "SemaineNegocier_" + cle, func(): app.SquadViews.contract(app, _joueur(app, id), false), Charte.OR)
		_bouton(p, Rect2(GAUCHE - MARGE - 128, yr + 11, 128, 44), "Fiche", "SemaineFiche_" + cle, func(): app.navigation_controller.open_entity({"kind": "player", "id": str(id)}))
		yr += H_RANG
	if demandes.is_empty():
		_texte(p, X, yr + H_RANG * .5, L, "Aucune prolongation en attente", 22, Charte.IVOIRE_2, true)
		yr += H_RANG
	return [demandes.is_empty(), yr - y]

# --- Colonne du staff --------------------------------------------------------------------------------------------------

static func _encadrement(app: Control, p: Panel) -> void:
	var largeur := W - DROITE_X
	var gens: Array = StaffServices.membres(app)
	_texte(p, MARGE, 40, 420, "L’ENCADREMENT", 30, Charte.IVOIRE, true)
	_texte(p, largeur - MARGE, 40, 220, "%d en poste" % gens.size(), 19, Charte.IVOIRE_2, false, true)
	# Ceux qu'on peut recevoir cette semaine d'abord, puis les adjoints, médecins et préparateurs.
	var Panneau: Script = load("res://ui/conversation_panneau.gd")
	var qui := _porteurs(app)
	var premiers: Array = [qui.adjoint, qui.preparateur, qui.medecin].filter(func(x: Dictionary): return not x.is_empty())
	var ordre: Array = premiers.duplicate()
	for g: Dictionary in gens:
		if not ordre.any(func(o: Dictionary): return o.get("id") == g.get("id")): ordre.append(g)
	var h := 62.0
	for i in mini(10, ordre.size()):
		var g: Dictionary = ordre[i]
		var y := 68.0 + i * h
		D.line(p, Vector2(MARGE, y), Vector2(largeur - MARGE, y), Charte.FILET)
		var cle := str(g.get("id", "")).validate_node_name()
		var ligne := Button.new()
		ligne.name = "SemaineStaff_" + cle
		Kit.styler_ligne(ligne, Color.TRANSPARENT)
		p.add_child(ligne)
		D.place(ligne, Rect2(12, y + 2, 356, h - 4))
		StaffServices._lier(app, ligne, g)
		_visage(ligne, Rect2(12, 5, 48, 48), g, true)
		_texte(ligne, 70, 15, 282, str(g.get("name", "—")), 21, Charte.IVOIRE, true)
		_texte(ligne, 70, 45, 282, _casse(str(g.get("roleLabel", g.get("role", "Encadrement")))), 17, Charte.IVOIRE_2)
		StaffServices._lettre(p, 376, y + h * .5, g, 36, "SemaineLettre_" + cle)
		if g.get("contractEnd") != null: _texte(p, 422, y + h * .5, 96, "fin " + G.contract_year(g.contractEnd), 17, Charte.IVOIRE_2)
		var d: Dictionary = Panneau.discussion_staff(app.model, g)
		var courante: Dictionary = Panneau.courante_staff(app.model)
		var reprise: bool = not courante.is_empty() and not bool(courante.get("fini", false)) and Panneau.meme_staff(courante, g)
		if reprise or not d.is_empty():
			_bouton(p, Rect2(largeur - MARGE - 168, y + 10, 118, 42), "Reprendre" if reprise else "Discuter", "SemaineDiscuter_" + cle, func(): parler(app, g), Charte.OR, false, 19)
		var plus := _bouton(p, Rect2(largeur - MARGE - 42, y + 10, 42, 42), "…", "SemaineFicheStaff_" + cle, func(): pass, Charte.IVOIRE_2)
		StaffServices._lier(app, plus, g)
		plus.tooltip_text = "Fiche · " + str(g.get("name", ""))
	_liens_staff(app, p, gens, largeur)

static func _liens_staff(app: Control, p: Panel, gens: Array, largeur: float) -> void:
	var vie: Dictionary = app.model.get("clubLife", {})
	var lecture: Dictionary = app.StaffViews.reading(app)
	var tableau := func(onglet: int):
		lecture.navigation_id = ""
		lecture.tab = onglet; lecture.page = 0; lecture.search = ""; lecture.scroll = 0
		app.management_ui.erase("club_page")
		app.management_ui["staff_services_vue"] = "tous"
		app._navigate("Staff")
	var liens: Array = [["SemaineToutStaff", "Tout le staff (%d) →" % gens.size(), tableau.bind(0)]]
	var carriere: Dictionary = vie.get("staffCareer", {})
	if carriere.get("active", false): liens.append(["SemaineCandidats", "Candidats · %d →" % carriere.get("candidates", []).size(), tableau.bind(1)])
	var Pages: Script = load("res://ui/immersive08/club_pages.gd")
	if vie.get("staffMentoring", {}).get("available", false): liens.append(["SemaineMentorat", "Mentorat →", func(): Pages.ouvrir(app, "mentorat")])
	if vie.get("staffEmployment", {}).get("enabled", false): liens.append(["SemaineBudgetStaff", "Budget →", func(): Pages.ouvrir(app, "engagements")])
	var taille := 18
	var total: float = liens.reduce(func(n: float, l: Array): return n + Kit.largeur(str(l[1]), taille) + 12.0, 0.0)
	while taille > 14 and total > largeur - 2.0 * MARGE:
		taille -= 1
		total = liens.reduce(func(n: float, l: Array): return n + Kit.largeur(str(l[1]), taille) + 12.0, 0.0)
	var ecart := clampf((largeur - 2.0 * MARGE - total) / maxf(1.0, liens.size() - 1.0), 0.0, 40.0)
	var x := MARGE
	for l: Array in liens:
		var lien := Kit.lien(p, Rect2(x, 712, 0, 44), l[1], l[2], l[0], taille)
		x += lien.size.x / C.density + ecart

static func _confie(app: Control, p: Panel, data: Dictionary, qui: Dictionary) -> void:
	var largeur := W - DROITE_X
	_texte(p, MARGE, 36, 420, "CONFIÉ AU STAFF", 30, Charte.IVOIRE, true)
	var delegation: Dictionary = data.get("delegation", {})
	var mode := FeuilleMatch.mode(app)
	var composition: bool = mode == "staff" if mode != "historique" else bool(app.model.get("decisions", {}).get("delegation", {}).get("lineup", false))
	var bloquee: bool = not app._live().is_empty() or app.model.meta.get("phase") == "ended"
	if bloquee: Ferme.entete(p, Rect2(400, 16, 220, 40), Ferme.periode(app), "SemaineConfieFerme")
	var lignes := [
		["training", "Séances de la semaine", qui.preparateur, bool(delegation.get("training", false)), "set_delegation"],
		["medical", "Suivi médical", qui.medecin, bool(delegation.get("medical", false)), "support_delegate"],
		["briefing", "Briefing du match", qui.adjoint, bool(delegation.get("briefing", false)), "support_delegate"],
		["lineup", "Composition", qui.adjoint, composition, "set_delegation"],
	]
	var h := (H - 792.0 - 68.0 - 8.0) / 4.0
	for i in lignes.size():
		var ligne: Array = lignes[i]
		var y := 68.0 + i * h
		D.line(p, Vector2(MARGE, y), Vector2(largeur - MARGE, y), Charte.FILET)
		var cle := str(ligne[0])
		var allume: bool = ligne[3]
		var b := Bascule.new()
		b.name = "SemaineConfier_" + cle
		b.allume = allume
		Ferme.si(b, bloquee, Ferme.periode(app), "", Ferme.ECRAN)
		for etat: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]: b.add_theme_stylebox_override(etat, StyleBoxEmpty.new())
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.accessibility_name = "%s · %s" % [ligne[1], "confié au staff" if allume else "à toi"]
		p.add_child(b)
		D.place(b, Rect2(MARGE, y + (h - 52.0) * .5, 58, 52))
		var charge := {"key": cle, "enabled": not allume}
		if str(ligne[4]) == "support_delegate": charge["context"] = data.context
		var commande := str(ligne[4])
		b.pressed.connect(func(): app._command(commande, charge.duplicate()))
		_texte(p, MARGE + 76, y + h * .5, 330, str(ligne[1]), 22, Charte.IVOIRE, true)
		var porteur: Dictionary = ligne[2]
		var nom := _nom_court(porteur) if not porteur.is_empty() else ""
		if cle == "lineup" and mode == "vides": nom = "Absents seulement"
		_texte(p, largeur - MARGE, y + h * .5, 250, nom, 19, Charte.IVOIRE if allume else Charte.IVOIRE_3, false, true)

# --- Destinations ------------------------------------------------------------------------------------------------------

## Entretien avec le membre s'il peut être reçu, sinon sa fiche.
static func parler(app: Control, g: Dictionary) -> void:
	var Panneau: Script = load("res://ui/conversation_panneau.gd")
	var d: Dictionary = Panneau.discussion_staff(app.model, g)
	var courante: Dictionary = Panneau.courante_staff(app.model)
	var reprise: bool = not courante.is_empty() and not bool(courante.get("fini", false)) and Panneau.meme_staff(courante, g)
	if reprise: Panneau.parler_staff(app, str(courante.get("staffId", "")), str(courante.get("sujet", "")), str(courante.get("role", "")))
	elif not d.is_empty(): Panneau.parler_staff(app, str(d.get("staffId", "")), str(d.get("sujet", "")), str(d.get("role", "")))
	else: app.navigation_controller.open_entity({"kind": "staff", "id": str(g.get("id", ""))})

## Effectif, onglet Condition, filtré sur la forme demandée (« Sous 65 », « Sous 85 » ou « Tous »).
static func vers_condition(app: Control, filtre: String) -> void:
	if not app.management_ui.get("roster") is Dictionary: app.management_ui.roster = Etat.defaults()
	var etat: Dictionary = app.management_ui.roster
	etat.immersive_tab = 1
	etat.family = filtre
	etat.contract = "Tous"
	etat.available = "Tous"
	etat.position = "Tous"
	etat.search = ""
	etat.scroll = 0
	app.roster_filter = filtre
	app._navigate("Effectif")

static func vers_direction(app: Control) -> void:
	app.management_ui.erase("club_page")
	app._navigate("Stratégie")

static func _date(iso: Variant) -> String:
	var t := str(iso)
	return t.substr(8, 2) + "/" + t.substr(5, 2) if t.length() == 10 else t

## Même raison que `_verrou`, en clé du vocabulaire commun (ui/ferme.gd).
static func _cle_verrou(app: Control) -> String:
	if not app._live().is_empty(): return "match"
	if app.model.meta.get("trained", false): return "seance_faite"
	if app.model.meta.get("phase", "league") == "ended": return "saison_finie"
	return "hors_saison" if app.model.meta.get("phase", "league") != "league" else "indisponible"

static func _verrou(app: Control) -> String:
	if not app._live().is_empty(): return "Match en cours"
	if app.model.meta.get("trained", false): return "Séance faite"
	if app.model.meta.get("phase", "league") != "league": return "Hors championnat"
	return "Indisponible"
