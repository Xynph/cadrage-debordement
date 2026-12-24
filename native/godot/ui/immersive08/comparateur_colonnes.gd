extends RefCounted
## Colonnes du Comparateur (maquette A choisie par Léo le 07/12/2026) : un joueur de chaque côté de la toile, en deux
## blocs « Sur le terrain » (Niveau, Potentiel, Au poste en lettres du staff, 5 derniers matchs, Notre jeu, Condition,
## Santé) et « Pour le club » (Salaire, Indemnité, Fin de contrat, Formation), puis deux actions vers les vrais écrans :
## Fiche / Prolonger pour un joueur à soi, Approcher / Suivre pour une piste.
## Lecture seule : tout vient du modèle projeté (squad, market, clubLife.matchNotes, clubLife.jiff, style_lecture.gd).
## Donnée absente (condition ou santé d'une piste, indemnité d'un joueur à soi) : « — » ; lettre que le staff ne peut pas
## estimer : « — » (jamais « ? »). Ligne Formation retirée quand le quota (JIFF/EQP) ne s'applique pas au club.
## ▲ seulement sur Niveau, Potentiel et Au poste (lettres montrées) ; jamais sur l'argent, l'âge ou l'échéance.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const Commune = preload("res://ui/immersive08/fiche_commune.gd")
const Notation = preload("res://ui/notation_staff.gd")
const NotesMatch = preload("res://ui/notes_match.gd")
const Listes = preload("res://ui/immersive08/listes_joueurs.gd")
const Style = preload("res://ui/style_lecture.gd")
const Radar = preload("res://ui/immersive08/comparateur_radar.gd")
const Base = preload("res://ui/immersive08/recruitment_comparison.gd")
const Ferme = preload("res://ui/ferme.gd")
## Rapport du recruteur chargé à l'usage (load) : le précharger ferait une boucle de préchargement avec cet écran.

const LARGEUR := 600.0
const ENTETE := 44.0
const LIGNE := 70.0
const PIED := 84.0
const MARGE := 24.0
const SANTE := {"apte": "Apte", "blesse": "Blessé", "suspendu": "Suspendu", "selection": "En sélection", "reprise": "En reprise"}

## Formation d'un joueur au regard du quota du championnat : {label, ok} ; {} si inconnue (quota absent, joueur hors liste).
static func formation(app: Control, joueur: Dictionary) -> Dictionary:
	if joueur.is_empty(): return {}
	if bool(joueur.get("__own", false)):
		var quota: Variant = (app.model.get("clubLife", {}) as Dictionary).get("jiff") if app.model.get("clubLife") is Dictionary else null
		if not quota is Dictionary or not bool(quota.get("available", false)) or not bool(quota.get("applies", false)): return {}
		for ligne: Variant in (quota.get("squad", []) if quota.get("squad") is Array else []):
			if ligne is Dictionary and str(ligne.get("id", "")) == str(joueur.get("id", "")):
				return {"label": str(quota.get("label", "JIFF")), "ok": bool(ligne.get("qualified", ligne.get("jiff", false)))}
		return {}
	var badge: Variant = joueur.get("quota")
	if badge is Dictionary and badge.has("ok"): return {"label": str(badge.get("label", "JIFF")), "ok": bool(badge.ok)}
	return {}

## Cinq derniers matchs notés : notes de mon club (clubLife.matchNotes), sinon forme récente projetée sur la piste.
static func forme(app: Control, joueur: Dictionary) -> Dictionary:
	if bool(joueur.get("__own", false)): return NotesMatch.joueur(app.model, str(joueur.get("id", "")))
	return joueur.get("formeRecente") if joueur.get("formeRecente") is Dictionary else {}

## Poste principal (maillot 1-15) d'un joueur, 0 si inconnu.
static func _poste(joueur: Dictionary) -> int:
	var postes: Variant = joueur.get("primaryPositions")
	var maillot: Variant = (postes as Array)[0] if postes is Array and not (postes as Array).is_empty() else joueur.get("primaryPosition")
	if Base.numeric(maillot) and int(maillot) >= 1 and int(maillot) <= 15: return int(maillot)
	return int(load("res://ui/immersive08/rapport_recruteur.gd")._poste(joueur))

