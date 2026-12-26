# Steam — décisions et preuves privées à réunir

**15 décembre 2026. Aucune publication, aucun objet créé, aucune transaction.**
Le [guide local](LISEZMOI.md) contient les commandes de préparation, de contrôle et de lecture.
Le contrôle Windows et la sonde de développement sur Spacewar (480) ont réussi. L’AppID du jeu
et la base d’images publique ne sont pas fournis. Le marché du jeu reste **non vérifié**.

## Avant la revue de la boutique

- [ ] Choisir le nom du jeu et valider son accroche : [huit noms vérifiés](NOM-ET-ACCROCHE.md).
- [ ] Présenter la version jouable sur Windows avec ses **40 espèces**, ses 10 cartes et ses 30 tampons.
  Les captures doivent venir du jeu livré. Réserver les mentions du marché, du classement entre amis
  et de la synchronisation entre PC aux fonctions effectivement testées sur l’application Steam du jeu.
- [ ] Renseigner les illustrations créées avec l’aide de l’IA dans la partie **Pre-Generated** du
  [questionnaire de contenu Valve](https://partner.steamgames.com/doc/gettingstarted/contentsurvey).
  Contrôler les droits de chaque illustration et conserver les justificatifs.
- [ ] Une fois la version privée autorisée, effectuer une installation neuve depuis Steam. Lancer
  le jeu avec **Jouer** pendant au moins cinq minutes, passer par les trois langues, quitter avec
  **Settings → Save and quit** et contrôler la reprise. Suivre la
  [liste des vérifications de Valve](https://partner.steamgames.com/doc/store/review_process)
  pour la page et le jeu. Le démarrage local seul ne valide pas cette étape.

## 1. Obtenir l’accès du jeu

- [ ] Confirmer l’AppID attribué, les droits Steamworks de gestion de l’inventaire et de l’économie,
  une licence de test et deux comptes autorisés. Si nécessaire, accomplir les formalités
  [Steam Direct](https://partner.steamgames.com/steamdirect) depuis le compte partenaire.
  Accords, identité, banque, fiscalité et paiement restent privés. Vérifier les échéances propres à l’application.
- [ ] Pour la vérification en lecture seule, autoriser **l’AppID exact**, utiliser un client Steam déjà
  connecté et donner seulement la base HTTPS publique des images. Ne fournir ni clé ni mot de passe.
  Garder les identifiants de compte, journaux natifs et justificatifs hors du dépôt.

## 2. Images et définitions, après accord pour chaque envoi

- [ ] Choisir une adresse HTTPS stable, de préférence versionnée. Publier uniquement les 240 PNG de
  `.outils\preparation-steam\caravane-en\icones\` (120 rares, en 200 et 2 048 pixels), sans planche,
  relevé de contrôle ni JSON de développement. Vérifier hors session les 240 réponses HTTPS,
  le type PNG, les dimensions, le décodage et la correspondance avec les empreintes locales.
  Valve récupère et conserve les images en cache. Les formats recommandés sont 200 × 200 et 2 048 × 2 048.
  Voir [les propriétés des objets](https://partner.steamgames.com/doc/features/inventory/schema).
- [ ] Créer le catalogue **Reel** avec le même couple AppID et base HTTPS que l’export. Vérifier
  `steam/verifier-marche.ps1 -Mode Reel`. Ce contrôle ne contacte aucun hébergeur.
- [ ] Dans [Steam Inventory](https://partner.steamgames.com/apps/inventoryservice/), sélectionner l’application,
  conserver une copie du schéma précédent, charger uniquement le **nouveau** `itemdefs.json` préparé.
  Examiner les erreurs et avertissements avant toute validation. Comparer les 163 définitions relues aux
  données envoyées, y compris les liens, noms EN/FR/zh simplifié, types, droits et champs du jeu.
  Contrôler en particulier la réaffectation du 100 à Amewthyst (`bouloche`) et l’absence de ses anciens paramètres.
- [ ] Activer « Enable Inventory Service » une fois le schéma validé. Avec la visibilité « Private »,
  seuls les membres du groupe partenaire ont accès aux objets en jeu. Garder la visibilité adaptée à
  l’essai autorisé. Confirmer quelles modifications doivent être publiées pour ce test avant de les appliquer.
  Voir le [guide Valve](https://partner.steamgames.com/doc/features/inventory).
- [ ] Confirmer que seuls les 120 shinies ont `tradable` et `marketable` à vrai, sans tarif direct.
  Les générateurs 100–139 n’ont aucun droit de vente ou d’échange. Les cosmétiques 5001–5003 sont
  masqués, réservés au jeu, sans prix ni image publique et non échangeables. Aucun objet pour les
  communes, bébés, ressources, équipements ou niveaux.

## 3. Plafond commun et abus

- [ ] Dans **Community → Inventory Service → Playtime Item Grants**, viser **60 minutes de jeu**,
  une fenêtre activée de **10 080 minutes** et **3 gains maximum par compte**, boss et couveuse confondus.
  Relire les valeurs application et les 40 générateurs. Ne mettre sur aucun des 40 les propriétés
  `drop_interval`, `use_drop_window`, `drop_window` ou `drop_max_per_window`, même vides.
  Une telle propriété séparerait son compteur selon [Playtime Item Drops](https://partner.steamgames.com/doc/features/inventory/schema#PlaytimeDrops).
  Vérifier la période effective et son renouvellement avant de parler de semaine glissante.
- [ ] Contrôler les restrictions d’échange disponibles pour l’application, dont une éventuelle durée
  minimale de jeu. Déterminer avec Valve ce qui est applicable aux comptes récents et aux comptes multiples.
  Un plafond par compte ne garantit aucune limite par personne. Aucune sanction sur un seul signal local.
- [ ] Décider si le risque de choix arbitraire du générateur par un client modifié est acceptable.
  Steam gère temps de jeu, cadence et attribution. Le combat, le boss choisi et la victoire sont déclarés
  par le client. Si la victoire doit être certifiée, il faut une autorité de confiance qui maîtrise
  elle-même l’état du jeu avant toute attribution. Aucune clé privilégiée dans le jeu.
  Voir les [deux modèles de confiance de Valve](https://partner.steamgames.com/doc/features/inventory).

## 4. Échanges, marché et rémunération

- [ ] Obtenir séparément pour cet AppID la confirmation des droits d’échange et celle de l’accès au
  marché de la communauté. Vérifier dans Steamworks les restrictions de visibilité et les éventuelles
  conditions d’ouverture avec Valve. Un lien de recherche ou un champ du catalogue ne prouve aucune activation.
- [ ] Vérifier les conditions de chaque compte. La [FAQ du marché](https://help.steampowered.com/en/faqs/view/61F0-72B7-9A18-C70B)
  indique notamment Steam Guard actif depuis 15 jours et, pour le marché, un achat réussi datant de
  plus de 7 jours et d’au plus un an. Vérifier aussi les comptes limités, appareils récents, moyens de
  paiement, suspensions et [retenues de sécurité](https://help.steampowered.com/en/faqs/view/451E-96B3-D194-50FC).
- [ ] **Sept jours après obtention** est un objectif à établir séparément pour gain, achat et réception
  par échange. Vérifier les premières dates d’échange et de revente indiquées par Steam et les droits
  avant et après ces dates. Les restrictions de compte et les retenues de transaction ont d’autres causes.
  Les anciens champs `market_tradable_restriction` et `market_marketable_restriction` ne figurent pas
  dans le schéma envoyé. Si Valve ne permet pas ce délai pour les gains, ne pas l’annoncer.
- [ ] Obtenir la confirmation de la **commission propre au jeu**, de son bénéficiaire et du versement.
  La FAQ distingue les frais Steam payés par l’acheteur (actuellement 5 %, minimum 0,01 USD) des frais
  éditeur de certains jeux. Aucun taux éditeur n’est établi ici. Comparer les lignes de frais affichées,
  le montant net et le relevé partenaire avant toute prévision de revenu.

## 5. Deux comptes, uniquement après autorisation

Distinguer l’autorisation de lire, celle de jouer en ligne (peut écrire dans Steam), celle de transférer
un objet et celle d’effectuer une transaction. Ne jamais automatiser d’achat ou de vente. Un achat sur
le marché est définitif selon la [FAQ Valve](https://help.steampowered.com/en/faqs/view/61F0-72B7-9A18-C70B).

1. Sur A et B, démarrer par la sonde en lecture seule. Contrôler AppID, compte, inventaire, définitions
   et présence de `team_score`. Pour les amis, configurer au préalable le [classement](https://partner.steamgames.com/doc/features/leaderboards)
   numérique décroissant avec écriture client autorisée et lecture non limitée aux amis (« Reads » ne doit pas
   être « Friends », sinon aucun rival proche ne passe), et [Steam Cloud](https://partner.steamgames.com/doc/features/cloud)
   avec quotas de fichiers et d’octets suffisants pour `equipe_fantome.json`. Vérifier le meilleur score,
   le passage des équipes et les duels sans avantage de rareté. Un score envoyé par le client reste déclaratif.
2. Sur une version privée autorisée lancée via Steam, faire vaincre un boss à A. Observer séparément
   le refus ou le résultat vide, puis un gain effectif. Recouper espèce et variante avec le générateur du boss,
   l’inventaire Steam et la relecture complète du jeu. Vérifier qu’une éclosion de
   couveuse peut aussi donner un rare, mais jamais une naissance en nurserie ni le jeu hors ligne.
   Alterner les boss sur A jusqu’au plafond, documenter le refus du quatrième gain et le renouvellement.
   Un seul résultat vide ne suffit pas à démontrer le plafond.
3. Choisir B sans victoire sur cette espèce. Après les délais applicables, tester d’abord un échange
   autorisé A → B. Contrôler le retrait du seul exemplaire transféré chez A et la fiche bloquée chez B.
   Vérifier après victoire personnelle de B les garanties de la variante, sans transfert d’XP, d’équipement,
   d’ascendance, de ressources ni de bébé. Contrôler les doublons, le dernier exemplaire et le parent en nurserie.
4. Si le marché est autorisé, vérifier séparément l’éligibilité, la confirmation d’annonce, sa présence
   effective puis, uniquement avec accord financier, l’historique d’une transaction réalisée et les deux
   inventaires après retour. Ne pas supposer que B sera la contrepartie d’une annonce publique.
   Comparer frais et délais. Une annonce seule ne prouve aucune vente.
5. Couper la connexion, la rétablir, changer de compte, recharger puis contrôler que seul l’inventaire
   confirmé du compte actif ouvre les droits. Conserver des preuves datées et expurgées pour chaque résultat.
   Tant que ces preuves privées manquent, garder le marché indiqué comme non vérifié.

## 6. Succès à déclarer

- [ ] Dans **Stats & Achievements → Achievement Configuration**, créer ces 18 succès, tous **Set By : Client** et non cachés.
  Copier l’identifiant dans **API Name**, sans espace ni changement : le jeu envoie exactement ce nom. Ajouter ensuite
  les trois langues (English, French, Simplified Chinese) avec **Display Name** (nom) et **Description**.
- [ ] Donner à chaque succès ses deux images, gagné et à gagner. Le dépôt n’en contient pas encore.
- [ ] Publier la configuration, puis vérifier en version privée qu’un premier boss débloque `SUCCES_PREMIER_BOSS`.
  Le jeu n’envoie rien sur l’app de test 480. Tant qu’un succès n’est pas déclaré, Steam le refuse. Le jeu
  le garde et le renvoie une fois par minute au plus, puis à chaque lancement.

Ne pas renommer un identifiant déjà publié. `tests/jeu/test_succes.gd` échoue si ce tableau et le jeu diffèrent.

| Identifiant (API Name) | Nom EN | Description EN | Nom FR | Description FR | Nom zh_CN | Description zh_CN |
|---|---|---|---|---|---|---|
| `SUCCES_PREMIER_BOSS` | Boss? What Boss? | Beat your first boss. | Un boss ? Quel boss ? | Bats ton premier boss. | 首领？哪位？ | 击败第一个首领。 |
| `SUCCES_DIX_BOSS` | Ten Sulking Bosses | Beat all ten bosses. | Dix boss qui boudent | Bats les dix boss. | 十位首领在赌气 | 击败全部十个首领。 |
| `SUCCES_TAMPONS` | Ink on Every Paw | Collect the 30 stamps in the travel journal. | De l’encre plein les pattes | Réunis les 30 tampons du carnet de voyage. | 满爪印泥 | 集齐旅行手册的 30 枚印章。 |
| `SUCCES_EVOLUTION` | They Grow Up So Fast | See a Mon evolve for the first time. | Ça grandit si vite | Vois un Mon évoluer pour la première fois. | 长得真快 | 首次见证伙伴进化。 |
| `SUCCES_NIVEAU_30` | Employee of the Century | Bring a Mon to level 30. | Employé du siècle | Amène un Mon au niveau 30. | 世纪最佳员工 | 将一名伙伴升到 30 级。 |
| `SUCCES_COLLECTION` | Even the Sofa Is Taken | Own every species at least once. | Complet, même le canapé | Obtiens chaque espèce au moins une fois. | 连沙发都坐满了 | 每个种类都至少获得一次。 |
| `SUCCES_PIECE_RARE` | Dressed to Dig | Get a rare piece of gear or better. | Sur son trente et un | Obtiens une pièce rare ou mieux. | 盛装开工 | 获得一件稀有或更高品质的装备。 |
| `SUCCES_PIECE_EPIQUE` | Too Fancy for the Mine | Get an epic piece of gear or better. | Trop chic pour la mine | Obtiens une pièce épique ou mieux. | 下矿穿这个？ | 获得一件史诗或更高品质的装备。 |
| `SUCCES_PIECE_LEGENDAIRE` | The Museum Called | Get a legendary piece of gear. | Le musée a appelé | Obtiens une pièce légendaire. | 博物馆来电 | 获得一件传说装备。 |
| `SUCCES_FUSION` | Three Hats in One | Fuse three identical pieces of gear. | Trois chapeaux en un | Fusionne trois pièces identiques. | 三顶帽子变一顶 | 合成三件相同的装备。 |
| `SUCCES_COMBINAISON` | Group Hug | Combine three Mons of the same species. | Câlin collectif | Combine trois Mons de la même espèce. | 抱成一团 | 融合三名同种伙伴。 |
| `SUCCES_NAISSANCE` | Very Tiny Intern | Welcome a baby from the nursery. | Stagiaire minuscule | Accueille un bébé de la nurserie. | 迷你实习生 | 迎来育幼室的第一只宝宝。 |
| `SUCCES_SAUVAGE` | Hired on the Spot | Your team catches a passing wild Mon. | Embauche immédiate | Ton équipe attrape une sauvage de passage. | 当场录用 | 队伍捕获一名路过的野生伙伴。 |
| `SUCCES_RARE` | New Haircut? | Discover a rare color. | Nouvelle coiffure ? | Découvre une couleur rare. | 换发型了？ | 发现一种稀有配色。 |
| `SUCCES_DUEL` | Polite Headbutt | Win a duel against another player. | Coup de boule poli | Gagne un duel contre un autre joueur. | 礼貌头槌 | 在与其他玩家的对战中获胜。 |
| `SUCCES_ASCENSION_2` | One More Floor | Open Ascension tier 2. | Encore un étage | Ouvre le palier 2 de l’Ascension. | 再上一层 | 解锁进阶第 2 阶。 |
| `SUCCES_ASCENSION_5` | Is There a Lift? | Open Ascension tier 5. | Y a pas d’ascenseur ? | Ouvre le palier 5 de l’Ascension. | 没有电梯吗？ | 解锁进阶第 5 阶。 |
| `SUCCES_ASCENSION_10` | Above the Weather | Open Ascension tier 10. | Au-dessus de la météo | Ouvre le palier 10 de l’Ascension. | 比天气还高 | 解锁进阶第 10 阶。 |
