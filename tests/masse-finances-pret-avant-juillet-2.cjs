'use strict';
// Masse de Finances = effectif × 52 chaque semaine avant le 1er juillet, avec un prêt plus un libre et un achat (voir tests/helpers/masse-finances-juillet.cjs).
require('./helpers/masse-finances-juillet.cjs').variante(['pret', 'libre', 'achat']);