## Signe « Notre jeu » dans le style du plan actuel (▲▲ ▲ = ▼, « — » sans lecture).
static func notre_jeu(app: Control, joueur: Dictionary) -> String:
	if joueur.is_empty(): return "—"
	var numero := _poste(joueur)
	var plan := Style.plan(app.model)
	if bool(joueur.get("__own", false)): return Style.signe(Style.lecture(app.model, joueur, plan, numero, true))
	return str(Style.recrue(app.model, joueur, plan, numero).signe)

## Pose les deux colonnes (`joueurs` : 0 à gauche, 1 à droite ; un joueur vide = colonne absente).
static func construire(app: Control, page: Control, joueurs: Array, xs: Array, y0: float, hauteur: float) -> void:
	var avec_formation := false
	for j: Dictionary in joueurs:
		if not formation(app, j).is_empty(): avec_formation = true
	for k in mini(2, joueurs.size()):
		if (joueurs[k] as Dictionary).is_empty(): continue
		_colonne(app, page, joueurs, k, Rect2(float(xs[k]), y0, LARGEUR, hauteur), avec_formation)

static func _colonne(app: Control, page: Control, joueurs: Array, k: int, zone: Rect2, avec_formation: bool) -> void:
	var joueur: Dictionary = joueurs[k]
	var autre: Dictionary = joueurs[1 - k] if joueurs.size() > 1 else {}
	var couleur: Color = Radar.COULEURS[k]
	var panneau := Panel.new()
	panneau.name = "RadarSynthese" + str(k)
	panneau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panneau.add_theme_stylebox_override("panel", Charte.style_panneau(Charte.NOIR_PANNEAU, Charte.RAYON_PANNEAU))
	page.add_child(panneau)
	# Hauteur au contenu : 2 en-têtes, 7 + 3 lignes (+ Formation), le pied des actions.
	var hauteur := minf(zone.size.y, 2.0 * ENTETE + (11.0 if avec_formation else 10.0) * LIGNE + PIED)
	D.place(panneau, Rect2(zone.position, Vector2(zone.size.x, hauteur)))
	var propre := bool(joueur.get("__own", false))
	var y := 0.0
	y = _entete(panneau, y, "Sur le terrain", couleur, "ComparateurBloc%dTerrain" % k)
	# Lettres du staff : ▲ comparé sur les lettres MONTRÉES (aucun chiffre, aucune fuite de la valeur cachée).
	var l_niv := Notation.lettre_champ(joueur, "rating", propre, app.model)
	var l_pot := Notation.lettre_champ(joueur, "potential", propre, app.model)
	var l_poste: Dictionary = Radar.lettre_poste(app, joueur)
	var a_niv := Notation.lettre_champ(autre, "rating", bool(autre.get("__own", false)), app.model) if not autre.is_empty() else {}
	var a_pot := Notation.lettre_champ(autre, "potential", bool(autre.get("__own", false)), app.model) if not autre.is_empty() else {}
	var a_poste: Dictionary = Radar.lettre_poste(app, autre) if not autre.is_empty() else {}
	for triple: Array in [["Niveau", l_niv, a_niv], ["Potentiel", l_pot, a_pot], ["Au poste", l_poste, a_poste]]:
		_ligne(panneau, y, str(triple[0]))
		_lettre(panneau, k, y, str(triple[0]), triple[1], triple[2])
		y += LIGNE
	# 5 derniers matchs (même dessin que les listes : survol = adversaire, clic = petite fenêtre du match).
	_ligne(panneau, y, "5 derniers matchs")
	var cote := 34.0
	var largeur_forme := cote * 5.0 + 6.0 * 4.0
	Listes.dessiner_forme(page, panneau, Rect2(LARGEUR - MARGE - largeur_forme, y + (LIGNE - 38.0) / 2.0, largeur_forme, 38), forme(app, joueur), str(joueur.get("name", "")), cote).name = "ComparateurForme%d" % k
	y += LIGNE
	var style := Style.style(Style.plan(app.model))
	_ligne(panneau, y, "Notre jeu · " + str(style.nom))
	var signe := notre_jeu(app, joueur)
	var teinte: Color = {"▲▲": Color("2ee676"), "▲": Color("9be0ad"), "▼": Color("ff6b66")}.get(signe, Charte.IVOIRE_2)
	_valeur(panneau, y, signe, teinte, "ComparateurJeu%d" % k, 30)
	y += LIGNE
	_ligne(panneau, y, "Condition")
	var condition: Variant = Commune.condition(joueur)
	if condition != null:
		var etiquette := Kit.condition(panneau, LARGEUR - MARGE - 200, y + LIGNE / 2.0 + 8, condition, 120, 80)
		etiquette.name = "ComparateurCondition%d" % k
	else: _valeur(panneau, y, "—", Charte.IVOIRE_3, "ComparateurCondition%d" % k)
	y += LIGNE
	_ligne(panneau, y, "Santé")
	if propre:
		var dispo := Commune.disponibilite(app, joueur, "squad")
		var mot := str(SANTE.get(str(dispo.etat), dispo.texte))
		var w := Pieces.largeur_pastille(mot)
		Pieces.pastille(panneau, LARGEUR - MARGE - w, y + (LIGNE - 34.0) / 2.0, mot, "", "ComparateurSante%d" % k, str(dispo.texte), dispo.couleur)
	else: _valeur(panneau, y, "—", Charte.IVOIRE_3, "ComparateurSante%d" % k)
	y += LIGNE
	y = _entete(panneau, y, "Pour le club", couleur, "ComparateurBloc%dClub" % k)
	_ligne(panneau, y, "Salaire " + G.salary_period(true))
	_valeur(panneau, y, G.salary_amount(joueur.get("salary")), Charte.IVOIRE, "ComparateurSalaire%d" % k)
	y += LIGNE
	_ligne(panneau, y, "Indemnité")
	# Joueur d'un autre club qu'on ne libère que par sa clause : c'est elle, comme sur le marché entre clubs.
	var indemnite: Variant = null if propre else joueur.get("clause") if bool(joueur.get("clauseRequise", false)) else joueur.get("fee", joueur.get("price"))
	var connue := Base.numeric(indemnite)
	_valeur(panneau, y, G.euros(indemnite) if connue else "—", Charte.IVOIRE if connue else Charte.IVOIRE_3, "ComparateurIndemnite%d" % k)
	y += LIGNE
	_ligne(panneau, y, "Fin de contrat")
	_valeur(panneau, y, G.contract_year(joueur.get("contractEnd")), Charte.IVOIRE, "ComparateurContrat%d" % k)
	y += LIGNE
	if avec_formation:
		_ligne(panneau, y, "Formation")
		var f := formation(app, joueur)
		if f.is_empty(): _valeur(panneau, y, "—", Charte.IVOIRE_3, "ComparateurFormation%d" % k)
		else:
			var mot := str(f.label) if bool(f.ok) else "Non " + str(f.label)
			var w := Pieces.largeur_pastille(mot)
			Pieces.pastille(panneau, LARGEUR - MARGE - w, y + (LIGNE - 34.0) / 2.0, mot, "", "ComparateurFormation%d" % k, "", Pieces.VERT if bool(f.ok) else Charte.IVOIRE_2)
		y += LIGNE
	D.line(panneau, Vector2(0, y), Vector2(LARGEUR, y), Charte.FILET)
	_actions(app, panneau, joueur, k, hauteur - PIED + (PIED - 46.0) / 2.0)

