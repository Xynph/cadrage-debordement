extends RefCounted
## Messages à réponse (idée FM27 n° 20, choix de Léo du 23/11/2026 : A avec des réponses visuelles comme B).
## Catégorie de chaque courrier en pastille de couleur franche (clic = filtre de la liste), non lus en gras avec un point
## de la couleur de la catégorie, et bande rouge « RÉPONSE REQUISE » au bas d'un courrier du club qui attend une
## décision : une tuile par réponse propre au mail (pictogramme + couleur franche de sa famille, libellé) plus
## « Déléguer » (Gabi répond à ta place). Aucun effet n'est annoncé (08/12/2026 : ni flèche ni sens) : seuls un montant,
## la raison d'une réponse indisponible et l'avis de Gabi (la réponse que le moteur dit qu'il donnerait, `adjoint`)
## s'affichent. Un clic sur une tuile ENVOIE la réponse : aucun bouton de confirmation (règle de Léo du 23/11/2026). Une
## fois répondu, la bande dit la réponse donnée, par toi ou par Gabi.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const ClubMail = preload("res://ui/club_mail.gd")

## Couleur franche par catégorie (jetons de la charte) ; le mot et l'icône accompagnent toujours la couleur.
## Huit teintes de données existent dans la charte pour douze catégories : quatre sont des mélanges calculés de
## deux jetons (pas de couleur en dur), chacune restant doublée du mot et du pictogramme. Le citron est réservé aux
## notes 55-64 : « Presse » prend la framboise (perte et confiance mêlées).
## « Sélections » en bleu (maquette A choisie par Léo, décision du directeur du 05/12/2026).
static var FRAMBOISE := Charte.PERTE.lerp(Charte.CONFIANCE, .5)
static var INDIGO := Charte.MORAL.lerp(Charte.CONFIANCE, .5)
static var VERT_EAU := Charte.REPOS.lerp(Charte.GAIN, .5)
static var CIEL := Charte.MORAL.lightened(.45)
static var COULEURS := {"Médical":Charte.PERTE, "Staff":Charte.INTENSIF, "Conseil":Charte.CONFIANCE, "Transferts":Charte.MORAL,
	"Formation":Charte.REPOS, "Compétitions":Charte.GAIN, "Presse":FRAMBOISE, "Sélections":Charte.MORAL,
	"Calendrier":VERT_EAU, "Invitation":INDIGO, "Club":Charte.GRIS_VERT, "Météo":CIEL}
## Famille d'une réponse (moteur : club-mail.cjs, genre) -> [couleur franche, pictogramme] ; pictogramme "" = ✕ écrit.
static var GENRES := {
	"ecran":[Charte.MORAL, "arrow"], "soin":[Charte.REPOS, "heart"], "effort":[Charte.INTENSIF, "train"],
	"jeu":[Charte.GAIN, "tactic"], "promesse":[FRAMBOISE, "star"], "direction":[Charte.CONFIANCE, "shield"],
	"competition":[VERT_EAU, "trophy"], "argent":[Charte.INTENSIF.lerp(Charte.CREME, .45), "money"], "presse":[Charte.GRIS_VERT, "globe"],
	"groupe":[CIEL, "people"], "attente":[INDIGO, "hourglass"], "refus":[Charte.PERTE, ""],
	"neutre":[Charte.GRIS_VERT, "check"]}
## Tuile « Déléguer » : Gabi, l'adjoint, en crème (couleur à part des familles de réponses).
const GABI := Charte.CREME
const ROUGE_BANDE := Charte.PERTE
## Tuiles « remplies » (retouche de Léo du 23/11) : libellé à la taille du corps du message, effets lisibles, grande icône.
const TUILE_H := 96.0
const TAILLE_TITRE := 24
const TAILLE_EFFET := 20
const TAILLE_AVIS := 18
const AVIS := "Avis de Gabi"
## Largeur sous laquelle une tuile est étroite (petit carré d'icône).
const TUILE_MIN := 300.0
const CARRE_ETROIT := 40.0
const CARRE := 76.0
const ICONE := 46
## Marge droite du texte dans la tuile.
const MARGE_D := 14.0
const GAP := 12.0
const FAITE_H := 100.0

