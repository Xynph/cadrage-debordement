extends RefCounted
## Paramètres ouverts depuis l'Accueil : mêmes réglages que la fenêtre (ui/preferences_dialog.gd, `_fill`), rangés en cartes de
## couleur sur deux colonnes avec les pièces de l'écran Réglages (ui/reglages_images.gd). Rien n'est recréé : les lignes déjà
## branchées sont déplacées puis habillées, leurs noms et leurs clés ne changent pas.
## Exemple : `load("res://ui/preferences_accueil.gd").habiller(parts, page)` avant d'ajouter l'onglet Personnalisation.
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const Rg = preload("res://ui/reglages_images.gd")
const Visuel = preload("res://ui/selections_visuel.gd")

const SVG_CALME := "M12 4a8 8 0 1 0 0 16a8 8 0 1 0 0-16z M9 12h6"
const SVG_DISQUETTE := "M5 4h12l3 3v13H4V4z M8 4v6h8V4 M8 20v-6h8v6"
const SVG_BULLE := "M4 5h16v11H11l-4 4v-4H4z"
const SVG_MONNAIE := "M12 4a8 8 0 1 0 0 16a8 8 0 1 0 0-16z M12 8v8 M9.5 10h4 M9.5 14h5"
const SVG_CLAVIER := "M3 7h18v10H3z M7 14h10 M7 10.5h.01 M11 10.5h.01 M15 10.5h.01"

## Onglet → cartes : [titre, couleur, pictogramme, réglages (nom du contrôle, sa ligne suit)].
static func _plan() -> Dictionary:
	return {
		"Confort": [
			["SON", Rg.BLEU, Rg.SVG_SON, ["PreferencesVolume"]],
			["ACCESSIBILITÉ", Rg.VIOLET, SVG_CALME, ["PreferencesMotion", "PreferencesCamera", "PreferencesQuality"]],
			["SAUVEGARDE", Rg.TURQUOISE, SVG_DISQUETTE, ["PreferencesAutosave"]],
			["GABI", Rg.ORANGE, SVG_BULLE, ["PreferencesPremiersPas", "PreferencesGabiVoice", "PreferencesRevoirAccueil"]],
			["VITESSE DU MONDE", Rg.VERT, Rg.SVG_GLOBE, ["PreferencesLeagueCount", "PreferencesLeagueSpeed", "PreferencesLeagueDetail"]]],
		"Son": [
			["MATCH", Rg.BLEU, Rg.SVG_STADE, ["PreferencesStadiumVolume", "PreferencesMatchSounds"]],
			["MUSIQUE", Rg.VIOLET, Rg.SVG_SON, ["PreferencesMusicVolume", "PreferencesMusicOn"]],
			["INTERFACE", Rg.TURQUOISE, Rg.SVG_MAIN, ["PreferencesInterfaceVolume"]]],
		"Affichage": [
			["FENÊTRE", Rg.VIOLET, Rg.SVG_ECRAN, ["PreferencesDisplayScreen", "PreferencesFullscreen"]],
			["UNITÉS", Rg.VERT, SVG_MONNAIE, ["PreferencesSalaryPeriod", "PreferencesAttributeScale"]],
			["CONTINUER", Rg.ORANGE, Rg.SVG_AVANCE, ["PreferencesContinueRythme"]],
			["STADE", Rg.BLEU, Rg.SVG_STADE, ["PreferencesStadiumLighting"]],
			["AIDE", Rg.TURQUOISE, SVG_BULLE, ["PreferencesPack"]]],
	}

