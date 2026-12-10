extends RefCounted
## Sous-page « Déléguer le match » de l'avant-match (maquette avant-match-delegation C, choix de Léo du 07/12/2026) :
## l'affiche du match à gauche sur la photo, « Qui mène le match ? » à droite avec un visage par choix. Un clic sur un
## visage valide : « Moi » = le coup d'envoi, « Gabi » = le match confié (begin_match { delegated, composition } puis
## delegate, chaînés par app.queued_action). Le survol ou le focus d'un visage montre ce qu'on recevra, jamais un effet
## ni un résultat. La feuille de match (réglage partagé avec la Composition) et, quand la feuille est incomplète, le choix
## « espoir ou match à 22 » restent sur la page. `ecran` : l'avant-match (match_avant.gd).
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/game_skin.gd")
const P = preload("res://ui/immersive08/projection.gd")
const RI = preload("res://ui/contextual/rooms/room_identity.gd")
const CarteClub = preload("res://ui/carte_club_survol.gd")
const BanqueImages = preload("res://ui/banque_images.gd")
const MeteoTexte = preload("res://ui/contextual/meteo_texte.gd")
const Espoir = preload("res://ui/espoir_appel.gd")
const Delegation = preload("res://ui/delegation_dialog.gd")
const Feuille = preload("res://ui/feuille_match.gd")
const Amicaux = preload("res://ui/amicaux.gd")
const CompetitionTag = preload("res://ui/competition_tag.gd")
const GabiVivant = preload("res://guide/coach_portrait_3d.gd")
const GabiPoses = preload("res://guide/coach_portrait.gd")

## Part de la largeur prise par l'affiche : 900 px sur 1920 ; 40 % en petite fenêtre (1280 × 720).
const PART_AFFICHE := 900.0 / 1920.0
const PART_AFFICHE_DENSE := 0.40
## Diamètre d'un visage, en pixels d'un écran 1080p (96 px à 1280 × 720).
const VISAGE := 140.0

static func part() -> float:
	return PART_AFFICHE_DENSE if C.dense() else PART_AFFICHE

# ---- Décor : photo à gauche, ardoise à droite (posés sous le bandeau) ----------------------------------------------

static func decor(ecran, fond: Control, model: Dictionary, next: Dictionary) -> void:
	var id: String = ecran.photo_meteo(next)
	var photo := C.photo(id, Vector2.ZERO, true, .3)
	photo.name = "MatchDelegationPhoto"
	var identite: Dictionary = G.identity(model.get("club", {}))
	BanqueImages.recolorer(photo, id, RI.primary(identite), RI.secondary(identite))
	photo.tooltip_text = ""
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_a_gauche(fond, photo)
	_a_gauche(fond, _degrade("MatchDelegationVoile", [0.0, .22, .45, .78, 1.0], [Color(Charte.NOIR_PANNEAU, .70), Color(Charte.NOIR_PANNEAU, .15), Color(Charte.NOIR_PANNEAU, .20), Color(Charte.NOIR_PANNEAU, .92), Color(Charte.NOIR_PANNEAU, .92)], Vector2.DOWN))
	var ardoise := _degrade("MatchDelegationArdoise", [0.0, .4, 1.0], [Color("2c3338"), Color("20262a"), Color("171b1e")], Vector2(.3, 1.0))
	fond.add_child(ardoise)
	ardoise.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ardoise.anchor_left = part()

static func _a_gauche(fond: Control, noeud: Control) -> void:
	fond.add_child(noeud)
	noeud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	noeud.anchor_right = part()

static func _degrade(nom: String, points: Array, couleurs: Array, vers: Vector2) -> TextureRect:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array(points)
	gradient.colors = PackedColorArray(couleurs)
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2.ZERO
	texture.fill_to = vers
	var rect := TextureRect.new()
	rect.name = nom
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect

# ---- Page -------------------------------------------------------------------------------------------------------

## `pied` : l'aide et la ligne d'état de l'écran, sous l'affiche.
static func construire(ecran, app: Control, model: Dictionary, next: Dictionary, data: Dictionary, play: Button = null, pied: Control = null) -> Control:
	var page := HBoxContainer.new()
	page.name = "MatchDelegationPage"
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_theme_constant_override("separation", 0)
	C.fill(page, true)
	page.add_child(_affiche(ecran, app, next, data, pied))
	page.add_child(_choix(ecran, app, model, next, play))
	return page

