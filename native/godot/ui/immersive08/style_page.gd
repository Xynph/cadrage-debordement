extends RefCounted
## Effectif › Style de jeu (maquette A validée par Léo le 07/12/2026) : quatre bandeaux de style avec la lettre du XV
## titulaire (clic = sa colonne en avant), puis une ligne par poste : titulaire(s) et doublure, Atout / Correct / Manque
## dans chaque style, qualités en pastilles dans la colonne en avant, « Recruter » sur ses manques (recherche du
## recruteur sur ce poste, comme le Planificateur). Calculs : ui/style_lecture.gd. Ni chiffre ni phrase.
const S = preload("res://ui/style_lecture.gd")
const Notation = preload("res://ui/notation_staff.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const Charte = preload("res://ui/charte.gd")
const Plan = preload("res://ui/immersive08/planificateur.gd")
const PersonName = preload("res://ui/person_name.gd")
const Rapport = preload("res://ui/immersive08/rapport_recruteur.gd")
const CarteSurvol = preload("res://ui/carte_joueur_survol.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")

const CLE := "style_vue"
const LARGEUR := 2248.0
const Y_BANDEAUX := 190.0
const H_BANDEAU := 88.0
const Y_TABLE := 292.0
const H_ENTETE := 44.0
const HAUTEUR_MIN := 1180.0
const ETATS := {"atout": ["▲", "ATOUT", Color("57d98a")], "correct": ["=", "CORRECT", Color("b9c4bf")], "manque": ["▼", "MANQUE", Color("ff6b66")], "inconnu": ["", "—", Color("7f8c87")]}

## Style mis en avant : celui choisi, sinon le style du plan de jeu. Le choix tombe dès que le plan change.
static func choisi(app: Control) -> String:
	var plan := S.plan(app.model)
	var choix: Variant = app.management_ui.roster.get(CLE)
	if choix is Dictionary and str(choix.get("plan", "")) == plan: return str(S.style(str(choix.get("id", ""))).id)
	app.management_ui.roster.erase(CLE)
	return plan

static func choisir(app: Control, id: String) -> void:
	app.management_ui.roster[CLE] = {"id": id, "plan": S.plan(app.model)}
	app.management_ui.roster.focus = "StyleBandeauOuvrir_" + id
	app._render(false)

## Un clic : la recherche du recruteur sur le poste de cette ligne (même chemin que le Planificateur).
static func recruter(app: Control, indice_plan: int) -> void:
	var saison := int(app.model.get("meta", {}).get("season", 1))
	Plan.recruter(app, Plan.ordre(Plan.projection(app.model, 0), indice_plan), indice_plan, 0, saison)

static func construire(page: Control, app: Control, bas: float) -> void:
	C.cibles_suivies(page)
	page.custom_minimum_size.y = HAUTEUR_MIN * C.density
	var corps := Corps.new()
	corps.name = "StyleCorps"
	corps.app = app
	corps.bas_defaut = bas
	corps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(corps)
	corps.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	corps.demander()

## Dessiné une fois la hauteur réelle de la page connue (dix lignes qui la remplissent, sans défilement).
class Corps extends Control:
	var app: Control
	var bas_defaut := 0.0
	var bas_dessine := 0.0
	var demande := false

	func _notification(quoi: int) -> void:
		if quoi == NOTIFICATION_RESIZED and is_inside_tree() and not is_queued_for_deletion(): demander()

	func demander() -> void:
		if demande: return
		demande = true
		dessiner.call_deferred()

	func dessiner() -> void:
		demande = false
		if not is_instance_valid(app) or is_queued_for_deletion() or not is_inside_tree(): return
		var Page: Script = load("res://ui/immersive08/style_page.gd")
		var h := floorf(size.y / Page.C.density) - 4.0
		if h < Page.HAUTEUR_MIN - 4.0: h = bas_defaut
		if absf(h - bas_dessine) < 6.0: return
		bas_dessine = h
		for enfant: Node in get_children():
			remove_child(enfant)
			enfant.queue_free()
		Page.dessiner(self, app, h)

static func dessiner(parent: Control, app: Control, bas: float) -> void:
	var actif := choisi(app)
	_bandeaux(parent, app, actif)
	var colonnes := _colonnes(actif)
	var fond := D.rect(parent, Rect2(0, Y_TABLE, LARGEUR, bas - Y_TABLE), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	fond.name = "StyleTable"
	fond.clip_contents = true
	var pas := floorf((bas - Y_TABLE - H_ENTETE - 4.0) / S.RANGEES.size())
	D.rect(fond, Rect2(0, 0, LARGEUR, H_ENTETE), Charte.BANDEAU_ENTETE, Charte.RAYON_PETIT)
	var colonne: Array = colonnes[actif]
	D.rect(fond, Rect2(colonne[0], 0, colonne[1], H_ENTETE + pas * S.RANGEES.size()), Charte.PANNEAU.lerp(S.style(actif).couleur, .09)).mouse_filter = Control.MOUSE_FILTER_IGNORE
	D.rect(fond, Rect2(colonne[0], H_ENTETE - 3, colonne[1], 3), S.style(actif).couleur)
	for titre: Array in [["POSTE", 22.0], ["TITULAIRE", colonnes.titulaire[0]], ["DOUBLURE", colonnes.doublure[0]]]:
		D.text(fond, titre[1], 29, titre[0], 17, Charte.IVOIRE_3, 700, 220)
	for s: Dictionary in S.STYLES:
		var c: Array = colonnes[s.id]
		var titre := D.text(fond, c[0] + 14, 29, str(s.nom).to_upper() + (" ▾" if s.id == actif else ""), 17, s.couleur, 700, c[1] - 16)
		titre.name = "StyleEntete_" + str(s.id)
		Plan._bouton(fond, Rect2(c[0], 0, c[1], H_ENTETE), choisir.bind(app, s.id), "StyleEnteteOuvrir_" + str(s.id), str(s.nom), 6)
	for i in S.RANGEES.size():
		_ligne(fond, app, i, Rect2(0, H_ENTETE + pas * i, LARGEUR, pas), colonnes, actif)

## Abscisse et largeur de chaque colonne ; la colonne en avant est la plus large (elle porte les pastilles).
static func _colonnes(actif: String) -> Dictionary:
	var etroit := C.density < .7
	var large := 440.0 if etroit else 480.0
	var autre := 176.0
	var bouton := 170.0
	var titulaires := 690.0 if etroit else 600.0
	var x_styles := LARGEUR - bouton - large - autre * 3.0
	var sortie := {"titulaire": [210.0, titulaires], "doublure": [210.0 + titulaires, x_styles - 210.0 - titulaires], "bouton": [LARGEUR - bouton, bouton]}
	var x := x_styles
	for s: Dictionary in S.STYLES:
		var l := large if s.id == actif else autre
		sortie[s.id] = [x, l]
		x += l
	return sortie

static func _bandeaux(parent: Control, app: Control, actif: String) -> void:
	var plan := S.plan(app.model)
	var l := (LARGEUR - 3.0 * 10.0) / 4.0
	for i in S.STYLES.size():
		var s: Dictionary = S.STYLES[i]
		var x := i * (l + 10.0)
		var zone := Rect2(x, Y_BANDEAUX, l, H_BANDEAU)
		var en_avant: bool = s.id == actif
		var carte := D.rect(parent, zone, Charte.PANNEAU.lerp(s.couleur, .18) if en_avant else Charte.PANNEAU, Charte.RAYON_CARTE, s.couleur if en_avant else Color.TRANSPARENT)
		carte.name = "StyleBandeau_" + str(s.id)
		carte.set_meta("en_avant", en_avant)
		D.rect(carte, Rect2(8, H_BANDEAU - 6, l - 16, 6), s.couleur, 3)
		var lettre := S.lettre_style(app.model, s.id)
		Notation.pastille(carte, 24, (H_BANDEAU - 4) / 2.0, lettre, 60, "StyleLettre_" + str(s.id))
		var nom := D.text(carte, 104, 54, str(s.nom).to_upper(), 32, s.couleur, 800, l - 118)
		nom.add_theme_font_override("font", Charte.TITRE_FICHE)
		if s.id == plan:
			var largeur := R.largeur("NOTRE PLAN", 15, 800) + 22.0
			var marque := D.rect(carte, Rect2(l - largeur - 16, 28, largeur, 30), Charte.CREME, 8)
			marque.name = "StyleNotrePlan"
			D.text(marque, largeur / 2.0, 21, "NOTRE PLAN", 15, Charte.ENCRE, 800, largeur, HORIZONTAL_ALIGNMENT_CENTER)
		Plan._bouton(parent, zone, choisir.bind(app, s.id), "StyleBandeauOuvrir_" + str(s.id), "%s %s" % [s.nom, Notation.texte_lettre(lettre) if lettre >= 0 else "—"], Charte.RAYON_CARTE)

static func _ligne(table: Control, app: Control, i: int, zone: Rect2, colonnes: Dictionary, actif: String) -> void:
	var rangee: Dictionary = S.RANGEES[i]
	var ligne := Control.new()
	ligne.name = "StyleLigne_%d" % i
	ligne.mouse_filter = Control.MOUSE_FILTER_PASS
	table.add_child(ligne)
	D.place(ligne, zone)
	var h := zone.size.y
	if i % 2 == 1: D.rect(ligne, Rect2(0, 0, colonnes.large[0], h), Color(Charte.ENCRE, .22)).mouse_filter = Control.MOUSE_FILTER_IGNORE
	D.line(ligne, Vector2(0, h - 1), Vector2(LARGEUR, h - 1), Color(Charte.FILET, .5))
	D.text(ligne, 22, h / 2.0 + 8, str(rangee.nom).to_upper(), 22, Charte.IVOIRE, 800, 184)
	var n: Array = rangee.n
	var part: float = colonnes.titulaire[1] / 3.0
	for k in n.size():
		_joueur(ligne, app, S.titulaire(app.model, int(n[k])), int(n[k]), Rect2(colonnes.titulaire[0] + k * part, 0, part - 8.0, h), "StyleTitulaire_%d_%d" % [i, k])
	_joueur(ligne, app, S.doublure(app.model, n), int(n[0]), Rect2(colonnes.doublure[0], 0, colonnes.doublure[1] - 10.0, h), "StyleDoublure_%d" % i)
	for s: Dictionary in S.STYLES:
		var c: Array = colonnes[s.id]
		var lecture := S.ligne(app.model, rangee, s.id)
		var etat: Array = ETATS[lecture.etat]
		var cellule := Control.new()
		cellule.name = "StyleCellule_%d_%s" % [i, s.id]
		cellule.set_meta("etat", lecture.etat)
		cellule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ligne.add_child(cellule)
		D.place(cellule, Rect2(c[0], 0, c[1], h))
		if lecture.etat == "inconnu":
			D.text(cellule, 20, h / 2.0 + 8, "—", 20, etat[2], 700, 40)
			continue
		var icone := D.rect(cellule, Rect2(14, h / 2.0 - 15, 30, 30), etat[2] if lecture.etat != "correct" else Charte.PANNEAU_3, 8)
		D.text(icone, 15, 22, str(etat[0]), 18, Charte.ENCRE if lecture.etat != "correct" else Charte.IVOIRE, 800, 30, HORIZONTAL_ALIGNMENT_CENTER)
		D.text(cellule, 52, h / 2.0 + 7, str(etat[1]), 19, etat[2], 800, 130 if s.id != actif else 118)
		if s.id == actif: _pastilles(cellule, lecture, Rect2(176, 0, c[1] - 184, h))
	var en_avant := S.ligne(app.model, rangee, actif)
	if en_avant.etat != "manque": return
	var largeur := 140.0
	var haut := C.reach(40.0)
	var bouton := Button.new()
	bouton.name = "StyleRecruter_%d" % i
	bouton.text = "Recruter"
	bouton.icon = C.icon_texture("search", Charte.IVOIRE)
	bouton.expand_icon = true
	bouton.add_theme_constant_override("icon_max_width", C.px(20))
	bouton.set_meta("centre", true)
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.add_theme_font_override("font", Charte.TITRE_GRAS)
	var corps_texte := maxi(C.plancher, C.px(19))
	bouton.add_theme_font_size_override("font_size", corps_texte)
	# Loupe et mot centrés ensemble : l'icône colle à la marge gauche, les marges prennent donc tout le vide.
	var icone_px := C.px(20)
	bouton.add_theme_constant_override("h_separation", C.px(8))
	var mot_px: float = Charte.TITRE_GRAS.get_string_size(bouton.text, HORIZONTAL_ALIGNMENT_LEFT, -1, corps_texte).x
	var marge := maxi(C.px(6), floori((largeur * C.density - icone_px - C.px(8) - mot_px) / 2.0) - 1)
	for etat_bouton: String in ["normal", "hover", "pressed", "focus"]:
		var style := C.box(Charte.PANNEAU_3 if etat_bouton in ["hover", "pressed"] else Charte.PANNEAU_2, Charte.IVOIRE if etat_bouton == "focus" else Color(Charte.CREME, .16), Charte.RAYON_PILULE, 0)
		style.content_margin_left = marge
		style.content_margin_right = marge
		bouton.add_theme_stylebox_override(etat_bouton, style)
	bouton.accessibility_name = "Recruter : " + str(rangee.nom)
	ligne.add_child(bouton)
	D.place(bouton, Rect2(colonnes.bouton[0] + (colonnes.bouton[1] - largeur) / 2.0, (h - haut) / 2.0, largeur, haut))
	bouton.pressed.connect(recruter.bind(app, int(en_avant.plan)))

## Une ou deux qualités (celles qui disent l'état), côte à côte, ou l'une sous l'autre si la place manque.
static func _pastilles(cellule: Control, lecture: Dictionary, zone: Rect2) -> void:
	var couleur: Color = ETATS[lecture.etat][2]
	var textes: Array = (lecture.qualites as Array).map(func(q: Dictionary): return str(Rapport.NOMS_QUALITES.get(q.cle, q.cle)))
	var largeurs: Array = textes.map(func(t: String): return minf(R.largeur(t, 18, 700) + 26.0, zone.size.x))
	var total := 0.0
	for l: float in largeurs: total += l + 8.0
	var empile := total - 8.0 > zone.size.x
	var haut := 34.0
	var x := zone.position.x
	var y := (zone.size.y - (haut * textes.size() + 4.0 * (textes.size() - 1) if empile else haut)) / 2.0
	for k in textes.size():
		var fond := D.rect(cellule, Rect2(x, y, largeurs[k], haut), Charte.PANNEAU_3.lerp(couleur, .2), Charte.RAYON_PILULE)
		fond.name = "StyleQualite_%d" % k
		fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
		D.text(fond, largeurs[k] / 2.0, 23, textes[k], 18, couleur.lightened(.25), 700, largeurs[k] - 12, HORIZONTAL_ALIGNMENT_CENTER)
		if empile: y += haut + 4.0
		else: x += largeurs[k] + 8.0

## Visage, nom (clic = fiche) et lettre au poste.
static func _joueur(ligne: Control, app: Control, p: Dictionary, numero: int, zone: Rect2, id: String) -> void:
	if p.is_empty():
		D.text(ligne, zone.position.x + 8, zone.size.y / 2.0 + 8, "—", 20, Charte.IVOIRE_3, 600, 40).name = id
		return
	var cote := minf(60.0, zone.size.y - 14.0)
	var visage: Control = load("res://ui/carnet_skin.gd").portrait(0, int(cote * C.density), p)
	visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_child(visage)
	D.place(visage, Rect2(zone.position.x, (zone.size.y - cote) / 2.0, cote, cote))
	var x := zone.position.x + cote + 10.0
	var nom := D.text(ligne, x, zone.size.y / 2.0 - 6, Kit.casse(PersonName.surname(str(p.get("name", "—")))), 21, Charte.IVOIRE, 700, zone.size.x - cote - 10.0)
	nom.name = id + "Nom"
	Notation.pastille_note(ligne, x, zone.size.y / 2.0 + 18, Notation.lettre_poste(app.model, p, numero, true), 31, id + "Lettre")
	var joueur_id := str(p.get("id", ""))
	var lien := Plan._bouton(ligne, zone, Plan.ouvrir_nom.bind(app, joueur_id, false), id, str(p.get("name", "")), 8)
	lien.tooltip_text = ""
	CarteSurvol.lier(app, lien, joueur_id, "squad")