static func couleur(service: String) -> Color:
	return COULEURS.get(service, Charte.GRIS_VERT)

static func genre(nom: String) -> Array:
	return GENRES.get(nom, GENRES.neutre)

## Le courrier attend une décision du manager (courrier du club avec réponses).
static func attend(app: Control, message: Dictionary) -> bool:
	return message.has("club_mail") and ClubMail.awaiting(app.model, message.club_mail) and not (message.club_mail.get("reponses", []) as Array).is_empty()

## Le courrier du club a reçu sa réponse (du manager ou de Gabi).
static func repondu(app: Control, message: Dictionary) -> bool:
	return message.has("club_mail") and not ClubMail.answer(app.model, message.club_mail).is_empty()

## Pastille de catégorie : voile + icône + mot, de la couleur de la catégorie ; clic = filtre de la liste sur ce sujet.
static func pastille(parent: Control, rect: Rect2, service: String, icone: String, taille: int, action: Callable) -> Button:
	var teinte := couleur(service)
	var bouton := Button.new()
	bouton.name = "InboxCategoryPill"
	bouton.focus_mode = Control.FOCUS_NONE
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.tooltip_text = service
	for etat in ["normal", "hover", "pressed", "focus"]:
		var fond := C.box(Color(teinte, .36 if etat == "hover" else .24), Color.TRANSPARENT, Charte.RAYON_PETIT, 0)
		Charte.sans_ombre(fond)
		bouton.add_theme_stylebox_override(etat, fond)
	bouton.pressed.connect(action)
	parent.add_child(bouton)
	D.place(bouton, rect)
	var pictogramme := C.icon(icone, C.px(taille), teinte)
	pictogramme.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bouton.add_child(pictogramme)
	D.place(pictogramme, Rect2(8, (rect.size.y - taille) / 2.0, taille, taille))
	var mot := D.text(bouton, 14 + taille, rect.size.y / 2.0 + taille * .36, service.to_upper(), taille - 2, teinte, 700, rect.size.x - taille - 20)
	mot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bouton

static func largeur_pastille(service: String, taille: int) -> float:
	return C.font(700).get_string_size(service.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(taille - 2)).x / C.density + taille + 26.0

## Hauteur de la bande en pied du courrier ouvert : réponse requise (selon la tuile la plus haute), réponse donnée,
## ou 0.
static func hauteur_bande(app: Control, message: Dictionary) -> float:
	if attend(app, message): return 64.0 + _hauteur_gabi(message) + _hauteur_tuiles(message) + 22.0
	if repondu(app, message): return FAITE_H
	return 0.0

## Bande en pied du courrier : « RÉPONSE REQUISE » et ses tuiles (`envoyer(id)` dès le clic ; « deleguer » pour
## Gabi), ou la réponse donnée. `suivant` : courrier suivant non lu. `requise` : la réponse est attendue (À FAIRE) ;
## sinon (routine, comme la météo) la bande reste sobre, sans rouge.
static func bande(card: Panel, app: Control, message: Dictionary, largeur: float, bas: float, echeance: String, requise: bool, envoyer: Callable, suivant: Callable) -> void:
	var h := hauteur_bande(app, message)
	if h <= 0.0: return
	var ouverte := attend(app, message)
	var zone := Panel.new()
	zone.name = "InboxReplyBand" if ouverte else "InboxReplyDone"
	var fond := C.box(C.PANEL.darkened(.25), Color.TRANSPARENT, 0, 0)
	Charte.sans_ombre(fond)
	zone.add_theme_stylebox_override("panel", fond)
	card.add_child(zone)
	D.place(zone, Rect2(0, bas - h, largeur, h))
	var suite := D.button(zone, Rect2(largeur - 40 - 54, (38.0 if ouverte else h / 2.0) - 24, 54, 48), "", suivant, false, "arrow", true, app.accent, "InboxReplyBandNext")
	suite.tooltip_text = "Courrier suivant non lu"
	# Plus rien à lire ailleurs : la flèche n'ouvrirait rien.
	suite.visible = not load("res://ui/immersive08/reception_canvas.gd").next_unread(app, str(message.get("id", ""))).is_empty()
	C.style_bouton_lien(suite, 19)
	if ouverte: _requise(zone, app, message, largeur, echeance, requise, envoyer)
	else: _faite(zone, app, message, largeur, h)

