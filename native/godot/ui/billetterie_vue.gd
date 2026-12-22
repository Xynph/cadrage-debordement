extends RefCounted
## Club › Direction › Supporters, bloc Billetterie, sous le plan du stade (maquette B choisie par Léo le 08/12/2026) :
## - en tête, le responsable de la billetterie (visage, nom, note en lettre) et la bascule « Billetterie confiée » ;
## - trois lignes : Billet, Abonnement saison, Grosse affiche ; icône colorée, prix en gros, − / curseur (repère du conseil
##   du responsable) / +, puis SON AVIS en un mot sur le prix en place.
## Un clic choisit et valide. Aucune flèche ni chiffre qui annonce l'effet d'un prix avant de le choisir.
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/carnet_skin.gd")
const C = preload("res://ui/immersive08/components.gd")
const Tuile = preload("res://ui/tuile_choix.gd")
const LienZone = preload("res://ui/lien_zone.gd")
const Visuel = preload("res://ui/strategy_visuals.gd")
const Ferme = preload("res://ui/ferme.gd")

const ABONNES := Color("a88bd6")   ## violet : abonnés
## Une couleur franche par donnée, la même partout sur l'écran Stratégie (fenêtre « Le public » comprise) : billet bleu,
## grosse affiche orange, abonnés violet (calendrier, jamais le cœur de l'humeur), humeur selon son signe.
const BILLET := Color("5b9bd5")
const AFFICHE := Color("e0a04a")
const ICONE_ABONNES := "calendar"
const LIGNES := [
	["base", "Billet", "money", Color("5b9bd5")],
	["abonnement", "Abonnement saison", ICONE_ABONNES, Color("a88bd6")],
	["affiche", "Grosse affiche", "star", Color("e0a04a")],
]

## Couleur de l'effet du public sur l'humeur : vert s'il monte, orange s'il baisse, gris-vert à l'équilibre.
static func teinte_humeur(humeur: int) -> Color:
	return Visuel.VERT if humeur > 0 else Visuel.ORANGE if humeur < 0 else Charte.GRIS_VERT

## Piste d'un prix : rail, remplissage à la couleur de la ligne, poignée au prix choisi, repère vertical du conseil.
## Un clic sur la piste choisit le prix à cet endroit ; un clic sur le repère applique le conseil.
class Piste extends Control:
	var minimum := 1
	var maximum := 100
	var pas := 1
	var prix := 1
	var conseil := -1
	var choisir: Callable
	var actif := true
	var teinte := Charte.CREME
	func _init(mini: int, maxi: int, p: int, valeur: int, avis: int, action: Callable, peut: bool, couleur: Color = Charte.CREME) -> void:
		minimum = mini; maximum = maxi; pas = maxi(1, p); prix = valeur; conseil = avis; choisir = action; actif = peut; teinte = couleur
		custom_minimum_size = Vector2(C.px(200), maxf(28.0, float(C.px(48))))
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if peut else Control.CURSOR_ARROW
		if avis > 0: tooltip_text = "Conseil · " + G.euros(avis)
	func _x(valeur: int) -> float:
		return 14.0 + (size.x - 28.0) * clampf(float(valeur - minimum) / maxf(1.0, float(maximum - minimum)), 0.0, 1.0)
	func _draw() -> void:
		var y := size.y / 2.0
		var haut := maxf(5.0, float(C.px(10)))
		var rail := StyleBoxFlat.new()
		rail.bg_color = Charte.PANNEAU_3
		rail.set_corner_radius_all(int(haut / 2.0))
		draw_style_box(rail, Rect2(14.0, y - haut / 2.0, maxf(0.0, size.x - 28.0), haut))
		var xp := _x(prix)
		rail.bg_color = teinte
		draw_style_box(rail, Rect2(14.0, y - haut / 2.0, maxf(0.0, xp - 14.0), haut))
		if conseil > 0:
			var xc := _x(conseil)
			draw_rect(Rect2(xc - 1.5, y - haut * 1.5, 3.0, haut * 3.0), Charte.CREME)
		var rayon := maxf(7.0, float(C.px(14)))
		draw_circle(Vector2(xp, y), rayon, teinte)
		draw_circle(Vector2(xp, y), rayon - maxf(2.0, float(C.px(4))), Charte.CREME)
	func valeur_en(x: float) -> int:
		var t := clampf((x - 14.0) / maxf(1.0, size.x - 28.0), 0.0, 1.0)
		var v := minimum + roundi(t * (maximum - minimum) / pas) * pas
		return clampi(v, minimum, maximum)
	## Un clic : près du repère (±16 px), le conseil ; ailleurs, le prix sous le pointeur.
	func cliquer(x: float) -> void:
		if not actif: return
		if conseil > 0 and absf(x - _x(conseil)) <= 16.0:
			choisir.call(conseil)
		else:
			var v := valeur_en(x)
			if v != prix: choisir.call(v)
	func cliquer_conseil() -> void:
		if actif and conseil > 0: choisir.call(conseil)
	func _gui_input(evenement: InputEvent) -> void:
		if evenement is InputEventMouseButton and evenement.button_index == MOUSE_BUTTON_LEFT and not evenement.pressed:
			accept_event()
			cliquer(evenement.position.x)

