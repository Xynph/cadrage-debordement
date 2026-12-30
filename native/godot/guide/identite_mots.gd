extends RefCounted
## Ce que le manager a choisi à la création, redit par Gabi (vestiaire) et par la presse (première question de la
## conférence d'arrivée). Affichage seul : rien n'est écrit, la carrière est la même au bit près.
## Seuls des choix sûrs sont repris : club de cœur dit, passé ou caractère différents des valeurs d'office de la
## fiche (le moteur ne garde pas la trace d'un clic sur la valeur d'office).

## Postes du moteur (1 à 9) : [masculin, féminin].
const POSTES := {1: ["pilier", "pilière"], 2: ["talonneur", "talonneuse"], 3: ["deuxième ligne", "deuxième ligne"],
	4: ["troisième ligne", "troisième ligne"], 5: ["demi de mêlée", "demie de mêlée"], 6: ["ouvreur", "ouvreuse"],
	7: ["centre", "centre"], 8: ["ailier", "ailière"], 9: ["arrière", "arrière"]}
const Carriere = preload("res://ui/immersive08/reception_memoire.gd")
## Tournures déjà servies, d'une carrière à l'autre du même profil (à part de la sauvegarde).
const FICHIER := "mots-creation.json"
const GARDEES := 40
const FAITS := ["passe", "coeur", "caractere"]
const METIERS := {"formateur": ["formateur", "formatrice"], "preparateur": ["préparateur physique", "préparatrice physique"],
	"analyste": ["analyste", "analyste"]}
const CARACTERES := {"passionne": ["passionné", "passionnée"], "methodique": ["méthodique", "méthodique"], "franc": ["franc", "franche"]}

static func _identite(modele: Dictionary) -> Dictionary:
	var meta: Variant = modele.get("meta")
	var id: Variant = meta.get("identiteManager") if meta is Dictionary else null
	return id if id is Dictionary else {}

static func _rang(identite: Dictionary) -> int:
	return 1 if str(identite.get("genre", "")) == "f" else 0

## « pilier international », « demie de mêlée chez les amateurs », « formatrice » ; "" si c'est le passé d'office.
static func passe(identite: Dictionary) -> String:
	var g := _rang(identite)
	var p := str(identite.get("passe", ""))
	if METIERS.has(p): return METIERS[p][g]
	var numero := int(identite.get("poste", 0)) if identite.get("poste") != null else 0
	if not POSTES.has(numero) or (p == "pro" and numero == 5): return ""
	var poste: String = POSTES[numero][g]
	match p:
		"international": return poste + (" internationale" if g == 1 and numero != 3 and numero != 4 else " international")
		"amateur": return poste + " chez les amateurs"
		"pro": return poste + " chez les pros"
	return ""

static func caractere(identite: Dictionary) -> String:
	var c := str(identite.get("caractere", ""))
	return CARACTERES[c][_rang(identite)] if CARACTERES.has(c) else ""

## Club de cœur : {"ici": true} quand c'est le club dirigé, {"nom": …} sinon ; {} sans choix ou club inconnu.
static func coeur(modele: Dictionary) -> Dictionary:
	var id: Variant = _identite(modele).get("clubCoeur")
	if not (id is int or id is float): return {}
	var club: Dictionary = modele.get("club", {}) if modele.get("club") is Dictionary else {}
	if int(club.get("id", -1)) == int(id): return {"ici": true}
	var meta: Dictionary = modele.get("meta", {})
	var listes: Array = [meta.get("catalogue", [])]
	for ligue: Variant in modele.get("leagues", []):
		if ligue is Dictionary: listes.append(ligue.get("rows", []))
	for liste: Variant in listes:
		for c: Variant in (liste if liste is Array else []):
			if c is Dictionary and int(c.get("id", -1)) == int(id) and not str(c.get("name", "")).is_empty(): return {"nom": str(c.name)}
	return {}

## Tournures. Gabi tutoie, le journaliste vouvoie. %p = passé, %c = club, %t = caractère, %e = accord.
const SALUTS := ["Ah, te voilà ! Moi c’est Gabi, ton adjoint.", "Salut ! Gabi, ton adjoint. Je t’attendais.",
	"Entre, entre. Moi c’est Gabi, ton adjoint.", "Te voilà enfin. Gabi, ton adjoint.",
	"Bienvenue au vestiaire. Moi c’est Gabi, ton adjoint.", "Fais pas attention à l’odeur. Gabi, ton adjoint."]
