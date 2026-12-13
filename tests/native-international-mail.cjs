'use strict';

const assert = require('node:assert/strict');
const test = require('node:test');
const vm = require('node:vm');
const createNativeInternational = require('../native/engine/international-native.cjs');
const selections = require('../native/engine/international-selections.cjs');

const player = { id: 'lnr:hook', name: 'Joueur de référence', pos: 'Talonneur', fam: 1, age: 29, rating: 85, condition: 100, injury: 0,
 primaryPosition: 2, primaryPositions: [2], secondaryPositions: [], positionRatings: {2:85}, qualifiedFrontRowPositions: [2] };
const facts = { nations: { FRA: ['France', 'fr'] }, players: { [player.id]: { seniorNation: 'FRA', seniorCaps: 5 } } };
const dateAfter = date => new Date(Date.parse(date) + 86400000).toISOString().slice(0, 10);

function bridge({ date = '2027-01-30', opening = '2027-08-16', phase = 'league', profile, players = [player], facts: known = facts, ancien = false, posteDirect = false } = {}) {
 const ctx = vm.createContext({
  S: { club: 0, clubs: [{ id: 0, players }], phase, worldMode: { day: 0 }, ...(profile ? { national: profile } : {}) },
  CDWorldCareer: { active: () => true, calendarToday: () => date, nextOpening: () => opening },
  roleNote: p => p.rating,
  // This mail unit fixture supplies the same published position contract as
  // the full worker; aptitude calculations have their own engine suites.
  nativePositionAptitudes: { project: p => Object.fromEntries(['primaryPosition','primaryPositions','secondaryPositions','positionRatings','qualifiedFrontRowPositions'].map(key=>[key,p[key]])) },
 });
 // Parties d'avant le 07/12/2026 (journal sans marque « offresSelections ») : offres d'office, rejouées comme avant.
 if (ancien) ctx.nativeAncienOffresSelections = true;
 const international = createNativeInternational(source => vm.runInContext(source, ctx), ctx, known, true, undefined, { posteDirect });
 international.initialize(42, { nationalRole: 'dual', nation: 'FRA' });
 return {
  read: international.read,
  advance() {
   international.advance(international.read().career.date);
   if (phase !== 'ended') date = dateAfter(date);
  },
  project() {
   const model = { club: { id: 0 }, meta: { calendarToday: date, canAdvanceSeason: phase === 'ended' } };
   international.project(model);
   return model;
  },
  play(fixture) { international.command('national_play_match', { fromDate: fixture.date, fixtureId: fixture.id }); },
  take(nation, role, offerId) { international.command('national_take_job', { nation, role, offerId, confirmed: true }); },
  apply(nation) { international.command('national_apply', { nation }); },
  checkSeason: international.checkSeason,
 };
}

test('a new profile starting on the camp opening day immediately gets the call-up mail', () => {
 const date = '2027-01-31';
 const fresh = bridge({ date });
 const profile = fresh.read();
 assert.ok(profile.career.callups.some(camp => camp.nation === 'FRA' && camp.from === date));
 assert.equal(profile.mail.filter(mail => mail.nation === 'FRA' && mail.kind === 'international_callup').length, 1);
 assert.equal(profile.mail.filter(mail => mail.nation === 'FRA' && mail.kind === 'international_release').length, 1);
 assert.deepEqual(bridge({ date, profile }).read(), profile);
});

test('international mail explains the camp and records the club return exactly once after reloading', () => {
 const initial = bridge();
 initial.advance();
 const released = initial.read().mail.find(mail => mail.kind === 'international_release');
 assert.equal(released.nation, 'FRA');
 assert.equal(released.action, 'international');
 assert.match(released.body, /Tournoi du Nord 2027/);
 assert.match(released.body, /31 janvier 2027/);
 assert.match(released.body, /février 2027/);
 const camp = initial.read().mail.find(mail => mail.kind === 'international_callup');
 assert.match(camp.body, /30 joueurs/);
 assert.equal(camp.date, released.date);

 while (initial.read().career.date < '2027-02-06') initial.advance();
 const first = initial.project().international.currentManagedFixture;
 assert.equal(first.date, '2027-02-06');
 const before = initial.read();
 assert.throws(() => initial.advance(), /Joue ton match international/);
 assert.deepEqual(initial.read(), before);
 initial.play(first);
 assert.equal(initial.read().mail.filter(mail => mail.kind === 'international_result').length, 1);

 const saved = JSON.parse(JSON.stringify(initial.read()));
 const reopened = bridge({ date: saved.career.date, profile: saved });
 assert.deepEqual(reopened.read(), saved);
 while (reopened.read().career.date < '2027-02-26') {
  const fixture = reopened.project().international.currentManagedFixture;
  if (fixture) reopened.play(fixture);
  reopened.advance();
 }
 const returns = reopened.project().international.mail.filter(mail => mail.kind === 'international_return');
 assert.equal(returns.length, 1);
 assert.equal(returns[0].nation, 'FRA');
 assert.equal(returns[0].action, 'international');
 assert.equal(returns[0].title, 'Retour des internationaux : 1 joueur');
 assert.deepEqual(returns[0].players, [player.id], 'lien vers la fiche du joueur');
 assert.match(returns[0].body, /Tournoi du Nord 2027/);
 const afterReturn = JSON.parse(JSON.stringify(reopened.read()));
 const again = bridge({ date: afterReturn.career.date, profile: afterReturn });
 assert.deepEqual(again.project().international.mail.filter(mail => mail.kind === 'international_return'), returns);
 again.advance(); again.advance();
 assert.deepEqual(again.project().international.mail.filter(mail => mail.kind === 'international_return'), returns);
});

