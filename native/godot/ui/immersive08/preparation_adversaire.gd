extends RefCounted
## Rapport sur l'adversaire (idée n° 10 de la revue FM27, choix de Léo du 23/11/2026) : calculs et petites fenêtres
## communs à l'onglet « Rapport » de la fiche du club (fiche_club_rapport.gd, qui le dessine) et à la sous-page
## « Rapport adverse » de la Préparation (preparation_rapport.gd). Données réelles de la fiche du club (club-sheet.cjs
## `rapport`) : essais de l'historique (minute, origine, profondeur du départ de l'action) et feuilles de match.
## Tout chiffre de zone / tranche / maillot ouvre une petite fenêtre visuelle (Échap, ✕, clic à côté la ferment).
## `page` : un canevas de Préparation (preparation_canvas.gd), dont on réutilise les aides de dessin ;
## `hote` : le nœud plein écran qui reçoit les petites fenêtres.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const Charte = preload("res://ui/charte.gd")
const Fenetre = preload("res://ui/immersive08/fenetre_visuelle.gd")
const Link = preload("res://ui/entity_link.gd")

## Zones de départ de l'action (mètres de la ligne d'essai visée) : [libellé, borne haute incluse].
const ZONES := [["+50 m", 100], ["22-50 m", 50], ["5-22 m", 22], ["0-5 m", 5]]
const ORIGINES := {"j": ["Jeu courant", R.BLEU, "ballon"], "b": ["Ballon porté", R.ORANGE, "people"], "m": ["Mêlée", R.VIOLET, "people"]}
const TRANCHES := 8
## Fréquence d'un titulaire au maillot (choix de Léo) : [seuil bas, couleur, légende], du plus fort au plus faible.
const PALIERS := [[.75, R.VERT, "≥ 75 %"], [.5, Charte.ATTRIBUT_55, "≥ 50 %"], [.3, R.ORANGE, "≥ 30 %"], [0.0, Charte.GRIS_VERT, "< 30 %"]]
static func _etat(page, hote: Control, club_id: int, donnees: Dictionary) -> Dictionary:
	var rapport: Dictionary = donnees.get("rapport", {})
	var effectif := {}
	for joueur: Dictionary in donnees.get("squad", []): effectif[str(joueur.get("id", ""))] = joueur
	return {"page": page, "hote": hote, "club_id": club_id, "effectif": effectif, "rapport": rapport,
		"essais": rapport.get("essais", []), "matchs": int(rapport.get("sheets", 0))}

## XV montré sur le terrain : habituel (titularisations), dernier match, probable (composition automatique).
const MODES_XV := [["habituel", "Habituel"], ["dernier", "Dernier match"], ["probable", "Probable"]]
static var mode_xv := "habituel"

## Joueur au maillot `index` selon le mode, et ses titularisations à ce maillot : [id, titularisations] ou [] (vide).
static func _au_maillot(etat: Dictionary, index: int, mode: String) -> Array:
	var maillots: Array = etat.rapport.get("maillots", [])
	var choix: Array = maillots[index] if index < maillots.size() and maillots[index] is Array else []
	if mode == "habituel":
		return [str(choix[0].get("id", "")), int(choix[0].get("starts", 0))] if not choix.is_empty() else []
	var liste: Variant = etat.rapport.get(mode)
	if not liste is Array or index >= liste.size() or liste[index] == null: return []
	var id := str(liste[index])
	for c: Dictionary in choix:
		if str(c.get("id", "")) == id: return [id, int(c.get("starts", 0))]
	return [id, 0]

## ---- Petites fenêtres ----------------------------------------------------------------------------------

## Liste des essais : minute, adversaire (écusson + nom), score du match, origine, zone ; ligne cliquable = fiche du club.
static func _fenetre_essais(etat: Dictionary, liste: Array, titre: String) -> void:
	var page = etat.page
	var lignes := mini(liste.size(), 10)
	var hauteur := 120.0 + maxf(1, lignes) * 58.0 + 20.0
	var fond := Fenetre.ouvrir(etat.hote, "RapportAdverseFenetre", titre.to_upper(), "", 980, hauteur)
	if liste.is_empty():
		page._texte(fond, 28, 130, "0", 26, Charte.IVOIRE_3, 200)
		return
	var tries := liste.duplicate()
	tries.sort_custom(func(a: Dictionary, b: Dictionary): return int(a.get("minute", 0)) < int(b.get("minute", 0)))
	for i in lignes:
		var essai: Dictionary = tries[i]
		var y := 96.0 + i * 58.0
		page._rayer(fond, Rect2(0, y, 980, 56), i)
		var adverse: Dictionary = page._club(essai.get("opponent"))
		var cible: Button = page._survol_ligne(page._zone(fond, Rect2(0, y, 980, 56), page._ouvrir_club.bind(adverse), "RapportAdverseEssai%d" % i, G.club_name(adverse)))
		cible.mouse_filter = Control.MOUSE_FILTER_STOP
		var minute := D.text(fond, 90, y + 40, "%d′" % int(essai.get("minute", 0)), 30, R.VERT if essai.get("for", false) else R.ROUGE, 800, 70, HORIZONTAL_ALIGNMENT_RIGHT)
		minute.add_theme_font_override("font", Charte.TITRE_FICHE)
		page._crest(fond, adverse, Rect2(110, y + 10, 36, 36))
		page._texte(fond, 156, y + 36, G.club_name(adverse), 19, Charte.IVOIRE, 330)
		var score: Array = essai.get("score", [0, 0])
		var issue := "V" if int(score[0]) > int(score[1]) else "D" if int(score[0]) < int(score[1]) else "N"
		page._pastille(fond, Rect2(500, y + 14, 40, 28), issue, "RapportAdverseIssue%d" % i)
		page._titre(fond, 552, y + 37, "%d–%d" % [int(score[0]), int(score[1])], 22, Charte.IVOIRE, 90)
		var origine: Array = ORIGINES.get(str(essai.get("origin", "j")), ORIGINES.j)
		R.pastille(fond, 660, y + 35, str(origine[0]), origine[1], "", "RapportAdverseEssaiOrigine%d" % i, 16)
		page._etiquette(fond, 950, y + 35, str(ZONES[_zone_de(essai)][0]), 140, HORIZONTAL_ALIGNMENT_RIGHT)