static func habiller(parts: Dictionary, page: Control) -> void:
	var onglets: TabContainer = parts.tabs
	var plan := _plan()
	for i in onglets.get_tab_count():
		var titre := onglets.get_tab_title(i)
		var colonne := onglets.get_tab_control(i).get_node("Contenu") as VBoxContainer
		var cartes := C.h(24)
		C.fill(cartes)
		var cotes: Array[VBoxContainer] = [C.v(24), C.v(24)]
		for cote: VBoxContainer in cotes:
			C.fill(cote)
			cartes.add_child(cote)
		var poids := [0, 0]
		for modele: Array in plan.get(titre, []):
			var lignes: Array[Control] = []
			for nom: String in modele[3]:
				var ligne := _ligne(colonne, nom)
				if ligne != null and ligne.visible: lignes.append(ligne)
			if lignes.is_empty(): continue
			var k := 0 if poids[0] <= poids[1] else 1
			poids[k] += lignes.size() + 1
			var pile := _carte(cotes[k], modele[0], modele[1], modele[2])
			for ligne: Control in lignes:
				ligne.reparent(pile, false)
				_habiller_ligne(ligne)
		if titre == "Raccourcis clavier":
			var pile := _carte(cotes[0], "RACCOURCIS CLAVIER", Rg.TURQUOISE, SVG_CLAVIER)
			Rg.touches(pile, 2)
		# Anciens titres de rubrique : leurs noms restent lus par les autres écrans, la carte les remplace ici.
		for reste: Control in colonne.get_children():
			reste.hide()
		var bulle := colonne.find_child("PreferencesSoundInfo", true, false) as Control
		if bulle != null and cotes[0].get_child_count() > 0:
			bulle.reparent(cotes[0].get_child(0).find_child("Entete", true, false), false)
		colonne.add_child(cartes)
		Visuel.marquer(cartes)
	var jauge: Callable = parts.get("jauge", Callable())
	var vitesse := page.find_child("PreferencesLeagueSpeed", true, false) as Control
	if jauge.is_valid() and vitesse != null: parts.lire_vitesse.append(Rg.cadran_vitesse(vitesse, jauge))
	for volume: SpinBox in page.find_children("*", "SpinBox", true, false): _curseur(volume, page)
	var remise := page.find_child("PreferencesReset", true, false) as Button
	if remise != null: Rg.habiller_action(remise)

## Ligne de l'onglet qui porte ce réglage (enfant direct de la colonne).
static func _ligne(colonne: Control, nom: String) -> Control:
	var n: Node = colonne.find_child(nom, true, false)
	while n != null and n.get_parent() != colonne: n = n.get_parent()
	return n as Control

static func _carte(parent: Control, titre: String, couleur: Color, svg: String) -> VBoxContainer:
	var carte := PanelContainer.new()
	var fond := Charte.style_panneau(Charte.PANNEAU_2, Charte.concentrique(Charte.RAYON_CARTE), 0)
	Charte.ombrer(fond, Charte.RAYON_CARTE)
	fond.border_color = couleur
	fond.border_width_left = maxi(3, C.px(7))
	fond.content_margin_left = C.px(32)
	fond.content_margin_right = C.px(32)
	fond.content_margin_top = C.px(16)
	fond.content_margin_bottom = C.px(24)
	carte.add_theme_stylebox_override("panel", fond)
	parent.add_child(carte)
	var pile := C.v(12)
	carte.add_child(pile)
	var entete := C.h(16)
	entete.name = "Entete"
	pile.add_child(entete)
	var picto := Rg._image(svg, couleur, 38)
	picto.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	entete.add_child(picto)
	entete.add_child(C.label(titre, 34, couleur, true, 800))
	return pile

static func _habiller_ligne(ligne: Control) -> void:
	if ligne is Button and not ligne is CheckBox:
		Rg.habiller_action(ligne)
		return
	if ligne is CheckBox: ligne = _case_en_ligne(ligne)
	for n: Node in [ligne] + ligne.find_children("*", "Control", true, false):
		if n is OptionButton:
			Rg.habiller_liste(n, 0)
			for etat: String in ["normal", "hover", "pressed", "disabled"]: n.add_theme_stylebox_override(etat, Rg._pastille(Charte.PANNEAU_3, 18))
			n.fit_to_longest_item = true
			n.clip_text = false
			n.size_flags_horizontal = Control.SIZE_SHRINK_END
		elif n is CheckButton or n is CheckBox: Rg.habiller_interrupteur(n)
		elif n is Button: Rg.habiller_action(n)
		elif n is Label and not ligne.name == "PreferencesLeagueSpeed":
			(n as Label).add_theme_font_override("font", C.BODY)
			(n as Label).add_theme_font_size_override("font_size", C.font_px(24))
			(n as Label).add_theme_color_override("font_color", Charte.IVOIRE)
			(n as Label).size_flags_vertical = Control.SIZE_SHRINK_CENTER