test('a closed club season retains the international date at the next opening after 2027', () => {
 const initial = bridge({ date: '2028-07-16', opening: '2028-07-18', phase: 'ended' });
 assert.throws(() => initial.checkSeason(), /Termine les journées/);
 initial.advance();
 assert.equal(initial.project().meta.calendarToday, '2028-07-17');
 assert.equal(initial.project().meta.canAdvanceSeason, false);
 initial.advance();
 const atOpening = initial.project();
 assert.equal(atOpening.meta.calendarToday, '2028-07-18');
 assert.equal(atOpening.meta.canAdvanceSeason, true);
 assert.equal(atOpening.meta.calendarCadence.canAdvance, false);
 assert.doesNotThrow(() => initial.checkSeason());
 const saved = initial.read();
 const reopened = bridge({ date: '2028-07-16', opening: '2028-07-18', phase: 'ended', profile: saved });
 assert.deepEqual(reopened.read(), saved);
 assert.equal(reopened.project().meta.calendarToday, '2028-07-18');
 assert.throws(() => reopened.advance(), /Commence la saison suivante/);
});

// Bug du 19/11/2026 : le courrier annonçait une fin de mise à disposition (13 septembre) différente de la fenêtre
// affichée par l'écran Sélections (20 septembre, retour le 21). La date du courrier suit la fenêtre stockée.
test('the call-up mail ends on the same day as the camp window shown in Selections', () => {
 const fijian = { ...player, id: 'fru:hook', name: 'Talonneur fidjien' };
 const known = { nations: { FRA: ['France', 'fr'], FIJ: ['Fidji', 'fj'] }, players: { [fijian.id]: { seniorNation: 'FIJ', seniorCaps: 9 } } };
 const career = bridge({ date: '2026-09-06', opening: '2027-08-16', phase: 'league', players: [fijian], facts: known });
 const french = date => new Intl.DateTimeFormat('fr-FR', { day: 'numeric', month: 'long', year: 'numeric', timeZone: 'UTC' }).format(new Date(date));
 while (career.read().career.date < '2026-09-22') {
  const fixture = career.project().international.currentManagedFixture;
  if (fixture) career.play(fixture);
  career.advance();
 }
 const profile = career.read();
 const camp = profile.career.callups.find(row => row.nation === 'FIJ' && row.competitionId.startsWith('pacific-nations-cup'));
 assert.equal(camp.through, '2026-09-20', 'fenêtre affichée : jusqu’au 20 septembre, retour le 21');
 const release = profile.mail.find(mail => mail.kind === 'international_release');
 assert.ok(release, 'courrier de convocation du club');
 assert.match(release.body, new RegExp(`au ${french(camp.through)} inclus`));
 assert.doesNotMatch(release.body, /13 septembre/);
});
// Décision de Léo (16/11/2026) : un seul courrier par vague de convocations, toutes sélections confondues.
test('one call-up wave with several nations produces a single club mail listing every player', () => {
 const english = { ...player, id: 'rfu:hook', name: 'Talonneur anglais' };
 const both = { nations: { FRA: ['France', 'fr'], ENG: ['Angleterre', 'gb'] },
  players: { [player.id]: { seniorNation: 'FRA', seniorCaps: 5 }, [english.id]: { seniorNation: 'ENG', seniorCaps: 7 } } };
 const career = bridge({ players: [player, english], facts: both });
 career.advance();
 const released = career.read().mail.filter(mail => mail.kind === 'international_release');
 assert.equal(released.length, 1, JSON.stringify(released.map(mail => mail.title)));
 assert.equal(released[0].title, 'Convocations internationales : 2 joueurs');
 assert.deepEqual([...released[0].players].sort(), [english.id, player.id].sort());
 assert.match(released[0].body, /France \(Tournoi du Nord 2027\) : Joueur de référence/);
 assert.match(released[0].body, /Angleterre \(Tournoi du Nord 2027\) : Talonneur anglais/);
 assert.equal(released[0].nation, undefined, 'plusieurs sélections : pas de pays unique');
});