const ENTREES := ["Pose ton sac. ", "Prends un banc. ", "Assieds-toi deux minutes. ", "Je te fais le point. ",
	"Droit au but. ", "Le café attendra. "]
const GABI := {
	"passe": ["%u ancien%e %p dans mon vestiaire, ça me plaît.", "Alors comme ça, tu as été %p ? Les gars vont vouloir des histoires.",
		"J’ai lu ta fiche : ancien%e %p. Ça me va très bien.", "Tu as été %p : on va pouvoir parler métier.",
		"Ancien%e %p, hein ? On a des choses à se dire.", "Il paraît que j’ai pour patron%n un%e ancien%e %p. Parfait."],
	"ici": ["Et te voilà dans ton club de cœur.", "Ton club de cœur, rien que ça. Profite, puis au travail.",
		"Je sais ce que ce maillot représente pour toi.", "Diriger le club qu’on aime, ça n’arrive pas à tout le monde.",
		"Ici, c’est ton club de cœur. Moi aussi, ça me fait plaisir."],
	"ailleurs": ["Ton club de cœur, c’est %c, je sais.", "Un faible pour %c ? On n’en parlera pas trop fort.",
		"%c dans le cœur, notre écusson sur la veste : ça me va.", "Tu aimes %c. Le jour du match, tu oublies.",
		"Garde une pensée pour %c, mais ta tête, je la veux ici."],
	"caractere": ["%T, paraît-il ? Tant mieux.", "On me dit que tu es %t. Ça peut servir ici.",
		"%T : c’est le mot qu’on m’a donné sur toi.", "Reste %t, le reste, on le fera à deux.",
		"Alors tu es %t ? Je note."],
}
const PRESSE := {
	"passe": ["Vous avez été %p.", "Ancien%e %p, vous voici sur le banc.", "Votre fiche le dit : ancien%e %p.",
		"Vous avez d’abord été %p, vous voilà à la tête d’un groupe.", "Avant ce banc, vous avez été %p.",
		"%P hier, aux commandes aujourd’hui."],
	"ici": ["C’est votre club de cœur.", "Vous prenez en main le club que vous aimez.", "Voici donc votre club de cœur.",
		"Diriger son club de cœur, ce n’est pas rien.", "On vous sait très attaché%e à ces couleurs.",
		"Ce club avait déjà votre cœur, vous avez maintenant ses clés."],
	"ailleurs": ["On vous sait attaché%e à %c.", "Votre cœur penche pour %c, ce n’est pas un secret.", "%c reste votre club de cœur.",
		"Votre club de cœur s’appelle %c, et vous voici ici.", "On note votre attachement à %c.",
		"Vous aimez %c, et c’est ici que vous travaillez."],
	"caractere": ["On vous dit %t.", "Il paraît que vous êtes %t.", "Votre réputation vous précède : %t.",
		"%T : le mot revient à votre sujet.", "Ceux qui vous connaissent vous disent %t.", "Vous vous décrivez comme %t."],
}

static func _cle(modele: Dictionary) -> String:
	var cle := Carriere.cle_carriere(modele)
	return cle if not cle.is_empty() else JSON.stringify(_identite(modele))

## Rang de tournure pour cette carrière et cet usage : le même à chaque relecture ; une nouvelle carrière du profil ne
## reprend pas une tournure tant que les autres n'ont pas servi, ni deux fois de suite. Sans dossier : l'empreinte seule.
static func rang(dossier: String, cle: String, usage: String, total: int) -> int:
	var empreinte := absi(hash(cle + "|" + usage))
	if dossier.is_empty() or (OS.has_feature("editor") and OS.get_environment("CD_GODOT_DATA_DIR").is_empty()): return empreinte % total
	var chemin := dossier.path_join(FICHIER)
	var lu: Variant = JSON.parse_string(FileAccess.get_file_as_string(chemin)) if FileAccess.file_exists(chemin) else null
	var memoire: Dictionary = lu if lu is Dictionary and lu.get("carrieres") is Dictionary and lu.get("servies") is Dictionary else {"carrieres": {}, "servies": {}}
	var carriere: Dictionary = memoire.carrieres.get(cle, {}) if memoire.carrieres.get(cle, {}) is Dictionary else {}
	if carriere.has(usage): return int(carriere[usage]) % total
	var servies: Array = (memoire.servies.get(usage, []) as Array).map(func(n: Variant): return int(n)) if memoire.servies.get(usage, []) is Array else []
	var libres: Array = range(total).filter(func(n: int): return not servies.has(n))
	if libres.is_empty():
		var derniere: int = servies.back()
		servies = []
		libres = range(total).filter(func(n: int): return n != derniere)
	var choix: int = libres[empreinte % libres.size()]
	servies.append(choix)
	memoire.servies[usage] = servies
	carriere[usage] = choix
	memoire.carrieres[cle] = carriere
	while memoire.carrieres.size() > GARDEES: memoire.carrieres.erase(memoire.carrieres.keys()[0])
	var sortie := FileAccess.open(chemin, FileAccess.WRITE)
	if sortie != null:
		sortie.store_string(JSON.stringify(memoire, "", false))
		sortie.close()
	return choix

