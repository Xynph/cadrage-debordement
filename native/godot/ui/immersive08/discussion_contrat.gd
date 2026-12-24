extends RefCounted
## Discussion d'un contrat « sujet par sujet » (image B choisie par Léo le 07/12/2026) : briques de dessin réutilisables par
## la recrue (transfert_contrat.gd) et, ensuite, la prolongation. Fond sombre ; aucune donnée lue ici : chaque brique reçoit
## ce qu'elle affiche.
## - `entete` : le joueur (visage, nom = fiche, poste, âge, niveau et potentiel en lettres, libre ou son club) et son agent
##   (visage et humeur, nom = fiche, agence, relation, caractère, réaction en trois mots) ;
## - `sujets` : rangée des sujets (un clic choisit le sujet) et propositions n / max ;
## - `fil` : répliques en bulles (les nôtres à droite, l'agent ou un club à gauche), les plus récentes qui tiennent, puis la
##   réplique de l'agent sur le sujet choisi (ce que le jeu sait de sa demande), rien quand il n'y a rien ;
## - `carte` : carte d'un sujet dans la barre « Ta réplique » ; `choix` : bouton de choix (durée, rôle, raccourci) ;
## - `recap` : récapitulatif du contrat (une ligne par sujet, un clic choisit le sujet) ; `envoyer` : bouton doré.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const T = preload("res://ui/immersive08/transfert_kit.gd")
const G = preload("res://ui/game_skin.gd")
const Salary = preload("res://ui/salary_display.gd")
const Agent = preload("res://ui/agent_joueur.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Ferme = preload("res://ui/ferme.gd")

## Couleurs du fond sombre (panneau « Ton offre » de agent-offre A, image B) : à ajuster ici seulement.
const COULEURS := {
	"fond": Color("0b1517"), "fond_2": Color("101d20"), "trait": Color(0.949, 0.925, 0.863, 0.12), "survol": Color(0.949, 0.925, 0.863, 0.06),
	"texte": Color("f2ecdc"), "texte_2": Color("abb7b1"), "texte_3": Color(0.949, 0.925, 0.863, 0.6), "encre": Color("0b1517"),
	"surtitre": Color("d7aa5a"), "salaire": Color("5fd07e"), "duree": Color("5cb0f0"), "role": Color("b08cff"),
	"prime": Color("4fd0c8"), "clause": Color("f39a45"), "indemnite": Color("e8bd4f"), "demande": Color("e8bd4f"),
	"conseil": Color("f39a45"), "envoyer": Color("d7aa5a"), "brouillon": Color("5cb0f0"), "reponse": Color("f39a45"),
	"ferme": Color("ef5a50"), "accord": Color("5fd07e"), "bon": Color("5fd07e"), "incertain": Color("e8bd4f"), "mal": Color("ef5a50"),
	"nous": Color("4fd0c8"), "agent_bulle": Color("17262a")}

# --- Pièces de base -------------------------------------------------------------------------------------------------------

## Panneau sombre de la discussion (ou du récapitulatif).
static func panneau(parent: Control, zone: Rect2, id: String) -> Panel:
	var fond := D.rect(parent, zone, COULEURS.fond, Charte.RAYON_PANNEAU, COULEURS.trait)
	fond.name = id
	return fond

## Pièce cliquable qui ouvre une petite fenêtre visuelle de tuiles (offre_visuelle.gd) ; `tuiles` : [valeur, libellé, couleur, icône].
static func lien_fenetre(cadre: Control, parent: Control, zone: Rect2, id: String, titre: String, tuiles: Array, couleur: Color) -> void:
	var porteur := Control.new()
	porteur.name = id + "Zone"
	parent.add_child(porteur)
	D.place(porteur, zone)
	Pieces.rendre_cliquable(porteur, zone.size, func(): load("res://ui/offre_visuelle.gd")._fenetre(cadre, id + "Fenetre", titre, tuiles, couleur), id + "Lien", titre, "", Charte.RAYON_CARTE)

## Étiquette pleine (statut de l'offre) alignée à droite sur `x_droit`. Renvoie sa largeur.
## Corps de texte en unités, jamais sous 13 px réels (1280 × 720 : densité 0,5).
static func corps(taille: float) -> int:
	return ceili(maxf(taille, 13.0 / C.density))

static func etiquette(parent: Control, x_droit: float, y: float, mot: String, couleur: Color, id: String) -> float:
	var l := Kit.largeur(mot.to_upper(), corps(17)) + 30.0
	var fond := D.rect(parent, Rect2(x_droit - l, y, l, 34), couleur, Charte.RAYON_PILULE)
	fond.name = id
	D.text(fond, l / 2.0, 24, mot.to_upper(), corps(17), COULEURS.encre, 800, l - 12, HORIZONTAL_ALIGNMENT_CENTER).name = id + "Texte"
	return l

## Bouton de choix (durée, rôle, sujet, raccourci) : plein de sa couleur quand il est choisi, contour sinon. Le bouton
## s'appelle `id + "Lien"` ; le panneau `id` porte la meta « choisi ». Inactif : grisé, raison en bulle.
static func choix(parent: Control, zone: Rect2, mot: String, couleur: Color, choisi: bool, id: String, action: Callable, actif: bool = true, bulle: String = "", icone: String = "", taille: int = 20) -> Panel:
	var fond := D.rect(parent, zone, couleur if choisi else Color.TRANSPARENT, Charte.RAYON_CARTE, Color.TRANSPARENT if choisi else (Color(couleur, .55) if actif else Color(COULEURS.trait, .06)))
	fond.name = id
	fond.set_meta("choisi", choisi)
	taille = corps(taille)
	var teinte: Color = COULEURS.encre if choisi else (couleur if actif else COULEURS.texte_3)
	var l := Kit.largeur(mot, taille) + (28.0 if not icone.is_empty() else 0.0)
	var gauche := maxf(8.0, (zone.size.x - l) / 2.0)
	if not icone.is_empty():
		var ico := C.icon(icone, 18, teinte)
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fond.add_child(ico)
		D.place(ico, Rect2(gauche, zone.size.y / 2.0 - 9, 18, 18))
		gauche += 26.0
	D.text(fond, gauche, zone.size.y / 2.0 + taille * .38, mot, taille, teinte, 700, zone.size.x - gauche - 6).name = id + "Texte"
	if not actif:
		fond.modulate = Color(1, 1, 1, .6)
		fond.tooltip_text = bulle
		fond.mouse_filter = Control.MOUSE_FILTER_STOP
	if actif and action.is_valid(): Pieces.rendre_cliquable(fond, zone.size, action, id + "Lien", mot, bulle, Charte.RAYON_CARTE)
	return fond

# --- En-tête : le joueur et son agent -------------------------------------------------------------------------------------

## `joueur` : {nom, poste, age} ; `club` : {libre: bool, id, nom} ; `agent` : {fiche (annuaire ou {}), visage (fiche du
## portrait), nom, agence, reaction, relation: [mot, couleur] ou [], caractere: mot ou ""}. Nœuds : `Transfert_commun_joueur`
## (et `_nom`, `_niveau`, `_potentiel`, `_libre` / `_club`), `Transfert_contrat_agent` (et `_visage`, `_humeur`, `_nom`,
## `_agence`), `TransfertContratRelationAgent`, `TransfertContratCaractere`, `Transfert_contrat_reaction_*` (meta allumee).
static func entete(app: Control, cadre: Control, parent: Control, W: float, joueur: Dictionary, player_id: String, club: Dictionary, agent: Dictionary) -> void:
	var bloc := D.rect(parent, Rect2(0, 0, 740, 150), Color.TRANSPARENT, 0)
	bloc.name = "Transfert_commun_joueur"
	T.visage(app, bloc, Rect2(28, 26, 96, 96), player_id, joueur)
	var nom_joueur := Kit.casse(str(joueur.get("nom", joueur.get("name", "—"))))
	var largeur_nom := minf(Charte.TITRE_FICHE.get_string_size(nom_joueur, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(38))).x / C.density + 12.0, 480.0)
	T.nom(app, bloc, Rect2(144, 24, largeur_nom, 52), nom_joueur, player_id, "Transfert_commun_nom", 38, COULEURS.texte, Charte.TITRE_FICHE)
	var p := T.personne(app, player_id)
	var notre := T.notre_joueur(app, player_id)
	if not p.is_empty() and not notre and p.get("clubId") != null: load("res://ui/prospect_profile.gd").demander_qualites(app, p)
	var x := 146.0
	var base := 106.0
	for mot_l: String in [str(joueur.get("poste", joueur.get("pos", "—"))), "%s ans" % G.n(joueur.get("age", "—"))]:
		T.texte(bloc, x, base, mot_l, COULEURS.texte_2, 19, 0, HORIZONTAL_ALIGNMENT_LEFT, 700)
		x += Kit.largeur(mot_l, 19) + 22.0
	T.texte(bloc, x, base, "Niv.", COULEURS.texte_2, 19, 0, HORIZONTAL_ALIGNMENT_LEFT, 700)
	x += Kit.largeur("Niv.", 19) + 8.0
	if p.is_empty(): T.texte(bloc, x, base, "?", COULEURS.texte_3, 21, 40, HORIZONTAL_ALIGNMENT_LEFT, 700)
	else: Notation.pastille_note(bloc, x, base - 8, Notation.lettre_niveau(app.model, p, notre), 32, "Transfert_commun_niveau")
	x += 48.0
	T.texte(bloc, x, base, "Pot.", COULEURS.texte_2, 19, 0, HORIZONTAL_ALIGNMENT_LEFT, 700)
	x += Kit.largeur("Pot.", 19) + 8.0
	if p.is_empty(): T.texte(bloc, x, base, "?", COULEURS.texte_3, 21, 40, HORIZONTAL_ALIGNMENT_LEFT, 700)
	else: Notation.pastille(bloc, x, base - 8, int(Notation.resume(app.model, p, notre).potentiel), 32, "Transfert_commun_potentiel")
	x += 52.0
	if bool(club.get("libre", false)): T.pastille(bloc, x, base - 25, "Libre", Pieces.TURQUOISE, "people", "Transfert_commun_libre")
	else:
		# Nom qui dépasserait sous le portrait de l'agent : l'écusson et le nom entier passent sur leur propre ligne.
		var nom_club := str(club.get("nom", "—"))
		if x + 44.0 + Kit.largeur(nom_club, 19) + 14.0 <= 724.0: T.club(app, bloc, x, base - 26, club.get("id"), nom_club, 34, 19, "Transfert_commun_club")
		else: T.club(app, bloc, 146, base + (7 if C.dense() else 10), club.get("id"), nom_club, 30, 19, "Transfert_commun_club")
	# Marge pour la ligne poste · âge · Niv. · Pot. · club : en 1280 la police dense est plus large que la mesure.
	D.line(parent, Vector2(752, 26), Vector2(754, 124), COULEURS.trait)
	_agent(app, cadre, parent, Rect2(770, 10, W - 770 - 16, 132), agent, player_id)
	D.line(parent, Vector2(24, 150), Vector2(W - 24, 150), COULEURS.trait)

