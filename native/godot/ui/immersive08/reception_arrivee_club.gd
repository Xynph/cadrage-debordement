extends RefCounted
## Réception, arrivée dans un club : les fiches du club. Le président présente la maison, l'intendant la fait visiter et
## raconte une légende, le président demande une première parole puis en fait le bilan à trente jours. Outils et aiguillage :
## reception_arrivee.gd. Rien n'est calculé ici ; une valeur null retire sa tuile.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Tenue = preload("res://ui/tenue_club.gd")
const Visages = preload("res://ui/immersive08/tactics_visages.gd")
const ClubMail = preload("res://ui/club_mail.gd")
const A = preload("res://ui/immersive08/reception_arrivee.gd")
const E := A.E
const HAUTEUR := 776.0
## Hauteur de la rangée de chiffres du club.
const TUILES := 160.0

const NUMEROS := {"Pilier gauche": 1, "Talonneur": 2, "Pilier droit": 3, "Deuxième ligne": 4, "Troisième ligne": 7, "Numéro 8": 8, "Demi de mêlée": 9,
	"Demi d’ouverture": 10, "Demi d'ouverture": 10, "Ailier": 11, "Centre": 12, "Arrière": 15}
const PAROLES := {"ecoute": "Voir les cadres", "jeunes": "Lancer un jeune", "garder": "Garder nos meilleurs", "domicile": "Gagner à la maison"}
const JAUGES := {"moral": ["moral du groupe", Charte.MORAL], "supporters": ["chez les supporters", Charte.REPOS], "confiance": ["confiance du conseil", Charte.CONFIANCE]}

static func remplir(app: Control, bloc: Control, mail: Dictionary, d: Dictionary, w: float) -> float:
	match str(mail.type):
		"arrivee_club": return _club(app, bloc, d, w)
		"arrivee_visite": return _visite(app, bloc, mail, d, w)
		"arrivee_legende": return _legende(app, bloc, d, w)
		"arrivee_promesse": return _promesse(app, bloc, mail, d, w)
		"arrivee_bilan": return _bilan(app, bloc, d, w)
	return 0.0

static func _dict(v: Variant) -> Dictionary: return v if v is Dictionary else {}
static func _liste(v: Variant) -> Array: return v if v is Array else []
static func _n(v: Variant) -> bool: return v is int or v is float
static func _s(v: Variant) -> String: return str(v) if v is String else ""

## Carte d'une personne qui parle : visage, nom, fonction, mot. `staff` : {id, name, age…} ; sinon dirigeant {id, nom}.
## Corps du mot : un cran plus petit quand il évite une dernière ligne d'un seul mot.
static func _corps(mot: String, l: float) -> int:
	return 24 if A.hauteur_phrase(mot, 24, l) < A.hauteur_phrase(mot, 25, l) - 12.0 else 25

static func _hauteur_mot(mot: String, w: float, mini_h: float, cote: float, tete := 124.0) -> float:
	return maxf(mini_h, tete + A.hauteur_phrase(mot, _corps(mot, w - cote - 84.0), w - cote - 84.0) + 28.0)

static func _parole(parent: Control, zone: Rect2, personne: Dictionary, titre: String, role: String, mot: String, cote: float, anneau: Color, nom: String) -> Panel:
	var t := A._carte(parent, zone, nom)
	var rond := Rect2(28, (zone.size.y - cote) / 2.0, cote, cote)
	var x := 56.0 + cote
	if personne.has("name"): A._visage(t, personne, rond, anneau, true)
	elif not personne.is_empty(): A.dirigeant(t, personne, rond, anneau)
	else: x = 28.0
	var l := zone.size.x - x - 28.0
	var corps := _corps(mot, l)
	var h_mot := A.hauteur_phrase(mot, corps, l)
	var haut := maxf(18.0, (zone.size.y - 102.0 - h_mot) / 2.0)
	A._titre(t, x, haut + 40, titre, 40, C.IVORY, l)
	A._petit(t, x, haut + 72, role, C.MUTED, 21, l)
	A._phrase(t, Rect2(x, haut + 96, l, zone.size.y - haut - 96 - 10), mot, corps).vertical_alignment = VERTICAL_ALIGNMENT_TOP
	return t

