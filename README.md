# NEWS +

NEWS + est un média numérique consacré à l’actualité technologique à Goma, en RDC, en Afrique et dans le monde.

## Rubriques
- Actualités des entreprises technologiques et de l’innovation.
- Dossiers sur les entreprises et hubs de Goma.
- Intelligence artificielle, cybersécurité, énergie, télécoms et économie numérique.
- Lecteurs radio et télévision prêts à recevoir les flux officiels.
- PWA installable, recherche, favoris et thèmes clair/sombre.

## Diffusion en direct
Les lecteurs radio et télévision sont intégrés. Pour activer la diffusion, renseigner les URL officielles audio et vidéo dans LIVE_CONFIG dans index.html. Les lecteurs restent en attente tant qu’aucun flux réel n’est configuré.

## Ligne éditoriale
Les actualités externes affichent leur média source et renvoient vers l’article original. Les dossiers sur les entreprises locales sont identifiés comme présentations d’écosystème et ne doivent pas être présentés comme des annonces récentes sans vérification.


## Référencement Google

Les fichiers de référencement sont à la racine du site :
- `/robots.txt` autorise l’exploration publique et indique le sitemap.
- `/sitemap.xml` déclare l’URL publique principale.
- La page d’accueil contient une URL canonique, des métadonnées Open Graph/Twitter et des données structurées Schema.org.
- Le service worker est enregistré automatiquement et son cache est versionné pour prendre en compte les mises à jour.

### Google Search Console
Après déploiement, ouvrir la propriété du domaine ou de l’URL dans Google Search Console, puis envoyer :
`https://news.dalzonshule.com/sitemap.xml`

La balise ou le fichier de validation HTML Google ne peut être ajouté qu’avec le jeton exact fourni par Google. Ne pas inventer ce jeton. Si la propriété de domaine `dalzonshule.com` est déjà vérifiée dans Search Console, vérifier que le sous-domaine `news.dalzonshule.com` apparaît dans cette propriété avant de créer une validation supplémentaire.

### Limites actuelles
Le site reste une application monopage : le sitemap ne référence donc que la page d’accueil. Pour obtenir des résultats Google indépendants pour chaque article et une présence adaptée à Google Actualités, il faudra publier les articles sur des URL individuelles avec leurs propres métadonnées et données structurées.
