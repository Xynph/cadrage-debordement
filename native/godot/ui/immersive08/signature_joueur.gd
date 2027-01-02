extends CanvasLayer
## La signature d'un joueur (demande de Léo, 02/01/2027). Une signature qui compte vient d'aboutir (transfert, pré-contrat,
## joueur libre, premier contrat pro d'un jeune du centre, prolongation d'un cadre) : le contrat sur la table, le stylo signe,
## puis la photo du joueur et le maillot du club, posés à côté. Elle couvre la page qui vient de se redessiner et la rend ; la
## photo file vers le visage du joueur s'il est sur cette page. Un clic ou une touche la coupe. Affichage seul : lit la réponse
## du moteur, n'envoie rien. Toute l'image dépend du seul `temps`.
##
## Arrivée au 1er juillet : la date est écrite sur le contrat et sur la photo, le maillot attend, plié. Quatre situations, quatre
## tables, quatre cadrages et quatre rythmes (PLANS, PARTITIONS). Seuils, plafonds et textes : signature.json. Scènes déjà vues :
## mémoire de la Réception (reception_memoire.gd, hors sauvegarde), jours à venir ignorés après un rechargement.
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
const MAILLOT := preload("res://ui/immersive08/signature_maillot.gdshader")
const ENCRE := preload("res://ui/immersive08/signature_encre.gdshader")
const REGLAGE := "res://ui/immersive08/signature.json"
const LETTRES := "res://ui/immersive08/signature_lettres"
const NOM := "SignatureJoueur"
const COMMANDES := ["affaire_signer", "nego_signer", "precontract_offer", "academy_promote", "promote_academy"]
const GENRES := ["recrue", "jeune", "libre", "cadre"]

## Secondes à vitesse 1, par situation : contrat posé, plume qui arrive, nom, paraphe, plume qui part, objet qui arrive, légende.
## Recrue : gros plan, puis la photo tombe sous l'éclair. Jeune : sa photo d'abord, il signe, son maillot arrive. Joueur libre :
## la vue glisse le long du banc, sa carte glisse avec elle. Cadre : plan large qui se resserre sans hâte, sans éclair.
const PARTITIONS := [
	{"contrat": [.0, .55], "arrive": [.45, .80], "nom": [.80, 1.90], "paraphe": [1.98, 2.30], "repart": [2.42, 2.77], "objet": [2.85, 3.25], "legende": [3.30, 3.65]},
	{"contrat": [.0, .01], "arrive": [1.10, 1.42], "nom": [1.42, 2.36], "paraphe": [2.44, 2.72], "repart": [2.82, 3.12], "objet": [3.02, 3.46], "legende": [3.30, 3.65]},
	{"contrat": [.0, .45], "arrive": [.35, .66], "nom": [.66, 1.62], "paraphe": [1.70, 1.98], "repart": [2.08, 2.40], "objet": [2.50, 3.10], "legende": [3.16, 3.60]},
	{"contrat": [.0, .60], "arrive": [.60, 1.00], "nom": [1.00, 2.20], "paraphe": [2.32, 2.66], "repart": [2.82, 3.20], "objet": [3.00, 3.42], "legende": [3.40, 3.65]},
]
## Cadrages : [moment, point regardé (ou « signature »), grossissement] ; le point est du côté de la photo quand x > 0.
const PLANS := [
	[[0.0, "signature", 1.22], [2.45, "signature", 1.30], [3.10, Vector2(20, 0), 1.0]],
	[[0.0, Vector2(150, -40), 1.16], [.85, Vector2(150, -40), 1.20], [1.40, "signature", 1.26], [2.72, "signature", 1.26], [3.35, Vector2(50, 0), 1.0]],
	[[0.0, "signature", 1.30], [2.05, "signature", 1.24], [3.10, Vector2(150, -10), 1.13]],
	[[0.0, Vector2(-20, 0), 1.0], [2.80, Vector2(-110, 40), 1.06], [4.60, Vector2(40, 0), 1.08]],
]
const ENTREE := .25
const SORTIE := [4.60, 5.0]
const FIN := 5.0
## Coupée : la page revient en un souffle. Un geste trop tôt est la fin du double clic sur « Signer » ; un geste de trop après la
## coupe ou la fin est avalé, il ne touche pas la page.
const COUPE := .14
const SOURD := .30
const RETENUE := .40
## Animations réduites : la scène posée, sans mouvement.
const CALME := 2.4
## La scène est dessinée à la taille du gros plan, puis réduite : le texte reste net.
const GROS := 1.30
const CONTRAT := Vector2(600, 800)
const ENCRE_BLEUE := Color("1f2f5c")
const TIRAGES := [Vector2(456, 612), Vector2(440, 556), Vector2(640, 400), Vector2(480, 590)]
## Photo dans chaque tirage (carrée), et places sur la table quand le contrat est à gauche.
const PHOTOS := [Rect2(18, 18, 420, 420), Rect2(20, 20, 400, 400), Rect2(28, 116, 250, 250), Rect2(62, 62, 356, 356)]
const OU_CONTRAT := Vector2(-356, 14)
const OU_TIRAGE := [Vector2(186, 30), Vector2(166, -60), Vector2(300, 150), Vector2(186, -10)]
const OU_MAILLOT := [Vector2(592, -50), Vector2(684, 76), Vector2(530, -200), Vector2(600, 20)]

## Suites et captures lancées avec --script : rien, sauf demande.
static var forcer := false
static var _reglages := {}

