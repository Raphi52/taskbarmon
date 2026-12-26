# Taskbar Mon (nom de travail)

Jeu gratuit pour Windows. Les Mons vivent dans un espace libre de la barre des tâches.
Si le jeu ne peut pas vérifier la place disponible, la bande reste juste au-dessus.
L'aventure se termine **sans clic, sans achat et sans Steam**. Le marché Steam reste à valider sur le véritable
AppID du jeu.

## Jouer

Depuis les sources, placer Godot 4.7.2 portable dans `.outils/godot/`, puis lancer
`powershell -NoProfile -ExecutionPolicy Bypass -File lancer.ps1`. Ajouter `-Demo` pour une partie accélérée
isolée sans sauvegarde. Le journal d’une partie lancée ainsi est dans
`%APPDATA%\Godot\app_userdata\Taskbar Mon\logs\partie\` (les 5 derniers) : la démo, les aperçus et les outils
lancés depuis les sources ne peuvent plus l’effacer ([contrôle](tests/verifier-journal-partie.ps1)).

Pour jouer sous Windows, garder ensemble les cinq fichiers du dossier exporté. Depuis ce dossier,
lancer `.\TaskbarMon.exe -- --sans-steam` pour retrouver sa partie locale. Pour essayer le jeu
à vitesse accélérée sans lire ni écrire la partie, lancer `.\TaskbarMon.exe -- --sans-steam --demo`.
La démo peut rester ouverte à côté d’une partie normale.
En démo, le village avance 60 fois plus vite et les coups restent espacés de 0,8 s à l’écran.
Pour comparer les records aux mêmes objectifs, le carnet compte 3 s par coup comme en partie normale.
Les 30 tampons se gagnent sans clic. À chaque ouverture, la démo repart à 0/30.

### Mettre à jour la version Windows

Depuis le dossier où les changements sont réunis, fermer le jeu puis lancer
`powershell -NoProfile -ExecutionPolicy Bypass -File exporter.ps1`. Le script vérifie les cinq fichiers
avant de remplacer `build\windows` et garde la version précédente en cas d’échec ou si le jeu tourne.
Pour préparer une version séparée, ajouter `-Sortie "$env:TEMP\Mon-essai"` avec un nom de dossier neuf.

`powershell -NoProfile -ExecutionPolicy Bypass -File tests\verifier-export.ps1` rejoue deux mises à jour
et cinq refus, dont un portrait absent, un `.png.import` oublié et un `.gd.uid` oublié. L’export vérifie
les paires dans Git avant que Godot puisse recréer les fichiers manquants. Avec `-Distribution .\build\windows`,
le test lit uniquement le paquet existant, hors du projet. Il vérifie les **24 recettes** réparties
sur **6 emplacements** et compare les pixels des **320 portraits** et **200 icônes** aux PNG sources.
Chaque espèce a deux stades, chacun en version normale et dans les trois variantes rares.

`powershell -NoProfile -ExecutionPolicy Bypass -File steam\verifier-marche.ps1 -Mode Local -Distribution .\build\windows -Tests`
joue aussi les tests sans écran et compare le paquet aux sources, dont les huit JSON, les notices,
les textures et les icônes. Pour une planche préparée ailleurs, préciser `-DossierCatalogue` avec le dossier
contenant les icônes et `apercu.hors-ligne.json`. Pour les **40 espèces**, refaire au préalable
[l’aperçu local sur bureau caché](steam/CATALOGUE.md) dans un dossier neuf, puis passer ce même dossier
au contrôle. La planche montre les 120 variantes, chacune déclinée en 200 et 2 048 px. Ce contrôle
refuse un export périmé. Il ne valide aucun échange réel sur Steam.

### Premiers gestes

Le jeu démarre en anglais. Pour changer de langue, cliquer sur la patte puis sur **Settings → Language**.

Le **?** du panneau ou **F1** ouvre le guide de poche. Il indique la carte du prochain tampon,
les ressources de la prochaine amélioration et le temps avant l’éclosion, jeu ouvert ou fermé.
Les raccourcis ouvrent les pages sans rien dépenser. **Échap** rend le clavier à la sélection précédente.
**Settings → Sound** active le carillon des naissances,
captures et évolutions, coupé au départ. Les notices se lisent sous **Settings → Licenses**.

La croix referme le panneau. **Settings → Save and quit** enregistre puis quitte le jeu.

**Sauvegardes sur un PC partagé.** Le dossier du jeu est `%APPDATA%\Godot\app_userdata\Taskbar Mon\`.
Le mode local et l’AppID de test 480 y gardent `sauvegarde.json` et `collection.json`, même si une
ancienne partie mentionne Steam. Chaque compte vérifié pour le jeu retrouve ses propres fichiers dans
`sauvegarde.json.profils\<empreinte du compte>\`. Au premier accès, il commence sa propre partie.
Les ressources, les Mons, l’équipement et les découvertes restent séparés. Une coupure conserve la
partie ouverte. Quand un autre compte est vérifié, le jeu enregistre la partie en cours et ouvre la sienne.

Si le fichier a changé dans une autre session ou vient d’une version plus récente, le jeu le
préserve et signale le problème dans les réglages. La partie et les découvertes de la collection
ont chacune une copie de secours locale, dans le fichier de même nom suivi de `.bak`.
Une équipe endommagée est reprise depuis la copie complète si elle existe. À défaut, le jeu tente
de récupérer les fiches lisibles et conserve le fichier abîmé sous le suffixe `.illisible-<empreinte>`.
Les découvertes des deux copies de la même collection se cumulent, y compris les étoiles des apparences vendues.

**Les onglets arrivent un à un**, dans la colonne sombre à gauche du panneau. Une partie neuve commence avec **Adventure**, **My Team** et **Settings**.
Chaque étape en ouvre un autre, sans clic. Une pancarte en bois l’annonce sept secondes sur **Adventure**,
et l’onglet garde un repère vert jusqu’à sa première visite.

| Onglet | S’ouvre | Au plus tard | Partie sans clic |
|---|---|---|---|
| **Collection** | 1re créature sauvage | 3e boss | 1:30 |
| **Village** | 1er boss capturé | 1er boss | 2:06 |
| **Talents** | 1er talent du village à ta portée | 2e boss | 3:00 |
| **Expedition** | 1re défaite | 3e boss | 8:00 |
| **Crafting** | 3e boss capturé | 3e boss | 8:00 |
| **Resources** | 1er œuf en couveuse | 4e boss | 11:54 |
| **Inventory** | 1re pièce reçue | 4e boss | 21 min au plus |

Un raccourci vers une page encore fermée l’ouvre pour de bon : le carnet, le guide **?**, les flèches **→**.
**Settings → Open every tab** les ouvre tous d’un coup. Une partie d’avant cette règle garde tous ses onglets.
La règle est dans [onglets.gd](scripts/jeu/onglets.gd). Pour photographier le panneau d’une partie neuve à la
126ᵉ seconde, voir `--debut` et `--png` dans [apercu_panneau.gd](scripts/interface/apercu_panneau.gd). Toutes les pages dans les trois
langues, avec la fiche, les compétences, le menu d’un Mon, les duels, le carnet, les succès, le guide et les licences, en un lancement : `--onglet tout --langue tout --png <dossier>/page.png`.

1. **Placer la bande** — Glisser la poignée gauche pour la déplacer, la droite pour régler sa largeur.
   La molette alterne entre aventure et village. La position et la largeur sont conservées au retour.
   Si seule la patte reste visible, cliquer dessus puis décocher **Settings → Hide the game strip**.
2. **Choisir l’équipe** — **Team** ouvre **Adventure**. Passer à **My Team**. Au départ, Amewthyst part seul : une seule
   place est ouverte. **Talents → Reinforcements** ouvre la 2e place, puis la 3e ; la place achetée
   se remplit seule avec un Mon libre. Pour remplacer un Mon, le sélectionner puis choisir son remplaçant.
   Choisir **Fight** ou **Gather** pour chacun, puis **Apply team**. Chacun combat et récolte. **Expedition**
   montre cette équipe et sa prévision ; elle se règle seulement dans **My Team**.
   Le village reçoit leur butin même sans résident.
3. **Cibler une carte** — Dans **Expedition**, choisir le bâtiment, comparer les cartes avec les flèches,
   puis **Repeat map → Set out**. Le rendement par minute inclut le repos et dépend des aptitudes
   de l’équipe et de la richesse de la carte. Pour repartir, choisir **Resume map** avec le numéro
   proposé, puis **Set out**.
   **Replay** sur la bande ne rejoue la carte qu’une fois. Sur la bande de 48 px, le titre et **Replay**
   ne descendent que sous le pointeur, ou cinq secondes après un changement de carte, de palier ou de
   bâtiment suivi : le reste du temps, les Mons prennent la hauteur de la bande.
4. **Améliorer le village** — Dans **Expedition**, vérifier les deux lignes du coût pour atteindre le niveau 5
   ou un niveau supérieur. Avec 28 400 minerais et 6 265,75 outils, la mine de niveau 9 indique
   **934.25 to go** sur la ligne des outils, même sans équipe. Quand la mine affiche **Ready**, choisir
   **Upgrade · Mine** dans **Expedition** puis payer le montant indiqué dans **Village**, ou cliquer sur
   le titre **Mine → 2 · Ready** de la bande, qui paie la même amélioration.
   **Mine → 3** indique le prochain niveau visé. **Got** indique le dernier gain reçu, pas le stock.

### Les 30 tampons du carnet

1. Ouvrir **Team → Adventure → Travel journal** en bas à droite, ou le marque-page **Open journal →**
   dans **Expedition**. **Next stamp** indique le prochain boss à capturer, puis un défi manquant.
   Feuilleter les dix cartes laisse l’équipe en route. **← Back** ou Échap ramène à la préparation.
2. Comparer **Target** (objectif), **Best** (record) et **Run forecast** (prévision du trio). Chaque carte
   rapporte trois tampons permanents, indépendants des étoiles des rares. Capturer le **Boss**, finir dans
   le temps indiqué (**Time**, hors repos et absence) et récolter au moins la quantité indiquée (**Haul**,
   les deux gisements même à stock plein). Seuls les tours gagnés comptent. Les deux records peuvent
   venir de tours différents. Le carnet garde la durée du tour qui a donné la meilleure récolte.
   Les anciennes parties conservent leurs records même si cette durée n’était pas enregistrée.
3. Pour retenter la première carte, choisir **Set up a repeat · Map 1**. Si un autre choix est en attente,
   confirmer avec **Switch to map 1**. Cliquer sur **Set out** dans
   **Expedition**. Les rôles se changent dans **My Team**, puis **Apply team**. Seules les cartes débloquées peuvent être lancées.

**Vérifier en jeu.** Mesures prises avec l’ancien départ à trois Mons, décor des tests (`tests/depart_trio.gd`) :
sur une partie neuve, laisser le trio capturer Knitpaca sans intervenir.
Le carnet passe à **1/30** et propose **Firefly Forge**. Sélectionner **Honey Mine** pour lire
**Caught**, **36 s** et **26** dans la colonne **Best**. Les records restent visibles après avoir
quitté puis relancé le jeu. Dès la dixième capture, le trio repart vers **Honey Mine**. Le premier
défi demande **21 s** ou moins. Le trio met **15 s** après **9 s** de repos, soit **24 s** jusqu’au
11ᵉ tampon. Pour quitter une boucle choisie à la main, sélectionner **Resume map** avec le numéro
proposé, puis **Set out**.

### Progression

- **Aventure** — Chaque niveau alterne
  deux combats et deux récoltes avant le boss. La première victoire capture ce boss et améliore son métier.
  Après une défaite, l'équipe s'entraîne au niveau précédent puis revient. Rejouer rapporte de l'expérience et
  des ressources, sans doubler le boss local ni son bonus. Dès la dixième capture, l’équipe parcourt
  les cartes encore incomplètes à tour de rôle. Elle revient sur une carte si son défi reste à gagner.
  Formée par le jeu (départ, **Auto-assign all**, places de Renfort remplies) et avec ses priorités par défaut, elle passe
  temporairement en récolte pour les défis de butin. Les priorités enregistrées
  restent intactes. Une carte choisie avec **Repeat map** reste prioritaire. À **30/30**, l’équipe
  commence l’Ascension.
- **Équipe** — Un seul Mon au départ, comme dans Task Bar Hero. Le talent **Renfort** de l’onglet **Talents**
  ouvre la 2e place (40 minerai, 15 récolte, 30 outils) puis la 3e (1 200 minerai, 1 000 récolte, 800 outils,
  400 plats). Sans clic ni autre achat, le stock du Mon seul les paie à **25 min** et **2 h 09** (graine 13).
  Une partie commencée avant cette règle garde ses trois places.
- **Ascension** — Vaincre le dixième boss ouvre le palier 2. Le dixième boss de chaque palier ouvre le suivant,
  sans fin. Un palier reprend les dix cartes avec plus de vie, de riposte, de récolte, d’XP et de meilleures
  chances de qualité. Les réglages sont dans le bloc `ascension` de [aventure.json](donnees/aventure.json).
  Après les 30 tampons, l’équipe ne tente une carte que si elle la gagnerait avec ses forces actuelles.
  Sinon elle rejoue la dernière carte gagnée. Après **2 défaites**, elle redescend et gagne **5 boss** avant
  de retenter. Pour choisir, ouvrir **Expedition**, régler **Tier** avec les flèches sous le carnet, puis
  **Repeat map → Set out**. Un palier trop dur reste le but choisi pendant que l’équipe s’entraîne plus bas.
  Les tampons et les records restent ceux du palier 1. Le carnet affiche à part **Best tier**. Sur la bande basse,
  la pastille **T2** remplace **Replay**. Le butin reste lié au compte. Aux paliers élevés, Steam ne reçoit pas
  plus d’une demande de rare par tour du sommet du palier 1.
- **Succès** — Ouvrir **Travel journal → Achievements**. La page montre les **18 succès** gagnés ou à gagner et
  l’avancement de ceux qui se comptent. Ils arrivent sans clic et ne se perdent jamais. Une coupe s’allume
  sur la patte dès le gain. Sur la bande, le nom s’affiche au repos suivant de l’équipe, à la place du compte à
  rebours. Une ancienne partie reçoit d’un coup ce qu’elle peut prouver, avec une seule annonce. Une sauvage
  attrapée ou une fusion d’avant n’a laissé aucune trace : la prochaine compte. La démo et les duels contre
  les équipes d’exemple ne donnent rien. Règles dans [succes.gd](scripts/jeu/succes.gd).
- **Sauvages** — Une sauvage passe toutes les 20 à 40 minutes de jeu ouvert. Environ une sur trois est
  **vigoureuse** : chacun de ses cinq potentiels vaut au moins **60**, alors qu’une naissance ordinaire peut partir de 0.
  Elle s’annonce à son arrivée, avec des étoiles dorées et une pastille dorée. Le trait reste affiché dans sa fiche.
  La chance de capture ne change pas et ce n’est jamais une rare échangeable. La toute première, à 90 s, est
  toujours ordinaire. Les réglages sont dans `sauvages.vigoureuse` de [equilibrage.json](donnees/equilibrage.json).
- **Chasse** — Une espèce jamais obtenue sort **trois fois plus souvent**, dans un œuf comme en liberté. Chaque sauvage vit
  dans un seul décor et n’y passe que si l’équipe l’explore. Un œuf peut donner toutes les espèces. Dans **Collection**,
  le survol d’une espèce manquante dit dans quel décor elle vit, et sur quelles cartes. Réglages : `chasse.poids_manquante` dans
  [equilibrage.json](donnees/equilibrage.json) (1 = tirage égal) et `habitat` dans [especes.json](donnees/especes.json).
- **Compétences d’un Mon** — Un clic droit sur un de tes Mons ouvre son arbre, dans chaque page du panneau comme sur la
  bande. Seuls les duels, qui montrent une équipe telle qu’elle était, n’y mènent pas.
- **Talents** — L’arbre commun à tous les Mons a son onglet. Il se paie sur le stock du village.
- **Village** — Ouvrir la patte pour déplacer un Mon, comparer deux fiches ou améliorer un bâtiment.
  Un clic sur un Mon au travail l’éclaire et ouvre son menu : compétences, fiche, équipement, et où l’envoyer,
  avec ce que le départ change à la production. Les trois points de la liste ouvrent le même menu pour les autres.
  Le réglage **Tout seul**, en haut à droite, allumé dès le départ, améliore les bâtiments sans clic dès que le prix est payable,
  jeu ouvert ou fermé, en gardant le prix du prochain œuf ; il allume aussi le trop-plein vers la Maîtrise.
  Les résidents produisent en plus de l’équipe en expédition.
  Le plafond du minerai, des récoltes, des outils et des plats passe de **9 999** à **40 000** avec
  le bâtiment correspondant. La Maîtrise automatique reçoit les nouveaux gains au-delà de 80 % du plafond.
  Un ancien excédent reste disponible. Avec cette option, la mine de niveau 9 garde **28 400** minerais.
  Le passage au niveau 10 coûte **27 000** minerais et **7 200** outils. Le seuil de l’atelier
  de niveau 1 est de **7 999,2** outils.
  On peut donc garder la Maîtrise active pour les [neuf améliorations de chacun des quatre bâtiments](tests/jeu/test_carburant_maitrise.gd).
- **Couveuse et Nurserie** — La couveuse consomme automatiquement du minerai, des récoltes et des outils.
  Dans **Collection**, passer de **Stats** à **Nursery** puis cliquer sur deux Mons de la grille : le premier devient
  le parent A, le second le parent B. Le survol montre ce que donnerait le bébé. **Start incubation** réserve les deux
  parents pendant 120 s contre deux plats. Le bébé commun prend l'espèce
  du premier parent. Pour chaque potentiel, il hérite de l'un des deux parents au hasard et gagne cinq points,
  jusqu'à 100. Un Mon de l'équipe ou en duel reste grisé, et il n'y a qu'un œuf à la fois. Les sauvages sont attrapées automatiquement par l'équipe quand le jeu est ouvert.
- **Combinateur** — Dans **Collection**, passer de **Stats** à **Combinator**, choisir une espèce puis cliquer sur trois
  de ses Mons, ou sur **Pick the 3 weakest** : il en sort un seul, de la même espèce et au meilleur niveau des trois.
  Ses cinq potentiels sont tirés au hasard de 0 à 100, sans lien avec les précédents. C’est gratuit et définitif. Les
  pièces portées retournent au sac. Un Mon de l’équipe, en duel ou à la nurserie reste grisé, un rare aussi : le choix
  automatique les évite. Il compare niveau et stats, sans les pièces. Combiner un boss garde son titre, son bonus et les
  records du carnet.
- **Une seule ouverture** — Relancer le jeu quand il tourne déjà ouvre son panneau. S'il est en train de se fermer, le
  nouveau attend qu'il ait enregistré, puis s'ouvre (`scripts/session.gd`). La démo peut tourner à côté.
- **Retour** — Sauvegarde locale toutes les 30 s, lors des actions du panneau, des victoires de boss,
  des naissances de la nurserie et à la fermeture. Le village, les œufs et la fabrication avancent pendant
  huit heures d'absence au maximum. Le combat attend le retour. Aucune sauvage ni tirage de rare pendant l'absence.
  Après une absence, **Resources → While you were away** conserve pendant la session le temps crédité,
  les éclosions et les variations de stock après les dépenses de la couveuse.

### Fabrication et inventaire

1. **Fabriquer** — Ouvrir **Crafting**, choisir une des vingt-quatre recettes (deux onglets de trois
   emplacements), régler la quantité (**−**, **+**, **Max**, Maj pour avancer de dix) puis **Craft**.
   Cinq commandes au plus, 99 pièces par commande, payées d’avance. Elles avancent aussi
   en ton absence. La croix rembourse intégralement la pièce en cours et toutes les suivantes.
   Si une ressource dépasse le plafond, la commande reste dans la file et le stock ne change pas.
   Les pièces déjà terminées restent dans le sac.
2. **Espérer une belle pièce** — Chaque pièce sort Common, Uncommon, Rare, Epic ou Legendary. Plus elle est belle, plus
   son bonus est fort (× 1 à × 3). Les chances sont affichées. Elles montent avec le niveau du bâtiment **Workshop**.
3. **Équiper** — Ouvrir **Inventory**, choisir un Mon à gauche. Il porte six pièces : tête, armure,
   main principale, cou, dos et pieds. Un clic montre une pièce et ce qu’elle change. Un
   double-clic, un clic droit ou un glisser-déposer l’équipe. Une pièce portée par un autre Mon s’échange.
   **Equip best** choisit les meilleures pièces libres pour ce que fait ce Mon. La flèche verte les signale.
   Dans **My Team**, la colonne de droite montre les cinq stats du Mon choisi, en vert celles que ses pièces
   augmentent (le survol les nomme). Cliquer une de ses six cases ouvre l’inventaire au bon endroit.
4. **Affûter** — Dans **Inventory**, sélectionner une pièce, vérifier le prix et le gain, puis cliquer
   sur **Sharpen**. Chaque clic paie un rang sur cet exemplaire, jusqu’à **+15**. Il faut des ressources
   et l’Essence du palier de la pièce. Passer un casque commun de +14 à +15 coûte 23 minerais,
   8 outils et 15 Essences des Souterrains. Son bonus de mine passe de 29 % à 30 %.
5. **Fusionner** — Trois pièces identiques et le prix affiché donnent une pièce de la qualité suivante.
   **Fuse all** indique le coût du lot. À stock nul, les deux fusions et l’affûtage restent bloqués.
   Avec trois brassards communs, le sac affiche **Missing 2 Ore + 2 Crops**. Une seule fusion
   consomme les trois exemplaires, deux minerais et deux récoltes.
6. **Recycler ou garder** — **Recycle** rend une partie du prix. Dès la qualité Rare, il faut confirmer.
   **Lock** protège une pile de la fusion et du recyclage.
   Si le stock ne peut pas tout recevoir, le recyclage et l’annulation restent bloqués.
   Survole le bouton pour voir combien de place libérer. Tu peux recycler une seule pièce si son gain tient.

Les nombres se règlent dans `donnees/recettes.json`. `tests/jeu/test_qualites.gd` vérifie les règles, dont celle-ci :
fabriquer pour recycler perd toujours des ressources. Les anciennes pièces sont conservées, en qualité Common.
Aucune qualité ne s’achète, et l’équipement reste hors du marché Steam.

### Arbre de compétences

Faire un clic droit sur un Mon, où qu’il soit affiché, ou cliquer sur lui au **Village** puis sur **Skills**.
**← Back** ramène à la page d’où l’on vient. Chaque espèce a sa propre branche, décrite dans `donnees/competences.json`.

- **Cinq compétences** — Deux attaques spéciales à 10 rangs : la première dès le niveau 2, la seconde au stade 2
  (niveau 10, « at stage 2 » avant). Trois passifs à 3 rangs : force, récolte, riposte réduite ou XP. Au plus un
  passif par espèce renforce son métier au village, avec un plafond de +20 % au rang maximal.
- **Points** — Un point par niveau gagné, soit 29 au niveau 30 : de quoi remplir les 29 rangs. Les points sont
  toujours recalculés depuis le niveau du Mon. Changer d’apparence conserve ses compétences.
- **Auto, manuel, Reset** — Par défaut, les points se placent seuls dans l’ordre conseillé de l’espèce (**Auto**).
  Cliquer sur une compétence y place un point et passe ce Mon en manuel. Ses niveaux suivants laissent alors
  leurs points libres. **Auto** reprend la répartition conseillée, et **Reset** rend tous les points gratuitement.
  Ces choix sont sauvegardés et retrouvés à la relance.
- **Attaques sur la bande** — Une attaque part seule tous les N coups de l’aventure : dégâts en plus, soin de
  l’équipe, étourdissement sans riposte ou butin en plus sur un gisement. Le Mon fait alors un geste avec son
  outil, avec une traînée jaune (première attaque) ou cyan (seconde). Aucun clic n’est demandé, rien n’est payant.
- **Vérifier** — `tests/jeu/test_competences.gd` contrôle les règles des compétences. La ligne `RYTHME`
  du [parcours complet](tests/jeu/test_parcours_complet.gd) situe la première évolution dans la campagne.
  `tests/interface/test_arbre_competences.gd` vérifie la branche peinte, les trois langues et le lecteur d’écran,
  y compris après un changement de langue panneau ouvert.

## Amis, variantes et Steam

Sans Steam, les passages, duels automatiques et classements utilisent des équipes d'exemple. Avec le service
du jeu, les rencontres reposent sur les équipes enregistrées des amis. Le classement additionne les niveaux.
Avec moins de trois amis classés, des **rivaux proches** complètent : les joueurs juste avant et juste après toi
au classement mondial de Steam. Leur bandeau est orange et porte « Rival ». Le classement affiche alors « Monde »
et le vrai rang mondial (#) de chacun. Avec trois amis ou plus, il reste entre amis. Les récompenses sont les mêmes.
Il apparaît après chaque duel. Un **clic droit sur la patte** permet aussi de le consulter pendant la partie.
Dans **Mon équipe → Duels**, retrouve les cinq derniers combats, du plus récent au plus ancien.
**Revoir le duel** rejoue les manches enregistrées. Les flèches permettent de les examiner une à une.
Les gains indiqués ont déjà été versés, même si tu regardes plusieurs fois le combat.
Les cinq meilleurs Mons disponibles participent au duel. Seuls le niveau et le stade influencent sa force.

**Boss de la semaine entre amis.** Du lundi 0 h (heure UTC) au lundi suivant, le même boss de l’aventure attend
tous les joueurs avec 20 000 points de vie. À chaque passage, ton équipe et celle qui passe le frappent ensemble,
sans clic. Ta part voyage avec ton équipe enregistrée sur Steam, celle de chaque ami revient de la même façon : leurs
dégâts s’additionnent. Les paliers de 10, 25, 50 et 100 % versent seuls des ressources et des Essences, liées au
compte, jamais un objet Steam. La part d’un seul ami compte au plus pour 40 % : un fichier truqué ne donne jamais
tous les paliers. Suis-le en tête de **Mon équipe → Duels**. Sans Steam, les équipes d’exemple apportent leur part.
Réglages : `donnees/croisement.json` (section `boss_semaine`) ; test : `tests/croisement/test_boss_semaine.gd`.

**Les trois variantes rares de chaque espèce sont des apparences.** Une fois l’inventaire Steam confirmé,
**Porter l’apparence** l’applique à un Mon de la même espèce obtenu en jeu. Acheter une apparence
n’ajoute aucun Mon, aucune place en duel, aucune puissance ni production. Après une vente, le Mon
garde son niveau, ses compétences, son équipement et ses liens de parenté.

**Trois accessoires décoratifs** existent aussi : mini casque de chantier, écharpe arc-en-ciel et couveuse dorée.
Ils ne changent ni la force, ni la récolte, ni l’XP, ni la vitesse, ni les duels
(`tests/jeu/test_cosmetiques.gd` compare deux parties identiques). Dans **Village → Apparences et échanges**, un clic
met ou retire le casque et l’écharpe d’un Mon. Dans le paysage du **Village**, un clic pose ou range la couveuse
dorée, qui décore les deux places et le socle de la bande. Un exemplaire habille un seul Mon à la fois et les amis
le voient passer. Sans confirmation de Steam ou après une vente, l’accessoire n’est plus porté. Tant qu’il n’est pas
à toi, le clic l’essaie sur cet écran, avec la mention **Aperçu**, sans rien enregistrer.
L’étiquette de la couveuse dit l’avancement de chaque œuf ; le nom de l’objet doré, son état et l’essai sont dans
son infobulle.
Sur le corps, une seule coiffe se voit : le casque décoratif. La coiffe d’équipement garde sa case et son bonus.
Un Mon au chapeau de paille le retire sous une coiffe : le jeu prend alors son image `stade<N>-nu.png`, tirée du même SVG.
Le catalogue préparé pour Steam garde ces trois objets
[masqués et invendables](steam/CATALOGUE.md) : ouvrir leur vente reste une décision à prendre.
Images et ancrages des 40 espèces : `outils-art/accessoires.py` (planche de contrôle comprise).

**Jeu ouvert**, une victoire de boss ou une éclosion de la couveuse peut demander un tirage à Steam.
Les deux partagent les mêmes limites. La couveuse enregistre d’abord la naissance commune et la
consommation de l’œuf. Seul Steam décide du gain. Le nouveau-né peut porter l’apparence quand
l’inventaire confirme l’objet exact sur le bon compte. Une annonce seule ne suffit pas. Si le tirage
échoue ou ne donne rien, le Mon reste acquis. Aucun tirage à la nurserie ou pendant l’absence,
aucun rattrapage à la reconnexion. La démo simule des variantes sans créer d’objet échangeable.

Les **succès** partent vers Steam uniquement avec l’AppID du jeu, sur le compte propriétaire de la partie. Ceux gagnés
sans Steam repartent au lancement suivant. Les déclarer d’abord à la main avec la
[liste prête à recopier](steam/A-FAIRE-PAR-RAPHAEL.md#6-succès-à-déclarer).

L'AppID de développement **480** ne permet ni tirage réel dans ce jeu ni accès au marché depuis la fiche.
Les essais avec le faux service ne valident ni la distribution ni les échanges sur Steam.
Voir le [catalogue](steam/CATALOGUE.md) et les [contrôles Steam](steam/A-FAIRE-PAR-RAPHAEL.md).

## Rejouer les mesures

`powershell -NoProfile -ExecutionPolicy Bypass -File lancer-tests.ps1` joue le banc sans écran.
Pour ne jouer qu’un fichier, ajouter par exemple `-Cible tests/jeu/test_sauvegarde.gd`.
Chaque lancement utilise son propre dossier temporaire. Une cible absente ou une erreur du moteur fait échouer le contrôle.
Le [parcours complet](tests/jeu/test_parcours_complet.gd) monte `scenes/bande.tscn` avec une sauvegarde de
test neuve puis une v1. La ligne `AUTONOME` mesure les **30/30 sans clic**, sans fabrication,
sans changement d’équipe et sans Steam, avec une relance en cours de récolte puis une seconde
lecture du carnet complet après un passage en démo.

Sur une partie neuve avec l’ancien départ à trois Mons (`tests/depart_trio.gd`), les temps ci-dessous sont
cumulés en secondes de jeu ouvert, repos compris. Le trio garde ses priorités de départ et laisse les pièces
gagnées dans le sac.

| Étape sans intervention | Temps depuis le départ |
|---|---:|
| Premier boss | 36 s |
| Premier Mon du trio au stade 2 | 3 999 s |
| Première éclosion | 4 038 s |
| Dixième boss, puis départ vers la première carte | 4 167 s |
| 11ᵉ tampon | 4 191 s |
| Carnet complet, dernier tour du sommet avant l’Ascension | 5 376 s |

La ligne `RYTHME` mesure **579 s** au maximum entre deux tampons, entre le 8ᵉ et le 9ᵉ.
La ligne `PIC` donne **555 s** entre les deux derniers boss. Après la dixième capture,
le trio gagne le tampon suivant en **24 s**. La plus longue attente passe alors à **114 s**,
entre les tampons 19 et 20 (`DÉFIS`).

Les lignes `PROFIL` du [test d’aventure](tests/jeu/test_aventure.gd) suivent le même trio
sans équipement avec trois répartitions des rôles. Le palier entre parenthèses indique le nombre de tampons **avant** l’attente.

| Récolteurs | Éclosion | Stade 2 | Boss 10 | Attente max jusqu’au boss 10 | Attente max ensuite | 30/30 |
|---|---:|---:|---:|---:|---:|---:|
| 1 (par défaut) | 4 038 s | 3 999 s | 4 167 s | 579 s (8) | 114 s (19) | 5 376 s |
| 2 | 4 038 s | 4 041 s | 4 182 s | 594 s (8) | 81 s (28) | 4 731 s |
| 3 | 4 068 s | 4 110 s | 4 269 s | 597 s (6) | 81 s (27) | 4 830 s |

Le maximum est de **3 défaites** sur la carte 4 pour les trois profils.
Le test impose **600 s** au plus entre deux boss et **180 s** entre les gains de tampons ensuite.
Avec dix tampons à la dixième capture, le trio par défaut met en moyenne **459 s**
entre deux boss (4 131 s pour neuf intervalles). Les trois minutes concernent donc les défis suivants.

La [mesure sur huit heures](tests/jeu/test_economie.gd) utilise la graine 13 pour reproduire les tirages.
Bouloche atteint le niveau 10 à **4 080 s**, après la première évolution du trio. Le sac reçoit
**14 pièces**, dont **1 légendaire**. Dans un essai séparé avec trois brassards communs fabriqués
après le premier boss, le trio capture le dixième à **2 835 s**. Avec le tirage naturel de l’atelier
(graine 13, deux communs et un peu commun), il met **2 907 s**.

La [mesure de l’Ascension](tests/jeu/test_ascension.gd) prolonge cette partie, toujours sans clic.

| Temps de jeu | Palier ouvert | Niveaux du trio | Pièces | Légendaires | Défaites depuis le carnet |
|---|---:|---|---:|---:|---:|
| 8 h | 5 | 19, 19, 19 | 14 | 1 | 0 |
| 24 h | 9 | 24, 24, 25 | 29 | 1 | 0 |

Les paliers 2 à 9 s’ouvrent à 4 167, 9 537, 16 833, 25 098, 32 814, 49 200, 68 853 et 74 376 s.
Avec cinq autres graines, le trio gagne de 0 à 2 légendaires en 24 h.

Les lignes `BRASSARD` et `TEMPS` isolent l’effet d’un seul brassard, livré à **39 s**.
Sur la même sauvegarde, le trio termine en **4 167 s** si la pièce reste dans le sac et en
**3 480 s** si le troisième Mon la porte, soit **687 s** gagnées. La partie migrée du format v1
atteint les dix captures en **4 371 s**.

Avec `-Cible tests/jeu/test_parcours_complet.gd`, les lignes `DEMO` donnent aussi les chronos et les récoltes
des dix cartes. Le test compte les coups et les deux gisements de chaque tour, vérifie le refus d’un
chrono trop lent, puis rouvre la démo sans sauvegarde. Il compare les empreintes des fichiers de la partie
normale avant et après le passage en démo. En démo, le dixième boss tombe à **143,2 s** (19/30)
et le carnet se termine à **240 s**. Ces temps correspondent à la démo accélérée.

Le [parcours avec intervention](tests/interface/test_parcours_carnet.gd) produit les lignes `VOYAGE`.
Après les dix boss, commander dans l’ordre un panier, deux brassards puis deux paniers.
Rejouer **Star Peak** pendant la fabrication. Équiper le premier Mon d’un panier et les deux autres
d’un brassard chacun. Rejouer les dix cartes pour les chronos (**20/30**), puis donner un panier
à chacun et choisir **Gather** pour les trois Mons. Rejouer les dix cartes pour les récoltes.
La ligne `VOYAGE complet` doit confirmer **30/30** après rechargement. Le temps varie selon la qualité
des pièces. Avec cinq pièces communes, le carnet est complet en **5 304 s** depuis le départ, repos
compris, soit **72 s** de moins que le parcours automatique. Avec deux brassards peu communs
et trois paniers communs, le même parcours prend **5 301 s**.

Le [contrôle du panneau](tests/interface/test_parcours_panneau.gd) couvre les clics, les deux extrémités de
la liste et les trois langues. Les règles de travail se trouvent dans [AGENTS.md](AGENTS.md).

Pour la mémoire et le processeur d’une version exportée, lancer `TaskbarMon.exe -- --sans-steam` avec un
`APPDATA` neuf (partie neuve), puis `mesurer-legerete.ps1 -Processus <pid> -Secondes 383 -Rapport <fichier.json>`.
Dans un bureau caché, sans barre des tâches, le script sort en code 2 (« bande introuvable ») mais garde ses
relevés par processus dans le rapport : les recalculer avec sa formule. Comparer deux versions sur au moins trois
passages chacune, en les alternant.

À l’arrêt, `ERROR: BUG: Unreferenced static string to 0` (16 lignes), deux fuites de RID et une de
`PagedAllocator` (19 erreurs en tout) ne viennent pas du jeu. Elles apparaissent seulement quand le jeu est
arrêté depuis la console, par exemple avec `timeout` de Git Bash. Godot quitte alors sans se fermer, et les
destructeurs de fin de programme trouvent ses chaînes statiques encore vivantes (`core/string/string_name.cpp`).
Fermer la fenêtre, ou `--quit-after`, n’en laisse aucune. La version de 7 h 24 donne les mêmes lignes.