## Faits dont on peut parler pour cette carrière.
static func _faits(modele: Dictionary) -> Array:
	var identite := _identite(modele)
	var faits: Array = []
	if not passe(identite).is_empty(): faits.append("passe")
	if not coeur(modele).is_empty(): faits.append("coeur")
	if not caractere(identite).is_empty(): faits.append("caractere")
	return faits

## Le fait dont parle Gabi ou la presse : il tourne d'une carrière à l'autre ; `sauf` évite de redire le même.
static func _fait(modele: Dictionary, dossier: String, usage: String, sauf: String = "") -> String:
	var possibles := _faits(modele)
	if possibles.size() > 1: possibles.erase(sauf)
	if possibles.is_empty(): return ""
	var depart := rang(dossier, _cle(modele), usage, FAITS.size())
	for i in FAITS.size():
		var fait: String = FAITS[(depart + i) % FAITS.size()]
		if possibles.has(fait): return fait
	return ""

static func _phrase(banque: Dictionary, modele: Dictionary, fait: String, dossier: String, usage: String) -> String:
	if fait.is_empty(): return ""
	var identite := _identite(modele)
	var club := coeur(modele)
	var famille := fait
	if fait == "coeur": famille = "ici" if club.has("ici") else "ailleurs"
	var tournures: Array = banque[famille]
	var femme := _rang(identite) == 1
	var avant := passe(identite)
	var trait_dit := caractere(identite)
	return str(tournures[rang(dossier, _cle(modele), usage + famille, tournures.size())]) \
		.replace("%u", "Une" if femme else "Un").replace("%e", "e" if femme else "").replace("%n", "ne" if femme else "") \
		.replace("%P", avant.left(1).to_upper() + avant.substr(1)).replace("%p", avant) \
		.replace("%T", trait_dit.left(1).to_upper() + trait_dit.substr(1)).replace("%t", trait_dit) \
		.replace("%c", str(club.get("nom", "")))

## Phrase de Gabi sur un choix de la création ; "" sans rien à dire.
static func gabi(modele: Dictionary, dossier: String = "") -> String:
	return _phrase(GABI, modele, _fait(modele, dossier, "fait_gabi"), dossier, "gabi_")

## Amorce de la première question, sur un autre fait que Gabi quand le manager en a choisi plusieurs.
static func presse(modele: Dictionary, dossier: String = "") -> String:
	return _phrase(PRESSE, modele, _fait(modele, dossier, "fait_presse", _fait(modele, dossier, "fait_gabi")), dossier, "presse_")

static func salut(modele: Dictionary, dossier: String = "") -> String:
	return SALUTS[rang(dossier, _cle(modele), "salut", SALUTS.size())]

static func entree(modele: Dictionary, dossier: String = "") -> String:
	return ENTREES[rang(dossier, _cle(modele), "entree", ENTREES.size())]

## Arrivée au club quand le vestiaire n'a pas lieu (carrières suivantes) : la bulle de Gabi au bandeau.
const ARRIVEES := ["Te voilà dans la maison.", "Nouveau banc, même adjoint.", "Bienvenue chez nous.", "C’est parti pour une nouvelle histoire.",
	"Content de te voir arriver.", "Les clés sont à toi."]
const REPERES := ["Ton avis de moi, c’est un clic sur ma tête.", "Au Bureau, c’est chez moi.", "Un doute ? Clique sur ma tête.",
	"Je suis là-haut, dans le bandeau.", "Passe me voir au Bureau.", "Quand tu veux mon avis, clique sur ma tête."]

static func arrivee(modele: Dictionary, dossier: String = "") -> String:
	var toi := gabi(modele, dossier)
	var cle := _cle(modele)
	return "%s %s%s" % [ARRIVEES[rang(dossier, cle, "arrivee", ARRIVEES.size())], toi + " " if not toi.is_empty() else "",
		REPERES[rang(dossier, cle, "repere", REPERES.size())]]
