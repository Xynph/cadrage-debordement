extends RefCounted
## JETABLE (maquettes #1837, 14/12/2026) : rien n'est branché dans le jeu. Lit un fichier de certitudes calculé
## par le module de la branche de #1837 (CD_MAQUETTE_CERT) et dessine, avec les jetons de charte.gd, les trois
## propositions A (classement), B (avant-match), C (courrier). Sans la variable, tout reste vide : le jeu est inchangé.

const Charte = preload("res://ui/charte.gd")
const D = preload("res://ui/immersive08/primitives.gd")

static var _donnees := {}
static var _brut := {}
static var _charge := false

static func _lire() -> void:
	if _charge: return
	_charge = true
	var chemin := OS.get_environment("CD_MAQUETTE_CERT")
	if chemin.is_empty() or not FileAccess.file_exists(chemin): return
	var lu: Variant = JSON.parse_string(FileAccess.get_file_as_string(chemin))
	if lu is Dictionary:
		_brut = lu
		for ligne: Dictionary in lu.get("evalue", []): _donnees[str(int(ligne.clubId))] = ligne

static func actif(variante: String) -> bool:
	_lire()
	return not _donnees.is_empty() and OS.get_environment("CD_MAQUETTE").contains(variante)

static func du_club(id: Variant) -> Dictionary:
	_lire()
	return _donnees.get(str(int(id)), {})

static func article() -> Dictionary:
	_lire()
	return _brut.get("article", {})

# --- A : liseré et pastille d'une ligne du classement -----------------------------------------------------------

static func _fond_perte() -> Color:
	return Charte.PANNEAU.lerp(Charte.PERTE, 0.16)

static func style(statut: String) -> Dictionary:
	match statut:
		"qualifie": return {"texte": "Qualifié", "fond": Charte.VOILE_VERT, "encre": Charte.VERT_CLAIR, "lisere": Charte.VERT_CLAIR}
		"maintenu": return {"texte": "Maintenu", "fond": Color.TRANSPARENT, "encre": Charte.IVOIRE_2, "lisere": Charte.IVOIRE_2, "bord": Charte.IVOIRE_3}
		"elimine", "plus-de-course": return {"texte": "Non qualifié", "fond": Charte.PANNEAU_3, "encre": Charte.IVOIRE_3, "lisere": Charte.IVOIRE_3}
		"relegue": return {"texte": "Relégué", "fond": _fond_perte(), "encre": Charte.PERTE, "lisere": Charte.PERTE}
	return {}

## Couleur du liseré de la ligne (transparent : aucune certitude).
static func lisere(club: Dictionary) -> Color:
	if not actif("A"): return Color.TRANSPARENT
	var s := style(str(du_club(club.id).get("statut", "")))
	return s.get("lisere", Color.TRANSPARENT)

## Pastille à droite du nom (coordonnées de la ligne, en unités de référence).
static func pastille(ligne: Control, club: Dictionary, droite: float, hauteur: float) -> void:
	if not actif("A"): return
	var s := style(str(du_club(club.id).get("statut", "")))
	if s.is_empty(): return
	var texte: String = s.texte
	var largeur: float = {"Qualifié": 150.0, "Maintenu": 160.0, "Non qualifié": 200.0, "Relégué": 150.0}.get(texte, 160.0)
	var h := hauteur - 4.0
	var p := D.rect(ligne, Rect2(droite - largeur, 2, largeur, h), s.fond, Charte.RAYON_PETIT, s.get("bord", Color.TRANSPARENT))
	p.name = "CertitudePastille"
	D.text(ligne, droite - largeur / 2.0, 2 + h / 2.0 + 8, texte, 23, s.encre, 700, largeur, HORIZONTAL_ALIGNMENT_CENTER)

# --- B : bloc « acquis / en jeu » d'un club sur l'affiche de l'avant-match --------------------------------------

static func _etat(zone: String, etat: String) -> Array:
	match etat:
		"acquis": return ["Acquis", Charte.VERT_CLAIR]
		"perdu": return ["Non qualifié" if zone == "phase-finale" else "Relégué", Charte.IVOIRE_3 if zone == "phase-finale" else Charte.PERTE]
	return ["En jeu", Charte.IVOIRE]

static func _ordinal(n: int) -> String:
	return "1er" if n == 1 else "%dᵉ" % n

static func bloc_avant_match(club: Dictionary, cote: int, texte_fn: Callable) -> Control:
	var c := du_club(club.id)
	if not actif("B") or c.is_empty(): return null
	var panneau := PanelContainer.new()
	panneau.name = "CertitudesAvantMatch%d" % cote
	panneau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panneau.custom_minimum_size.x = 270
	panneau.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if cote == 0 else Control.SIZE_SHRINK_END
	var fond := StyleBoxFlat.new()
	fond.bg_color = Color(Charte.PANNEAU, 0.92)
	fond.set_corner_radius_all(Charte.RAYON_CARTE)
	for m in ["left", "right", "top", "bottom"]: fond.set("content_margin_" + m, 14.0)
	panneau.add_theme_stylebox_override("panel", fond)
	var pile := VBoxContainer.new()
	pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pile.add_theme_constant_override("separation", 4)
	panneau.add_child(pile)
	var lignes: Array = []
	lignes.append(["Phase finale"] + _etat("phase-finale", str(c.zones.get("phase-finale", "ouvert"))))
	lignes.append(["Maintien"] + _etat("maintien", str(c.zones.get("maintien", "ouvert"))))
	lignes.append(["Rang possible", "%s – %s" % [_ordinal(int(c.rangMin)), _ordinal(int(c.rangMax))], Charte.IVOIRE])
	lignes.append(["Points possibles", "%d – %d" % [int(c.points), int(c.ptsMax)], Charte.IVOIRE])
	for l: Array in lignes:
		var rangee := HBoxContainer.new()
		rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var gauche: Label = texte_fn.call(l[0], 15, Charte.IVOIRE_2, false, 500)
		gauche.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rangee.add_child(gauche)
		var droite: Label = texte_fn.call(l[1], 15, l[2], false, 700)
		droite.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		rangee.add_child(droite)
		pile.add_child(rangee)
	return panneau