# ---- À gauche : l'affiche ---------------------------------------------------------------------------------------

static func _affiche(ecran, app: Control, next: Dictionary, data: Dictionary, pied: Control) -> Control:
	var colonne := VBoxContainer.new()
	colonne.name = "MatchDelegationAffiche"
	colonne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	C.fill(colonne, true, part())
	var vide := Control.new()
	vide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vide.size_flags_vertical = Control.SIZE_EXPAND_FILL
	colonne.add_child(vide)
	var marge := _marges(ecran, 48, 48, 0, 6)
	colonne.add_child(marge)
	var pile := VBoxContainer.new()
	pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pile.add_theme_constant_override("separation", ecran.M(14))
	marge.add_child(pile)
	var largeur: float = app.get_viewport_rect().size.x * part() - ecran.M(48 * 2 + 96 + 22 + 8)
	pile.add_child(_equipe(ecran, next.get("home", {}), "MatchDelegationHome", largeur))
	var heure_ligne := HBoxContainer.new()
	heure_ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heure_ligne.add_theme_constant_override("separation", ecran.M(16))
	if next.get("kickoffLocal") is String and not str(next.kickoffLocal).is_empty():
		var boite := PanelContainer.new()
		boite.add_theme_stylebox_override("panel", _boite(ecran, Charte.CREME, 10, 14, 2))
		var heure: Label = ecran.texte(str(next.kickoffLocal), 34, Charte.ENCRE, true, 800)
		heure.name = "MatchDelegationHeure"
		boite.add_child(heure)
		heure_ligne.add_child(boite)
	var journee: Label = ecran.texte(str(next.get("label", "")).to_upper(), 18, Charte.IVOIRE_2, true, 700)
	journee.name = "MatchDelegationJournee"
	journee.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	journee.clip_text = true
	journee.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	C.fill(journee)
	if Amicaux.est(next):
		journee.clip_text = false
		journee.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		var amical := CompetitionTag.rangee(journee, "amical", app.model, "MatchDelegationCompetition", ecran.M(28))
		amical.alignment = BoxContainer.ALIGNMENT_BEGIN
		C.fill(amical)
		heure_ligne.add_child(amical)
	else: heure_ligne.add_child(journee)
	pile.add_child(heure_ligne)
	pile.add_child(_equipe(ecran, next.get("away", {}), "MatchDelegationAway", largeur))
	var infos := HFlowContainer.new()
	infos.name = "MatchDelegationInfos"
	infos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	infos.add_theme_constant_override("h_separation", ecran.M(12))
	infos.add_theme_constant_override("v_separation", ecran.M(8))
	var stade := P.fixture_venue(next, false)
	if not stade.is_empty(): infos.add_child(_puce(ecran, C.icon_texture("flag", Charte.IVOIRE), stade, "MatchDelegationStade"))
	if next.get("meteo") is Dictionary:
		var ciel := MeteoTexte.libelle(MeteoTexte.annonce(next))
		if not ciel.is_empty(): infos.add_child(_puce(ecran, ecran.icone_meteo(next.meteo, Charte.REPOS), ciel, "MatchDelegationMeteo"))
	var arbitre: Dictionary = data.get("arbitre") if data.get("arbitre") is Dictionary else {}
	if not str(arbitre.get("nom", "")).is_empty():
		infos.add_child(_puce(ecran, C.icon_texture("shield", Charte.IVOIRE_2), "Arbitre : " + str(arbitre.nom), "MatchDelegationArbitre"))
	pile.add_child(infos)
	if pied != null: colonne.add_child(pied)
	return colonne

