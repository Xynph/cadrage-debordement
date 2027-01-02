extends RefCounted
## Candidats pour le poste choisi (maquette 10-composition-1, sous le terrain) : tout l'effectif dans un tableau dense
## trié par note au poste (lettre E- à S+ comme le Niveau + familiarité naturel / 2e poste / dépanne, « — » si inconnue), condition (repère
## 80 %), statut en mots et action (Choisir, Échanger, Libérer). Les joueurs non qualifiés ou indisponibles restent
## visibles en bas, grisés, avec leur raison. Filtre « Hors feuille seulement », recherche par nom, tri par en-tête.
## Emprunt de la variante 3 : sur les n° 1-3 et 16-18, l'encart « Première ligne formée » (loi 3) se place à droite.
## Toute affectation passe par la commande du moteur `set_lineup` (tactics_selection.gd), jamais par l'interface.
## Exemple : `Candidats.build(app, page, Rect2(0, 914, 2248, 386), premiere_ligne, choisir)`.
const Sante = preload("res://ui/pastilles_sante.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Selection = preload("res://ui/immersive08/tactics_selection.gd")
const Commune = preload("res://ui/immersive08/fiche_commune.gd")
const PersonName = preload("res://ui/person_name.gd")
const P = preload("res://ui/immersive08/projection.gd")
const Carte = preload("res://ui/carte_joueur_survol.gd")
const Poste = preload("res://ui/immersive08/tactics_poste.gd")
const Notation = preload("res://ui/notation_staff.gd")
const SurvolLigne = preload("res://ui/survol_ligne.gd")
const LIGNE := 33.0
const METIERS := {1: "pilier gauche", 2: "talonneur", 3: "pilier droit"}
const ENCART := 720.0
const ENCART_DESSOUS := 262.0

static func lecture(app: Control) -> Dictionary:
	if not app.management_ui.get("candidates_reading") is Dictionary:
		app.management_ui.candidates_reading = {"key":"note", "descending":true, "hors_feuille":false, "recherche":""}
	return app.management_ui.candidates_reading

## `titre_pose` (facultatif) : pose le titre à la place du titre par défaut (Composition : onglets Candidats / Hors groupe) ;
## il doit nommer « TacticsCandidatesTitle » le libellé qui porte le numéro du poste.
static func build(app: Control, page: Control, zone: Rect2, premiere: Dictionary, choisir: Callable, avis_haut: float = 0.0, encart_l: float = ENCART, titre_pose: Callable = Callable()) -> Panel:
	var bloc := D.rect(page, zone, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	bloc.name = "TacticsCandidates"
	bloc.mouse_filter = Control.MOUSE_FILTER_PASS
	var slot: int = clampi(int(app.selected_slot), 0, 22)
	var poste := Selection.slot(app.model, slot)
	var numero := slot + 1
	var titre := "Candidats pour le poste n° %d · %s" % [numero, str(poste.get("label", ""))] if slot < 15 else "Candidats pour le n° %d · %s remplaçant" % [numero, str(poste.get("label", "")).to_lower()]
	if titre_pose.is_valid(): titre_pose.call(bloc)
	else: Kit.titre(bloc, 24, 34, titre, 24, 1000).name = "TacticsCandidatesTitle"
	var etat := lecture(app)
	var w := zone.size.x
	# Filtre et recherche, à droite du titre.
	var recherche := LineEdit.new()
	recherche.name = "TacticsCandidateSearch"
	recherche.placeholder_text = "Nom…"
	recherche.text = str(etat.recherche)
	recherche.add_theme_font_override("font", Charte.TEXTE)
	recherche.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(18)))
	recherche.add_theme_color_override("font_color", Charte.IVOIRE)
	recherche.add_theme_color_override("font_placeholder_color", Charte.IVOIRE_2)
	var champ := C.box(Charte.PANNEAU_3, Charte.IVOIRE_3, Charte.RAYON_PILULE, 8)
	recherche.add_theme_stylebox_override("normal", champ)
	var champ_focus := C.box(Charte.PANNEAU_3, Charte.IVOIRE, Charte.RAYON_PILULE, 8)
	champ_focus.set_border_width_all(2)
	recherche.add_theme_stylebox_override("focus", champ_focus)
	recherche.accessibility_name = "Rechercher un candidat par son nom"
	bloc.add_child(recherche)
	D.place(recherche, Rect2(w - 22 - 190, 10, 190, 34))
	var filtre := CheckBox.new()
	filtre.name = "TacticsCandidateOutsideOnly"
	# Petite fenêtre : libellé court, la case reste visible avec son état (carré plein si cochée).
	filtre.text = "Hors feuille" if C.dense() else "Hors feuille seulement"
	filtre.button_pressed = bool(etat.hors_feuille)
	filtre.accessibility_name = "Hors feuille seulement"
	Kit.styler_case(filtre)
	bloc.add_child(filtre)
	D.place(filtre, Rect2(w - 22 - 190 - 16 - 250, 10, 250, 34))
	var compte := Kit.etiquette(bloc, w - 22 - 190 - 16 - 250 - 16, 32, "", 520, true)
	compte.name = "TacticsCandidateCount"
	D.line(bloc, Vector2(24, 48), Vector2(w - 24, 48), Charte.FILET)
	var haut := 48.0 + avis_haut
	var avec_encart := Selection.place_premiere_ligne(app.model, slot)
	# Petite fenêtre : à côté, le tableau n'aurait plus la place de ses colonnes ; l'encart passe dessous.
	var dessous := ENCART_DESSOUS if avec_encart and C.dense() else 0.0
	var largeur_table := w - 44 - (encart_l + 24 if avec_encart and dessous == 0.0 else 0.0)
	if avec_encart:
		var place := Rect2(w - 22 - encart_l, haut + 8, encart_l, zone.size.y - haut - 16) if dessous == 0.0 else Rect2(22, zone.size.y - dessous, w - 44, dessous - 8)
		encart(app, bloc, place, slot, premiere, choisir)
	var message := Kit.texte(bloc, 24, zone.size.y - dessous - 12, str(Selection.state(app).get("message", "")), Charte.IVOIRE_2, largeur_table)
	message.name = "TacticsCandidateMessage"
	var colonnes := _colonnes(app, slot, largeur_table)
	var entete := Control.new()
	entete.name = "TacticsCandidateHeader"
	entete.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bloc.add_child(entete)
	D.place(entete, Rect2(24, haut + 4, largeur_table, 32))
	var defilement := ScrollContainer.new()
	defilement.name = "TacticsCandidateScroll"
	defilement.follow_focus = true
	defilement.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bloc.add_child(defilement)
	var bas := zone.size.y - dessous - 30
	D.place(defilement, Rect2(24, haut + 38, largeur_table, bas - haut - 38))
	var lignes := Control.new()
	lignes.name = "TacticsCandidateRows"
	lignes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	defilement.add_child(lignes)
	var remplir := func(): _remplir(app, lignes, compte, slot, largeur_table, colonnes)
	_entete(app, entete, colonnes, remplir)
	recherche.text_changed.connect(func(texte: String):
		etat.recherche = texte
		remplir.call())
	filtre.toggled.connect(func(actif: bool):
		etat.hors_feuille = actif
		remplir.call())
	remplir.call()
	defilement.set_deferred("scroll_vertical", int(Selection.state(app).get("scroll", 0)))
	defilement.get_v_scroll_bar().value_changed.connect(func(valeur: float): Selection.state(app).scroll = int(valeur))
	return bloc

