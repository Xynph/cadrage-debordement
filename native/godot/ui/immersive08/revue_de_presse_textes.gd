extends RefCounted
## Revue de presse, morceau « textes de nos matchs » (30/12/2026) : titres, chapeaux, seconds faits et citations par sujet.
## {N} notre club, {O} l'adversaire, {S} le score (nous d'abord), {J} le joueur, {j} son nom de famille, {n} le chiffre du fait.
## « v » victoire, « d » défaite, « n » nul, « x » toutes issues. Une phrase ne dit que ce que le fait prouve (revue_de_presse_joueurs.gd).
## Le sujet « simple » n'a pas de banque ici : ses titres et chapeaux sont ceux du résultat (revue_de_presse_donnees.gd).

const TITRES := {
	"simple": {"x": ["résultat"]},
	"adieux": {"x": ["{j} dit au revoir à son public", "Le dernier salut de {j}", "Merci {j}", "{j}, un dernier tour de terrain", "Le public de {N} a salué {j}"]},
	"premier_essai": {
		"v": ["Le premier essai de {j}", "{j} ouvre son compteur face à {O}", "Un premier essai et une victoire pour {j}", "{j}, le jour du premier essai", "Formé au club, {j} marque enfin"],
		"x": ["Le premier essai de {j} n'a pas suffi", "{j} marque, {N} ne gagne pas", "{j} gardera au moins son premier essai", "Premier essai pour {j}, regrets pour {N}"]},
	"debut": {
		"v": ["{j} lancé, {N} vainqueur", "{j} débute par une victoire", "{N} lance {j} face à {O}", "Le jeune {j} dans le grand bain", "{j}, une première gagnante"],
		"x": ["{N} lance {j} dans un match compliqué", "{j} découvre le haut niveau à la dure", "Le jeune {j} dans le grand bain", "Une première sans victoire pour {j}"]},
	"titulaire": {
		"v": ["Première titularisation et victoire pour {j}", "{j} titulaire pour la première fois, {N} gagne", "{j} gagne ses galons", "{N} donne sa chance à {j}"],
		"x": ["Première titularisation amère pour {j}", "{j}, titulaire pour la première fois un jour sans", "{j} gagne ses galons, pas le match", "{N} donne sa chance à {j}, sans victoire"]},
	"derby": {
		"v": ["Le derby est pour {N}", "{N} remporte son derby ({S})", "Derby : {O} plie devant {N}", "{N} fait taire {O}", "{N} gagne le match à ne pas perdre"],
		"d": ["Le derby échappe à {N}", "{O} s'offre le derby ({S})", "Derby perdu, {N} fait grise mine", "Un derby qui laissera des traces à {N}"],
		"n": ["Derby : match nul entre {N} et {O}", "Un derby sans vainqueur ({S})", "Un nul de derby entre {N} et {O}", "Le derby ne choisit pas : {S}"]},
	"triple": {
		"v": ["{j}, {n} essais à lui tout seul", "{O} n'a jamais arrêté {j}", "{n} essais : le récital de {j}", "{j} a croqué {O}"],
		"x": ["{n} essais de {j}, et pas de victoire", "{j} marque {n} fois pour rien", "{j} ne méritait pas ça", "Le paradoxe {j} : {n} essais sans gagner"]},
	"double": {
		"v": ["Doublé de {j}, {N} s'impose", "{j} frappe deux fois", "Deux essais signés {j}", "{j} fait mal à {O}", "{O} puni deux fois par {j}", "Avec un doublé, {j} porte {N}", "{j} par deux fois, {N} au bout", "Le bel après-match de {j}, double marqueur"],
		"x": ["Le doublé de {j} ne suffit pas", "{j} marque deux fois, {N} reste à quai", "Deux essais de {j} et des regrets", "{j} n'a pas été payé de son doublé", "Malgré {j}, {N} ne passe pas"]},
	"serie_marqueur": {
		"v": ["{j} marque encore", "{j} ne s'arrête plus", "{n} matchs de suite avec un essai pour {j}", "{j}, l'habitude de marquer", "Encore {j}"],
		"x": ["{j} marque encore, mais {N} coince", "La série de {j} continue, pas celle de {N}", "{j} marque toujours, sans victoire cette fois", "{n} matchs de suite avec un essai : {j} est bien seul"]},
	"jalon_essais": {
		"v": ["{n} essais cette saison pour {j}", "{j} en est à {n} essais", "Le compteur de {j} affiche {n} essais", "{j}, déjà {n} essais"],
		"x": ["{j} arrive à {n} essais, {N} s'arrête là", "{n} essais pour {j}, aucun sourire", "Le compteur de {j} tourne, pas celui de {N}", "{j}, {n} essais et un goût amer"]},
	"recrue": {
		"v": ["Première réussie pour {j}", "{j} étrenne son maillot par une victoire", "{j} commence bien avec {N}", "La recrue {j} déjà gagnante"],
		"x": ["Première manquée pour {j}", "{j} découvre {N} un jour sans", "Une première difficile pour la recrue {j}", "{j} attendra pour fêter son arrivée"]},
	"retour": {
		"v": ["{j} est de retour, {N} gagne", "Le retour de {j}", "{j} retrouve le terrain et la victoire", "Fin de l'attente pour {j}"],
		"x": ["{j} revient, la victoire attendra", "Le retour de {j}, seule bonne nouvelle", "{j} retrouve le terrain, pas la victoire", "{N} récupère {j}, pas le résultat"]},
	"homme": {
		"v": ["{j}, patron du match", "{j} au-dessus du lot face à {O}", "{N} peut dire merci à {j}", "Le match de {j}", "{j} a pris {O} de haut", "Sur le terrain, il y avait surtout {j}", "{j} a choisi son jour", "La partition de {j}"],
		"x": ["{j} surnage, {N} coule", "Le meilleur s'appelait {j}, le vainqueur {O}", "{j} n'a rien à se reprocher", "Homme du match, {j} rentre pourtant déçu", "{j} trop seul face à {O}"],
		"n": ["{j}, le meilleur d'un match nul", "{j} a tenu {N} debout", "Un nul, et un grand {j}", "{j} méritait un vainqueur"]},
	"buteur": {
		"v": ["Le pied de {j} fait le travail", "{j} : {n} points au pied", "{j}, la botte sûre", "{N} s'en remet à la botte de {j}", "{j} règle la mire", "Au pied, {j} a tout pour plaire", "{n} points au pied, signé {j}", "La botte de {j} fait plier {O}"],
		"x": ["Les {n} points de {j} n'ont pas suffi", "{j} a tenu {N} au pied", "La botte de {j} ne fait pas tout", "{j} vise juste, {N} non", "{n} points au pied de {j}, et des regrets"]},
	"plaqueur": {
		"v": ["{j}, {n} plaquages et une victoire", "{O} s'est cogné à {j}", "{j}, l'homme de l'ombre", "{j} a fermé la porte", "Le mur s'appelle {j}", "{n} plaquages : le sale boulot de {j}", "{j} a tout plaqué", "Dans le combat, {j} a répondu"],
		"x": ["{j} a tout donné en défense", "Les {n} plaquages de {j} n'y ont rien fait", "{j} a colmaté, {N} a cédé", "{j}, {n} plaquages dans la défaite", "Le courage de {j} n'a pas suffi"],
		"n": ["{j}, {n} plaquages pour un nul", "{j} a tenu la baraque", "Un nul arraché à la force de {j}", "{j} n'a rien lâché"]},
	"percees": {
		"v": ["{j} a mangé du terrain", "{j}, {n} mètres ballon en main", "Insaisissable {j}", "{O} court encore après {j}", "{j} a mis les gaz", "{n} mètres pour {j}, la victoire pour {N}", "Personne n'a rattrapé {j}", "Avec {j}, {N} avance"],
		"x": ["{j} a couru pour deux", "{n} mètres de {j}, et pas de victoire", "{j} avançait, {N} reculait", "{j} n'a pas compté ses mètres", "Les courses de {j} restent sans récompense"]},
	"serie_v": {"v": ["{n} victoires de suite : {N} sur sa lancée", "{N} enchaîne ({S})", "{N} ne perd plus le fil", "Et de {n} pour {N}", "{N} prend goût à la victoire", "Rien n'arrête {N} en ce moment"]},
	"serie_d": {"d": ["{n} défaites de suite, {N} s'enfonce", "{N} n'y arrive plus", "{N} cherche la sortie", "{N} replonge face à {O} ({S})", "Encore raté pour {N}"]},
	"fin_serie_noire": {"v": ["{N} relève enfin la tête", "{N} respire", "Fin de la série noire pour {N}", "{N} avait oublié ce goût-là"]},
	"premiere_victoire": {"v": ["{N} tient enfin sa première victoire", "La première de la saison pour {N}", "{N} débloque son compteur", "{N} a fini d'attendre"]},
	"revanche": {"v": ["{N} prend sa revanche sur {O}", "{N} rend la monnaie à {O}", "{O} battu, {N} vengé", "{N} remet les pendules à l'heure face à {O}"]},
	"etanche": {"v": ["{N} garde son en-but fermé à clé", "{O} n'a pas vu l'en-but", "Pas un essai pour {O}", "{N}, défense de fer"]},
	"record_points": {"v": ["{N} n'avait jamais autant marqué cette saison", "{N} bat son record de la saison ({S})", "{N} n'a jamais été aussi prolifique", "Le plus gros score de la saison pour {N}"]},
	"invaincu": {"v": ["Personne ne gagne chez {N}", "{N} toujours maître chez lui", "À domicile, {N} ne cède rien", "{N} intraitable à la maison"]},
	"tribune": {
		"v": ["{N} gagne devant son plus grand public", "La tribune et la victoire pour {N}", "{n} spectateurs et un sourire", "Du monde et des points pour {N}"],
		"x": ["{N} déçoit son plus grand public", "Beaucoup de monde, pas de victoire", "{n} spectateurs et une déception", "La fête était prête, pas {N}"]},
}