## Écusson et nom d'un club ; clic : sa fiche.
static func _equipe(ecran, club: Dictionary, nom_noeud: String, largeur: float) -> Button:
	var bouton := _bouton_nu(nom_noeud)
	bouton.custom_minimum_size.y = ecran.M(104)
	bouton.tooltip_text = "Fiche du club : %s" % G.club_name(club)
	bouton.accessibility_name = "Fiche du club %s" % G.club_name(club)
	bouton.add_theme_stylebox_override("focus", _contour(ecran, Charte.IVOIRE, 12))
	bouton.pressed.connect(func(): ecran._ouvrir_club(club))
	var ligne := HBoxContainer.new()
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_theme_constant_override("separation", ecran.M(22))
	ligne.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ligne.offset_left = ecran.M(4)
	bouton.add_child(ligne)
	var ecusson := G.crest(club, ecran.M(96))
	ecusson.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ecusson.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	CarteClub.lier(ecusson, club, true)
	ligne.add_child(ecusson)
	var nom: Label = ecran.texte(G.club_name(club).to_upper(), 54, Charte.IVOIRE, true, 800)
	nom.name = "MatchDelegationNom"
	nom.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ecran._ajuster_nom(nom, int(largeur))
	ligne.add_child(nom)
	return bouton

static func _puce(ecran, image: Texture2D, mot: String, nom: String) -> Control:
	var puce := PanelContainer.new()
	puce.name = nom
	puce.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := _boite(ecran, Color(Charte.NOIR_PANNEAU, .75), 99, 16, 8)
	style.border_color = Charte.FILET
	style.set_border_width_all(1)
	puce.add_theme_stylebox_override("panel", style)
	var ligne := HBoxContainer.new()
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_theme_constant_override("separation", ecran.M(8))
	ligne.add_child(_image(ecran, image, 18))
	ligne.add_child(ecran.texte(mot, 17, Charte.IVOIRE, true, 600))
	puce.add_child(ligne)
	return puce

# ---- À droite : qui mène le match ? -------------------------------------------------------------------------------