static func _entete(panneau: Control, y: float, titre: String, couleur: Color, nom: String) -> float:
	var bande := D.rect(panneau, Rect2(0, y, LARGEUR, ENTETE), Charte.BANDEAU_ENTETE, 0)
	bande.name = nom
	if y <= 0.0:
		var style := bande.get_theme_stylebox("panel") as StyleBoxFlat
		if style != null:
			style.corner_radius_top_left = C.px(Charte.RAYON_PANNEAU)
			style.corner_radius_top_right = C.px(Charte.RAYON_PANNEAU)
	var t := D.text(bande, MARGE, ENTETE / 2.0 + 7, titre.to_upper(), 17, couleur, 800, LARGEUR - 2 * MARGE)
	t.add_theme_font_override("font", Charte.TITRE_GRAS)
	return y + ENTETE

static func _ligne(panneau: Control, y: float, libelle: String) -> void:
	if y > ENTETE + 1.0: D.line(panneau, Vector2(0, y), Vector2(LARGEUR, y), Charte.FILET)
	D.text(panneau, MARGE, y + LIGNE / 2.0 + 8, libelle, 20, Charte.IVOIRE_2, 500, 330, HORIZONTAL_ALIGNMENT_LEFT, true)

static func _valeur(panneau: Control, y: float, texte: String, couleur: Color, nom: String, taille: int = 26) -> Label:
	var v := D.text(panneau, LARGEUR - MARGE, y + LIGNE / 2.0 + 10, texte, taille, couleur, 800, 250, HORIZONTAL_ALIGNMENT_RIGHT)
	v.add_theme_font_override("font", C.EXTRA_BOLD)
	v.name = nom
	return v