## Colonnes du tableau, mesurées sur leur contenu (police plancher comprise) : [x, largeur] par clé. Faute de place
## (encart première ligne, petite fenêtre) : marques abrégées, postes resserrés, barre de condition plus courte puis
## retirée ; jamais une colonne sur sa voisine. La place libre va surtout au nom et au statut.
static func _colonnes(app: Control, slot: int, largeur: float) -> Dictionary:
	var nom := 0.0
	var postes := 0.0
	var serres := 0.0
	var statut_lien := Kit.largeur("Titulaire n° 15", 18)
	var statut_seul := 0.0
	for person: Dictionary in app.model.get("squad", []):
		nom = maxf(nom, Kit.largeur(Kit.casse(str(person.get("name", "")), true), 18))
		var t := Selection.positions(person)
		postes = maxf(postes, Kit.largeur(t, 16))
		serres = maxf(serres, Kit.largeur(t.replace(" · ", "·"), 16))
		var s := statut(app, person, slot)
		if str(s.action).is_empty(): statut_seul = maxf(statut_seul, Kit.largeur(str(s.texte), 18))
		else: statut_lien = maxf(statut_lien, Kit.largeur(str(s.texte), 18))
	var info := (maxf(14.0, C.px(18)) + 8.0) / C.density
	nom += 40.0 + info + 8.0
	var action := Kit.largeur("Échanger →", 18) + 14.0
	var valeur := maxf(64.0, Kit.largeur("! 100 %", 18) + 10.0)
	var barre := 76.0
	var courte := false
	var ecart := 14.0
	var titre_note := Kit.largeur("AU POSTE ▼", 16) + 4.0
	var titre_postes := Kit.largeur("POSTES ▼", 16) + 4.0
	var titre_condition := Kit.largeur("CONDITION ▼", 16) - 4.0 if C.dense() else 0.0
	var statut_l := maxf(Kit.largeur("Titulaire n° 15", 18), statut_seul - action) + 8.0
	var l := {}
	for essai in 7:
		var marque := maxf(Poste.largeur_marque(1, courte), Poste.largeur_marque(2, courte))
		l = {"name":nom, "info":maxf(Sante.largeur_colonne(), Kit.largeur("INFO", 16) + 6.0), "positions":maxf(titre_postes, (serres if essai >= 3 else postes) + 8.0),
			"note":maxf(titre_note, 32.0 + Poste.ecart_marque() + marque + 4.0), "condition":maxf(titre_condition, barre + valeur), "status":statut_l}
		var total := 8.0 + action
		for cle: String in l: total += float(l[cle]) + ecart
		if total <= largeur: break
		match essai:
			0: courte = true
			1: ecart = 8.0
			2: barre = 30.0
			4: barre = 18.0 if C.dense() else 0.0
			# Les noms les plus longs cèdent quelques points (points de suspension) plutôt que de retirer la barre.
			5: if C.dense(): nom = maxf(Kit.largeur("M. Exemple-Nom", 18) + 40.0, nom - (total - largeur))
	var libre := largeur - 8.0 - action
	for cle: String in l: libre -= float(l[cle]) + ecart
	if libre < 0.0: l.positions = maxf(titre_postes, float(l.positions) + libre)
	else:
		var parts := {"name":.42, "info":0.0, "positions":.14, "note":.06, "condition":.08, "status":.30}
		for cle: String in l: l[cle] = float(l[cle]) + libre * float(parts[cle])
	var colonnes := {"barre":barre, "valeur":valeur, "courte":courte}
	var x := 8.0
	for cle: String in ["name", "info", "positions", "note", "condition", "status"]:
		colonnes[cle] = [x, l[cle]]
		x += float(l[cle]) + ecart
	colonnes.action = [largeur - action, action - 10.0]
	return colonnes

