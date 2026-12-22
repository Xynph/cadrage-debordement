extends RefCounted
## Consignes de match réglées avant le match et brassard (22/12/2026). Projection `clubLife.consignesCapitaine`
## (native/engine/consignes-capitaine.cjs), absente des carrières d'avant : rien n'est alors dessiné.
##  - `consignes(page, section, hauteur)` : Préparation › Consignes › « Consignes de match », les 11 consignes collectives en
##    quatre familles, trois crans par ligne (même pièce que pendant le match) ; elles valent pour tous les matchs.
##    Commande `consignes_match {axe, valeur}` ou `{neutre: true}`.
##  - `lignes_brassard(app)` : capitaine et vice, deux listes en tête de « Capitaine et tireurs » (Composition).
##    Commande `brassard {role, playerId}`.
##  - `marque(app, id)` : « C » (celui qui porte le brassard), « V » (vice) ou "" sur le maillot de la Composition.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const PersonName = preload("res://ui/person_name.gd")
const Attributs = preload("res://ui/echelle_attributs.gd")
const Pilotage = preload("res://ui/contextual/match_consignes.gd")
const Fenetre = preload("res://ui/contextual/match_consignes_fenetre.gd")

## Familles : [identifiant, icône, colonne, hauteur en lignes au-dessus].
const FAMILLES := [["attaque", "ball", 0], ["defense", "shield", 0], ["conquete", "people", 1], ["adversaire", "target", 1]]
const ROLES := [["capitaine", "Capitaine"], ["vice", "Vice-capitaine"]]

static func vue(model: Dictionary) -> Dictionary:
	var vie: Variant = model.get("clubLife")
	var v: Variant = (vie as Dictionary).get("consignesCapitaine") if vie is Dictionary else null
	return v if v is Dictionary else {}

## ---- Consignes de match ----------------------------------------------------------------------------------

static func consignes(page, section: Control, hauteur: float) -> void:
	var v := vue(page.app.model)
	var modifiable := bool(v.get("modifiable", false))
	var retour: Button = page._bouton(section, Rect2(0, 0, 52, 48), "←", func(): page.montrer_consignes_match(false), "ivoire", "", "ConsignesMatchRetour")
	retour.alignment = HORIZONTAL_ALIGNMENT_CENTER
	retour.accessibility_name = "Retour au plan de jeu"
	page._titre(section, 70, 36, "CONSIGNES DE MATCH", 34, Charte.IVOIRE, 700)
	var neutre: Button = page._bouton(section, Rect2(1948, 0, 300, 48), "Revenir au neutre", func(): page.app._command("consignes_match", {"neutre": true}), "lien", "", "ConsignesMatchNeutre")
	neutre.disabled = not modifiable or bool(v.get("neutre", true))
	var envoyer := func(axe: String, valeur: String): page.app._command("consignes_match", {"axe": axe, "valeur": valeur})
	var haut := 62.0
	var total := hauteur - haut
	# Hauteur d'une ligne : la colonne la plus chargée (6 lignes, 2 titres) remplit la place.
	var titre_h := 54.0
	var ligne_h := (total - 14.0 - 2.0 * (titre_h + 10.0)) / 6.0
	var y := [haut, haut]
	for famille: Array in FAMILLES:
		var axes := Pilotage.axes(v).filter(func(a: Variant) -> bool: return a is Dictionary and str(a.get("groupe", "")) == famille[0])
		if axes.is_empty(): continue
		var couleur: Color = Fenetre.FAMILLES.get(famille[0], Charte.IVOIRE)
		var col := int(famille[2])
		var h := titre_h + axes.size() * ligne_h + 10.0
		var carte := D.rect(section, Rect2(col * 1132, y[col], 1116, h), Charte.PANNEAU, Charte.RAYON_PANNEAU)
		carte.name = "ConsignesMatch_" + str(famille[0])
		y[col] += h + 14.0
		var icone := C.icon(str(famille[1]), 26, couleur)
		carte.add_child(icone)
		D.place(icone, Rect2(22, 14, 26, 26))
		page._titre(carte, 60, 37, Fenetre.libelle_groupe(v, str(famille[0])).to_upper(), 26, couleur, 500)
		var lignes := VBoxContainer.new()
		lignes.add_theme_constant_override("separation", C.px(8))
		carte.add_child(lignes)
		D.place(lignes, Rect2(22, titre_h, 1072, axes.size() * ligne_h))
		var boutons := Pilotage.lignes(lignes, {"axes": axes, "consignes": v.get("consignes", {})}, envoyer, {
			"taille": C.font_px(20), "taille_libelle": C.font_px(21), "hauteur": C.px(ligne_h - 8.0), "libelle": C.px(230), "ecart": C.px(8),
			"rayon": C.px(8), "marge": C.px(8), "police": C.font(700), "or": couleur, "texte": Charte.IVOIRE, "doux": Charte.IVOIRE_2,
			"fond": Charte.PANNEAU_2, "survol": Charte.PANNEAU_3})
		for bouton in boutons:
			bouton.tooltip_text = ""
			bouton.accessibility_name = "%s : %s" % [bouton.get_meta("axe"), bouton.text]
			bouton.disabled = not modifiable
		for libelle in lignes.find_children("*", "Label", true, false): (libelle as Label).tooltip_text = ""