## Titulaires d'un maillot : portrait, nom (fiche), titularisations en barre colorée.
static func _fenetre_maillot(etat: Dictionary, index: int) -> void:
	var page = etat.page
	var maillots: Array = etat.rapport.get("maillots", [])
	var choix: Array = maillots[index] if index < maillots.size() else []
	var hauteur := 120.0 + maxf(1, choix.size()) * 96.0 + 10.0
	var fond := Fenetre.ouvrir(etat.hote, "RapportAdverseFenetre", "MAILLOT %d" % (index + 1), "", 760, hauteur)
	if choix.is_empty():
		page._texte(fond, 28, 130, "—", 26, Charte.IVOIRE_3, 200)
		return
	for i in choix.size():
		var joueur: Dictionary = etat.effectif.get(str(choix[i].get("id", "")), {})
		if joueur.is_empty(): continue
		var y := 92.0 + i * 96.0
		page._rayer(fond, Rect2(0, y, 760, 92), i)
		var portrait := G.portrait(0, 0, joueur)
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fond.add_child(portrait)
		D.place(portrait, Rect2(24, y + 6, 72, 80))
		page._lien_joueur(fond, Rect2(112, y + 8, 360, 40), joueur, 21, "RapportAdverseMaillotJoueur%d" % i, etat.club_id)
		page._texte(fond, 116, y + 74, str(joueur.get("pos", "")), 16, Charte.IVOIRE_2, 300)
		var titul := int(choix[i].get("starts", 0))
		var part := float(titul) / maxf(1.0, float(etat.matchs))
		var teinte := teinte_part(part)
		var rail := D.rect(fond, Rect2(480, y + 40, 160, 12), Charte.PANNEAU_3, Charte.RAYON_PILULE)
		rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var plein := D.rect(fond, Rect2(480, y + 40, maxf(12.0, 160.0 * clampf(part, 0, 1)), 12), teinte, Charte.RAYON_PILULE)
		plein.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page._titre(fond, 736, y + 56, "%d/%d" % [titul, int(etat.matchs)], 26, teinte, 90, HORIZONTAL_ALIGNMENT_RIGHT)

## Survol translucide : la couleur de la case reste visible sous le voile clair.
static func _survol_clair(page, zone: Button) -> void:
	zone.add_theme_stylebox_override("hover", page._style(Color(Charte.IVOIRE, .10), Charte.IVOIRE, 2))
	zone.add_theme_stylebox_override("pressed", page._style(Color(Charte.IVOIRE, .16), Charte.IVOIRE, 2))

## ---- Calculs -------------------------------------------------------------------------------------------

static func _filtre(essais: Array, pour: bool) -> Array:
	return essais.filter(func(e: Dictionary): return bool(e.get("for", false)) == pour)

static func _zone_de(essai: Dictionary) -> int:
	var profondeur := int(essai.get("depth", 0))
	if profondeur <= 5: return 3
	if profondeur <= 22: return 2
	if profondeur <= 50: return 1
	return 0

static func _par_zone(essais: Array) -> Array:
	var comptes: Array = [0, 0, 0, 0]
	for essai: Dictionary in essais: comptes[_zone_de(essai)] += 1
	return comptes

static func _filtre_zone(essais: Array, zone: int) -> Array:
	return essais.filter(func(e: Dictionary): return _zone_de(e) == zone)

static func _tranche(essai: Dictionary) -> int:
	return clampi(int(essai.get("minute", 0)) / 10, 0, TRANCHES - 1)

static func _par_tranche(essais: Array) -> Array:
	var comptes := []
	comptes.resize(TRANCHES)
	comptes.fill(0)
	for essai: Dictionary in essais: comptes[_tranche(essai)] += 1
	return comptes

static func _libelle_tranche(t: int) -> String:
	return "%d-%d′" % [t * 10, (t + 1) * 10] if t < TRANCHES - 1 else "70-80′+"

## Fréquence d'un titulaire au maillot (titularisations / feuilles) : vert ≥ 75 %, citron ≥ 50 %, orange ≥ 30 %, gris.
static func teinte_part(part: float) -> Color:
	for palier: Array in PALIERS:
		if part >= float(palier[0]): return palier[1]
	return Charte.GRIS_VERT

## Texte raccourci (« … ») jusqu'à tenir dans `largeur` unités à la taille `taille` (poids 700).
static func _couper(texte: String, taille: int, largeur: float) -> String:
	if R.largeur(texte, taille) <= largeur: return texte
	var court := texte
	while court.length() > 1 and R.largeur(court + "…", taille) > largeur: court = court.left(court.length() - 1)
	return court.strip_edges() + "…"

static func _nom_court(nom: String) -> String:
	var morceaux := nom.strip_edges().split(" ", false)
	if morceaux.size() <= 1: return nom
	return morceaux[0].left(1) + ". " + " ".join(morceaux.slice(1))
