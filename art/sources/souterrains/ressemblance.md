# Souterrains — revue des deux stades du 17 décembre 2026

Les vingt silhouettes ont été examinées sur fond clair, à côté des dix paires du catalogue local et des illustrations officielles liées sous chaque nom. Les variantes conservent le contour du stade de départ. Le rapprochement porte sur le profil, la posture, les accessoires et les proportions, y compris quand une couleur change. Aucun double évident dans cet échantillon de 31 références. Cette comparaison visuelle ne couvre pas les catalogues entiers. Aucune image de référence n’a été envoyée au générateur ni incorporée aux dessins.

### Provenance et écarts observés

Les 20 planches retenues ont été générées dans ChatGPT sur fond transparent, en 1 536 × 1 024, d’après les deux textes de `art/fiche-de-style.md` et `demandes.json`. Le script gratuit `image-chatgpt.mjs` a renvoyé quatre erreurs sans image. Le même outil de génération de ChatGPT a ensuite été appelé directement dans le fil, sans service facturé à l’image. Une première planche de Blairelle touchait le bord inférieur et a été refaite. Les illustrations ici privilégient les aplats et un contour épais, plus simples que les textures peintes des dix espèces en jeu.

Découpage, cadrage et variantes avec `outils-art/chaine.py` dans une racine temporaire. Sélection des zones colorées du corps par teinte et régions connexes pour épargner les détails du visage et les outils de couleur voisine. L’éclat de l’or de Blairelle et de Trufine a été relevé. Les demandes servent à refaire les dessins, sans garantie de pixels identiques. Les références et les planches de contrôle restent hors du lot.

## mirelou

