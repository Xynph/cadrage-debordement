extends SceneTree
## Composant des commandes fermées (ui/ferme.gd) : cadenas + mot, pas de bulle, réouverture à l'identique.
const Ferme = preload("res://ui/ferme.gd")

var _echecs := 0
var _cas := 0

func _verifie(condition: bool, message: String) -> void:
	_cas += 1
	if condition: return
	_echecs += 1
	printerr("FAIL: ", message)

func _initialize() -> void:
	var racine := Control.new()
	root.add_child(racine)

	# 1. Bouton ordinaire : fermé, il montre le cadenas et le mot ; rouvert, il retrouve tout.
	var b := Button.new()
	b.text = "Prolonger"
	b.tooltip_text = "Ancienne bulle"
	b.add_theme_font_size_override("font_size", 31)
	var plaque := ColorRect.new()
	b.add_child(plaque)
	racine.add_child(b)
	_verifie(Ferme.si(b, true, "mercato", "Le marché rouvre en juin"), "si() rend la condition")
	_verifie(b.disabled, "bouton fermé")
	_verifie(b.text == "Hors mercato", "le mot remplace le libellé : « %s »" % b.text)
	_verifie(b.icon != null, "cadenas posé")
	_verifie(b.tooltip_text.is_empty(), "aucune bulle")
	_verifie(Ferme.raison(b) == "Hors mercato", "raison lisible par les tests")
	_verifie(str(b.get_meta("ferme_cle", "")) == "mercato", "clé gardée")
	_verifie(b.accessibility_description.contains("Le marché rouvre en juin"), "détail dans le nom accessible")
	_verifie(not plaque.visible, "le dessin du bouton s'efface")
	_verifie(b.get_theme_font_size("font_size") >= 12, "mot d'au moins 12 px : %d" % b.get_theme_font_size("font_size"))
	# Fermé deux fois de suite (écran rafraîchi) : l'état d'origine n'est pas perdu.
	Ferme.si(b, true, "tresorerie")
	_verifie(b.text == "Trésorerie" or b.text == Ferme.mot("tresorerie"), "le motif change : « %s »" % b.text)
	_verifie(not Ferme.si(b, false, "mercato"), "si() rend faux à la réouverture")
	_verifie(not b.disabled and b.text == "Prolonger" and b.icon == null, "réouverture : libellé et icône d'origine")
	_verifie(plaque.visible, "réouverture : le dessin revient")
	_verifie(b.get_theme_font_size("font_size") == 31, "réouverture : corps d'origine")
	_verifie(not b.has_meta("ferme_mot") and Ferme.raison(b).is_empty(), "réouverture : plus de raison")

	# 2. Petite icône (étoile de suivi) : cadenas seul, la raison reste portée par le nœud.
	var etoile := Button.new()
	etoile.text = "★"
	racine.add_child(etoile)
	Ferme.si(etoile, true, "liste_pleine", "", Ferme.ICONE)
	_verifie(etoile.disabled and etoile.text.is_empty() and etoile.icon != null, "icône fermée : cadenas seul")
	_verifie(Ferme.raison(etoile) == Ferme.mot("liste_pleine"), "icône fermée : raison portée")

	# 3. Mode ECRAN et cases : le dessin reste, la raison est dite ailleurs (pastille de tête).
	var garde := Button.new()
	garde.text = "Enregistrer"
	racine.add_child(garde)
	Ferme.si(garde, true, "match", "", Ferme.ECRAN)
	_verifie(garde.disabled and garde.text == "Enregistrer" and garde.icon == null, "mode écran : dessin gardé")
	_verifie(Ferme.raison(garde) == "En match", "mode écran : raison portée")
	var case := CheckBox.new()
	case.text = "À vendre"
	racine.add_child(case)
	Ferme.si(case, true, "en_pret")
	_verifie(case.disabled and case.text == "À vendre", "case : libellé gardé")
	_verifie(not Ferme.raison(case).is_empty(), "case : raison portée")

	# 4. Étiquette et pastille de tête.
	var etiquette := Ferme.etiquette(racine, Rect2(100, 40, 200, 52), "plafond", "EtiquetteTest", "Plafond salarial atteint")
	_verifie(etiquette.name == "EtiquetteTest" and Ferme.raison(etiquette) == Ferme.mot("plafond"), "étiquette nommée et marquée")
	_verifie(_textes(etiquette) == [Ferme.mot("plafond")], "étiquette : un seul mot, %s" % str(_textes(etiquette)))
	_verifie(_cadenas(etiquette) == 1, "étiquette : un cadenas")
	_verifie(etiquette.accessibility_name.contains("Plafond salarial atteint"), "étiquette : détail accessible")
	var tete := Ferme.entete(racine, Rect2(), "saison_finie")
	_verifie(bool(tete.get_meta("ferme_entete", false)) and _textes(tete) == [Ferme.mot("saison_finie")], "pastille de tête")
	for noeud: Control in [etiquette, tete]:
		for libelle: Label in noeud.find_children("*", "Label", true, false):
			_verifie(libelle.get_theme_font_size("font_size") >= 12, "texte d'au moins 12 px")
			_verifie(libelle.tooltip_text.is_empty(), "pas de bulle")

	# 5. Attente passagère : grisé sans raison ; jamais rouvert par occupe().
	var envoi := Button.new()
	racine.add_child(envoi)
	Ferme.occupe(envoi, true)
	_verifie(envoi.disabled and Ferme.raison(envoi).is_empty(), "attente : grisé sans mot")
	Ferme.si(envoi, true, "budget")
	Ferme.occupe(envoi, false)
	_verifie(envoi.disabled and Ferme.raison(envoi) == Ferme.mot("budget"), "attente finie : la fermeture métier tient")

	# 6. Vocabulaire : chaque mot tient dans la limite ; une clé inconnue s'affiche telle quelle (mot libre).
	for cle: String in Ferme.MOTS:
		_verifie(str(Ferme.MOTS[cle]).length() <= Ferme.LONGUEUR_MAX, "« %s » dépasse %d caractères" % [Ferme.MOTS[cle], Ferme.LONGUEUR_MAX])
	_verifie(Ferme.mot("Dès juin") == "Dès juin", "mot libre")
	_verifie(Ferme.periode(null) == "ferme", "période sans partie")
	var hote := Control.new()
	_verifie(Ferme.periode(hote) == "ferme", "période sur un hôte réduit (sans direct ni modèle)")
	hote.free()
	_verifie(Ferme.corps() >= 12 and Ferme.corps(true) >= Ferme.corps(), "paliers de taille")

	print("BOUTONS FERMÉS : %d contrôles ; %d échec(s)" % [_cas, _echecs])
	quit(1 if _echecs > 0 else 0)

func _textes(noeud: Node) -> Array:
	var textes := []
	for libelle: Label in noeud.find_children("*", "Label", true, false): textes.append(libelle.text)
	return textes

func _cadenas(noeud: Node) -> int:
	return noeud.find_children("*", "TextureRect", true, false).size()