## Postes d'un candidat dans sa colonne : « 11 · 12 · 13 », resserré s'il le faut ; au-delà, les premiers et « +n ».
static func texte_postes(texte: String, largeur: float, taille: int = 16) -> String:
	if Kit.largeur(texte, taille) <= largeur: return texte
	var postes := texte.split(" · ")
	var serre := "·".join(postes)
	var n := postes.size() - 1
	while n > 0 and Kit.largeur(serre, taille) > largeur:
		serre = "·".join(postes.slice(0, n)) + " +%d" % (postes.size() - n)
		n -= 1
	return serre

static func _entete(app: Control, entete: Control, colonnes: Dictionary, remplir: Callable) -> void:
	var etat := lecture(app)
	var large := float(colonnes.positions[1]) >= Kit.largeur("POSTES MAÎTRISÉS ▼", 16)
	for colonne: Array in [["name", "Joueur"], ["info", "Info"], ["positions", "Postes maîtrisés" if large else "Postes"], ["note", "Au poste"], ["condition", "Condition"], ["status", "Statut"]]:
		var cle: String = colonne[0]
		var place: Array = colonnes[cle]
		var droite := cle == "note"
		var fleche: String = (" ▼" if etat.descending else " ▲") if etat.key == cle else ""
		if cle in ["status", "info"]:
			Kit.etiquette(entete, place[0], 22, colonne[1], place[1]).name = "CandidateColonne_" + cle
			continue
		var tri := Kit.lien(entete, Rect2(float(place[0]) - 4, 0, float(place[1]) + 8, 30), str(colonne[1]).to_upper() + fleche, func():
			etat.descending = not etat.descending if etat.key == cle else cle in ["note", "condition"]
			etat.key = cle
			app._render()
			var cible: Control = app.root_content.find_child("CandidateSort_" + cle, true, false)
			if cible != null: cible.grab_focus.call_deferred(), "CandidateSort_" + cle, 16)
		tri.add_theme_font_override("font", C.DISPLAY)
		tri.add_theme_color_override("font_color", Charte.IVOIRE if etat.key == cle else Charte.IVOIRE_2)
		if droite: tri.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		tri.tooltip_text = "Trier par " + str(colonne[1]).to_lower()
	D.line(entete, Vector2(0, 31), Vector2(entete.size.x / C.density, 31), Charte.FILET)

## Statut lisible d'un candidat pour la place choisie : {texte, couleur, eligible, action}.
static func statut(app: Control, person: Dictionary, slot: int) -> Dictionary:
	var id := str(person.get("id", ""))
	var source := Selection.source(app.model, id)
	var qualifie: bool = id in Selection.slot(app.model, slot).get("eligibleIds", [])
	var dispo := Commune.disponibilite(app, person, "squad")
	if dispo.etat == "suspendu":
		return {"texte":"! " + str(dispo.texte), "couleur":Charte.D, "eligible":false, "action":"Libérer" if source == slot else ""}
	# Blessé encore en place : sa raison, sous le séparateur, et « Libérer » ; les candidats qui peuvent jouer passent devant.
	if source == slot and dispo.etat == "blesse":
		return {"texte":"✚ Blessé", "couleur":Charte.D, "eligible":false, "action":"Libérer"}
	if source == slot:
		return {"texte":("Titulaire n° %d" if slot < 15 else "Rempl. n° %d") % (slot + 1), "couleur":Charte.IVOIRE, "eligible":true, "action":"Libérer"}
	if dispo.etat in ["blesse", "suspendu"]:
		return {"texte":("✚ " if dispo.etat == "blesse" else "! ") + str(dispo.texte), "couleur":Charte.D, "eligible":false, "action":""}
	if not qualifie:
		var raison := raison_refus(app, person, slot) if dispo.etat in ["apte", "reprise"] else str(dispo.texte)
		return {"texte":raison, "couleur":Charte.IVOIRE_2, "eligible":false, "action":"", "non_qualifie":dispo.etat in ["apte", "reprise"]}
	if source >= 0:
		# Maillot visé vide : le joueur y est déplacé, il n'y a personne avec qui échanger.
		var action := "Déplacer →" if Selection.slot(app.model, slot).get("playerId") == null else "Échanger →"
		return {"texte":("Titulaire n° %d" if source < 15 else "Rempl. n° %d") % (source + 1), "couleur":Charte.IVOIRE, "eligible":true, "action":action}
	var texte := "Hors groupe"
	if dispo.etat in ["selection", "reprise"]: texte += " · " + str(dispo.texte).to_lower()
	return {"texte":texte, "couleur":Charte.IVOIRE, "eligible":true, "action":"Choisir →"}