static func _agent(app: Control, cadre: Control, parent: Control, zone: Rect2, agent: Dictionary, player_id: String) -> void:
	var fond := D.rect(parent, zone, Color.TRANSPARENT, 0)
	fond.name = "Transfert_contrat_agent"
	var reaction := str(agent.get("reaction", ""))
	var couleur_reaction: Color = T.COULEUR_REACTION.get(reaction, Color.TRANSPARENT)
	var zone_visage := Rect2(8, 18, 92, 92)
	var visage := Agent.poser_portrait(fond, zone_visage, agent.get("visage", {}), "Transfert_contrat_agent_visage", couleur_reaction)
	visage.set_meta("reaction", reaction)
	if not reaction.is_empty():
		var rond := D.rect(fond, Rect2(zone_visage.end.x - 30, zone_visage.end.y - 30, 38, 38), couleur_reaction, Charte.RAYON_PILULE)
		rond.name = "Transfert_contrat_agent_humeur"
		var forme: String = T.FORME_REACTION.get(reaction, "")
		if forme.begins_with("glyphe:"):
			D.text(rond, 19, 29, forme.substr(7), 26, Charte.ENCRE, 800, 38, HORIZONTAL_ALIGNMENT_CENTER).mouse_filter = Control.MOUSE_FILTER_IGNORE
		else:
			var coche := C.icon("check", 20, Charte.ENCRE)
			rond.add_child(coche)
			D.place(coche, Rect2(9, 9, 20, 20))
	var ag: Dictionary = agent.get("fiche", {})
	var nom_agent := str(agent.get("nom", "Agent"))
	var largeur_nom := minf(Kit.largeur(nom_agent, 26) + 16.0, 360.0)
	if ag.is_empty():
		T.texte(fond, 120, 52, nom_agent, COULEURS.texte, 26, 360, HORIZONTAL_ALIGNMENT_LEFT, 700).name = "Transfert_contrat_agent_nom"
	else:
		var lien := Agent.lien_nom(app, cadre.get_parent() as Control, fond, Rect2(118, 18, largeur_nom, 44), ag, 26, "Transfert_contrat_agent_nom", COULEURS.texte, player_id)
		lien.accessibility_name = "Agent " + nom_agent + " · fiche"
		T.texte(fond, 120, 84, str(ag.get("agence", "")), COULEURS.texte_2, 17, 340, HORIZONTAL_ALIGNMENT_LEFT, 600).name = "Transfert_contrat_agent_agence"
	# Relation (mot du cran) et caractère découvert, sans chiffre (agent d'une piste du marché).
	var relation: Array = agent.get("relation", [])
	if not relation.is_empty():
		var Pastilles: Variant = load("res://ui/immersive08/pastilles_club.gd")
		var Discussion: Variant = load("res://ui/discussion_agent.gd")
		var xr := 120.0
		xr += float(Pastilles.poser(fond, Pastilles.pastille(str(relation[0]), relation[1], "heart", "Relation avec l’agent", 20, "TransfertContratRelationAgent"), xr, 96)) + 12.0
		Pastilles.poser(fond, Discussion.caractere(str(agent.get("caractere", "")), "TransfertContrat", 20), xr, 96)
	# Réaction de l'agent en trois mots (la courante allumée), alignée à droite.
	var x := zone.size.x - 8.0
	for cle: String in ["agace", "reserve", "satisfait"]:
		var mot: String = T.MOT_REACTION[cle]
		var l := Pieces.largeur_pastille(mot, "x")
		x -= l
		var allumee := cle == reaction
		T.pastille(fond, x, 24, mot, T.COULEUR_REACTION[cle] if allumee else COULEURS.texte_3, str(T.FORME_REACTION[cle]), "Transfert_contrat_reaction_" + cle)
		var pilule := fond.get_node("Transfert_contrat_reaction_" + cle) as Control
		pilule.set_meta("allumee", allumee)
		pilule.modulate = Color.WHITE if allumee else Color(1, 1, 1, .5)
		x -= 10.0
	T.legende(fond, x - 8, 48, "Agent", 120, HORIZONTAL_ALIGNMENT_RIGHT)
	lien_fenetre(cadre, fond, zone_visage, "Transfert_contrat_agent", "Agent · " + nom_agent, [
		[str(relation[0]) if not relation.is_empty() else "—", "Relation", Pieces.VIOLET, "heart"],
		[str(agent.get("caractere", "")) if not str(agent.get("caractere", "")).is_empty() else "?", "Caractère", Charte.IVOIRE, "people"],
		[str(T.MOT_REACTION.get(reaction, "—")), "Réaction", T.COULEUR_REACTION.get(reaction, Charte.IVOIRE_2), "mail"]], Pieces.VIOLET)