## ---- Brassard --------------------------------------------------------------------------------------------

static func marque(app: Control, id: String) -> String:
	var v := vue(app.model)
	if v.is_empty() or id.is_empty(): return ""
	if str(v.get("porteur") if v.get("porteur") != null else "") == id: return "C"
	return "V" if str(v.get("vice") if v.get("vice") != null else "") == id else ""

## Choix d'une liste : [identifiants, libellés, index retenu]. Le XV d'abord, puis le reste de l'effectif, au Leadership.
static func choix(v: Dictionary, role: String) -> Array:
	var ids: Array = [""]
	var libelles: Array = ["—"]
	var retenu := 0
	var actuel := str(v.get(role) if v.get(role) != null else "")
	for dans_xv: bool in [true, false]:
		for p: Variant in v.get("candidats", []):
			if not p is Dictionary or bool(p.get("xv", false)) != dans_xv: continue
			var morceaux := PackedStringArray([PersonName.initial_and_surname(str(p.get("name", ""))), str(p.get("pos", ""))])
			if p.get("leadership") != null: morceaux.append("Leadership " + Attributs.texte(p.leadership))
			var matchs := int(p.get("matchs", 0))
			morceaux.append("%d match%s" % [matchs, "s" if matchs > 1 else ""])
			if not dans_xv: morceaux.append("hors du XV")
			ids.append(str(p.get("id", "")))
			libelles.append(" · ".join(morceaux))
			if str(p.get("id", "")) == actuel: retenu = ids.size() - 1
	return [ids, libelles, retenu]

static func lignes_brassard(app: Control) -> VBoxContainer:
	var v := vue(app.model)
	if v.is_empty(): return null
	var boite := C.v(10)
	boite.name = "BrassardLignes"
	for role: Array in ROLES:
		var ligne := C.h(12)
		boite.add_child(ligne)
		var titre := C.wrap(role[1], 20, C.IVORY, false, 700)
		titre.custom_minimum_size.x = 250
		ligne.add_child(titre)
		var liste := OptionButton.new()
		liste.name = "Brassard_" + str(role[0])
		liste.accessibility_name = role[1]
		var c := choix(v, role[0])
		for libelle: String in c[1]: liste.add_item(libelle)
		liste.select(int(c[2]))
		liste.disabled = not bool(v.get("modifiable", false))
		liste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ids: Array = c[0]
		var id: String = role[0]
		liste.item_selected.connect(func(index: int):
			var joueur := str(ids[index])
			app._command("brassard", {"role": id, "playerId": null if joueur.is_empty() else joueur}))
		ligne.add_child(liste)
	return boite
