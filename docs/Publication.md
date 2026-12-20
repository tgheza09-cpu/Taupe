# Distribuer Taupe

Le nom choisi est **Taupe**. L’identité du propriétaire provient du compte GitHub authentifié et vérifié. Aucune adresse e-mail ne sert d’identifiant de dépôt. Les sources ne contiennent aucune clé de production. Le flux du client est fixé à la compilation sur `https://github.com/PROPRIETAIRE/Taupe/releases/latest/download/appcast.xml`.

## 1. Contrôler la destination et les droits

1. S’authentifier dans l’interface GitHub ou via `gh auth login --web`. Contrôler le compte avec `gh api user --jq .login` puis le propriétaire et le dépôt choisis. Vérifier également le droit de publier et le droit d’administrer les paramètres du dépôt. En cas d’ambiguïté, arrêter avant tout transfert.
2. Utiliser un dépôt vide privé au départ. Ne jamais écraser un dépôt existant. Initialiser Git dans le dossier décompressé, sur main. Utiliser une adresse de commit de confidentialité GitHub. Ajouter seulement les sources livrées, y compris .github et .gitignore. Contrôler `git diff --cached --stat`, `python3 tools/audit.py` et `gitleaks dir --redact .`. Après le commit, exécuter `gitleaks git --redact --log-opts=--all .`. Examiner manuellement les commits, les auteurs et crédits, les chemins, les images, les archives, les droits sur les contributions et les éventuels journaux de CI.
3. Vérifier la GPLv3 de Mole, la liste des scripts et les avis de Sparkle dans CREDITS.md. Confirmer les droits GPLv3 sur l’icône et les changements. N’ajouter aucun élément graphique ou binaire tiers dont les droits seraient incertains.
4. Une fois la destination vérifiée et l’accès autorisé, pousser ce commit dans le dépôt privé. Contrôler ses identifiants via la commande suivante en remplaçant PROPRIETAIRE.

```sh
gh api repos/PROPRIETAIRE/Taupe --jq '{full_name,id,owner_id:.owner.id,visibility,default_branch,permissions}'
```

## 2. Configurer les signatures en dehors du dépôt

Il faut un certificat **Developer ID Application** valide exportable avec sa clé privée, un accès au service de notarisation Apple pour la même équipe et une paire Ed25519 dédiée à Taupe. Le nom légal du signataire peut être visible dans la signature de l’application. Vérifier cet élément avant publication. Utiliser une clé d’équipe App Store Connect compatible avec notarytool.

Sur un Mac de confiance, récupérer le SDK avec `python3 tools/fetch.py`. Pour une première génération, utiliser un compte de trousseau distinct afin de ne pas réutiliser la clé d’une autre application.

```sh
.sdk/2.11.0/bin/generate_keys --account Taupe
.sdk/2.11.0/bin/generate_keys --account Taupe -p
```

Conserver la clé privée dans le Trousseau avec une sauvegarde chiffrée séparée. Pour le déploiement, utiliser l’option `-x` de generate_keys avec le même compte et un fichier temporaire privé hors du dépôt. Enregistrer sa valeur directement comme secret protégé via l’interface GitHub ou l’entrée standard de gh secret set, puis retirer la copie temporaire. Ne jamais utiliser le chat, un commit, les arguments de lancement d’un workflow ou les journaux pour transmettre ces valeurs.

Dans **Settings → Environments**, créer l’environnement **distribution**, le restreindre à main et demander une approbation indépendante lorsque disponible. Protéger main et les tags v*. Les contrôles sur pull request ne reçoivent aucun secret de signature. Examiner le code du commit approuvé, y compris les scripts et les workflows, avant de lui ouvrir les accès.

| Variable d’environnement GitHub | Valeur attendue |
| --- | --- |
| TAUPE_REPOSITORY | Nom exact PROPRIETAIRE/Taupe |
| TAUPE_REPOSITORY_ID, TAUPE_OWNER_ID | Les deux identifiants numériques GitHub, dans cet ordre |
| TAUPE_BUNDLE_ID | Identifiant public stable de l’application sous un domaine contrôlé, par exemple io.github.PROPRIETAIRE.Taupe |
| TAUPE_APPROVED_SHA | SHA complet à 40 caractères du commit relu sur main |
| TAUPE_FIRST_RELEASE | yes pour la première release stable seulement. Retirer ensuite |
| APPLE_TEAM_ID | Équipe du certificat Developer ID, 10 caractères |
| SPARKLE_PUBLIC_KEY | Clé publique Ed25519 en Base64 fournie par generate_keys -p |