# --- Rangée des sujets ----------------------------------------------------------------------------------------------------

## `liste` : [{cle, mot, icone, couleur}] ; `appel(cle)` choisit le sujet. Propositions n / max à droite (meta n, max).
## Nœuds : `Transfert_contrat_sujet_<cle>` (meta choisi) et son bouton `…Lien`, `Transfert_contrat_propositions`.
static func sujets(parent: Control, y: float, W: float, liste: Array, choisi: String, appel: Callable, prop: Dictionary, etape: Dictionary = {}) -> void:
	if not liste.is_empty(): T.legende(parent, 28, y + 31, "Sujets", 110)
	var x := 124.0
	for s: Dictionary in liste:
		var mot := str(s.mot)
		var l := Kit.largeur(mot.to_upper(), 19) + 62.0
		var cle := str(s.cle)
		var actif := appel.is_valid()
		choix(parent, Rect2(x, y, l, 46), mot.to_upper(), s.couleur, cle == choisi, "Transfert_contrat_sujet_" + cle, func() -> void: appel.call(cle), actif, "", str(s.icone), 19)
		x += l + 12.0
	var n := int(prop.get("n", 0))
	var maximum := int(prop.get("max", 3))
	var lp := 40.0 + maximum * 26.0 + 70.0
	T.propositions(parent, W - 28 - lp + 30, y + 6, n, maximum, "Transfert_contrat_propositions")
	T.legende(parent, W - 28 - lp + 18, y + 31, "Propositions", 200, HORIZONTAL_ALIGNMENT_RIGHT)
	if not etape.is_empty(): lien_fenetre(etape.cadre, parent, Rect2(W - 28 - lp + 30, y + 6, lp - 30, 34), "Transfert_contrat_etape", "La discussion", etape.tuiles, Pieces.BLEU)