static func _choix(ecran, app: Control, model: Dictionary, next: Dictionary, play: Button) -> Control:
	var marge := _marges(ecran, 56, 56, 42, 32)
	C.fill(marge, true, 1.0 - part())
	var corps := VBoxContainer.new()
	corps.name = "MatchDelegationBody"
	corps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corps.add_theme_constant_override("separation", 0)
	marge.add_child(corps)
	var surtitre: Label = ecran.texte("DÉLÉGUER LE MATCH", 16, Charte.IVOIRE_2, true, 800)
	surtitre.name = "MatchPageSurtitle"
	corps.add_child(surtitre)
	var titre: Label = ecran.texte("QUI MÈNE LE MATCH ?", 60, Charte.IVOIRE, true, 800)
	titre.name = "MatchPageTitle"
	corps.add_child(titre)
	_espace(ecran, corps, 8)
	var pastilles := HBoxContainer.new()
	pastilles.name = "MatchDelegationPastilles"
	pastilles.add_theme_constant_override("separation", ecran.M(10))
	pastilles.add_child(_pastille(ecran, "people", "L'adjoint joue", Charte.MORAL, "L'adjoint joue la rencontre à ta place, du coup d'envoi au coup de sifflet final"))
	pastilles.add_child(_pastille(ecran, "rating", "Récit et notes", Charte.CONDITION, "Tu retrouveras le résultat, le récit et les notes du match"))
	pastilles.add_child(_pastille(ecran, "lock", "Définitif à la validation", Charte.INTENSIF, "Le résultat sera définitif quand tu le valideras au bilan"))
	corps.add_child(pastilles)
	_espace(ecran, corps, 32)

	var visages := HBoxContainer.new()
	visages.name = "MatchDelegationQui"
	visages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visages.alignment = BoxContainer.ALIGNMENT_CENTER
	visages.add_theme_constant_override("separation", ecran.M(48))
	corps.add_child(visages)
	var moi := _carte(ecran, "MatchDelegationMoi", "MOI", "Je fais moi-même", "JE DIRIGE", "ball", Charte.OR)
	var gabi := _carte(ecran, "MatchDelegationConfirm", "GABI", "Adjoint", "CONFIER", "lock", Charte.MORAL)
	visages.add_child(moi)
	visages.add_child(gabi)
	_visage_moi(ecran, moi)
	var portrait := _visage_gabi(ecran, app, gabi)

	var pointe := Pointe.new()
	pointe.name = "MatchDelegationPointe"
	pointe.custom_minimum_size.y = ecran.M(20)
	corps.add_child(pointe)

	# Ce qu'on recevra : un contenu par visage, plus la feuille de match et le cadenas.
	var apercu := PanelContainer.new()
	apercu.name = "MatchDelegationApercu"
	apercu.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var style := _boite(ecran, Color(Charte.NOIR_PANNEAU, .62), 22, 28, 18)
	style.border_color = Charte.FILET
	style.set_border_width_all(1)
	apercu.add_theme_stylebox_override("panel", style)
	corps.add_child(apercu)
	var dedans := VBoxContainer.new()
	dedans.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dedans.add_theme_constant_override("separation", ecran.M(20))
	apercu.add_child(dedans)
	var avec: Label = ecran.texte("", 16, Charte.IVOIRE, true, 800)
	avec.name = "MatchDelegationAvec"
	dedans.add_child(avec)

	var heure := str(next.get("kickoffLocal")) if next.get("kickoffLocal") is String and not str(next.get("kickoffLocal")).is_empty() else "Coup d'envoi"
	var avec_moi := _contenu(ecran, "MatchDelegationAvecMoi")
	dedans.add_child(avec_moi)
	avec_moi.add_child(_frise(ecran, "Tu diriges", "ball", Charte.OR, null, heure))
	avec_moi.add_child(_recu(ecran, [["people", "Causeries", Charte.CONDITION], ["tactic", "Consignes en direct", Charte.REPOS], ["renew", "Remplacements", Charte.CONFIANCE]]))
	var avec_gabi := _contenu(ecran, "MatchDelegationAvecGabi")
	dedans.add_child(avec_gabi)

	var choisi: Array = [Callable()]
	var vacant := P.reduced_bench_number(model)
	if vacant != 0 or not Espoir.offer(model).is_empty():
		# Feuille incomplète : le choix prend la place de la frise (la page tient sans défilement).
		var reduit: Label = ecran.lignes(Espoir.vacancy_text(model), 15, Charte.N, 3, false, 500)
		reduit.name = "MatchDelegationReduced"
		avec_gabi.add_child(reduit)
		var confirmer := func():
			var ch: Dictionary = choisi[0].call() if choisi[0].is_valid() else {}
			_libelle(gabi, "CONFIER À 22" if ch.get("id") == "a22" else "CONFIER")
		choisi[0] = Espoir.add_choices(avec_gabi, model, true, confirmer)
		confirmer.call()
	else:
		avec_gabi.add_child(_frise(ecran, "L'adjoint joue", "people", Charte.MORAL, portrait, heure))
		avec_gabi.add_child(_recu(ecran, [["folder", "Récit du match", Charte.CONDITION], ["star", "Notes des joueurs", Charte.REPOS], ["rating", "Chiffres clés", Charte.CONFIANCE]]))

	# Frise et tuiles occupent toute la hauteur ; le choix d'une feuille incomplète reste en haut.
	for contenu: VBoxContainer in [avec_moi, avec_gabi]: contenu.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var filet := ColorRect.new()
	filet.color = Charte.FILET
	filet.custom_minimum_size.y = 1
	filet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dedans.add_child(filet)
	var bas := HBoxContainer.new()
	bas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bas.add_theme_constant_override("separation", ecran.M(18))
	dedans.add_child(bas)
	var feuille_titre: Label = ecran.texte("FEUILLE DE MATCH", 14, Charte.IVOIRE_3, true, 700)
	feuille_titre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bas.add_child(feuille_titre)
	var feuille := Feuille.liste(app, Delegation.composition_confiee(model))
	feuille.custom_minimum_size.x = ecran.M(430)
	feuille.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bas.add_child(feuille)
	var ecart := Control.new()
	ecart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	C.fill(ecart)
	bas.add_child(ecart)
	var cadenas := _cadenas(ecran)
	bas.add_child(cadenas)

	_espace(ecran, corps, 18)
	var pied := HBoxContainer.new()
	pied.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pied.add_theme_constant_override("separation", ecran.M(12))
	corps.add_child(pied)
	var annuler := Button.new()
	annuler.name = "MatchDelegationCancel"
	annuler.text = "Annuler"
	annuler.set_meta("immersive_style_applied", true)
	C.style_bouton_contour(annuler, roundi(20 / .75))
	annuler.pressed.connect(ecran.fermer_page)
	pied.add_child(annuler)
	var echap: Control = ecran._touche("Échap")
	echap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pied.add_child(echap)

	gabi.pressed.connect(func():
		var payload := {"delegated": true, "composition": Delegation.composition_confiee(app.model)}
		if choisi[0].is_valid(): payload.merge(choisi[0].call().payload)
		Delegation.valider(app, payload))
	var meta: Dictionary = model.get("meta", {})
	if Feuille.incomplete(meta):
		gabi.disabled = true
		gabi.tooltip_text = Feuille.infobulle(meta)
	# « Moi » : le même geste que le bouton « Coup d'envoi » de l'avant-match (feuille incomplète : sa propre page).
	moi.pressed.connect(func():
		if app.waiting: return
		ecran._on_kickoff()
		if str(app.management_ui.get("avant_page", "")) == "delegation": app.management_ui["avant_page"] = "")
	if play != null and play.disabled:
		moi.disabled = true
		moi.tooltip_text = play.tooltip_text

	var montrer := func(qui: Button):
		for carte: Button in [moi, gabi]: _allumer(ecran, carte, carte == qui)
		avec.text = "AVEC TOI" if qui == moi else "AVEC GABI"
		avec_moi.visible = qui == moi
		avec_gabi.visible = qui == gabi
		cadenas.modulate.a = 0.0 if qui == moi else 1.0
		pointe.cible = qui
		pointe.queue_redraw()
	for carte: Button in [moi, gabi]:
		carte.mouse_entered.connect(montrer.bind(carte))
		carte.focus_entered.connect(montrer.bind(carte))
	montrer.call(gabi)
	# Action irréversible : le focus part sur « Annuler » (fiche UX 12 §6.5).
	annuler.grab_focus.call_deferred()
	return marge