var app: Control
var s: Dictionary
var genre := 0
var variante := 0
var temps := 0.0
var coupe := -1.0
var _planche: Dictionary = {}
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
var _maillot: TextureRect
var _clauses := 0
## Geste de la signature : lettres [rectangle, part du geste où elle commence, sa longueur], puis le paraphe.
var _lettres: Array = []
var _geste_total := 1.0
var _paraphe: ColorRect
var _courbe := PackedVector2Array()
var _large := 200.0
var _legendes: Array = []
var _cote := 1.0
var _cible := Rect2()
var _vise := false
var _visage: Texture2D
var _envol: TextureRect
## Secondes depuis la coupe ou la fin : la page est revenue, les gestes sont encore retenus.
var _retenu := -1.0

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
	if commande == "precontract_offer": return _pre_contrat(m, avant)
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
			return {} if p.is_empty() else _fiche(p, {"genre": "cadre", "role": str(accord.get("role", "")), "salaire": accord.get("salaire"), "saisons": accord.get("saisons"), "fin": p.get("contractEnd"), "arrivee": "immediate"})
		# Recrue ou joueur libre : l'affaire du Recrutement dit l'indemnité et le jour de l'arrivée.
		for x: Variant in load("res://ui/immersive08/transfert_kit.gd").affaires(m):
			if x is Dictionary and str(x.get("playerId", "")) == str(d.get("playerId", "")) and str(x.get("statut", "")) == "conclu": a = (x as Dictionary).merged({"roleConvenu": accord.get("role")})
	if not a is Dictionary: return {}
	# La réponse porte l'affaire signée ; un joker médical (quelques semaines) n'est pas un grand moment.
	var affaire: Dictionary = a
	if str(affaire.get("statut", "")) != "conclu" or str(affaire.get("sens", "achat")) != "achat" or affaire.get("joker") is Dictionary or not affaire.get("accord") is Dictionary: return {}
	var id := str(affaire.get("playerId", ""))
	var joueur := _personne(m, id)
	var dit: Dictionary = affaire.get("joueur", {}) if affaire.get("joueur") is Dictionary else {}
	if joueur.is_empty(): joueur = {"id": id, "name": str(dit.get("nom", affaire.get("nom", ""))), "pos": str(dit.get("poste", "")), "age": dit.get("age")}
	var accord_: Dictionary = affaire.accord
	# Le rôle convenu : dans le contrat de l'affaire (joueur libre), dans la négociation ou le suivi de la recrue (achat).
	var suivi: Dictionary = affaire.get("bilan", {}) if affaire.get("bilan") is Dictionary else {}
	var role := ""
	for v: Variant in [(affaire.contrat as Dictionary).get("role") if affaire.get("contrat") is Dictionary else null, affaire.get("roleConvenu"), suivi.get("role")]:
		if role.is_empty() and v != null: role = str(v)
	return _fiche(joueur, {"prevue": suivi.get("prevue"), "genre": "libre" if bool(affaire.get("libre", false)) else "recrue", "salaire": accord_.get("salaire"), "saisons": accord_.get("saisons"), "fin": accord_.get("fin", joueur.get("contractEnd")), "role": role, "arrivee": str(accord_.get("arrivee", "immediate")), "indemnite": accord_.get("indemnite")})

## Pré-contrat signé à l'instant : arrivé dans les engagements du club entre les deux modèles.
static func _pre_contrat(m: Control, avant: Dictionary) -> Dictionary:
	var connus := {}
	for x: Dictionary in _arrivees(avant): connus[str(x.get("id", ""))] = true
	for x: Dictionary in _arrivees(m.model):
		if connus.has(str(x.get("id", ""))): continue
		var id := str(x.get("playerId", ""))
		var p := _personne(m, id)
		if p.is_empty(): p = {"id": id, "name": str(x.get("name", "")), "pos": str(x.get("pos", ""))}
		return _fiche(p, {"genre": "recrue", "pre": true, "salaire": x.get("salary"), "saisons": x.get("years"), "arrivee": str(x.get("arrivalLabel", "")), "prevue": x.get("arrival")})
	return {}

static func _arrivees(modele: Dictionary) -> Array:
	var v: Variant = modele.get("mutations", {}).get("preContracts") if modele.get("mutations") is Dictionary else null
	var l: Variant = v.get("arrivals") if v is Dictionary else null
	return l.filter(func(x: Variant) -> bool: return x is Dictionary) if l is Array else []

static func _fiche(p: Dictionary, reste: Dictionary) -> Dictionary:
	return {"id": str(p.get("id", "")), "joueur": p, "nom": load("res://ui/immersive08/tactics_kit.gd").casse(str(p.get("name", ""))), "poste": str(p.get("pos", ""))}.merged(reste, true)

static func _personne(m: Control, id: String) -> Dictionary:
	return load("res://ui/immersive08/transfert_kit.gd").personne(m, id)

static func _nombre(v: Variant) -> float: return float(v) if v is int or v is float else 0.0

## Place du salaire signé parmi ceux du groupe (1 : le plus gros). À salaire égal, l'autre passe devant : au plancher, personne
## n'est « dans les premiers ».
static func rang_salaire(modele: Dictionary, id: String, salaire: float) -> int:
	var rang := 1
	for p: Variant in modele.get("squad", []):
		if p is Dictionary and str(p.get("id", "")) != id and _nombre(p.get("salary")) >= salaire: rang += 1
	return rang

const VEDETTES := 3

static func marquante(m: Control, signe: Dictionary) -> bool:
	var g := str(signe.get("genre", ""))
	var seuil: Dictionary = reglages().get("seuils", {}).get(g, {})
	if seuil.is_empty(): return false
	# La même signature, après un rechargement : la même scène, sans la compter deux fois.
	if not _deja(m, signe).is_empty(): return true
	var compte := false
	if seuil.has("part"):
		var rang := rang_salaire(m.model, str(signe.id), _nombre(signe.get("salaire")))
		if rang <= VEDETTES: return true
		compte = rang <= clampi(roundi((m.model.get("squad", []) as Array).size() * float(seuil.part)), VEDETTES, int(seuil.get("places", 5)))
	if not compte and seuil.has("indemnite"):
		var budget: Dictionary = Budget.data(m.model)
		var alloue := float(Budget.season_total(budget)) if not budget.is_empty() else 0.0
		compte = alloue > 0.0 and _nombre(signe.get("indemnite")) >= alloue * float(seuil.indemnite)
	if not compte and seuil.has("role"): compte = str(signe.get("role", "")) == str(seuil.role)
	if not compte and seuil.has("potentiel"):
		compte = int(Notation.resume(m.model, signe.joueur, true).potentiel) >= int(seuil.potentiel)
	var vues := _vues(m, g)
	if not compte and bool(seuil.get("premier", false)): compte = vues.is_empty()
	if not compte: return false
	var jour := _jour(m)
	return vues.size() < int(seuil.get("par_saison", 99)) and vues.filter(func(v: Dictionary) -> bool: return str(v.jour) == jour).size() < int(seuil.get("par_jour", 9))

# --- Mémoire : variantes et scènes de la saison -----------------------------------------------------------------------------

static func _jour(m: Control) -> String: return str(m.model.get("meta", {}).get("calendarToday", "")).left(10)
static func _saison(m: Control) -> String: return str(m.model.get("meta", {}).get("season", ""))