## Largeur d'une tuile : les réponses du mail et « Déléguer » se partagent une seule rangée, pour laisser la lecture.
static func _largeur_tuile(message: Dictionary, largeur: float = -1.0) -> float:
	if largeur < 0.0: largeur = load("res://ui/immersive08/reception_canvas.gd").DETAIL_WIDTH
	var n := (message.club_mail.get("reponses", []) as Array).size() + 1
	return (largeur - 80.0 - GAP * (n - 1)) / n

## Tuiles étroites (cinq et plus) : petit carré d'icône, pour que le libellé garde la place.
static func _carre(largeur_tuile: float) -> float:
	return CARRE if largeur_tuile >= TUILE_MIN else CARRE_ETROIT

## Début du texte dans la tuile, après le carré de l'icône.
static func _texte_x(largeur_tuile: float) -> float:
	var marge := 14.0 if largeur_tuile >= TUILE_MIN else 10.0
	return marge + _carre(largeur_tuile) + marge + 2.0

## Ce que la tuile écrit sous le libellé, [symbole, texte, couleur] : la raison d'une réponse indisponible, sinon son
## seul montant en euros. Ni flèche ni sens d'effet.
static func _details(option: Dictionary) -> Array:
	if not option.get("disponible", false): return [["×", str(option.get("raison", "Indisponible")), C.FAINT]]
	var lignes: Array = []
	for part: String in str(option.get("effets", "")).split(" · ", false):
		if part.contains("€") or part.begins_with("Prise de poste"): lignes.append(["", part.strip_edges(), C.MUTED])
	return lignes

static func _texte_detail(ligne: Array) -> String:
	return str(ligne[1]) if str(ligne[0]).is_empty() else "%s %s" % [ligne[0], ligne[1]]

## L'avis du staff : la réponse que Gabi donnerait aujourd'hui, selon le moteur.
static func _conseillee(mail: Dictionary, option: Dictionary) -> bool:
	var adjoint: Variant = mail.get("avisGabi", mail.get("adjoint"))
	return adjoint is String and option.get("disponible", false) and adjoint == str(option.get("id", ""))

## Lignes du contenu d'une tuile : [lignes du libellé, lignes de chaque détail…] (retour à la ligne, jamais d'ellipse).
static func _contenu(libelle: String, details: Array, largeur: float) -> Array:
	var R = load("res://ui/immersive08/reception_canvas.gd")
	# Mêmes polices que les étiquettes : libellé en gras (C.font(700)), détails en texte courant (C.BODY) ; marge de 4.
	var result: Array = [R.wrapped_lines(libelle, TAILLE_TITRE, largeur - 4.0, C.font(700))]
	for detail: Array in details: result.append(R.wrapped_lines(_texte_detail(detail), TAILLE_EFFET, largeur - 4.0, C.BODY))
	return result

## Hauteur d'une ligne (unités de mise en page) : celle de la police réelle, qui ne descend jamais sous 12 px (petite
## fenêtre : le texte grossit par rapport au gabarit).
static func _ligne_titre() -> float:
	return C.font(700).get_height(maxi(C.plancher, C.px(TAILLE_TITRE))) / C.density + 3.0