static func _texte(valeur: String, taille: int, couleur: Color, gras: bool = false) -> Label:
	var l := C.label(valeur, taille, couleur, true, 700 if gras else 500)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

## Avis du responsable sur le prix en place, en un mot, lu face à SON conseil (jamais l'effet calculé par le moteur).
static func avis(prix: int, conseil: int) -> Array:
	if conseil <= 0: return ["—", Charte.GRIS_VERT]
	var ecart := float(prix) / float(conseil)
	if ecart >= 1.2: return ["Trop cher", Charte.PERTE]
	if ecart >= 1.06: return ["Un peu cher", Charte.INTENSIF]
	if ecart > 0.94: return ["Juste", Charte.GAIN]
	if ecart > 0.8: return ["Un peu bas", Charte.INTENSIF]
	return ["Trop bas", Charte.PERTE]

## Le bloc entier. f : fans du modèle ; envoyer(commande, données) : commande du moteur ; ouvrir_staff : fiche du staff.
static func construire(parent: Container, f: Dictionary, locked: bool, envoyer: Callable, ouvrir_staff: Callable) -> void:
	var t: Dictionary = f.get("ticketing", {})
	var prix: Dictionary = t.get("prices", {})
	var conseils: Variant = t.get("advice")
	var pistes: Dictionary = t.get("ranges", {})
	var staff: Variant = t.get("estimatedBy")
	var tete := C.h(14)
	parent.add_child(tete)
	var picto := Visuel.picto("money", 28, Charte.IVOIRE_2)
	tete.add_child(picto)
	tete.add_child(_texte("BILLETTERIE", 30, Charte.IVOIRE, true))
	var espace := Control.new()
	C.fill(espace)
	tete.add_child(espace)
	if staff is Dictionary:
		var carte := C.h(10)
		var fiche: Dictionary = (staff.get("person", {}) as Dictionary).duplicate(true)
		fiche.portraitRole = "staff"
		if not fiche.has("name"): fiche.name = str(staff.get("name", ""))
		var photo := G.portrait(0, C.px(58), fiche)
		photo.name = "BilletterieVisage"
		photo.custom_minimum_size = Vector2(C.px(56), C.px(64))
		photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		carte.add_child(photo)
		var mots := C.v(0)
		mots.alignment = BoxContainer.ALIGNMENT_CENTER
		mots.add_child(_texte(str(staff.get("name", "")), 22, Charte.CREME, true))
		var note: String = load("res://ui/notation_staff.gd").texte_note(load("res://ui/conversation_fiche.gd").lettre_staff(staff.get("level")))
		var role := C.h(6)
		role.add_child(_texte("Responsable billetterie", 18, Charte.GRIS_VERT))
		role.add_child(_texte("· " + note, 18, Charte.REPOS, true))
		mots.add_child(role)
		carte.add_child(mots)
		tete.add_child(LienZone.relier(carte, "BilletterieResponsable", "Staff", ouvrir_staff))
		var delegue := bool(t.get("delegated", false))
		tete.add_child(_bascule(delegue, locked, func(): envoyer.call("club_ticket_delegate", {"delegue": not delegue})))
	for ligne: Array in LIGNES:
		var kind: String = ligne[0]
		var couleur: Color = ligne[3]
		var valeur := int(prix.get(kind, 0))
		var r: Dictionary = pistes.get(kind, {"min": 1, "max": maxi(2, valeur * 3), "step": 1})
		var pas := int(r.get("step", 1))
		var conseil := int(conseils.get(kind, -1)) if conseils is Dictionary else -1
		var rangee := C.h(14)
		rangee.name = "Billetterie_" + kind
		parent.add_child(rangee)
		var pastille := PanelContainer.new()
		pastille.add_theme_stylebox_override("panel", Charte.sans_ombre(C.box(Color(couleur, 0.22), Color.TRANSPARENT, Charte.RAYON_PILULE, 7)))
		pastille.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pastille.add_child(Visuel.picto(str(ligne[2]), 26, couleur))
		rangee.add_child(pastille)
		var nom := _texte(str(ligne[1]), 23, Charte.CREME, true)
		nom.custom_minimum_size.x = C.px(210)
		rangee.add_child(nom)
		var montant := _texte(G.euros(valeur), 36, couleur, true)
		montant.name = "BilletPrix_" + kind
		montant.custom_minimum_size.x = C.px(120)
		montant.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		rangee.add_child(montant)
		var choisir := func(v: int): envoyer.call("club_ticket_price", {"kind": kind, "prix": v})
		# − / + au moins aussi larges que hauts (≥ 24 px affichés à 1280 × 720).
		var moins := Tuile.pilule("−", "BilletMoins_" + kind, not locked and valeur > pas, "", func(): choisir.call(maxi(1, valeur - pas)))
		moins.custom_minimum_size.x = maxf(moins.custom_minimum_size.y, float(C.px(C.reach(52))))
		if locked: Ferme.si(moins, true, "ferme", "", Ferme.ECRAN)
		rangee.add_child(moins)
		var piste := Piste.new(int(r.get("min", 1)), int(r.get("max", 100)), pas, valeur, conseil, choisir, not locked, couleur)
		piste.name = "BilletPiste_" + kind
		rangee.add_child(piste)
		var plus := Tuile.pilule("+", "BilletPlus_" + kind, not locked, "", func(): choisir.call(valeur + pas))
		plus.custom_minimum_size.x = moins.custom_minimum_size.x
		if locked: Ferme.si(plus, true, "ferme", "", Ferme.ECRAN)
		rangee.add_child(plus)
		var jugement := avis(valeur, conseil)
		var mot := _texte(str(jugement[0]).to_upper(), 20, jugement[1], true)
		mot.name = "BilletAvis_" + kind
		mot.custom_minimum_size.x = C.px(160)
		mot.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		rangee.add_child(mot)