static func _memoire(m: Control) -> Dictionary:
	var carriere: Dictionary = Memoire._carriere(m)
	# Mémoire coupée (outils) : le temps de la session.
	if carriere.is_empty():
		if not m.has_meta("signatures"): m.set_meta("signatures", {})
		return m.get_meta("signatures")
	if not carriere.get("signatures") is Dictionary: carriere["signatures"] = {}
	return carriere.signatures

static func _scenes(m: Control, g: String) -> Array:
	var vu: Variant = _memoire(m).get(g)
	var l: Variant = vu.get("scenes") if vu is Dictionary else null
	return l.filter(func(v: Variant) -> bool: return v is Dictionary and v.has("jour") and v.has("id")) if l is Array else []

## Scènes de la saison déjà vécues. Une sauvegarde plus ancienne rouverte : ce qui a été signé après sa date n'a pas eu lieu.
static func _vues(m: Control, g: String) -> Array:
	var jour := _jour(m)
	return _scenes(m, g).filter(func(v: Dictionary) -> bool: return str(v.get("saison", "")) == _saison(m) and str(v.jour) <= jour)

static func _deja(m: Control, signe: Dictionary) -> Dictionary:
	for v: Dictionary in _vues(m, str(signe.get("genre", ""))):
		if str(v.id) == str(signe.get("id", "")) and str(v.jour) == _jour(m): return v
	return {}

## Rang de la mise en scène, jamais deux fois la même d'affilée pour une situation ; la scène est comptée une fois.
static func _noter(m: Control, signe: Dictionary) -> int:
	var deja := _deja(m, signe)
	if not deja.is_empty(): return int(deja.get("rang", 0))
	var g := str(signe.genre)
	var memoire := _memoire(m)
	var avant: Dictionary = memoire.get(g, {}) if memoire.get(g) is Dictionary else {}
	var rang := int(avant.get("rang", absi(hash(Memoire.cle_carriere(m.model) + g)) % 6 - 1)) + 1
	var scenes := _vues(m, g)
	scenes.append({"jour": _jour(m), "saison": _saison(m), "id": str(signe.id), "rang": rang})
	memoire[g] = {"rang": rang, "scenes": scenes}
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
	scene.variante = rang if rang >= 0 else _noter(m, signe)
	scene.reduit = Entree.mouvement_reduit(m)
	m.add_child(scene)
	return scene

func _ready() -> void:
	_batir()
	get_viewport().size_changed.connect(_rebatir)
	_peindre(pose_finale() if reduit else 0.0)

## Image posée : tout est signé, la photo est sur la table.
static func pose_finale() -> float: return float(SORTIE[0])

func _rebatir() -> void:
	if _retenu >= 0.0: return
	_fond.free()
	_legendes.clear()
	_lettres.clear()
	_batir()
	_peindre(pose_finale() if reduit else temps)

func _ecran() -> Vector2: return get_viewport().get_visible_rect().size

# --- Gestes -----------------------------------------------------------------------------------------------------------------

func terminer() -> void:
	if coupe < 0.0 and _retenu < 0.0 and temps >= SOURD: coupe = 0.0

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
	if _retenu >= 0.0:
		_retenu += pas
		if _retenu >= RETENUE: queue_free()
		return
	temps += pas * (1.0 if reduit else vitesse())
	if coupe >= 0.0:
		coupe += pas
		_fond.modulate.a = 1.0 - clampf(coupe / COUPE, 0.0, 1.0)
		if coupe >= COUPE: _retenir(COUPE)
		return
	if reduit:
		_fond.modulate.a = minf(_part(temps, 0.0, .2), 1.0 - _part(temps, CALME - .2, CALME))
		if temps >= CALME: _retenir()
		return
	if temps >= FIN: _retenir()
	else: _peindre(temps)

## La page est revenue : la scène n'est plus qu'un voile invisible qui avale encore les clics et les touches, un instant.
func _retenir(deja := 0.0) -> void:
	_retenu = deja
	_fond.modulate.a = 0.0
	for n: Node in _fond.get_children(): (n as CanvasItem).visible = false

# --- Mise en place ----------------------------------------------------------------------------------------------------------

func _batir() -> void:
	var ecran := _ecran()
	u = ecran.y / 1000.0 * GROS
	_cote = 1.0 if variante % 2 == 0 else -1.0
	_vise = false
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
	var demi := Vector2(ecran.x / ecran.y * 500.0 + 260.0, 600.0) * 1.1
	_piece(_monde, 0, Rect2(-demi, demi * 2.0), "SignatureTable")
	if genre != 1: _contenu_maillot(club)
	var marge := Vector2(140, 130)
	_ombre_contrat = _piece(_monde, 3, Rect2(-CONTRAT / 2.0 - marge, CONTRAT + marge * 2.0))
	_regler(_ombre_contrat, "t", CONTRAT + (Vector2(56, 50) if genre == 0 else Vector2(64, 92) if genre == 2 else Vector2.ZERO))
	_contrat = _groupe(_monde, "SignatureContrat")
	_contrat.set_meta("ou", OU_CONTRAT * Vector2(_cote, 1))
	_contrat.set_meta("angle", deg_to_rad(-2.3 * _cote + .5 * (variante % 3)))
	_contenu_contrat(club)
	var t: Vector2 = TIRAGES[genre]
	_ombre_tirage = _piece(_monde, 3, Rect2(-t / 2.0 - Vector2(190, 190), t + Vector2(380, 380)))
	_regler(_ombre_tirage, "t", t)
	_tirage = _groupe(_monde, "SignaturePhoto")
	_tirage.set_meta("ou", (OU_TIRAGE[genre] as Vector2) * Vector2(_cote, 1))
	_tirage.set_meta("angle", deg_to_rad([2.6, 4.6, 2.8, 1.2][genre] * _cote))
	_contenu_tirage(t, club)
	# Le maillot du jeune arrive en dernier, par-dessus.
	if genre == 1: _contenu_maillot(club)
	_stylo = _piece(_monde, 2, Rect2(-130, -150, 620, 300), "SignatureStylo")
	_stylo.pivot_offset = Vector2(130, 150) * u
	_eclair = ColorRect.new()
	_eclair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_eclair.size = ecran
	_eclair.color = Color(1, .98, .94, 0)
	_fond.add_child(_eclair)
	# La photo seule, pour rejoindre le visage du joueur sur la page.
	_envol = TextureRect.new()
	_envol.name = "SignatureEnvol"
	_envol.texture = _visage
	_envol.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_envol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_envol.visible = false
	_fond.add_child(_envol)

