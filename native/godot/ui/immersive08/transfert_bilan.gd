extends RefCounted

const LF = preload("res://ui/libelles_finance.gd")
const T = preload("res://ui/immersive08/transfert_kit.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const G = preload("res://ui/game_skin.gd")

const ROLES := {"titulaire": "Titulaire", "rotation": "Rotation", "espoir": "Espoir", "appoint": "Appoint"}
const FAITS := {"essais": "Essais", "plaquages": "Plaquages", "metres": "Mètres gagnés", "passes": "Passes",
	"franchissements": "Franchissements", "offloads": "Passes après contact", "recuperations": "Ballons récupérés", "points": "Points"}

static func ajouter(cadre: Control, recap: Control, zone: Rect2, bilan: Dictionary, libre: bool) -> void:
	var panneau := Control.new()
	panneau.name = "Transfert_bilan_panneau"
	panneau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(panneau)
	D.place(panneau, zone)
	panneau.hide()
	# Ce qui a été convenu en haut, ce qu'il a donné depuis en bas.
	var h1 := floorf((zone.size.y - 16.0) * .4)
	_contexte(D.rect(panneau, Rect2(0, 0, zone.size.x, h1), Charte.PANNEAU_2, Charte.RAYON_CARTE), bilan, libre, h1)
	var h2 := zone.size.y - h1 - 16.0
	_usage(D.rect(panneau, Rect2(0, h1 + 16.0, zone.size.x, h2), Charte.PANNEAU_2, Charte.RAYON_CARTE), bilan, h2)
	var bascule := func():
		panneau.visible = not panneau.visible
		recap.visible = not panneau.visible
	var bouton := T.action(cadre, Rect2(zone.position.x, T.pied_y(), 420, 52), "Bilan de la recrue",
		"Transfert_bilan_ouvrir", bascule)
	bouton.pressed.connect(func():
		bouton.text = "Revenir à l’accord" if panneau.visible else "Bilan de la recrue"
		bouton.accessibility_name = bouton.text
	)

static func _contexte(panneau: Control, bilan: Dictionary, libre: bool, h: float) -> void:
	T.chiffre(panneau, 32, 48, "À LA SIGNATURE", Charte.IVOIRE, 31, 400)
	var motif: Variant = bilan.get("motif")
	var y := h * .5 + (6.0 if motif != null else 20.0)
	_valeur(panneau, 32, y, "Poste", str(bilan.get("poste") if bilan.get("poste") != null else "—"))
	_valeur(panneau, 430, y, "Rôle convenu", str(ROLES.get(bilan.get("role"), "Non renseigné")))
	var indemnite: Variant = bilan.get("indemnite")
	_valeur(panneau, 828, y, LF.libelle("prime_signature") if libre else LF.libelle("indemnite"), "—" if indemnite == null else T.argent(indemnite))
	var salaire: Variant = bilan.get("salaire")
	var saisons := int(bilan.get("saisons", 0)) if bilan.get("saisons") != null else 0
	var contrat := "—" if salaire == null else G.salary(salaire)
	if saisons > 0: contrat += " · %d saison%s" % [saisons, "s" if saisons > 1 else ""]
	_valeur(panneau, 1226, y, "Contrat", contrat)
	if motif != null:
		T.texte(panneau, 32, h - 16.0, "Besoin signalé à la signature · " + str(motif), Charte.IVOIRE_2, 22, 1560).name = "Transfert_bilan_motif"

static func _valeur(panneau: Control, x: float, y: float, libelle: String, valeur: String) -> void:
	T.texte(panneau, x, y, libelle, Charte.IVOIRE_2, 22, 370)
	T.chiffre(panneau, x, y + 42, valeur, Charte.IVOIRE, 32, 380).name = "Transfert_bilan_" + libelle.validate_node_name()

## Chiffre de ses matchs : une carte par fait, en grand.
static func _chiffre(panneau: Control, zone: Rect2, libelle: String, valeur: String) -> void:
	var carte := D.rect(panneau, zone, Charte.PANNEAU_3, Charte.RAYON_CARTE)
	var milieu := zone.size.y / 2.0
	T.chiffre(carte, 26, milieu + 14.0, valeur, Charte.IVOIRE, 60, zone.size.x - 50).name = "Transfert_bilan_" + libelle.validate_node_name()
	T.texte(carte, 26, milieu + 52.0, libelle, Charte.IVOIRE_2, 22, zone.size.x - 50)

static func _usage(panneau: Control, bilan: Dictionary, h: float) -> void:
	var etat := str(bilan.get("etat", "historique"))
	var indisponibilite := str(bilan.get("indisponibilite", ""))
	var apparitions := int(bilan.get("apparitions", 0))
	var etats := {"attente": "Arrivée attendue", "annule": "Arrivée annulée", "parti": "Parti du club",
		"historique": "Historique indisponible", "recul": "Encore peu de recul", "suivi": "Depuis l’arrivée"}
	var titre := str(etats.get(etat, etats.historique))
	if etat == "recul" and apparitions == 0:
		titre = "Pas encore de match disputé"
	var arrivee: Variant = bilan.get("prevue") if etat == "attente" else bilan.get("arrivee")
	if arrivee != null:
		titre += " · " + date_avec_annee(str(arrivee)) if etat == "attente" else " · arrivé le " + date_avec_annee(str(arrivee))
	T.chiffre(panneau, 32, 48, titre, Charte.IVOIRE, 31, 1160).name = "Transfert_bilan_etat"
	if indisponibilite == "blesse" or indisponibilite == "suspendu":
		var mot := "Indisponible · blessure" if indisponibilite == "blesse" else "Indisponible · suspension"
		T.pastille(panneau, T.CORPS_L - Pieces.largeur_pastille(mot, "warning") - 26.0, 20, mot, Pieces.ORANGE, "warning", "Transfert_bilan_indisponibilite")
	if bilan.get("minutes") == null:
		return
	var valeurs: Array = [["Minutes jouées", bilan.minutes], ["Titularisations", bilan.titularisations]]
	var faits: Dictionary = bilan.get("faits", {})
	for cle: String in faits:
		if FAITS.has(cle): valeurs.append([FAITS[cle], faits[cle]])
	var large := (T.CORPS_L - 52.0 - 16.0 * (valeurs.size() - 1)) / valeurs.size()
	for i in valeurs.size():
		_chiffre(panneau, Rect2(26.0 + i * (large + 16.0), 72, large, h - 72.0 - 50.0), str(valeurs[i][0]), str(int(valeurs[i][1])))
	var rencontres := int(bilan.get("rencontres", 0))
	var couvertes := int(bilan.get("faitsMatchs", 0))
	var couverture := "%d feuille%s de match" % [rencontres, "s" if rencontres > 1 else ""]
	if apparitions > 0 and couvertes < apparitions:
		couverture += " · faits relevés sur %d/%d apparitions" % [couvertes, apparitions]
	T.texte(panneau, 32, h - 18.0, couverture, Charte.IVOIRE_2, 22, 1560).name = "Transfert_bilan_couverture"

static func date_avec_annee(iso: String) -> String:
	return "%s %s" % [T.date_courte(iso), iso.left(4)]
