'use strict';

function checkpointToRemove(safety, reserveBytes) {
 if (!safety) return null; // Compatible with the pre-safety engine.
 if (safety.error) throw Error('Copies de sécurité QA illisibles : ' + safety.error);
 if (safety.entries.length < safety.maxEntries && safety.usedBytes + reserveBytes <= safety.maxBytes) return null;
 const oldest = safety.entries.slice().sort((a, b) => String(a.createdAt).localeCompare(String(b.createdAt)) || a.id.localeCompare(b.id))[0];
 if (!oldest) throw Error('La copie de recette dépasse la capacité de stockage annoncée.');
 return oldest;
}

module.exports = {checkpointToRemove};
