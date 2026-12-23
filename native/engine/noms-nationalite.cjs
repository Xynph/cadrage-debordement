'use strict';
// Noms inventés selon la nationalité de la personne (demande de Léo du 07/12/2026 : un joueur irlandais
// porte un prénom et un nom irlandais, un Fidjien un nom fidjien, quel que soit son club).
// Installé tel quel dans la VM de la carrière (aucun require) : `nativeNomsNationalite`.
// Carrières créées après ce lot seulement (S.nomsNationaliteVersion === 1) : les anciennes gardent leurs noms et
// leurs générateurs d'origine, au bit près.
// Tirage : empreinte de la clé (identifiant de la personne), jamais le générateur aléatoire du moteur.
// Listes écrites pour le jeu : prénoms et noms courants du pays, sans les patronymes des joueurs et entraîneurs
// connus de ce pays (aucun couple ne doit reconstituer une personne réelle).
// Groupes d'un pays : [part en %, prénoms, noms] ; un groupe tiré par personne (prénom et nom de la même culture).
// clubsNation : identifiant de club -> nation ; origine(id) : nation d’un joueur (player-facts.cjs, celle qu’affiche le jeu).
// reserves : noms de base que le pack d'identités remplace dans les textes (staff, presse) ; un nom inventé ne les
// reprend jamais, sinon le pack renommerait aussi ce joueur. Les présidents et directeurs sportifs de départ y sont ajoutés.
// Listes figées pour la version 1 : le staff recalcule son nom à la validation (staff-career.cjs) ; toute retouche des
// listes demande une version 2 et un nouveau repère.
module.exports = function nomsNationalite(clubsNation = {}, origine = null, reserves = []) {
  const L = texte => Object.freeze(texte.split('|'));
  const G = (...groupes) => Object.freeze(groupes.map(([part, prenoms, noms]) => Object.freeze([part, L(prenoms), L(noms)])));
  const LISTES = {
    FRA: G([100,
      'Adrien|Alexis|Antonin|Arthur|Aurélien|Axel|Bastien|Benjamin|Bruno|Cédric|Clément|Corentin|Damien|Dorian|Dylan|Émile|Enzo|Erwan|Évan|Fabien|Florian|Gaëtan|Gaspard|Hugo|Jérémy|Jordan|Jules|Julien|Kévin|Killian|Lilian|Loïc|Malo|Martin|Mathéo|Mathis|Maxence|Maxime|Nathan|Noé|Pierre|Quentin|Raphaël|Rémi|Romain|Ruben|Samuel|Simon|Tanguy|Théo|Thibault|Timothée|Valentin|Victor|Yann|Yoann',
      'Arnaud|Bonnafous|Boyer|Brunet|Castagné|Chauvin|Combes|Coste|Couderc|Delpech|Delmas|Dubois|Espinasse|Fabre|Faure|Fournier|Gaillard|Garric|Gauthier|Girard|Guiraud|Hébrard|Jullien|Labat|Lacombe|Lagarde|Lamarque|Lasserre|Lefort|Lemaire|Lescure|Marty|Mas|Massot|Maurin|Meunier|Mounier|Navarro|Noguès|Pagès|Peyrot|Pons|Puech|Rey|Rigal|Sabathier|Teulière|Vaissière|Vergnes|Vigneau|Viguier']),
    ENG: G([100,
      'Aaron|Adam|Alex|Alfie|Archie|Ben|Billy|Callum|Charlie|Connor|Dan|Danny|Dominic|Ed|Elliot|Ethan|Felix|Finley|Freddie|George|Harrison|Harry|Henry|Isaac|Jack|Jacob|Jake|James|Jamie|Joe|Josh|Kieran|Lewis|Louis|Luke|Matt|Max|Nathan|Ollie|Oscar|Reece|Rob|Ryan|Seb|Theo|Toby|Tom|Will|Zach',
      'Ainsworth|Allerton|Ashby|Bagnall|Barlow|Barrowcliffe|Beckwith|Birtwistle|Blackburn|Bramley|Brearley|Brindle|Caldwell|Cheetham|Clegg|Colclough|Dewhurst|Eastwood|Fairbrother|Fenwick|Gledhill|Greaves|Hardcastle|Hargreaves|Haworth|Hepworth|Holroyd|Ingham|Kershaw|Lockwood|Marsden|Medley|Midgley|Moorhouse|Nuttall|Pengelly|Penrose|Pickles|Pilling|Ramsbottom|Royle|Shackleton|Sowerby|Stansfield|Sutcliffe|Swindells|Tattersall|Thewlis|Tomlinson|Trelawny|Wadsworth|Walmsley|Whittaker|Wolstenholme|Woodhead|Yeadon']),
    SCO: G([100,
      'Angus|Archie|Blair|Calum|Callum|Cameron|Craig|Dougie|Duncan|Euan|Ewan|Fergus|Finlay|Fraser|Gregor|Hamish|Iain|Innes|Kenny|Kyle|Lachlan|Lewis|Lorne|Magnus|Malcolm|Murdo|Murray|Neil|Niall|Rory|Ross|Ruaridh|Struan|Stuart|Torquil',
      'Aitken|Baird|Buchanan|Cairns|Carmichael|Crawford|Cruickshank|Drummond|Dunbar|Elder|Erskine|Forbes|Forsyth|Fyfe|Gillies|Guthrie|Haig|Kerr|Kinnear|Lennox|Lindsay|Lockhart|MacAulay|MacFarlane|MacInnes|MacIver|MacKinnon|MacLeod|MacPhail|Moffat|Munro|Nairn|Ogilvie|Pringle|Robertson|Shearer|Sinclair|Souter|Strachan|Tait|Urquhart|Wallace|Wishart']),
    WAL: G([100,
      'Aled|Alun|Aneurin|Bleddyn|Bryn|Cai|Carwyn|Cerith|Dafydd|Deiniol|Dewi|Dyfan|Eifion|Elis|Emlyn|Emyr|Garmon|Geraint|Gethin|Gruffydd|Gwion|Gwyn|Hywel|Ieuan|Ifan|Iolo|Ioan|Lewys|Llŷr|Macsen|Meirion|Osian|Owain|Rhodri|Rhun|Rhydian|Siôn|Steffan|Tomos|Twm',
      'Badham|Bevan|Cadwaladr|Edmunds|Eynon|Gruffudd|Gwilym|Harries|Hopkin|Howells|Humphreys|Ifans|Jarman|Llewelyn|Lougher|Maddock|Mainwaring|Mathias|Mostyn|Parry|Penry|Picton|Powell|Preece|Pritchard|Probert|Pugh|Rhydderch|Sayce|Treharne|Tudor|Vaughan|Watkins|Wynne']),
    IRE: G([100,
      'Aidan|Barry|Brendan|Cathal|Cian|Ciarán|Cillian|Colm|Conall|Conor|Cormac|Daire|Daithí|Darragh|Declan|Dónal|Donnacha|Eamon|Enda|Eoghan|Eoin|Fergal|Fiachra|Finbarr|Fionn|Gearóid|Kevin|Kieran|Liam|Lorcan|Mícheál|Niall|Odhrán|Oisín|Pádraig|Rónán|Rory|Ruairí|Seamus|Seán|Senan|Shane|Tadhg|Tiernan|Ultan',
      'Bergin|Brennan|Cahill|Canning|Coakley|Colgan|Conneely|Cullinane|Deasy|Delaney|Devane|Dolan|Donegan|Doolan|Dowd|Egan|Fahy|Flanagan|Garvey|Geoghegan|Gormley|Grogan|Hanlon|Hannigan|Hartnett|Hennessy|Keogh|Kinsella|Lally|Lavelle|Madden|Maguire|McAteer|McEvoy|Meagher|Moloney|Nevin|Nolan|Nugent|O’Dea|O’Dwyer|O’Flaherty|O’Hare|O’Keeffe|O’Regan|Phelan|Quigley|Quinlan|Rafferty|Redmond|Scully|Tierney|Tobin|Twomey']),
    ITA: G([100,
      'Alessandro|Alessio|Andrea|Antonio|Christian|Daniele|Davide|Edoardo|Elia|Emanuele|Enrico|Fabio|Federico|Filippo|Francesco|Gabriele|Giacomo|Giorgio|Giovanni|Giulio|Jacopo|Leonardo|Lorenzo|Luca|Manuel|Marco|Matteo|Mattia|Michele|Niccolò|Nicola|Paolo|Pietro|Riccardo|Roberto|Samuele|Simone|Stefano|Tommaso|Valerio',
      'Agostini|Amato|Barbieri|Basile|Battaglia|Bertolini|Bianco|Bonetti|Brambilla|Caputo|Carbone|Cirillo|Conforti|Coppola|Corradi|D’Amico|De Angelis|Donati|Fabbri|Farina|Fontana|Galli|Gentile|Giordano|Grasso|Guerra|Leone|Lombardo|Longo|Lucchini|Marchi|Monti|Morelli|Orlando|Pace|Palumbo|Parisi|Pellegrino|Piras|Rizzo|Sala|Santoro|Serra|Sorrentino|Testa|Valentini|Zanella|Zecchin']),
    RSA: G(
      [45, 'Adriaan|Andries|Barend|Bertus|Cornel|Danie|Dawid|Deon|Dewald|Divan|Duan|Francois|Frikkie|Gerhard|Hendrik|Herman|Jacques|Jan|Jandré|Johan|Juan|Kobus|Marius|Morné|Nico|Pieter|Riaan|Ruan|Stefan|Tiaan|Werner|Wian|Wikus|Willem|Zander',
        'Badenhorst|Bezuidenhout|Blignaut|Bosman|Bothma|Breytenbach|Coertzen|Duvenage|Geldenhuys|Greeff|Hattingh|Heunis|Jonker|Jordaan|Kirsten|Kleynhans|Lombard|Lötter|Loubser|Malan|Moolman|Naudé|Odendaal|Prinsloo|Rademeyer|Uys|Van Rooyen|Van Zyl|Visser|Vorster|Wolmarans'],
      [20, 'Andrew|Brendan|Bryce|Craig|Dean|Garth|Grant|Justin|Keegan|Kyle|Lloyd|Marc|Michael|Rory|Ross|Ryan|Sean|Shaun|Travis|Tristan|Warren|Wayne',
        'Cartwright|Fenner|Fitchett|Gillespie|Hallett|Hepburn|Kingsley|Lawrie|McAlpine|Oakley|Pickard|Rorke|Searle|Shuttleworth|Stanton|Trollip|Whitehead|Wilmot'],
      [35, 'Andile|Asanda|Bongani|Buhle|Kagiso|Khaya|Lindani|Lonwabo|Lubabalo|Luthando|Lwazi|Mandla|Mpho|Njabulo|Nkosinathi|Phumlani|Sibusiso|Sipho|Siyabonga|Sizwe|Thabo|Thando|Themba|Tshepo|Vuyo|Xolani|Zola|Zolani',
        'Cele|Dlamini|Gumede|Hlongwane|Kubheka|Mabaso|Madlala|Magwaza|Mahlangu|Makhanya|Masondo|Mazibuko|Mbatha|Mkhize|Mokoena|Molefe|Mthembu|Mtshali|Ngcobo|Ntuli|Nxumalo|Qwabe|Radebe|Shabalala|Sithole|Tshabalala|Xaba|Zulu|Zungu']),
    NZL: G(
      [65, 'Angus|Blake|Cameron|Corey|Fletcher|Hamish|Harrison|Hayden|Isaac|Jack|Josh|Lachlan|Luke|Mitchell|Quinn|Reuben|Riley|Ryan|Scott|Tom|Tyler|Zac',
        'Ainsley|Bracewell|Buchanan|Donnelly|Elsworth|Fahey|Grigg|Hollis|Keating|McKechnie|Mitchinson|Ormond|Pemberton|Prendeville|Strang|Tarrant|Trethewey|Wilding|Yorke'],
      [35, 'Anaru|Ariki|Hemi|Hohepa|Hone|Ihaia|Kahu|Kauri|Manaia|Matiu|Mikaere|Nikau|Paora|Pita|Rangi|Rawiri|Rewi|Ropata|Tama|Tamati|Tane|Tawhiri|Tipene|Whetu|Wiremu',
        'Hape|Herewini|Hika|Hohaia|Horomona|Karaka|Kereama|Kerei|Kingi|Mahuika|Manihera|Matenga|Paki|Pomare|Poutama|Rangihuna|Rapana|Rehu|Ruatapu|Tahiwi|Tapsell|Te Kani|Tipoki|Waaka|Wihongi']),
    AUS: G([100,
      'Angus|Bailey|Blake|Brayden|Brodie|Cameron|Charlie|Darcy|Declan|Dylan|Ethan|Fletcher|Flynn|Hamish|Harrison|Hayden|Hunter|Jack|Jake|Jarrod|Jayden|Josh|Kurtis|Lachlan|Liam|Lochie|Mitchell|Nathan|Noah|Riley|Ryan|Tate|Toby|Tom|Zac|Zane',
      'Bannister|Blackwell|Broadhurst|Carmody|Cavanagh|Chisholm|Corcoran|Cosgrove|Cullinan|Delahunty|Donnellan|Ellery|Fitzsimons|Gatehouse|Halloran|Hartigan|Kenward|Kingston|Lockyer|Mackay|Maher|Meehan|Merriman|Mulholland|Newcombe|Pascoe|Prentice|Quinlivan|Sadler|Sheedy|Stack|Tremain|Treloar|Walcott|Wilkes|Yeo']),
    ARG: G([100,
      'Agustín|Bautista|Benjamín|Bruno|Emiliano|Ezequiel|Facundo|Federico|Felipe|Francisco|Franco|Gaspar|Gonzalo|Ignacio|Joaquín|Juan Cruz|Juan Martín|Julián|Lautaro|Lucas|Manuel|Marcos|Martín|Mateo|Matías|Nicolás|Pedro|Rodrigo|Santiago|Santino|Thiago|Tomás|Valentín',
      'Acevedo|Aguirre|Arce|Arregui|Barrionuevo|Benavídez|Bordón|Bustos|Cabral|Cáceres|Carrizo|Castro|Coronel|Echeverría|Escobar|Figueroa|Frías|Funes|Galván|Godoy|Gutiérrez|Ibarra|Iturralde|Lescano|Lucero|Luna|Maidana|Mansilla|Miranda|Molinari|Montenegro|Ojeda|Olmos|Orellana|Ortega|Peralta|Pereyra|Ponce|Pucheta|Quiroga|Ríos|Rivero|Roldán|Saravia|Sosa|Sotelo|Toledo|Vallejos|Vega|Villalba|Villegas|Zalazar']),
    JPN: G([100,
      'Akihiro|Akira|Daichi|Daiki|Daisuke|Haruki|Haruto|Hayato|Hiroki|Hiroto|Kaito|Kazuki|Keisuke|Kenta|Kota|Masato|Naoki|Rei|Ren|Riku|Ryo|Ryota|Shingo|Shinnosuke|Sho|Shota|Shun|Sota|Taiga|Taiki|Takuma|Takuya|Tatsuki|Tomoki|Yamato|Yudai|Yusuke|Yuto',
      'Arai|Chiba|Fujimoto|Fujiwara|Hamada|Harada|Hattori|Hayashi|Higuchi|Hirano|Hirose|Hoshino|Iida|Imai|Iwasaki|Kanda|Kaneko|Kikuchi|Kinoshita|Kitamura|Kojima|Kondo|Kubota|Maruyama|Matsumoto|Miura|Mochizuki|Nagai|Nishimura|Noda|Ogawa|Okada|Okamoto|Okubo|Ota|Sano|Shibata|Shimada|Sugiyama|Takeuchi|Uchida|Wada|Yamazaki|Yokoyama|Yoshikawa']),
    GEO: G([100,
      'Aleksandre|Amiran|Archil|Avtandil|Beka|Besik|Dachi|Davit|Demetre|Gela|Gocha|Guram|Irakli|Kakha|Koba|Lasha|Levan|Luka|Mamuka|Merab|Mikheil|Nika|Nikoloz|Otar|Revaz|Saba|Sandro|Shalva|Shota|Tamaz|Tengiz|Tornike|Vakhtang|Zurab',
      'Abashidze|Akhvlediani|Bakradze|Bregadze|Chachua|Chikovani|Chkheidze|Dolidze|Gelashvili|Gogia|Gotsiridze|Gugava|Jgerenaia|Jibladze|Khachidze|Kharaishvili|Khutsishvili|Kikvadze|Kipiani|Kobaidze|Kurdadze|Lortkipanidze|Maisuradze|Meladze|Mikadze|Nadiradze|Parulava|Purtseladze|Rukhadze|Samkharadze|Shalamberidze|Sikharulidze|Tsiklauri|Tsintsadze|Tskhovrebadze|Tsulukidze|Tvaliashvili|Vashakmadze|Zhghenti|Zoidze']),
    FIJ: G([100,
      'Apenisa|Apisai|Asaeli|Eroni|Ilaisa|Inia|Isikeli|Isoa|Jale|Joeli|Jone|Josaia|Josefa|Kalivati|Kitione|Lepani|Livai|Maika|Manasa|Meli|Mesake|Napolioni|Osea|Peceli|Peni|Penioni|Pita|Sakiusa|Samisoni|Saula|Sevanaia|Simione|Sireli|Suliasi|Taniela|Tevita|Tomasi|Ulaiasi|Usaia|Vereniki|Viliame|Waisale|Waisea|Watisoni',
      'Baleiwai|Bulavou|Bulitavu|Cavuilati|Daveta|Dravuni|Kaloumaira|Koroivuki|Lalabalavu|Logavatu|Lutumailagi|Matanatabu|Nacolai|Nadruku|Nakaya|Nasau|Natadra|Naulumatua|Navugona|Qiolevu|Raikuna|Ratini|Ravulo|Rokobaro|Rokoduru|Saumaki|Seruvatu|Tabua|Tamani|Tikoisuva|Tuicakau|Tuilevu|Tuivuniwai|Vakaloloma|Vasuitoga|Vosailagi|Vuniwai|Waqavesi|Yabaki|Yalimaiwai']),
    SAM: G([100,
      'Afa|Alapati|Alesana|Faafetai|Fetu|Filipo|Iosefa|Iosua|Lafaele|Leilua|Losi|Malaki|Mataio|Mikaele|Misi|Mose|Paulo|Pele|Pita|Ropati|Sakaria|Saveti|Seilala|Siaosi|Sione|Tanielu|Tasi|Tavita|Toa|Tusi|Uelese|Viliamu',
      'Aiono|Amituanai|Asiata|Eteuati|Faamausili|Faasalele|Fale|Fonoti|Fuimaono|Laulala|Leaupepe|Leavasa|Lemalu|Liufau|Malaeulu|Matagi|Mauga|Meleisea|Mulitalo|Paepae|Petelo|Seiuli|Seumanutafa|Sila|Soliai|Tagaloa|Taliaoa|Tauiliili|Tavana|Toleafoa|Tuala|Tuiasosopo|Tuimavave|Tupuola|Ulugia|Vaai|Vili']),
    TGA: G([100,
      'Amanaki|Feleti|Fetuli|Halani|Inoke|Kalolo|Kelepi|Latu|Lisiate|Lopeti|Maile|Malakai|Manu|Mateaki|Mosese|Paula|Pita|Saia|Salesi|Semisi|Siaosi|Sione|Siosaia|Sitani|Siua|Soane|Tevita|Tomasi|Viliami',
      'Afu|Fakalelu|Fonokalafi|Hafoka|Hingano|Kaufusi|Kioa|Kivalu|Kupu|Leha|Lolohea|Mahe|Maka|Ma’ake|Matakaiongo|Moengangongo|Moimoi|Naufahu|Pahulu|Pole|Tangitau|Tapueluelu|Taufahema|Tuifua|Uhatahi|Vaipulu|Vake|Vea']),
    ESP: G([100,
      'Adrián|Aitor|Álvaro|Andrés|Bruno|Carlos|Daniel|David|Diego|Enrique|Fernando|Gonzalo|Gorka|Guillermo|Hugo|Ignacio|Iker|Javier|Jorge|José|Juan|Lucas|Manuel|Marcos|Mario|Martín|Miguel|Nicolás|Óscar|Pablo|Pedro|Rafael|Raúl|Rodrigo|Rubén|Sergio|Unai|Víctor|Xabier',
      'Aguado|Aranburu|Arenas|Arribas|Bermejo|Bravo|Calvo|Campos|Cano|Castaño|Cid|Domingo|Escudero|Esteban|Fuentes|Gallardo|Garrido|Gil|Goikoetxea|Larrañaga|Lorente|Lozano|Marín|Mora|Nieto|Ortiz|Pascual|Peña|Prieto|Salas|Sanz|Serrano|Tejada|Urrutia|Vallejo|Velasco']),
    POR: G([100,
      'Afonso|André|António|Bruno|Carlos|Daniel|David|Diogo|Duarte|Eduardo|Fábio|Filipe|Francisco|Gonçalo|Guilherme|Henrique|Hugo|João|Jorge|José|Luís|Manuel|Martim|Miguel|Nuno|Pedro|Rafael|Ricardo|Rodrigo|Rui|Salvador|Tiago|Tomás|Vasco',
      'Amaral|Antunes|Azevedo|Barbosa|Batista|Borges|Brandão|Cabral|Caldeira|Campos|Cardoso|Carneiro|Castro|Coelho|Correia|Cunha|Esteves|Faria|Freitas|Gaspar|Lopes|Lourenço|Machado|Magalhães|Matos|Monteiro|Moreira|Moura|Nogueira|Oliveira|Pacheco|Paiva|Pires|Reis|Rocha|Sá|Seixas|Soares|Tavares|Teixeira|Valente|Vaz']),
    ROU: G([100,
      'Adrian|Alexandru|Andrei|Bogdan|Cătălin|Ciprian|Cosmin|Cristian|Daniel|Dragoș|Florin|Gabriel|George|Ionuț|Iulian|Laurențiu|Marian|Marius|Mihai|Ovidiu|Radu|Răzvan|Sorin|Ștefan|Tudor|Valentin|Vlad',
      'Albu|Anghel|Avram|Barbu|Bucur|Ciobanu|Constantin|Cozma|Dima|Dobre|Dumitru|Enache|Florea|Gavrilă|Ghiță|Grigore|Iancu|Ilie|Manea|Matei|Mocanu|Moldovan|Munteanu|Neagu|Oprea|Pavel|Preda|Rusu|Sandu|Stan|Toma|Tudose|Ungureanu|Vasile|Voicu|Zamfir']),
    KOR: G([100,
      'Do-hyun|Dong-hyun|Dong-wook|Ha-jun|Hyun-woo|Jae-won|Ji-hoon|Jin-woo|Jun-ho|Jun-seo|Min-jun|Sang-hoon|Seo-jun|Sung-min|Tae-yang|Woo-jin|Ye-jun|Yoon-ho',
      'Ahn|Bae|Cho|Han|Hong|Jang|Jeon|Jung|Kang|Kwon|Lim|Oh|Park|Seo|Shin|Song|Yoon']),
    NAM: G(
      [60, 'Andries|Bernhard|Dirk|Divan|Eckhart|Hendrik|Johan|Jurgen|Kobus|Lukas|Petrus|Riaan|Werner|Wiaan',
        'Beukes|Bezuidenhout|Diergaardt|Engelbrecht|Harmse|Jansen|Kisting|Kotzé|Swartbooi|Van Wyk|Visser|Wohlers'],
      [40, 'Elago|Mateus|Ndeulita|Sakaria|Simeon|Tangeni|Tuhafeni|Petrus|Johannes|Festus',
        'Hamutenya|Haufiku|Iipumbu|Kambonde|Kapuka|Nakale|Ndjoze|Nghipondoka|Shikongo|Shilongo|Uugwanga']),
    ZIM: G([100,
      'Blessing|Farai|Givemore|Kuda|Kudakwashe|Munyaradzi|Ngoni|Nyasha|Panashe|Shingai|Simbarashe|Tafadzwa|Takudzwa|Tapiwa|Tatenda|Tendai|Tinashe|Tonderai',
      'Chibanda|Chikowore|Chinyama|Dube|Gumbo|Hove|Madziva|Makoni|Manyika|Marufu|Mawere|Mlambo|Moyo|Mpofu|Mutasa|Ncube|Nyathi|Nyoni|Shumba|Sibanda|Tshuma|Zhou|Zvobgo']),
    USA: G([100,
      'Austin|Brandon|Bryce|Chase|Cody|Cole|Colton|Dalton|Garrett|Hunter|Jared|Logan|Mason|Parker|Tanner|Trevor|Tyler|Wyatt',
      'Bauer|Becker|Brewer|Callahan|Carver|Fischer|Garrison|Hendricks|Kowalski|McAllister|Novak|Ramsey|Sorensen|Stratton|Whitaker|Yoder']),
    GER: G([100,
      'Dominik|Fabian|Felix|Florian|Jannik|Jonas|Julian|Leon|Lukas|Maximilian|Moritz|Niklas|Paul|Tim|Tobias',
      'Bauer|Becker|Hartmann|Hoffmann|Keller|Krause|Lehmann|Meier|Neumann|Richter|Schröder|Schulz|Vogel|Wagner|Weiß|Zimmermann']),
    NED: G([100,
      'Bas|Bram|Daan|Jesse|Joost|Koen|Lars|Luuk|Niels|Ruben|Sem|Stijn|Thijs|Tim|Wouter',
      'Bakker|de Graaf|de Groot|de Wit|Dekker|Hendriks|Jansen|Kok|Meijer|Mulder|Peters|Smit|van Dam|Vos|Willems']),
    POL: G([100,
      'Bartosz|Dawid|Filip|Jakub|Kacper|Kamil|Krzysztof|Łukasz|Mateusz|Michał|Paweł|Piotr|Szymon|Tomasz|Wojciech',
      'Dąbrowski|Grabowski|Jankowski|Kaczmarek|Kowalczyk|Krawczyk|Mazur|Pawlak|Piotrowski|Sikora|Wieczorek|Wojciechowski|Zając']),
    RUS: G([100,
      'Aleksandr|Alexei|Andrei|Artem|Dmitri|Egor|Ilya|Ivan|Kirill|Maksim|Mikhail|Nikita|Pavel|Roman|Sergei|Vladimir',
      'Belov|Bogdanov|Gusev|Kiselev|Kozlov|Lebedev|Makarov|Morozov|Nikitin|Orlov|Pavlov|Romanov|Smirnov|Sokolov|Zaitsev']),
    SWE: G([100,
      'Albin|Anton|Axel|Emil|Erik|Filip|Gustav|Hampus|Isak|Jesper|Johan|Linus|Oskar|Viktor',
      'Andersson|Berg|Bergström|Ekström|Eriksson|Hedlund|Holm|Lindberg|Lindgren|Lundqvist|Nilsson|Nyström|Sandberg|Sjöberg|Wallin']),
    KEN: G([100,
      'Alvin|Brian|Collins|Daniel|Dennis|Eric|Felix|Jacob|Kevin|Oscar|Samuel|Victor|Willy',
      'Barasa|Juma|Kamau|Kiprotich|Mugo|Mwangi|Njoroge|Ochieng|Odhiambo|Omondi|Onyango|Owino|Wafula|Wanjala|Wekesa']),
  };
  // Pays sans liste propre : la langue la plus proche.
  const PROCHE = Object.freeze({ URU:'ARG', CHI:'ARG', BRA:'POR', BEL:'FRA', SUI:'GER', CAN:'USA', HKG:'ENG', UAE:'ENG' });
  const nations = Object.freeze(Object.keys(LISTES));
  const groupes = nation => LISTES[nation] ?? LISTES[PROCHE[nation]] ?? null;
  const hache = texte => { let h = 0x811c9dc5; for (const c of String(texte)) { h ^= c.codePointAt(0); h = Math.imul(h, 0x01000193) >>> 0; } h ^= h >>> 15; h = Math.imul(h, 0x2c1b3c6d) >>> 0; h ^= h >>> 12; return h >>> 0; };
  const groupe = (liste, h) => { let r = h % 100; for (const g of liste) { if (r < g[0]) return g; r -= g[0]; } return liste[0]; };
  const RESERVES = new Set(reserves);
  // Présidents et directeurs sportifs de départ (pres-<club>, ds-<club>) : le pack les remplace aussi par leur nom.
  let bureaux = null;
  const nomBureau = (clubId, id) => nom(nationDuClub(clubId), 'board:' + id, null, 'bureau');
  const bureauxDeDepart = () => {
    if (!bureaux) { bureaux = new Set(); for (const id of Object.keys(clubsNation)) for (const r of ['pres-', 'ds-']) { const n = nomBureau(Number(id), r + id); if (n) bureaux.add(n); } }
    return bureaux;
  };
  const libre = (essai, pris, mode) => !(pris && pris.has(essai)) && (mode === 'brut' || !RESERVES.has(essai) && (mode === 'bureau' || !bureauxDeDepart().has(essai)));
  // Nom d'une personne de cette nation, tiré par sa clé ; `pris` (Set de noms) : premier nom libre.
  // mode 'brut' : premier tirage, sans les noms réservés (nom recalculable du staff) ; 'bureau' : sans les dirigeants.
  // Nation sans liste : null (l'appelant garde son ancien générateur).
  function nom(nation, cle, pris = null, mode = null) {
    return nomDansListe(groupes(nation), cle, pris, mode);
  }
  // `exclus` : combinaisons « Prénom Nom » qui ne doivent jamais sortir (personne réelle ; berceaux.json, territoires[].exclus).
  function nomDansListe(liste, cle, pris = null, mode = null, exclus = null) {
    if (!liste) return null;
    for (let k = 0; k < 240; k++) {
      const h = hache(cle + '|nom|' + k), g = groupe(liste, h), p = g[1][hache(cle + '|prenom|' + k) % g[1].length], n = g[2][hache(cle + '|famille|' + k) % g[2].length];
      const essai = p + ' ' + n;
      if (exclus?.has(essai)) continue;
      if (libre(essai, pris, mode)) return essai;
    }
    // Listes épuisées pour ce groupe de noms : prénom composé (usage courant des listes d'espoirs du jeu).
    for (let k = 0; k < 4000; k++) {
      const g = groupe(liste, hache(cle + '|compose|' + k)), a = g[1][hache(cle + '|a|' + k) % g[1].length], b = g[1][hache(cle + '|b|' + k) % g[1].length];
      const essai = (a === b ? a : a + '-' + b) + ' ' + g[2][hache(cle + '|n|' + k) % g[2].length];
      if (exclus?.has(essai)) continue;
      if (libre(essai, pris, mode)) return essai;
    }
    return null;
  }
  // Nation d'un club (code à trois lettres de player-facts.cjs), selon le découpage du moteur.
  const nationDuClub = id => (Object.hasOwn(clubsNation, id) ? clubsNation[id] : null) ?? null;
  // Carrière concernée : créée après ce lot.
  const actif = s => s?.nomsNationaliteVersion === 1;
  // Joueurs de complément des sélections (08/12/2026) : nom d'AFFICHAGE seul, jamais enregistré, tiré de l'identifiant
  // (aucun repère : les carrières en cours les reçoivent aussi), sans doublon dans le vivier ni avec `homonymes`.
  // Lions (BIL) : les quatre nations britanniques et irlandaise à tour de rôle.
  const LIONS = ['ENG', 'IRE', 'SCO', 'WAL'];
  // Identifiants au tirage refait (contrôle local des homonymies) : les listes de la version 1 restent figées.
  const REFAITS = new Set(['national-JPN-04', 'national-JPN-15']);
  function renforts(nation, ids, homonymes = []) {
    const pris = new Set(homonymes.map(plier)), libreVivier = { has: essai => pris.has(plier(essai)) };
    return ids.map((id, i) => {
      const essai = nom(nation === 'BIL' ? LIONS[i % LIONS.length] : nation, REFAITS.has(id) ? id + '|2' : id, libreVivier);
      if (essai) pris.add(plier(essai));
      return essai;
    });
  }
  // Noms qu'aucune personne inventée ne doit porter (staff : ajoutés à ses noms pris).
  const reserves_ = () => [...RESERVES, ...bureauxDeDepart()];
  // Joueur généré : nation donnée (pack) ou nation que le jeu lui affiche.
  // Jeune d'un territoire d'outre-mer ou du Pacifique (berceaux.cjs, lot 2) : prénom et nom de son territoire.
  const joueur = (id, pris = null, nation = null) => {
    const t = nation === null && typeof nativeBerceaux !== 'undefined' && typeof S !== 'undefined' ? nativeBerceaux.territoireDe(S, { id }) : null;
    return (t ? nomDansListe(nativeBerceaux.nomsTerritoire(t), id, pris, null, nativeBerceaux.exclusTerritoire(t)) : null) ?? joueurDuPays(id, pris, nation);
  };
  const joueurDuPays = (id, pris, nation) => { const n = nation ?? (typeof origine === 'function' ? origine(id) : null); return n ? nom(n, id, pris) : null; };

  // Joueurs de la base (décision du directeur, 07/12/2026) : seul le NOM change, et seulement quand il détonne vraiment
  // avec la nationalité affichée. Culture d'un nom : familles de listes qui contiennent à la fois le prénom et le nom.
  const FAMILLE = { ENG: 'anglo', SCO: 'anglo', WAL: 'anglo', IRE: 'anglo', AUS: 'anglo', USA: 'anglo', ESP: 'hisp', ARG: 'hisp',
    ZIM: 'afrique', KEN: 'afrique', NED: 'afrikaans' };
  const FAMILLE_GROUPE = { NZL: ['anglo', 'maori'], RSA: ['afrikaans', 'anglo', 'afrique'], NAM: ['afrikaans', 'afrique'] };
  const plier = texte => String(texte).normalize('NFKD').replace(/[̀-ͯ]/g, '').toLowerCase().replace(/[’']/g, '');
  let culture = null;
  const cultures = () => {
    if (culture) return culture;
    culture = { prenoms: new Map(), noms: new Map() };
    for (const [nation, liste] of Object.entries(LISTES)) liste.forEach((g, i) => {
      const f = FAMILLE_GROUPE[nation]?.[i] ?? FAMILLE[nation] ?? nation.toLowerCase();
      for (const [carte, mots] of [[culture.prenoms, g[1]], [culture.noms, g[2]]]) for (const m of mots) { const k = plier(m); if (!carte.has(k)) carte.set(k, new Set()); carte.get(k).add(f); }
    });
    // Listes françaises du jeu (dist/world-data.js, chargées dans la VM) : reconnaissance seulement, jamais tirées ici.
    const fr = (carte, mots) => { if (Array.isArray(mots)) for (const m of mots) { const k = plier(m); if (!carte.has(k)) carte.set(k, new Set()); carte.get(k).add('fra'); } };
    if (typeof FIRST !== 'undefined') fr(culture.prenoms, FIRST);
    if (typeof LAST !== 'undefined') fr(culture.noms, LAST);
    return culture;
  };
  // Cultures qui détonnent pour une nationalité affichée. Tout le reste est crédible ou douteux : le nom est gardé
  // (Samoans et Tongiens en Nouvelle-Zélande, Australie, Japon, Angleterre, France ; Alsaciens, Basques, Italiens chez
  // des Français ; Afrikaners en Namibie et en Angleterre ; Coréens au Japon ; Italiens, Argentins, Sud-Africains en Italie…).
  const LOIN = ['jpn', 'kor'];
  const ANGLO = ['hisp', 'fra', 'por', 'geo', 'rus', 'pol', 'rou', 'swe', ...LOIN];
  const EUROPE = ['fra', 'hisp', 'ita', 'por', 'ger', 'afrikaans', 'rou', 'pol', 'rus', 'swe', 'geo'];
  const DETONNE = {
    FRA: ['anglo', 'maori', ...LOIN], BEL: ['anglo', 'maori', ...LOIN],
    ENG: ANGLO, SCO: ANGLO, WAL: ANGLO, IRE: [...ANGLO, 'afrikaans', 'ger'], AUS: ANGLO, NZL: ANGLO,
    USA: ANGLO.filter(f => f !== 'hisp'), CAN: ANGLO,
    JPN: ['anglo', ...EUROPE], KOR: ['anglo', ...EUROPE],
    RSA: ['hisp', 'fra', 'ita', 'por', 'geo', 'rus', 'pol', 'rou', 'swe', 'fij', 'sam', 'tga', 'maori', ...LOIN],
    GEO: ['anglo', 'fra', 'hisp', 'ita', 'por', 'afrikaans', 'fij', 'sam', 'tga', 'maori', 'swe', ...LOIN],
    FIJ: ['anglo', ...EUROPE, ...LOIN], SAM: ['anglo', ...EUROPE, ...LOIN], TGA: ['anglo', ...EUROPE, ...LOIN],
    ARG: ['afrikaans', 'geo', 'fij', 'sam', 'tga', 'maori', 'swe', 'pol', 'rus', ...LOIN], URU: ['afrikaans', 'geo', 'fij', 'sam', 'tga', 'maori', ...LOIN],
    NAM: ['hisp', 'fra', 'ita', 'por', 'geo', ...LOIN],
  };
  // Prénoms d'origine anglophone d'usage courant en France : jamais un indice.
  const USAGE_FRA = new Set('kevin dylan jordan steven brandon kenny jason anthony bryan jimmy johnny tony teddy jessy wesley willy billy ryan nolan killian kylian logan ethan noah liam evan ewan nathan mathis enzo lenny warren jonathan christopher harris elliot elliott'.split(' '));
  // Prénoms portés partout (Europe, monde anglophone) : hors du Japon et du Pacifique, jamais un indice à eux seuls.
  const UNIVERSELS = new Set('paul david martin adrian benjamin ben gabriel evan hugo justin tristan elliot elliott daniel dan thomas tom simon victor oscar max leo felix adam samuel sam nathan alexander alexandre alex julian julien lucas luca luke oliver peter pierre michael mark marc sebastian christian robin dominic vincent patrick jonathan joshua noah ethan isaac jacob louis henry charles george arthur jordan dylan kevin ryan bruno marco nicolas nicholas raphael leon theo eric erik anton anthony tony andrew andre stephen steven stefan matthew james john jack joseph jean ivan killian kilian ronan ewan nolan brendan declan liam owen aidan tomas'.split(' '));
  // Forme des noms quand la liste ne les connaît pas : japonais (syllabes du japonais romanisé), océanien (syllabes
  // ouvertes, finale vocalique), coréen (noms de famille les plus courants, prénoms en deux syllabes liées).
  // Voyelle longue écrite « oh » (Ohno) et « m » devant m, b, p (Homma, Namba) : variantes de romanisation.
  const japonais = mot => {
    const m = mot.replace(/oh(?![aiueo])/g, 'o').replace(/m(?=[mbp])/g, 'n');
    return !/ea|eo|eu|oa|oe|[lvcqx]/.test(m.replace(/ch/g, 'C')) && /^(?:(?:ky|gy|sh|ch|ny|hy|my|ry|by|py|ts|[kgsztdnhbpmyrwjf])?[aiueo]{1,2}n?)+$/.test(m.replace(/([kpst])\1/g, '$1'));
  };
  const oceanien = mot => /^(?:(?:dr|ng|[bcdfghjklmnpqrstvwy])?[aeiou]{1,2})+$/.test(mot);
  // Forme océanienne marquée (voyelles liées, f, ng, v ; jamais c) : diaspora du Pacifique crédible.
  const oceanienMarque = mot => oceanien(mot) && /[aeiou]{2}|f|ng|v/.test(mot) && !mot.includes('c');
  const COREENS = new Set('kim lee park choi jung kang cho yoon jang lim han oh seo shin kwon hwang ahn song yoo hong jeon ko moon yang son bae baek heo nam noh ha kwak sung cha joo woo min ryu na jin ji um byun chae won bang'.split(' '));
  const coreen = (mot, prenom = false) => prenom ? /^[a-z]+-[a-z]+$/.test(mot) : COREENS.has(mot);
  const FORME = { JPN: m => japonais(m) || oceanien(m) || coreen(m), KOR: m => japonais(m) || oceanien(m) || coreen(m),
    FIJ: oceanien, SAM: oceanien, TGA: oceanien };
  const CREDIBLES = { JPN: ['jpn', 'kor', 'fij', 'sam', 'tga', 'maori'], KOR: ['jpn', 'kor', 'fij', 'sam', 'tga', 'maori'],
    FIJ: ['fij', 'sam', 'tga', 'maori'], SAM: ['fij', 'sam', 'tga', 'maori'], TGA: ['fij', 'sam', 'tga', 'maori'] };
  const tous = (s, l) => !!s && [...s].every(f => l.includes(f));
  function detonne(nomComplet, nation) {
    const loin = DETONNE[nation] ?? LOIN.filter(f => f !== FAMILLE[nation] && f !== String(nation).toLowerCase());
    const mots = String(nomComplet).trim().split(/\s+/);
    if (mots.length < 2) return false;
    const { prenoms, noms } = cultures();
    const prenom = plier(mots[0]), famille = plier(mots.slice(1).join(' ')).replace(/\s+/g, '');
    const fp = prenoms.get(prenom), fn = noms.get(plier(mots.slice(1).join(' ')));
    if (nation === 'FRA' && USAGE_FRA.has(prenom) && !fn) return false;
    const universel = UNIVERSELS.has(mots[0].toLowerCase()) && !FORME[nation];
    // Nom connu : toutes ses cultures détonnent, et le prénom (s'il est connu) aussi.
    if (fn) return tous(fn, loin) && !universel && (!fp || tous(fp, loin) || fn.has('fra') && /(?:ier|eau|eaux|ault|oux)$/.test(famille) && fp.has('fra'));
    // Nom inconnu, pays aux noms de forme reconnaissable (Japon, Corée, Fidji, Samoa, Tonga) : nom sans cette forme ni
    // celle d'une diaspora crédible, et prénom qui n'est d'aucune culture crédible.
    if (FORME[nation]) return !FORME[nation](famille) && !coreen(prenom, true) && !(fp && [...fp].some(f => CREDIBLES[nation].includes(f)))
      // Prénom absent des listes : sa forme japonaise (5 lettres au moins) ou océanienne marquée le rend crédible.
      && !(!fp && prenom.length >= 5 && japonais(prenom) && (nation === 'JPN' || nation === 'KOR')) && !(!fp && oceanienMarque(prenom));
    // Ailleurs : nom de forme océanienne gardé (diaspora du Pacifique) ; sinon le prénom tranche, s'il est connu, propre à
    // une culture (pas un prénom porté partout) et que toutes ses cultures détonnent.
    if (oceanienMarque(famille) || universel) return false;
    return tous(fp, loin);
  }
  // Présentation des noms de la base : prénom, puis nom en capitales.
  const commeLaBase = essai => { const i = essai.indexOf(' '); return essai.slice(0, i) + ' ' + essai.slice(i + 1).toLocaleUpperCase('fr-FR'); };
  // Renomme les joueurs de la base dont le nom détonne ; renvoie [id, ancien, nouveau] (ordre des identifiants).
  function renommerBase(joueurs) {
    const pris = new Set(joueurs.map(p => p.name)), faits = [];
    const libreBase = { has: essai => pris.has(commeLaBase(essai)) };
    for (const p of [...joueurs].sort((a, b) => (a.id < b.id ? -1 : a.id > b.id ? 1 : 0))) {
      if (!/^(?:lnr|world):/.test(p.id) || typeof origine !== 'function') continue;
      const nation = origine(p.id);
      if (!nation || !groupes(nation) || !detonne(p.name, nation)) continue;
      const essai = nom(nation, 'base:' + p.id, libreBase);
      if (!essai) continue;
      const nouveau = commeLaBase(essai);
      faits.push([p.id, p.name, nouveau]); pris.add(nouveau); p.name = nouveau;
    }
    return faits;
  }
  return Object.freeze({ VERSION: 1, nations, nom, joueur, nomBureau, reserves: reserves_, nationDuClub, actif, groupes, detonne, renommerBase, renforts });
};
// Nation d’un club du registre (même découpage que le moteur : Irlande, Écosse et Galles par identifiant pour les clubs « GB »).
module.exports.nationDuClubRegistre = function nationDuClubRegistre(club) {
  if (club?.country === 'GB') {
    if (club.id === 42) return 'IRE';
    if (club.id === 44 || club.id === 45) return 'SCO';
    if (club.id >= 46 && club.id <= 49) return 'WAL';
    return 'ENG';
  }
  return { FR: 'FRA', IE: 'IRE', IT: 'ITA', ZA: 'RSA', GE: 'GEO', NZ: 'NZL', AU: 'AUS', FJ: 'FIJ', JP: 'JPN' }[club?.country];
};
// Noms réservés du jeu de base (côté Node) : staff des registres et journalistes, que le pack remplace dans les textes.
// Sources livrées avec le moteur (registres du staff, banque de la presse), présentes aussi dans la version portable.
// distDir : dossier dist du moteur (celui du worker) ; absent, le même choix par défaut que le worker.
module.exports.reservesDeBase = function reservesDeBase(distDir) {
  const fs = require('node:fs'), staff = require('./staff.cjs'), presse = require('./press-identities.cjs');
  const noms = new Set(), registre = r => r.clubs.forEach(c => c.members.forEach(p => noms.add(p.name)));
  registre(staff.registry); registre(staff.worldRegistry);
  for (const f of fs.readdirSync(__dirname).filter(f => /^world-[a-z]+-staff-extension\.json$/.test(f)).sort()) registre(require('./' + f));
  for (const j of presse.load(distDir).journalists.values()) noms.add(j.name);
  return [...noms].sort();
};
