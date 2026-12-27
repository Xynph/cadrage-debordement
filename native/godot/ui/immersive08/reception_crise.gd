extends RefCounted
## Réception : courrier « point de crise » (après trois défaites de suite), en fiche à la place de la lettre : Gabi dit ce
## qui cloche, les chiffres des matchs de la série, puis une ligne par action. Données : model … mails[].crise
## (club-mail.cjs) ; l'état de chaque ligne et la commande à envoyer viennent du moteur, l'écran n'en décide rien.

const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Portrait = preload("res://guide/coach_portrait.gd")

const TYPE := "point_crise"
## Hauteur de la fiche (unités du gabarit) ; en petite fenêtre (720p), elle se resserre pour tenir sans défiler.
const HAUTEUR := 676.0
const HAUTEUR_DENSE := 616.0
const TONS := {"rouge": Charte.PERTE, "orange": Charte.INTENSIF, "vert": Charte.VERT_CLAIR}

static func bloc_mail(app: Control, mail: Variant, largeur: float, sujet: String) -> Control:
	if not mail is Dictionary or str(mail.get("type", "")) != TYPE or not mail.get("crise") is Dictionary: return null
	var crise: Dictionary = mail.crise
	var bloc := Control.new()
	bloc.name = "InboxCrise"
	var dense: bool = C.dense()
	var haut := HAUTEUR_DENSE if dense else HAUTEUR
	bloc.custom_minimum_size = Vector2(C.px(largeur), C.px(haut))
	bloc.set_meta("hauteur_px", float(C.px(haut)))
	bloc.mouse_filter = Control.MOUSE_FILTER_PASS
	var titre := sujet.to_upper()
	var taille := 44
	while taille > 26 and Charte.TITRE_FICHE.get_string_size(titre, HORIZONTAL_ALIGNMENT_LEFT, -1, C.px(taille)).x > C.px(largeur): taille -= 2
	D.text(bloc, 0, 36 if dense else 44, titre, taille, Charte.CREME, 800, largeur).name = "InboxTitle"
	_gabi(bloc, str(crise.get("gabi", "")), largeur, dense)
	var indicateurs: Array = crise.get("indicateurs", []) if crise.get("indicateurs") is Array else []
	var demi := (largeur - 28.0) / 2.0
	for i in mini(4, indicateurs.size()):
		_indicateur(bloc, indicateurs[i], Rect2((i % 2) * (demi + 28.0), (150.0 if dense else 222.0) + floorf(i / 2.0) * (78.0 if dense else 84.0), demi, 76.0))
	var actions: Array = crise.get("actions", []) if crise.get("actions") is Array else []
	for i in mini(4, actions.size()):
		_ligne(app, bloc, actions[i], Rect2(0, (312.0 if dense else 396.0) + i * (76.0 if dense else 70.0), largeur, 72.0 if dense else 62.0))
	# Règle : aucune bulle au survol (les textes du gabarit en posent une d’office).
	for noeud: Control in bloc.find_children("*", "Control", true, false): noeud.tooltip_text = ""
	return bloc

static func _gabi(bloc: Control, replique: String, largeur: float, dense: bool) -> void:
	var haut := 84.0 if dense else 112.0
	var y := 52.0 if dense else 74.0
	var portrait := Portrait.new()
	portrait.name = "CriseGabi"
	bloc.add_child(portrait)
	D.place(portrait, Rect2(24, 44, 150, 98) if dense else Rect2(-10, 58, 210, 152))
	var bulle := D.rect(bloc, Rect2(214, y, largeur - 214, haut), Charte.CREME, 24)
	bulle.name = "CriseBulle"
	var pointe := Polygon2D.new()
	var base := y + haut * 0.4
	pointe.polygon = PackedVector2Array([Vector2(C.px(218), C.px(base)), Vector2(C.px(184), C.px(base + haut * 0.3)), Vector2(C.px(218), C.px(base + haut * 0.28))])
	pointe.color = Charte.CREME
	bloc.add_child(pointe)
	var texte := C.wrap(replique, 24, Charte.ENCRE)
	texte.name = "CriseReplique"
	texte.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bulle.add_child(texte)
	D.place(texte, Rect2(24, 2, largeur - 214 - 48, haut - 4))