# --- Fil des répliques ----------------------------------------------------------------------------------------------------

## Bulles : nos offres à droite (turquoise), l'agent (visage), le club ou le rival (écusson) à gauche ; les plus récentes qui
## tiennent, puis `sujet` (réplique de l'agent sur le sujet choisi : {titre, pieces: [[mot, couleur, icone, id, bulle]],
## lien: Callable(bulle)}) en dernier. Rien du tout quand il n'y a ni échange ni réplique. `ctx` : {nom_agent, visage,
## nom_club, reaction, club_id, rival (T.rival_de)}. Nœuds `Transfert_commun_fil*` (repères des tests du fil).
static func fil(app: Control, parent: Control, zone: Rect2, echanges: Array, ctx: Dictionary, sujet: Dictionary) -> void:
	var fil := Control.new()
	fil.name = "Transfert_commun_fil"
	fil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(fil)
	D.place(fil, zone)
	fil.set_meta("echanges", echanges.size())
	var h := 82.0
	var pas := h + 10.0
	var places := maxi(1, int((zone.size.y + 10.0) / pas))
	var pour_echanges := places - (1 if not sujet.is_empty() else 0)
	var debut := maxi(0, echanges.size() - pour_echanges)
	fil.set_meta("premier", debut)
	var dernier_agent := -1
	for i in echanges.size():
		if str((echanges[i] as Dictionary).get("de", "")) == "agent": dernier_agent = i
	var tour := 0
	for i in range(0, debut):
		var e0: Dictionary = echanges[i]
		if str(e0.get("de", "")) == "nous" and str(e0.get("unite", "")) == "eur_sem" and str(e0.get("kind", "")) == "offre": tour += 1
	# Les bulles se calent en bas du fil (les plus récentes près de la barre de réplique, comme une conversation).
	var total := (echanges.size() - debut) + (1 if not sujet.is_empty() else 0)
	var y := maxf(0.0, zone.size.y - total * pas + 10.0)
	var r: Dictionary = ctx.get("rival", {})
	var reaction := str(ctx.get("reaction", ""))
	for i in range(debut, echanges.size()):
		var e: Dictionary = echanges[i]
		var de := str(e.get("de", "nous"))
		var kind := str(e.get("kind", "offre"))
		var nous := de == "nous"
		var annonce_rival := kind == "rival" and not nous
		var semaine := str(e.get("unite", "")) == "eur_sem"
		if nous and semaine and kind == "offre": tour += 1
		var largeur := minf(620.0, zone.size.x * .55)
		var x := zone.size.x - largeur if nous else 56.0
		var bulle := D.rect(fil, Rect2(x, y, largeur, h), Color(COULEURS.nous, .12) if nous else COULEURS.agent_bulle, Charte.RAYON_CARTE, Color(COULEURS.nous, .4) if nous else COULEURS.trait)
		bulle.name = "Transfert_commun_fil_bulle_%d" % i
		var qui := ""
		if nous: qui = ("Notre offre · tour %d" % tour) if semaine and kind == "offre" else ("Notre offre au club" if kind == "offre" else "Notre surenchère" if kind == "rival" else "Nous")
		else: qui = str(r.get("nom", "—")) if annonce_rival else (str(ctx.get("nom_club", "")) if not str(ctx.get("nom_club", "")).is_empty() else "—") if de == "club" else str(ctx.get("nom_agent", "Agent"))
		# L'agent parle (image B) : sa réplique courte en tête de bulle, la date en petit ; club et nos offres : date · qui.
		var replique := replique_agent(e, echanges[i - 1] if i > 0 else {}) if de == "agent" else ""
		if replique.is_empty():
			T.texte(bulle, 16, 26, "%s · %s" % [T.date_courte(e.get("jour")), qui], COULEURS.texte_2, 16, largeur - 32, HORIZONTAL_ALIGNMENT_LEFT, 600).name = "Transfert_commun_fil_qui_%d" % i
		else:
			var dit := T.texte(bulle, 16, 28, replique, COULEURS.texte, 19, largeur * .62, HORIZONTAL_ALIGNMENT_LEFT, 700)
			dit.name = "Transfert_commun_fil_qui_%d" % i
			dit.set_meta("replique", replique)
			dit.tooltip_text = "%s · %s" % [T.date_courte(e.get("jour")), qui]
			dit.mouse_filter = Control.MOUSE_FILTER_PASS
			T.texte(bulle, 16 + minf(largeur * .62, Kit.largeur(replique, 19)) + 12, 27, T.date_courte(e.get("jour")), COULEURS.texte_3, 15, 120, HORIZONTAL_ALIGNMENT_LEFT, 600)
		var couleur: Color = COULEURS.texte
		if not nous and kind in ["contre", "demande"]: couleur = COULEURS.demande
		if kind in ["accord", "signature"]: couleur = COULEURS.accord
		if kind == "refus": couleur = COULEURS.ferme
		# Montant exact (celui envoyé ou dit par l'agent), jamais arrondi à la centaine.
		var exact := Salary.exact(e.get("montant", 0)) if str(e.get("unite", "eur")) == "eur_sem" else T.montant(e)
		var somme := T.chiffre(bulle, 16, 68, "—" if annonce_rival else exact, couleur, 28, largeur * .45)
		somme.name = "Transfert_commun_fil_montant_%d" % i
		var vx := 16.0 + minf(largeur * .45, Charte.TITRE_EXTRA_ITALIQUE.get_string_size(somme.text, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(28))).x / C.density) + 10.0
		if semaine and e.get("saisons") != null and not annonce_rival:
			vx += T.pastille(bulle, vx, 40, "%d saison%s" % [int(e.saisons), "s" if int(e.saisons) > 1 else ""], COULEURS.duree, "calendar", "Transfert_commun_fil_saisons_%d" % i) + 8.0
		var verdict := _verdict(e, nous, kind)
		var droite := largeur - 12.0
		if not verdict.is_empty():
			var lv := Pieces.largeur_pastille(str(verdict.mot), "x")
			droite -= lv
			T.pastille(bulle, droite, 40, str(verdict.mot), verdict.teinte, str(verdict.forme), "Transfert_commun_fil_verdict_%d" % i)
		if i == dernier_agent and not reaction.is_empty() and kind == "contre":
			var lr := Pieces.largeur_pastille(str(T.MOT_REACTION.get(reaction, "")), "x")
			T.pastille_reaction(bulle, largeur - lr - 12, 4, reaction, "Transfert_contrat_derniere_reaction")
		if kind == "rival" and not r.is_empty() and (str(r.get("etape", "")) == "contrat") == semaine:
			var blason: Control = G.crest(T.club_vue(app, r.get("clubId"), str(r.get("nom", ""))), C.px(40), 7.5)
			blason.mouse_filter = Control.MOUSE_FILTER_IGNORE
			blason.name = "Transfert_commun_fil_rival_%d" % i
			blason.tooltip_text = str(r.get("nom", ""))
			fil.add_child(blason)
			D.place(blason, Rect2(0 if not nous else x - 48, y + 4, 40, 40))
		elif de == "agent":
			Agent.poser_portrait(fil, Rect2(0, y + 4, 44, 44), ctx.get("visage", {}), "Transfert_commun_fil_visage_%d" % i)
		elif de == "club":
			T.ecusson(app, fil, Rect2(0, y + 4, 44, 44), ctx.get("club_id"), str(ctx.get("nom_club", "")))
		y += pas
	if not sujet.is_empty(): _bulle_sujet(fil, Rect2(56, y, minf(720.0, zone.size.x * .62), h), sujet, ctx)

