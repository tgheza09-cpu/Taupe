# Données et récupération

Toutes les références ci-dessous sont relatives à `~/Library/Application Support/Taupe/`. Le verrou de session `Settings/session.lock` est acquis avant l’ouverture des préférences et la récupération. La migration intervient au démarrage, avant le lancement de WebKit ou de Sparkle.

| Données de 0.3.0 | Passage du schéma 0 au schéma 1 |
| --- | --- |
| Settings/preferences.json | Préserve authorization, setupComplete et les champs inconnus. Ajoute schemaVersion égal à 1 et les valeurs par défaut absentes. |
| Logs/activity.json | Sauvegardé octet par octet et laissé en place. Les compteurs sont calculés sur tout le journal, même au-delà des 1 000 lignes affichées. |
| Settings/Mole | Liste de protection conservée. |
| Caches et fichiers temporaires | Aucune donnée de migration dans ces dossiers. |

Les préférences de mise à jour introduites après 0.3.0 restent dans les préférences standard de Sparkle sous l’identifiant public stable. La migration 0 vers 1 ne les modifie pas.

## Transaction

1. Toute transaction interrompue dans Backups/pending est traitée avant la lecture ordinaire. Les dossiers doivent appartenir à l’utilisateur. Les liens symboliques sont refusés. Les copies de données refusent également les liens physiques multiples.
2. Une version future du schéma, du JSON illisible ou un historique incompatible interrompent l’ouverture. Les données originales restent en place. Le schéma 1 est relu sans nouvelle migration.
3. La conversion en mémoire est validée par un aller-retour JSON. Un répertoire privé est créé dans Backups. Chaque copie est accompagnée d’un indicateur binaire de présence d’un octet et d’une empreinte SHA-256 de 32 octets. Les fichiers absents ont un marqueur nul. Le répertoire devient pending une fois la copie terminée.
4. Un fichier de préférences temporaire est écrit puis synchronisé sur le disque et renommé sur le même volume. Après relecture et comparaison, le répertoire pending est renommé en v0-v1-saved suivi d’un identifiant unique. Cette opération valide la migration.
5. Si la vérification échoue ou si un lancement trouve encore pending, le programme contrôle la sauvegarde puis restaure les anciennes préférences par renommage, ou retire le nouveau fichier si aucun n’existait. Le journal original est déjà en place. Après récupération, la copie reste dans v0-v1-restored. Si la sauvegarde des préférences est illisible ou endommagée, le démarrage est bloqué et pending conservé.

La restauration porte sur les données modifiées par la migration. Elle ne réinstalle aucune ancienne application. Les copies locales ne remplacent pas une sauvegarde indépendante du disque. Les empreintes détectent les altérations accidentelles et ne constituent pas une authentification contre un acteur contrôlant déjà la session.

## En cas de blocage

Quitter Taupe et conserver une copie privée du dossier entier, y compris pending. Vérifier l’espace disponible et les droits du dossier, puis relancer. En cas d’échec persistant, travailler uniquement sur une copie. Pour repartir d’une sauvegarde indépendante complète et vérifiée, déplacer le dossier actuel en lieu sûr, remettre la sauvegarde au même emplacement puis ouvrir une version compatible. Ne pas mélanger plusieurs générations de fichiers. Éviter de remettre un ancien journal sur un journal plus récent.

## Évolution

Pour une évolution ultérieure, ajouter une étape par numéro de schéma et garder les lecteurs existants. Avant de modifier un autre fichier, étendre la sauvegarde, la validation et la restauration à chacun des fichiers touchés. Tester un arrêt après chaque écriture et l’idempotence du redémarrage. Conserver l’identifiant public, le dossier et la clé de signature entre versions.