| Secret de l’environnement distribution | Contenu |
| --- | --- |
| APPLE_P12_BASE64 | Export PKCS#12 chiffré avec certificat et clé privée, en Base64 sur une ligne |
| APPLE_P12_PASSWORD | Mot de passe de cet export uniquement |
| ASC_KEY_BASE64 | Fichier de clé d’équipe .p8 de notarisation en Base64 sur une ligne |
| ASC_KEY_ID et ASC_ISSUER_ID | Identifiants de la clé d’équipe et de l’émetteur |
| SPARKLE_PRIVATE_KEY | Valeur Base64 déjà exportée par generate_keys -x, graine de 32 octets, sans double encodage |

Le jeton d’exécution GitHub est fourni par Actions. Seul le travail de publication possède le droit d’écriture sur le contenu. Le trousseau de signature est temporaire. Les secrets n’entrent pas dans les sources, le Info.plist ou les artefacts. Le ZIP conserve uniquement les signatures et les informations publiques normales de l’éditeur.

## 3. Répéter avant de rendre le dépôt public

- Valider version.json, le numéro de build et le dossier de destination. Une version stable suit x.y.z, chaque composante entre 0 et 9999 sans zéro initial superflu. À chaque release, incrémenter aussi le build.
- Exécuter **Actions → Publier une version stable → private-check** sur main. Le workflow contrôle l’inventaire, les secrets et l’historique, compile sur macOS, teste la migration, WebKit, Sparkle et des signatures éphémères. Il télécharge le SDK et ses sources avec empreintes épinglées.
- Le travail protégé vérifie les identifiants du dépôt, la visibilité privée et le commit approuvé. Il contrôle la correspondance des clés, signe le framework de l’intérieur vers l’extérieur puis l’application avec runtime renforcé. Il soumet le paquet à Apple, exige le statut Accepted, agrafe le ticket et contrôle codesign, stapler et spctl. Il recompresse avec ditto et vérifie l’extraction avant la signature du ZIP et du flux par sign_update. Cette répétition transmet le paquet à Apple pour notarisation. Elle ne crée aucune release et ne conserve aucun artefact GitHub.
- Compléter [la recette macOS](Validation.md) dans un environnement isolé. Examiner aussi les logs et les métadonnées du dépôt privé, qui pourraient devenir visibles. Confirmer le feu vert pour le propriétaire et le contenu exacts avant de changer manuellement la visibilité du dépôt. Le workflow ne modifie jamais cette visibilité.

## 4. Publier et vérifier

Relancer le même workflow depuis main avec **public-release** sur le dépôt public vérifié. L’identité du dépôt, la clé publique, l’équipe, le bundle, la version et le build doivent rester cohérents avec release.json de la dernière stable. Le premier passage concerne un dépôt sans release stable. La présence d’une release non gérée au préalable demande une revue explicite de la continuité.

Le workflow crée d’abord un brouillon contenant le ZIP macOS, les sources Taupe du commit exact, les sources épinglées de Sparkle, appcast.xml, release.json et SHA256SUMS. Il compare chaque empreinte envoyée à GitHub à son fichier local avant publication. Il publie la release stable, vérifie le tag, la dernière release et les octets de l’URL publique du flux. Un brouillon incomplet reste à examiner. En cas d’erreur après publication, vérifier d’abord l’état public avant de réessayer.

Le flux ne contient que la dernière stable pour macOS 13 et Apple Silicon. Ne pas le modifier après signature. Garder les anciennes releases et sources disponibles. Une hausse du minimum macOS, un déplacement du dépôt, un changement d’identité ou de clé exigent un plan de transition préalable. Ne jamais marquer une préversion comme dernière stable.

## Références

- [Documentation Sparkle](https://sparkle-project.org/documentation/) et [réglages Sparkle](https://sparkle-project.org/documentation/customization/)
- [Notarisation Apple](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)
- [API GitHub Releases](https://docs.github.com/en/rest/releases/releases) et [environnements de déploiement](https://docs.github.com/en/actions/how-tos/deploy/configure-and-manage-deployments/manage-environments)
