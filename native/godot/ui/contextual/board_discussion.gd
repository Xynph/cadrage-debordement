extends RefCounted
## Le point avec la direction en discussion (maquette validée par Léo le 07/12/2026, captures\conseil-discussion-20261207) :
## les cinq dirigeants autour de la table, une succession d'échanges Cap → Priorité → Jalons → Organisation → Feuille.
## Ici : la logique pure (étapes, propositions des dirigeants, répliques, réactions, humeurs). La vue
## (board_room_view.gd) dessine et envoie les commandes déjà enregistrées du moteur (club_board_priority,
## club_board_objective, club_board_project, club_meeting_ack, club_meeting_continue).
## Répliques, réactions et humeurs ne sont que de l'affichage : elles sont choisies par empreinte (graine de variation de la
## carrière, saison, semaine, rendez-vous, étape), jamais par le hasard de la partie, et n'ont aucun effet sur elle.
## Exemple : var n := Discussion.noeud("cap", Discussion.contexte(model, meeting))  # {qui, texte, reponses…}

const SemaineDate = preload("res://ui/semaine_date.gd")
const Charte = preload("res://ui/charte.gd")
const RegenPortrait = preload("res://ui/regen_portrait.gd")
const Visages = preload("res://ui/visages.gd")

## Ordre de la table, de gauche à droite.
const SIEGES := ["tres", "com", "pres", "ds", "form"]
const ROLES := {"tres": "Trésorier", "com": "Directeur commercial", "pres": "Président", "ds": "Directeur sportif", "form": "Centre de formation"}
const TEMPERAMENTS := {"prudent": "Prudent", "ambitieux": "Ambitieux", "jovial": "Jovial", "bourru": "Bourru"}
const SUJETS := ["Cap", "Priorité", "Jalons", "Organisation", "Feuille"]
const SUJET_ETAPE := {"cap": 0, "prio": 1, "cash": 2, "cashNeg": 2, "wins": 2, "proj": 3, "fin": 4}
## Priorités du moteur (club_board_priority) : mot, pictogramme, couleur.
const PRIORITES := {"performance": ["Résultats", "trophy", Charte.DORE], "stabilite": ["Stabilité", "shield", Charte.CONFIANCE],
	"finances": ["Finances", "money", Charte.GAIN], "effectif": ["Effectif", "people", Charte.MORAL]}
## Projets d'organisation du moteur (club_board_project) : mot, pictogramme, couleur ; le coût vient de la projection.
const PROJETS := {"video": ["Analyse vidéo", "search", Charte.MORAL], "medical": ["Organisation médicale", "heart", Charte.PERTE],
	"logistique": ["Logistique", "bus", Charte.INTENSIF]}
const HUMEURS := {"content": Charte.GAIN, "neutre": Charte.INTENSIF, "mecontent": Charte.PERTE}
const MOTS := ["", "premier", "deux", "trois", "quatre", "cinq", "six", "sept", "huit", "neuf", "dix", "onze", "douze", "treize", "quatorze", "quinze", "seize"]

