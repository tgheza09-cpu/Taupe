# Taupe

Utilitaire d’entretien pour les Mac Apple Silicon sous macOS 13 ou ultérieur. L’interface française repose sur AppKit et WebKit. Taupe présente les éléments à examiner, demande une sélection puis vérifie à nouveau les fichiers avant leur déplacement dans la Corbeille. Le vidage de la Corbeille est une action distincte et irréversible.

## Compiler et tester

Sur un Mac Apple Silicon avec les outils de ligne de commande Xcode et Python 3.10 ou plus récent :

```sh
python3 build.py
```

L’application et son ZIP sont générés dans `out/`. Il s’agit d’une compilation de développement, non notariée par Apple. Pour les essais, employer un compte macOS de test et des dossiers fictifs. Voir [la procédure de vérification](docs/Validation.md).

## Données et confidentialité

Le dossier `~/Library/Application Support/Taupe/` contient les réglages, le journal, les sauvegardes et les caches. Le journal peut contenir des noms de fichiers personnels. Ne pas partager ce dossier. Voir [Migration et récupération](docs/Migration.md). Les outils facultatifs peuvent solliciter Homebrew ou un serveur Ollama local déjà installé.

## Licence

Taupe est distribué sous [GPLv3](LICENSE), sans garantie. [Mole CLI](https://github.com/tw93/Mole) 1.77.0 à la révision `e9aa6e206cfbcf53554250af5c59e4224cdd2c02` fournit la prévisualisation du nettoyage. Les sources correspondantes et leurs modifications se trouvent dans Engine et engine-manifest.json. Voir [crédits et licences](CREDITS.md) et [sécurité](SECURITY.md).