[Pokédex 050](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/050.png) · [Pokédex 529](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/529.png) · [Drimogemon](https://digimon.net/reference_en/detail.php?directory_name=drimogemon)

**Avis** — Museau rose en commun avec les deux taupes du Pokédex. La première sort à peine du sol et la seconde lève deux longues griffes. Drimogemon porte une vrille sur le nez. Mirelou marche debout, les mains autour d’un ruban, avec une spirale orange sur le dos. La lunette sur trépied et la carte à la ceinture élargissent Mirelong vers la droite. La spirale rappelle aussi Escarwagon, dont la coquille est basse sur un corps d’escargot.

## geobon

[Pokédex 325](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/325.png) · [Pokédex 703](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/703.png) · [Gotsumon](https://digimon.net/reference_en/detail.php?directory_name=gottsumon)

**Avis** — Le ressort rappelle le nº 325, dont le profil est celui d’un cochon coiffé d’une perle. Le nº 703 flotte sous deux longues pointes latérales et Gotsumon est un empilement de blocs articulés. Géobon présente une cavité framboise sertie de cristaux, deux moufles et un pied ventouse. Trois grandes facettes dressées et un tamis à deux poignées distinguent Géoroi.

**Retouche du stade 2 · 18 décembre 2026** — Le laiton du ressort alterne traits clairs sur l’avant et ombres brunes sous le tamis. Les trois pointes, les moufles et le pied ventouse le distinguent toujours du profil à perle du nº 325, des pointes latérales du nº 703 et des membres en blocs de Gotsumon. La base, les cristaux et les moufles changent avec le visage. Le tamis et le ressort restent dorés. Teinte mesurée sur le stade 1 avec `analyser_corps`, plage 20–40°, sélection des régions connexes avec un point distinct sur la bordure cristalline désormais séparée du visage. Comparaison limitée aux illustrations citées ci-dessus. Les variantes verte, bleue et or conservent le même canal alpha. Voir `_retouches_stade2` dans `art/demandes.json` pour la référence et la demande de retouche ChatGPT.

## boulot

[Pokédex 953](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/953.png) · [Pokédex 954](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/954.png) · [Tentomon](https://digimon.net/reference_en/detail.php?directory_name=tentomon)

**Avis** — Point commun le plus net de la série, un insecte déplace une boule. Chez le nº 953, la boule cache presque tout le corps. Chez le nº 954, elle surmonte une tête renversée. Boulot pousse devant lui un caillou plus petit que sa tête, antennes en massue et dos en dôme rayé. Roulodor conduit un rouleau à tambour horizontal. Les grandes pinces de Tentomon et les pattes grêles des deux autres références sont absentes.

## goutyl

[Pokédex 194](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/194.png) · [Pokédex 939](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/939.png) · [Betamon](https://digimon.net/reference_en/detail.php?directory_name=betamon)

**Avis** — La tête large et la queue relevée rappellent le nº 194 et Betamon. Le premier a des branchies en étoile, le second une nageoire dorsale. Le nº 939 porte une grosse sphère devant la bouche. Goutyl a deux taches bleues et une goutte de verre tout au bout de la queue. D’abord au ras de la tasse, il se dresse en Pompyl entre le réservoir dorsal et la pompe.

## vrilli

[Pokédex 043](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/043.png) · [Pokédex 761](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/761.png) · [Tanemon](https://digimon.net/reference_en/detail.php?directory_name=tanemon)

**Avis** — Germe et feuillage communs. Les trois références ont un corps court et arrondi, tout comme Patatou dans le jeu, sous son chapeau. La patate douce de Vrilli dessine un crochet en S dès le premier stade. Ses feuilles nouées se déploient au-dessus de Vrillose et le petit arrosoir laisse place à un tuyau dorsal et sa pomme de cuivre.

**Retouche du stade 1 · 18 décembre 2026** — La lèvre éclairée de l’arrosoir entoure une ouverture sombre. Un reflet en croissant suit le réservoir vert, avec une ombre côté patte. Le germe rappelle les nº 043 et 761 et Tanemon. Le corps en crochet, les deux feuilles nouées et l’arrosoir à deux feuilles le distinguent de leurs silhouettes ramassées. Teinte mesurée sur le stade 1 initial avec `analyser_corps` (337,1°), plage 20–40°, région connexe du corps passant par (254, 225). Bouche, nœud et arrosoir préservés. Variantes verte, bleue et or. Même canal alpha pour les quatre portraits. Comparaison limitée aux illustrations citées ci-dessus. Voir `_retouches_stade1` dans `art/demandes.json` pour la référence et la demande de retouche ChatGPT.

## serrile

[Pokédex 557](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/557.png) · [Pokédex 214](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/214.png) · [Wormmon](https://digimon.net/reference_en/detail.php?directory_name=wormmon)

**Avis** — Charge dorsale comme le nº 557, insecte bleu comme le nº 214, antennes comme Wormmon. Serrile porte deux feuilles courtes et une tulipe sous une cloche de verre. La serre de Serrarium prend un toit à pans avec lucarne relevée au-dessus de plusieurs fleurs. Sa verrière donne un contour différent du bloc de pierre, de la grande corne et du long corps segmenté des références.

## blairelle

[Pokédex 264](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/264.png) · [Pokédex 862](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/862.png) · [Bearmon](https://digimon.net/reference_en/detail.php?directory_name=bearmon)

**Avis** — Même idée de masque rayé et de petites oreilles rondes. Les nº 264 et 862 sont respectivement allongé et anguleux, Bearmon porte une casquette et des sangles. Blairelle est assise, pot serré entre les pattes et queue à pointe blanche. La collerette en éventail de Blairgile surplombe un tablier et un tour à pédale. Ratelou a une grande queue annelée et avance à quatre pattes.

## pliato

[Pokédex 027](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/027.png) · [Pokédex 232](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/232.png) · [Armadillomon](https://digimon.net/reference_en/detail.php?directory_name=armadimon)

**Avis** — Les plaques superposées et le museau effilé ont motivé la comparaison. Les références ont un dos bas, arrondi ou quadrillé, avec des griffes ou une trompe. Chez Pliato, le demi-éventail corail dépasse déjà de la tête, un petit soufflet fermé entre les mains. Plisson se tient debout, son grand accordéon déplié devant le tablier. Les lunettes rappellent Bricolin, qui court de profil avec de grandes oreilles et une clé.

## trufine

[Pokédex 590](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/590.png) · [Pokédex 868](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/868.png) · [Mushroomon](https://digimon.net/reference_en/detail.php?directory_name=mushmon)

**Avis** — Thèmes du champignon et de la pâtisserie. Le nº 590 et Mushroomon ont tous deux un large chapeau séparé du pied. Le nº 868 ressemble à une éclaboussure claire. Trufine tient en une masse bosselée à veinures lilas et nœud menthe. Sa cuiller devient chez Trufondue une poche à douille surplombant une tarte sur pied. Baobo se distingue par la toque, les baguettes et les plis de pâte.

## cricuit

[Pokédex 401](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/401.png) · [Pokédex 402](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/402.png) · [Pokédex 919](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/919.png) · [Pokédex 920](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/920.png)

**Avis** — Les deux premiers insectes ont un plastron et des antennes sombres courtes ou en lames. Les deux autres présentent des pattes fines et des masses anguleuses. Cricuit a deux antennes vertes en grandes boucles et des cuisses en croissant. Le pain rond tenu contre son ventre laisse place à un rouleau en avant, des ailes déployées et un foulard au stade Cricroûte.