# --- Catalogue des répliques ---------------------------------------------------------------------------------------
# Chaque entrée : variantes ; {club}, {cap}, {n}, {x}, {s}, {l}, {m}, {s2}, {c}, {rang} sont remplacés. Une variante est
# choisie par empreinte : la même discussion se relit à l'identique, une autre saison change de mots.
const REPLIQUES := {
	"ouverture_intro": ["Bienvenue à {club}. Le conseil veut finir {cap}.", "Content de t’avoir parmi nous. Cette saison, le conseil veut finir {cap}.",
		"{club} t’attendait. Notre objectif : finir {cap}."],
	"ouverture_intro_sans_cap": ["Bienvenue à {club}. Le conseil compte sur toi.", "Content de t’avoir parmi nous. On attend beaucoup de cette saison.",
		"{club} t’attendait. Fais-nous une belle saison."],
	"ouverture_point": ["Point d’étape. On est {rang}, et le conseil veut toujours finir {cap}.", "Quatre semaines de plus. On est {rang} ; le cap reste de finir {cap}.",
		"On fait le point. {rang_maj} au classement, objectif : finir {cap}."],
	"ouverture_point_retard": ["Point d’étape. On est {rang}, et le conseil veut finir {cap}. On n’y est pas.", "Quatre semaines de plus et on est {rang}. Le conseil attend mieux : finir {cap}.",
		"On fait le point. {rang_maj}, c’est trop bas pour finir {cap}."],
	"ouverture_point_sans_rang": ["Point d’étape. Le cap ne bouge pas : finir {cap}.", "Quatre semaines de plus. Le conseil veut toujours finir {cap}.",
		"On fait le point. L’objectif reste de finir {cap}."],
	"ouverture_point_sans_cap": ["Point d’étape. Le conseil veut savoir où on en est.", "Quatre semaines de plus. Faisons le point.",
		"On fait le point, comme convenu."],
	"ouverture_tenu": ["Un jalon est tenu. Le conseil le note.", "Jalon tenu. C’est ce qu’on attendait de toi.", "Engagement tenu. Continuons comme ça."],
	"ouverture_manque": ["Un jalon est manqué. Le conseil n’aime pas ça.", "Jalon manqué. Il va falloir réagir.", "Un engagement n’est pas tenu. On doit en parler."],
	"ouverture_rouge": ["Les comptes passent dans le rouge. Il faut en parler.", "La trésorerie m’inquiète. On doit se voir.", "Les finances glissent. Le conseil veut des réponses."],
	# Rendez-vous provoqué (jalon, comptes) : le cap est rappelé, pour que les réponses y répondent.
	"cap_rappel": ["Et le conseil veut toujours finir {cap}.", "Au classement, le cap reste de finir {cap}.", "Et on vise toujours de finir {cap}."],
	"cap_ok": ["Les {n} premiers, c’est entendu.", "{n_maj} premiers. Compris.", "Les {n} premiers, on y va."],
	"cap_ok_titre": ["Le titre, c’est entendu.", "La première place. Compris.", "Le titre, on y va."],
	"cap_ok_libre": ["C’est entendu.", "Compris.", "On y va."],
	"cap_haut": ["On peut viser plus haut.", "Je vise plus haut que ça.", "On peut faire mieux."],
	"cap_serre": ["Avec ce groupe, ce sera serré.", "Ce sera dur, je préviens.", "Le groupe est juste pour ça."],
	"prio_question": ["Sur quoi on met l’accent cette saison ?", "Quelle priorité pour le staff cette saison ?", "On travaille sur quoi en premier ?"],
	"prio_question_point": ["On garde la même priorité ?", "La priorité du staff, on la change ?", "On continue sur la même priorité ?"],
	"cash_demande": ["Il me faut {x} en caisse au {s}.", "Je veux voir {x} en caisse au {s}.", "{x} en caisse au {s}, c’est mon minimum."],
	"cash_demande_zero": ["Il faut revenir à l’équilibre au {s}.", "Je veux des comptes à zéro au {s}.", "Retour à l’équilibre au {s}, au plus tard."],
	"cash_ok": ["{x} au {s}, d’accord.", "Va pour {x} au {s}.", "{x} au {s}, c’est noté."],
	"cash_moins": ["{l}, plutôt.", "Disons {l}.", "Je propose {l}."],
	"cash_tard": ["{x}, mais au {s2}.", "{x}, au {s2} plutôt.", "D’accord pour {x}, au {s2}."],
	"cash_contre": ["Coupons la poire en deux : {m} au {s}.", "Entre les deux : {m} au {s}.", "Je tranche : {m} au {s}."],
	"cash_contre_ok": ["Va pour {m}.", "{m}, d’accord.", "Je prends {m}."],
	"cash_maintien": ["Je maintiens {l}.", "Je reste à {l}.", "{l}, pas plus."],
	"cash_contre_tard": ["{m}, mais au {s2}.", "{m}, au {s2} plutôt.", "D’accord pour {m}, au {s2}."],
	"wins_question": ["Et sur le terrain, combien de victoires ?", "Combien de victoires tu nous promets ?", "Sur le terrain, tu t’engages sur combien de victoires ?"],
	"proj_question": ["Un projet pour structurer le staff ?", "On investit dans l’organisation cette saison ?", "Un chantier pour le staff ?"],
	"proj_rien": ["Rien cette saison.", "Pas cette saison.", "On attend."],
	"fin": ["Marché conclu. On se revoit dans quatre semaines.", "C’est noté. Rendez-vous dans quatre semaines.", "Au travail. On refait le point dans quatre semaines."],
	"fin_saison": ["Marché conclu. On se revoit en fin de saison.", "C’est noté. On fera le bilan en fin de saison.", "Au travail. Rendez-vous au bilan de la saison."],
}
## Réactions courtes : [siège, variantes, humeur]. `{x}` etc. remplacés comme ci-dessus.
const REACTIONS := {
	"cap_ok": [["pres", ["Parfait.", "Bien.", "C’est ce que je voulais entendre."], "content"]],
	"cap_haut": [["pres", ["J’aime ça. Mais {cap_court} reste la base.", "Ambitieux. {cap_court_maj} reste la base.", "Bien. Mais {cap_court} d’abord."], "content"],
		["tres", ["Sans dépenser plus, j’espère.", "Avec le même budget ?", "Pas un euro de plus."], "neutre"]],
	"cap_haut_sans_cap": [["pres", ["J’aime ça.", "Voilà l’état d’esprit.", "Bien dit."], "content"],
		["tres", ["Sans dépenser plus, j’espère.", "Avec le même budget ?", "Pas un euro de plus."], "neutre"]],
	"cap_serre": [["pres", ["{cap_court_maj}. C’est le minimum.", "Je ne veux pas d’excuses.", "Le conseil attend {cap_court}."], "neutre"],
		["form", ["Mes jeunes peuvent aider.", "Le centre a des solutions.", "Pense à mes jeunes."], "content"]],
	"prio_performance": [["pres", ["Voilà ce que je veux entendre.", "Enfin !", "Les résultats d’abord. Bien."], "content"], ["form", ["Et mes jeunes, alors ?", "Le centre attendra…", "Et la formation ?"], "neutre"]],
	"prio_stabilite": [["pres", ["Sage.", "Raisonnable.", "Ça me va."], "content"], ["form", ["Bon pour mes jeunes.", "Le centre en profitera.", "Mes jeunes aiment ça."], "content"]],
	"prio_finances": [["ds", ["Le terrain d’abord, quand même.", "Et le sportif ?", "Pas au détriment du groupe."], "neutre"], ["tres", ["Enfin quelqu’un de raisonnable.", "Merci.", "Voilà qui me plaît."], "content"]],
	"prio_effectif": [["form", ["Mes jeunes sont prêts.", "Le centre est prêt.", "Enfin une place pour mes jeunes."], "content"], ["com", ["Les supporters aiment les nouvelles têtes.", "Bon pour l’image.", "Les partenaires suivront."], "content"]],
	"cash_ok": [["tres", ["Merci.", "Parfait.", "Je note."], "content"]],
	"cash_moins": [["tres", ["{l} ? Trop juste. Les salaires tombent chaque semaine.", "{l} ? Impossible, les salaires ne m’attendent pas.", "{l} ? Il n’en est pas question."], "mecontent"]],
	"cash_tard": [["tres", ["Le {s2}. Pas un jour de plus.", "Le {s2}, au plus tard.", "Va pour le {s2}."], "neutre"]],
	"cash_contre_ok": [["tres", ["Je m’en contenterai.", "Soit.", "Bon. D’accord."], "neutre"]],
	"cash_maintien": [["tres", ["Je note.", "On en reparlera.", "Tu l’auras voulu."], "mecontent"]],
	"cash_contre_tard": [["tres", ["Le {s2}… d’accord.", "Va pour le {s2}.", "Le {s2}, pas plus tard."], "neutre"]],
	"wins_bas": [["ds", ["Prudent.", "Raisonnable.", "C’est jouable."], "neutre"]],
	"wins_milieu": [["ds", ["Jouable.", "Ça me va.", "Bon objectif."], "content"]],
	"wins_haut": [["ds", ["Ambitieux !", "Ça, c’est un cap !", "On va devoir être bons."], "content"], ["tres", ["Avec quel budget ?", "Ça coûtera cher.", "Pas de folies pour autant."], "neutre"]],
	"proj_video": [["com", ["Les partenaires aiment un club bien équipé.", "Bon pour l’image du club.", "Ça fait sérieux auprès des partenaires."], "content"], ["tres", ["{c}. Ça passe.", "{c}, je valide.", "{c}. D’accord."], "neutre"]],
	"proj_medical": [["tres", ["{c}… je grince des dents.", "{c}, ça pique.", "{c}… soit."], "mecontent"], ["form", ["Mes jeunes en profiteront.", "Le centre aussi en profitera.", "Bonne idée pour tout le monde."], "content"]],
	"proj_logistique": [["tres", ["Raisonnable.", "{c}, ça me va.", "Bon choix."], "content"], ["ds", ["Le groupe voyagera mieux.", "Bien vu.", "Le staff respirera."], "content"]],
	"proj_rien": [["tres", ["Merci.", "Sage.", "La caisse te dit merci."], "content"], ["ds", ["Dommage.", "On attendra, alors.", "Tant pis."], "neutre"]],
}