// Candidatures (07/12/2026) : les offres d'office ne restent que pour les parties d'avant (mode « ancien ») ; en partie
// neuve, on postule à chaque poste libre 22 jours avant la date du test et les réponses favorables arrivent en offres.
// Chaque contrôle d'offre ci-dessous tourne dans les deux modes, avec les mêmes assertions.
const MODES = ['ancien', 'candidature'];
function avecOffres(mode, options = {}) {
 if (mode === 'ancien' || options.profile) return bridge({ ...options, ancien: mode === 'ancien' });
 const cible = options.date ?? '2027-01-30';
 const b = bridge({ ...options, date: new Date(Date.parse(cible) - 22 * 86400000).toISOString().slice(0, 10) });
 for (const job of b.project().international.jobs.filter(item => ['vacant', 'interim'].includes(item.status))) b.apply(job.nation);
 for (let day = 0; day < 22; day++) b.advance();
 assert.equal(b.read().career.date, cible);
 return b;
}

for (const mode of MODES) test(`a job offer reaches the mailbox once per offer and season, never for a post already held (${mode})`, () => {
 const first = avecOffres(mode);
 first.advance(); const model = first.project();
 const offers = model.international.jobs.filter(job => job.status === 'offre');
 assert.ok(offers.length > 0);
 const mailsOf = profile => profile.mail.filter(mail => mail.id.startsWith('national-offer/'));
 const sent = mailsOf(first.read());
 assert.deepEqual(sent.map(mail => mail.nation).sort(), offers.map(job => job.nation).sort());
 for (const mail of sent) {
  assert.equal(mail.action, 'national_job');
  const job = offers.find(item => item.nation === mail.nation);
  assert.equal(mail.title, selections.offerTitle(job.nation, job.name));
  assert.ok(mail.body.includes(`${job.salaryMin} à ${job.salaryMax} k€`), 'même salaire que l’onglet Offres');
  assert.ok(!sent.some(other => other !== mail && other.id === mail.id));
 }
 assert.ok(!sent.some(mail => mail.nation === 'FRA'));
 first.advance(); first.project();
 const profile = first.read();
 assert.equal(mailsOf(profile).length, offers.length);
 assert.equal(first.project().international.mail.filter(mail => mail.id.startsWith('national-offer/')).length, offers.length);
 const reloaded = avecOffres(mode, { profile, date: profile.career.date });
 reloaded.project();
 assert.deepEqual(reloaded.read(), profile);
 const again = avecOffres(mode);
 again.advance(); again.advance();
 assert.deepEqual(again.read(), profile);
});

test('French article and verb agreement for the 24 playable nations', () => {
 const names = { ENG:'Angleterre', FRA:'France', IRE:'Irlande', ITA:'Italie', SCO:'Écosse', WAL:'Pays de Galles', NZL:'Nouvelle-Zélande', AUS:'Australie', CHI:'Chili',
  HKG:'Hong Kong', RSA:'Afrique du Sud', GEO:'Géorgie', ROU:'Roumanie', ARG:'Argentine', FIJ:'Fidji', ESP:'Espagne', CAN:'Canada', URU:'Uruguay', POR:'Portugal',
  JPN:'Japon', USA:'États-Unis', SAM:'Samoa', TGA:'Tonga', ZIM:'Zimbabwe' };
 assert.equal(Object.keys(names).length, 24);
 for (const [id, name] of Object.entries(names)) assert.ok(id in selections.ARTICLES, id);
 assert.equal(selections.offerTitle('JPN', 'Japon'), 'Le Japon te veut comme sélectionneur');
 assert.equal(selections.offerTitle('USA', 'États-Unis'), 'Les États-Unis te veulent comme sélectionneur');
 assert.equal(selections.offerTitle('URU', 'Uruguay'), "L'Uruguay te veut comme sélectionneur");
 assert.equal(selections.offerTitle('FRA', 'France'), 'La France te veut comme sélectionneur');
 assert.equal(selections.offerTitle('FIJ', 'Fidji'), 'Les Fidji te veulent comme sélectionneur');
 assert.equal(selections.offerTitle('HKG', 'Hong Kong'), 'Hong Kong te veut comme sélectionneur');
});