# --- Le contrat -------------------------------------------------------------------------------------------------------------

func _contenu_contrat(club: Dictionary) -> void:
	var papier := _piece(_contrat, 1, Rect2(-CONTRAT / 2.0 - Vector2(60, 90), CONTRAT + Vector2(120, 180)))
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
	_mot(feuille, 52, 192, "Pré-contrat" if bool(s.get("pre", false)) else ["Contrat de joueur", "Premier contrat professionnel", "Contrat de joueur", "Prolongation de contrat"][genre], 37, noir, 496, serif)
	_mot(feuille, 52, 242, "Entre le club et", 23, Color(noir, .78), 496, fin)
	_mot(feuille, 52, 292, str(s.nom), 42, noir, 496, serif)
	# Ce qui a été convenu, et rien d'autre.
	var mineur := _mineur()
	var lignes := clauses()
	if mineur: lignes = lignes.slice(0, 4)
	_clauses = lignes.size()
	_regler(papier, "clauses", _clauses)
	_regler(papier, "tuteur", mineur)
	for i in lignes.size():
		var y := 340.0 + 42.0 * i + 28.0
		_mot(feuille, 52, y, lignes[i][0], 22, Color(noir, .74), 138, fin)
		_mot(feuille, 194, y, lignes[i][1], 23, noir, 358, serif).name = "SignatureClause_%d" % i
	var bas := 528.0 if mineur else 640.0
	_mot(feuille, 52, bas, "Pour le club", 22, Color(noir, .78), 210, fin)
	_mot(feuille, 300, 640, "Le joueur", 22, Color(noir, .78), 250, fin)
	var president := str(load("res://ui/immersive08/organigramme_donnees.gd").direction(app).president) if app.model.get("club") is Dictionary else ""
	if not president.is_empty(): _deja_signe(feuille, Vector2(60, bas + (72.0 if mineur else 80.0)), _griffe(president), Color("2a2a33"), absi(hash(president)) % 3)
	if mineur:
		_mot(feuille, 52, 668, "Son représentant légal", 22, Color(noir, .78), 236, fin).name = "SignatureRepresentant"
		_deja_signe(feuille, Vector2(64, 726), _famille(str(s.nom)), Color("23303a"), 1)
	var ecrit := _ecrire(feuille, Vector2(306, 720), _griffe(str(s.nom)), 80.0, ENCRE_BLEUE, 236.0, variante)
	_lettres = ecrit.lettres
	_geste_total = ecrit.total
	_large = ecrit.large
	_courbe = _trace(variante % 2, _large)
	for i in _courbe.size(): _courbe[i] += Vector2(306, 720)
	_paraphe = _trait(feuille, _courbe, ENCRE_BLEUE, 2.5, variante)
	_paraphe.name = "SignatureParaphe"

## [libellé, valeur] : durée, poste, rôle, salaire, arrivée. Une donnée inconnue ne s'écrit pas.
func clauses() -> Array:
	var out: Array = []
	var n := int(_nombre(s.get("saisons")))
	var duree := "%d saison%s" % [n, "s" if n > 1 else ""] if n > 0 else ""
	var an := _an_fin()
	var debut := int(str(s.get("prevue", "")).left(4)) if differe() and str(s.get("prevue", "")).length() >= 10 else 0
	if debut > 0 and n > 0: duree += ", de juillet %d à juin %d" % [debut, debut + n]
	elif not an.is_empty(): duree = "jusqu’en " + an if duree.is_empty() else duree + ", jusqu’en " + an
	if not duree.is_empty(): out.append(["Durée", duree.left(1).to_upper() + duree.substr(1)])
	if not str(s.poste).is_empty(): out.append(["Poste", str(s.poste)])
	var role := str(s.get("role", ""))
	if not role.is_empty() and role != "<null>": out.append(["Rôle promis", str(load("res://ui/role_contrat.gd").libelle(role))])
	if _nombre(s.get("salaire")) > 0.0: out.append(["Salaire", str(load("res://ui/salary_display.gd").exact(s.salaire))])
	if differe(): out.append(["Arrivée", "Le " + date_arrivee()])
	return out

## Le joueur finit la saison ailleurs : il arrive au changement de saison.
func differe() -> bool: return str(s.get("arrivee", "immediate")) not in ["immediate", ""]

const MOIS := ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre", "novembre", "décembre"]

func date_arrivee() -> String:
	var iso := str(s.get("prevue", ""))
	if iso.length() < 10 or not iso.left(4).is_valid_int(): return str(s.arrivee)
	var jour := int(iso.substr(8, 2))
	return "%s %s %s" % ["1er" if jour == 1 else str(jour), MOIS[clampi(int(iso.substr(5, 2)) - 1, 0, 11)], iso.left(4)]

func _an_fin() -> String:
	if s.get("fin") == null:
		var iso := str(s.get("prevue", ""))
		var n := int(_nombre(s.get("saisons")))
		return str(int(iso.left(4)) + n) if iso.length() >= 10 and n > 0 else ""
	var an := G.contract_year(s.fin)
	return an if an != "—" else ""

## Un joueur de moins de 18 ans ne signe pas seul.
func _mineur() -> bool:
	var age := _nombre((s.joueur as Dictionary).get("age"))
	return age > 0.0 and age < 18.0

func _phrase() -> String:
	var textes: Dictionary = reglages().get("textes", {})
	# Arrivée différée : la date, toujours.
	if differe(): return str(textes.differe[posmod(variante, (textes.differe as Array).size())]) % date_arrivee()
	var liste: Array = textes.get(GENRES[genre], [])
	if liste.is_empty(): return ""
	var mot := str(liste[posmod(variante, liste.size())])
	if not "%s" in mot: return mot
	var an := _an_fin()
	return mot % an if not an.is_empty() else str(s.poste)

# --- La photo et le maillot -------------------------------------------------------------------------------------------------

