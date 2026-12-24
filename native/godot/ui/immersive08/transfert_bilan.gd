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
	var panneau := D.rect(cadre, zone, Charte.PANNEAU_2, Charte.RAYON_CARTE)
	panneau.name = "Transfert_bilan_panneau"
	panneau.hide()
	_contexte(panneau, bilan, libre)
	D.line(panneau, Vector2(32, 211), Vector2(zone.size.x - 32, 211), Charte.FILET)
	_usage(panneau, bilan)
	var bascule := func():
		panneau.visible = not panneau.visible
		recap.visible = not panneau.visible
	var bouton := T.action(cadre, Rect2(zone.position.x, T.pied_y(), 420, 52), "Bilan de la recrue",
		"Transfert_bilan_ouvrir", bascule)
	bouton.pressed.connect(func():
		bouton.text = "Revenir à l’accord" if panneau.visible else "Bilan de la recrue"
		bouton.accessibility_name = bouton.text
	)

static func _contexte(panneau: Control, bilan: Dictionary, libre: bool) -> void:
	T.chiffre(panneau, 32, 48, "À LA SIGNATURE", Charte.IVOIRE, 31, 400)
	_valeur(panneau, 32, 91, "Poste", str(bilan.get("poste") if bilan.get("poste") != null else "—"))
	_valeur(panneau, 430, 91, "Rôle convenu", str(ROLES.get(bilan.get("role"), "Non renseigné")))
	var indemnite: Variant = bilan.get("indemnite")
	_valeur(panneau, 828, 91, LF.libelle("prime_signature") if libre else LF.libelle("indemnite"), "—" if indemnite == null else T.argent(indemnite))
	var salaire: Variant = bilan.get("salaire")
	var saisons := int(bilan.get("saisons", 0)) if bilan.get("saisons") != null else 0
	var contrat := "—" if salaire == null else G.salary(salaire)
	if saisons > 0: contrat += " · %d saison%s" % [saisons, "s" if saisons > 1 else ""]
	_valeur(panneau, 1226, 91, "Contrat", contrat)
	var motif: Variant = bilan.get("motif")
	if motif != null:
		T.texte(panneau, 32, 190, "Besoin signalé à la signature · " + str(motif), Charte.IVOIRE_2, 24, 1560).name = "Transfert_bilan_motif"

static func _valeur(panneau: Control, x: float, y: float, libelle: String, valeur: String) -> void:
	T.texte(panneau, x, y, libelle, Charte.IVOIRE_2, 23, 370)
	T.texte(panneau, x, y + 39, valeur, Charte.IVOIRE, 27, 375, HORIZONTAL_ALIGNMENT_LEFT, 700).name = "Transfert_bilan_" + libelle.validate_node_name()

static func _usage(panneau: Control, bilan: Dictionary) -> void:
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
	T.chiffre(panneau, 32, 262, titre, Charte.IVOIRE, 31, 1540).name = "Transfert_bilan_etat"
	if indisponibilite == "blesse" or indisponibilite == "suspendu":
		T.texte(panneau, 32, 300, "Indisponible · blessure" if indisponibilite == "blesse" else "Indisponible · suspension",
			Pieces.ORANGE, 23, 900).name = "Transfert_bilan_indisponibilite"
	if bilan.get("minutes") == null:
		return
	_valeur(panneau, 32, 349, "Minutes jouées", str(int(bilan.minutes)))
	_valeur(panneau, 430, 349, "Titularisations", str(int(bilan.titularisations)))
	var faits: Dictionary = bilan.get("faits", {})
	var index := 0
	for cle: String in faits:
		if not FAITS.has(cle): continue
		_valeur(panneau, 828.0 + index * 398.0, 349, str(FAITS[cle]), str(int(faits[cle])))
		index += 1
	var rencontres := int(bilan.get("rencontres", 0))
	var couvertes := int(bilan.get("faitsMatchs", 0))
	var couverture := "%d feuille%s de match" % [rencontres, "s" if rencontres > 1 else ""]
	if apparitions > 0 and couvertes < apparitions:
		couverture += " · faits relevés sur %d/%d apparitions" % [couvertes, apparitions]
	T.texte(panneau, 32, 473, couverture, Charte.IVOIRE_2, 23, 1560).name = "Transfert_bilan_couverture"

static func date_avec_annee(iso: String) -> String:
	return "%s %s" % [T.date_courte(iso), iso.left(4)]
