# GomaVilleTech

Application web progressive (PWA) d'information technologique éditée par **DALZON ENTREPRISE**.

## Positionnement
- Actualités et dossiers sur les technologies dans le monde.
- Rubrique dédiée aux communiqués et projets officiels de DALZON ENTREPRISE.
- Interface responsive, recherche, filtres, favoris locaux et thème clair/sombre.
- Installation sur mobile et cache de l'application pour une ouverture hors connexion.

## Fichiers
- `index.html` : application et interface.
- `manifest.webmanifest` : identité et paramètres PWA.
- `sw.js` : cache de l'application et stratégie de mise à jour.
- `icon.svg` : icône.

## Déploiement
Le dépôt peut être publié avec GitHub Pages depuis la branche `main`, dossier `/(root)`. Le site doit être servi en HTTPS pour l'installation PWA et le service worker.

## Publication éditoriale
Les articles actuellement intégrés sont des contenus de démarrage et des exemples éditoriaux. La rédaction doit vérifier les faits, les dates, les liens et les droits des images avant toute publication officielle. Les articles de DALZON ENTREPRISE doivent être remplacés par des annonces confirmées.

## Limites de cette première version
Il s'agit d'une PWA statique : les favoris et préférences sont stockés sur l'appareil. Il n'existe pas encore de compte utilisateur, de base de données partagée, de panneau d'administration connecté, ni de flux d'actualités automatique. Pour ces fonctions, connecter un backend/CMS avec authentification et gestion éditoriale sécurisée.