## Première phrase du chapeau : le fait et le score.
const CHAPOS := {
	"adieux": {"x": ["{J} jouait contre {O} son dernier match de la saison à domicile avant son départ ({S}).", "Un {S} contre {O}, et surtout les au revoir de {J} à son stade.", "Le résultat ({S} contre {O}) passait presque après : {J} disait au revoir au public.", "Contre {O} ({S}), les regards étaient pour {J}, sur le départ."]},
	"premier_essai": {"x": ["{J}, formé au club, a inscrit son premier essai chez les grands contre {O} ({S}).", "Il l'attendait : {J} a marqué son premier essai avec {N} face à {O} ({S}).", "Score final {S} contre {O}, et une première ligne au compteur de {J}, enfant du centre.", "{S} contre {O} : ce match restera celui du premier essai de {J}."]},
	"debut": {"x": ["{J}, formé au club, a disputé contre {O} son premier match avec l'équipe première ({S}).", "Le centre de formation de {N} a fourni un nouveau visage : {J}, lancé contre {O} ({S}).", "{S} contre {O}, et un baptême : celui du jeune {J}.", "On connaissait {J} chez les jeunes ; le voilà en équipe première, contre {O} ({S})."]},
	"titulaire": {"x": ["{J}, formé au club, a débuté contre {O} son premier match comme titulaire ({S}).", "{S} contre {O}, et le nom de {J} dans le quinze de départ pour la première fois.", "Du banc au quinze de départ : {J}, enfant du club, a été titulaire contre {O} ({S}).", "{N} a fait confiance au jeune {J} dès le coup d'envoi contre {O}, une première ({S})."]},
	"derby": {
		"v": ["{N} a battu {O} {S} dans un match que tout le monde avait coché.", "Le rival est battu : {N} s'impose {S} contre {O}.", "Un derby se gagne, dit-on. {N} l'a gagné, {S}.", "{S} contre {O} : les supporters de {N} vont en parler longtemps."],
		"d": ["{O} repart avec le derby : {S} contre {N}.", "{N} s'incline {S} contre son rival {O}.", "Perdre fait mal, perdre contre {O} un peu plus ({S}).", "{S} : le derby a choisi {O}."],
		"n": ["{N} et {O} se quittent sur un {S} qui prolonge la querelle.", "Personne n'aura le dernier mot : {S} entre {N} et {O}.", "{S} : le derby attendra le match suivant pour choisir.", "Pas de vainqueur entre rivaux : {N} et {O} font {S}."]},
	"triple": {"x": ["{J} a aplati {n} fois contre {O} ({S}).", "{n} essais dans le même match : {J} a marqué la rencontre contre {O} ({S}).", "On retiendra un nom de ce {S} contre {O} : {J}, {n} essais.", "Contre {O} ({S}), {J} a inscrit {n} essais."]},
	"double": {
		"v": ["Deux essais de {J} et {N} bat {O} {S}.", "{N} s'impose {S} contre {O}, avec un {J} deux fois à la conclusion.", "{J} a marqué deux fois dans la victoire contre {O} ({S}).", "{O} a encaissé deux essais du même homme, {J}, et s'incline ({S}).", "Un doublé, une victoire : {J} et {N} repartent contents ({S} contre {O}).", "{S} contre {O} : {J} a franchi la ligne à deux reprises.", "Buteur d'essais du jour, {J} a frappé deux fois contre {O} ({S}).", "Il fallait surveiller {J}. {O} l'a laissé marquer deux fois ({S})."],
		"x": ["{J} a marqué deux essais, mais {N} n'a pas battu {O} ({S}).", "Deux essais de {J} n'ont pas fait une victoire contre {O} ({S}).", "{S} contre {O} : {J} a fait sa part, deux fois.", "Double marqueur, {J} quitte pourtant le terrain sans victoire ({S}).", "{N} pouvait compter sur {J}, deux essais ; pas sur le résultat ({S} contre {O})."]},
	"serie_marqueur": {"x": ["{J} a marqué lors de ses {n} derniers matchs, {O} compris ({S}).", "Un essai de plus : {J} reste sur {n} matchs de suite en marquant ({S} contre {O}).", "{S} contre {O}, et {J} encore à la marque, pour la {n}e fois d'affilée.", "{n} matchs, et au moins un essai à chaque fois : {J} n'a pas épargné {O} non plus ({S})."]},
	"jalon_essais": {"x": ["{J} porte son total à {n} essais cette saison après ce {S} contre {O}.", "Contre {O} ({S}), {J} a atteint les {n} essais dans la saison.", "{n} essais en {m} : voilà où en est {J} après {O} ({S}).", "{S} contre {O}, et un chiffre pour {J} : {n} essais depuis le début de la saison."]},
	"recrue": {"x": ["Recruté cette saison, {J} a joué contre {O} son premier match avec {N} ({S}).", "{S} contre {O} : la première de {J} sous ses nouvelles couleurs.", "{J} a porté pour la première fois le maillot de {N}, contre {O} ({S}).", "Nouveau venu, {J} a fait connaissance avec {N} en match, contre {O} ({S})."]},
	"retour": {"x": ["Après {n} semaines d'absence, {J} a rejoué contre {O} ({S}).", "{J} n'avait plus joué depuis sa blessure : {n} semaines plus tard, le revoilà ({S} contre {O}).", "{S} contre {O}, et un revenant sur la pelouse : {J}, absent {n} semaines.", "L'infirmerie rend {J} après {n} semaines ; il a joué contre {O} ({S})."]},
	"homme": {
		"v": ["Élu homme du match, {J} a porté {N} contre {O} ({S}).", "{N} bat {O} {S}, et {J} repart avec le trophée d'homme du match.", "{J} a rendu la meilleure copie de la victoire contre {O} ({S}).", "Personne n'a fait mieux que {J} contre {O} ({S}).", "{S} contre {O} : la victoire est à {N}, la vedette est {J}.", "Un homme du match incontestable, {J}, et un succès {S} contre {O}.", "Il y a des jours où tout réussit. {J} en a eu un contre {O} ({S}).", "{O} battu {S} : à {N}, on cite d'abord {J}."],
		"x": ["{N} s'incline contre {O} ({S}), mais l'homme du match est {J}.", "Meilleur joueur du match, {J} n'a pas empêché {O} de gagner ({S}).", "{S} : {O} gagne, {J} garde le trophée d'homme du match.", "Le trophée d'homme du match pour {J}, la victoire pour {O} ({S}).", "{J} a été le meilleur sur la pelouse contre {O}. Le tableau dit pourtant {S}."],
		"n": ["Match nul contre {O} ({S}), et {J} élu homme du match.", "Ni vainqueur ni vaincu ({S}), mais un homme du match : {J}.", "{S} contre {O} : {J} a été le meilleur sur la pelouse.", "{J}, homme du match, a dû se contenter d'un nul contre {O} ({S})."]},
	"buteur": {
		"v": ["{J} a inscrit {n} points au pied dans la victoire contre {O} ({S}).", "{N} bat {O} {S}, dont {n} points au pied de {J}.", "Quand {J} arme, le tableau tourne : {n} points au pied contre {O} ({S}).", "{S} contre {O}, et {n} points tombés du pied de {J}.", "{O} n'a rien pu contre la botte de {J} : {n} points ({S}).", "Transformations et pénalités : {J} a rapporté {n} points contre {O} ({S}).", "Une victoire {S} contre {O}, et un buteur précieux : {J}, {n} points.", "{J} a réglé ses tirs contre {O} : {n} points au pied, {S} à la fin."],
		"x": ["{J} a inscrit {n} points au pied, sans faire gagner {N} contre {O} ({S}).", "{S} contre {O}, malgré {n} points au pied de {J}.", "{N} a vécu du pied de {J} contre {O} : {n} points, pas la victoire ({S}).", "{n} points au pied : {J} a répondu présent, pas le résultat ({S} contre {O}).", "Le buteur {J} a pris {n} points contre {O}. Il en fallait davantage ({S})."]},
	"plaqueur": {"x": ["{J} a réussi {n} plaquages contre {O} ({S}).", "{n} plaquages : {J} a passé son match à arrêter {O} ({S}).", "{S} contre {O}, et un travailleur à saluer : {J}, {n} plaquages.", "{N} a pu s'appuyer sur {J} en défense contre {O} : {n} plaquages ({S}).", "On parle peu des plaqueurs. {J} en a pourtant réussi {n} contre {O} ({S}).", "{O} a retrouvé {J} sur sa route {n} fois ({S}).", "Le match de {N} contre {O} ({S}) se lit aussi dans les {n} plaquages de {J}.", "Du travail, encore du travail : {n} plaquages pour {J} contre {O} ({S})."]},
	"percees": {"x": ["{J} a gagné {n} mètres ballon en main contre {O} ({S}).", "{n} mètres : {J} a promené le ballon contre {O} ({S}).", "{S} contre {O}, et {n} mètres parcourus par {J} balle en main.", "Donnez-lui le ballon, il avance : {n} mètres pour {J} contre {O} ({S}).", "La défense de {O} a vu passer {J} : {n} mètres gagnés ({S}).", "Quand {N} a avancé contre {O}, {J} n'était jamais loin : {n} mètres pour lui ({S}).", "{J} a mis {N} dans l'avancée contre {O}, {n} mètres au compteur ({S}).", "Ballon sous le bras, {J} a gagné {n} mètres contre {O} ({S})."]},
	"serie_v": {"v": ["{N} bat {O} {S} et compte désormais {n} victoires de suite.", "La série continue : {n} victoires consécutives pour {N}, après ce {S} contre {O}.", "{O} aussi y est passé ({S}) : {N} reste sur {n} succès de rang.", "Depuis {n} matchs, {N} ne fait que gagner. {O} n'y a rien changé ({S}).", "{S} contre {O}, et un compteur qui grimpe : {n} victoires d'affilée."]},
	"serie_d": {"d": ["{N} s'incline {S} contre {O} : c'est la défaite de trop, {n} de suite.", "Battu par {O} ({S}), {N} reste sur {n} défaites consécutives.", "Les semaines passent, les défaites aussi : {n} de rang pour {N}, après ce {S} contre {O}.", "{S} contre {O} : {N} n'a plus gagné ni fait nul depuis {n} matchs.", "{n} matchs, {n} défaites : {N} n'a pas trouvé le remède contre {O} ({S})."]},
	"fin_serie_noire": {"v": ["Après {n} défaites de suite, {N} a battu {O} {S}.", "{N} restait sur {n} défaites ; {O} en a fait les frais ({S}).", "Il a fallu attendre {O} pour voir {N} regagner, après {n} revers ({S}).", "{S} contre {O} : les {n} défaites de suite sont derrière {N}."]},
	"premiere_victoire": {"v": ["{N} a battu {O} {S} : c'est sa première victoire de la saison.", "Il aura fallu {t} : {N} gagne enfin, contre {O} ({S}).", "La saison de {N} compte enfin une victoire, contre {O} ({S}).", "{S} contre {O} : {N} n'avait pas encore gagné, c'est fait."]},
	"revanche": {"v": ["Battu par {O} plus tôt dans la saison, {N} l'emporte cette fois {S}.", "{N} n'avait pas oublié la défaite du match précédent contre {O} : {S}.", "{O} avait gagné la première manche ; la suivante est pour {N} ({S}).", "{S} : {N} efface sa défaite précédente contre {O}."]},
	"etanche": {"v": ["{N} bat {O} {S} sans encaisser le moindre essai.", "{O} n'a pas marqué un seul essai contre {N} ({S}).", "{S}, et aucun essai concédé : la défense de {N} a tout repoussé.", "L'en-but de {N} est resté vierge contre {O} ({S})."]},
	"record_points": {"v": ["Avec {p} contre {O}, {N} signe son plus gros total de la saison ({S}).", "{S} contre {O} : {N} n'avait pas encore marqué autant cette saison.", "{p} : jamais {N} n'était monté si haut cette saison. {O} l'a appris à ses dépens ({S}).", "Le plus gros total de {N} cette saison date de ce match contre {O} ({S})."]},
	"invaincu": {"v": ["{n} matchs à domicile, aucune défaite : {O} n'y a rien changé ({S}).", "{N} bat {O} {S} et reste invaincu devant son public.", "{O} repart battu ({S}) : {N} n'a pas encore perdu chez lui cette saison.", "Cette saison, on ne gagne pas chez {N}. {O} l'a vérifié ({S})."]},
	"tribune": {"x": ["{n} spectateurs pour la venue de {O} : {N} n'avait jamais réuni autant de monde cette saison ({S}).", "La plus belle affluence de la saison chez {N}, {n} spectateurs, pour un {S} contre {O}.", "Ils étaient {n} dans les tribunes, record de la saison chez {N}, pour voir ce {S} contre {O}.", "{S} contre {O}, devant {n} spectateurs : aucun match à domicile n'en avait attiré autant cette saison."]},
}