for (const mode of MODES) test(`an announced offer stays an offer with the same conditions for weeks and after a reload (${mode})`, () => {
 const first = avecOffres(mode);
 first.advance();
 const offers = first.project().international.jobs.filter(job => job.status === 'offre');
 assert.ok(offers.length > 0);
 const snapshot = offers.map(job => [job.nation, job.salaryMin, job.salaryMax, job.contractMin, job.contractMax]);
 for (let week = 0; week < 6; week++) first.advance();
 const later = first.project().international;
 for (const [nation, ...conditions] of snapshot) {
  const job = later.jobs.find(item => item.nation === nation);
  assert.equal(job.status, 'offre');
  assert.deepEqual([job.salaryMin, job.salaryMax, job.contractMin, job.contractMax], conditions);
  // Chances : estimation du jour, toujours cohérente avec la jauge (réputation actuelle face à l'exigence figée).
  const gap = later.managerReputation - job.reputationRequired;
  assert.equal(job.chance, gap >= 5 ? 'elevees' : gap >= -5 ? 'moyennes' : 'faibles');
  const mail = later.mail.find(item => item.id.startsWith('national-offer/') && item.nation === nation);
  assert.ok(mail.body.includes(`${job.salaryMin} à ${job.salaryMax} k€`));
 }
 const profile = first.read();
 const reloaded = avecOffres(mode, { profile, date: profile.career.date });
 const again = reloaded.project().international.jobs.filter(job => job.status === 'offre').map(job => [job.nation, job.salaryMin, job.salaryMax, job.contractMin, job.contractMax]);
 assert.deepEqual(snapshot.every(row => again.some(other => JSON.stringify(other) === JSON.stringify(row))), true);
});

for (const mode of MODES) test(`a later offer from the same nation does not rewrite the archived letter (${mode})`, () => {
 const first = avecOffres(mode);
 const profile = first.read();
 const current = profile.mail.find(mail => mail.id.startsWith('national-offer/2026/'));
 assert.ok(current);
 const archived = { ...current, id: `national-offer/2025/${current.nation}`, date: '2026-01-30',
  title: 'Offre de la saison passée', body: 'Poste de sélectionneur : 1 à 2 k€ par an, 1 à 2 ans.' };
 profile.mail.push(archived);
 const restored = avecOffres(mode, { profile });
 const { mail, jobs } = restored.project().international;
 const old = mail.find(item => item.id === archived.id);
 assert.equal(old.title, archived.title);
 assert.equal(old.body, archived.body);
 assert.equal(old.offerExpired, true);
 assert.equal(jobs.find(job => job.nation === current.nation).offerId, current.id);
});

for (const mode of MODES) test(`an archived offer cannot take the current job for the same nation (${mode})`, () => {
 const first = avecOffres(mode);
 const profile = first.read();
 const current = profile.mail.find(mail => mail.id.startsWith('national-offer/2026/'));
 assert.ok(current);
 const archived = { ...current, id: `national-offer/2025/${current.nation}`, date: '2026-01-30' };
 profile.mail.push(archived);
 const restored = avecOffres(mode, { profile });
 restored.take(archived.nation, 'nation', archived.id);
 assert.deepEqual(restored.read(), profile);
});

for (const mode of MODES) test(`choosing a live offer changes the mandate once, including if the click is replayed (${mode})`, () => {
 const first = avecOffres(mode);
 const before = first.read();
 const offer = before.mail.find(mail => mail.id.startsWith('national-offer/'));
 assert.ok(offer);
 first.take(offer.nation, 'nation', offer.id);
 const after = first.read();
 assert.equal(after.role.nation, offer.nation);
 assert.equal(after.role.club, false);
 assert.equal(after.role.history.length, before.role.history.length + 1);
 assert.equal(after.mail.filter(mail => mail.id.startsWith('national-job/')).length, 1);
 assert.doesNotThrow(() => first.take(offer.nation, 'nation', offer.id));
 assert.deepEqual(first.read(), after);
});

for (const mode of MODES) test(`an accepted letter stays spent after taking another open national post (${mode})`, () => {
 // L'autre poste libre se prend par le harnais de test (prise directe, réglage absent du jeu) : seule compte ici la lettre acceptée.
 const first = avecOffres(mode, { posteDirect: true });
 const offer = first.read().mail.find(mail => mail.id.startsWith('national-offer/'));
 assert.ok(offer);
 first.take(offer.nation, 'nation', offer.id);
 const other = first.project().international.jobs.find(job => job.status !== 'en_place');
 assert.ok(other);
 const exclusive = first.read();
 assert.throws(() => first.take(other.nation, 'dual'), /prise de poste effective en club/);
 assert.deepEqual(first.read(), exclusive);
 first.take(other.nation, 'nation');
 const after = first.read();
 assert.equal(after.role.nation, other.nation);
 const restored = avecOffres(mode, { profile: after });
 restored.take(offer.nation, 'nation', offer.id);
 assert.deepEqual(restored.read(), after);
 const { mail, jobs } = restored.project().international;
 const old = mail.find(mail => mail.id === offer.id);
 assert.equal(old.offerExpired, true);
 const previousPost = jobs.find(job => job.nation === offer.nation);
 assert.ok(previousPost);
 assert.equal(previousPost.status, selections.baseStatus(after.career.seed, after.career.date, offer.nation));
 assert.equal(previousPost.offerReceived, false);
});
