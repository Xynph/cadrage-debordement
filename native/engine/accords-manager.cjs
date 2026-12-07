'use strict';
// Formes féminines des phrases écrites dans les banques et les données du jeu (presse, causeries, conversations) qui
// parlent du manager, s'adressent à lui ou sortent de sa bouche, pour une carrière tenue par une manager
// (identite-manager.cjs). Les sources gardent leur texte : une carrière sans identité ne change pas d'un caractère.
// Écriture « [masculin|féminin] » ; une fois la forme masculine reconstituée, la phrase doit être mot pour mot celle de
// sa source (tests/accord-manager.cjs le contrôle). Gabi, joueurs, staff et journalistes gardent leurs accords à eux.
// Les phrases construites dans le code passent par accordManager(masculin, feminin) (native-systems.cjs).

// Conférence de presse (dist/press-question-bank.js) : questions au manager et ses réponses.
const PRESSE = [
  'Quelle concession es-tu prêt[|e] à faire pour réunir le vestiaire ?',
  'Quelle promesse publique es-tu certain[|e] de pouvoir tenir ?',
  'Quel message du vestiaire t’a convaincu[|e] que le groupe était prêt ?',
  'Une option tactique que les joueurs maîtrisent à fond ; nous la gardons pour nous, et je suis très serein[|e] là-dessus.',
  'Leur vitesse de ballon ; nous avons adapté nos plaquages et notre alignement, et je suis confiant[|e] sur notre réponse.',
  'Je veux de l’ambition et des moyens à la hauteur. Si le club veut grandir, je suis prêt[|e] à l’y aider.',
  'Forcément, les résultats influencent tout le monde. Je dois être lucide : [un|une] manager est jugé[|e] sur ce qu’[il|elle] produit.',
  'Il signifie ce qu’il dit : je suis pleinement investi[|e] ici. Les sollicitations sont flatteuses, mais mon énergie va à ce groupe.',
  'Ça m’honore, mais ça pose des questions. Je dois rester transparent[|e] avec le club et je le serai.',
  'Une idée simple : la passe, surtout vers un partenaire mieux placé. J’en suis [fier|fière], c’est le fruit de longues années.',
  'Je suis plus patient[|e] et plus à l’écoute. Avec l’expérience, j’ai appris à simplifier et à faire confiance au groupe.',
  'J’ai commis des erreurs, et elles m’ont fait grandir. J’étais plus rigide au début, et je suis plus ouvert[|e] maintenant.',
  'Je suis plus exigeant[|e] qu’avant, et plus clair[|e]. Je n’ai plus peur de dire les choses franchement.',
  'Un club plus stable que quand je suis arrivé[|e]. Je n’ai pas tout réussi, mais j’espère avoir semé de bonnes bases.',
  'Que j’ai essayé, que je me suis trompé[|e] parfois, mais que j’ai toujours été sincère avec eux.',
  'Je veux faire monter le niveau d’exigence d’un cran. Et que tout le monde, moi compris[|e], soit plus ambitieux.',
  'J’y serais tenté[|e], mais je sais que ça créerait des tensions ; il faudrait l’expliquer avec soin.',
  'Sur le travail, la cohérence et le respect ; mes joueurs savent que je suis exigeant[|e] et juste avec eux.',
  'Oui, je le sens à l’entraînement ; les joueurs adhèrent et veulent réussir ensemble, c’est ce qui me rend serein[|e].',
  'Les garanties n’existent pas dans notre métier ; je sais que je suis jugé[|e] sur les résultats, et je l’accepte.',
  'Un soutien, mais je ne suis pas [naïf|naïve] ; les dirigeants attendent des résultats, et j’en suis conscient[|e].',
  'Aucun ultimatum n’a besoin d’être prononcé ; je me mets déjà la pression [tout seul|toute seule], et elle est énorme.',
  'Je ne me cache pas derrière un papier ; si je ne fais pas le travail, je serai [le premier|la première] à le dire.',
  'Je défendrais mon staff, car c’est un groupe de travail soudé ; je suis convaincu[|e] qu’ensemble nous allons nous en sortir.',
  'En les voyant individuellement, tranquillement, pour reconstruire la confiance ; je suis sûr[|e] qu’on trouvera un terrain d’entente.',
  'Aucune sur nos valeurs, mais sur la forme, je suis ouvert[|e] ; je veux les entendre davantage.',
  'Je suis prêt[|e] à céder sur la musique du vestiaire, mais pas sur le tableau noir.',
  'Ce n’est pas à moi seul[|e] de changer ; c’est au groupe de rendre au public ce qu’il mérite, et il le fera.',
  'Notre conquête a faibli, mais elle reste l’un de nos points forts ; je suis confiant[|e] sur sa capacité à rebondir.',
  'Je ne l’alimente pas. Je reste [respectueux|respectueuse], parce que la rivalité se joue sur le terrain.',
  'Je vise plus haut que ce qu’on attend de nous. Je préfère être jugé[|e] sur l’ambition que sur la prudence.',
  'Celui qui l’a fixée, avec moi. Si je me suis trompé[|e], je le dirai sans me cacher.',
  'Je suis prêt[|e] à être jugé[|e] sur le travail. Qu’on regarde l’ensemble, pas seulement le dernier résultat.',
  'Je suis présent[|e], bien sûr, parfois avec mon staff. Je ne crains pas ce rendez-vous, mais il est exigeant.',
  'Je ne promets que ce que je peux tenir, comme au pied : si je ne suis pas sûr[|e] de mon coup, je ne tente pas la pénalité.',
  'Parce qu’une réponse claire vaut mieux que le silence. Mais je suis ouvert[|e] à regarder les images avec eux au club.',
  'Parfois, je suis [le dernier informé|la dernière informée]. Je préfère prendre le temps de vérifier plutôt que de réagir à chaud.',
  'Je ne promets pas de résultats, je promets du travail. C’est la seule chose dont je suis entièrement sûr[|e].',
  'Celle de ne pas promettre un trophée en début de saison. Ça, je suis certain[|e] de la tenir.',
  'Le mouvement nous plaît, mais l’occupation reste plus prudente ; je ne suis pas sûr[|e] qu’on pourra tout avoir.',
  'Un recrutement massif au même poste pourrait les freiner. Je dois rester vigilant[|e] pour que ça n’arrive pas.',
  'Parfois, rien de convaincant ; le risque existe, et je suis conscient[|e] qu’on peut y perdre.',
  'Celui qui discute une consigne au lieu de l’appliquer ; il le comprendra vite, je suis très [attentif|attentive].',
  'Je suis content[|e], mais gêné[|e] ; on a eu de la chance, et je ne veux pas nous raconter d’histoires.',
  'Je suis plus dur[|e] que d’habitude ; une victoire moche ne doit pas devenir une excuse pour baisser le niveau.',
  'Je suis toujours prêt[|e] à les rencontrer, mais ils doivent aussi nous soutenir quand c’est difficile.',
  'Nous aurions dû en organiser plus tôt. Je suis partant[|e] pour écouter, même quand les mots sont durs.',
  'Un peu des deux, sans doute ; je ne suis pas certain[|e] que nous soyons les seuls responsables.',
  'En assumant seul[|e] mes mots. Mes joueurs n’ont pas à porter ça, et je veillerai à ce qu’ils restent concentrés.',
  'Ils ne sont sensibles qu’aux commentaires [d’un seul homme|d’une seule femme] : [celui|celle] qui crie depuis le bord de touche. Et c’est moi.',
  'Je ferai comme [tout bon entraîneur|toute bonne entraîneuse] : je dirai que c’était une très belle réflexion, avant d’en changer.',
  'Un bon essai de temps en temps, et [un entraîneur|une entraîneuse] qui évite de râler en conférence. Je fais ce que je peux.',
  'Je reconnaîtrai mes erreurs sans chercher d’excuses. [Un|Une] manager doit pouvoir dire quand [il|elle] s’est trompé[|e].',
  'Pas totalement, et c’est normal. [Un|Une] manager doit convaincre, pas imposer sans écouter.',
  'Je ne demande pas de garantie absolue ; je sais que [tout|toute] manager est jugé[|e] sur ses résultats.',
  '[Le|La] coach, c’est ma fonction ; mais le collectif apprendra de cela et nous serons plus lucides.',
  'Sur mes décisions, que j’assume jusqu’au bout ; ceux qui cherchent [un patron|une patronne] en trouveront [un|une].',
];

