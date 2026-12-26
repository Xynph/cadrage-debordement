'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const nettoyer = require('../ci/bruit-synthese-vocale.cjs');
const absente = 'libspeechd.so.2: cannot open shared object file: No such file or directory\n';
const voix = 'ERROR: Parameter "synth" is null.\n   at: get_voices (platform/linuxbsd/tts_linux.cpp:197)\n';

test('sans synthèse vocale installée, seule l’erreur de la liste des voix est mise de côté', () => {
  assert.doesNotMatch(nettoyer(absente + voix), /ERROR:/);
  assert.match(nettoyer(absente + voix + 'ERROR: autre panne\n'), /ERROR: autre panne/);
  assert.match(nettoyer(absente + voix.replace('get_voices', 'speak')), /ERROR:/);
  assert.match(nettoyer(absente + 'SCRIPT ERROR: x\n' + voix), /SCRIPT ERROR/);
});
test('avec la synthèse vocale installée, la même erreur reste bloquante', () => assert.match(nettoyer(voix), /ERROR:/));