## Réplique de l'agent sur le sujet choisi : titre du sujet, puis ses pièces (montant, mot) ; visage à gauche.
static func _bulle_sujet(fil: Control, zone: Rect2, sujet: Dictionary, ctx: Dictionary) -> void:
	Agent.poser_portrait(fil, Rect2(0, zone.position.y + 4, 44, 44), ctx.get("visage", {}), "Transfert_contrat_sujet_visage")
	var pieces: Array = sujet.get("pieces", [])
	var bulle := D.rect(fil, zone, COULEURS.agent_bulle, Charte.RAYON_CARTE, Color(COULEURS.demande, .45))
	bulle.name = "Transfert_contrat_sujet_bulle"
	bulle.mouse_filter = Control.MOUSE_FILTER_PASS
	# Ce que dit l'agent (« Mon client demande », « Pas en dessous. », « Quel rôle pour lui ? »), puis ses chiffres.
	var phrase := T.texte(bulle, 16, 28, str(sujet.get("titre", "")), COULEURS.texte, 19, zone.size.x - 32, HORIZONTAL_ALIGNMENT_LEFT, 700)
	phrase.name = "Transfert_contrat_sujet_phrase"
	var x := 16.0
	for piece: Array in pieces:
		# [mot, couleur, forme, id, bulle, sorte] : sorte « chiffre » (montant, saisons en grand), « mot » (texte court) ou
		# une pastille.
		var sorte := str(piece[5]) if piece.size() > 5 else ""
		if sorte == "chiffre":
			var l := T.chiffre(bulle, x, 68, str(piece[0]), piece[1], 30, zone.size.x - x - 16)
			if not str(piece[3]).is_empty(): l.name = str(piece[3])
			var lw := minf(zone.size.x - x - 16, Charte.TITRE_EXTRA_ITALIQUE.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(30))).x / C.density)
			l.size.x = C.px(lw + 4)
			x += lw + 26.0
		elif sorte == "mot":
			x -= 16.0
			T.texte(bulle, x, 66, str(piece[0]), piece[1], 19, 0, HORIZONTAL_ALIGNMENT_LEFT, 700)
			x += Kit.largeur(str(piece[0]), 19) + 20.0
		else:
			x += T.pastille(bulle, x, 40, str(piece[0]), piece[1], str(piece[2]), str(piece[3]), Callable(), str(piece[4]) if piece.size() > 4 else "") + 10.0
	var lien: Callable = sujet.get("lien", Callable())
	if lien.is_valid(): lien.call(bulle)