func _contenu_tirage(t: Vector2, club: Dictionary) -> void:
	_piece(_tirage, 4, Rect2(-t / 2.0 - Vector2(4, 4), t + Vector2(8, 8)))
	var face := _groupe(_tirage, "SignatureTirage")
	face.position = -t / 2.0 * u
	_photo(face, PHOTOS[genre], t)
	var an := _an_fin()
	var fin := "Jusqu’en " + an if not an.is_empty() else ""
	var noir := Color("262322")
	match genre:
		0:
			# L'annonce du club : ce qui compte d'abord, puis son nom.
			_legende(_mot(face, 24, 496, _phrase().to_upper(), 29, _lisible(club), t.x - 48, Charte.TITRE_GRAS))
			_mot(face, 24, 550, str(s.nom).to_upper(), 50, noir, t.x - 48, Charte.TITRE_FICHE)
			_mot(face, 24, 584, " · ".join([str(s.poste), fin].filter(func(x: String): return not x.is_empty())), 23, Color(noir, .84), t.x - 48, Charte.texte_moyen())
		1:
			# Un instantané pris au centre : son nom y était déjà, la suite s'écrit maintenant.
			_ecrire(face, Vector2(28, 474), str(s.nom), 52.0, ENCRE_BLEUE, t.x - 56, variante + 3, true, t.x / 2.0)
			_legendes.append(_ecrire(face, Vector2(28, 526), _phrase(), 42.0, ENCRE_BLEUE, t.x - 56, variante + 7, true, t.x / 2.0))
		2:
			# Sa carte du club, toute neuve.
			var clair := Maillot.contraste(Charte.IVOIRE, _vive(club)) >= 3.0
			var ecu := G.crest(club, roundi(72 * u))
			_sourd(ecu)
			face.add_child(ecu)
			ecu.position = Vector2(t.x - 98, 10) * u
			ecu.size = Vector2(72, 72) * u
			_mot(face, 28, 62, str(club.get("name", "")), 42, Charte.IVOIRE if clair else Color("1c1b1a"), t.x - 150, Charte.TITRE_FICHE)
			_mot(face, 304, 166, str(s.nom), 44, noir, t.x - 330, Charte.TITRE_FICHE)
			_mot(face, 304, 208, str(s.poste), 26, Color(noir, .82), t.x - 330, Charte.texte_moyen())
			if not fin.is_empty(): _mot(face, 304, 246, fin, 26, Color(noir, .82), t.x - 330, Charte.texte_moyen())
			_legendes.append(_ecrire(face, Vector2(304, 340), _phrase(), 46.0, ENCRE_BLEUE, t.x - 330, variante + 5))
		3:
			# Son portrait encadré pour le mur du club.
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
			plaque.position = Vector2(66, 440) * u
			plaque.size = Vector2(t.x - 132, 84) * u
			var grave := Color("2b2110")
			_mot(face, t.x / 2.0, 475, str(s.nom), 32, grave, t.x - 150, Charte.TITRE_GRAS, HORIZONTAL_ALIGNMENT_CENTER)
			_legende(_mot(face, t.x / 2.0, 508, _phrase(), 24, grave, t.x - 150, Charte.texte_moyen(), HORIZONTAL_ALIGNMENT_CENTER))

## Le portrait tel que le jeu le montre (sa matière comprise), rendu une fois à part puis tiré sur papier.
func _photo(parent: Control, place: Rect2, t: Vector2) -> void:
	var personne: Dictionary = s.joueur
	var image: TextureRect = G.portrait(int(_nombre(personne.get("portraitIndex"))), 512, personne)
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.tooltip_text = ""
	var labo := SubViewport.new()
	labo.name = "SignatureLabo"
	labo.size = Vector2i(512, 512)
	labo.disable_3d = true
	labo.gui_disable_input = true
	labo.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	parent.add_child(labo)
	# Photo détourée d'un pack : un fond de studio derrière elle.
	var studio := ColorRect.new()
	studio.color = Color("b9bab8")
	studio.size = Vector2(512, 512)
	labo.add_child(studio)
	labo.add_child(image)
	image.position = Vector2.ZERO
	image.size = Vector2(512, 512)
	_visage = labo.get_texture()
	var r := TextureRect.new()
	r.name = "SignatureVisage"
	r.texture = _visage
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	r.position = place.position * u
	r.size = place.size * u
	var m := ShaderMaterial.new()
	m.shader = PHOTO
	r.material = m
	for reglage: Array in [["dim", place.size], ["u", u], ["place", place.get_center() - t / 2.0], ["lampe_ou", Vector2(150.0 * _cote, -110.0)]]: m.set_shader_parameter(reglage[0], reglage[1])

## Maillot du club, à plat ; plié quand il attend le joueur (arrivée différée) ou l'attendait (joueur libre).
func _contenu_maillot(club: Dictionary) -> void:
	_maillot = TextureRect.new()
	_maillot.name = "SignatureMaillot"
	_maillot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_monde.add_child(_maillot)
	var habit := _habit(club)
	_maillot.visible = not habit.is_empty()
	if habit.is_empty(): return
	var plie := differe() or genre == 2
	var cote_ := 760.0 if plie else 690.0
	const MARGE := 60.0
	_maillot.texture = habit.carte_ombres
	_maillot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_maillot.size = Vector2.ONE * (cote_ + MARGE * 2.0) * u
	_maillot.pivot_offset = _maillot.size / 2.0
	var m := ShaderMaterial.new()
	m.shader = MAILLOT
	_maillot.material = m
	for cle: String in habit: m.set_shader_parameter(cle, habit[cle])
	for reglage: Array in [["plie", plie], ["cote", cote_], ["marge", MARGE], ["u", u], ["lampe_ou", Vector2(150.0 * _cote, -110.0)]]: m.set_shader_parameter(reglage[0], reglage[1])
	# Plié, la pièce visible est au-dessus du centre de l'image : on la recentre.
	_maillot.set_meta("ou", (OU_MAILLOT[genre] as Vector2) * Vector2(_cote, 1) + (Vector2(0, cote_ * .17) if plie else Vector2.ZERO))
	_maillot.set_meta("angle", deg_to_rad([7.0, -8.0, -5.0, 6.0][genre] * _cote + 1.5 * (variante % 3)))