// Causeries et entretiens (scene-dialogues-bank.json, native-scene-dialogues.js) : le manager parle.
const CAUSERIES = [
  'Chacun devra répondre de son match, moi compris[|e].',
  'Je suis déçu[|e] du résultat, mais je reste à vos côtés.',
  'Je suis déçu[|e] de votre engagement. J’en attends davantage.',
  'Je veux être clair[|e] sur ce que je peux engager pour ton contrat.',
  'Favoris ? Alors jouez comme tels, ou je serai [furieux|furieuse] à la pause.',
  'Un nul qu’on a laissé filer. Je suis [furieux|furieuse] de ce manque d’appétit.',
];

// Conversations avec les joueurs et le staff (conversations-repliques.json, conversations-staff-repliques.json).
const CONVERSATIONS = [
  'Je croyais que tu serais content[|e] de moi. J’ai dû me tromper, coach.',
  'Merci d’être [franc|franche], coach. Je préfère ça aux compliments pour rien.',
  'Ton rôle, pour l’instant, c’est de rester prêt. Je préfère être clair[|e].',
  'Comme tu veux, boss. Mais je t’aurai prévenu[|e].',
];

// Courrier du club (club-mail.json) : fragments des modèles qui désignent toujours le manager.
const COURRIER = Object.freeze([
  ['Monsieur le manager,', 'Madame la manager,'],
  ['que le coach', 'que la coach'],
]);

const forme = (texte, rang) => texte.replace(/\[([^[\]|]*)\|([^[\]|]*)\]/g, '$' + rang);
const PHRASES = Object.freeze(Object.fromEntries([...PRESSE, ...CAUSERIES, ...CONVERSATIONS].map(t => [forme(t, 1), forme(t, 2)])));

// Texte installé dans la VM de carrière (native-systems.cjs, bootstrap), après accordManager : accordTexte(phrase) et
// accordCourrier(modele) rendent le texte reçu pour un manager, sa forme féminine pour une manager.
const prelude = 'const nativeAccordsManager=JSON.parse(' + JSON.stringify(JSON.stringify({ phrases: PHRASES, courrier: COURRIER })) + ');'
  + `
 function accordTexte(texte){
  if(accordManager('m','f')!=='f'||typeof texte!=='string')return texte;
  return Object.prototype.hasOwnProperty.call(nativeAccordsManager.phrases,texte)?nativeAccordsManager.phrases[texte]:texte;
 }
 function accordCourrier(modele){return accordManager('m','f')!=='f'||typeof modele!=='string'?modele:nativeAccordsManager.courrier.reduce((t,paire)=>t.split(paire[0]).join(paire[1]),modele);}`;

module.exports = { PHRASES, COURRIER, prelude };
