extends RefCounted
## Bloc « Impact face à l'adversaire » de la Composition (maquette 10-composition-1) : six duels projetés par le staff
## (moteur : decisions.preparation.domains, own / opponent) en LETTRES du staff (échelle du Niveau, relative à notre
## effectif ; jamais le chiffre du moteur), écart en ▲ / ▼ / = (jamais la couleur seule),
## vigilance physique de la feuille, lecture « au près » et « au large », lien vers le dossier adverse, bulle de Gabi
## qui porte l'avis du staff sur la feuille (selection.staffAdvice).
## Onglet « Face à … » de la liste de la Composition : panneau large, duels à gauche et avis du staff à droite.
## Exemple : `Impact.build(app, page, Rect2(794, 248, 1454, 1050), "Northmere Blues")`.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Selection = preload("res://ui/immersive08/tactics_selection.gd")
const PersonName = preload("res://ui/person_name.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Prochain = preload("res://ui/immersive08/prochain_match.gd")
const Amicaux = preload("res://ui/amicaux.gd")
const CarteClub = preload("res://ui/carte_club_survol.gd")
const PORTRAIT = preload("res://guide/coach_portrait.gd")
## Duels dans l'ordre de la maquette : [clé du moteur, libellé, libellé court].
const DUELS := [["scrum", "Mêlée", "mêlée"], ["lineout", "Touche", "touche"], ["power", "Puissance des avants", "puissance"],
	["backs", "Passe et vitesse", "passe et vitesse"], ["kick", "Jeu au pied", "jeu au pied"], ["discipline", "Discipline", "discipline"]]
const PRES := ["scrum", "lineout", "power"]
const LARGE := ["backs", "kick"]
## Écart en couleur franche (▲ vert / ▼ rouge, avec le signe) : options du terrain vertical (tactics_vertical.gd).
static var colore := false

## Projection du staff pour la rencontre affichée. Avant un amical, le moteur projette encore la 1re journée : ses duels ne
## sont pas ceux de l'adversaire annoncé, ils attendent le jour du match.
static func rapport(app: Control) -> Dictionary:
	var preparation: Variant = app.model.get("decisions", {}).get("preparation")
	if not preparation is Dictionary: return {}
	var rencontre := Prochain.rencontre(app)
	if Amicaux.est(rencontre):
		var nous: Variant = app.model.get("club", {}).get("id")
		var eux: Dictionary = rencontre.get("away", {}) if rencontre.get("home", {}).get("id") == nous else rencontre.get("home", {})
		if CarteClub.cle(preparation.get("opponent", {}).get("id", "")) != CarteClub.cle(eux.get("id", "")): return {}
	return preparation

static func _attente_mot(app: Control) -> String:
	return "Projection livrée le jour du match" if Amicaux.est(Prochain.rencontre(app)) else "Projection livrée la semaine du match"

static func build(app: Control, page: Control, zone: Rect2, adversaire: String, choisir: Callable = Callable()) -> Panel:
	var bloc := D.rect(page, zone, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	bloc.name = "TacticsImpact"
	bloc.mouse_filter = Control.MOUSE_FILTER_PASS
	var w := zone.size.x
	var titre_impact := Kit.titre(bloc, 24, 40 if colore else 34, "Impact face à " + adversaire if not adversaire.is_empty() else "Impact face à l’adversaire", 26 if colore else 24, w - 48)
	if colore: titre_impact.add_theme_font_override("font", Charte.TITRE_FICHE)
	D.line(bloc, Vector2(24, 52 if colore else 46), Vector2(w - 24, 52 if colore else 46), Charte.FILET)
	var domaines: Array = rapport(app).get("domains", [])
	var valeurs := {}
	for domaine: Variant in domaines:
		if domaine is Dictionary: valeurs[str(domaine.get("key", ""))] = domaine
	var y := 74.0
	var large := w > 1000
	var colonne := (700.0 if C.dense() else 760.0) if large else w
	var rencontre := Prochain.rencontre(app) if valeurs.is_empty() and large else {}
	if not rencontre.is_empty():
		return _attente(app, bloc, zone.size, rencontre, choisir)
	if valeurs.is_empty():
		var attente := Kit.texte(bloc, 24, y, _attente_mot(app), Charte.IVOIRE_2, colonne - 48)
		attente.name = "TacticsNoReport"
		y += 30
	else:
		# Libellé le plus long entier (« Puissance des avants » en petite fenêtre) : la colonne adverse s'écarte d'autant.
		var ecart_libelle := 0.0
		for duel: Array in DUELS: ecart_libelle = maxf(ecart_libelle, Kit.largeur(str(duel[1]), 18) + 14.0 - 190.0)
		for i in DUELS.size():
			_duel(app, bloc, i, y + i * 38, colonne, DUELS[i], valeurs.get(DUELS[i][0], {}), ecart_libelle)
		y += DUELS.size() * 38 + 16
	_lignes(app, bloc, y, colonne, valeurs)
	if large: _gabi(app, bloc, Rect2(colonne, 70, w - colonne - 22, 270), choisir)
	else: _gabi(app, bloc, Rect2(22, zone.size.y - 210, w - 44, 196), choisir)
	return bloc

## Match encore loin, projection du staff pas encore rendue : l'affiche et son compte à rebours, la vigilance et l'avis du
## staff, puis les amicaux de la reprise (ou la suite du calendrier).
static func _attente(app: Control, bloc: Panel, taille: Vector2, rencontre: Dictionary, choisir: Callable) -> Panel:
	var w := taille.x
	var carte := Prochain.affiche(app, bloc, Rect2(20, 68, w - 40, 420), rencontre, "TacticsAffiche")
	var mot := _attente_mot(app)
	D.text(carte, (w - 40) / 2.0, 404, mot, 20, Charte.IVOIRE_2, 700, 460, HORIZONTAL_ALIGNMENT_CENTER).name = "TacticsNoReport"
	var colonne := 700.0 if C.dense() else 760.0
	_lignes(app, bloc, 506, colonne, {})
	_gabi(app, bloc, Rect2(colonne, 502, w - colonne - 22, 196), choisir)
	var haut := 716.0
	var reste := minf(taille.y - haut - 20.0, 300.0)
	if reste < 150.0: return bloc
	var amicaux := Prochain.amicaux(app)
	Kit.titre(bloc, 24, haut + 28, "Amicaux de la reprise" if not amicaux.is_empty() else "La suite", 26, w - 48).add_theme_font_override("font", Charte.TITRE_FICHE)
	var corps := Rect2(20, haut + 46, w - 40, reste - 46)
	if amicaux.is_empty(): Prochain.lignes_suite(app, bloc, corps, Prochain.suite(app, rencontre, 3))
	else: Prochain.cartes_amicaux(app, bloc, corps, func(): load("res://ui/reprise_dialog.gd").open(app))
	return bloc

static func _nombre(valeur: Variant) -> Variant:
	return float(valeur) if (valeur is int or valeur is float) and is_finite(float(valeur)) else null

## Un duel : ligne entière cliquable vers le dossier adverse de la préparation (survol = fond plus clair).
static func _duel(app: Control, bloc: Control, rang: int, y: float, w: float, duel: Array, domaine: Dictionary, plus: float = 0.0) -> void:
	var nous: Variant = _nombre(domaine.get("own"))
	var eux: Variant = _nombre(domaine.get("opponent"))
	var ligne := Button.new()
	ligne.name = "TacticsDuel_" + str(duel[0])
	Kit.styler_ligne(ligne, Charte.PANNEAU)
	bloc.add_child(ligne)
	D.place(ligne, Rect2(14, y, w - 28, 38))
	ligne.pressed.connect(func(): app.Immersive.open_preparation(app, 0))
	if rang > 0: D.line(ligne, Vector2(8, 0), Vector2(w - 36, 0), Charte.PANNEAU_2)
	var barre := 100.0
	var gras := Kit.texte_gras()
	# Lettres du staff (échelle du Niveau, relative à notre effectif), barres au cran de la lettre : aucun chiffre.
	var ref := Notation.reference_effectif(app.model)
	var i_nous := Notation.indice(nous, ref)
	var i_eux := Notation.indice(eux, ref)
	var part := func(i: int) -> float: return float(i + 1) / float(Notation.LETTRES.size())
	Notation.pastille_noeud(ligne, 14, 19, i_nous, 30, "TacticsDomainOwn")
	if nous != null: D.rect(ligne, Rect2(56 + barre * (1.0 - part.call(i_nous)), 12, barre * part.call(i_nous), 13), (Notation.couleur(i_nous) if colore else Charte.club_trait(app.accent)), Charte.RAYON_PILULE)
	Kit.texte(ligne, 256 + plus / 2.0, 25, str(duel[1]), Charte.IVOIRE, 190 + plus, 18, HORIZONTAL_ALIGNMENT_CENTER)
	var barre_eux := 76.0 if colore else barre
	if eux != null: D.rect(ligne, Rect2(358 + plus, 12, barre_eux * part.call(i_eux), 13), Charte.IVOIRE_2, Charte.RAYON_PILULE)
	Notation.pastille_noeud(ligne, (442.0 if colore else 466.0) - 4.0 + plus, 19, i_eux, 30, "TacticsDomainOpponent")
	var libelle := "%s : %s contre %s" % [duel[1], Notation.texte_lettre(i_nous), Notation.texte_lettre(i_eux)]
	if nous != null and eux != null:
		var ecart := i_nous - i_eux
		var texte := "▲" if ecart > 0 else ("▼" if ecart < 0 else "=")
		var teinte := (Charte.GAIN if ecart > 0 else (Charte.PERTE if ecart < 0 else Charte.IVOIRE_2)) if colore else (Charte.IVOIRE if ecart >= 0 else Charte.IVOIRE_2)
		if colore: D.rect(ligne, Rect2(w - 36 - 70, 7, 74, 24), Color(teinte, .18), Charte.RAYON_PILULE).mouse_filter = Control.MOUSE_FILTER_IGNORE
		var e := D.text(ligne, w - 36 - (4.0 if colore else 0.0), 25, texte, 18, teinte, 700, 70, HORIZONTAL_ALIGNMENT_RIGHT, true)
		e.add_theme_font_override("font", gras)
		e.name = "TacticsDomainGap"
		libelle += " (%s)" % texte
	ligne.accessibility_name = libelle + " · ouvrir le dossier adverse"

## Vigilance (joueurs de la feuille sous 80 % : noms cliquables, fiche + mini-fiche, jamais coupés ; au-delà de deux
## lignes, menu déroulant « + n »), au près, au large, lien vers le dossier adverse.
static func _lignes(app: Control, bloc: Control, y: float, w: float, valeurs: Dictionary) -> void:
	var sous: Array = []
	for slot in 23:
		var person := Selection.occupant(app.model, slot)
		var forme: Variant = person.get("condition")
		if (forme is int or forme is float) and float(forme) < 80: sous.append(person)
	Kit.etiquette(bloc, 24, y + 22, "Vigilance", 120)
	var vigilance := Control.new()
	vigilance.name = "TacticsVigilance"
	vigilance.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bloc.add_child(vigilance)
	D.place(vigilance, Rect2(150, y, w - 172, 60))
	var hauteur := 36.0
	if sous.is_empty():
		Kit.texte(vigilance, 0, 23, "Aucune alerte physique sur la feuille", Charte.IVOIRE, w - 172)
	else:
		var morceaux: Array = [{"texte":"! %d sous 80 %% :" % sous.size(), "couleur":Charte.D}]
		for i in sous.size():
			if i > 0: morceaux.append({"texte":"·", "couleur":Charte.IVOIRE_2})
			morceaux.append({"texte":Kit.casse(str(sous[i].get("name", "")), true), "joueur":str(sous[i].get("id", ""))})
		var pose := Kit.flux(app, vigilance, 0, 23, w - 172 - 70, morceaux, 17, 24, 2, "TacticsVigilance")
		hauteur = 12.0 + maxf(24.0, Kit.hauteur_ligne(17) + 2) * maxi(1, int(pose.lignes))
		if int(pose.omis) > 0: _autres(app, vigilance, Rect2(w - 172 - 64, 4, 64, 28), sous)
	D.line(bloc, Vector2(24, y + hauteur), Vector2(w - 24, y + hauteur), Charte.PANNEAU_2)
	var lignes: Array = []
	if not valeurs.is_empty():
		lignes.append(["Au près", _resume(valeurs, PRES), "TacticsClose"])
		lignes.append(["Au large", _resume(valeurs, LARGE), "TacticsWide"])
	for i in lignes.size():
		var entree: Array = lignes[i]
		var haut := y + hauteur + i * 34
		Kit.etiquette(bloc, 24, haut + 22, str(entree[0]), 120)
		Kit.texte(bloc, 150, haut + 23, str(entree[1]), Charte.IVOIRE, w - 172).name = str(entree[2])
		D.line(bloc, Vector2(24, haut + 32), Vector2(w - 24, haut + 32), Charte.PANNEAU_2)
	var lien := Kit.lien(bloc, Rect2(16, y + hauteur + lignes.size() * 34 + 6, 0, 34), "Voir le dossier adverse →", func(): app.Immersive.open_preparation(app, 0), "TacticsOpponentFile")
	lien.tooltip_text = "Dossier de préparation : forces et habitudes de l’adversaire"

## Menu déroulant (exception autorisée) des joueurs sous 80 % : chaque entrée ouvre la fiche du joueur.
static func _autres(app: Control, parent: Control, zone: Rect2, joueurs: Array) -> MenuButton:
	var menu := MenuButton.new()
	menu.name = "TacticsVigilanceMore"
	menu.text = "tous ▾"
	menu.flat = true
	menu.add_theme_font_override("font", Charte.texte_moyen())
	menu.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(17)))
	for couleur in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: menu.add_theme_color_override(couleur, Charte.IVOIRE)
	var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_PETIT, 2)
	focus.set_border_width_all(2)
	menu.add_theme_stylebox_override("focus", focus)
	var liste := menu.get_popup()
	_styler_menu(liste)
	for i in joueurs.size():
		var forme: Variant = joueurs[i].get("condition")
		liste.add_item("%s · %d %%" % [Kit.casse(str(joueurs[i].get("name", ""))), roundi(float(forme))], i)
	liste.id_pressed.connect(func(index: int): app.navigation_controller.open_entity({"kind":"player", "id":str(joueurs[index].get("id", ""))}))
	parent.add_child(menu)
	D.place(menu, zone)
	return menu