static func _ligne_effet() -> float:
	return C.BODY.get_height(maxi(C.plancher, C.px(TAILLE_EFFET))) / C.density + 2.0

static func _ligne_avis() -> float:
	return C.font(700).get_height(maxi(C.plancher, C.px(TAILLE_AVIS))) / C.density + 4.0

static func _hauteur_contenu(lignes: Array, avis: bool) -> float:
	var total := _ligne_titre() * int(lignes[0])
	for i in range(1, lignes.size()): total += _ligne_effet() * int(lignes[i]) + 2.0
	return total + (6.0 if lignes.size() > 1 else 0.0) + (_ligne_avis() + 4.0 if avis else 0.0)

## Hauteur commune des tuiles : la plus haute, jamais sous TUILE_H.
static func _hauteur_tuiles(message: Dictionary) -> float:
	var large := _largeur_tuile(message)
	var w := large - _texte_x(large) - MARGE_D
	var h := TUILE_H
	for option: Dictionary in message.club_mail.get("reponses", []):
		h = maxf(h, _hauteur_contenu(_contenu(str(option.get("libelle", "")), _details(option), w), _conseillee(message.club_mail, option)) + 24.0)
	return h

## L'avis de Gabi du courrier, dans la bande de réponse : sous les yeux au moment de répondre, sans défiler.
static func avis_gabi(message: Dictionary) -> String:
	var mot := str(message.get("club_mail", {}).get("motGabi", ""))
	return "" if mot.is_empty() else "Gabi : « %s »" % mot

## La lettre sans le paragraphe de Gabi (dernier du texte du moteur), que la bande dit déjà.
static func texte_sans_avis(message: Dictionary) -> String:
	var texte := str(message.get("text", ""))
	var mot := str(message.get("club_mail", {}).get("motGabi", ""))
	if not mot.is_empty():
		for amorce: String in ["Gabi ajoute", "Mon avis"]: texte = texte.replace("\n\n%s : « %s »" % [amorce, mot], "")
	return texte

static func _hauteur_gabi(message: Dictionary) -> float:
	var avis := avis_gabi(message)
	if avis.is_empty(): return 0.0
	var R = load("res://ui/immersive08/reception_canvas.gd")
	return _ligne_titre() * R.wrapped_lines(avis, TAILLE_TITRE, R.DETAIL_WIDTH - 90.0, C.font(700)) + 10.0

