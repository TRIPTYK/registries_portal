# Dépendances du monorepo — catalog et overrides

Les versions des paquets tiers sont décidées dans `pnpm-workspace.yaml`, pas dans chaque `package.json` : le `catalog:` porte la version déclarée, et `overrides` force la résolution quand une seule version doit exister dans tout l'arbre.

Une lib écrit `"paquet": "catalog:"` dans ses dépendances ; la version vit à un seul endroit. `overrides` s'ajoute au catalog pour les paquets dont **deux copies dans l'arbre changent le comportement** (`fastify`, `zod`, `@mikro-orm/*`, `@glimmer/component`, `pdfkit`), et non pour ceux où une duplication est seulement un gaspillage d'octets.

## pdfkit : une seule version, parce que la mise en page suit la mesure

`pdfkit` est pinné sur **0.16.0** (catalog + override) et `@types/pdfkit` sur ^0.17.6, pour les trois paquets qui le déclarent : [[@libs/access-registry-backend]], [[@libs/incident-registry-backend]] et [[@libs/backend-shared]] (devDependency, pour ses tests).

La raison n'est pas l'hygiène. [[@libs/backend-shared/src/pdf/text.ts]] est typé structurellement (`PdfTextDoc`) et ne dépend donc pas de pdfkit : les métriques qu'il utilise (`widthOfString`, `heightOfString`) viennent du pdfkit **du consommateur**. Or toute la mise en page des exports est dérivée de ces mesures ([[access-registry#Export PDF : mise en page mesurée]]). Tant que les registres tournaient sur 0.15.2 et 0.16.0, une mise en page validée sur un registre n'était pas validée sur l'autre, et les exports sont des pièces de conformité.

L'alignement 0.15.2 → 0.16.0 du registre des incidents n'a déplacé **aucune métrique** : les 421 mesures comparées entre les deux versions (polices standard Helvetica/Times/Courier, tailles 7 à 16, `widthOfString` et `heightOfString`) sont identiques au bit près, et les suites PDF des deux registres — qui comptent les `/Type /Page` du buffer — passent sans changement d'assertion.