# --- Empreintes ----------------------------------------------------------------------------------------------------

## FNV-1a 32 bits sur le texte UTF-8 (même formule que regen_portrait.gd) : pure, sans le hasard de la partie.
static func empreinte(texte: String) -> int:
	var h := 2166136261
	for octet in texte.to_utf8_buffer(): h = ((h ^ octet) * 16777619) & 0xffffffff
	return h

static func choisir(variantes: Array, cle: String) -> Variant:
	return variantes[empreinte(cle) % variantes.size()] if not variantes.is_empty() else ""

# --- Données lues dans la projection -------------------------------------------------------------------------------

static func strategie(model: Dictionary) -> Dictionary:
	var v: Variant = model.get("clubLife", {}).get("clubStrategy", {}) if model.get("clubLife") is Dictionary else {}
	return v if v is Dictionary else {}

static func nombre(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v))

## Les cinq dirigeants (moteur : board.people) ; sans la donnée, leur fonction seule (aucun nom inventé ici).
static func personnes(model: Dictionary) -> Dictionary:
	var sortie := {}
	var liste: Variant = strategie(model).get("board", {}).get("people", [])
	if liste is Array:
		for p: Variant in liste:
			if p is Dictionary and SIEGES.has(str(p.get("key", ""))): sortie[str(p.key)] = p
	var club := str(model.get("club", {}).get("id", "")) if model.get("club") is Dictionary else ""
	for k: String in SIEGES:
		if not sortie.has(k): sortie[k] = {"key": k, "id": k + "-" + club, "name": "", "temper": "prudent"}
	return sortie