## Pourquoi un joueur en état de jouer ne peut pas tenir la place. Le moteur ne ferme par métier que la première ligne (loi 3 :
## seuls les joueurs formés entrent en mêlée, aux n° 1, 2, 3 et sur leurs remplaçants) ; ailleurs chacun peut dépanner, et un
## refus veut dire absent ce jour-là (sélection, congé d'un amical) ou, au Japon, hors inscription ou quota.
static func raison_refus(app: Control, person: Dictionary, slot: int) -> String:
	var numero := Selection.number(app.model, slot)
	if numero in [1, 2, 3] and not Selection.forme_premiere_ligne(app.model, person, numero):
		var autres: Array = [1, 2, 3].filter(func(n: int): return Selection.forme_premiere_ligne(app.model, person, n))
		if autres.size() == 1: return "Seulement " + str(METIERS[autres[0]])
		return "Pas formé " + str(METIERS[numero])
	return "Hors inscription ou quota" if app.model.has("japanEligibility") else "Absent ce jour-là"

static func _remplir(app: Control, lignes: Control, compte: Label, slot: int, largeur: float, colonnes: Dictionary) -> void:
	for enfant in lignes.get_children():
		lignes.remove_child(enfant)
		enfant.queue_free()
	var etat := lecture(app)
	var recherche := str(etat.recherche).strip_edges().to_lower()
	var qualifies: Array = []
	var autres: Array = []
	for person: Dictionary in app.model.get("squad", []):
		var id := str(person.get("id", ""))
		if bool(etat.hors_feuille) and Selection.source(app.model, id) >= 0 and Selection.source(app.model, id) != slot: continue
		if not recherche.is_empty() and not str(person.get("name", "")).to_lower().contains(recherche): continue
		var s := statut(app, person, slot)
		(qualifies if s.eligible else autres).append({"person":person, "statut":s})
	var cle := str(etat.key)
	# Valeur de tri calculée une fois par joueur : la lettre au poste coûte cher et chaque comparaison la recalculait
	# (≈ 750 calculs pour 61 joueurs).
	for entree: Dictionary in qualifies + autres: entree.valeur = _valeur(app, entree.person, slot, cle)
	var tri := func(a: Dictionary, b: Dictionary) -> bool:
		var va: Variant = a.valeur
		var vb: Variant = b.valeur
		if va == null and vb != null: return false
		if vb == null and va != null: return true
		if va != vb and va != null: return (va > vb) if etat.descending else (va < vb)
		return str(a.person.get("id", "")) < str(b.person.get("id", ""))
	qualifies.sort_custom(tri)
	autres.sort_custom(tri)
	var toutes: Array = qualifies + autres
	compte.text = ("%d candidat%s · %d plus bas" % [qualifies.size(), "s" if qualifies.size() > 1 else "", autres.size()] if C.dense() else "%d candidat%s · %d autre%s plus bas" % [qualifies.size(), "s" if qualifies.size() > 1 else "", autres.size(), "s" if autres.size() > 1 else ""]).to_upper()
	# Choisissables d'abord (triés), puis les indisponibles et non qualifiés sous un séparateur visible : le tri ne paraît
	# jamais contradictoire (une lettre B blessée sous des D, revue du vérificateur du 25/11).
	var separateur := not qualifies.is_empty() and not autres.is_empty()
	lignes.custom_minimum_size = Vector2(C.px(largeur), C.px(maxf(LIGNE, (toutes.size() + (1 if separateur else 0)) * LIGNE)))
	if toutes.is_empty():
		Kit.texte(lignes, 8, 23, "Aucun joueur ne correspond.", Charte.IVOIRE_2, largeur - 16)
	if separateur:
		var bande := Control.new()
		bande.name = "TacticsCandidatesSeparateur"
		bande.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lignes.add_child(bande)
		D.place(bande, Rect2(0, qualifies.size() * LIGNE, largeur, LIGNE))
		# Première ligne : la raison de la longue liste grise, dite une fois.
		var mot := "SÉCURITÉ EN MÊLÉE : SEULS LES JOUEURS FORMÉS À CE POSTE Y JOUENT" if Selection.number(app.model, slot) in [1, 2, 3] else "INDISPONIBLES"
		var large := minf(largeur - 48.0, C.font(700).get_string_size(mot, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(15))).x / C.density + 4.0)
		# Le filet s'arrête de part et d'autre du texte.
		for bout: Array in [[0.0, 14.0], [30.0 + large, largeur - 30.0 - large]]:
			D.rect(bande, Rect2(bout[0], LIGNE / 2.0 - 1.0, maxf(0.0, bout[1]), 2.0), Color(Charte.IVOIRE_3, .45))
		var titre := D.text(bande, 16, LIGNE / 2.0 + 6.0, mot, 15, Charte.IVOIRE_2, 700, large)
		titre.name = "TacticsCandidatesRaison"
	for i in toutes.size():
		_ligne(app, lignes, i + (1 if separateur and i >= qualifies.size() else 0), toutes[i].person, toutes[i].statut, slot, largeur, colonnes)