## Maillot du club : celui de toutes les pages (ui/tenue_club.gd) ; dessiné par le manager, son dessin sur le tissu de la banque.
static func _habit(club: Dictionary) -> Dictionary:
	if club.is_empty(): return {}
	var modele: TextureRect = Tenue.maillot(club, Vector2(512, 512))
	if modele == null: return {}
	var sortie := {}
	var m := modele.material as ShaderMaterial
	if m != null:
		sortie = {"carte_ombres": modele.texture, "masque": m.get_shader_parameter("masque"), "couleur_base": m.get_shader_parameter("couleur_base"), "couleur_motif": m.get_shader_parameter("couleur_motif"), "gris_moyen": m.get_shader_parameter("gris_moyen")}
	else:
		const TISSU := "maillot-col-poignets-contrastes-face"
		var jeux := Maillot.jeux_de(Tenue._identite(club))
		if not jeux.is_empty() and Banque.texture(TISSU) != null:
			var k := Maillot.normaliser(jeux.domicile)
			sortie = {"carte_ombres": Banque.texture(TISSU), "masque": Banque.texture(TISSU + "-masque"), "dessin": modele.texture, "dessine": true,
				"couleur_base": Color(str(k.c1)), "couleur_motif": Color(str(k.c3)), "gris_moyen": float(Banque.info(TISSU).get("gris_moyen", .62))}
	modele.free()
	return sortie

# --- L'écriture -------------------------------------------------------------------------------------------------------------

func _lettre(c: String) -> Dictionary:
	if _planche.is_empty():
		var lu: Variant = JSON.parse_string(FileAccess.get_file_as_string(LETTRES + ".json"))
		if lu is Dictionary: _planche = lu
	var v: Variant = _planche.get("lettres", {}).get(c)
	return v if v is Dictionary else {}

## Écrit `texte` lettre par lettre (Caveat, planche signature_lettres) ; il rétrécit pour tenir dans `largeur`. Rend
## {lettres, total, large} : chaque lettre apparaît au fil du geste (`_tracer`). `centre` : milieu du mot, sinon à gauche.
func _ecrire(parent: Control, ou: Vector2, texte: String, corps: float, encre: Color, largeur: float, graine: int, au_centre := false, centre := 0.0) -> Dictionary:
	var large := 0.0
	for c in texte: large += float(_lettre(c).get("a", .24))
	var t := minf(corps, largeur / maxf(.1, large))
	large *= t
	var x := centre - large / 2.0 if au_centre else ou.x
	var liste: Array = []
	var total := 0.0
	var tex: Texture2D = load(LETTRES + ".png")
	var cols := int(_planche.get("colonnes", 16))
	var rangs := int(_planche.get("rangs", 16))
	for c in texte:
		var g := _lettre(c)
		if g.is_empty():
			x += .24 * t
			total += .10
			continue
		var r := ColorRect.new()
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.color = encre
		var m := ShaderMaterial.new()
		m.shader = ENCRE
		r.material = m
		parent.add_child(r)
		var coin := Vector2(x + float(g.x) * t, ou.y + float(g.y) * t)
		r.position = coin * u
		r.size = Vector2.ONE * float(g.c) * t * u
		var n := int(g.n)
		for reglage: Array in [["planche", tex], ["zone", Vector4(float(n % cols) / cols, float(n / cols) / rangs, 1.0 / cols, 1.0 / rangs)], ["largeur", float(g.c) * t], ["u", u], ["graine", float(graine * 7 + n)]]: m.set_shader_parameter(reglage[0], reglage[1])
		# Un temps pour passer à la lettre suivante : la plume ne saute pas.
		liste.append({"n": r, "de": total, "l": float(g.l), "x": x, "y": ou.y, "t": t, "p": g.p})
		total += float(g.l) + .10
		x += float(g.a) * t
	return {"lettres": liste, "total": maxf(.1, total - .10), "large": large, "lisible": texte}

static func _tracer(lettres: Array, fait: float) -> void:
	for l: Dictionary in lettres: _regler(l.n, "avance", clampf((fait - float(l.de)) / float(l.l), 0.0, 1.0))

## Point du papier où est la plume quand `fait` du geste est tracé.
static func _plume_sur(lettres: Array, fait: float) -> Vector2:
	if lettres.is_empty(): return Vector2.ZERO
	var avant: Dictionary = lettres[0]
	for l: Dictionary in lettres:
		if float(l.de) > fait:
			# Entre deux lettres : droit vers le début de la suivante.
			var k := (fait - float(avant.de) - float(avant.l)) / maxf(.001, float(l.de) - float(avant.de) - float(avant.l))
			if k > 0.0: return _sur(avant, 1.0).lerp(_sur(l, 0.0), _sin(clampf(k, 0.0, 1.0)))
			break
		avant = l
	return _sur(avant, clampf((fait - float(avant.de)) / float(avant.l), 0.0, 1.0))

static func _sur(l: Dictionary, k: float) -> Vector2:
	var p: Array = l.p
	var i := 0
	while i + 5 < p.size() and float(p[i + 5]) < k: i += 3
	var a := Vector2(float(p[i]), float(p[i + 1]))
	if i + 5 < p.size():
		var ta := float(p[i + 2])
		var tb := float(p[i + 5])
		a = a.lerp(Vector2(float(p[i + 3]), float(p[i + 4])), clampf((k - ta) / maxf(.0001, tb - ta), 0.0, 1.0))
	return Vector2(float(l.x), float(l.y)) + a * float(l.t)

func _deja_signe(parent: Control, ou: Vector2, nom: String, encre: Color, forme: int) -> void:
	var e := _ecrire(parent, ou, nom, 58.0, encre, 188.0, forme)
	var points := _trace(forme, float(e.large))
	for i in points.size(): points[i] = points[i] * Vector2(1.0, .8) + ou
	_regler(_trait(parent, points, encre, 1.9, forme), "avance", 1.0)

## Trait sous le nom, depuis le pied de la première lettre : aller-retour, longue boucle, ou un seul coup de plume.
static func _trace(forme: int, large: float) -> PackedVector2Array:
	var c := Curve2D.new()
	c.bake_interval = 2.0
	match forme:
		0:
			c.add_point(Vector2(large * .97, 15), Vector2.ZERO, Vector2(-large * .3, 9))
			c.add_point(Vector2(large * .14, 31), Vector2(large * .22, 1), Vector2(-large * .11, 0))
			c.add_point(Vector2(large * 1.10, 17), Vector2(-large * .5, 9), Vector2.ZERO)
		1:
			c.add_point(Vector2(-large * .03, 27), Vector2.ZERO, Vector2(large * .35, -6))
			c.add_point(Vector2(large * 1.04, 13), Vector2(-large * .3, 5), Vector2(large * .12, -5))
			c.add_point(Vector2(large * .84, 34), Vector2(large * .22, 1), Vector2(-large * .10, 0))
			c.add_point(Vector2(large * .95, 4), Vector2(-large * .03, 14), Vector2.ZERO)
		_:
			c.add_point(Vector2(large * .06, 25), Vector2.ZERO, Vector2(large * .3, 8))
			c.add_point(Vector2(large * 1.08, 10), Vector2(-large * .35, 12), Vector2.ZERO)
	var out := PackedVector2Array()
	var l := c.get_baked_length()
	for i in 32: out.append(c.sample_baked(l * i / 31.0, true))
	return out