## Réplique courte de l'agent pour un échange du moteur (jamais un fait inventé) : contre-demande après une offre jugée trop
## basse (« Trop juste. ») ou sous son minimum (« Pas en dessous. ») ; rupture (« On arrête là. », « Non. » d'abord si notre
## offre était jugée insultante) ; joueur parti chez le rival (« Il signe ailleurs. ») ; accord ; offre d'un rival annoncée.
## `avant` : l'échange précédent (notre offre, le plus souvent).
static func replique_agent(e: Dictionary, avant: Dictionary) -> String:
	var kind := str(e.get("kind", ""))
	var verdict_avant: Variant = avant.get("verdict") if str(avant.get("de", "")) == "nous" else null
	match kind:
		"contre": return "Trop juste." if verdict_avant == "contre" else "Pas en dessous."
		"refus":
			if str(avant.get("kind", "")) == "rival": return "Il signe ailleurs."
			return "Non. On arrête là." if verdict_avant == "non" else "On arrête là."
		"accord": return "Marché conclu."
		"rival": return "Un autre club offre plus."
		"demande": return "Pas en dessous."
	return ""

## Verdict d'un échange (mêmes mots que le fil du kit) : {mot, teinte, forme} ou {}.
static func _verdict(e: Dictionary, nous: bool, kind: String) -> Dictionary:
	var verdict: Variant = e.get("verdict")
	if kind == "rival":
		if not nous: return {"mot": "Rival", "teinte": Pieces.ORANGE, "forme": "warning"}
		return {"mot": "Rival écarté", "teinte": Pieces.VERT, "forme": "check"} if verdict == "ok" else {"mot": "Perdu", "teinte": Charte.PERTE, "forme": "glyphe:×"}
	if verdict == "ok": return {"mot": "Acceptée" if nous and kind in ["offre", "demande"] else "Accord", "teinte": Pieces.VERT, "forme": "check"}
	if verdict == "contre": return {"mot": "Contre", "teinte": Pieces.ORANGE, "forme": "glyphe:~"}
	if verdict == "non": return {"mot": "Refusée", "teinte": Pieces.ROUGE, "forme": "glyphe:×"}
	if kind in ["contre", "demande"]: return {"mot": "Demande", "teinte": Pieces.ORANGE, "forme": "arrow"}
	if kind == "accord": return {"mot": "Accord", "teinte": Pieces.VERT, "forme": "check"}
	if kind == "refus": return {"mot": "Refus", "teinte": Pieces.ROUGE, "forme": "glyphe:×"}
	if kind == "signature": return {"mot": "Signé", "teinte": Pieces.VERT, "forme": "check"}
	return {"mot": "Reçue" if str(e.get("de", "")) == "club" else "Envoyée", "teinte": Charte.IVOIRE_2, "forme": "arrow"}