## Lettre du staff en pastille ronde, ▲ à sa gauche si elle dépasse celle de l'autre joueur ; « — » si le staff ne peut
## pas l'estimer. Noms gardés des anciennes colonnes de synthèse (RadarSynthese<k>_<Champ>, …Lettre).
static func _lettre(panneau: Control, k: int, y: float, champ: String, lettre: Dictionary, autre: Dictionary) -> void:
	var cle := champ.replace(" ", "")
	var ra := Notation.rang_lettre(lettre)
	var rb := Notation.rang_lettre(autre) if not autre.is_empty() else -1.0
	var mieux := ra >= 0.0 and rb >= 0.0 and ra > rb
	var taille := 40.0
	var w := Notation.largeur_note(lettre, taille) if ra >= 0.0 else 40.0
	var valeur := D.text(panneau, LARGEUR - MARGE - w - 12, y + LIGNE / 2.0 + 10, "▲" if mieux else "", 26, Charte.GAIN, 800, 40, HORIZONTAL_ALIGNMENT_RIGHT)
	valeur.name = "RadarSynthese%d_%s" % [k, cle]
	valeur.add_theme_font_override("font", C.EXTRA_BOLD)
	if ra >= 0.0:
		Notation.pastille_note(panneau, LARGEUR - MARGE - w, y + LIGNE / 2.0, lettre, taille, "RadarSynthese%d_%sLettre" % [k, cle])
	else:
		var tiret := D.text(panneau, LARGEUR - MARGE, y + LIGNE / 2.0 + 10, "—", 26, Charte.IVOIRE_3, 800, 60, HORIZONTAL_ALIGNMENT_RIGHT)
		tiret.name = "RadarSynthese%d_%sLettre" % [k, cle]
		tiret.set_meta("lettre", Notation.texte_note(lettre))
	if champ == "Au poste":
		# Emplacement réservé au futur mot de familiarité au poste (système en préparation) : vide pour l'instant.
		D.text(panneau, 200, y + LIGNE / 2.0 + 8, "", 19, Charte.IVOIRE_2, 600, 160).name = "RadarFamiliarite%d" % k