static func _valeur(app: Control, person: Dictionary, slot: int, cle: String) -> Variant:
	match cle:
		"note":
			# Lettre MONTRÉE (à égalité : nom), jamais la note cachée.
			var r := Notation.rang_lettre(Selection.lettre(app.model, person, slot))
			return r if r >= 0.0 else null
		"condition":
			var v: Variant = person.get("condition")
			return float(v) if v is int or v is float else null
		"positions": return Selection.positions(person)
	return str(person.get("name", ""))

static func _ligne(app: Control, parent: Control, rang: int, person: Dictionary, s: Dictionary, slot: int, largeur: float, colonnes: Dictionary) -> void:
	var id := str(person.get("id", ""))
	var source := Selection.source(app.model, id)
	var actuel := source == slot
	var bouton := Selection.PlayerButton.new()
	bouton.name = "TacticsCandidate_" + id.validate_node_name()
	bouton.set_meta("player_id", id)
	parent.add_child(bouton)
	# Rayure et survol communs à toutes les listes du jeu ; la place tenue garde son fond et son repère.
	bouton.focus_mode = Control.FOCUS_ALL
	var fond_ligne = SurvolLigne.appliquer(bouton, actuel, Charte.PANNEAU_3 if actuel else Charte.PANNEAU, app.accent)
	fond_ligne.rang_fixe = rang
	D.place(bouton, Rect2(0, rang * LIGNE, largeur, LIGNE))
	Selection.wire(bouton, app, id, source, -1, str(person.get("name", "")))
	if actuel: Kit.marqueur(bouton, Rect2(1, 5, 4, LIGNE - 10))
	var gris := not bool(s.eligible)
	bouton.set_meta("eligible", not gris)
	var encre := Charte.IVOIRE_3 if gris else Charte.IVOIRE
	var portrait := G.portrait(int(person.get("portraitIndex", 0)), C.px(26), person)
	portrait.name = "TacticsPortrait_" + id.validate_node_name()
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if gris: portrait.modulate = Color(1, 1, 1, .55)
	bouton.add_child(portrait)
	D.place(portrait, Rect2(colonnes.name[0], 3, 27, 27))
	Carte.lier(app, portrait, id, "squad")
	# Nom à la largeur de son texte, (i) juste après : la place du (i) (icône + écart, en pixels réels) est gardée dans la
	# colonne Joueur, jamais sur la colonne Postes (capture de la feuille de la sélection, 04/12/2026).
	# Initiale + nom complet, comme sur le terrain (rien au survol du nom, règle du 25/11) ; nom entier pour le lecteur d'écran.
	var nom_complet := str(person.get("name", ""))
	var nom_joueur := Kit.casse(nom_complet, true)
	var place_nom := maxf(40.0, float(colonnes.name[1]) - 40.0 - (maxf(14.0, C.px(18)) + 8.0) / C.density)
	var lien_nom := Kit.nom(app, bouton, Rect2(colonnes.name[0] + 36, 3, minf(place_nom, Kit.largeur(nom_joueur, 18) + 6), 27), nom_joueur, id, "TacticsCandidateName_" + id.validate_node_name(), encre)
	lien_nom.accessibility_name = nom_complet + " · fiche joueur"
	_centrer(lien_nom)
	Sante.poser(app, bouton, Rect2(colonnes.info[0], 0, colonnes.info[1], LIGNE), person)
	var postes := Kit.texte(bouton, colonnes.positions[0], 23, texte_postes(Selection.positions(person), float(colonnes.positions[1]) - 4.0), Charte.IVOIRE_3 if gris else Charte.IVOIRE_2, colonnes.positions[1], 16)
	postes.name = "TacticsCandidatePositions"
	var non_qualifie := bool(s.get("non_qualifie", false))
	# Note au poste en lettre + familiarité (les étoiles ont été rejetées par Léo le 21/11/2026, le chiffre le 24/11) ;
	# le tri reste sur la note cachée.
	# Non qualifié : sa lettre reste visible (grisée), jamais une pastille vide.
	var note: Dictionary = Selection.lettre(app.model, person, slot)
	var familiarite := -1 if non_qualifie else Selection.familiarite(app.model, person, slot)
	Poste.poser(bouton, Rect2(colonnes.note[0], 8, colonnes.note[1], 18), note, familiarite, "TacticsCandidateRating", true, bool(colonnes.courte), gris)
	# Colonne Condition : barre + pourcentage tiennent dans la colonne (barre courte ou absente quand le tableau est
	# étroit), jamais sur le statut qui suit.
	var barre := float(colonnes.barre)
	var valeur := float(colonnes.valeur)
	if gris:
		var v: Variant = person.get("condition")
		Kit.texte(bouton, colonnes.condition[0] + barre + valeur, 23, ("%d %%" % roundi(float(v))) if v is int or v is float else "—", Charte.IVOIRE_3, valeur - 4.0, 18, HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		Kit.condition(bouton, colonnes.condition[0], 23, person.get("condition"), barre, valeur)
	# Sans lien d'action (non qualifié, blessé) : le statut prend aussi la place de l'action (« Non qualifié au poste » entier à 1280).
	var place_statut: float = colonnes.status[1] if not str(s.action).is_empty() and Selection.editable(app) else largeur - float(colonnes.status[0]) - 8.0
	var texte := Kit.texte(bouton, colonnes.status[0], 23, str(s.texte), s.couleur, place_statut)
	texte.name = "TacticsCandidateStatus"
	if s.couleur == Charte.D: texte.add_theme_font_override("font", Kit.texte_gras())
	var action := str(s.action)
	if not action.is_empty() and Selection.editable(app):
		var quoi: Callable = (func(): liberer(app, id, slot)) if actuel else (func(): activer(app, id, slot))
		var lien := Kit.lien(bouton, Rect2(colonnes.action[0] + colonnes.action[1], 0, 0, LIGNE), action, quoi, "LineupRemove" if actuel else "TacticsCandidateAction_" + id.validate_node_name(), 18, true)
		lien.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lien.focus_mode = Control.FOCUS_NONE
		_centrer(lien)
		lien.mouse_filter = Control.MOUSE_FILTER_PASS
	bouton.accessibility_name = "%s · %s · %s · %s" % [str(person.get("name", "")), Selection.positions(person), Poste.accessible(note, familiarite), str(s.texte)]
	var sante := Sante.texte(app, person)
	if not sante.is_empty(): bouton.accessibility_name += " · " + sante
	bouton.pressed.connect(func(): activer(app, id, slot))

## Clic ou Entrée sur un candidat : affecte (ou échange) par la commande du moteur ; « Libérer » pour le joueur en place ;
## un candidat non qualifié n'est jamais affecté : sa raison s'écrit sous le tableau.
static func activer(app: Control, id: String, slot: int) -> void:
	var lecture_tactique := Selection.state(app)
	if not Selection.editable(app):
		lecture_tactique.message = "La feuille ne se modifie plus : match en cours ou commande en attente."
		_message(app)
		return
	var person := Selection.player(app.model, id)
	var s := statut(app, person, slot)
	if Selection.source(app.model, id) == slot:
		lecture_tactique.message = "%s tient déjà le n° %d : « Libérer » (ou Suppr sur sa carte) le retire de la feuille." % [str(person.get("name", "")), slot + 1]
		_message(app)
		return
	if not s.eligible:
		lecture_tactique.message = "%s ne peut pas tenir le n° %d : %s." % [str(person.get("name", "")), slot + 1, str(s.texte).to_lower().trim_prefix("✚ ").trim_prefix("! ")]
		_message(app)
		return
	lecture_tactique.message = "%s au n° %d." % [str(person.get("name", "")), slot + 1]
	lecture_tactique.focus = "LineupSlot%02d" % (slot + 1)
	Selection.apply(app, Selection.payload(app, id, Selection.source(app.model, id)), slot)

## « Libérer » (lien du titulaire, Suppr sur sa carte) : petite confirmation autorisée par Léo (19/11/2026), puis la
## commande set_lineup du moteur vide la place.
static func liberer(app: Control, id: String, slot: int) -> void:
	if not Selection.editable(app) or Selection.source(app.model, id) != slot: return
	var nom := str(Selection.player(app.model, id).get("name", ""))
	app.confirm("Libérer le n° %d ?" % (slot + 1), "%s quitte la feuille et rejoint le groupe ; le n° %d reste vide jusqu’à ton prochain choix." % [Kit.casse(nom), slot + 1], func():
		var lecture_tactique := Selection.state(app)
		lecture_tactique.message = "Poste n° %d libéré : %s rejoint le groupe." % [slot + 1, Kit.casse(nom)]
		lecture_tactique.focus = "LineupSlot%02d" % (slot + 1)
		app._command("set_lineup", {"playerId":null, "slot":slot}), true)
	# Fenêtre ouverte par la coque (feuille de la sélection : `app` est son relais, tactics_nation.gd).
	var hote: Node = app.get("reel") if app.get("reel") is Node else app
	for enfant in hote.get_children():
		if enfant is ConfirmationDialog and enfant.visible:
			enfant.name = "LineupReleaseConfirm"
			enfant.get_ok_button().text = "LIBÉRER"

static func _message(app: Control) -> void:
	var label := app.root_content.find_child("TacticsCandidateMessage", true, false) as Label
	if label == null: return
	label.text = str(Selection.state(app).get("message", ""))
	label.visible = not label.text.is_empty()

## Nom dans l'encart : « K. Fairclough » ; écran compact : le nom de famille seul, l'initiale coûtait la place du nom.
static func _nom_encart(nom_complet: String) -> String:
	var court := Kit.casse(nom_complet, true)
	if C.dense() and court.find(". ") > 0: court = court.substr(court.find(". ") + 2)
	return court

## Numéro de la place (lien vers ses candidats) : « 1 · » ; écran compact : « 1 ».
static func _numero_encart(place: int) -> String:
	return ("%d" if C.dense() else "%d ·") % (place + 1)

## Écran compact (1280 × 720) : « Pilier g. », « Talon. », « Pilier d. » ; le poste complet ailleurs.
static func _poste_court(libelle: String) -> String:
	if not C.dense(): return libelle
	return {"Pilier gauche": "Pilier g.", "Talonneur": "Talon.", "Pilier droit": "Pilier d."}.get(libelle, libelle)

static func _phrase_regle(premiere: Dictionary, slot: int) -> String:
	var cible := int(premiere.cible)
	var formes := int(premiere.formes)
	if formes < cible: return "Loi 3 · il faut %d joueurs formés en première ligne, tu en as %d" % [cible, formes]
	var poste_courant := {}
	for poste: Dictionary in premiere.postes:
		if int(poste.titulaire) == slot or int(poste.remplacant) == slot: poste_courant = poste
	if slot < 0: return "Loi 3 · %d formés requis · %d sur la feuille" % [cible, formes]
	return "Loi 3 · %d formés requis · le n° %d reste %s formé" % [cible, slot + 1, str(poste_courant.get("libelle", "première ligne")).to_lower()]

## Encart « Première ligne formée » (emprunt de la variante 3) : la règle en une phrase, puis pilier gauche, talonneur,
## pilier droit avec le titulaire, le remplaçant désigné et le nombre de formés parmi eux.
static func encart(app: Control, bloc: Control, zone: Rect2, slot: int, premiere: Dictionary, choisir: Callable) -> void:
	var cadre := D.rect(bloc, zone, Charte.PANNEAU, Charte.RAYON_CARTE)
	cadre.name = "TacticsFrontRowRule"
	cadre.mouse_filter = Control.MOUSE_FILTER_PASS
	var cible := int(premiere.cible)
	var formes := int(premiere.formes)
	var reduit := P.reduced_bench_number(app.model)
	# Hauteur de la règle mesurée (police plancher comprise, 1280 × 720) : deux lignes ne touchent jamais le titre.
	var lignes_regle := 1 if Kit.largeur(_phrase_regle(premiere, slot), 17) <= zone.size.x - 30 else 2
	var hauteur_ligne := Charte.texte_moyen().get_height(maxi(C.plancher, C.px(17))) / C.density
	var h_regle := maxf(64.0, 16.0 + lignes_regle * hauteur_ligne)
	var regle := D.rect(cadre, Rect2(0, 0, zone.size.x, h_regle), Charte.PANNEAU_2, Charte.RAYON_PETIT)
	D.rect(regle, Rect2(0, 0, 4, h_regle), Charte.IVOIRE_2, 0)
	var texte := Kit.texte(regle, 16, 26, _phrase_regle(premiere, slot), Charte.IVOIRE, zone.size.x - 30, 17)
	texte.name = "TacticsFrontRowSentence"
	texte.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texte.max_lines_visible = 2
	texte.size.y = C.px(h_regle - 16.0)
	texte.position.y = C.px(8)
	var y := h_regle + 32.0
	Kit.titre(cadre, 0, y, "Première ligne formée · %d/%d" % [mini(formes, cible), cible], 22, zone.size.x * .6).name = "TacticsFrontRowTitle"
	Kit.etiquette(cadre, zone.size.x, y - 2, "Loi 3 · feuille à 23" if reduit == 0 else "Loi 3 · feuille à 22 : cinq formés", 320, true)
	D.line(cadre, Vector2(0, y + 10), Vector2(zone.size.x, y + 10), Charte.FILET)
	# Colonnes mesurées sur leur contenu (police plancher comprise) : à 1280 × 720, poste, numéro, nom, (i) et compte
	# ne se chevauchent jamais ; un nom trop long pour sa colonne finit par « … ». Les proportions d'origine restent
	# quand tout tient (grands écrans).
	var w_poste := 0.0
	for poste: Dictionary in premiere.postes: w_poste = maxf(w_poste, Kit.largeur(_poste_court(str(poste.libelle)), 16))
	var w_compte := Kit.largeur("2 ✓", 18) + 2.0
	# (i) de la carte joueur : icône posée juste après le nom (lier_info), plus 2 unités.
	var w_info := maxf(14.0, C.px(18)) / C.density + 2.0
	var x_titulaire := 8.0 + w_poste + 10.0 if C.dense() else maxf(roundf(zone.size.x * .233), 8.0 + w_poste + 6.0)
	var disponible := zone.size.x - 8.0 - w_compte - x_titulaire
	# Place demandée par chaque colonne (numéro, nom, (i)) d'après les noms affichés : la colonne des titulaires peut
	# prendre plus que la moitié quand ses noms sont plus longs.
	var besoins := [0.0, 0.0]
	for poste: Dictionary in premiere.postes:
		for j in 2:
			var place: int = int(poste.titulaire) if j == 0 else int(poste.remplacant)
			var occupant := Selection.occupant(app.model, place)
			var texte_nom := _nom_encart(str(occupant.get("name", ""))) if not occupant.is_empty() else "place vide"
			besoins[j] = maxf(besoins[j], Kit.largeur(_numero_encart(place), 18) + 6.0 + Kit.largeur(texte_nom, 18) + 4.0 + w_info + 4.0)
	var w_titulaire := disponible / 2.0
	if besoins[0] + besoins[1] <= disponible: w_titulaire = besoins[0] + (disponible - besoins[0] - besoins[1]) / 2.0
	var x_remplacant := x_titulaire + w_titulaire
	if x_remplacant < roundf(zone.size.x * .556) and roundf(zone.size.x * .556) + besoins[1] <= x_titulaire + disponible: x_remplacant = roundf(zone.size.x * .556)
	var largeurs := [x_remplacant - x_titulaire, x_titulaire + disponible - x_remplacant]
	var xs := [8.0, x_titulaire, x_remplacant, zone.size.x - 8]
	for i in 4:
		Kit.etiquette(cadre, xs[i], y + 36, ["Poste", "Titulaire", "Remplaçant", "Formés"][i], 200, i == 3)
	for i: int in (premiere.postes as Array).size():
		var poste: Dictionary = premiere.postes[i]
		var haut: float = y + 46 + i * LIGNE
		if i % 2 == 1: D.rect(cadre, Rect2(0, haut, zone.size.x, LIGNE), load("res://ui/survol_ligne.gd").RAYURE, Charte.RAYON_PETIT)
		if int(poste.titulaire) == slot or int(poste.remplacant) == slot:
			Kit.marqueur(cadre, Rect2(1, haut + 5, 4, LIGNE - 10))
		Kit.texte(cadre, xs[0], haut + 23, _poste_court(str(poste.libelle)), Charte.IVOIRE_2, xs[1] - xs[0] - 10, 16)
		for j in 2:
			var place: int = int(poste.titulaire) if j == 0 else int(poste.remplacant)
			var person := Selection.occupant(app.model, place)
			# Le numéro montre les candidats de la place ; le nom ouvre la fiche (survol = mini-fiche).
			var numero := Kit.lien(cadre, Rect2(xs[j + 1] - 6, haut, 0, LIGNE), _numero_encart(place), func(): choisir.call(place), "TacticsFrontRowSlot%02d" % (place + 1), 18)
			numero.accessibility_name = "Voir les candidats du n° %d" % (place + 1)
			var x_nom: float = xs[j + 1] - 6 + numero.size.x / C.density
			var reste: float = xs[j + 1] + float(largeurs[j]) - 4.0 - x_nom
			if person.is_empty():
				Kit.texte(cadre, x_nom, haut + 23, "place vide", Charte.IVOIRE_2, reste)
			else:
				var court := _nom_encart(str(person.get("name", "")))
				var nom := Kit.nom(app, cadre, Rect2(x_nom, haut + 3, minf(Kit.largeur(court, 18) + 4, reste - w_info), LIGNE - 6), court, str(person.get("id", "")), "TacticsFrontRowName%02d" % (place + 1), Charte.IVOIRE, 18)
				nom.clip_text = true
				nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var ok := int(poste.formes) >= 2
		var marque := Kit.texte(cadre, xs[3], haut + 23, "%d %s" % [int(poste.formes), "✓" if ok else "!"], Charte.IVOIRE if ok else Charte.D, 90, 18, HORIZONTAL_ALIGNMENT_RIGHT)
		marque.add_theme_font_override("font", Kit.texte_gras())
		marque.name = "TacticsFrontRowCount%d" % int(poste.poste)

## Petite fenêtre : un lien plus haut que la ligne (corps au plancher) se centre sur elle au lieu de dépasser par le bas.
static func _centrer(lien: Button) -> void:
	var h := lien.get_combined_minimum_size().y
	var ligne := LIGNE * C.density
	if h > ligne: lien.position.y = (ligne - h) / 2.0