## Pastille d'état : icône et un mot de la couleur du jeton (jamais la couleur seule), explication en infobulle.
static func _pastille(ecran, icone: String, mot: String, couleur: Color, aide: String) -> Control:
	var pastille := PanelContainer.new()
	pastille.name = "MatchPastille_" + icone
	pastille.tooltip_text = aide
	pastille.accessibility_name = aide
	pastille.mouse_default_cursor_shape = Control.CURSOR_HELP
	pastille.add_theme_stylebox_override("panel", Charte.style_pilule(Color(couleur, .17), Color.TRANSPARENT, ecran.M(14), ecran.M(5)))
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", ecran.M(8))
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_child(_image(ecran, C.icon_texture(icone, couleur), 18))
	var label: Label = ecran.texte(mot, 17, couleur, true, 700)
	ligne.add_child(label)
	pastille.add_child(ligne)
	return pastille

# ---- Les visages ------------------------------------------------------------------------------------------------

## Une carte = un bouton : tout le visage est cliquable. Le texte du bouton est celui de sa pilule (dessinée dedans).
static func _carte(ecran, nom_noeud: String, nom: String, fonction: String, action: String, icone: String, anneau: Color) -> Button:
	var carte := _bouton_nu(nom_noeud)
	carte.text = action
	carte.clip_text = true
	for cle in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color", "font_hover_pressed_color"]:
		carte.add_theme_color_override(cle, Color.TRANSPARENT)
	carte.custom_minimum_size = Vector2(ecran.M(270), ecran.M(VISAGE + 148))
	carte.accessibility_name = "%s, %s : %s" % [nom, fonction, action.capitalize()]
	var pile := VBoxContainer.new()
	pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pile.offset_top = ecran.M(16)
	pile.offset_bottom = -ecran.M(14)
	pile.add_theme_constant_override("separation", 0)
	carte.add_child(pile)
	var disque := Disque.new()
	disque.name = "Visage"
	disque.couleur = anneau
	disque.custom_minimum_size = Vector2(ecran.M(VISAGE), ecran.M(VISAGE))
	disque.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pile.add_child(disque)
	carte.set_meta("disque", disque)
	_espace(ecran, pile, 10)
	var titre: Label = ecran.texte(nom, 28, Charte.IVOIRE, true, 800)
	titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pile.add_child(titre)
	var role: Label = ecran.texte(fonction, 15, Charte.IVOIRE_2, false, 500)
	role.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pile.add_child(role)
	var pousse := Control.new()
	pousse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pousse.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pile.add_child(pousse)
	var pilule := PanelContainer.new()
	pilule.name = "Pilule"
	pilule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pilule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pilule.custom_minimum_size.y = ecran.M(40)
	var ligne := HBoxContainer.new()
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_theme_constant_override("separation", ecran.M(8))
	var image := _image(ecran, null, 18)
	ligne.add_child(image)
	var mot: Label = ecran.texte(action, 18, Charte.IVOIRE, true, 800)
	mot.name = "PiluleTexte"
	ligne.add_child(mot)
	pilule.add_child(ligne)
	pile.add_child(pilule)
	carte.set_meta("pilule", pilule)
	carte.set_meta("pilule_texte", mot)
	carte.set_meta("pilule_image", image)
	carte.set_meta("icone", icone)
	return carte