## Actions vers les vrais écrans : Fiche et Prolonger (joueur à soi), Approcher et Suivre (piste).
static func _actions(app: Control, panneau: Control, joueur: Dictionary, k: int, y: float) -> void:
	var id := str(joueur.get("id", ""))
	var propre := bool(joueur.get("__own", false))
	# Chaque bouton : [libellé, nom, action, fermé (raison de jeu), aplat, clé du motif (ui/ferme.gd), phrase du moteur].
	var en_match: bool = not app._live().is_empty()
	var boutons: Array = []
	if propre:
		var original := _original(app, "squad", id)
		boutons.append(["Fiche", "ComparateurFiche%d" % k, func(): app.navigation_controller.open_entity({"kind": "player", "id": id}), false, false])
		# Même règle que la fiche joueur : prolongation fermée par le moteur = bouton grisé, motif en infobulle.
		var renewal: Dictionary = original.get("renewal", {}) if original.get("renewal") is Dictionary else {}
		if not original.get("pretEntrant") is Dictionary: boutons.append(["Prolonger", "ComparateurProlonger%d" % k, func(): app.SquadViews.contract(app, original, false), en_match or not renewal.get("available", false), false, load("res://ui/immersive08/fiche_temps_jeu.gd").motif_prolongation(app, original), str(renewal.get("reason", ""))])
	elif bool(joueur.get("__interclub", false)):
		# Joueur sous contrat ailleurs : mêmes règles et même liste de suivis que le marché entre clubs.
		var Marche: Script = load("res://ui/immersive08/marche_entre_clubs.gd")
		var T: Script = load("res://ui/immersive08/transfert_kit.gd")
		var candidat: Dictionary = Marche.candidat(app, id)
		var possible: bool = Marche.offre_possible(app, candidat)
		boutons.append(["→ Approcher", "ComparateurApprocher%d" % k, func(): T.approcher(app, id, T.origine(app)), en_match or not possible, true, "match" if en_match else Marche._motif_offre(candidat)])
		var suivi: bool = id in Marche.suivis(app)
		boutons.append(["★ Suivi" if suivi else "☆ Suivre", "ComparateurSuivre%d" % k, func(): T.envoyer(app, "interclub_follow", {"playerId": id, "follow": not suivi}), en_match, false, "match"])
	else:
		var original := _original(app, "market", id)
		var T: Script = load("res://ui/immersive08/transfert_kit.gd")
		var rompue: bool = T.rompue_libre(app, id)
		var consultation: bool = rompue or str((original.get("negotiation", {}) as Dictionary).get("status", "") if original.get("negotiation") is Dictionary else "") == "withdrawn"
		boutons.append(["→ Consulter" if consultation else "→ Approcher", "ComparateurApprocher%d" % k, func(): T.approcher(app, id, T.origine(app)), en_match or (not bool(original.get("available", false)) and not consultation), true, "match" if en_match else load("res://ui/immersive08/marche_entre_clubs.gd")._motif_offre(original)])
		var contexte: Variant = (app.model.get("clubLife", {}) as Dictionary).get("managerCareer", {}).get("context") if app.model.get("clubLife") is Dictionary else null
		var suivi: bool = id in app.management_ui.get("shortlist", [])
		var peut_suivre: bool = not en_match and str(app.model.get("meta", {}).get("phase", "")) != "ended" and contexte is Dictionary
		boutons.append(["★ Suivi" if suivi else "☆ Suivre", "ComparateurSuivre%d" % k, func(): app._command("manager_recruitment_watch", {"context": (contexte as Dictionary).duplicate(true), "playerId": id}), not peut_suivre, false, Ferme.periode(app) if Ferme.periode(app) != "ferme" else "indisponible"])
	var largeurs: Array = []
	var total := 0.0
	for b: Array in boutons:
		var w := maxf(150.0, Kit.largeur(str(b[0]).to_upper(), 21) + 56.0)
		largeurs.append(w)
		total += w
	total += 14.0 * (boutons.size() - 1)
	var x := (LARGEUR - total) / 2.0
	for i in boutons.size():
		var b: Array = boutons[i]
		var bouton := Kit.bouton_ivoire(panneau, Rect2(x, y, largeurs[i], 46), str(b[0]), b[2], str(b[1]))
		bouton.set_meta("player_id", id)
		if bool(b[4]): _plein(bouton, Radar.COULEURS[1])
		Ferme.si(bouton, bool(b[3]), str(b[5]) if b.size() > 5 else "ferme", str(b[6]) if b.size() > 6 else "")
		Ferme.occupe(bouton, app.waiting)
		# Motif du moteur gardé en bulle : tests/godot-comparateur-joueurs.gd le lit sur « Prolonger ».
		if b.size() > 6: bouton.tooltip_text = str(b[6])
		x += float(largeurs[i]) + 14.0

## Action principale de la piste en aplat orange (seul aplat de l'écran, comme « Approcher le joueur » du Recrutement).
static func _plein(bouton: Button, couleur: Color) -> void:
	for etat: String in ["normal", "hover", "pressed", "hover_pressed"]:
		var fond := (bouton.get_theme_stylebox("normal") as StyleBox).duplicate() as StyleBox
		if fond is StyleBoxFlat:
			(fond as StyleBoxFlat).bg_color = couleur.lightened(.12) if etat.begins_with("hover") else couleur
			(fond as StyleBoxFlat).border_color = couleur
		bouton.add_theme_stylebox_override(etat, fond)
	for nom: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		bouton.add_theme_color_override(nom, Charte.ENCRE)

static func _original(app: Control, source: String, id: String) -> Dictionary:
	for p: Variant in app.model.get(source, []):
		if p is Dictionary and str(p.get("id", "")) == id: return p
	return {}
