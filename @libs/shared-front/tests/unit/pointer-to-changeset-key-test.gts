import { describe, it, expect as hardExpect } from 'vitest';
import { pointerToChangesetKey } from '#src/services/handle-save.ts';

const expect = hardExpect.soft;

describe('pointerToChangesetKey | Unit', () => {
  // Table-driven on purpose: the regression this guards (a key that keeps its
  // slashes, so it matches no field and the server error stays invisible on
  // EVERY form of the product) only shows up on the nested cases, while the
  // tolerated shapes below document the contract the function must keep.
  //
  // @lat: [[frontend/shared-front#Erreur serveur de champ → clé de changeset]]
  it('converts a JSON:API field pointer into the dotted key a changeset indexes by', () => {
    const cases: [pointer: string, key: string][] = [
      // Chemin imbriqué : le cas qui cassait tout, slashes conservés.
      [
        '/data/attributes/correctiveActions/0/completedAt',
        'correctiveActions.0.completedAt',
      ],
      // Attribut de premier niveau.
      ['/data/attributes/clientCode', 'clientCode'],
      // Pointer déjà pointé : laissé intact, pas de double conversion.
      [
        '/data/attributes/correctiveActions.0.completedAt',
        'correctiveActions.0.completedAt',
      ],
      // Slash de tête doublé : toléré à dessein, au cas où un module
      // contournerait la normalisation du backend.
      ['//data/attributes/severityOverall', 'severityOverall'],
    ];

    for (const [pointer, key] of cases) {
      expect(pointerToChangesetKey(pointer), pointer).toBe(key);
    }
  });
});