static func _styler_menu(liste: PopupMenu) -> void:
	liste.add_theme_stylebox_override("panel", Charte.sans_ombre(C.box(Charte.PANNEAU_3, Charte.FILET, Charte.RAYON_CARTE, 6)))
	liste.add_theme_stylebox_override("hover", C.box(Charte.PANNEAU_2, Color.TRANSPARENT, Charte.RAYON_PETIT, 4))
	liste.add_theme_font_override("font", Charte.TEXTE)
	liste.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(18)))
	liste.add_theme_color_override("font_color", Charte.IVOIRE)
	liste.add_theme_color_override("font_hover_color", Charte.IVOIRE)

static func _resume(valeurs: Dictionary, cles: Array) -> String:
	var morceaux: Array[String] = []
	for duel: Array in DUELS:
		if duel[0] not in cles: continue
		var domaine: Dictionary = valeurs.get(duel[0], {})
		var nous: Variant = _nombre(domaine.get("own"))
		var eux: Variant = _nombre(domaine.get("opponent"))
		if nous == null or eux == null: continue
		var ref := Notation.reference_effectif(Notation.modele)
		var ecart := Notation.indice(nous, ref) - Notation.indice(eux, ref)
		morceaux.append("%s %s" % [duel[2], "▲" if ecart > 0 else ("▼" if ecart < 0 else "=")])
	if morceaux.is_empty(): return "—"
	var texte := " · ".join(morceaux)
	return texte.left(1).to_upper() + texte.substr(1)