## Visage fictif de la banque du staff (même règle que le staff : apparence stable par identifiant).
static func visage(p: Dictionary) -> Dictionary:
	var age := int(p.get("age", 58)) if nombre(p.get("age")) else 58
	return {"id": "board:" + str(p.get("id", p.get("key", ""))), "name": str(p.get("name", "")), "age": age, "appearanceAge": age,
		"portraitRole": "staff", "appearanceBankVersion": 2}

## Visages des cinq : le président et le directeur sportif gardent celui de l'organigramme du club (même identité) ; les
## trois autres viennent de la banque du staff, sans jamais reprendre un visage déjà assis à la table.
static func visages(gens: Dictionary, club: String) -> Dictionary:
	var out := {}
	var pris := {}
	for k: String in ["pres", "ds"]:
		var v := {"id": str(Visages.dirigeant(k).get("id", ("pres-" if k == "pres" else "ds-") + club)), "name": nom(gens.get(k, {"key": k})), "age": 61 if k == "pres" else 52, "portraitRole": "staff"}
		out[k] = v
		pris[_cellule(Visages.de(v))] = true
	for k: String in ["tres", "com", "form"]:
		var base := visage(gens.get(k, {"key": k}))
		# Carrière où chacun garde son visage (visages-personnes.cjs) : rien à chercher ici.
		if not Visages.dirigeant(k).is_empty():
			out[k] = base
			continue
		for essai in 24:
			var v := base.duplicate()
			if essai > 0: v["id"] = "%s:%d" % [base.id, essai]
			if not pris.has(_cellule(v)) or essai == 23:
				out[k] = v
				pris[_cellule(v)] = true
				break
	return out

static func _cellule(v: Dictionary) -> String:
	var d := RegenPortrait.describe(v)
	return "%s:%s" % [d.get("assetPath", "res://art/regen-staff-atlas.png" if d.get("atlas") == "staff" else d.get("atlas")), d.get("assetCell", d.get("cell"))]

static func nom(p: Dictionary) -> String:
	var n := str(p.get("name", "")).strip_edges()
	return n if not n.is_empty() else str(ROLES.get(str(p.get("key", "")), ""))

## Cap du président : jalon de classement « pres: » (poids 2), sinon celui du manager ; {} sans jalon de classement.
static func cap(model: Dictionary) -> Dictionary:
	var trouve := {}
	for o: Variant in strategie(model).get("board", {}).get("objectives", []):
		if not (o is Dictionary) or str(o.get("type", "")) != "rank" or not nombre(o.get("target")): continue
		if str(o.get("id", "")).begins_with("pres:"): return o
		if trouve.is_empty(): trouve = o
	return trouve

static func objectif(model: Dictionary, type: String) -> Dictionary:
	for o: Variant in strategie(model).get("board", {}).get("objectives", []):
		if o is Dictionary and str(o.get("type", "")) == type: return o
	return {}

static func semaine(model: Dictionary) -> int:
	return int(strategie(model).get("context", {}).get("week", 0))

static func fin_saison(model: Dictionary) -> int:
	return int(strategie(model).get("finance", {}).get("weeksPerSeason", semaine(model) + 1))

## « 400 k€ », « 1,25 M€ », « 0 € ».
static func keur(v: Variant) -> String:
	if not nombre(v): return "—"
	var x := float(v)
	var signe := "−" if x < 0.0 else ""
	x = absf(x)
	if x >= 1000000.0:
		var m := snappedf(x / 1000000.0, 0.01)
		return signe + str(m).replace(".", ",").trim_suffix(",0") + " M€"
	if x >= 1000.0: return signe + str(int(round(x / 1000.0))) + " k€"
	return signe + str(int(x)) + " €"

static func rang_mot(n: int) -> String:
	return "1er" if n == 1 else "%de" % n

static func _mot(n: int) -> String:
	return MOTS[n] if n >= 1 and n < MOTS.size() else str(n)

# --- Étapes de la discussion ---------------------------------------------------------------------------------------

## Étapes de ce rendez-vous, fixées à son ouverture : Cap et Priorité toujours ; Trésorerie et Victoires seulement si
## ces jalons manquent encore (8 au plus, un par type, échéance possible) ; Organisation s'il reste un projet ; Feuille.
static func etapes(model: Dictionary) -> Array:
	var s := strategie(model)
	var liste := ["cap", "prio"]
	# Décisions fermées (match en cours, saison finie) : on parle du cap et des priorités, « Continuer » les confirme.
	if not bool(s.get("available", false)): return ["cap", "prio", "fin"]
	var objectifs: Array = s.get("board", {}).get("objectives", []) if s.get("board", {}).get("objectives") is Array else []
	var places := 8 - objectifs.size()
	var possible := fin_saison(model) > semaine(model)
	if possible and places > 0 and objectif(model, "cash").is_empty():
		liste.append("cash")
		places -= 1
	if possible and places > 0 and objectif(model, "wins").is_empty() and not offre_victoires(model).is_empty(): liste.append("wins")
	if not projets_ouverts(model).is_empty(): liste.append("proj")
	liste.append("fin")
	return liste