## Second fait, dans le corps de l'article.
const SECONDS := {
	"adieux": {"x": ["{J} disputait aussi son dernier match de la saison à domicile avant son départ.", "Le public a également salué {J}, qui quitte le club.", "Un mot enfin pour {J}, qui jouait là son dernier match de la saison à la maison."]},
	"premier_essai": {"x": ["{J}, formé au club, a marqué là son premier essai avec l'équipe première.", "À retenir aussi : le premier essai de {J}, jeune du centre de formation.", "Et {J} a ouvert son compteur d'essais avec {N}."]},
	"debut": {"x": ["Le jeune {J}, formé au club, a joué son premier match avec l'équipe première.", "{N} a aussi lancé {J}, sorti du centre de formation.", "Baptême du feu, par ailleurs, pour {J}, enfant du club."]},
	"titulaire": {"x": ["Le jeune {J} était titulaire pour la première fois.", "Première titularisation pour {J}, formé au club.", "Au coup d'envoi, un nouveau nom : {J}, sorti du centre de formation."]},
	"derby": {"x": ["Entre rivaux, ce match ne ressemble jamais aux autres.", "C'était aussi un derby, et cela s'entendait.", "Le mot derby suffisait à remplir les conversations d'avant-match."]},
	"triple": {"x": ["{J} a inscrit {n} essais à lui seul.", "Impossible d'oublier {J} : {n} essais.", "{J} repart avec {n} essais au compteur du jour."]},
	"double": {"x": ["{J} a marqué deux fois.", "{J} s'offre un doublé au passage.", "Deux essais pour {J}, qui n'en demandait pas tant.", "{J} a conclu deux actions.", "À noter le doublé de {J}.", "Côté finisseurs, {J} a servi deux fois."]},
	"serie_marqueur": {"x": ["{J} a marqué dans chacun de ses {n} derniers matchs.", "{J} marque pour la {n}e fois de suite.", "Et {J} poursuit sa série : {n} matchs de rang avec un essai."]},
	"jalon_essais": {"x": ["{J} en est à {n} essais depuis le début de la saison.", "Le total de {J} monte à {n} essais cette saison.", "Avec {n} essais, {J} soigne ses chiffres de la saison."]},
	"recrue": {"x": ["{J}, recruté cette saison, jouait son premier match avec {N}.", "Première apparition aussi pour la recrue {J}.", "Les supporters ont découvert {J}, arrivé cette saison."]},
	"retour": {"x": ["{J} a retrouvé le terrain après {n} semaines d'absence.", "Bonne nouvelle : {J} rejoue, {n} semaines après sa blessure.", "{J}, longtemps blessé, a repris la compétition après {n} semaines."]},
	"homme": {"x": ["{J} a été désigné homme du match.", "Le trophée d'homme du match revient à {J}.", "Meilleur joueur de la rencontre : {J}.", "Un nom ressort : {J}, homme du match.", "{J} repart avec la récompense de l'homme du match.", "L'homme du match portait le maillot de {N} : {J}."]},
	"buteur": {"x": ["Au pied, {J} a ajouté {n} points.", "{J} a passé {n} points au pied.", "Le buteur {J} a soigné l'addition : {n} points.", "{n} points sont venus du pied de {J}.", "Face aux poteaux, {J} a inscrit {n} points.", "Il faut y ajouter les {n} points au pied de {J}."]},
	"plaqueur": {"x": ["En défense, {J} a réussi {n} plaquages.", "{J} a plaqué {n} fois, sans compter ses efforts.", "Le travail de l'ombre porte un nom : {J}, {n} plaquages.", "{J} a terminé avec {n} plaquages.", "Dans le combat, {J} n'a pas triché : {n} plaquages.", "{n} plaquages pour {J} : {O} s'en souviendra."]},
	"percees": {"x": ["{J} a gagné {n} mètres ballon en main.", "Balle en main, {J} a avancé de {n} mètres.", "{J} a fait reculer la défense de {n} mètres au total.", "Avec {n} mètres parcourus, {J} a pesé sur la défense de {O}.", "Les jambes de {J} ont rapporté {n} mètres.", "{n} mètres gagnés pour {J}, souvent servi."]},
	"serie_v": {"v": ["{N} compte maintenant {n} victoires de suite.", "C'est aussi un {n}e succès de rang.", "La série en cours : {n} victoires d'affilée.", "{N} n'a fait que gagner lors de ses {n} derniers matchs."]},
	"serie_d": {"d": ["{N} reste sur {n} défaites de suite.", "C'est un {n}e revers consécutif.", "La mauvaise série atteint {n} matchs.", "{n} défaites d'affilée : le compte devient lourd."]},
	"fin_serie_noire": {"v": ["{N} met fin à une série de {n} défaites.", "Les {n} défaites précédentes pèseront un peu moins.", "{N} n'avait plus gagné depuis {n} matchs, tous perdus."]},
	"premiere_victoire": {"v": ["C'est la première victoire de la saison pour {N}.", "{N} n'avait pas encore gagné cette saison.", "Le compteur de victoires de la saison est enfin ouvert."]},
	"revanche": {"v": ["{O} avait remporté le match précédent entre les deux équipes cette saison.", "{N} avait perdu la rencontre précédente entre les deux clubs, cette saison.", "Le compte est réglé : {O} avait gagné la fois d'avant."]},
	"etanche": {"v": ["{O} n'a pas marqué le moindre essai.", "Aucun essai encaissé : la défense de {N} a tenu.", "L'en-but de {N} est resté inviolé."]},
	"record_points": {"v": ["{N} n'avait pas encore marqué autant de points cette saison.", "C'est le plus gros total de {N} cette saison.", "Record de la saison au tableau d'affichage pour {N}."]},
	"invaincu": {"v": ["{N} n'a toujours pas perdu à domicile cette saison, en {n} matchs.", "À la maison, le bilan reste sans défaite après {n} matchs.", "{n} matchs chez lui, aucune défaite : {N} se sent bien dans son stade."]},
	"tribune": {"x": ["Aucun match à domicile n'avait attiré autant de monde cette saison.", "C'est la plus grosse affluence de la saison chez {N}.", "Le stade n'avait pas encore été aussi garni cette saison."]},
	"capitaine": {"x": ["Le capitaine {J} a montré la voie : {P}.", "Du côté du capitaine {J}, la feuille affiche {P}.", "{J}, capitaine de {N}, a payé de sa personne : {P}.", "Un capitaine se juge aux actes. {J} : {P}.", "{P} : le capitaine {J} ne donne pas que des consignes.", "Brassard au bras, {J} a signé {P}.", "Le capitaine a fait sa part. Au bilan de {J} : {P}.", "Et {J} ? Le capitaine de {N} termine avec {P}."]},
}