# --- Barre « Ta réplique » ------------------------------------------------------------------------------------------------

## Carte d'un sujet dans la barre : pictogramme et titre en couleur ; contour de la couleur quand c'est le sujet choisi.
## Nœud `id` (Panel, meta choisi).
static func carte(parent: Control, zone: Rect2, titre: String, icone: String, couleur: Color, choisie: bool, id: String) -> Panel:
	var fond := D.rect(parent, zone, COULEURS.fond_2, Charte.RAYON_CARTE, couleur if choisie else COULEURS.trait)
	fond.name = id
	fond.set_meta("choisi", choisie)
	var boite := D.rect(fond, Rect2(16, 14, 36, 36), Color(couleur, .16), Charte.RAYON_CARTE)
	var ico := C.icon(icone, 20, couleur)
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boite.add_child(ico)
	D.place(ico, Rect2(8, 8, 20, 20))
	D.text(fond, 64, 40, titre.to_upper(), ceili(maxf(21.0, 13.0 / C.density)), couleur, 800, zone.size.x - 80).name = id + "_titre"
	return fond

# --- Récapitulatif du contrat ---------------------------------------------------------------------------------------------

## `lignes` : [{cle, titre, icone, couleur, valeur, pastille: [mot, couleur, forme] | [], actif}] ; un clic sur une ligne
## active choisit son sujet (`appel(cle)`). Nœuds `Transfert_contrat_recap_<cle>` (meta valeur) et `…Lien`.
## Renvoie le bas des lignes.
static func recap(parent: Control, y: float, W: float, lignes: Array, choisi: String, appel: Callable) -> float:
	var h := 62.0
	for i in lignes.size():
		var l: Dictionary = lignes[i]
		var cle := str(l.cle)
		var zone := Rect2(16, y, W - 32, h)
		var fond := D.rect(parent, zone, Color(l.couleur, .08) if cle == choisi else Color.TRANSPARENT, Charte.RAYON_CARTE)
		fond.name = "Transfert_contrat_recap_" + cle
		fond.set_meta("valeur", str(l.valeur))
		if i > 0: D.line(parent, Vector2(24, y), Vector2(W - 24, y), COULEURS.trait)
		var boite := D.rect(fond, Rect2(8, 13, 36, 36), Color(l.couleur, .16), Charte.RAYON_CARTE)
		var ico := C.icon(str(l.icone), 18, l.couleur)
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		boite.add_child(ico)
		D.place(ico, Rect2(9, 9, 18, 18))
		var titre_l := D.text(fond, 56, 38, str(l.titre).to_upper(), 17, COULEURS.texte_2, 800, 190)
		var valeur := T.chiffre(fond, zone.size.x - 8, 42, str(l.valeur), l.couleur if str(l.valeur) != "—" else COULEURS.texte_3, 28, 210, HORIZONTAL_ALIGNMENT_RIGHT)
		valeur.name = "Transfert_contrat_recap_%s_valeur" % cle
		var pastille: Array = l.get("pastille", [])
		if not pastille.is_empty():
			var lw := Charte.TITRE_EXTRA_ITALIQUE.get_string_size(valeur.text, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(28))).x / C.density
			var lp := Pieces.largeur_pastille(str(pastille[0]), "x")
			# Place réelle du titre (« SALAIRE /AN » comme « /SEM. ») : l'estimation reste dès qu'elle tient entre titre et montant.
			var lt := minf(190.0, titre_l.get_theme_font("font").get_string_size(titre_l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, titre_l.get_theme_font_size("font_size")).x / C.density)
			if zone.size.x - 8 - lw - 10 - lp >= 56 + lt + 8: T.pastille(fond, zone.size.x - 8 - lw - 10 - lp, 14, str(pastille[0]), pastille[1], str(pastille[2]), "Transfert_contrat_recap_%s_pastille" % cle)
		if bool(l.get("actif", true)) and appel.is_valid():
			Pieces.rendre_cliquable(fond, zone.size, func() -> void: appel.call(cle), "Transfert_contrat_recap_%sLien" % cle, str(l.titre), "", Charte.RAYON_CARTE)
		y += h
	return y

