# Recette de la version 0.4.0

## Vérifications portables

Le script verify.sh vérifie les protections des chemins, les opérations sur des fichiers fictifs, les transitions de migration et la politique des mises à jour. Les tests WebKit remplacent le pont natif par un adaptateur de test sans action destructive. Les tests Python vérifient la configuration des clés, le flux single-item, la destination GitHub, la croissance des versions et la comparaison des empreintes.

Sur Linux, installer un compilateur C, les en-têtes OpenSSL, Node.js, Playwright avec WebKit, Python 3.10+ et Zig 0.14.1. Définir ZIG avec le chemin du binaire. Lancer `python3 build.py` puis `bash verify.sh`. La compilation croisée de développement utilise des déclarations locales. La variante Sparkle est compilée en objet de test sans lien avec macOS. Aucun de ces contrôles ne valide la signature Developer ID, la compatibilité réelle du SDK Apple ou une installation de bout en bout.

## Recette macOS avant publication

Utiliser deux builds de numéros croissants sur un Mac de test, une identité et un dépôt de test contrôlés, des données fictives et aucun accès aux données personnelles. Les clés de test doivent être distinctes de la production.

| Contrôle | Résultat attendu |
| --- | --- |
| SDK Apple et Sparkle | Le workflow macOS compile, charge le framework et vérifie les signatures valides. Le ZIP et le XML altérés échouent. |
| Fondation des données | tests/mac.m lit et écrit du vrai JSON avec Foundation, conserve 1 002 événements, refuse les schémas inconnus et simule le report d’installation. |
| Passage depuis 0.3.0 | Fermer l’ancienne copie, installer manuellement la distribution signée et vérifier préférences, compteurs et sauvegarde. Le second lancement ne crée aucune nouvelle migration. |
| Échec de migration | Sur données factices, simuler une interruption avec pending, un disque saturé, des permissions incorrectes et un JSON corrompu. Comparer les octets après récupération. |
| Mode manuel | Option coupée, pas de requête automatique. Le bouton lance la recherche, permet d’annuler et signale l’absence de version plus récente. |
| Mode automatique | Option persistante après relance. La mise à jour stable est téléchargée et préparée sans relance forcée. Quitter normalement puis rouvrir et vérifier la nouvelle version. |
| Exclusion mutuelle | Démarrer une analyse ou un nettoyage pendant le téléchargement. Essayer de quitter. Ni installation ni fermeture normale pendant le travail. Refaire pendant le blocage clavier et une écriture de préférences. |
| Refus | Tester une signature absente, une mauvaise clé, un autre bundle, une URL étrangère, une préversion, un build inférieur et un fichier tronqué. L’application installée reste intacte. |
| Incidents | Couper le réseau, relancer, annuler un dialogue macOS et vérifier une installation en dossier non modifiable. Les erreurs ne doivent entraîner aucun changement de données. |
| Distribution | Télécharger depuis un navigateur, conserver la quarantaine, contrôler Developer ID, ticket et Gatekeeper puis comparer les empreintes, le tag Git, l’appcast public et les sources jointes. |

Documenter la version du système, le matériel, le build, le commit et le résultat de chaque essai. Toute défaillance de signature ou d’intégrité doit interrompre la diffusion.