## Le reste du match du joueur mis en titre ({P} : « 12 plaquages et 84 mètres ballon en main »).
const DETAILS := ["{J} ajoute à son match {P}.", "Sur la feuille de {J}, on lit aussi {P}.", "Et ce n'est pas tout pour {j} : {P}.", "{J} a rendu une copie complète, avec {P}.", "Dans le détail, {j} compte également {P}.", "Le reste du match de {j} tient en quelques chiffres : {P}.", "{P} : {J} ne s'est pas contenté d'une ligne sur la feuille.", "À son actif encore, {P}."]

const MARQUEURS_TOUS := ["Les essais de {N} : {L}.", "À la marque pour {N} : {L}.", "Les marqueurs d'essais de {N} s'appellent {L}.", "Dans l'en-but de {O}, on a vu {L}.", "{L} ont marqué les essais de {N}.", "Les essais sont l'œuvre de {L}.", "Ont aplati pour {N} : {L}.", "{N} doit ses essais à {L}."]
const MARQUEUR_UN := ["L'unique essai de {N} est l'œuvre de {J}.", "{J} a marqué le seul essai de {N}.", "Pour {N}, seul {J} a trouvé l'en-but.", "Un essai pour {N}, signé {J}.", "Il n'y a eu qu'un essai pour {N}, celui de {J}.", "{J} a sauvé le compteur d'essais de {N}, avec le seul du match pour son équipe."]
const MARQUEUR_SEUL := ["Tous les essais de {N} sont de {J}.", "{J} a marqué tous les essais de son équipe.", "Pour {N}, un seul marqueur d'essais : {J}.", "Aucun autre joueur de {N} n'a marqué d'essai : tout est venu de {J}."]
const MARQUEURS_PARTIE := ["Parmi les marqueurs d'essais de {N} : {L}.", "Au nombre des marqueurs pour {N}, on compte {L}.", "On a vu dans l'en-but, pour {N}, {L}.", "Côté marqueurs, {N} peut citer {L}."]

