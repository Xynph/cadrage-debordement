extends RefCounted
## Réception : courrier « Bilan du championnat » (08/12/2026), en fiche à la place de la lettre : champion et finaliste,
## nos classements, meilleurs joueurs et XV du championnat. Données : la photographie du courrier (`bilan`, club-mail.cjs),
## lisible les saisons suivantes ; sans elle, la lettre ordinaire reste. Un clic ouvre la fiche du joueur ou du club.

const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")

const TYPE := "bilan_championnat"
## Hauteur de la fiche (unités du gabarit) : titre, champion, classements, puis meilleurs joueurs et XV.
const HAUTEUR := 676.0

static func bloc_mail(app: Control, mail: Variant, largeur: float, sujet: String) -> Control:
	if not mail is Dictionary or str(mail.get("type", "")) != TYPE or not mail.get("bilan") is Dictionary: return null
	var b: Dictionary = mail.bilan
	if not b.get("champion") is Dictionary: return null
	var bloc := Control.new()
	bloc.name = "InboxBilan"
	bloc.custom_minimum_size = Vector2(C.px(largeur), C.px(HAUTEUR))
	bloc.set_meta("hauteur_px", float(C.px(HAUTEUR)))
	bloc.mouse_filter = Control.MOUSE_FILTER_PASS
	var ligue := str(b.get("ligue", ""))
	var l_ligue := R.largeur(ligue, 20) + 28.0 if not ligue.is_empty() else 0.0
	var taille := 48
	while taille > 28 and R.largeur(sujet.to_upper(), taille, 800) > largeur - l_ligue - 24.0: taille -= 2
	D.text(bloc, 0, 50, sujet.to_upper(), taille, Charte.IVOIRE, 800, largeur - l_ligue - 16.0).name = "InboxTitle"
	if not ligue.is_empty(): R.pastille(bloc, largeur - l_ligue, 40, ligue, Charte.CONFIANCE, "", "BilanLigue", 20)
	_champion(app, bloc, b, Rect2(0, 76, largeur, 112))
	_classements(bloc, b.get("nous", {}), Rect2(0, 202, largeur, 96))
	var gauche := floorf(largeur * 0.36)
	_meilleurs(app, bloc, b, Rect2(0, 316, gauche, 360))
	_xv(app, bloc, b, Rect2(gauche + 28, 316, largeur - gauche - 28, 360))
	return bloc

static func _champion(app: Control, bloc: Control, b: Dictionary, zone: Rect2) -> void:
	var carte := D.rect(bloc, zone, Charte.PANNEAU_2, 16)
	carte.name = "BilanChampion"
	var champion: Dictionary = b.champion
	var moitie := floorf(zone.size.x * 0.62)
	var c := Control.new()
	carte.add_child(c)
	D.place(c, Rect2(0, 0, moitie, zone.size.y))
	_blason(c, champion, Rect2(20, 16, 80, 80))
	D.text(c, 120, 42, "CHAMPION", 20, Charte.OR, 800, moitie - 128)
	var nom := str(champion.get("nom", ""))
	var taille := 44
	while taille > 24 and R.largeur(nom, taille, 800) > moitie - 128: taille -= 2
	D.text(c, 120, 90, nom, taille, Charte.IVOIRE, 800, moitie - 128).name = "BilanChampionNom"
	_vers_club(app, c, champion, "BilanChampionOuvrir")
	if not b.get("finaliste") is Dictionary: return
	var finaliste: Dictionary = b.finaliste
	var f := Control.new()
	carte.add_child(f)
	D.place(f, Rect2(moitie, 0, zone.size.x - moitie, zone.size.y))
	_blason(f, finaliste, Rect2(12, 30, 52, 52))
	D.text(f, 80, 46, "FINALISTE", 18, Charte.IVOIRE_3, 800, zone.size.x - moitie - 90)
	D.text(f, 80, 80, str(finaliste.get("nom", "")), 26, Charte.IVOIRE, 700, zone.size.x - moitie - 90).name = "BilanFinalisteNom"
	_vers_club(app, f, finaliste, "BilanFinalisteOuvrir")

static func _rang(v: Variant) -> String:
	if not (v is int or v is float): return "–"
	return "1er" if int(v) == 1 else "%de" % int(v)

static func _classements(bloc: Control, nous: Dictionary, zone: Rect2) -> void:
	var cases := [["NOTRE RANG", _rang(nous.get("rang")), Charte.IVOIRE], ["POINTS", _nombre(nous.get("points")), Charte.IVOIRE],
		["ATTAQUE", _rang(nous.get("attaque")), Charte.REPOS], ["DÉFENSE", _rang(nous.get("defense")), Charte.ATTRIBUT_55],
		["NOS JOUEURS AU XV", _nombre(nous.get("joueursXv")), Charte.CONFIANCE]]
	var l := (zone.size.x - 4 * 10.0) / 5.0
	for i in cases.size():
		var carte := D.rect(bloc, Rect2(zone.position.x + i * (l + 10.0), zone.position.y, l, zone.size.y), Charte.PANNEAU_2, 12)
		carte.name = "BilanClassement%d" % i
		D.text(carte, l / 2.0, 52, cases[i][1], 38, cases[i][2], 800, l - 8.0, HORIZONTAL_ALIGNMENT_CENTER)
		D.text(carte, l / 2.0, 80, cases[i][0], 15, Charte.IVOIRE_3, 700, l - 6.0, HORIZONTAL_ALIGNMENT_CENTER)

