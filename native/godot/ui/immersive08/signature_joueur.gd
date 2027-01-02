extends CanvasLayer
## La signature d'un joueur (demande de Léo, 02/01/2027). Une signature qui compte vient d'aboutir (accord de transfert,
## joueur libre, premier contrat d'un jeune du centre, prolongation d'un cadre) : le contrat sur la table, le stylo signe,
## puis la photo officielle dans le maillot du club. Elle couvre la page qui vient de se redessiner (« Accord conclu »,
## « Contrat signé », Formation) et la rend ; la photo part vers le visage du joueur sur cette page. Un clic ou une touche
## la coupe. Affichage seul : lit la réponse du moteur, n'envoie rien. Toute l'image dépend du seul `temps`.
##
## Seuils, plafonds, vitesse et textes : signature.json. Une signature de routine garde l'écran habituel. Dernière mise en
## scène de chaque situation et scènes déjà vues dans la saison : mémoire de la Réception (reception_memoire.gd, hors sauvegarde).
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/game_skin.gd")
const Tenue = preload("res://ui/tenue_club.gd")
const Maillot = preload("res://ui/maillot.gd")
const Banque = preload("res://ui/banque_images.gd")
const Budget = preload("res://ui/transfer_budget.gd")
const Entree = preload("res://ui/entree_page.gd")
const Memoire = preload("res://ui/immersive08/reception_memoire.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Visage = preload("res://ui/regen_portrait.gd")
const TABLE := preload("res://ui/immersive08/signature_table.gdshader")
const PHOTO := preload("res://ui/immersive08/signature_photo.gdshader")
const ENCRE := preload("res://ui/immersive08/lettre_encre.gdshader")
const REGLAGE := "res://ui/immersive08/signature.json"
const NOM := "SignatureJoueur"
const COMMANDES := ["affaire_signer", "nego_signer", "academy_promote", "promote_academy"]
const GENRES := ["recrue", "jeune", "libre", "cadre"]

## Partition (secondes à vitesse 1) : le contrat se pose, le stylo signe, la vue recule, la photo tombe sur la table.
const T_ENTREE := [0.0, .22]
const T_CONTRAT := [.0, .46]
const T_ARRIVE := [.28, .60]
const T_NOM := [.60, 1.36]
const T_PARAPHE := [1.40, 1.66]
const T_REPART := [1.66, 2.02]
const T_RECUL := [1.62, 2.34]
const T_PHOTO := [1.98, 2.40]
const T_LEGENDE := [2.52, 2.92]
const T_SORTIE := [3.64, 4.0]
const FIN := 4.0
## Coupée : la page revient en un souffle. Un geste trop tôt est la fin du double clic sur « Signer ».
const COUPE := .14
const SOURD := .30
## Animations réduites : la scène posée, sans mouvement.
const CALME := 2.0
## La scène est dessinée à la taille du gros plan, puis réduite : le texte reste net.
const GROS := 1.30
const CONTRAT := Vector2(600, 800)
const ENCRE_BLEUE := Color("1f2f5c")
const TIRAGES := [Vector2(520, 660), Vector2(470, 590), Vector2(660, 420), Vector2(510, 650)]

## Suites et captures lancées avec --script : rien, sauf demande.
static var forcer := false
static var _reglages := {}

var app: Control
var s: Dictionary
var genre := 0
var variante := 0
var temps := 0.0
var coupe := -1.0
var u := 1.0
var reduit := false

var _fond: Control
var _monde: Control
var _contrat: Control
var _stylo: ColorRect
var _tirage: Control
var _ombre_contrat: ColorRect
var _ombre_tirage: ColorRect
var _eclair: ColorRect
var _signature: Label
var _paraphe: Paraphe
var _legendes: Array = []
var _cote := 1.0
var _cible := Rect2()
var _vise := false

class Paraphe extends Control:
	var points := PackedVector2Array()
	var part := 0.0
	var encre := Color.BLACK
	var trait_ := 3.0
	func _draw() -> void:
		var n := int(part * (points.size() - 1))
		for i in n: draw_line(points[i], points[i + 1], encre, trait_ * (.55 + .6 * sin(PI * float(i) / points.size())), true)

# --- Faut-il une scène ? --------------------------------------------------------------------------------------------------

static func reglages() -> Dictionary:
	if _reglages.is_empty():
		var lu: Variant = JSON.parse_string(FileAccess.get_file_as_string(REGLAGE))
		if lu is Dictionary: _reglages = lu
	return _reglages

static func vitesse() -> float: return clampf(float(reglages().get("vitesse", 1.0)), .25, 4.0)

## Réponse du moteur reçue et page redessinée (main_moteur.gd). `avant` : modèle d'avant la décision.
static func apres_reponse(m: Control, commande: String, avant: Dictionary) -> void:
	if commande not in COMMANDES or (Entree.sous_script() and not forcer): return
	var signe := situation(m, commande, avant)
	if signe.is_empty() or not marquante(m, signe): return
	ouvrir(m, signe)

## Ce qui vient d'être signé : {genre, id, joueur, nom, poste, salaire, saisons, fin, arrivee, indemnite}, {} sinon.
static func situation(m: Control, commande: String, avant: Dictionary) -> Dictionary:
	var modele: Dictionary = m.model
	if commande in ["academy_promote", "promote_academy"]:
		var connus := {}
		for p: Variant in avant.get("squad", []): if p is Dictionary: connus[str(p.get("id", ""))] = true
		for p: Variant in modele.get("squad", []):
			if p is Dictionary and not connus.has(str(p.get("id", ""))):
				return _fiche(p, {"genre": "jeune", "salaire": p.get("salary"), "fin": p.get("contractEnd"), "arrivee": "immediate"})
		return {}
	var a: Variant = modele.get("meta", {}).get("affaire") if commande == "affaire_signer" else null
	if commande == "nego_signer":
		var vue: Variant = modele.get("clubLife", {}).get("negoDonnant")
		var ouverte: Variant = m.management_ui.get("nego_donnant")
		if not vue is Dictionary or not ouverte is Dictionary: return {}
		var d: Variant = (vue as Dictionary).get("dossiers", {}).get(str((ouverte as Dictionary).get("cle", "")))
		if not d is Dictionary or str(d.get("statut", "")) != "signe": return {}
		var accord: Dictionary = d.get("accord", {}) if d.get("accord") is Dictionary else {}
		if str(d.get("kind", "")) == "renew":
			var p := _personne(m, str(d.get("playerId", "")))
			return {} if p.is_empty() else _fiche(p, {"genre": "cadre", "salaire": accord.get("salaire"), "saisons": accord.get("saisons"), "fin": p.get("contractEnd"), "arrivee": "immediate"})
		# Recrue ou joueur libre : l'affaire du Recrutement dit l'indemnité et le jour de l'arrivée.
		for x: Variant in load("res://ui/immersive08/transfert_kit.gd").affaires(m):
			if x is Dictionary and str(x.get("playerId", "")) == str(d.get("playerId", "")) and str(x.get("statut", "")) == "conclu": a = x
	if not a is Dictionary: return {}
	# La réponse porte l'affaire signée ; un joker médical (quelques semaines) n'est pas un grand moment.
	var affaire: Dictionary = a
	if str(affaire.get("statut", "")) != "conclu" or str(affaire.get("sens", "achat")) != "achat" or affaire.get("joker") is Dictionary or not affaire.get("accord") is Dictionary: return {}
	var id := str(affaire.get("playerId", ""))
	var joueur := _personne(m, id)
	var dit: Dictionary = affaire.get("joueur", {}) if affaire.get("joueur") is Dictionary else {}
	if joueur.is_empty(): joueur = {"id": id, "name": str(dit.get("nom", affaire.get("nom", ""))), "pos": str(dit.get("poste", "")), "age": dit.get("age")}
	var accord_: Dictionary = affaire.accord
	return _fiche(joueur, {"genre": "libre" if bool(affaire.get("libre", false)) else "recrue", "salaire": accord_.get("salaire"), "saisons": accord_.get("saisons"), "fin": accord_.get("fin", joueur.get("contractEnd")), "arrivee": str(accord_.get("arrivee", "immediate")), "indemnite": accord_.get("indemnite")})

static func _fiche(p: Dictionary, reste: Dictionary) -> Dictionary:
	return {"id": str(p.get("id", "")), "joueur": p, "nom": load("res://ui/immersive08/tactics_kit.gd").casse(str(p.get("name", ""))), "poste": str(p.get("pos", ""))}.merged(reste, true)

static func _personne(m: Control, id: String) -> Dictionary:
	return load("res://ui/immersive08/transfert_kit.gd").personne(m, id)

static func _nombre(v: Variant) -> float: return float(v) if v is int or v is float else 0.0

## Place du salaire signé parmi ceux du groupe (1 : le plus gros).
static func rang_salaire(modele: Dictionary, id: String, salaire: float) -> int:
	var rang := 1
	for p: Variant in modele.get("squad", []):
		if p is Dictionary and str(p.get("id", "")) != id and _nombre(p.get("salary")) > salaire: rang += 1
	return rang

static func marquante(m: Control, signe: Dictionary) -> bool:
	var g := str(signe.get("genre", ""))
	var seuil: Dictionary = reglages().get("seuils", {}).get(g, {})
	if seuil.is_empty(): return false
	var compte := false
	if seuil.has("salaire"): compte = rang_salaire(m.model, str(signe.id), _nombre(signe.get("salaire"))) <= int(seuil.salaire)
	if not compte and seuil.has("indemnite"):
		var budget: Dictionary = Budget.data(m.model)
		var alloue := float(Budget.season_total(budget)) if not budget.is_empty() else 0.0
		compte = alloue > 0.0 and _nombre(signe.get("indemnite")) >= alloue * float(seuil.indemnite)
	if not compte and seuil.has("potentiel"):
		compte = int(Notation.resume(m.model, signe.joueur, true).potentiel) >= int(seuil.potentiel)
	if not compte: return false
	var vues := _vues(m, g)
	var jour := str(m.model.get("meta", {}).get("calendarToday", ""))
	return vues.size() < int(seuil.get("par_saison", 99)) and vues.count(jour) < int(seuil.get("par_jour", 9))

# --- Mémoire : variantes et scènes de la saison -----------------------------------------------------------------------------

static func _memoire(m: Control) -> Dictionary:
	var carriere: Dictionary = Memoire._carriere(m)
	# Mémoire coupée (outils) : le temps de la session.
	if carriere.is_empty():
		if not m.has_meta("signatures"): m.set_meta("signatures", {})
		return m.get_meta("signatures")
	if not carriere.get("signatures") is Dictionary: carriere["signatures"] = {}
	return carriere.signatures

static func _vues(m: Control, g: String) -> Array:
	var vu: Variant = _memoire(m).get(g)
	if not vu is Dictionary or str(vu.get("saison", "")) != str(m.model.get("meta", {}).get("season", "")): return []
	return vu.get("jours", []) if vu.get("jours") is Array else []

## Rang de la mise en scène, jamais deux fois la même d'affilée pour une situation ; la scène est comptée.
static func _noter(m: Control, g: String) -> int:
	var memoire := _memoire(m)
	var avant: Dictionary = memoire.get(g, {}) if memoire.get(g) is Dictionary else {}
	var rang := int(avant.get("rang", absi(hash(Memoire.cle_carriere(m.model) + g)) % 6 - 1)) + 1
	var jours := _vues(m, g).duplicate()
	jours.append(str(m.model.get("meta", {}).get("calendarToday", "")))
	memoire[g] = {"rang": rang, "saison": str(m.model.get("meta", {}).get("season", "")), "jours": jours}
	Memoire._ecrire(Memoire._memoire(m))
	return rang

# --- Ouverture --------------------------------------------------------------------------------------------------------------

static func a_l_ecran(m: Control) -> CanvasLayer:
	var n := m.get_node_or_null(NOM) as CanvasLayer
	return n if n != null and not n.is_queued_for_deletion() else null

static func ouvrir(m: Control, signe: Dictionary, rang := -1) -> CanvasLayer:
	var ancienne := a_l_ecran(m)
	if ancienne != null: ancienne.free()
	var scene: CanvasLayer = load("res://ui/immersive08/signature_joueur.gd").new()
	scene.name = NOM
	scene.layer = 40
	scene.app = m
	scene.s = signe
	scene.genre = maxi(0, GENRES.find(str(signe.get("genre", ""))))
	scene.variante = rang if rang >= 0 else _noter(m, str(signe.genre))
	scene.reduit = Entree.mouvement_reduit(m)
	m.add_child(scene)
	return scene

func _ready() -> void:
	_batir()
	get_viewport().size_changed.connect(_rebatir)
	_peindre(pose_finale() if reduit else 0.0)

## Image posée : tout est signé, la photo est sur la table.
static func pose_finale() -> float: return float(T_SORTIE[0])

func _rebatir() -> void:
	_fond.free()
	_legendes.clear()
	_batir()
	_peindre(pose_finale() if reduit else temps)

func _ecran() -> Vector2: return get_viewport().get_visible_rect().size

# --- Gestes -----------------------------------------------------------------------------------------------------------------

func terminer() -> void:
	if coupe < 0.0 and temps >= SOURD: coupe = 0.0

func _geste(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]: terminer()
	_fond.accept_event()

## Toute touche coupe la scène et ne fait rien d'autre : ni « Continuer », ni menu derrière.
func _input(e: InputEvent) -> void:
	if not e is InputEventKey: return
	if e.pressed and not e.echo and e.keycode not in [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_CAPSLOCK, KEY_PRINT]: terminer()
	get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	# Une image longue (chargement) ne fait pas sauter le mouvement.
	var pas := minf(delta, .05)
	temps += pas * (1.0 if reduit else vitesse())
	if coupe >= 0.0:
		coupe += pas
		_fond.modulate.a = 1.0 - clampf(coupe / COUPE, 0.0, 1.0)
		if coupe >= COUPE: queue_free()
		return
	if reduit:
		_fond.modulate.a = minf(_part(temps, 0.0, .2), 1.0 - _part(temps, CALME - .2, CALME))
		if temps >= CALME: queue_free()
		return
	if temps >= FIN: queue_free()
	else: _peindre(temps)

# --- Mise en place ----------------------------------------------------------------------------------------------------------

func _batir() -> void:
	var ecran := _ecran()
	u = ecran.y / 1000.0 * GROS
	_cote = 1.0 if variante % 2 == 0 else -1.0
	_fond = Control.new()
	_fond.name = "SignatureScene"
	_fond.size = ecran
	_fond.clip_contents = true
	_fond.mouse_filter = Control.MOUSE_FILTER_STOP
	_fond.accessibility_name = "%s signe son contrat" % str(s.nom)
	_fond.gui_input.connect(_geste)
	add_child(_fond)
	_monde = _groupe(_fond, "SignatureMonde")
	var club := _club()
	var demi := Vector2(ecran.x / ecran.y * 500.0 + 60.0, 560.0) * 1.12
	_piece(_monde, 0, Rect2(-demi, demi * 2.0), "SignatureTable")
	var ou := Vector2(-268.0 * _cote, 14.0)
	_ombre_contrat = _piece(_monde, 3, Rect2(-CONTRAT / 2.0 - Vector2(140, 130), CONTRAT + Vector2(280, 260)))
	_regler(_ombre_contrat, "t", CONTRAT + (Vector2(56, 50) if genre == 0 else Vector2(64, 92) if genre == 2 else Vector2.ZERO))
	_contrat = _groupe(_monde, "SignatureContrat")
	_contrat.set_meta("ou", ou)
	_contrat.set_meta("angle", deg_to_rad(-2.3 * _cote + .5 * (variante % 3)))
	_contenu_contrat(club)
	var t: Vector2 = TIRAGES[genre]
	_ombre_tirage = _piece(_monde, 3, Rect2(-t / 2.0 - Vector2(190, 190), t + Vector2(380, 380)))
	_regler(_ombre_tirage, "t", t)
	_tirage = _groupe(_monde, "SignaturePhoto")
	_tirage.set_meta("ou", Vector2((300.0 if genre != 2 else 318.0) * _cote, [-6.0, 10.0, -30.0, 0.0][genre]))
	_tirage.set_meta("angle", deg_to_rad([2.6, 4.2, 3.4, 1.4][genre] * _cote))
	_contenu_tirage(t, club)
	_stylo = _piece(_monde, 2, Rect2(-130, -150, 620, 300), "SignatureStylo")
	_stylo.pivot_offset = Vector2(130, 150) * u
	_eclair = ColorRect.new()
	_eclair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_eclair.size = ecran
	_eclair.color = Color(1, .98, .94, 0)
	_fond.add_child(_eclair)

func _contenu_contrat(club: Dictionary) -> void:
	_piece(_contrat, 1, Rect2(-CONTRAT / 2.0 - Vector2(60, 90), CONTRAT + Vector2(120, 180)))
	var feuille := _groupe(_contrat, "SignatureFeuille")
	feuille.position = -CONTRAT / 2.0 * u
	var noir := Color("262322")
	var serif := Charte.journal_texte(600)
	var fin := Charte.journal_texte(400)
	var ecu := G.crest(club, roundi(74 * u))
	_sourd(ecu)
	feuille.add_child(ecu)
	ecu.position = Vector2(52, 40) * u
	ecu.size = Vector2(74, 74) * u
	_mot(feuille, 144, 90, str(club.get("name", "")), 34, noir, 404, Charte.TITRE_GRAS)
	_mot(feuille, 52, 192, ["Contrat de joueur", "Premier contrat professionnel", "Contrat de joueur", "Prolongation de contrat"][genre], 37, noir, 496, serif)
	_mot(feuille, 52, 246, "Entre le club et", 23, Color(noir, .78), 496, fin)
	_mot(feuille, 52, 296, str(s.nom), 42, noir, 496, serif)
	var duree := _duree()
	if not duree.is_empty(): _mot(feuille, 52, 342, duree, 24, Color(noir, .84), 496, fin)
	_mot(feuille, 52, 640, "Pour le club", 22, Color(noir, .78), 210, fin)
	_mot(feuille, 300, 640, "Le joueur", 22, Color(noir, .78), 250, fin)
	var president := str(load("res://ui/immersive08/organigramme_donnees.gd").direction(app).president) if app.model.get("club") is Dictionary else ""
	if not president.is_empty():
		var p := _mot(feuille, 62, 722, _griffe(president), 52, Color("2a2a33"), 196, _main(600))
		p.rotation_degrees = -4.0
		_encrer(p, 23.0)
	_signature = _mot(feuille, 306, 720, _griffe(str(s.nom)), 78, ENCRE_BLEUE, 236, _main(700))
	_signature.name = "SignatureNom"
	_encrer(_signature, 5.0 + variante)
	_paraphe = Paraphe.new()
	_paraphe.name = "SignatureParaphe"
	_paraphe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paraphe.encre = Color(ENCRE_BLEUE, .9)
	_paraphe.trait_ = 3.4 * u
	var large := float(_signature.get_meta("encre"))
	var boucle := 1.0 if variante % 2 == 0 else -1.0
	for i in 61:
		var k := i / 60.0
		# Un trait qui revient sous le nom, une boucle, puis il file.
		var x := lerpf(large * .96, large * .10, smoothstep(0.0, .42, k)) if k < .42 else lerpf(large * .10, large * 1.10, smoothstep(.36, 1.0, k))
		var y := 14.0 + 11.0 * sin(k * PI * 1.5) * boucle + (6.0 if k < .42 else 6.0 - 13.0 * (k - .42))
		_paraphe.points.append(Vector2(306.0 + x, 722.0 + y) * u)
	feuille.add_child(_paraphe)

func _duree() -> String:
	var fin := G.contract_year(s.get("fin")) if s.get("fin") != null else "—"
	var n := int(_nombre(s.get("saisons")))
	var mots: Array[String] = []
	if n > 0: mots.append("%d saison%s" % [n, "s" if n > 1 else ""])
	if fin != "—": mots.append("jusqu’en " + fin)
	var phrase := ", ".join(mots)
	return phrase.left(1).to_upper() + phrase.substr(1)

func _phrase() -> String:
	var liste: Array = reglages().get("textes", {}).get(GENRES[genre], [])
	if liste.is_empty(): return ""
	# Arrivée différée : la date compte plus que la formule.
	if genre == 0 and str(s.get("arrivee", "immediate")) not in ["immediate", ""] and variante % 3 == 1: return "Rendez-vous le " + str(s.arrivee)
	var mot := str(liste[posmod(variante, liste.size())])
	if not "%s" in mot: return mot
	var fin := G.contract_year(s.get("fin")) if s.get("fin") != null else "—"
	return mot % fin if fin != "—" else str(s.poste)

func _contenu_tirage(t: Vector2, club: Dictionary) -> void:
	_piece(_tirage, 4, Rect2(-t / 2.0 - Vector2(4, 4), t + Vector2(8, 8)))
	var face := _groupe(_tirage, "SignatureTirage")
	face.position = -t / 2.0 * u
	var fin := "Jusqu’en " + G.contract_year(s.get("fin")) if s.get("fin") != null and G.contract_year(s.get("fin")) != "—" else ""
	match genre:
		0:
			# L'annonce officielle du club : photo pleine page, nom en bandeau.
			var place := Rect2(14, 14, t.x - 28, t.y - 28)
			_photo(face, place, club, variante % 2)
			var teinte := _sombre(club)
			var encre := Charte.IVOIRE
			_degrade(face, Rect2(14, t.y - 274, t.x - 28, 260), teinte)
			var ecu := G.crest(club, roundi(84 * u))
			_sourd(ecu)
			face.add_child(ecu)
			ecu.position = Vector2(34, 34) * u
			ecu.size = Vector2(84, 84) * u
			_legende(_mot(face, 40, t.y - 134, _phrase().to_upper(), 30, Charte.OR, t.x - 80, Charte.TITRE_GRAS))
			_mot(face, 40, t.y - 66, str(s.nom).to_upper(), 56, encre, t.x - 80, Charte.TITRE_FICHE)
			_mot(face, 40, t.y - 32, " · ".join([str(s.poste), fin].filter(func(x: String): return not x.is_empty())), 24, Color(encre, .9), t.x - 80, Charte.texte_moyen())
		1:
			# Un instantané pris au centre, légendé au feutre.
			_photo(face, Rect2(22, 22, t.x - 44, 440), club, 1 if variante % 2 == 0 else 2)
			_main_legende(_mot(face, t.x / 2.0, 514, str(s.nom), 52, ENCRE_BLEUE, t.x - 50, _main(700), HORIZONTAL_ALIGNMENT_CENTER), 3.0)
			_main_legende(_mot(face, t.x / 2.0, 564, _phrase(), 40, ENCRE_BLEUE, t.x - 50, _main(600), HORIZONTAL_ALIGNMENT_CENTER), 7.0)
		2:
			# Sa carte du club, toute neuve.
			_photo(face, Rect2(28, 116, 228, 276), club, 2 if variante % 2 == 0 else 0)
			var clair := Maillot.contraste(Charte.IVOIRE, _vive(club)) >= 3.0
			var ecu := G.crest(club, roundi(72 * u))
			_sourd(ecu)
			face.add_child(ecu)
			ecu.position = Vector2(t.x - 98, 10) * u
			ecu.size = Vector2(72, 72) * u
			_mot(face, 28, 62, str(club.get("name", "")), 42, Charte.IVOIRE if clair else Color("1c1b1a"), t.x - 150, Charte.TITRE_FICHE)
			var noir := Color("262322")
			_mot(face, 284, 168, str(s.nom), 46, noir, t.x - 312, Charte.TITRE_FICHE)
			_mot(face, 284, 210, str(s.poste), 26, Color(noir, .82), t.x - 312, Charte.texte_moyen())
			if not fin.is_empty(): _mot(face, 284, 250, fin, 26, Color(noir, .82), t.x - 312, Charte.texte_moyen())
			_main_legende(_mot(face, 284, 352, _phrase(), 44, ENCRE_BLEUE, t.x - 312, _main(700)), 9.0)
		3:
			# Son portrait encadré pour le mur du club.
			_photo(face, Rect2(66, 66, t.x - 132, 452), club, 1 if variante % 2 == 0 else 0)
			var plaque := Panel.new()
			var laiton := StyleBoxFlat.new()
			laiton.bg_color = Color("b08f4f")
			laiton.border_color = Color("dcc07e")
			laiton.set_border_width_all(maxi(1, roundi(1.6 * u)))
			laiton.set_corner_radius_all(roundi(4 * u))
			laiton.shadow_color = Color(0, 0, 0, .4)
			laiton.shadow_size = roundi(4 * u)
			plaque.add_theme_stylebox_override("panel", laiton)
			plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
			face.add_child(plaque)
			plaque.position = Vector2(86, 534) * u
			plaque.size = Vector2(t.x - 172, 66) * u
			var grave := Color("2b2110")
			_mot(face, t.x / 2.0, 563, str(s.nom), 28, grave, t.x - 190, Charte.TITRE_GRAS, HORIZONTAL_ALIGNMENT_CENTER)
			_mot(face, t.x / 2.0, 589, _phrase(), 21, grave, t.x - 190, Charte.texte_moyen(), HORIZONTAL_ALIGNMENT_CENTER)

# --- La photo ---------------------------------------------------------------------------------------------------------------

func _photo(parent: Control, place: Rect2, club: Dictionary, decor: int) -> void:
	var personne: Dictionary = s.joueur
	var image: TextureRect = G.portrait(int(_nombre(personne.get("portraitIndex"))), 512, personne)
	# Le portrait tel que le jeu le montre (sa matière comprise), rendu à part, puis détouré.
	var labo := SubViewport.new()
	labo.name = "SignatureLabo"
	labo.size = Vector2i(512, 512)
	labo.disable_3d = true
	labo.transparent_bg = true
	labo.gui_disable_input = true
	labo.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	parent.add_child(labo)
	labo.add_child(image)
	image.position = Vector2.ZERO
	image.size = Vector2(512, 512)
	var r := TextureRect.new()
	r.name = "SignatureVisage"
	r.texture = labo.get_texture()
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	r.position = place.position * u
	r.size = place.size * u
	var m := ShaderMaterial.new()
	m.shader = PHOTO
	r.material = m
	var studio := _studio(personne)
	var habit := _habit(club)
	if habit.is_empty(): studio = 2
	for cle: String in habit: m.set_shader_parameter(cle, habit[cle])
	m.set_shader_parameter("fond_gris", studio)
	m.set_shader_parameter("dim", place.size)
	m.set_shader_parameter("u", u)
	m.set_shader_parameter("cou", _cou(personne, studio))
	m.set_shader_parameter("teinte", _sombre(club))
	m.set_shader_parameter("blason", G.crest_surface_texture(club))
	m.set_shader_parameter("decor", decor)
	if decor == 1:
		var cadre: Control = G.club_picture(club, "stadium", false)
		var vue: Texture2D = null
		for n: Node in cadre.find_children("*", "TextureRect", true, false):
			if vue == null: vue = (n as TextureRect).texture
		cadre.free()
		if vue == null: vue = Banque.texture("stade-pelouse-sec-jour")
		if vue == null: m.set_shader_parameter("decor", 2)
		else:
			m.set_shader_parameter("stade_ratio", vue.get_size().x / maxf(1.0, vue.get_size().y))
			var planche := vue as AtlasTexture
			if planche != null:
				var tout := planche.atlas.get_size()
				m.set_shader_parameter("stade_zone", Vector4(planche.region.position.x / tout.x, planche.region.position.y / tout.y, planche.region.size.x / tout.x, planche.region.size.y / tout.y))
				vue = planche.atlas
			m.set_shader_parameter("stade", vue)

## Fond de studio du portrait : 1 gris, 0 vert sombre, 2 photo d'un pack (montrée telle quelle).
static func _studio(personne: Dictionary) -> int:
	if str(personne.get("id", "")).is_empty() or G._pack_portrait_texture(G._pack_path(personne)) != null: return 2
	var profil := Visage.describe(personne)
	if str(profil.get("atlas", "")) != "players": return 2
	return 1 if str(profil.get("assetPath", "")).contains("regen-bank-v2") else 0

## Largeur du cou (cheveux longs et barbe compris) au ras du col : le maillot est à sa taille.
static func _cou(personne: Dictionary, studio: int) -> float:
	if studio == 2: return .5
	var tex := Visage.texture(personne)
	var image := tex.get_image() if tex != null else null
	if image == null or image.is_empty(): return .5
	var l := image.get_width()
	var y := int(image.get_height() * .80)
	var gauche := l
	var droite := 0
	for x in range(int(l * .03), int(l * .97)):
		var c := image.get_pixel(x, y)
		var peau := c.r > c.g + .02 if studio == 0 else c.r - c.b > .05 or (c.get_luminance() < .22 and c.b - c.r < .02)
		if peau:
			gauche = mini(gauche, x)
			droite = maxi(droite, x)
	return clampf(float(droite - gauche) / l, .42, .56) if droite > gauche else .5

## Maillot du club : celui de toutes les pages (ui/tenue_club.gd) ; dessiné par le manager, son dessin sur le tissu de la banque.
static func _habit(club: Dictionary) -> Dictionary:
	var modele: TextureRect = Tenue.maillot(club, Vector2(512, 512))
	if modele == null: return {}
	var sortie := {}
	var m := modele.material as ShaderMaterial
	if m != null:
		sortie = {"tunique": modele.texture, "masque": m.get_shader_parameter("masque"), "couleur_base": m.get_shader_parameter("couleur_base"), "couleur_motif": m.get_shader_parameter("couleur_motif"), "gris_moyen": m.get_shader_parameter("gris_moyen")}
	else:
		const TISSU := "maillot-col-poignets-contrastes-face"
		var jeux := Maillot.jeux_de(Tenue._identite(club))
		if not jeux.is_empty() and Banque.texture(TISSU) != null:
			var k := Maillot.normaliser(jeux.domicile)
			sortie = {"tunique": Banque.texture(TISSU), "masque": Banque.texture(TISSU + "-masque"), "dessin": modele.texture, "dessine": true,
				"couleur_base": Color(str(k.c1)), "couleur_motif": Color(str(k.c3)), "gris_moyen": float(Banque.info(TISSU).get("gris_moyen", .62))}
	modele.free()
	return sortie

# --- Outils -----------------------------------------------------------------------------------------------------------------

func _club() -> Dictionary: return app.model.club if app.model.get("club") is Dictionary else {}

static func _couleur(club: Dictionary) -> Color:
	return Tenue.couleurs(club)[0] if not club.is_empty() else Color("2c5a48")

## Couleur du club assombrie : fond de la photo, nappe. Un club blanc, gris ou noir garde un fond ardoise.
static func _sombre(club: Dictionary) -> Color:
	var c := _couleur(club)
	if c.s < .14: return Color("2b3138")
	return Color.from_hsv(c.h, clampf(c.s, .30, .78), clampf(c.v * .45, .17, .27))

## Couleur du club pour le filet, le cuir, le stylo et la carte ; ardoise pour un club blanc, gris ou noir.
static func _vive(club: Dictionary) -> Color:
	var c := _couleur(club)
	return Color.from_hsv(c.h, c.s, clampf(c.v, .16, .72)) if c.s > .14 else Color("3a4350")

static func _main(graisse: int) -> Font: return load("res://ui/immersive08/reception_arrivee_groupe.gd")._manuscrite(graisse)

## « Antoine Leroux » signe « A. Leroux ».
static func _griffe(nom: String) -> String:
	var mots := nom.strip_edges().split(" ", false)
	if mots.size() < 2: return nom
	return mots[0].left(1) + ". " + " ".join(mots.slice(1))

func _groupe(parent: Control, nom: String) -> Control:
	var c := Control.new()
	c.name = nom
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c

func _piece(parent: Control, quoi: int, zone: Rect2, nom := "") -> ColorRect:
	var r := ColorRect.new()
	if not nom.is_empty(): r.name = nom
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = TABLE
	r.material = m
	parent.add_child(r)
	r.position = zone.position * u
	r.size = zone.size * u
	var club := _vive(_club())
	# Nappe : plus sombre, pour que le contrat et la photo ressortent.
	if quoi == 0: club = _sombre(_club()).lightened(.10)
	for reglage: Array in [["piece", quoi], ["genre", genre], ["origine", zone.position], ["u", u], ["club", club], ["papier", Charte.PAPIER], ["lampe_ou", Vector2(230.0 * _cote, -110.0)],
		["blason", G.crest_surface_texture(_club()) if quoi == 0 and genre == 3 else null], ["t", CONTRAT if quoi == 1 else TIRAGES[genre]]]:
		if reglage[1] != null: m.set_shader_parameter(reglage[0], reglage[1])
	return r

static func _regler(r: ColorRect, cle: String, v: Variant) -> void: (r.material as ShaderMaterial).set_shader_parameter(cle, v)

static func _sourd(c: Control) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.tooltip_text = ""
	c.custom_minimum_size = Vector2.ZERO

## Une ligne de texte, `base` : pied des lettres ; elle rétrécit pour rester entière dans `largeur`.
func _mot(parent: Control, x: float, base: float, texte: String, taille: int, couleur: Color, largeur: float, police: Font, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = texte
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = align
	var px := maxi(8, roundi(taille * u))
	while px > 8 and police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > largeur * u - 2.0: px -= 1
	l.add_theme_font_override("font", police)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", couleur)
	parent.add_child(l)
	l.size = Vector2(largeur * u, police.get_height(px))
	l.position = Vector2((x - (largeur / 2.0 if align == HORIZONTAL_ALIGNMENT_CENTER else 0.0)) * u, base * u - police.get_ascent(px))
	l.set_meta("encre", police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / u)
	return l

func _encrer(l: Label, graine: float) -> void:
	var m := ShaderMaterial.new()
	m.shader = ENCRE
	m.set_shader_parameter("u", u)
	m.set_shader_parameter("graine", graine)
	l.material = m

func _main_legende(l: Label, graine: float) -> void:
	_encrer(l, graine)
	_legendes.append(l)

func _legende(l: Label) -> void: _legendes.append(l)

func _degrade(parent: Control, zone: Rect2, couleur: Color) -> void:
	var g := Gradient.new()
	var bas := couleur.darkened(.45)
	g.set_color(0, Color(bas, 0.0))
	g.set_color(1, Color(bas, .97))
	g.add_point(.52, Color(bas, .86))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_to = Vector2(0, 1)
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	r.position = zone.position * u
	r.size = zone.size * u

## Où la photo s'en va : le visage du joueur sur la page qui revient.
func _viser() -> void:
	_vise = true
	_cible = Rect2()
	for paire: Array in [["Transfert_accord_bandeau", .92], ["NegoDonnantBandeau", .42]]:
		var n := app.find_child(paire[0], true, false) as Control
		if n == null or not n.is_visible_in_tree(): continue
		var z := n.get_global_rect()
		_cible = Rect2(z.position, Vector2(z.size.y * 2.0 * float(paire[1]), z.size.y))

# --- Le mouvement -----------------------------------------------------------------------------------------------------------

static func _part(t: float, de: float, a: float) -> float: return clampf((t - de) / (a - de), 0.0, 1.0)
static func _sin(x: float) -> float: return .5 - .5 * cos(PI * x)
static func _cub(x: float) -> float: return 1.0 - pow(1.0 - x, 3.0)
static func _cub2(x: float) -> float: return 4.0 * x * x * x if x < .5 else 1.0 - pow(2.0 - 2.0 * x, 3.0) / 2.0

func _caler(r: ColorRect, ou: Vector2, angle: float) -> void:
	_regler(r, "org", ou)
	_regler(r, "axe", Vector2.from_angle(angle))

func _poser(n: Control, ou: Vector2, angle: float, ech := 1.0) -> void:
	n.position = ou * u
	n.rotation = angle
	n.scale = Vector2.ONE * ech
	for c: Node in n.get_children():
		if c is ColorRect: _caler(c, ou, angle)

func _peindre(t: float) -> void:
	_fond.modulate.a = 1.0 if reduit else _sin(_part(t, T_ENTREE[0], T_ENTREE[1]))
	# La vue : gros plan sur la place du joueur au bas du contrat, puis toute la table.
	var ou_c: Vector2 = _contrat.get_meta("ou")
	var a_c: float = _contrat.get_meta("angle")
	var recul := _cub2(_part(t, T_RECUL[0], T_RECUL[1]))
	var plan := lerpf(GROS * lerpf(.965, 1.0, _sin(_part(t, 0.0, T_RECUL[0]))), 1.0, recul)
	var regard := (ou_c + Vector2(70, 196).rotated(a_c)).lerp(Vector2.ZERO, recul)
	_monde.scale = Vector2.ONE * plan / GROS
	_monde.position = _ecran() / 2.0 - regard * u * plan / GROS
	# Le contrat glisse sur la table et s'arrête.
	var pose := _cub(_part(t, T_CONTRAT[0], T_CONTRAT[1]))
	var contrat_ou := ou_c + Vector2(-46.0 * _cote, 120.0) * (1.0 - pose)
	var contrat_a := a_c + deg_to_rad(5.0 * _cote) * (1.0 - pose)
	_poser(_contrat, contrat_ou, contrat_a)
	_ombre_contrat.pivot_offset = (CONTRAT / 2.0 + Vector2(140, 130)) * u
	_ombre_contrat.position = contrat_ou * u - _ombre_contrat.pivot_offset
	_ombre_contrat.rotation = contrat_a
	_caler(_ombre_contrat, contrat_ou, contrat_a)
	_plume(t, contrat_ou, contrat_a)
	_tomber(t)

## Le stylo arrive, écrit le nom lettre après lettre, souligne d'un trait, puis se retire.
func _plume(t: float, ou: Vector2, angle: float) -> void:
	var large := float(_signature.get_meta("encre"))
	var x := _part(t, T_NOM[0], T_NOM[1])
	# La main ralentit entre deux lettres.
	var lettres := maxf(3.0, str(_signature.text).length() * .55)
	var avance := clampf(x + sin(x * TAU * lettres) * .22 / lettres, 0.0, 1.0)
	(_signature.material as ShaderMaterial).set_shader_parameter("devoile", 1.0e5 if x >= 1.0 else lerpf(-4.0, large + 26.0, avance))
	_signature.visible = x > 0.0
	var k := _sin(_part(t, T_PARAPHE[0], T_PARAPHE[1]))
	if not is_equal_approx(_paraphe.part, k):
		_paraphe.part = k
		_paraphe.queue_redraw()
	# Hauteur de la pointe : les jambes des lettres.
	var onde := sin(x * TAU * lettres * 1.35)
	var ecrit := Vector2(306.0 + large * avance, 712.0 - 17.0 - 17.0 * onde - 14.0 * (1.0 - _part(x, 0.0, .18)))
	var pointe := ecrit
	if k > 0.0: pointe = _paraphe.points[int(k * (_paraphe.points.size() - 1))] / u
	elif x >= 1.0: pointe = ecrit.lerp(_paraphe.points[0] / u, _sin(_part(t, T_NOM[1], T_PARAPHE[0])))
	var vient := 1.0 - _cub(_part(t, T_ARRIVE[0], T_ARRIVE[1]))
	var part := pow(_part(t, T_REPART[0], T_REPART[1]), 2.0)
	var loin := maxf(vient, part)
	# Entre deux traits, la pointe quitte à peine le papier.
	var leve := 90.0 * loin + (7.0 * sin(PI * _part(t, T_NOM[1], T_PARAPHE[0])) if x >= 1.0 and k <= 0.0 else 0.0)
	var sur := ou + (pointe - CONTRAT / 2.0).rotated(angle) + Vector2(560.0, -430.0) * loin + Vector2(.25, -.6) * leve * .3
	var tourne := deg_to_rad(-50.0 + 3.0 * onde * (1.0 - _part(t, T_NOM[1], T_NOM[1] + .05)) - 9.0 * loin + 4.0 * sin(k * PI))
	_stylo.visible = loin < 1.0
	_stylo.position = sur * u - _stylo.pivot_offset
	_stylo.rotation = tourne
	_regler(_stylo, "hauteur", leve)
	_caler(_stylo, sur, tourne)

## La photo tombe sur la table, sa légende s'écrit ; à la fin elle rejoint le visage du joueur sur la page.
func _tomber(t: float) -> void:
	var x := _part(t, T_PHOTO[0], T_PHOTO[1])
	_tirage.visible = x > 0.0
	_ombre_tirage.visible = x > 0.0
	var chute := _cub(x)
	var ou: Vector2 = _tirage.get_meta("ou") + Vector2(150.0 * _cote, -130.0) * (1.0 - chute)
	var angle: float = _tirage.get_meta("angle") + deg_to_rad(11.0 * _cote) * (1.0 - chute)
	var ech := 1.0 + .30 * (1.0 - chute)
	var voile := minf(1.0, x * 5.0)
	var part := _cub2(_part(t, T_SORTIE[0], T_SORTIE[1]))
	if part > 0.0 and not reduit:
		if not _vise: _viser()
		for n: Node in _monde.get_children():
			if n != _tirage: (n as CanvasItem).modulate.a = 1.0 - _part(part, 0.0, .55)
		if _cible.size.x > 0.0:
			var la := (_cible.position + Vector2(_cible.size.x / 2.0, _cible.size.y / 2.0) - _ecran() / 2.0) / u * GROS
			ou = ou.lerp(la, part)
			angle = lerpf(angle, 0.0, part)
			ech = lerpf(1.0, _cible.size.y / (TIRAGES[genre].y * u / GROS), part)
			voile = 1.0 - _part(part, .62, 1.0)
		else: voile = 1.0 - part
	_poser(_tirage, ou, angle, ech)
	_tirage.modulate.a = voile
	_ombre_tirage.pivot_offset = (TIRAGES[genre] / 2.0 + Vector2(190, 190)) * u
	_ombre_tirage.position = ou * u - _ombre_tirage.pivot_offset
	_ombre_tirage.rotation = angle
	_ombre_tirage.scale = Vector2.ONE * ech
	if part <= 0.0: _ombre_tirage.modulate.a = voile
	_regler(_ombre_tirage, "hauteur", 1.0 - chute)
	_caler(_ombre_tirage, ou, angle)
	# L'éclair de l'appareil, bref et doux.
	_eclair.color.a = 0.0 if reduit else .42 * _part(t, T_PHOTO[0] - .05, T_PHOTO[0] + .01) * (1.0 - _sin(_part(t, T_PHOTO[0] + .01, T_PHOTO[0] + .26)))
	for i in _legendes.size():
		var l: Label = _legendes[i]
		var e := _part(t, T_LEGENDE[0] + .14 * i, T_LEGENDE[1] + .14 * i)
		if l.material is ShaderMaterial:
			var large := float(l.get_meta("encre"))
			var gauche := (l.size.x / u - large) / 2.0 if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER else 0.0
			l.visible = e > 0.0
			(l.material as ShaderMaterial).set_shader_parameter("devoile", 1.0e5 if e >= 1.0 else lerpf(gauche - 4.0, gauche + large + 30.0, _sin(e)))
		else: l.modulate.a = _sin(e)