## Bascule « Billetterie confiée » : interrupteur dessiné (allumé vert, éteint gris) et son mot ; un clic l'inverse.
class Interrupteur extends Control:
	var allume := false
	func _init(etat: bool) -> void:
		allume = etat
		custom_minimum_size = Vector2(C.px(60), C.px(32))
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
	func _draw() -> void:
		var fond := StyleBoxFlat.new()
		fond.bg_color = Color("32644b") if allume else Color("3a4644")
		fond.border_color = Color("b6d6b6") if allume else Color("abb7b1")
		fond.set_border_width_all(2)
		fond.set_corner_radius_all(int(size.y / 2.0))
		draw_style_box(fond, Rect2(Vector2.ZERO, size))
		var r := size.y / 2.0
		draw_circle(Vector2(size.x - r if allume else r, r), r * 0.72, Color("f2ecdc"))

static func _bascule(delegue: bool, locked: bool, action: Callable) -> Button:
	var b := Button.new()
	b.name = "BilletterieConfier"
	b.toggle_mode = true
	b.button_pressed = delegue
	Ferme.si(b, locked, "ferme", "", Ferme.ECRAN)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(C.px(330), maxf(28.0, float(C.px(56))))
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for etat in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var s := C.box(Charte.VERT_FRANC if delegue else Charte.NOIR_PANNEAU, Charte.VERT_CLAIR if delegue else Charte.FILET, Charte.RAYON_PILULE, 12)
		s.set_border_width_all(2)
		if etat == "focus": s.draw_center = false
		b.add_theme_stylebox_override(etat, s)
	var rangee := C.h(12)
	rangee.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rangee.offset_left = C.px(14); rangee.offset_right = -C.px(14)
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rangee.add_child(Interrupteur.new(delegue))
	var mot := _texte("Billetterie confiée" if delegue else "Confier la billetterie", 21, Charte.CREME, true)
	rangee.add_child(mot)
	b.add_child(rangee)
	b.pressed.connect(action)
	return b