func _trait(parent: Control, points: PackedVector2Array, encre: Color, epais: float, graine: int) -> ColorRect:
	var z := Rect2(points[0], Vector2.ZERO)
	for p in points: z = z.expand(p)
	z = z.grow(8.0)
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.color = encre
	var m := ShaderMaterial.new()
	m.shader = ENCRE
	r.material = m
	parent.add_child(r)
	r.position = z.position * u
	r.size = z.size * u
	var locaux := PackedVector2Array()
	for p in points: locaux.append(p - z.position)
	for reglage: Array in [["paraphe", true], ["points", locaux], ["epais", epais], ["u", u], ["graine", float(graine)], ["avance", 0.0]]: m.set_shader_parameter(reglage[0], reglage[1])
	return r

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

## Couleur du club pour un texte sur papier clair.
static func _lisible(club: Dictionary) -> Color:
	var c := _vive(club)
	while Maillot.contraste(c, Color("f1eee6")) < 4.5 and c.v > .05: c.v -= .04
	return c

## « Antoine Leroux » signe « A. Leroux », « Jean-Baptiste Senechal » « J.-B. Senechal ».
static func _griffe(nom: String) -> String:
	var mots := nom.strip_edges().split(" ", false)
	if mots.size() < 2: return nom
	var prenom := "-".join(Array(mots[0].split("-", false)).map(func(x: String) -> String: return x.left(1).to_upper() + "."))
	return prenom + " " + " ".join(mots.slice(1))