static func _indicateur(bloc: Control, donnee: Variant, zone: Rect2) -> void:
	if not donnee is Dictionary: return
	var boite := Control.new()
	boite.name = "CriseIndic_" + str(donnee.get("id", ""))
	boite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bloc.add_child(boite)
	D.place(boite, zone)
	var ton: Color = TONS.get(str(donnee.get("etat", "")), Charte.CREME)
	var barre := 38.0
	D.text(boite, 0, 26.0, str(donnee.get("label", "")), 22, Charte.CREME, 700, zone.size.x - 130)
	D.text(boite, zone.size.x, barre - 10.0, str(donnee.get("affiche", "")), 32, ton, 800, 130, HORIZONTAL_ALIGNMENT_RIGHT)
	D.rect(boite, Rect2(0, barre, zone.size.x, 10), Charte.PANNEAU_3, 5)
	var part := clampf(float(donnee.get("ratio", 0.0)), 0.0, 1.0)
	if part > 0.0: D.rect(boite, Rect2(0, barre, maxf(10.0, zone.size.x * part), 10), ton, 5)
	var eux: Variant = donnee.get("eux")
	if not eux is String or str(eux).is_empty(): return
	var repere: Variant = donnee.get("repere")
	if repere is float or repere is int:
		D.rect(boite, Rect2(clampf(float(repere), 0.0, 1.0) * zone.size.x - 2.0, barre - 5.0, 4, 22), Charte.CREME, 2)
	D.text(boite, zone.size.x, barre + 34.0, "Eux  " + str(eux), 20, Charte.GRIS_VERT, 600, zone.size.x, HORIZONTAL_ALIGNMENT_RIGHT)

static func _ligne(app: Control, bloc: Control, action: Variant, zone: Rect2) -> void:
	if not action is Dictionary: return
	var id := str(action.get("id", ""))
	var etat := str(action.get("etat", "libre"))
	var fond := D.rect(bloc, zone, Charte.PANNEAU_2, 12)
	fond.name = "CriseLigne_" + id
	var l := zone.size.x
	var milieu := zone.size.y / 2.0
	D.text(fond, 16, milieu + 9.0, str(action.get("titre", "")), 27, Charte.CREME, 800, 196)
	var texte := str(action.get("texte", ""))
	if etat == "delegue": texte = "Confié au staff"
	elif etat == "indisponible" and not str(action.get("motif", "")).is_empty(): texte = str(action.motif)
	D.text(fond, 224, milieu + 8.0, texte, 22, Charte.GRIS_VERT, 600, l - 224 - 190, HORIZONTAL_ALIGNMENT_LEFT, true).name = "CriseTexte_" + id
	var ecran: Variant = action.get("ecran")
	var libelle := str(action.get("bouton", "Voir"))
	var appui := Callable()
	if etat == "libre" and action.get("commande") is Dictionary:
		appui = _envoyer.bind(app, action.commande)
	elif ecran is String and not str(ecran).is_empty():
		if etat != "fait": libelle = "Voir"
		if etat != "fait": appui = _ouvrir.bind(app, str(ecran))
	if etat == "fait": libelle = "✓ Fait"
	var hauteur := 62.0 if C.dense() else 46.0
	var bouton := D.button(fond, Rect2(l - 176, (zone.size.y - hauteur) / 2.0, 164, hauteur), libelle, appui, false, "", true, app.accent, "CriseBouton_" + id)
	C.style_bouton_contour(bouton, 23)
	# Marges serrées : le bouton garde la hauteur de sa ligne.
	for look: String in ["normal", "hover", "pressed", "disabled"]:
		var serre: StyleBoxFlat = bouton.get_theme_stylebox(look).duplicate()
		serre.content_margin_top = 0
		serre.content_margin_bottom = 0
		bouton.add_theme_stylebox_override(look, serre)
	bouton.alignment = HORIZONTAL_ALIGNMENT_CENTER
	if etat == "fait":
		var plein: StyleBoxFlat = bouton.get_theme_stylebox("disabled").duplicate()
		plein.bg_color = Charte.VERT_FRANC
		plein.border_color = Charte.VERT_FRANC
		for look: String in ["normal", "disabled"]: bouton.add_theme_stylebox_override(look, plein)
		bouton.add_theme_color_override("font_disabled_color", Charte.CREME)
	bouton.disabled = not appui.is_valid()

static func _envoyer(app: Control, commande: Dictionary) -> void:
	var nom := str(commande.get("name", ""))
	var charge: Dictionary = commande.get("payload", {}) if commande.get("payload") is Dictionary else {}
	# La réunion du groupe se tient dans le panneau de conversation habituel (deux échanges avec le capitaine).
	if nom == "conversation_groupe_ouvrir":
		load("res://ui/conversation_panneau.gd").parler_groupe(app, str(charge.get("invitation", "")))
		return
	if not nom.is_empty(): app._command(nom, charge)

static func _ouvrir(app: Control, ecran: String) -> void:
	load("res://ui/club_mail.gd").open_screen(app, ecran, "")