## Projets encore possibles (non engagés), avec leur coût du moteur ; un projet trop cher reste montré, grisé.
static func projets_ouverts(model: Dictionary) -> Array:
	var out: Array = []
	for p: Variant in strategie(model).get("board", {}).get("projectOptions", []):
		if p is Dictionary and PROJETS.has(str(p.get("id", ""))) and not bool(p.get("used", false)) and nombre(p.get("cost")): out.append(p)
	return out

static func abordable(model: Dictionary, projet: Dictionary) -> bool:
	var cash: Variant = strategie(model).get("finance", {}).get("cash")
	return nombre(cash) and nombre(projet.get("cost")) and float(cash) >= float(projet.cost)

## Proposition du trésorier (calcul pur sur la projection financière) : réserve de trésorerie à mi-saison, au prorata de la
## projection de fin de saison, plus exigeante s'il est prudent ou bourru. {cible, echeance, moins, tard, contre}.
static func offre_tresorerie(model: Dictionary, temperament: String = "") -> Dictionary:
	var f: Dictionary = strategie(model).get("finance", {})
	var w := semaine(model)
	var fin := fin_saison(model)
	if fin <= w: return {}
	var mi := clampi(int(round(fin / 2.0)), w + 1, fin)
	var cash := float(f.get("cash", 0.0)) if nombre(f.get("cash")) else 0.0
	var prevu := float(f.get("finPrevue", f.get("baseForecast", cash))) if nombre(f.get("finPrevue", f.get("baseForecast"))) else cash
	var projete := cash + (prevu - cash) * float(mi - w) / float(maxi(1, fin - w))
	var part := {"prudent": 0.75, "bourru": 0.7, "ambitieux": 0.6, "jovial": 0.55}.get(temperament, 0.65) as float
	var pas := 50000.0 if projete >= 400000.0 else 10000.0
	var cible := floorf(maxf(0.0, projete * part) / pas) * pas
	if cible <= 0.0: mi = fin
	var tard := clampi(mi + maxi(4, int((fin - mi) / 2.0)), mi + 1, fin) if mi < fin else fin
	var moins := maxf(0.0, cible - maxf(pas, floorf(cible * 0.25 / pas) * pas))
	var unite := 10000.0 if pas >= 50000.0 else 5000.0
	var contre := floorf((cible + moins) * 0.5 / unite) * unite
	if contre <= moins or contre >= cible: contre = moins + floorf((cible - moins) * 0.5 / 1000.0) * 1000.0
	return {"cible": cible, "echeance": mi, "tard": tard, "moins": moins, "contre": contre}

## Victoires proposées par le président : trois paliers autour de la part de victoires que suppose le cap. Nombre de matchs
## de championnat du club cette saison (calendrier réel), sinon aller-retour de sa poule. {valeurs, echeance} ou {}.
static func offre_victoires(model: Dictionary) -> Dictionary:
	var w := semaine(model)
	var c := cap(model)
	var echeance := int(c.get("deadline", fin_saison(model))) if nombre(c.get("deadline")) else fin_saison(model)
	echeance = clampi(echeance, w + 1, maxi(w + 1, fin_saison(model)))
	if echeance > fin_saison(model): return {}
	var equipes := _equipes(model)
	var matchs := _matchs(model, echeance)
	if matchs <= 0: matchs = 2 * (equipes - 1) if equipes >= 4 else 0
	if matchs < 3: return {}
	var rang := int(c.get("target")) if nombre(c.get("target")) else int(ceil(equipes / 2.0)) if equipes > 0 else 0
	var part := 0.5 if equipes <= 1 or rang <= 0 else 0.78 - 0.52 * float(clampi(rang, 1, equipes) - 1) / float(maxi(1, equipes - 1))
	var milieu := clampi(int(round(matchs * part)), 2, matchs - 1)
	var ecart := maxi(2, int(round(matchs * 0.15)))
	var bas := maxi(1, milieu - ecart)
	var haut := mini(matchs, milieu + ecart)
	if bas == milieu or haut == milieu: return {}
	return {"valeurs": [bas, milieu, haut], "echeance": echeance}

static func _equipes(model: Dictionary) -> int:
	var own := str(model.get("club", {}).get("id", "")) if model.get("club") is Dictionary else ""
	for l: Variant in model.get("leagues", []) if model.get("leagues") is Array else []:
		if not l is Dictionary or not l.get("rows") is Array: continue
		for r: Variant in l.rows:
			if r is Dictionary and str(r.get("id", "")) == own: return (l.rows as Array).size()
	return 0

