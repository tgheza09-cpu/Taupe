# Taupe

Utilitaire d’entretien pour les Mac Apple Silicon sous macOS 13 ou ultérieur. L’interface française repose sur AppKit et WebKit. Taupe présente les éléments à examiner, demande une sélection puis vérifie à nouveau les fichiers avant leur déplacement dans la Corbeille. Le vidage de la Corbeille est une action distincte et irréversible.

**État de la version 0.4.0** · Les sources ajoutent les mises à jour Sparkle 2 et le premier schéma versionné des données. La validation sur Mac et la distribution signée sont en attente. Consulter le [rapport de vérification](docs/Validation-Report.md) et les [essais restant à réaliser](docs/Validation.md).

## Premier passage depuis 0.3.0

La 0.3.0 ne contient aucun outil de mise à jour. Cette première installation est manuelle.

1. Laisser finir les opérations et quitter Taupe avec ⌘Q. Dans le Finder, utiliser ⇧⌘G pour ouvrir `~/Library/Application Support/Taupe`. En conserver une copie privée par précaution. Ne jamais publier ce dossier.
2. Depuis **Releases** du dépôt officiel vérifié, choisir une version stable signée, à partir de 0.4.0. Télécharger l’archive dont le nom finit par `-macOS.zip`. Vérifier l’empreinte dans SHA256SUMS. Les archives de sources servent au développement.
3. Décompresser, déplacer Taupe.app dans Applications et remplacer l’ancienne copie. Vérifier le développeur présenté par macOS. En cas d’avertissement de sécurité ou d’origine incertaine, arrêter l’installation et vérifier la distribution. Conserver les protections de macOS.
4. Ouvrir Taupe. Au premier lancement, le programme sauvegarde les données existantes puis convertit les préférences. Contrôler les autorisations, le mode choisi et les totaux dans **Activité**. Le passage à l’identifiant public signé peut nécessiter de réaccorder certaines autorisations macOS.
5. Dans **Réglages → Mises à jour de Taupe**, choisir **Rechercher une mise à jour** ou activer **Mises à jour automatiques**.

## Mises à jour

L’option automatique est désactivée par défaut. Une fois activée, Sparkle planifie une recherche environ toutes les 24 heures lorsque Taupe fonctionne. Il prépare la version stable admissible en arrière-plan. Quitter normalement Taupe lui permet de l’installer. La nouvelle version est utilisable au lancement suivant. Un redémarrage complet du Mac est inutile. macOS peut demander une autorisation si le dossier Applications est protégé.

Une vérification manuelle reste disponible quand l’option automatique est coupée. Le panneau affiche la dernière recherche, l’état et les erreurs. Après préparation automatique, les commandes de mise à jour sont suspendues jusqu’au redémarrage. Taupe refuse la fermeture normale pendant une tâche, le nettoyage du clavier ou une écriture de préférences. Une relance manuelle demandée par Sparkle attend leur fin. Éviter de forcer l’arrêt pendant ces opérations.

Le flux est la pièce jointe `appcast.xml` de la dernière release stable sur GitHub. Le dépôt de confiance et la clé publique sont fixés à la compilation. Le flux et le ZIP nécessitent chacun une signature Ed25519. Les paquets d’installation, canaux de test, versions avec suffixe et rétrogradations sont écartés. La chaîne de distribution exige également Developer ID, le runtime renforcé, la notarisation et la validation par Gatekeeper.

## Données et confidentialité

Le dossier `~/Library/Application Support/Taupe/` regroupe les réglages, le journal, les sauvegardes, les caches locaux et les fichiers temporaires. Le journal peut contenir des noms de fichiers personnels. Les statistiques distinguent les éléments déplacés de l’espace estimé après vidage de la Corbeille. Voir [Migration et récupération](docs/Migration.md).

macOS gère ses autorisations et les préférences standard de Sparkle. Sparkle utilise également les emplacements système pour son cache et l’installation. Les recherches contactent GitHub et son hébergement de fichiers. L’envoi du profil système est désactivé. Les outils facultatifs peuvent contacter Homebrew ou les services de mise à jour Apple. L’assistant local nécessite un serveur Ollama déjà installé et configuré sur la machine.

## Compiler et tester

Sur un Mac Apple Silicon avec Xcode et Python 3.10 ou plus récent, depuis la racine du projet, exécuter les commandes suivantes.

```sh
python3 build.py
```

La compilation locale produit `out/Taupe-0.4.0/Taupe.app` avec signature ad hoc, sans accès à un flux. Cette édition sert au développement. Elle utilise le même dossier de données que l’application installée. Pour les essais, employer un compte macOS de test.

Pour tester le framework officiel, les outils de signature sur une clé éphémère et l’interface avec Node.js 22, utiliser le parcours suivant.

```sh
python3 tools/fetch.py
python3 tools/mac_test.py
npm install --no-save --ignore-scripts --no-package-lock playwright@1.56.1
./node_modules/.bin/playwright install webkit
bash verify.sh
```

Le SDK de Sparkle est téléchargé et vérifié par SHA-256. Les fichiers de développement restent hors du ZIP distribué. La compilation de test avec Sparkle utilise une identité fictive et ne doit jamais être distribuée ou lancée pour rechercher de vraies versions.

Les mainteneurs trouveront les prérequis de signature et les deux modes de GitHub Actions dans [Publication](docs/Publication.md). Les procédures ne changent jamais automatiquement la visibilité du dépôt.

## Licence

Taupe est distribué sous [GPLv3](LICENSE), sans garantie. [Mole CLI](https://github.com/tw93/Mole) 1.77.0 à la révision `e9aa6e206cfbcf53554250af5c59e4224cdd2c02` fournit la prévisualisation du nettoyage. Les sources correspondantes et leurs modifications se trouvent dans Engine et engine-manifest.json. Voir [crédits et licences](CREDITS.md) et [sécurité](SECURITY.md).
