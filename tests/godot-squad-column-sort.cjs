'use strict';
const assert=require('node:assert/strict');
require('./helpers/tri-effectif.cjs')('Effectif : chaque colonne triable, liste complète et scroll interne sans mutation',
 'godot-squad-column-sort.gd',process.env.CD_GODOT_EXECUTABLE,report=>assert.equal(report.profile_unchanged,true));