## Journées déjà jouées par le club ; -1 sans classement dans la projection.
static func _joues(model: Dictionary) -> int:
	var own := str(model.get("club", {}).get("id", "")) if model.get("club") is Dictionary else ""
	for l: Variant in model.get("leagues", []) if model.get("leagues") is Array else []:
		if not l is Dictionary or not l.get("rows") is Array: continue
		for r: Variant in l.rows:
			if r is Dictionary and str(r.get("id", "")) == own and nombre(r.get("played")): return int(r.played)
	return -1

static func _matchs(model: Dictionary, jusqua: int) -> int:
	var own := str(model.get("club", {}).get("id", "")) if model.get("club") is Dictionary else ""
	var saison: Variant = strategie(model).get("context", {}).get("season")
	var vus := {}
	for liste: Variant in [model.get("calendar", []), model.get("calendarPlanning", {}).get("fixtures", []) if model.get("calendarPlanning") is Dictionary else []]:
		if not liste is Array: continue
		for m: Variant in liste:
			if not m is Dictionary or not nombre(m.get("week")) or int(m.week) > jusqua: continue
			if m.has("season") and saison != null and str(m.season) != str(saison): continue
			var phase := str(m.get("phase", m.get("stage", "league")))
			if not phase in ["league", "", "regular", "championnat"]: continue
			var ids := []
			for cote in ["home", "away"]:
				var c: Variant = m.get(cote)
				ids.append(str(c.get("id", "")) if c is Dictionary else str(c))
			if not ids.has(own): continue
			vus[str(m.get("id", "%s:%s" % [m.week, ids]))] = true
	return vus.size()

# --- Humeurs (affichage seul) --------------------------------------------------------------------------------------

## Humeur de départ de chaque dirigeant, lue dans la situation réelle du club (confiance, comptes, classement).
static func humeurs_initiales(model: Dictionary, gens: Dictionary) -> Dictionary:
	var s := strategie(model)
	var f: Dictionary = s.get("finance", {})
	var trust: Variant = model.get("meta", {}).get("trust") if model.get("meta") is Dictionary else null
	var h := {}
	h["pres"] = "content" if not nombre(trust) or float(trust) >= 60.0 else "neutre" if float(trust) >= 40.0 else "mecontent"
	var cash: Variant = f.get("cash")
	var prevu: Variant = f.get("finPrevue", f.get("baseForecast"))
	if (nombre(cash) and float(cash) < 0.0) or (nombre(prevu) and float(prevu) < 0.0): h["tres"] = "mecontent"
	elif nombre(cash) and nombre(prevu) and float(prevu) < float(cash): h["tres"] = "neutre"
	else: h["tres"] = "neutre" if str(gens.get("tres", {}).get("temper", "")) in ["prudent", "bourru"] else "content"
	var fans: Variant = s.get("fans", {}).get("mood") if s.get("fans") is Dictionary else null
	h["com"] = "content" if not nombre(fans) or float(fans) >= 60.0 else "neutre" if float(fans) >= 40.0 else "mecontent"
	var c := cap(model)
	var rang: Variant = s.get("board", {}).get("metrics", {}).get("rank") if s.get("board", {}).get("metrics") is Dictionary else null
	if c.is_empty() or not nombre(rang) or int(rang) <= 0: h["ds"] = "content"
	else: h["ds"] = "content" if int(rang) <= int(c.target) else "neutre" if int(rang) <= int(c.target) + 2 else "mecontent"
	h["form"] = "content" if str(s.get("board", {}).get("priority", "")) in ["effectif", "stabilite"] else "neutre"
	for k: String in SIEGES:
		if str(gens.get(k, {}).get("temper", "")) == "bourru" and h[k] == "content": h[k] = "neutre"
	return h

# --- Contexte et nœuds de la discussion ----------------------------------------------------------------------------

## Tout ce que les répliques peuvent citer, et la clé d'empreinte de ce rendez-vous.
static func contexte(model: Dictionary, meeting: Dictionary) -> Dictionary:
	var gens := personnes(model)
	var seed: Variant = model.get("meta", {}).get("careerVariation", {}).get("seed") if model.get("meta") is Dictionary and model.get("meta").get("careerVariation") is Dictionary else null
	var ctx := {"model": model, "gens": gens, "cle": "%s|%s|%s|%s" % [str(seed) if seed != null else "0", str(strategie(model).get("context", {}).get("season", "")),
		str(semaine(model)), str(meeting.get("meetingId", meeting.get("id", "")))], "raison": str(meeting.get("reason", "")), "source": str(meeting.get("sourceKey", ""))}
	var club_id: Variant = model.get("club", {}).get("id") if model.get("club") is Dictionary else null
	ctx["visages"] = visages(gens, "%d" % int(club_id) if nombre(club_id) else str(club_id if club_id != null else ""))
	ctx["cash"] = offre_tresorerie(model, str(gens.tres.get("temper", "")))
	ctx["wins"] = offre_victoires(model)
	var c := cap(model)
	var club: Dictionary = model.get("club", {}) if model.get("club") is Dictionary else {}
	var t := int(c.get("target", 0)) if nombre(c.get("target")) else 0
	var metrics: Variant = strategie(model).get("board", {}).get("metrics", {})
	var rang: Variant = metrics.get("rank") if metrics is Dictionary else null
	# Avant la première journée, le classement ne veut rien dire : on n'annonce pas de rang.
	if _joues(model) == 0: rang = null
	var v := {"club": str(club.get("name", "")), "c_target": t}
	v["cap"] = "en tête" if t == 1 else "dans les %s premiers" % _mot(t) if t > 1 else ""
	v["cap_court"] = "la première place" if t == 1 else "le top %s" % _mot(t) if t > 1 else ""
	v["cap_court_maj"] = "La première place" if t == 1 else "Le top %s" % _mot(t) if t > 1 else ""
	v["n"] = _mot(t)
	v["n_maj"] = _mot(t).capitalize()
	v["rang"] = ("%s" % rang_mot(int(rang))) if nombre(rang) and int(rang) > 0 else ""
	v["rang_maj"] = v.rang
	v["rang_n"] = int(rang) if nombre(rang) else 0
	var o: Dictionary = ctx.cash
	if not o.is_empty():
		v["x"] = keur(o.cible)
		v["s"] = SemaineDate.echeance(model, int(o.echeance), true)
		v["l"] = keur(o.moins)
		v["m"] = keur(o.contre)
		v["s2"] = SemaineDate.echeance(model, int(o.tard), true)
	ctx["vars"] = v
	return ctx