## Réponse requise : ⚠ + RÉPONSE REQUISE (Anton) + échéance, puis une tuile par réponse et la tuile « Déléguer ».
static func _requise(zone: Panel, app: Control, message: Dictionary, largeur: float, echeance: String, requise: bool, envoyer: Callable) -> void:
	var accent := ROUGE_BANDE if requise else Charte.GRIS_VERT
	D.rect(zone, Rect2(0, 0, largeur, 4), accent, 0).name = "InboxReplyBandRule"
	var x_titre := 40.0
	if requise:
		var alerte := C.icon("warning", C.px(30), ROUGE_BANDE)
		zone.add_child(alerte)
		D.place(alerte, Rect2(40, 16, 30, 30))
		x_titre = 82.0
	var legende := "RÉPONSE REQUISE" if requise else "TA RÉPONSE"
	var titre := D.text(zone, x_titre, 42, legende, 28, Charte.CREME, 700, 320)
	titre.add_theme_font_override("font", Charte.TITRE_FICHE)
	titre.name = "InboxReplyBandTitle"
	if not echeance.is_empty():
		var x_e := x_titre + Charte.TITRE_FICHE.get_string_size(legende, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 22.0
		D.text(zone, x_e, 40, echeance, 19, accent.lightened(.25), 700, 300).name = "InboxReplyBandDue"
	var mail: Dictionary = message.club_mail
	var options: Array = mail.get("reponses", [])
	var adjoint: Variant = mail.get("adjoint")
	var w := _largeur_tuile(message, largeur)
	var h := _hauteur_tuiles(message)
	var haut := 64.0 + _hauteur_gabi(message)
	if haut > 64.0:
		var avis_dit := C.wrap(avis_gabi(message), TAILLE_TITRE, Charte.CREME)
		avis_dit.add_theme_font_override("font", C.font(700))
		avis_dit.name = "InboxReplyBandGabi"
		zone.add_child(avis_dit)
		D.place(avis_dit, Rect2(40, 58, largeur - 80, haut - 64.0))
	var place := func(index: int) -> Rect2: return Rect2(40.0 + index * (w + GAP), haut, w, h)
	var rang := 0
	for option: Dictionary in options:
		var famille := genre(str(option.get("genre", "neutre")))
		var dispo: bool = option.get("disponible", false)
		var id := str(option.get("id", ""))
		var details := _details(option)
		var avis := _conseillee(mail, option)
		var tuile := _tuile(zone, app, place.call(rang), "InboxClubMailReply_" + id, str(option.get("libelle", "")), famille[0], famille[1], details, dispo, envoyer.bind(id), avis)
		tuile.set_meta("option_id", id)
		tuile.set_meta("genre", str(option.get("genre", "neutre")))
		var infobulle := str(option.get("libelle", ""))
		for detail: Array in details: infobulle += "\n" + str(detail[1])
		tuile.tooltip_text = infobulle + ("\n" + AVIS if avis else "")
		rang += 1
	var sans_gabi := [] if adjoint is String else [["×", "Ta décision", C.FAINT]]
	var gabi := _tuile(zone, app, place.call(rang), "InboxClubMailDelegate", "Déléguer à Gabi", GABI, "people", sans_gabi, adjoint is String, envoyer.bind(ClubMail.DELEGUER))
	gabi.tooltip_text = "Gabi répond à ta place" if adjoint is String else "Gabi te laisse décider"

## Tuile de réponse : carré de couleur franche avec le pictogramme, libellé entier, montant ou raison, avis de Gabi.
static func _tuile(zone: Panel, app: Control, rect: Rect2, nom: String, libelle: String, teinte: Color, icone: String, details: Array, actif: bool, action: Callable, avis: bool = false) -> Button:
	var tuile := Button.new()
	tuile.name = nom
	tuile.focus_mode = Control.FOCUS_ALL
	tuile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for etat in ["normal", "hover", "pressed", "focus", "disabled"]:
		var voile := .08 if etat == "disabled" else .32 if etat in ["hover", "pressed"] else .18
		var s := C.box(Color(teinte if etat != "disabled" else Charte.GRIS_VERT, voile), teinte if etat in ["hover", "focus"] else Color(teinte, .0 if etat == "disabled" else .55), Charte.RAYON_PETIT, 0)
		Charte.sans_ombre(s)
		tuile.add_theme_stylebox_override(etat, s)
	tuile.disabled = not actif or app.waiting
	tuile.pressed.connect(action)
	tuile.accessibility_name = libelle
	zone.add_child(tuile)
	D.place(tuile, rect)
	var encre := teinte if actif else Color(Charte.GRIS_VERT, .5)
	var cote := _carre(rect.size.x)
	var texte_x := _texte_x(rect.size.x)
	var dessin: int = ICONE if cote == CARRE else 26
	var carre := D.rect(tuile, Rect2(14 if cote == CARRE else 10, (rect.size.y - cote) / 2.0, cote, cote), encre, Charte.RAYON_PETIT)
	carre.name = "InboxReplyIcon"
	carre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if icone.is_empty():
		D.text(carre, cote / 2.0, cote * .72, "✕", dessin, Charte.ENCRE, 800, cote, HORIZONTAL_ALIGNMENT_CENTER).mouse_filter = Control.MOUSE_FILTER_IGNORE
	else:
		var picto := C.icon(icone, C.px(dessin), Charte.ENCRE)
		carre.add_child(picto)
		D.place(picto, Rect2((cote - dessin) / 2.0, (cote - dessin) / 2.0, dessin, dessin))
	# Libellé et détails entiers (retour à la ligne, jamais d'ellipse), centrés dans la hauteur de la tuile.
	var largeur := rect.size.x - texte_x - MARGE_D
	var lignes := _contenu(libelle, details, largeur)
	var y := maxf(8.0, (rect.size.y - _hauteur_contenu(lignes, avis)) / 2.0)
	var titre := C.wrap(libelle, TAILLE_TITRE, Charte.CREME if actif else Charte.IVOIRE_3, true, 700)
	titre.name = "InboxReplyLabel"
	titre.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	titre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tuile.add_child(titre)
	D.place(titre, Rect2(texte_x, y, largeur, _ligne_titre() * int(lignes[0]) + 2))
	y += _ligne_titre() * int(lignes[0]) + 6.0
	for i in details.size():
		var detail: Array = details[i]
		var etiquette := C.wrap(_texte_detail(detail), TAILLE_EFFET, detail[2], false, 600)
		etiquette.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		etiquette.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tuile.add_child(etiquette)
		etiquette.name = "InboxReplyEffect" # après add_child : InboxReplyEffect, InboxReplyEffect2…
		D.place(etiquette, Rect2(texte_x, y, largeur, _ligne_effet() * int(lignes[i + 1]) + 2))
		y += _ligne_effet() * int(lignes[i + 1]) + 2.0
	if avis:
		var large := minf(largeur, C.font(700).get_string_size(AVIS.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(TAILLE_AVIS)).x / C.density + 20.0)
		var fond := D.rect(tuile, Rect2(texte_x, y + 2.0, large, _ligne_avis()), Color(GABI, .16), 6, Color(GABI, .6))
		fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mot := C.label(AVIS.to_upper(), TAILLE_AVIS, GABI, true, 700)
		mot.name = "InboxReplyAdvice"
		mot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fond.add_child(mot)
		D.place(mot, Rect2(9, 2, large - 12.0, _ligne_avis() - 4.0))
	return tuile

## Réponse donnée : carré de la famille de la réponse, « TA RÉPONSE » ou « GABI A RÉPONDU », libellé.
static func _faite(zone: Panel, app: Control, message: Dictionary, largeur: float, h: float) -> void:
	var mail: Dictionary = message.club_mail
	var choix := ClubMail.chosen_option(app.model, mail)
	var famille := genre(str(choix.get("genre", "neutre")))
	var gabi := ClubMail.delegated(app.model, mail)
	D.rect(zone, Rect2(0, 0, largeur, 4), famille[0], 0).name = "InboxReplyDoneRule"
	var carre := D.rect(zone, Rect2(40, (h - 64) / 2.0, 64, 64), famille[0], Charte.RAYON_PETIT)
	carre.name = "InboxReplyIcon"
	if str(famille[1]).is_empty(): D.text(carre, 32, 47, "✕", 38, Charte.ENCRE, 800, 64, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		var picto := C.icon(famille[1], C.px(38), Charte.ENCRE)
		carre.add_child(picto)
		D.place(picto, Rect2(13, 13, 38, 38))
	var qui := D.text(zone, 124, h / 2.0 - 10, "GABI A RÉPONDU" if gabi else "TA RÉPONSE", 17, GABI if gabi else C.MUTED, 700, 320)
	qui.name = "InboxReplyDoneWho"
	if gabi:
		var badge := C.icon("people", C.px(20), GABI)
		zone.add_child(badge)
		D.place(badge, Rect2(124 + C.font(700).get_string_size("GABI A RÉPONDU", HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 10, h / 2.0 - 28, 20, 20))
	D.text(zone, 124, h / 2.0 + 24, str(choix.get("libelle", "")), 24, Charte.CREME, 700, largeur - 124 - 120).name = "InboxReplyDoneLabel"