# --- Le président présente le club -----------------------------------------------------------------------------------------

static func _club(app: Control, bloc: Control, d: Dictionary, w: float) -> float:
	var objectif: int = int(d.objectif.rang) if _n(_dict(d.get("objectif")).get("rang")) else 0
	var cap := _dict(d.get("cap"))
	var seul := objectif < 1 and cap.is_empty()
	var wg := w if seul else floorf(w * .58)
	var h2 := _hauteur_mot(str(d.mot), wg, 268.0, 184.0)
	# Le bandeau cède sa hauteur au mot du président : la fiche tient dans la page en petite fenêtre.
	var h1 := clampf(HAUTEUR - 2 * E - h2 - TUILES, 220.0, 300.0)
	var photo := A._photo_club(app, bloc, Rect2(0, 0, w, h1))
	photo.name = "ArriveeBandeau"
	A._voile(photo, Rect2(0, 0, w, h1), Color(Charte.PANNEAU, .15), Color(Charte.PANNEAU, .96))
	A._voile(photo, Rect2(0, 0, w * .6, h1), Color(Charte.PANNEAU, .75), Color(Charte.PANNEAU, 0), false)
	var club: Dictionary = app.model.club
	A.blason(photo, club, Rect2(34, h1 - 196, 170, 170))
	A._petit(photo, 232, h1 - 142, (_s(d.get("accroche")) if not _s(d.get("accroche")).is_empty() else "Bienvenue, coach").to_upper(), Charte.DORE, 21, w - 260)
	A._titre(photo, 230, h1 - 72, G.club_name(club).to_upper(), 68, C.IVORY, w - 260)
	var stade := _dict(d.get("stade"))
	var faits: Array[String] = []
	if not _s(stade.get("nom")).is_empty(): faits.append(str(stade.nom))
	if _n(stade.get("places")): faits.append(A._milliers(stade.places) + " places")
	if _n(d.get("fonde")): faits.append("fondé en %d" % int(d.fonde))
	A._petit(photo, 232, h1 - 30, "  ·  ".join(faits), C.IVORY, 24, w - 260)
	# Le président et son mot, puis ce qu'il attend.
	var y := h1 + E
	_parole(bloc, Rect2(0, y, wg, h2), d.president, str(d.president.get("nom", "")), "Président", str(d.mot), 184.0, Charte.CONFIANCE, "ArriveePresident")
	if not seul: _attentes(bloc, Rect2(wg + E, y, w - wg - E, h2), d, objectif, cap)
	y += h2 + E
	var tuiles: Array = []
	var palmares := _dict(d.get("palmares"))
	if not _s(palmares.get("texte")).is_empty(): tuiles.append(["PALMARÈS", str(palmares.texte), _s(palmares.get("detail")), Charte.DORE])
	var supporters := _dict(d.get("supporters"))
	if _n(supporters.get("abonnes")): tuiles.append(["SUPPORTERS", A._milliers(supporters.abonnes) + " abonnés", _s(supporters.get("detail")), C.IVORY])
	if _n(d.get("transferts")): tuiles.append(["BUDGET TRANSFERTS", G.euros(d.transferts), "%s votés, caisse trop juste" % G.euros(d.transfertsVotes) if _n(d.get("transfertsVotes")) else _s(d.get("proprietaire")), C.IVORY])
	var sante := _dict(d.get("sante"))
	if not _s(sante.get("libelle")).is_empty():
		var ton: Color = Charte.GAIN if _s(sante.get("etiquette")) in ["saine", "riche"] else C.IVORY if _s(sante.get("etiquette")) == "correcte" else Charte.PERTE if _n(sante.get("caisse")) and float(sante.caisse) < 0.0 else Charte.INTENSIF
		tuiles.append(["CAISSE DU CLUB", str(sante.libelle), G.euros(sante.caisse) if _n(sante.get("caisse")) else "", ton])
	if tuiles.is_empty(): return y - E
	var h3 := maxf(TUILES, HAUTEUR - y)
	A.rangee(bloc, Rect2(0, y, w, h3), tuiles)
	return y + h3