static func remplir(texte: String, ctx: Dictionary, extra: Dictionary = {}) -> String:
	var v: Dictionary = ctx.get("vars", {}).duplicate()
	v.merge(extra, true)
	for k: String in v: texte = texte.replace("{" + k + "}", str(v[k]))
	return texte

static func replique(cle: String, ctx: Dictionary, sel: String = "", extra: Dictionary = {}) -> String:
	return remplir(str(choisir(REPLIQUES.get(cle, []), str(ctx.get("cle", "")) + "|" + cle + "|" + sel)), ctx, extra)

## Réactions d'un choix : [[siège, texte, humeur]]. Un dirigeant bourru durcit une réaction neutre.
static func reactions(cle: String, ctx: Dictionary, extra: Dictionary = {}) -> Array:
	var out: Array = []
	for r: Array in REACTIONS.get(cle, []):
		var siege := str(r[0])
		var humeur := str(r[2])
		if humeur == "neutre" and str(ctx.get("gens", {}).get(siege, {}).get("temper", "")) == "bourru": humeur = "mecontent"
		if humeur == "content" and str(ctx.get("gens", {}).get(siege, {}).get("temper", "")) == "jovial" and cle.begins_with("cash_moins"): humeur = "neutre"
		out.append([siege, remplir(str(choisir(r[1], str(ctx.get("cle", "")) + "|" + cle + "|" + siege)), ctx, extra), humeur])
	return out

## Ouverture du président selon le motif du rendez-vous (moteur : reason, sourceKey).
static func ouverture(ctx: Dictionary) -> String:
	var v: Dictionary = ctx.vars
	var sans_cap := str(v.get("cap", "")).is_empty()
	var raison := str(ctx.get("raison", ""))
	var source := str(ctx.get("source", ""))
	var rappel := "" if sans_cap else " " + replique("cap_rappel", ctx)
	if source.begins_with("board:objective:"):
		return replique("ouverture_tenu" if source.ends_with(":met") else "ouverture_manque", ctx) + rappel
	if source.begins_with("board:finance:"): return replique("ouverture_rouge", ctx) + rappel
	if source.begins_with("board:periodic:") or raison.begins_with("Faire le bilan"):
		if sans_cap: return replique("ouverture_point_sans_cap", ctx)
		if str(v.get("rang", "")).is_empty(): return replique("ouverture_point_sans_rang", ctx)
		return replique("ouverture_point_retard" if int(v.get("rang_n", 0)) > int(v.get("c_target", 0)) else "ouverture_point", ctx)
	return replique("ouverture_intro_sans_cap" if sans_cap else "ouverture_intro", ctx)