## Bouton doré « Envoyer l'offre » (seule action d'envoi) : grisé quand l'offre ne peut pas partir. Bouton `Transfert_contrat_envoyer`.
static func envoyer(parent: Control, zone: Rect2, possible: bool, action: Callable, resume: String) -> Button:
	var fond := D.rect(parent, zone, COULEURS.envoyer if possible else Color(COULEURS.envoyer, .3), Charte.RAYON_PILULE)
	fond.name = "Transfert_contrat_envoyer_fond"
	var l := Kit.largeur("Envoyer l’offre", 26) + 34.0
	var x := (zone.size.x - l) / 2.0
	var ico := C.icon("arrow", 22, COULEURS.encre)
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.add_child(ico)
	D.place(ico, Rect2(x, zone.size.y / 2.0 - 11, 22, 22))
	D.text(fond, x + 34, zone.size.y / 2.0 + 10, "Envoyer l’offre", 26, COULEURS.encre, 800, l)
	var bouton := Pieces.rendre_cliquable(fond, zone.size, action, "Transfert_contrat_envoyer", "Envoyer l’offre · " + resume, "", Charte.RAYON_PILULE)
	Ferme.si(bouton, not possible, "ferme", "", Ferme.ECRAN)
	if not possible: bouton.mouse_default_cursor_shape = Control.CURSOR_ARROW
	return bouton