static func _meilleurs(app: Control, bloc: Control, b: Dictionary, zone: Rect2) -> void:
	var panneau := Control.new()
	panneau.name = "BilanMeilleurs"
	bloc.add_child(panneau)
	D.place(panneau, zone)
	D.text(panneau, 0, 22, "MEILLEURS JOUEURS", 20, Charte.IVOIRE_2, 800, zone.size.x)
	var lignes: Array = []
	for j: Variant in b.get("meilleurs", []):
		if j is Dictionary: lignes.append([j, _note(j.get("note")), Charte.couleur_note(float(j.get("note", 0)))])
	if b.get("marqueur") is Dictionary:
		var n := int(b.marqueur.get("essais", 0))
		lignes.append([b.marqueur, "%d essai%s" % [n, "s" if n > 1 else ""], Charte.REPOS])
	for i in lignes.size():
		var j: Dictionary = lignes[i][0]
		var ligne := D.rect(panneau, Rect2(0, 36 + i * 66.0, zone.size.x, 60), Charte.PANNEAU_2, 10)
		ligne.name = "BilanMeilleur%d" % i
		var club: Dictionary = j.get("club") if j.get("club") is Dictionary else {}
		_blason(ligne, club, Rect2(10, 12, 36, 36))
		var l_valeur := R.largeur(lignes[i][1], 26, 800) + 12.0
		D.text(ligne, 56, 28, _nom(str(j.get("nom", "")), 22, zone.size.x - 70 - l_valeur), 22, Charte.IVOIRE, 700, zone.size.x - 66 - l_valeur)
		D.text(ligne, 56, 50, str(club.get("nom", "")), 16, Charte.IVOIRE_3, 500, zone.size.x - 66 - l_valeur)
		D.text(ligne, zone.size.x - 12, 40, lignes[i][1], 26, lignes[i][2], 800, l_valeur, HORIZONTAL_ALIGNMENT_RIGHT)
		_vers_joueur(app, ligne, j, "BilanMeilleurOuvrir%d" % i)

static func _xv(app: Control, bloc: Control, b: Dictionary, zone: Rect2) -> void:
	var joueurs: Array = b.get("xv", [])
	if joueurs.is_empty(): return
	var panneau := Control.new()
	panneau.name = "BilanXv"
	bloc.add_child(panneau)
	D.place(panneau, zone)
	D.text(panneau, 0, 22, "XV DU CHAMPIONNAT", 20, Charte.IVOIRE_2, 800, zone.size.x)
	var l := (zone.size.x - 12.0) / 2.0
	var nous := int(app.model.get("club", {}).get("id", -1))
	for i in mini(15, joueurs.size()):
		var j: Dictionary = joueurs[i]
		var club: Dictionary = j.get("club") if j.get("club") is Dictionary else {}
		var mien := int(club.get("id", -2)) == nous
		var ligne := D.rect(panneau, Rect2(0.0 if i < 8 else l + 12.0, 36 + (i if i < 8 else i - 8) * 40.0, l, 36),
			Charte.PANNEAU_3 if mien else Charte.PANNEAU_2, 8, Charte.CONFIANCE if mien else Color.TRANSPARENT)
		ligne.name = "BilanXv%d" % int(j.get("n", i + 1))
		D.text(ligne, 20, 25, str(int(j.get("n", i + 1))), 19, Charte.IVOIRE_3, 800, 30, HORIZONTAL_ALIGNMENT_CENTER)
		_blason(ligne, club, Rect2(38, 6, 24, 24))
		D.text(ligne, 70, 25, _nom(str(j.get("nom", "")), 19, l - 70 - 52), 19, Charte.IVOIRE, 700, l - 70 - 52)
		D.text(ligne, l - 10, 25, _note(j.get("note")), 19, Charte.couleur_note(float(j.get("note", 0))), 800, 44, HORIZONTAL_ALIGNMENT_RIGHT)
		_vers_joueur(app, ligne, j, "BilanXvOuvrir%d" % int(j.get("n", i + 1)))

## Nom entier s'il tient, sinon initiale et nom, sinon nom de famille.
static func _nom(nom: String, taille: int, largeur: float) -> String:
	if R.largeur(nom, taille, 700) <= largeur: return nom
	var mots := nom.split(" ", false)
	if mots.size() < 2: return nom
	var famille := " ".join(mots.slice(1))
	var court := mots[0].left(1) + ". " + famille
	return court if R.largeur(court, taille, 700) <= largeur else famille

static func _nombre(v: Variant) -> String:
	return str(int(v)) if v is int or v is float else "–"

static func _note(v: Variant) -> String:
	return ("%.1f" % float(v)).replace(".", ",") if v is int or v is float else "–"

static func _blason(parent: Control, club: Dictionary, zone: Rect2) -> void:
	if club.is_empty(): return
	var blason := G.crest({"id": int(club.get("id", 0)), "name": str(club.get("nom", "")), "abbr": str(club.get("abbr", "XV")), "color": str(club.get("couleur", "#b94850"))}, C.px(zone.size.x))
	blason.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(blason)
	D.place(blason, zone)

static func _vers_club(app: Control, parent: Control, club: Dictionary, nom: String) -> void:
	var cible := {"kind": "club", "id": str(int(club.get("id", -1)))}
	if not is_instance_valid(app.navigation_controller) or not app.navigation_controller.entity_available(cible): return
	R.cliquable(parent, func(): app.navigation_controller.open_entity(cible), nom, "").tooltip_text = ""

static func _vers_joueur(app: Control, parent: Control, joueur: Dictionary, nom: String) -> void:
	var cible := {"kind": "player", "id": str(joueur.get("id", ""))}
	if not is_instance_valid(app.navigation_controller): return
	# Joueur d'un autre club sans fiche chez nous : la ligne ouvre son club.
	if not app.navigation_controller.entity_available(cible):
		if joueur.get("club") is Dictionary: _vers_club(app, parent, joueur.club, nom)
		return
	R.cliquable(parent, func(): app.navigation_controller.open_entity(cible), nom, "").tooltip_text = ""