static func _libelle(carte: Button, action: String) -> void:
	carte.text = action
	(carte.get_meta("pilule_texte") as Label).text = action

## Carte survolée : cadre doré, fond teinté et pilule pleine (crème : le doré plein reste au « Coup d'envoi »).
static func _allumer(ecran, carte: Button, allumee: bool) -> void:
	var cadre := StyleBoxFlat.new()
	cadre.bg_color = Color(Charte.OR, .10) if allumee else Color.TRANSPARENT
	cadre.border_color = Charte.OR if allumee else Color.TRANSPARENT
	cadre.set_border_width_all(2)
	cadre.set_corner_radius_all(ecran.M(20))
	for look in ["normal", "hover", "pressed", "disabled"]: carte.add_theme_stylebox_override(look, cadre)
	var focus := _contour(ecran, Charte.IVOIRE, 20)
	carte.add_theme_stylebox_override("focus", focus)
	var pilule := _boite(ecran, Charte.CREME if allumee else Color.TRANSPARENT, 99, 18, 6)
	pilule.border_color = Charte.CREME if allumee else Charte.BANDEAU_BORD
	pilule.set_border_width_all(1)
	(carte.get_meta("pilule") as PanelContainer).add_theme_stylebox_override("panel", pilule)
	var encre := Charte.ENCRE if allumee else Charte.IVOIRE
	(carte.get_meta("pilule_texte") as Label).add_theme_color_override("font_color", encre)
	(carte.get_meta("pilule_image") as TextureRect).texture = C.icon_texture(str(carte.get_meta("icone")), encre)

## Pas de portrait du manager dans le jeu : le pictogramme d'une personne.
static func _visage_moi(ecran, carte: Button) -> void:
	var disque: Disque = carte.get_meta("disque")
	var icone := _image(ecran, C.icon_texture("person", Charte.IVOIRE), 0)
	disque.fond.add_child(icone)
	var d: float = ecran.M(VISAGE)
	icone.position = Vector2(d, d) * .26
	icone.size = Vector2(d, d) * .48

## Gabi : le même visage que dans le bandeau du jeu (buste 3D), sinon sa planche de poses. Rend le visage posé, repris
## par la petite tête de la frise.
static func _visage_gabi(ecran, app: Control, carte: Button) -> TextureRect:
	var disque: Disque = carte.get_meta("disque")
	var d: float = ecran.M(VISAGE)
	var coach: Variant = app.get("coach")
	if coach is Node and is_instance_valid(coach) and coach.get("portrait") is GabiVivant:
		var vivant := GabiVivant.new()
		vivant.model = coach.portrait.model
		vivant.framing = "visage"
		vivant.reduced_motion = coach.portrait.reduced_motion
		disque.fond.add_child(vivant)
		vivant.position = Vector2.ZERO
		vivant.size = Vector2(d, d)
		vivant.set_render_size(Vector2i.ONE * roundi(d * 2.0))
		return vivant
	return _poses(disque.fond, d)

## Planche de poses de Gabi, cadrée sur le visage dans un disque de diamètre `d`.
static func _poses(parent: Control, d: float) -> TextureRect:
	var poses := GabiPoses.new()
	parent.add_child(poses)
	var agrandi := Vector2(d, d) * 1.45
	poses.size = agrandi
	poses.position = Vector2(d, d) / 2.0 - Vector2(.52, .42) * agrandi
	poses.set_context("territoire")
	return poses