static func _attentes(bloc: Control, zone: Rect2, d: Dictionary, objectif: int, cap: Dictionary) -> void:
	var t := A._carte(bloc, zone, "ArriveeAttentes")
	var l := zone.size.x - 48.0
	var deux := objectif > 0 and not cap.is_empty()
	# Deux moitiés, ou une seule centrée : la carte suit la hauteur du mot du président.
	var moitie := zone.size.y * (.6 if deux else 1.0)
	if objectif > 0:
		var haut := (moitie - 136.0) / 2.0
		var rang: int = int(d.rang) if _n(d.get("rang")) else 0
		var clubs: int = int(d.clubs) if _n(d.get("clubs")) else 0
		var ton: Color = Charte.GAIN if rang <= objectif else Charte.PERTE
		A._petit(t, 24, haut + 26, "CETTE SAISON", C.MUTED, 18, l * .55)
		A._titre(t, 24, haut + 88, load("res://ui/objectif_club.gd").mot(objectif), 46, C.IVORY, l * (.66 if rang > 0 else 1.0))
		if rang > 0:
			A._petit(t, 24 + l, haut + 26, "AUJOURD’HUI", C.MUTED, 18, l * .4, HORIZONTAL_ALIGNMENT_RIGHT)
			A._titre(t, 24 + l, haut + 88, A._ordinal(rang), 46, ton, l * .32, HORIZONTAL_ALIGNMENT_RIGHT)
		if clubs > 1: A._cases(t, Rect2(24, haut + 108, l, 20), rang, clubs, ton, objectif)
	if deux: D.line(t, Vector2(24, moitie), Vector2(24 + l, moitie), Charte.FILET)
	if not cap.is_empty():
		var debut := moitie if deux else 0.0
		var haut := debut + (zone.size.y - debut - 84.0) / 2.0
		A._petit(t, 24, haut + 22, "L’AMBITION DU CLUB", C.MUTED, 18, l)
		A._titre(t, 24, haut + 74, _s(cap.get("court")) + (" d’ici %d" % int(cap.annee) if _n(cap.get("annee")) else ""), 40, Charte.DORE, l)

# --- L'intendant fait visiter ----------------------------------------------------------------------------------------------

