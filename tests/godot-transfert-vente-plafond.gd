extends SceneTree

const Vente = preload("res://ui/immersive08/transfert_vente.gd")
var echecs := 0

func _initialize() -> void:
	call_deferred("verifier")

func verifier() -> void:
	var offres: Array = JSON.parse_string(OS.get_environment("CD_VENTE_PLAFOND_OFFRES"))
	# 94 000 € : +10 % arrondi donne exactement 104 000 €. Seul le +15 % dépasse.
	verifier_offre(offres[0], [15], [5, 10], 170.0)
	verifier_offre(offres[1], [5, 10, 15], [], 170.0)
	# L'offre a déjà été relancée : les cartes ne sont plus cliquables.
	verifier_offre(offres[2], [], [], 150.0)
	if echecs == 0: print("VENTE PLAFOND OK")
	quit(0 if echecs == 0 else 1)

func verifier_offre(offre: Dictionary, bloquees: Array, cliquables: Array, hauteur: float) -> void:
	var cadre := Control.new()
	root.add_child(cadre)
	Vente._actions(cadre, cadre, Rect2(0, 0, 1664, hauteur), offre, "v:vente-plafond")
	for pourcent in [5, 10, 15]:
		var identifiant := "Transfert_vente_plus_%d" % pourcent
		var carte := cadre.find_child(identifiant + "_carte", true, false) as Control
		if carte == null:
			echec(identifiant + " : carte absente")
			continue
		var pastille := carte.get_node_or_null(identifiant + "_plafond") as Control
		if pourcent in bloquees:
			var texte := pastille.get_node_or_null(identifiant + "_plafondTexte") as Label if pastille != null else null
			if texte == null or texte.text != "Plafond" or not texte.is_visible_in_tree() or not pastille.tooltip_text.is_empty():
				echec(identifiant + " : pastille Plafond visible et sans info-bulle attendue")
			elif not carte.get_global_rect().encloses(pastille.get_global_rect()):
				echec(identifiant + " : pastille hors de la carte")
		elif pastille != null:
			echec(identifiant + " : pastille Plafond inattendue")
		var bouton := carte.get_node_or_null(identifiant) as Button
		if (bouton != null and not bouton.disabled) != (pourcent in cliquables):
			echec(identifiant + " : cliquabilité inattendue")
	cadre.free()

func echec(message: String) -> void:
	echecs += 1
	printerr(message)