## Visage rond cerclé de la couleur du choix.
class Disque extends Control:
	var couleur := Color.WHITE
	var fond := Panel.new()
	var cercle := Control.new()
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fond.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		add_child(fond)
		cercle.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cercle.draw.connect(func():
			var epais := maxf(2.0, cercle.size.x * .022)
			cercle.draw_arc(cercle.size / 2.0, cercle.size.x / 2.0, 0.0, TAU, 96, couleur, epais, true))
		add_child(cercle)
		resized.connect(_poser)
	func _poser() -> void:
		var style := StyleBoxFlat.new()
		style.bg_color = Charte.PANNEAU_3.lerp(couleur, .3)
		style.set_corner_radius_all(int(size.x / 2.0))
		style.corner_detail = 24
		fond.add_theme_stylebox_override("panel", style)
		fond.size = size
		cercle.size = size
		cercle.queue_redraw()

## Pointe de l'aperçu, sous le visage dont il parle.
class Pointe extends Control:
	var cible: Control
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		item_rect_changed.connect(queue_redraw)
	func _ready() -> void:
		get_tree().process_frame.connect(queue_redraw, CONNECT_ONE_SHOT)
	func _draw() -> void:
		if not is_instance_valid(cible) or cible.size.x <= 0.0: return
		var x := cible.global_position.x + cible.size.x / 2.0 - global_position.x
		var h := size.y * .6
		draw_colored_polygon(PackedVector2Array([Vector2(x - h, size.y + 1.0), Vector2(x, size.y - h), Vector2(x + h, size.y + 1.0)]), Color("151b1e"))
		draw_polyline(PackedVector2Array([Vector2(x - h, size.y), Vector2(x, size.y - h), Vector2(x + h, size.y)]), Charte.FILET, 1.0, true)

# ---- L'aperçu ---------------------------------------------------------------------------------------------------

static func _contenu(ecran, nom: String) -> VBoxContainer:
	var boite := VBoxContainer.new()
	boite.name = nom
	boite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boite.add_theme_constant_override("separation", ecran.M(20))
	return boite

## Frise du match : qui le mène, du coup d'envoi à la fin.
static func _frise(ecran, mot: String, icone: String, couleur: Color, portrait: TextureRect, heure: String) -> Control:
	var frise := VBoxContainer.new()
	frise.name = "MatchDelegationFrise"
	frise.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frise.add_theme_constant_override("separation", ecran.M(12))
	var bande := PanelContainer.new()
	bande.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bande.custom_minimum_size.y = ecran.M(46)
	bande.add_theme_stylebox_override("panel", _boite(ecran, Color(couleur, .28), 10, 14, 4))
	var ligne := HBoxContainer.new()
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_theme_constant_override("separation", ecran.M(8))
	ligne.add_child(_image(ecran, C.icon_texture(icone, Charte.IVOIRE), 18))
	ligne.add_child(ecran.texte(mot.to_upper(), 18, Charte.IVOIRE, true, 800))
	if portrait != null:
		var mini := Disque.new()
		mini.couleur = couleur
		mini.custom_minimum_size = Vector2(ecran.M(28), ecran.M(28))
		mini.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if portrait is GabiVivant:
			var image := _image(ecran, null, 0)
			mini.fond.add_child(image)
			image.size = mini.custom_minimum_size
			# Le buste ne pose sa texture qu'à son entrée dans l'écran : la petite tête la reprend alors.
			portrait.ready.connect(func(): image.texture = portrait.texture)
		else:
			_poses(mini.fond, ecran.M(28))
		ligne.add_child(mini)
	bande.add_child(ligne)
	frise.add_child(bande)
	var rail := Control.new()
	rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rail.custom_minimum_size.y = ecran.M(20)
	rail.draw.connect(func():
		var y := rail.size.y / 2.0
		var r := rail.size.y * .42
		rail.draw_line(Vector2(r, y), Vector2(rail.size.x - r, y), Charte.PANNEAU_3, maxf(2.0, r * .6))
		for x: float in [r, rail.size.x / 2.0, rail.size.x - r]:
			rail.draw_circle(Vector2(x, y), r, Charte.OR if x > rail.size.x / 2.0 + 1.0 else Charte.CREME, true, -1.0, true))
	rail.resized.connect(rail.queue_redraw)
	frise.add_child(rail)
	var heures := HBoxContainer.new()
	heures.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for paire: Array in [[heure, HORIZONTAL_ALIGNMENT_LEFT], ["Mi-temps", HORIZONTAL_ALIGNMENT_CENTER], ["Fin", HORIZONTAL_ALIGNMENT_RIGHT]]:
		var label: Label = ecran.texte(str(paire[0]).to_upper(), 16, Charte.IVOIRE_2, true, 700)
		label.horizontal_alignment = paire[1]
		C.fill(label)
		heures.add_child(label)
	frise.add_child(heures)
	return frise

