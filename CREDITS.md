# Crédits et licences

TAUPE est une interface indépendante pour macOS. Le code propre au projet, son interface et son icône sont distribués sous GPL-3.0-only. Voir LICENSE. Le projet ne bénéficie d’aucune affiliation ou approbation de Mole, MacPaw ou Apple.

## Mole CLI pour macOS

Merci à Tw93 et aux contributeurs de [Mole](https://github.com/tw93/Mole). Le programme source indique la version **1.77.0** à la [révision exacte e9aa6e206cfbcf53554250af5c59e4224cdd2c02](https://github.com/tw93/Mole/tree/e9aa6e206cfbcf53554250af5c59e4224cdd2c02). Le fichier LICENSE reproduit la GPLv3 de cette révision. Le nom et le logo de Mole restent ceux du projet amont. Voir la politique de marque dans licenses/Mole-trademark.md.

Les 25 scripts Bash livrés pour la prévisualisation sont fournis en clair dans Engine. Les modifications de Taupe concernent notamment le rangement des fichiers et le relevé des propositions séparées par des octets nuls. Les fichiers changés portent une mention datée. Le manifeste engine-manifest.json indique pour chacun les empreintes SHA-256 avant et après adaptation. Le module commercial Mole for Mac et ses ressources ne sont pas intégrés.

## Sparkle

Le service de mise à jour des distributions macOS repose sur [Sparkle 2.11.0](https://github.com/sparkle-project/Sparkle/tree/bef2743ccad93e1c04e70c44cd80252d90d2637f). Merci à Andy Matuschak, Mayur Pawashe et aux autres contributeurs. La licence MIT et les avis des composants sont reproduits dans licenses/Sparkle-2.11.0.txt, également inclus dans les ressources des distributions avec Sparkle. La distribution utilise le framework officiel sans les en-têtes, modules et services XPC optionnels.

Les frameworks système sont fournis par macOS. Les outils de test et de compilation ne sont pas embarqués dans l’application.
