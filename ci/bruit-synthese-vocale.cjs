'use strict';
// Machine Linux de CI sans synthèse vocale (libspeechd absente) : depuis que Gabi parle par défaut (19/12/2026), Godot écrit
// une erreur en listant les voix du système. Le jeu utilise alors ses prises enregistrées. Seule cette erreur exacte, et
// seulement quand la bibliothèque manque, est mise de côté ; toute autre erreur reste visible et bloquante.
const ERREUR = /^ERROR: Parameter "synth" is null\.\r?\n\s+at: get_voices \(platform\/linuxbsd\/tts_linux\.cpp:\d+\)$/gm;
module.exports = journal => /libspeechd\.so\.2: cannot open shared object file/.test(journal) ? journal.replace(ERREUR, '') : journal;