## Ce qu'on recevra : trois tuiles colorées (icône au-dessus des mots), sur la hauteur libre.
static func _recu(ecran, tuiles: Array) -> Control:
	var rangee := HBoxContainer.new()
	rangee.name = "MatchDelegationRecu"
	rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rangee.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rangee.add_theme_constant_override("separation", ecran.M(14))
	for tuile: Array in tuiles:
		var couleur: Color = tuile[2]
		var boite := PanelContainer.new()
		boite.mouse_filter = Control.MOUSE_FILTER_IGNORE
		boite.add_theme_stylebox_override("panel", _boite(ecran, Color(couleur, .13), 16, 14, 10))
		C.fill(boite)
		var pile := VBoxContainer.new()
		pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pile.alignment = BoxContainer.ALIGNMENT_CENTER
		pile.add_theme_constant_override("separation", ecran.M(12))
		var puce := PanelContainer.new()
		puce.mouse_filter = Control.MOUSE_FILTER_IGNORE
		puce.add_theme_stylebox_override("panel", _boite(ecran, Color(couleur, .22), 14, 12, 12))
		puce.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		puce.add_child(_image(ecran, C.icon_texture(str(tuile[0]), couleur), 36))
		pile.add_child(puce)
		var mot: Label = ecran.lignes(str(tuile[1]).to_upper(), 21, couleur, 2, false, 800)
		mot.add_theme_font_override("font", Charte.TITRE_EXTRA)
		mot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pile.add_child(mot)
		boite.add_child(pile)
		rangee.add_child(boite)
	return rangee

static func _cadenas(ecran) -> Control:
	var boite := PanelContainer.new()
	boite.name = "MatchDelegationDefinitif"
	boite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boite.add_theme_stylebox_override("panel", _boite(ecran, Color(Charte.INTENSIF, .16), 14, 18, 10))
	var ligne := HBoxContainer.new()
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_theme_constant_override("separation", ecran.M(12))
	ligne.add_child(_image(ecran, C.icon_texture("lock", Charte.INTENSIF), 24))
	ligne.add_child(ecran.texte("DÉFINITIF", 20, Charte.INTENSIF, true, 800))
	boite.add_child(ligne)
	return boite

# ---- Petites pièces ---------------------------------------------------------------------------------------------

static func _bouton_nu(nom: String) -> Button:
	var bouton := Button.new()
	bouton.name = nom
	bouton.set_meta("immersive_style_applied", true)
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for look in ["normal", "hover", "pressed", "disabled"]: bouton.add_theme_stylebox_override(look, StyleBoxEmpty.new())
	return bouton

static func _boite(ecran, fond: Color, rayon: float, marge_x: float, marge_y: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fond
	style.set_corner_radius_all(ecran.M(rayon))
	for cote in ["left", "right"]: style.set("content_margin_" + cote, ecran.M(marge_x))
	for cote in ["top", "bottom"]: style.set("content_margin_" + cote, ecran.M(marge_y))
	return style

static func _contour(ecran, couleur: Color, rayon: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.bg_color = Color.TRANSPARENT
	style.border_color = couleur
	style.set_border_width_all(2)
	style.set_corner_radius_all(ecran.M(rayon))
	style.set_expand_margin_all(ecran.M(3))
	return style

static func _image(ecran, texture: Texture2D, taille: float) -> TextureRect:
	var image := TextureRect.new()
	image.texture = texture
	image.custom_minimum_size = Vector2(ecran.M(taille), ecran.M(taille))
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return image

static func _marges(ecran, gauche: float, droite: float, haut: float, bas: float) -> MarginContainer:
	var marge := MarginContainer.new()
	marge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for paire: Array in [["left", gauche], ["right", droite], ["top", haut], ["bottom", bas]]:
		marge.add_theme_constant_override("margin_" + str(paire[0]), ecran.M(paire[1]))
	return marge

static func _espace(ecran, parent: Control, hauteur: float) -> void:
	var vide := Control.new()
	vide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vide.custom_minimum_size.y = ecran.M(hauteur)
	parent.add_child(vide)