## Bulle de Gabi : l'avis du staff sur la feuille, au plus trois conseils sur deux lignes chacun, jamais coupés en
## « … » ; les deux noms ouvrent la fiche (survol = mini-fiche), « n° X → » montre les candidats du poste.
static func _gabi(app: Control, bloc: Control, zone: Rect2, choisir: Callable) -> void:
	var portrait := 120.0
	var largeur := zone.size.x - portrait - 8
	var bulle := D.rect(bloc, Rect2(zone.position, Vector2(largeur, zone.size.y)), Charte.PANNEAU_2, Charte.RAYON_CARTE)
	bulle.name = "TacticsStaffAdvice"
	bulle.mouse_filter = Control.MOUSE_FILTER_PASS
	Kit.marqueur(bulle, Rect2(6, 10, 4, 24), Charte.club_trait(app.accent))
	Kit.etiquette(bulle, 24, 28, "Gabi · avis du staff", 300)
	var data: Variant = app.model.get("selection", {}).get("staffAdvice")
	var conseils: Array = data.get("conseils", []) if data is Dictionary else []
	var texte_l := largeur - 34
	if data is Dictionary and conseils.is_empty():
		Kit.texte(bulle, 24, 58, "Ton staff valide ta feuille.", Charte.IVOIRE, texte_l).name = "TacticsStaffAdviceAgree"
	elif conseils.is_empty():
		# Plus de mode d'emploi (règle du 21/11/2026) : seulement la raison du moteur quand la feuille est incomplète.
		var erreurs: Array = app.model.get("selection", {}).get("errors", [])
		if not erreurs.is_empty(): Kit.flux(app, bulle, 22, 58, texte_l, [{"texte":"! " + str(erreurs[0]), "couleur":Charte.D}], 17, 22, 6, "TacticsStaffAdviceText")
		else: Kit.texte(bulle, 24, 58, "Pas d’avis du staff pour cette feuille.", Charte.IVOIRE_2, texte_l).name = "TacticsStaffAdviceVide"
	var interligne := maxf(22.0, Kit.hauteur_ligne(17) + 2)
	var pas := 2 * interligne + 8
	for i in mini(conseils.size(), 2 if C.dense() else 3):
		var conseil: Dictionary = conseils[i]
		var cadre := Control.new()
		cadre.name = "TacticsStaffAdvice%d" % i
		cadre.mouse_filter = Control.MOUSE_FILTER_PASS
		cadre.tooltip_text = str(conseil.get("texte", ""))
		cadre.set_meta("court", str(conseil.get("court", "")))
		bulle.add_child(cadre)
		D.place(cadre, Rect2(24, 36 + i * pas, texte_l, pas))
		var slot := int(conseil.get("slot", -1))
		var morceaux: Array = []
		if conseil.has("staffId") and conseil.has("chosenId"):
			morceaux.append({"texte":Kit.casse(str(conseil.get("staffName", "")), true), "joueur":str(conseil.staffId)})
			morceaux.append({"texte":"plutôt que"})
			morceaux.append({"texte":Kit.casse(str(conseil.get("chosenName", "")), true), "joueur":str(conseil.chosenId)})
			if slot >= 0 and choisir.is_valid(): morceaux.append({"texte":"n° %d →" % (slot + 1), "action":func(): choisir.call(slot)})
			var raison := str(conseil.get("court", "")).get_slice(" · ", 1)
			if not raison.is_empty(): morceaux.append({"texte":"· " + raison, "couleur":Charte.IVOIRE_2})
		else:
			morceaux.append({"texte":str(conseil.get("court", conseil.get("texte", "")))})
		Kit.flux(app, cadre, 0, 20, texte_l, morceaux, 17, 22, 2, "TacticsStaffAdvice%dPart" % i)
	var cadre_gabi := Control.new()
	cadre_gabi.name = "TacticsGabi"
	cadre_gabi.clip_contents = true
	cadre_gabi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bloc.add_child(cadre_gabi)
	D.place(cadre_gabi, Rect2(zone.end.x - portrait, zone.position.y + 50, portrait, 146))
	var visage := PORTRAIT.new() as TextureRect
	visage.name = "TacticsGabiFace"
	cadre_gabi.add_child(visage)
	visage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visage.set_context("tactique")
## Conseils du staff par place (pour marquer les postes contestés) : {slot: texte complet}.
static func avis(app: Control) -> Dictionary:
	var marques := {}
	var data: Variant = app.model.get("selection", {}).get("staffAdvice")
	if not data is Dictionary: return marques
	for conseil: Variant in data.get("conseils", []):
		if conseil is Dictionary: marques[int(conseil.get("slot", -1))] = str(conseil.get("texte", ""))
	return marques
