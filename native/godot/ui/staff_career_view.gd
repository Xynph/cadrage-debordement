extends RefCounted
## Onglet Staff de l'écran Club (charte finale de la graphiste, validée par Léo le 20/11/2026) : un tableau dense de
## l'encadrement (rôle, nom, âge, niveau, contrat, salaire, actions) dans un panneau arrondi sans bordure, filets entre
## les lignes, liens gris-vert + flèche, boutons en pilule (aucun aplat doré : Continuer reste l'action principale de la
## coque). Nom ou ligne = fiche du membre ; Prolonger / Recruter = sous-page « Contrat du staff » ; Libérer / Retraite =
## confirmation EN PLACE dans la page (main.gd → confirmation_en_place.gd), jamais une fenêtre.
const LF = preload("res://ui/libelles_finance.gd")
const Ferme = preload("res://ui/ferme.gd")
const G = preload("res://ui/carnet_skin.gd")
const U = preload("res://ui/management_state.gd")
const Dialogs = preload("res://ui/decision_views.gd")
const C = preload("res://ui/immersive08/components.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Charte = preload("res://ui/charte.gd")
const PastillesClub = preload("res://ui/immersive08/pastilles_club.gd")
const PAGE_SIZE := 20
const Attributs = preload("res://ui/immersive08/attributs_communs.gd")
## Ligne de tableau : 35 unités ≈ 26 px à 1920 (densité FM, choix de Léo du 20/11/2026).
const LIGNE := 35.0
const RAYON_LIGNE := Charte.RAYON_PETIT

# --- Éléments de la charte posés dans des conteneurs (composants propres au Staff) ---------------------------------------

## Texte DM Sans (18 unités = 13 px à 1920) ; largeur 0 = prend la place restante.
static func texte(valeur: Variant, taille: int = 18, couleur: Color = Charte.IVOIRE, largeur: float = 0.0, droite: bool = false) -> Label:
	var label := C.label(valeur, taille, couleur, false, 500)
	label.add_theme_font_override("font", Charte.TEXTE)
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	if droite: label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if largeur > 0.0: label.custom_minimum_size.x = C.px(largeur)
	else: label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label

## En-tête de colonne, légende : Barlow Condensed SemiBold en capitales, texte faible (IVOIRE_3).
static func etiquette(valeur: String, largeur: float = 0.0, droite: bool = false, couleur: Color = Charte.IVOIRE_3) -> Label:
	var label := C.label(valeur.to_upper(), 16, couleur, true, 600)
	label.add_theme_font_override("font", Charte.TITRE)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if droite: label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if largeur > 0.0: label.custom_minimum_size.x = C.px(largeur)
	else: label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label

## Surtitre doré (Barlow Condensed SemiBold, capitales) : rôle d'un membre en tête de sa fiche.
static func surtitre(valeur: String) -> Label:
	var label := etiquette(valeur, 0.0, false, Charte.OR)
	return label

## Titre de panneau : Barlow Condensed Bold, capitales, droit.
static func titre(valeur: String, taille: int = 26) -> Label:
	var label := C.label(valeur.to_upper(), taille, Charte.IVOIRE, true, 700)
	label.add_theme_font_override("font", Charte.TITRE_GRAS)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label

## Anneau de focus de la charte : doré 2 px, décalé de 2 px.
static func anneau_focus(rayon: int = Charte.RAYON_PILULE) -> StyleBoxFlat:
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color.TRANSPARENT
	focus.border_color = Charte.OR
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(rayon)
	focus.set_expand_margin_all(2)
	focus.anti_aliasing = true
	return focus

## Lien : sans fond ni contour, gris-vert (crème pour un nom), souligné au survol, focus doré.
static func lien(valeur: String, action: Callable, id: String, taille: int = 18, couleur: Color = Charte.IVOIRE_2) -> Button:
	var bouton := Button.new()
	bouton.name = id
	bouton.text = valeur
	bouton.flat = true
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	C.style_bouton_lien(bouton, taille)
	for etat in ["hover", "pressed"]:
		var souligne := bouton.get_theme_stylebox(etat) as StyleBoxFlat
		if souligne != null: souligne.border_color = couleur
	bouton.add_theme_stylebox_override("focus", anneau_focus(RAYON_LIGNE))
	bouton.add_theme_font_override("font", Charte.texte_moyen())
	bouton.add_theme_font_size_override("font_size", C.font_px(taille))
	for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: bouton.add_theme_color_override(etat, couleur)
	bouton.add_theme_color_override("font_disabled_color", Charte.IVOIRE_3)
	bouton.custom_minimum_size.y = C.px(30)
	bouton.tooltip_text = ""
	bouton.set_meta("style_charte", true)
	bouton.pressed.connect(action)
	return bouton

## Bouton secondaire en pilule : contour FILET et texte crème, ou « plein » (VERT_FRANC, texte crème) pour l'action
## forte d'un panneau. Jamais doré : l'unique aplat doré de l'écran reste Continuer.
static func bouton(parent: Container, valeur: String, action: Callable, id: String, plein: bool = false) -> Button:
	var b := Button.new()
	b.name = id
	b.text = valeur
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", Charte.TITRE)
	b.add_theme_font_size_override("font_size", C.font_px(21))
	var repos := Charte.style_pilule(Charte.VERT_FRANC if plein else Color.TRANSPARENT, Color.TRANSPARENT if plein else Charte.FILET, C.px(20), C.px(5))
	var survol := Charte.style_pilule(Charte.VERT_FRANC.lightened(.08) if plein else Charte.PANNEAU_2, Color.TRANSPARENT if plein else Charte.IVOIRE_3, C.px(20), C.px(5))
	var enfonce := Charte.style_pilule(Charte.SELECTION, Charte.IVOIRE if not plein else Color.TRANSPARENT, C.px(20), C.px(5))
	var eteint := Charte.style_pilule(Color.TRANSPARENT, Charte.FILET, C.px(20), C.px(5))
	b.add_theme_stylebox_override("normal", repos)
	b.add_theme_stylebox_override("hover", survol)
	b.add_theme_stylebox_override("pressed", enfonce)
	b.add_theme_stylebox_override("hover_pressed", enfonce)
	b.add_theme_stylebox_override("disabled", eteint)
	b.add_theme_stylebox_override("focus", anneau_focus())
	for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(etat, Charte.IVOIRE)
	b.add_theme_color_override("font_disabled_color", Charte.IVOIRE_3)
	b.custom_minimum_size.y = C.px(40)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.tooltip_text = ""
	b.set_meta("style_charte", true)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

## Ancien nom gardé pour les appels existants : action d'un panneau en bouton secondaire plein.
static func bouton_principal(parent: Container, valeur: String, action: Callable, id: String, _largeur: float = 0.0) -> Button:
	return bouton(parent, valeur, action, id, true)

## Filet horizontal (séparation dans un panneau).
static func filet(parent: Container) -> ColorRect:
	var separation := ColorRect.new()
	separation.color = Charte.FILET
	separation.custom_minimum_size.y = maxf(1.0, C.px(1))
	separation.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(separation)
	return separation

## Champ de la charte : pilule PANNEAU_3, contour FILET, anneau doré au focus.
static func styler_champ(champ: LineEdit) -> void:
	champ.add_theme_font_override("font", Charte.TEXTE)
	champ.add_theme_font_size_override("font_size", C.font_px(18))
	champ.add_theme_color_override("font_color", Charte.IVOIRE)
	champ.add_theme_color_override("font_placeholder_color", Charte.IVOIRE_3)
	champ.add_theme_color_override("caret_color", Charte.IVOIRE)
	champ.add_theme_color_override("selection_color", Charte.SELECTION)
	champ.add_theme_stylebox_override("normal", Charte.style_pilule(Charte.PANNEAU_3, Charte.FILET, C.px(16), C.px(5)))
	var focus := Charte.style_pilule(Charte.PANNEAU_3, Charte.OR, C.px(16), C.px(5))
	focus.set_border_width_all(2)
	champ.add_theme_stylebox_override("focus", focus)
	champ.custom_minimum_size.y = C.px(38)

## Menu déroulant (exception « menus déroulants » de Léo) : pilule comme un champ, liste en panneau arrondi.
static func styler_liste(liste: OptionButton, largeur: float) -> void:
	Kit.styler_liste(liste)
	var repos := Charte.style_pilule(Charte.PANNEAU_3, Charte.FILET, C.px(16), C.px(5))
	var survol := Charte.style_pilule(Charte.PANNEAU_2, Charte.IVOIRE_3, C.px(16), C.px(5))
	for etat in ["normal", "pressed", "disabled"]: liste.add_theme_stylebox_override(etat, repos)
	liste.add_theme_stylebox_override("hover", survol)
	liste.add_theme_stylebox_override("focus", anneau_focus())
	var menu := liste.get_popup()
	menu.add_theme_stylebox_override("panel", Charte.sans_ombre(Charte.style_panneau(Charte.PANNEAU, Charte.RAYON_CARTE, C.px(8))))
	var choix := Charte.style_panneau(Charte.PANNEAU_2, RAYON_LIGNE, C.px(4))
	menu.add_theme_stylebox_override("hover", choix)
	liste.custom_minimum_size = Vector2(C.px(largeur), C.px(38))
	liste.fit_to_longest_item = false
	liste.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

## Ligne de tableau cliquable : rayure d'une ligne sur deux et survol communs (ui/survol_ligne.gd), filet de 1 px en pied de ligne.
## `liste` faux (tuile) : ni rayure ni bande, seulement le survol en aplat.
static func styler_rangee(ligne: Button, liste: bool = true) -> void:
	# Rayure et survol communs à toutes les listes (ui/survol_ligne.gd) : une ligne sur deux plus claire.
	if liste: load("res://ui/survol_ligne.gd").appliquer(ligne, false, Color.TRANSPARENT, Color.TRANSPARENT, float(RAYON_LIGNE))
	else:
		var repos := StyleBoxEmpty.new()
		var survol := Charte.style_panneau(Charte.PANNEAU_2, RAYON_LIGNE, 0)
		for etat in ["normal", "disabled"]: ligne.add_theme_stylebox_override(etat, repos)
		for etat in ["hover", "hover_pressed"]: ligne.add_theme_stylebox_override(etat, survol)
		ligne.add_theme_stylebox_override("pressed", Charte.style_panneau(Charte.SELECTION, RAYON_LIGNE, 0))
		ligne.add_theme_stylebox_override("focus", anneau_focus(RAYON_LIGNE))
		ligne.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ligne.focus_mode = Control.FOCUS_ALL
	var pied := ColorRect.new()
	pied.name = "Filet"
	pied.color = Charte.FILET
	pied.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_child(pied)
	pied.anchor_left = 0.0
	pied.anchor_right = 1.0
	pied.anchor_top = 1.0
	pied.anchor_bottom = 1.0
	pied.offset_top = -maxf(1.0, C.px(1))
	pied.offset_bottom = 0.0

## Carte cliquable d'un membre : fond de tuile, arrondi et ombre des cartes ; une rangée de cartes sur deux plus claire et
## survol commun (ui/survol_ligne.gd), comme toutes les listes.
static func styler_carte(carte: Button, rangee_: int) -> void:
	var fond := C.box(Charte.PANNEAU_2, Color.TRANSPARENT, Charte.RAYON_CARTE, 0)
	for etat in ["normal", "hover", "pressed", "hover_pressed"]: carte.add_theme_stylebox_override(etat, fond)
	load("res://ui/survol_ligne.gd").poser(carte).rang_fixe = rangee_
	carte.add_theme_stylebox_override("focus", anneau_focus(Charte.RAYON_CARTE))
	carte.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	carte.focus_mode = Control.FOCUS_ALL

## Rangée horizontale sans fond.
static func rangee(gap: float = 14.0) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", C.px(gap))
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	return row

## Vue « Attributs » du tableau : les 19 colonnes de la grille commune, toujours dans le même ordre, pour comparer d'un coup d'œil.
const LARGEUR_ATTRIBUT := 72.0
static func vue_attributs(app: Control) -> bool:
	# Ligne du staff montée hors de l'écran Club (sans mémoire d'écran) : vue ordinaire.
	var ecrans: Variant = app.get("management_ui")
	var lecture: Variant = ecrans.get("staff") if ecrans is Dictionary else null
	return lecture is Dictionary and lecture.get("vue", "") == "attributs" and app.model.get("clubLife", {}).get("attributsStaff") is Dictionary and int(lecture.get("tab", 0)) != 2

## Métier dont les colonnes sont en surbrillance : celui choisi, sinon celui de chaque personne.
static func metier_vu(app: Control, person: Dictionary) -> String:
	var choisi := str(app.management_ui.staff.get("metier", ""))
	return choisi if not choisi.is_empty() else str(person.get("metier", ""))

static func entete_attributs(app: Control, parent: Container) -> void:
	var marge := MarginContainer.new()
	marge.add_theme_constant_override("margin_left", C.px(12))
	marge.add_theme_constant_override("margin_right", C.px(12))
	parent.add_child(marge)
	var tete := rangee(0)
	tete.name = "StaffTableHead"
	marge.add_child(tete)
	tete.add_child(etiquette("Nom", 270))
	tete.add_child(etiquette("Métier", 210))
	tete.add_child(etiquette("Niveau", 76, true))
	for a: Array in Attributs.LISTE:
		var t := etiquette(a[2], LARGEUR_ATTRIBUT, true)
		t.name = "StaffHeadAttribut_" + str(a[0])
		t.tooltip_text = "%s · %s" % [a[1], Attributs.EFFETS[a[0]]]
		t.mouse_filter = Control.MOUSE_FILTER_PASS
		tete.add_child(t)
	tete.add_child(etiquette("", 0.0))
	filet(parent)

static func ligne_attributs(app: Control, row: HBoxContainer, person: Dictionary) -> void:
	row.add_theme_constant_override("separation", 0)
	var nom: Button = load("res://ui/staff_view.gd").name_link(app, person, 18)
	nom.custom_minimum_size.x = C.px(270)
	row.add_child(nom)
	row.add_child(texte(Attributs.nom_metier(str(person.get("metier", ""))), 18, Charte.IVOIRE_2, 210))
	var niveau := texte(G.n(person.get("level")) if person.get("level") != null else "—", 18, Charte.IVOIRE, 76, true)
	niveau.add_theme_font_override("font", Kit.texte_gras())
	row.add_child(niveau)
	var v := Attributs.valeurs(person)
	var metier := metier_vu(app, person)
	for i in Attributs.LISTE.size():
		var a: Array = Attributs.LISTE[i]
		var n := Attributs.poids(a, metier)
		var chiffre := texte(Attributs.texte(v[i]) if not v.is_empty() else "—", 18, Attributs.couleur(v[i]) if not v.is_empty() else Charte.IVOIRE_3, LARGEUR_ATTRIBUT, true)
		chiffre.name = "StaffAttribut_" + str(a[0])
		chiffre.add_theme_font_override("font", Kit.texte_gras())
		chiffre.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if n > 0:
			var fond := StyleBoxFlat.new()
			fond.bg_color = Color(Attributs.Roles.CLE if n == 2 else Attributs.Roles.UTILE, .2)
			chiffre.add_theme_stylebox_override("normal", fond)
			chiffre.set_meta("poids", n)
		row.add_child(chiffre)

## Cartes du staff : hauteur d'une carte, deux colonnes.
const CARTE := 80.0
static func grille_cartes() -> GridContainer:
	var grille := GridContainer.new()
	grille.columns = 2
	grille.add_theme_constant_override("h_separation", C.px(12))
	grille.add_theme_constant_override("v_separation", C.px(8))
	return grille

static func entete_cartes(parent: Container, valeur: String, compte: Label) -> Label:
	var tete := rangee(14)
	tete.name = "StaffTableHead"
	parent.add_child(tete)
	var mot := titre(valeur, 28)
	tete.add_child(mot)
	tete.add_child(compte)
	return mot

static func _salaire_visible(app: Control) -> bool:
	return app.model.get("clubLife", {}).get("staffEmployment", {}).get("enabled", false) == true

static func enable(app: Control, parent: Container, data: Dictionary) -> void:
	if not data.get("canEnable", false): return
	var button := bouton_principal(parent, "Activer les carrières du staff", func():
		var payload := {"confirmed":true,"context":data.context.duplicate(true)}
		app.confirm("Activer les carrières du staff", "Les membres du staff auront un contrat et pourront changer de poste ou prendre leur retraite. Confirmer ?", func(): app._command("staff_career_enable", payload)), "EnableStaffCareer", 380.0)
	button.accessibility_name = "Activer les carrières du staff"

static func build(app: Control, parent: Container, data: Dictionary) -> void:
	if not app.management_ui.get("staff") is Dictionary: app.management_ui.staff = {}
	var reading: Dictionary = app.management_ui.staff
	var overview := VBoxContainer.new()
	overview.add_theme_constant_override("separation", C.px(8))
	overview.name = "StaffCareerOverview"
	parent.add_child(overview)
	var outils := rangee(12)
	outils.name = "StaffToolbar"
	overview.add_child(outils)
	outils.add_child(titre("Encadrement"))
	var teams: Array = app.model.get("staff", {}).get("teams", data.get("teams", []))
	var chooser := OptionButton.new()
	chooser.name = "StaffClub"
	if not teams.any(func(t: Dictionary): return int(t.id) == app.selected_staff_club): app.selected_staff_club = int(app.model.club.id)
	for team: Dictionary in teams:
		chooser.add_item(str(team.name)); chooser.set_item_metadata(chooser.item_count - 1, int(team.id))
		if int(team.id) == app.selected_staff_club: chooser.select(chooser.item_count - 1)
	chooser.item_selected.connect(func(index: int):
		app.selected_staff_club = int(chooser.get_item_metadata(index)); app._render())
	styler_liste(chooser, 300)
	outils.add_child(chooser)
	var tabs := OptionButton.new()
	tabs.name = "StaffCareerTab"
	for title in ["Équipe du club", "Candidats disponibles", "Retraites et archives"]: tabs.add_item(title)
	tabs.select(clampi(int(reading.get("tab", 0)), 0, tabs.item_count - 1))
	styler_liste(tabs, 260)
	outils.add_child(tabs)
	var search := LineEdit.new()
	search.name = "StaffSearch"
	search.placeholder_text = "Nom ou rôle…"
	search.text = str(reading.get("search", ""))
	styler_champ(search)
	search.custom_minimum_size.x = C.px(260)
	outils.add_child(search)
	var count := texte("", 17, Charte.IVOIRE_2, 0.0, true)
	count.name = "StaffCount"
	if vue_attributs(app): outils.add_child(count)
	# Deuxième ligne : ce que dit le club du staff, puis les accès (mentorat, contrats rémunérés) et l'action principale.
	var acces := rangee(18)
	acces.name = "StaffAccess"
	overview.add_child(acces)
	# Plus de phrase d'aide : la règle du recruteur (niveau 70+, observation ciblée de 2 semaines à 1) tient en une pastille, le détail est en infobulle.
	if not _salaire_visible(app):
		acces.add_child(PastillesClub.pastille("Recruteur 70+ · observation 1 sem.", PastillesClub.TURQUOISE, "hourglass", str(data.get("notice", "")), 18, "StaffNotice"))
	_mentoring(app, acces)
	_employment(app, acces)
	if int(reading.get("tab", 0)) != 1:
		bouton(acces, "Recruter un membre →", func():
			reading.tab = 1; reading.page = 0; reading.search = ""; reading.scroll = 0; reading.service = ""
			app._render(), "StaffRecruitOpen")
	# Candidats d'un seul service (« Recruter » de l'organigramme) : liste donnée par le moteur, filtre retiré d'un clic.
	if app.model.get("clubLife", {}).get("attributsStaff") is Dictionary and int(reading.get("tab", 0)) != 2:
		var vue := vue_attributs(app)
		bouton(acces, "Contrats" if vue else "Attributs", func():
			reading.vue = "" if vue else "attributs"
			app._render(), "StaffVueAttributs", false)
		if vue:
			var choix := OptionButton.new()
			choix.name = "StaffMetier"
			choix.accessibility_name = "Attributs en surbrillance"
			choix.add_item("Chacun son métier")
			choix.set_item_metadata(0, "")
			for m: Array in Attributs.METIERS:
				if m[0] == "manager": continue
				choix.add_item(str(m[1]))
				choix.set_item_metadata(choix.item_count - 1, m[0])
				if m[0] == str(reading.get("metier", "")): choix.select(choix.item_count - 1)
			choix.item_selected.connect(func(i: int): reading.metier = str(choix.get_item_metadata(i)); app._render())
			styler_liste(choix, 290)
			acces.add_child(choix)
	var service_voulu := str(reading.get("service", "")) if int(reading.get("tab", 0)) == 1 else ""
	var candidats_service: Array = []
	for s: Dictionary in app.model.get("clubLife", {}).get("staffServices", {}).get("services", []):
		if str(s.id) == service_voulu: candidats_service = s.get("candidats", [])
	var filtre_service := [service_voulu if not candidats_service.is_empty() else ""]
	if not str(filtre_service[0]).is_empty():
		bouton(acces, "%s ✕" % load("res://ui/immersive08/staff_services.gd").SERVICES.get(service_voulu, {}).get("titre", ""), func():
			reading.service = ""; reading.page = 0; reading.scroll = 0
			app._render(), "StaffFiltreService")
	if vue_attributs(app): entete_attributs(app, parent)
	var titre_cartes: Label = null if vue_attributs(app) else entete_cartes(parent, "", count)
	var scroll := ScrollContainer.new()
	scroll.name = "StaffList"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	# Cartes sur deux colonnes (visage, niveau en lettre) ; la vue « Attributs » garde son tableau.
	var list: Container = VBoxContainer.new() if vue_attributs(app) else grille_cartes()
	if list is VBoxContainer: list.add_theme_constant_override("separation", 0)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	scroll.set_deferred("scroll_vertical", int(reading.get("scroll", 0)))
	scroll.get_v_scroll_bar().value_changed.connect(func(value: float): reading.scroll = value)
	var paging := rangee(12)
	paging.name = "StaffPaging"
	parent.add_child(paging)
	var local := reading
	if not local.has("page"): local.page = 0
	var previous := lien("← Page précédente", func(): pass, "StaffPagePrevious", 17)
	var next := lien("Page suivante →", func(): pass, "StaffPageNext", 17)
	var page_label := texte("", 17, Charte.IVOIRE_2, 160.0)
	page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	paging.add_child(previous); paging.add_child(page_label); paging.add_child(next)
	var generation := [0]
	var redraw := func():
		for child in list.get_children(): list.remove_child(child); child.queue_free()
		var people: Array = []
		if tabs.selected == 0:
			for team: Dictionary in teams:
				if int(team.id) == app.selected_staff_club: people = team.members
		elif tabs.selected == 1: people = data.get("candidates", [])
		else: people = data.get("retired", [])
		if tabs.selected == 1 and not str(filtre_service[0]).is_empty():
			people = people.filter(func(p: Dictionary): return str(p.get("id", "")) in candidats_service)
		var query := U.fold(search.text).strip_edges()
		var filtered := people.filter(func(p: Dictionary): return query.is_empty() or U.fold(str(p.name) + " " + str(p.get("roleLabel", p.role))).contains(query))
		local.page = clampi(int(local.page), 0, maxi(0, ceili(float(filtered.size()) / PAGE_SIZE) - 1))
		var start: int = int(local.page) * PAGE_SIZE
		# Les premières cartes tout de suite, les autres sur les images suivantes.
		var own: bool = tabs.selected == 0 and app.selected_staff_club == int(app.model.club.id)
		var page_people: Array = filtered.slice(start, start + PAGE_SIZE)
		generation[0] += 1
		if titre_cartes != null: titre_cartes.text = ["Équipe du club", "Candidats disponibles", "Retraites et archives"][tabs.selected].to_upper()
		for person: Dictionary in page_people.slice(0, FIRST_CARDS): _person(app, list, person, data, own)
		if page_people.size() > FIRST_CARDS: _more_cards(app, list, page_people, data, own, generation, generation[0])
		count.text = "%d / %d membres · %s" % [filtered.size(), people.size(), ["staff en poste", "candidats recrutables", "archives conservées"][tabs.selected]]
		if filtered.is_empty():
			var vide := texte("Aucun profil dans cette sélection.", 18, Charte.IVOIRE_2)
			vide.name = "StaffListEmpty"
			list.add_child(vide)
		previous.disabled = int(local.page) == 0
		next.disabled = start + PAGE_SIZE >= filtered.size()
		page_label.text = "Page %d / %d" % [int(local.page) + 1, maxi(1, ceili(float(filtered.size()) / PAGE_SIZE))]
		paging.visible = filtered.size() > PAGE_SIZE
	previous.pressed.connect(func(): local.page -= 1; redraw.call())
	next.pressed.connect(func(): local.page += 1; redraw.call())
	tabs.item_selected.connect(func(index: int):
		var tableau_attributs := vue_attributs(app)
		reading.tab = index; local.page = 0
		# Changer d'onglet retire le filtre de service.
		reading.service = ""; filtre_service[0] = ""
		var puce := acces.get_node_or_null("StaffFiltreService")
		if puce != null: puce.hide()
		# La vue « Attributs » n'existe pas dans les archives : l'écran se refait.
		if tableau_attributs != vue_attributs(app):
			app._render()
			return
		redraw.call())
	search.text_changed.connect(func(query: String): reading.search = query; local.page = 0; redraw.call())
	redraw.call()

const FIRST_CARDS := 6
const CARDS_PER_FRAME := 7

static func _more_cards(app: Control, list: Container, people: Array, data: Dictionary, own: bool, generation: Array, mine: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var next := FIRST_CARDS
	while next < people.size():
		await tree.process_frame
		if not is_instance_valid(list) or not list.is_inside_tree() or generation[0] != mine: return
		for person: Dictionary in people.slice(next, next + CARDS_PER_FRAME): _person(app, list, person, data, own)
		next += CARDS_PER_FRAME
	var scroll := list.get_parent() as ScrollContainer
	var wanted := int(app.management_ui.get("staff", {}).get("scroll", 0))
	if scroll != null and wanted > 0:
		await tree.process_frame
		if is_instance_valid(scroll) and generation[0] == mine: scroll.scroll_vertical = wanted

## Une ligne du tableau : la ligne entière et le nom ouvrent la fiche du membre ; les actions sont des liens texte.
static func _person(app: Control, parent: Container, person: Dictionary, data: Dictionary, own: bool) -> void:
	var staff_id := str(person.get("id", ""))
	var staff_view = load("res://ui/staff_view.gd")
	var ligne := Button.new()
	ligne.name = "StaffRow_" + staff_id.validate_node_name()
	ligne.set_meta("staff_id", person.get("id", ""))
	if vue_attributs(app): styler_rangee(ligne)
	else: styler_carte(ligne, floori(parent.get_child_count() / 2.0))
	ligne.custom_minimum_size.y = C.px(LIGNE)
	ligne.accessibility_name = "Fiche · " + str(person.get("name", ""))
	ligne.pressed.connect(func(): app.navigation_controller.open_entity({"kind":"staff", "id":staff_id}))
	parent.add_child(ligne)
	var marge := MarginContainer.new()
	marge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marge.add_theme_constant_override("margin_left", C.px(12))
	marge.add_theme_constant_override("margin_right", C.px(12))
	ligne.add_child(marge)
	marge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var row := rangee()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_meta("staff_id", person.get("id", ""))
	marge.add_child(row)
	if vue_attributs(app):
		ligne_attributs(app, row, person)
		var recruter := rangee(4)
		recruter.alignment = BoxContainer.ALIGNMENT_END
		recruter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(recruter)
		if person.get("canHire", false):
			var lien_recruter := lien("Recruter →", func(): _contract(app, person, data, false), "StaffHire", 17)
			lien_recruter.set_meta("staff_id", person.id)
			recruter.add_child(lien_recruter)
		return
	# Annuaire (carrières du staff inactives) : la fonction écrite telle que l'annuaire du club la publie.
	var role := str(person.get("role", "Staff")) if data.get("role_publie", false) else str(person.get("roleLabel", data.get("roles", {}).get(person.get("role", ""), person.get("role", "Staff"))))
	if person.get("sourcePlayerId") != null: role += " · ancien joueur"
	if person.get("historical", false): role += " · ancien membre"
	row.add_theme_constant_override("separation", C.px(16))
	ligne.custom_minimum_size.y = C.px(CARTE)
	ligne.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cote := CARTE - 14.0
	load("res://ui/immersive08/cellule_medicale.gd").visage_staff(_place(row, cote, cote), Rect2(0, 0, cote, cote), person)
	var identite := C.v(0)
	identite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identite.alignment = BoxContainer.ALIGNMENT_CENTER
	identite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(identite)
	var nom: Button = staff_view.name_link(app, person, 27)
	nom.add_theme_font_override("font", Charte.TITRE_GRAS)
	# Le nom et la fonction partent du même bord.
	for etat in ["normal", "hover", "pressed", "focus"]:
		var bord := nom.get_theme_stylebox(etat).duplicate() as StyleBox
		bord.content_margin_left = 0
		nom.add_theme_stylebox_override(etat, bord)
	var age := "%s ans" % G.n(person.age) if person.get("age") != null else ""
	var candidat: bool = person.get("canHire", false)
	if candidat and not age.is_empty():
		# Candidat : l'âge sur la ligne du nom, la place de droite reste à « Recruter ».
		var ligne_nom := rangee(8)
		ligne_nom.mouse_filter = Control.MOUSE_FILTER_IGNORE
		identite.add_child(ligne_nom)
		nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ligne_nom.add_child(nom)
		var mot_age := texte(age, 20, Charte.IVOIRE_2, 86, true)
		mot_age.clip_text = false
		ligne_nom.add_child(mot_age)
	else: identite.add_child(nom)
	identite.add_child(texte(role, 20, Charte.IVOIRE_2))
	var employment := _employment_person(app, str(person.id))
	# À droite : fin de contrat et âge (ou salaire) ; les gestes prennent leur place au survol ou au clavier.
	var droite := Control.new()
	droite.name = "StaffCarteDroite"
	droite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(droite)
	var infos := C.v(2)
	infos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	infos.alignment = BoxContainer.ALIGNMENT_CENTER
	droite.add_child(infos)
	infos.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var lignes: Array = []
	if person.get("contractEnd") != null:
		var finit: bool = own and int(person.contractEnd) <= int(app.model.get("meta", {}).get("season", 0))
		lignes.append(["fin " + G.season_label(person.contractEnd), Charte.INTENSIF if finit else Charte.IVOIRE])
	if _salaire_visible(app):
		# Salaire réellement payé : le contrat signé, sinon la paie ordinaire du club (même barème).
		var paie: String = G.salary(employment.get("displayPaidSalary", employment.paidSalary)) if employment.get("employed", false) else G.salary(employment.get("displaySalary", employment.salary)) if employment.has("salary") and employment.get("clubId") != null else ""
		if not paie.is_empty(): lignes.append([paie, Charte.IVOIRE_2])
	if lignes.size() < 2 and not candidat and not age.is_empty(): lignes.append([age, Charte.IVOIRE_2])
	for l: Array in lignes:
		var mot := texte(l[0], 20, l[1], 0.0, true)
		mot.clip_text = false
		mot.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		infos.add_child(mot)
	var note: Dictionary = load("res://ui/conversation_fiche.gd").lettre_staff(person.get("level"))
	var rond := _place(row, 58, 58)
	if int(note.get("bas", -1)) >= 0: load("res://ui/notation_staff.gd").pastille_centree(rond, 29, 29, note, 54, "StaffCarteNiveau")
	var actions := rangee(4)
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	droite.add_child(actions)
	if own and not employment.is_empty() and not employment.get("employed", false) and app.model.get("clubLife", {}).get("staffEmployment", {}).get("enabled", false):
		var adopt := lien("Rémunérer →", func():
			var data_finance: Dictionary = app.model.clubLife.staffEmployment
			app.confirm("Rémunérer " + str(person.name), "%s, engagement restant %s €. Les autres dépenses du club continuent. Confirmer l’adoption volontaire ?" % [G.salary(employment.get("displaySalary", employment.salary)),G.n(employment.adoptionCommitment)], func(): app._command("staff_employment_adopt", {"confirmed":true,"context":data_finance.context.duplicate(true),"staffId":str(person.id),"salary":int(employment.salary)})), "StaffEmploymentAdopt", 17)
		Ferme.si(adopt, app.model.clubLife.staffEmployment.get("locked", true), Ferme.periode(app))
		actions.add_child(adopt)
	if person.get("canHire", false):
		var hire := lien("Recruter →", func(): _contract(app, person, data, false), "StaffHire", 17)
		hire.set_meta("staff_id", person.id)
		actions.add_child(hire)
	if own and person.get("canRenew", false):
		var renew := lien("Prolonger →", func(): _contract(app, person, data, true), "StaffRenew", 17)
		renew.set_meta("staff_id", person.id)
		actions.add_child(renew)
	if own and person.get("canRelease", false): _departure(app, actions, person, data, "staff_release", "Libérer", "Le membre du staff redeviendra disponible au recrutement.")
	if own and person.get("canRetire", false): _departure(app, actions, person, data, "staff_retire", "Retraite", "Cette personne quittera définitivement le marché du staff.")
	_gestes_au_survol(ligne, droite, infos, actions, candidat)

## Boîte fixe (unités du gabarit) centrée en hauteur dans une rangée.
static func _place(row: Container, largeur: float, hauteur: float) -> Control:
	var boite := Control.new()
	boite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boite.custom_minimum_size = Vector2(largeur, hauteur) * C.density
	boite.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(boite)
	return boite

## Les gestes d'une carte remplacent ses informations quand la souris est dessus ou que le clavier y est ; `toujours` : les deux
## côte à côte (candidats, dont « Recruter » est la raison d'être).
static func _gestes_au_survol(ligne: Button, droite: Control, infos: Control, actions: Control, toujours: bool) -> void:
	actions.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Plus large que les informations au repos : la rangée déborde vers le nom, jamais hors de la carte.
	actions.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var gestes: bool = actions.get_child_count() > 0
	if not toujours: actions.modulate.a = 0.0
	# Largeurs relues à chaque fois : hors de l'arbre, un texte n'a pas encore sa vraie taille.
	var montrer := func():
		if not is_instance_valid(ligne) or not ligne.is_inside_tree(): return
		var large_infos := infos.get_combined_minimum_size().x
		var large_actions := actions.get_combined_minimum_size().x
		if toujours:
			droite.custom_minimum_size.x = large_infos + large_actions + C.px(16)
			infos.offset_right = -large_actions - C.px(16)
			return
		var dessus := ligne.get_global_rect().has_point(ligne.get_global_mouse_position())
		var clavier := ligne.has_focus() or actions.get_children().any(func(b: Node): return b is Control and (b as Control).has_focus())
		var vu := gestes and (dessus or clavier)
		actions.modulate.a = 1.0 if vu else 0.0
		infos.visible = not vu
		droite.custom_minimum_size.x = large_actions if vu else large_infos
	ligne.ready.connect(montrer)
	montrer.call()
	if toujours or not gestes: return
	var sources: Array = [ligne]
	sources.append_array(actions.get_children().filter(func(b: Node): return b is Control))
	for c: Control in sources:
		for signal_: Signal in [c.mouse_entered, c.mouse_exited, c.focus_entered, c.focus_exited]: signal_.connect(montrer, CONNECT_DEFERRED)

## Recruter ou prolonger : sous-page du Staff (club_pages.gd), jamais une fenêtre.
static func _contract(app: Control, person: Dictionary, _data: Dictionary, renew: bool) -> void:
	load("res://ui/immersive08/club_pages.gd").ouvrir(app, "contrat", {"staff_id": str(person.id), "renew": renew})

static func contrat_page(app: Control, list: VBoxContainer, person: Dictionary, data: Dictionary, renew: bool, fermer: Callable) -> void:
	list.add_child(G.section(person.name, person.get("roleLabel", person.get("role", "Staff"))))
	var employment: Dictionary = app.model.get("clubLife", {}).get("staffEmployment", {})
	var context_key := JSON.stringify(data.get("context",{}))
	if app.management_ui.get("staff_contract_context","") != context_key:
		app.management_ui.staff_contract_context = context_key
		app.management_ui.staff_contract_drafts = {}
	var drafts: Dictionary = app.management_ui.get("staff_contract_drafts",{})
	var staff_id := str(person.id)
	var draft_key := staff_id + (":renew" if renew else ":hire")
	var draft: Dictionary = drafts.get(draft_key,{})
	var eligibility := "canRenew" if renew else "canHire"
	# Un devis isolé peut recevoir ses conditions directement, sans projection de carrière.
	var eligible: bool = person.get(eligibility, not data.has("active"))
	var paid: bool = employment.get("enabled", false)
	var command := ("staff_employment_renew" if renew else "staff_employment_hire") if paid else ("staff_renew" if renew else "staff_hire")
	var pending := _contract_pending(app, command, draft_key, context_key)
	var person_finance := _employment_person(app, staff_id)
	list.add_child(G.wrap("Salaire de jeu : %s, sans prime de signature. Les autres charges du club continuent." % G.salary(person_finance.get("displaySalary", person_finance.get("salary",0))) if paid else "Contrat descriptif : salaires et prime 0 €. Le contrat fixe la durée de présence dans le club.", 14))
	var years := OptionButton.new()
	years.name = "StaffContractYears"
	for n in range(int(person.get("minYears", 1)), int(person.get("maxYears", data.get("maxYears", 3))) + 1):
		years.add_item("%d saison%s" % [n, "s" if n > 1 else ""]); years.set_item_metadata(years.item_count - 1, n)
	for index in years.item_count:
		if int(years.get_item_metadata(index)) == int(draft.get("years",-1)): years.select(index)
	Ferme.si(years, not eligible, "indisponible", "", Ferme.ECRAN)
	Ferme.occupe(years, pending)
	list.add_child(years)
	if not pending and draft.get("status","") == "refused":
		var retry := G.wrap("Le contrat n’a pas été appliqué. Ta durée est conservée ; vérifie le devis puis réessaie.",14,G.ALERT)
		retry.name = "StaffContractRetryNotice"
		list.add_child(retry)
	var remember := func():
		if years.selected < 0: return
		if not drafts.has(draft_key) and drafts.size() >= 32: drafts.erase(drafts.keys()[0])
		draft.years = int(years.get_item_metadata(years.selected))
		drafts[draft_key] = draft
		app.management_ui.staff_contract_drafts = drafts
	var commitment := G.wrap("", 14)
	commitment.name = "StaffEmploymentCommitment"
	list.add_child(commitment)
	var refresh_cost := func():
		if not paid or years.selected < 0: return
		var duration := int(years.get_item_metadata(years.selected))
		var payments := int(employment.get("remainingCurrentSeason",0)) + (duration - 1) * int(employment.get("weeksPerSeason",29))
		commitment.text = "Engagement projeté : %s € sur %d paies. Réserve 50 000 € et provision de huit paies du staff requises." % [G.n(payments * int(person_finance.get("salary",0))),payments]
	years.item_selected.connect(func(_i: int):
		if not eligible or _contract_pending(app, command, draft_key, context_key): return
		remember.call()
		refresh_cost.call())
	refresh_cost.call()
	var sign := G.button("CONFIRMER LE CONTRAT", func():
		if not eligible or _contract_pending(app, command, draft_key, context_key) or years.selected < 0: return
		var duration := int(years.get_item_metadata(years.selected))
		var current := person
		if app.model.get("clubLife", {}).has("staffCareer"):
			var staff_view: Variant = load("res://ui/staff_view.gd")
			current = staff_view.person_by_id(app.model, staff_id)
			if not current.get(eligibility, false) or duration < int(current.get("minYears", 1)) or duration > int(current.get("maxYears", 0)): return
		var payload := {"confirmed":true,"context":data.context.duplicate(true),"years":duration}
		payload["staffId" if renew else "candidateId"] = staff_id
		if paid: payload.salary = int(person_finance.get("salary",0)); payload.context = employment.context.duplicate(true)
		remember.call()
		var expected_end := int(payload.context.season) + int(payload.years) - 1
		if not paid and app.model.get("meta",{}).get("phase","") == "ended": expected_end += 1
		var previous_end := int(current.get("contractEnd", -1)) if renew else -1
		fermer.call()
		var sent: Variant = app._command(command,payload)
		if sent == true:
			_observe_contract(app, drafts, draft_key, draft, command, staff_id, context_key, payload.context, expected_end, previous_end, paid, int(payload.get("salary",0)))
		else: draft.status = "refused", true)
	sign.name = "StaffContractConfirm"
	if not pending and draft.get("status","") == "refused": sign.text = "RÉESSAYER LE CONTRAT"
	Ferme.si(sign, not eligible or years.item_count == 0, "indisponible")
	Ferme.occupe(sign, pending)
	list.add_child(sign)

## Libérer / Retraite : lien rouge marqué ✕ (le mot et le signe disent l'action, pas la couleur seule) ; confirmation
## EN PLACE dans la page avec le coût écrit (indemnité de rupture quand le contrat est rémunéré).
static func _departure(app: Control, parent: Container, person: Dictionary, data: Dictionary, command: String, title: String, detail: String, libelle: String = "") -> Button:
	var button := lien("✕ " + (title if libelle.is_empty() else libelle), func():
		var payload := {"confirmed":true,"context":data.context.duplicate(true),"staffId":str(person.id)}
		var employment := _employment_person(app, str(person.id))
		var destination := command
		var message := detail
		if employment.get("employed",false):
			payload.severance = int(employment.severance)
			payload.context = app.model.clubLife.staffEmployment.context.duplicate(true)
			destination = "staff_employment_retire" if command == "staff_retire" else "staff_employment_release"
			message += " Indemnité de rupture : %s €, au plus deux paies." % G.n(employment.severance)
		app.confirm(title + " · " + str(person.name), message, func(): app._command(destination, payload)), "StaffRelease" if command == "staff_release" else "StaffRetire", 17, Charte.D)
	button.set_meta("staff_id", person.id)
	parent.add_child(button)
	return button

# Shared by the classic Staff page and its immersive styling.
static func _mentoring(app: Control, parent: Container) -> void:
	var data: Dictionary = app.model.get("clubLife", {}).get("staffMentoring", {})
	if not data.get("available", false): return
	var duos: int = data.get("assignments", []).size()
	var open := lien("Mentorat des jeunes · %s →" % ("aucun duo" if duos == 0 else "%d duo%s" % [duos, "s" if duos > 1 else ""]), func(): _mentor_overview(app, data), "StaffMentoringOpen", 18)
	parent.add_child(open)

static func _mentor_overview(app: Control, _data: Dictionary) -> void:
	load("res://ui/immersive08/club_pages.gd").ouvrir(app, "mentorat")

static func _employment_person(app: Control, staff_id: String) -> Dictionary:
	var data: Dictionary = app.model.get("clubLife", {}).get("staffEmployment", {})
	for person: Dictionary in data.get("own", []) + data.get("candidates", []):
		if str(person.id) == staff_id: return person
	return {}

static func _employment(app: Control, parent: Container) -> void:
	var data: Dictionary = app.model.get("clubLife", {}).get("staffEmployment", {})
	if not data.get("available", false): return
	if not data.get("enabled", false):
		var activate := lien("Activer les contrats rémunérés →",func(): app.confirm("Rémunération nominative du staff", "Activation gratuite, sans adoption des contrats en poste. Les futurs recrutements de ce club seront rémunérés selon le barème visible avant signature.",func():app._command("staff_employment_enable",{"confirmed":true,"context":data.context.duplicate(true)})), "StaffEmploymentEnable", 18)
		Ferme.si(activate, not data.get("canEnable", false), Ferme.periode(app))
		parent.add_child(activate)
	else:
		var budget := lien(LF.libelle("budget_staff") + " · %s →" % G.salary(data.get("displayWeeklyTotal", data.get("currentWeeklyTotal", data.get("weeklyWages",0)))),func(): load("res://ui/immersive08/club_pages.gd").ouvrir(app, "engagements"), "StaffEmploymentBudgetOpen", 18)
		parent.add_child(budget)

static func _contract_ack(model: Dictionary,command: String,staff_id: String,context: Dictionary,end_season: int,paid: bool,salary: int) -> bool:
	var action: Dictionary = model.get("meta",{}).get("staffEmploymentAction" if paid else "staffCareerAction",{})
	if str(action.get("command","")) != command: return false
	if not paid and str(action.get("staffId","")) != staff_id: return false
	var data: Dictionary = model.get("clubLife", {}).get("staffEmployment" if paid else "staffCareer", {})
	if data.get("context", {}) != context: return false
	return _contract_in_model(model, staff_id, int(context.club), end_season, paid, salary)

static func _contract_in_model(model: Dictionary, staff_id: String, club_id: int, end_season: int, paid: bool, salary: int) -> bool:
	var career: Dictionary = model.get("clubLife",{}).get("staffCareer",{})
	var witnessed := false
	for team: Dictionary in career.get("teams",[]):
		if int(team.id) != club_id: continue
		for person: Dictionary in team.get("members",[]):
			if str(person.id) == staff_id and int(person.get("clubId",-1)) == club_id and int(person.get("contractEnd",-1)) == end_season: witnessed = true
	if not witnessed: return false
	if paid:
		var data: Dictionary = model.get("clubLife", {}).get("staffEmployment", {})
		for person: Dictionary in data.get("own",[]):
			if str(person.id) == staff_id and person.get("employed",false) and int(person.get("paidSalary",-1)) == salary and int(person.get("contractEnd",-1)) == end_season: return true
		return false
	return true

static func _contract_pending(app: Control, command: String, key: String, context_key: String) -> bool:
	var observer: Dictionary = app.get_meta("staff_contract_observer", {}).get(command, {})
	return observer.get("key") == key and observer.get("context_key") == context_key

static func _observe_contract(app: Control, drafts: Dictionary, key: String, draft: Dictionary, command: String, staff_id: String, context_key: String, context: Dictionary, end_season: int, previous_end: int, paid: bool, salary: int) -> void:
	var observers: Dictionary = app.get_meta("staff_contract_observer", {})
	var settle := func(ok: bool, restored: bool, model: Dictionary):
		var applied := false
		if ok and restored:
			applied = end_season > previous_end and _contract_in_model(model, staff_id, int(context.club), end_season, paid, salary)
		elif ok: applied = _contract_ack(model, command, staff_id, context, end_season, paid, salary)
		if applied: drafts.erase(key)
		else: draft.status = "refused"
	observers[command] = {"key": key, "context_key": context_key, "settle": settle}
	app.set_meta("staff_contract_observer", observers)

## Une coupure laisse la signature expédiée en attente du modèle restauré. Une signature en file est refusée.
static func contract_response(app: Control, command: String, ok: bool, model: Dictionary, interrupted: bool = false) -> void:
	var observers: Dictionary = app.get_meta("staff_contract_observer", {})
	for sent: String in observers.keys():
		var observer: Dictionary = observers[sent]
		var awaiting_restore: bool = observer.get("interrupted", false)
		if interrupted and (command == sent or awaiting_restore):
			observer.interrupted = true
			continue
		var restored := command == "snapshot" and awaiting_restore
		if restored and (not ok or not model.get("club") is Dictionary): continue
		if ok and not restored and command != sent: continue
		var settle: Callable = observer.settle
		settle.call(ok, restored, model)
		observers.erase(sent)
	if observers.is_empty(): app.remove_meta("staff_contract_observer")

static func engagements_page(_app: Control, list: VBoxContainer, data: Dictionary) -> void:
	list.add_child(G.wrap(str(data.get("notice","")),14))
	list.add_child(G.wrap("Trésorerie : %s € · engagements staff : %s € · solde après ces seuls engagements : %s €. Autres recettes et dépenses exclues." % [G.n(data.get("cash",0)),G.n(data.get("knownCommitment",0)),G.n(data.get("forecastAfterKnownStaff",0))],15))