## Nœud de la discussion : {cle, qui, texte, sujet, colonnes, reponses:[{id, texte, icone, couleur, cout, action…, reactions}]}.
## `action` : "" (affichage seul), "priority" (key), "objective" (type, target, deadline), "project" (kind), "noeud" (aller).
static func noeud(cle: String, ctx: Dictionary) -> Dictionary:
	var model: Dictionary = ctx.model
	var v: Dictionary = ctx.vars
	var n := {"cle": cle, "sujet": SUJET_ETAPE.get(cle, 0), "colonnes": 1, "reponses": []}
	match cle:
		"cap":
			n.qui = "pres"
			n.texte = ouverture(ctx)
			var t := int(v.get("c_target", 0))
			var ok := "cap_ok_titre" if t == 1 else "cap_ok" if t > 1 else "cap_ok_libre"
			n.reponses = [_rep("ok", replique(ok, ctx), "check", Charte.GAIN, reactions("cap_ok", ctx))]
			# Viser plus haut n'a pas de sens quand le cap est la première place, ni quand l'équipe est derrière le cap.
			var derriere := str(ctx.get("source", "")).begins_with("board:periodic:") and t > 0 and int(v.get("rang_n", 0)) > t
			if t != 1 and not derriere: n.reponses.append(_rep("haut", replique("cap_haut", ctx), "arrow", Charte.DORE, reactions("cap_haut" if t > 0 else "cap_haut_sans_cap", ctx)))
			n.reponses.append(_rep("serre", replique("cap_serre", ctx), "warning", Charte.INTENSIF, reactions("cap_serre", ctx) if t > 0 else reactions("cap_serre", ctx).slice(1)))
		"prio":
			n.qui = "ds"
			var point := not str(ctx.get("raison", "")).begins_with("Prendre connaissance")
			n.texte = replique("prio_question_point" if point else "prio_question", ctx)
			n.colonnes = 4
			for k: String in PRIORITES:
				var p: Array = PRIORITES[k]
				var r := _rep(k, str(p[0]), str(p[1]), p[2], reactions("prio_" + k, ctx))
				r.action = "priority"
				r.key = k
				n.reponses.append(r)
		"cash", "cashNeg":
			var o: Dictionary = ctx.cash
			var neg := cle == "cashNeg"
			n.qui = "pres" if neg else "tres"
			n.texte = replique("cash_contre", ctx) if neg else replique("cash_demande_zero" if float(o.cible) <= 0.0 else "cash_demande", ctx)
			n.offre = [o.contre if neg else o.cible, o.echeance]
			var premier := float(o.contre if neg else o.cible)
			var r1 := _rep("ok", replique("cash_contre_ok" if neg else "cash_ok", ctx), "check", Charte.GAIN, reactions("cash_contre_ok" if neg else "cash_ok", ctx))
			_objectif(r1, "cash", premier, int(o.echeance))
			n.reponses.append(r1)
			if neg:
				var r2 := _rep("maintien", replique("cash_maintien", ctx), "money", Charte.MORAL, reactions("cash_maintien", ctx))
				_objectif(r2, "cash", float(o.moins), int(o.echeance))
				r2.humeurs = {"pres": "neutre"}
				n.reponses.append(r2)
			elif float(o.cible) > 0.0 and float(o.moins) < float(o.cible):
				var r2 := _rep("moins", replique("cash_moins", ctx), "money", Charte.MORAL, reactions("cash_moins", ctx))
				r2.action = "noeud"
				r2.aller = "cashNeg"
				n.reponses.append(r2)
			if int(o.tard) > int(o.echeance):
				var r3 := _rep("tard", replique("cash_contre_tard" if neg else "cash_tard", ctx), "calendar", Charte.CONFIANCE, reactions("cash_contre_tard" if neg else "cash_tard", ctx))
				_objectif(r3, "cash", premier, int(o.tard))
				n.reponses.append(r3)
		"wins":
			n.qui = "pres"
			n.texte = replique("wins_question", ctx)
			n.colonnes = 3
			var o: Dictionary = ctx.wins
			var noms := ["wins_bas", "wins_milieu", "wins_haut"]
			for i in 3:
				var val := int(o.valeurs[i])
				var r := _rep(str(val), "%d victoires" % val, "trophy", Charte.GAIN, reactions(noms[i], ctx))
				_objectif(r, "wins", float(val), int(o.echeance))
				n.reponses.append(r)
		"proj":
			n.qui = "ds"
			n.texte = replique("proj_question", ctx)
			n.colonnes = 2
			for p: Dictionary in projets_ouverts(model):
				var id := str(p.id)
				var d: Array = PROJETS[id]
				var r := _rep(id, str(d[0]), str(d[1]), d[2], reactions("proj_" + id, ctx, {"c": keur(p.cost)}))
				r.cout = keur(p.cost)
				r.action = "project"
				r.kind = id
				r.actif = abordable(model, p)
				n.reponses.append(r)
			n.reponses.append(_rep("rien", replique("proj_rien", ctx), "fermer", Charte.PERTE, reactions("proj_rien", ctx)))
		"fin":
			n.qui = "pres"
			n.texte = replique("fin_saison" if fin_saison(model) - semaine(model) < 4 else "fin", ctx)
	return n

static func _rep(id: String, texte: String, icone: String, couleur: Color, reac: Array) -> Dictionary:
	return {"id": id, "texte": texte, "icone": icone, "couleur": couleur, "reactions": reac, "action": "", "actif": true}

static func _objectif(r: Dictionary, type: String, cible: float, echeance: int) -> void:
	r.action = "objective"
	r.type = type
	r.target = cible
	r.deadline = echeance

## Étape suivante après `cle` dans la liste des étapes de ce rendez-vous (cashNeg revient dans le fil après « cash »).
static func suivante(etapes_liste: Array, cle: String) -> String:
	var base := "cash" if cle == "cashNeg" else cle
	var i := etapes_liste.find(base)
	return str(etapes_liste[i + 1]) if i >= 0 and i + 1 < etapes_liste.size() else "fin"