## Nom de famille entier, particule comprise : « de la Tour », « van der Merwe ».
static func _famille(nom: String) -> String:
	var mots := nom.strip_edges().split(" ", false)
	return nom if mots.size() < 2 else " ".join(mots.slice(1))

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
	for reglage: Array in [["piece", quoi], ["genre", genre], ["origine", zone.position], ["u", u], ["club", club], ["papier", Charte.PAPIER], ["lampe_ou", Vector2(150.0 * _cote, -110.0)],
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

func _legende(l: Label) -> void: _legendes.append(l)

## Visage du joueur sur la page qui revient : la même image, la plus grande. Aucun : la scène s'efface simplement.
func _viser() -> void:
	_vise = true
	_cible = Rect2()
	var cherche: Texture2D = G._pack_portrait_texture(G._pack_path(s.joueur))
	if cherche == null and not str((s.joueur as Dictionary).get("id", "")).is_empty(): cherche = Visage.texture(s.joueur)
	if cherche == null: return
	var ecran := Rect2(Vector2.ZERO, _ecran())
	for n: Node in app.find_children("*", "TextureRect", true, false):
		var r := n as TextureRect
		if r.texture != cherche or is_ancestor_of(r) or not r.is_visible_in_tree(): continue
		var z := r.get_global_rect()
		if z.size.x >= 48.0 and z.size.x > _cible.size.x and ecran.encloses(z): _cible = z

# --- Le mouvement -----------------------------------------------------------------------------------------------------------

func _quand(cle: String, t: float) -> float:
	var v: Array = PARTITIONS[genre][cle]
	return _part(t, float(v[0]), float(v[1]))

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

## Point regardé et grossissement à l'instant `t`.
func _vue(t: float) -> Array:
	var plans: Array = PLANS[genre]
	var i := 0
	while i + 1 < plans.size() and float(plans[i + 1][0]) <= t: i += 1
	var a: Array = plans[i]
	if i + 1 >= plans.size(): return [_point(a[1]), _grossi(a)]
	var b: Array = plans[i + 1]
	var k := _part(t, float(a[0]), float(b[0]))
	k = _sin(k) if genre == 3 or a[1] is String and b[1] is String else _cub2(k)
	return [_point(a[1]).lerp(_point(b[1]), k), lerpf(_grossi(a), _grossi(b), k)]

## Écran moins large que 16:9 : les vues de la table entière reculent, le contrat n'est pas coupé.
func _grossi(plan: Array) -> float:
	return float(plan[2]) * (1.0 if plan[1] is String else minf(1.0, _ecran().aspect() / 1.777))

func _point(v: Variant) -> Vector2:
	if v is Vector2: return v * Vector2(_cote, 1)
	return (_contrat.get_meta("ou") as Vector2) + Vector2(70, 190).rotated(_contrat.get_meta("angle"))

func _peindre(t: float) -> void:
	_fond.modulate.a = 1.0 if reduit else _sin(_part(t, 0.0, ENTREE))
	var vue := _vue(t)
	var plan: float = vue[1]
	_monde.scale = Vector2.ONE * plan / GROS
	_monde.position = _ecran() / 2.0 - (vue[0] as Vector2) * u * plan / GROS
	# Le contrat glisse sur la table et s'arrête.
	var pose := _cub(_quand("contrat", t))
	var contrat_ou: Vector2 = _contrat.get_meta("ou") + Vector2(-46.0 * _cote, 120.0) * (1.0 - pose)
	var contrat_a: float = _contrat.get_meta("angle") + deg_to_rad(5.0 * _cote) * (1.0 - pose)
	_poser(_contrat, contrat_ou, contrat_a)
	_ombre_contrat.pivot_offset = (CONTRAT / 2.0 + Vector2(140, 130)) * u
	_ombre_contrat.position = contrat_ou * u - _ombre_contrat.pivot_offset
	_ombre_contrat.rotation = contrat_a
	_caler(_ombre_contrat, contrat_ou, contrat_a)
	_plume(t, contrat_ou, contrat_a)
	_arriver(t)
	_sortir(t)

## Le stylo arrive, trace chaque lettre, souligne d'un trait, s'arrête un instant, puis se retire.
func _plume(t: float, ou: Vector2, angle: float) -> void:
	var x := _quand("nom", t)
	# Départ et arrivée posés, geste vif entre les deux.
	var fait := lerpf(x, _sin(x), .45) * _geste_total
	_tracer(_lettres, fait if x > 0.0 else 0.0)
	var k := _sin(_quand("paraphe", t))
	_regler(_paraphe, "avance", k)
	_paraphe.visible = k > 0.0
	var pointe := _plume_sur(_lettres, fait)
	var saut := _part(t, float(PARTITIONS[genre].nom[1]), float(PARTITIONS[genre].paraphe[0]))
	if k > 0.0:
		var ou_k := k * (_courbe.size() - 1)
		var i := mini(int(ou_k), _courbe.size() - 2)
		pointe = _courbe[i].lerp(_courbe[i + 1], ou_k - i)
	elif saut > 0.0: pointe = pointe.lerp(_courbe[0], _sin(saut))
	var loin := maxf(1.0 - _cub(_quand("arrive", t)), pow(_quand("repart", t), 2.0))
	var leve := 90.0 * loin + (9.0 * sin(PI * saut) if k <= 0.0 else 0.0)
	var sur := ou + (pointe - CONTRAT / 2.0).rotated(angle) + Vector2(560.0, -430.0) * loin + Vector2(.25, -.6) * leve * .3
	# La main accompagne la pointe de loin.
	var tourne := deg_to_rad(-50.0 - 9.0 * loin + .05 * (pointe.x - 306.0 - _large / 2.0) + .12 * (pointe.y - 700.0))
	_stylo.visible = loin < 1.0
	_stylo.position = sur * u - _stylo.pivot_offset
	_stylo.rotation = tourne
	_regler(_stylo, "hauteur", leve)
	_caler(_stylo, sur, tourne)

## Ce qui vient après la signature : la photo tombe (recrue), la carte glisse (joueur libre), le cadre se pose (prolongation),
## le maillot arrive à côté de la photo déjà là (jeune).
func _arriver(t: float) -> void:
	var x := _quand("objet", t)
	var e := _cub(x)
	var ou: Vector2 = _tirage.get_meta("ou")
	var angle: float = _tirage.get_meta("angle")
	var ech := 1.0
	var voile := 1.0
	var haut := 0.0
	match genre:
		0:
			ou += Vector2(150.0 * _cote, -130.0) * (1.0 - e)
			angle += deg_to_rad(11.0 * _cote) * (1.0 - e)
			ech = 1.0 + .30 * (1.0 - e)
			haut = 1.0 - e
			voile = minf(1.0, x * 5.0)
		2:
			e = _cub2(x) * .35 + _cub(x) * .65
			ou += Vector2(1050.0 * _cote, 90.0) * (1.0 - e)
			angle += deg_to_rad(16.0 * _cote) * (1.0 - e)
			voile = 1.0 if x > 0.0 else 0.0
		3:
			e = _sin(x)
			ou += Vector2(30.0 * _cote, -70.0) * (1.0 - e)
			ech = 1.0 + .10 * (1.0 - e)
			haut = .7 * (1.0 - e)
			voile = _part(x, 0.0, .45)
	_tirage.visible = voile > 0.0
	_ombre_tirage.visible = voile > 0.0
	_tirage.modulate.a = voile
	_ombre_tirage.modulate.a = voile
	_poser(_tirage, ou, angle, ech)
	var photo := _tirage.get_node("SignatureTirage/SignatureVisage") as TextureRect
	for cle: Array in [["org", ou], ["axe", Vector2.from_angle(angle)]]: (photo.material as ShaderMaterial).set_shader_parameter(cle[0], cle[1])
	_ombre_tirage.pivot_offset = (TIRAGES[genre] / 2.0 + Vector2(190, 190)) * u
	_ombre_tirage.position = ou * u - _ombre_tirage.pivot_offset
	_ombre_tirage.rotation = angle
	_ombre_tirage.scale = Vector2.ONE * ech
	_regler(_ombre_tirage, "hauteur", haut)
	_caler(_ombre_tirage, ou, angle)
	if _maillot.has_meta("ou"):
		var m_ou: Vector2 = _maillot.get_meta("ou")
		var m_a: float = _maillot.get_meta("angle")
		if genre == 1:
			m_ou += Vector2(620.0 * _cote, 60.0) * (1.0 - e)
			m_a += deg_to_rad(14.0 * _cote) * (1.0 - e)
			_maillot.visible = x > 0.0
		_maillot.position = m_ou * u - _maillot.pivot_offset
		_maillot.rotation = m_a
		for cle: Array in [["org", m_ou], ["axe", Vector2.from_angle(m_a)], ["hauteur", .5 * (1.0 - e) if genre == 1 else 0.0]]: (_maillot.material as ShaderMaterial).set_shader_parameter(cle[0], cle[1])
	# L'éclair de l'appareil : pour l'annonce d'une recrue seulement.
	var flash: float = PARTITIONS[genre].objet[0]
	_eclair.color.a = 0.0 if reduit or genre != 0 else .38 * _part(t, flash - .05, flash + .01) * (1.0 - _sin(_part(t, flash + .01, flash + .26)))
	var l := _quand("legende", t)
	for legende: Variant in _legendes:
		if legende is Dictionary: _tracer(legende.lettres, l * float(legende.total) if l > 0.0 else 0.0)
		else: (legende as Label).modulate.a = _sin(l)

## Retour à la page : la scène s'efface ; la photo, pleine, rejoint le visage du joueur et s'y fond.
func _sortir(t: float) -> void:
	var x := _part(t, float(SORTIE[0]), float(SORTIE[1]))
	_monde.modulate.a = 1.0 - _sin(_part(x, 0.0, .55)) if not reduit else 1.0
	var photo := _tirage.get_node("SignatureTirage/SignatureVisage") as Control
	photo.visible = true
	_envol.visible = x > 0.0 and not reduit
	if not _envol.visible: return
	if not _vise: _viser()
	_envol.visible = _cible.size.x > 0.0
	if not _envol.visible: return
	# Un seul visage à l'écran : le tirage perd le sien quand il s'envole.
	photo.visible = false
	var z := photo.get_global_transform()
	var depart := z * (photo.size / 2.0)
	var k := _cub2(_part(x, 0.0, .80))
	var cote_ := lerpf(photo.size.x * z.get_scale().x, _cible.size.x, k)
	_envol.size = Vector2.ONE * cote_
	_envol.pivot_offset = _envol.size / 2.0
	_envol.position = depart.lerp(_cible.get_center(), k) - _envol.size / 2.0
	_envol.rotation = lerpf(z.get_rotation(), 0.0, k)
	_envol.modulate.a = 1.0 - _part(x, .80, 1.0)