## Case à cocher au libellé collé : le libellé passe à gauche, comme les autres lignes, la bascule à droite.
static func _case_en_ligne(coche: CheckBox) -> Control:
	var rang := C.h(12)
	var parent := coche.get_parent()
	parent.add_child(rang)
	parent.move_child(rang, coche.get_index())
	var libelle := Label.new()
	libelle.text = coche.text
	C.fill(libelle)
	rang.add_child(libelle)
	coche.accessibility_name = coche.text
	coche.text = ""
	coche.reparent(rang, false)
	return rang

## Curseur posé devant le champ du volume : le chiffre suit le glissement, l'enregistrement se fait au lâcher.
static func _curseur(volume: SpinBox, page: Control) -> void:
	var rang := volume.get_parent()
	volume.custom_minimum_size = Vector2(C.px(150), maxi(25, C.px(50)))
	var champ := volume.get_line_edit()
	Rg._police(champ, 24)
	champ.add_theme_color_override("font_color", Charte.IVOIRE)
	champ.add_theme_stylebox_override("normal", Rg._pastille(Charte.PANNEAU_3, 16))
	champ.set_meta("immersive_style_applied", true)
	var curseur := HSlider.new()
	curseur.name = str(volume.name) + "Curseur"
	curseur.max_value = 100
	curseur.step = 1
	curseur.editable = volume.editable
	curseur.focus_mode = Control.FOCUS_NONE
	curseur.custom_minimum_size = Vector2(C.px(380), maxi(25, C.px(50)))
	curseur.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	curseur.set_meta("immersive_style_applied", true)
	var rail := Rg._pastille(Charte.PANNEAU_3, 0)
	rail.content_margin_top = C.px(8)
	rail.content_margin_bottom = C.px(8)
	var plein: StyleBoxFlat = rail.duplicate()
	plein.bg_color = Rg.BLEU
	curseur.add_theme_stylebox_override("slider", rail)
	for etat: String in ["grabber_area", "grabber_area_highlight"]: curseur.add_theme_stylebox_override(etat, plein)
	var bouton := _poignee(Charte.CREME)
	for etat: String in ["grabber", "grabber_highlight"]: curseur.add_theme_icon_override(etat, bouton)
	curseur.add_theme_icon_override("grabber_disabled", _poignee(Charte.IVOIRE_3))
	rang.add_child(curseur)
	rang.move_child(curseur, volume.get_index())
	var suivre := func() -> void:
		if is_instance_valid(curseur) and is_instance_valid(volume):
			curseur.set_value_no_signal(volume.value)
			curseur.editable = volume.editable
	var glisse := [false]
	curseur.drag_started.connect(func() -> void: glisse[0] = true)
	curseur.drag_ended.connect(func(_change: bool) -> void:
		glisse[0] = false
		volume.value = curseur.value)
	curseur.value_changed.connect(func(v: float) -> void:
		if glisse[0]: champ.text = "%d %%" % int(v)
		else: volume.value = v)
	# Un refus d'écriture ou « Réinitialiser » remet la valeur du profil : le curseur relit le champ juste après.
	volume.value_changed.connect(func(_v: float) -> void: suivre.call_deferred())
	var remise := page.find_child("PreferencesReset", true, false) as Button
	if remise != null: remise.pressed.connect(func() -> void: suivre.call_deferred())
	curseur.ready.connect(func() -> void: suivre.call_deferred())

static func _poignee(couleur: Color) -> Texture2D:
	var cote := maxi(14, C.px(30))
	var image := Image.new()
	if image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d"><circle cx="%d" cy="%d" r="%d" fill="#%s"/></svg>' % [cote, cote, cote / 2, cote / 2, cote / 2 - 1, couleur.to_html(false)]) != OK: return null
	return ImageTexture.create_from_image(image)