static func _visite(app: Control, bloc: Control, mail: Dictionary, d: Dictionary, w: float) -> float:
	var vues: Array = []
	if not _s(d.get("ville")).is_empty(): vues.append("ville")
	if _n(d.get("installations")): vues.append("terrain")
	var bas: Array = []
	if _n(d.get("blesses")): bas.append("soin")
	var responsable := A.equipe(app, _dict(d.get("responsableCentre")))
	if not responsable.is_empty() or _n(d.get("jeunes")): bas.append("centre")
	var guide := A.equipe(app, _dict(d.get("guide")))
	var wg := floorf(w * .6)
	var x := wg + E
	var wd := w - x
	var h2 := _hauteur_mot(str(d.mot), w if bas.is_empty() else wg, 290.0, 200.0)
	# Retour dans un ancien club : ce qui a changé depuis, en bandeau sous la visite.
	var changement := _s(d.get("changement"))
	if not changement.is_empty(): changement = changement[0].to_upper() + changement.substr(1)
	var hc := 0.0 if changement.is_empty() else maxf(84.0, A.hauteur_phrase(changement, 25, w - 340.0) + 36.0)
	var h1 := maxf(340.0, HAUTEUR - E - h2 - (hc + E if hc > 0.0 else 0.0))
	var ws := w if vues.is_empty() else wg
	var stade := A._photo_club(app, bloc, Rect2(0, 0, ws, h1))
	stade.name = "ArriveeStade"
	A._voile(stade, Rect2(0, h1 * .45, ws, h1 * .55), Color(Charte.PANNEAU, 0), Color(Charte.PANNEAU, .95))
	var places := _n(d.stade.get("places"))
	A._petit(stade, 26, h1 - 92, "LE STADE", Charte.DORE, 20, 300)
	A._titre(stade, 26, h1 - 32, str(d.stade.get("nom", "")), 50, C.IVORY, ws - (290 if places else 52))
	if places: A._petit(stade, ws - 26, h1 - 34, A._milliers(d.stade.places) + " places", C.IVORY, 26, 230, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in vues.size():
		var hv := (h1 - E * (vues.size() - 1)) / vues.size()
		var zone := Rect2(x, i * (hv + E), wd, hv)
		if vues[i] == "ville": A.legende(A._photo_club(app, bloc, zone, "city"), wd, hv, "AUTOUR DU CLUB", str(d.ville))
		else: A.legende(A._photo(bloc, "training-session", zone), wd, hv, "L’ENTRAÎNEMENT", "Installations %d/10" % int(d.installations))
	var y := h1 + E
	_parole(bloc, Rect2(0, y, w if bas.is_empty() else wg, h2), guide, str(guide.get("name", "Le tour de la maison")),
		("Intendant" if str(mail.get("expediteur", "intendant")).to_lower().contains("intendant") else "Au club") + (" · %d ans" % int(guide.age) if _n(guide.get("age")) else "") if not guide.is_empty() else "L’intendance du club", str(d.mot), 200.0, Charte.REPOS, "ArriveeGuide")
	for i in bas.size():
		var lp := (wd - E * (bas.size() - 1)) / bas.size()
		var zone := Rect2(x + i * (lp + E), y, lp, h2)
		if bas[i] == "soin":
			var n := int(d.blesses)
			A.legende(A._photo(bloc, "medical-recovery", zone), lp, h2, "L’INFIRMERIE", "Aucun blessé" if n == 0 else "%d blessé%s" % [n, "s" if n > 1 else ""])
			continue
		var photo := A._photo(bloc, "academy-player", zone)
		A.legende(photo, lp, h2, "LE CENTRE", A._famille(str(responsable.get("name", ""))) if not responsable.is_empty() else "%d jeunes" % int(d.jeunes))
		if not responsable.is_empty(): A._visage(A._calque(bloc, zone), responsable, Rect2(20, h2 - 190, 92, 92), Charte.DORE, true)
	if hc <= 0.0: return y + h2
	y += h2 + E
	var c := A._carte(bloc, Rect2(0, y, w, hc), "ArriveeChangement")
	A._petit(c, 28, hc / 2.0 + 8, "DEPUIS TON DÉPART", Charte.DORE, 21, 250)
	A._phrase(c, Rect2(290, 10, w - 320, hc - 20), changement, 25)
	return y + hc

# --- Une légende du club ---------------------------------------------------------------------------------------------------

static func _legende(app: Control, bloc: Control, d: Dictionary, w: float) -> float:
	var legende: Dictionary = d.legende
	if _s(legende.get("nom")).is_empty(): return 0.0
	var autres := _liste(d.get("autres")).filter(func(a: Variant) -> bool: return a is Dictionary and not _s(a.get("nom")).is_empty()).slice(0, 3)
	var mot := _s(d.get("mot"))
	var guide := A.equipe(app, _dict(d.get("raconte")))
	var hm := 0.0 if mot.is_empty() else _hauteur_mot(mot, w, 176.0, 128.0)
	var h1 := clampf(HAUTEUR - (0.0 if mot.is_empty() else hm + E) - (0.0 if autres.is_empty() else 236.0), 340.0, 560.0)
	var photo := A._photo_club(app, bloc, Rect2(0, 0, w, h1))
	A._voile(photo, Rect2(0, 0, w, h1), Color(Charte.PANNEAU, .9), Color(Charte.PANNEAU, .55), false)
	A._voile(photo, Rect2(0, h1 * .5, w, h1 * .5), Color(Charte.PANNEAU, 0), Color(Charte.PANNEAU, .9))
	var cote := h1 - 50.0
	var ancien := A._joueur(app, legende) if not _s(legende.get("joueur")).is_empty() else {}
	if ancien.is_empty(): _maillot(app, photo, Rect2(30, 25, cote, cote), _s(legende.get("poste")))
	else: A._visage(A._calque(bloc, Rect2(0, 0, w, h1)), ancien, Rect2(50, 65, h1 - 130, h1 - 130), Charte.DORE)
	var x := cote + 64.0
	var l := w - x - 36.0
	var faits: Array[String] = []
	if not _s(legende.get("poste")).is_empty(): faits.append(str(legende.poste))
	if not _s(legende.get("periode")).is_empty(): faits.append(str(legende.periode).replace("-", " – "))
	var matchs := _n(legende.get("matchs")) and int(legende.matchs) > 0
	var haut := (h1 - (236.0 if matchs else 130.0) - (40.0 if not faits.is_empty() else 0.0)) / 2.0
	A._petit(photo, x, haut + 24, "IL A JOUÉ POUR TOI ICI" if legende.get("ancienJoueur", false) == true else "UN NOM QU’ON N’OUBLIE PAS ICI", Charte.DORE, 21, l)
	A._titre(photo, x, haut + 116, str(legende.nom).to_upper(), 76, C.IVORY, l)
	if not faits.is_empty():
		haut += 40.0
		A._petit(photo, x, haut + 118, "  ·  ".join(faits), C.IVORY, 24, l)
	if matchs:
		var nombre := A._milliers(legende.matchs)
		A._titre(photo, x, haut + 228, nombre, 84, Charte.DORE, l)
		A._petit(photo, x + A.largeur_titre(nombre, 84) + 16, haut + 228, "match" + ("s" if int(legende.matchs) > 1 else "") + " sous nos couleurs", C.IVORY, 26, l - 180)
	var y := h1
	if not mot.is_empty():
		y += E
		_parole(bloc, Rect2(0, y, w, hm), guide, str(guide.get("name", "La mémoire du club")), "Intendant" if not guide.is_empty() else "Racontée par l’intendant", mot, 128.0, Charte.REPOS, "ArriveeGuide")
		y += hm
	if autres.is_empty(): return y
	A._petit(bloc, 4, y + 44, "ILS ONT COMPTÉ AUSSI", C.MUTED, 18, w - 8)
	y += 60.0
	var lc := (w - E * (autres.size() - 1)) / autres.size()
	var h3 := 176.0
	for i in autres.size():
		var a: Dictionary = autres[i]
		var t := A._carte(bloc, Rect2(i * (lc + E), y, lc, h3), "ArriveeAncien%d" % (i + 1))
		_maillot(app, t, Rect2(14, 18, 140, 140), _s(a.get("poste")))
		var lignes: Array[String] = []
		for v: String in [_s(a.get("periode")).replace("-", " – "), A.poste_court(_s(a.get("poste")))]:
			if not v.is_empty(): lignes.append(v)
		if _n(a.get("matchs")): lignes.append(A._milliers(a.matchs) + " matchs")
		var base := (h3 - 34.0 * lignes.size() - 40.0) / 2.0
		A._titre(t, 172, base + 36, A._famille(str(a.nom)), 36, C.IVORY, lc - 190)
		for k in lignes.size(): A._petit(t, 172, base + 74 + 32 * k, lignes[k], Charte.DORE if k == 0 and not _s(a.get("periode")).is_empty() else C.MUTED, 21, lc - 190)
	return y + h3

## Maillot du club, au numéro du poste quand il est connu.
static func _maillot(app: Control, parent: Control, zone: Rect2, poste: String) -> void:
	if NUMEROS.has(poste):
		Visages.maillot(app.model, parent, zone, int(NUMEROS[poste]))
		return
	var image: TextureRect = Tenue.maillot(G.identity(app.model.club))
	if image == null: return
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	parent.add_child(image)
	D.place(image, zone)

# --- La première parole ----------------------------------------------------------------------------------------------------

static func _promesse(app: Control, bloc: Control, mail: Dictionary, d: Dictionary, w: float) -> float:
	var h1 := _hauteur_mot(str(d.mot), w, 248.0, 196.0)
	_parole(bloc, Rect2(0, 0, w, h1), d.president, "TA PREMIÈRE PAROLE", str(d.president.get("nom", "")) + " · Président", str(d.mot), 196.0, Charte.CONFIANCE, "ArriveePromesse")
	var options := _liste(d.options).filter(func(o: Variant) -> bool: return o is Dictionary).slice(0, 3)
	var choix: String = ClubMail.answer(app.model, mail)
	# « Je préfère ne rien promettre » n'a pas de carte : aucune n'est retenue ni effacée.
	if not options.any(func(o: Dictionary) -> bool: return str(o.get("id", "")) == choix): choix = ""
	var lc := (w - E * (options.size() - 1)) / options.size()
	var y := h1 + E
	# Petite fenêtre : cinq réponses sur deux lignes et plus en pied, les cartes se resserrent pour rester entières.
	var serre := C.density < .55
	var h := 384.0 if serre else 436.0
	for i in options.size():
		var o: Dictionary = options[i]
		var teinte: Color = [Charte.MORAL, Charte.REPOS, Charte.DORE][i]
		var zone := Rect2(i * (lc + E), y, lc, h)
		var pris := not choix.is_empty() and str(o.get("id", "")) == choix
		if pris: D.rect(bloc, zone.grow(3), Charte.DORE, Charte.RAYON_CARTE + 3)
		var t := A._carte(bloc, zone, "ArriveeOption_" + str(o.get("id", i)))
		A._titre(t, 24, 54 if serre else 64, _s(o.get("titre")), 34, C.IVORY, lc - 48)
		A._petit(t, 24, 88 if serre else 102, _s(o.get("mesure")), C.MUTED, 20, lc - 48)
		_concernes(app, t, o, Rect2(8, 116 if serre else 148, lc - 16, 196), teinte)
		D.line(t, Vector2(24, h - 76), Vector2(lc - 24, h - 76), Charte.FILET)
		if not _s(o.get("tenue")).is_empty(): A._petit(t, 24, h - 28, "Tenue : " + str(o.tenue), Charte.GAIN, 21, lc * .6)
		if not _s(o.get("rompue")).is_empty(): A._petit(t, lc - 24, h - 28, "sinon " + str(o.rompue), Charte.PERTE, 21, lc * .36, HORIZONTAL_ALIGNMENT_RIGHT)
		if not choix.is_empty() and not pris: t.modulate.a = .45
	return y + h

## Ceux que l'engagement concerne : les joueurs nommés, ou l'adversaire du match à gagner, sinon notre stade.
static func _concernes(app: Control, t: Control, o: Dictionary, zone: Rect2, teinte: Color) -> void:
	# `fiches` : les mêmes joueurs avec leur nom, lisibles même s'ils sont partis.
	var joueurs := _liste(o.get("fiches") if not _liste(o.get("fiches")).is_empty() else o.get("joueurs")).filter(func(j: Variant) -> bool: return not A._joueur(app, j).is_empty()).slice(0, 3)
	if not joueurs.is_empty():
		var l := zone.size.x / joueurs.size()
		for k in joueurs.size(): A.pion(app, t, joueurs[k], zone.position.x + l * (k + .5), zone.position.y, 118.0, minf(l, 170.0), teinte)
		return
	var rival := _match(o)
	if not _adversaire(app, t, rival, zone): A._photo_club(app, t, zone.grow_individual(-12, 0, -12, -12))

static func _match(o: Dictionary) -> Dictionary:
	return o.match if o.get("match") is Dictionary else o

static func _adversaire(app: Control, t: Control, rival: Dictionary, zone: Rect2) -> bool:
	var fiche := A.club(app, rival.get("club"))
	var nom := _s(rival.get("nom")) if not _s(rival.get("nom")).is_empty() else G.club_name(fiche)
	if fiche.is_empty() and (rival.get("club") == null or nom.is_empty()): return false
	if fiche.is_empty(): fiche = {"id": int(rival.club), "name": nom}
	var c := A._calque(t, zone)
	c.name = "ArriveeAdversaire"
	A.blason(c, fiche, Rect2(16, (zone.size.y - 124) / 2.0, 124, 124))
	var m := zone.size.y / 2.0
	A._petit(c, 160, m - 30, "À domicile", C.MUTED, 20, zone.size.x - 170)
	A._titre(c, 160, m + 14, nom, 32, C.IVORY, zone.size.x - 170)
	var jour := _s(rival.get("date"))
	if jour.length() >= 10: A._petit(c, 160, m + 48, "le %d/%s" % [int(jour.substr(8, 2)), jour.substr(5, 2)], Charte.DORE, 22, zone.size.x - 170)
	A.lien_club(app, c, rival.get("club"))
	return true

# --- Le bilan à trente jours -----------------------------------------------------------------------------------------------

static func _bilan(app: Control, bloc: Control, d: Dictionary, w: float) -> float:
	var tenue: bool = d.tenue == true
	var ton: Color = Charte.GAIN if tenue else Charte.PERTE
	var effet := _dict(d.get("effet"))
	var avec_effet := _n(effet.get("valeur")) and int(effet.valeur) != 0 and JAUGES.has(_s(effet.get("jauge")))
	var mot := _s(d.get("mot"))
	if mot.is_empty(): mot = "Tu avais dit que tu le ferais, tu l’as fait. Ici, ça compte." if tenue else "Tu t’étais engagé. Je ne peux pas faire comme si c’était réglé."
	var we := 330.0 if avec_effet else 0.0
	var wg := w - (we + E if avec_effet else 0.0)
	var h1 := _hauteur_mot(mot, wg, 276.0, 200.0, 140.0)
	var t := A._carte(bloc, Rect2(0, 0, wg, h1), "ArriveeVerdict")
	D.rect(t, Rect2(0, 20, 6, h1 - 40), ton, Charte.RAYON_PILULE)
	A.dirigeant(t, d.president, Rect2(32, (h1 - 200) / 2.0, 200, 200), ton)
	var l := wg - 284.0
	var haut := maxf(16.0, (h1 - 122.0 - A.hauteur_phrase(mot, _corps(mot, l), l)) / 2.0)
	A._titre(t, 256, haut + 56, "PAROLE TENUE" if tenue else "PAROLE NON TENUE", 58, ton, l)
	A._petit(t, 256, haut + 90, str(d.president.get("nom", "")) + " · Président", C.MUTED, 21, l)
	A._phrase(t, Rect2(256, haut + 114, l, h1 - haut - 124), mot, _corps(mot, l)).vertical_alignment = VERTICAL_ALIGNMENT_TOP
	if avec_effet:
		var j: Array = JAUGES[str(effet.jauge)]
		var e := A._carte(bloc, Rect2(wg + E, 0, we, h1), "ArriveeEffet")
		var v := int(effet.valeur)
		A._titre(e, we / 2.0, h1 / 2.0 + 24, ("+" if v > 0 else "−") + str(absi(v)), 120, ton, we - 40, HORIZONTAL_ALIGNMENT_CENTER)
		A._petit(e, we / 2.0, h1 / 2.0 + 74, str(j[0]), C.IVORY, 24, we - 24, HORIZONTAL_ALIGNMENT_CENTER)
	# Ce qui était promis, et pour qui.
	var y := h1 + E
	var h2 := 276.0
	var p := A._carte(bloc, Rect2(0, y, w, h2), "ArriveeParole")
	var lt := 480.0
	var fait := _liste(d.get("detail")).filter(func(x: Variant) -> bool: return x is Dictionary)
	var reussis := fait.filter(func(x: Dictionary) -> bool: return x.get("fait", false) == true).size()
	A._petit(p, 28, h2 / 2.0 - 52, "TU AVAIS PROMIS", C.MUTED, 18, lt)
	A._titre(p, 28, h2 / 2.0 + 6, _s(d.get("titre")) if not _s(d.get("titre")).is_empty() else str(PAROLES.get(str(d.choix), "Ta première parole")), 42, C.IVORY, lt)
	var recit := _s(d.get("texte"))
	if not recit.is_empty(): A._phrase(p, Rect2(28, h2 / 2.0 + 30, lt, h2 / 2.0 - 44), recit, 24, C.MUTED).vertical_alignment = VERTICAL_ALIGNMENT_TOP
	elif fait.size() > 1: A._petit(p, 28, h2 / 2.0 + 54, "%d sur %d" % [reussis, fait.size()], ton, 24, lt)
	var zone := Rect2(lt + 50, 38, w - lt - 74, h2 - 50)
	var joueurs := fait.filter(func(x: Dictionary) -> bool: return not A._joueur(app, x).is_empty()).slice(0, 4)
	for k in joueurs.size():
		var pas := minf(zone.size.x / joueurs.size(), 240.0)
		var cx := zone.position.x + (zone.size.x - pas * joueurs.size()) / 2.0 + pas * (k + .5)
		var ok: bool = joueurs[k].get("fait", false) == true
		A.pion(app, p, joueurs[k], cx, zone.position.y, 148.0, pas, Charte.GAIN if ok else Charte.PERTE, "%d min jouées" % int(joueurs[k].minutes) if _n(joueurs[k].get("minutes")) else "")
		_coche(p, cx - 58, zone.position.y + 26, ok)
	if joueurs.is_empty() and not fait.is_empty(): _rencontre(app, p, fait[0], zone, ton)
	y += h2
	# Trente jours plus tard : seulement ce qui est connu des deux côtés.
	var avant := _dict(d.get("avant"))
	var apres := _dict(d.get("apres"))
	var ecarts: Array = [["rang", "CLASSEMENT"], ["moral", "MORAL DU GROUPE"], ["confiance", "CONFIANCE DU CONSEIL"]].filter(func(x: Array) -> bool: return _n(avant.get(x[0])) and _n(apres.get(x[0])))
	if ecarts.is_empty(): return y
	y += E
	var lc := (w - E * (ecarts.size() - 1)) / ecarts.size()
	for i in ecarts.size():
		var rang: bool = ecarts[i][0] == "rang"
		var a := int(avant[ecarts[i][0]])
		var b := int(apres[ecarts[i][0]])
		_ecart(bloc, Rect2(i * (lc + E), y, lc, 168), str(ecarts[i][1]), A._ordinal(a) if rang else str(a), A._ordinal(b) if rang else str(b), signi(a - b) if rang else signi(b - a))
	return y + 168.0

## Le match promis : les deux blasons et le score, notre club à domicile.
static func _rencontre(app: Control, p: Control, m: Dictionary, zone: Rect2, ton: Color) -> void:
	if not _n(m.get("pour")) or not _n(m.get("contre")):
		_adversaire(app, p, _match(m), zone)
		return
	var c := A._calque(p, zone)
	c.name = "ArriveeAdversaire"
	var mi := zone.size.x / 2.0
	A.blason(c, app.model.club, Rect2(mi - 300, 18, 140, 140))
	var rival := A.club(app, m.get("club"))
	A.blason(c, rival if not rival.is_empty() else {"id": int(m.get("club", 0)), "name": _s(m.get("nom"))}, Rect2(mi + 160, 18, 140, 140))
	A._titre(c, mi, 120, "%d – %d" % [int(m.pour), int(m.contre)], 84, ton, 290, HORIZONTAL_ALIGNMENT_CENTER)
	A._petit(c, mi, zone.size.y - 24, "contre " + _s(m.get("nom")), C.IVORY, 24, zone.size.x - 20, HORIZONTAL_ALIGNMENT_CENTER)
	A.lien_club(app, c, m.get("club"))

static func _ecart(parent: Control, zone: Rect2, surtitre: String, avant: String, apres: String, sens: int) -> void:
	var t := A._carte(parent, zone, "ArriveeEcart")
	var ton: Color = Charte.GAIN if sens > 0 else Charte.PERTE if sens < 0 else C.IVORY
	A._petit(t, 24, 44, surtitre, C.MUTED, 18, zone.size.x - 48)
	A._titre(t, 24, 120, avant, 44, C.MUTED, 130)
	var x := 24.0 + A.largeur_titre(avant, 44) + 22.0
	var fleche := C.icon("arrow", 34, C.MUTED)
	t.add_child(fleche)
	D.place(fleche, Rect2(x, 86, 34, 34))
	A._titre(t, x + 58, 124, apres, 62, ton, zone.size.x - x - 80)

static func _coche(parent: Control, cx: float, cy: float, ok: bool) -> void:
	var rond := D.rect(parent, Rect2(cx - 22, cy - 22, 44, 44), Charte.PANNEAU_2, Charte.RAYON_PILULE)
	var fond := D.rect(rond, Rect2(4, 4, 36, 36), Charte.GAIN if ok else Charte.PERTE, Charte.RAYON_PILULE)
	var icone := C.icon("check" if ok else "close", 24, Charte.PANNEAU)
	fond.add_child(icone)
	D.place(icone, Rect2(6, 6, 24, 24))
