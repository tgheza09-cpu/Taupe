# Rapport de validation Taupe 0.4.0

Contrôles du 19 décembre 2026 sur Linux x86_64 avec compilation croisée arm64 pour macOS. Le SDK de Sparkle 2.11.0 et ses sources ont été téléchargés et leurs empreintes vérifiées. Les outils macOS de ce SDK n’ont pas été exécutés.

## Résultats

| Domaine | Résultat | Contrôle effectué |
| --- | --- | --- |
| Interface WebKit sous Linux | Réussi | 37 contrôles avec un pont macOS simulé, dont la recherche, les réglages et les messages d’erreur |
| Pont WebKit | Vérification statique réussie | 36 noms de commandes de l’interface retrouvés dans le code natif |
| Sécurité des chemins | Réussi | 33 contrôles en C sur le filtrage des chemins, les liens, les doublons, les applications protégées et les délais |
| Migration 0 → 1 | Réussi pour les transactions en C | 10 scénarios, dont restauration après échec, arrêt forcé, fichier absent et sauvegarde altérée |
| Mise à jour | Réussi pour les règles locales | 8 tests Python du flux et de la publication, 18 cas de versions et 32 combinaisons d’état en C. La vérification cryptographique par Sparkle reste à tester sur macOS. |
| Moteur Mole | Réussi | 25 scripts, empreintes avant et après, syntaxe Bash et aperçu dry-run |
| Secrets | Réussi | Gitleaks n’a trouvé aucun secret dans les sources contrôlées |
| Workflow | Réussi | Actionlint et contrôle d’inventaire des fichiers |
| Licence | Réussi | GPL-3.0-only de la révision Mole 1.77.0 utilisée, crédits et politique de marque inclus |

## Problèmes corrigés

1. La version 0.3.0 n’avait pas de service de mise à jour. Les sources intègrent maintenant Sparkle 2.11.0, un bouton manuel, une préférence automatique désactivée par défaut et un workflow de génération du flux signé.
2. L’ancienne compilation utilisait un identifiant de bundle privé. Le code livré exige maintenant un identifiant public configuré dans l’environnement de distribution et refuse l’identifiant de développement par défaut.
3. La migration pouvait perdre les données si elle était interrompue entre deux écritures. La migration utilise maintenant une sauvegarde journalisée, des empreintes SHA-256, un renommage atomique et une restauration bloquante si la sauvegarde est suspecte.
4. Les contrôles précédents n’examinaient que le début de l’historique. Les statistiques lisent maintenant tout le journal, tandis que l’interface limite uniquement l’affichage récent.
5. Le cache de Taupe et les fichiers temporaires n’étaient pas décrits comme une politique. Ils sont regroupés sous Application Support/Taupe, avec un dossier Caches/Mole et un dossier Temporary créés avec des permissions privées.
6. Le script de test Linux échouait avec une erreur de fichier introuvable quand Zig n’était pas installé. Il affiche maintenant la dépendance et accepte explicitement `ZIG=/chemin/vers/zig`.
7. La distribution pouvait être vérifiée seulement comme une archive. Le workflow de release prévoit désormais la signature imbriquée, la notarisation, l’agrafage, Gatekeeper, le contrôle du ZIP extrait, la signature du flux et la comparaison des empreintes distantes.

## Limites restantes

La compilation avec le SDK Apple, les tests Foundation et AppKit, la signature Developer ID, la notarisation, Gatekeeper, le comportement réel de Sparkle et l’installation au prochain lancement doivent encore être validés sur Mac. Le workflow de distribution exige une destination vérifiée et des clés protégées.

La compilation locale de développement exclut Sparkle et ne bénéficie ni d’une signature Developer ID ni de la notarisation Apple.

## Tailles

La compilation croisée de développement a produit un ZIP de 438 466 octets et environ 605 Ko de fichiers dans Taupe.app. La taille de la distribution finale avec Sparkle et signatures reste à mesurer.