## Citations de l'article quand le sujet s'y prête : une réflexion, jamais un fait de plus.
const CITATIONS := {
	"adieux": ["On ne remplace pas un joueur comme {j}, on apprend à faire sans.", "Un stade qui se lève, cela ne s'achète pas.", "Les joueurs passent, le souvenir reste."],
	"premier_essai": ["Le premier essai, on ne l'oublie jamais.", "On suivra {j} de près.", "Un club qui fait marquer ses jeunes a de l'avenir."],
	"debut": ["Il faut bien commencer un jour. Pour {j}, c'est fait.", "Lancer un jeune, c'est aussi un message au vestiaire.", "Retenez ce nom : {j}."],
	"titulaire": ["Un maillot de titulaire se gagne, puis se garde.", "{j} a les épaules, il lui faut maintenant du temps.", "Rien ne remplace un coup d'envoi."],
	"derby": ["Un derby ne vaut pas plus de points, mais allez l'expliquer aux supporters.", "On parlera encore de ce match chez le boulanger.", "Un rival, on aime le battre plus que les autres."],
	"triple": ["Certains attendent une saison pour en marquer autant.", "Il faudra trouver une cage pour {j}.", "Le ballon du match devrait finir chez {j}."],
	"double": ["Le ballon va souvent à ceux qui courent juste.", "Un bon marqueur est d'abord un joueur bien lancé.", "{j} sent les coups.", "Les défenses vont finir par lui réserver un gardien.", "Marquer une fois, c'est bien ; recommencer, c'est un métier."],
	"serie_marqueur": ["Les adversaires sont prévenus.", "La confiance d'un marqueur ne s'enseigne pas.", "À ce rythme, {j} n'aura bientôt plus besoin de présentation."],
	"jalon_essais": ["Les chiffres de {j} parlent pour lui.", "Un marqueur régulier, c'est un luxe.", "Et la saison n'a pas dit son dernier mot."],
	"recrue": ["Une recrue se juge sur la durée.", "Le plus dur commence pour {j} : confirmer.", "Il faut du temps pour apprendre un vestiaire."],
	"retour": ["Un joueur qui revient vaut parfois une recrue.", "La patience du staff médical paie rarement en gros titres.", "Il reste à {j} à retrouver le rythme."],
	"homme": ["Une équipe a besoin d'un joueur qui prend les choses en main.", "Il y a des joueurs qu'on remarque même sans le ballon.", "{j} met tout le monde d'accord.", "Le plus fort, c'est de recommencer la fois suivante.", "Ce genre de match change un statut.", "Son entraîneur doit dormir tranquille."],
	"buteur": ["Un buteur en confiance, c'est un entraîneur serein.", "Chaque faute se paie quand {j} s'avance.", "Le rugby se joue à la main et se compte au pied.", "On remarque le buteur quand il rate ; aujourd'hui, regardons-le.", "Le silence avant le coup de pied, puis les drapeaux."],
	"plaqueur": ["Les plaqueurs n'ont pas de statue ; ils devraient.", "Le lundi matin, {j} doit sentir ses épaules.", "On gagne le respect du vestiaire dans ces tâches-là.", "La défense est affaire d'envie.", "Un match se gagne aussi avec les épaules."],
	"percees": ["Donner de l'espace à {j}, c'est chercher les ennuis.", "Un porteur qui avance, et toute l'équipe respire.", "On vient aussi au stade pour ces courses-là.", "Les jambes de {j} valent bien un plan de jeu."],
	"serie_v": ["Gagner devient une habitude, et les habitudes se perdent vite.", "Personne n'a envie de croiser cette équipe en ce moment.", "Une série se construit un match à la fois."],
	"serie_d": ["Le vestiaire a besoin d'air.", "Dans ces moments-là, on compte ses leaders.", "Aucune série ne dure toujours ; encore faut-il l'aider à finir."],
	"fin_serie_noire": ["On avait oublié le bruit d'un vestiaire heureux.", "Une victoire ne guérit pas tout, mais elle soulage.", "Le plus dur était de recommencer à y croire."],
	"premiere_victoire": ["La première est toujours la plus longue à venir.", "Une victoire, et la semaine change de couleur.", "Il fallait bien que cela arrive."],
	"revanche": ["La mémoire est un bon moteur.", "On n'oublie pas une défaite, on la range.", "Le match suivant entre ces deux-là promet."],
	"etanche": ["Une équipe qui défend ensemble tient debout longtemps.", "L'attaque remplit les tribunes, la défense remplit le vestiaire de fierté.", "Le public applaudit aussi les ballons arrachés."],
	"record_points": ["Quand tout passe, il faut en profiter.", "Le plus dur sera de garder les pieds sur terre.", "Un tableau d'affichage n'a pas d'états d'âme."],
	"invaincu": ["Un stade où l'on ne perd pas devient vite une forteresse.", "Venir ici n'amuse plus personne.", "Le public y est pour quelque chose."],
	"tribune": ["Une tribune pleine, c'est aussi une exigence.", "Ce public-là mérite qu'on se batte pour lui.", "Le plus beau bruit du rugby vient des gradins."],
}
