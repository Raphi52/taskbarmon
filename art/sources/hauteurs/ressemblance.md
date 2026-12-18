# Hauteurs — revue des dessins du 17 décembre 2026

Les deux stades de chaque espèce ont été comparés aux vingt portraits de base du jeu et aux illustrations officielles indiquées sous chaque nom. Les trois variantes gardent le contour et la transparence de leur stade. Les comparaisons portent donc sur vingt silhouettes. Les images externes ont servi uniquement à la revue, sans entrer dans les demandes ni dans le jeu.

Les numéros renvoient directement aux dessins du Pokédex et les noms aux fiches de l’encyclopédie Digimon. Les deux groupes de personnages et les scènes de la [présentation officielle de Pocketpair](https://www.pocketpair.jp/games/palworld/) ont aussi été examinés, en particulier le petit animal rose à oreilles pointues, le grand oiseau aux ailes bleues, le mouton et les personnages à fleurs. Aucun double évident dans cette sélection. Elle ne couvre pas les catalogues entiers. La recherche d’une référence supplémentaire sous le nom « chuumon » n’a pas rendu d’illustration exploitable. Elle ne compte pas dans les comparaisons.

### Sources de production et écarts observés

Les demandes de ce lot complètent les textes communs de `art/fiche-de-style.md`. Une planche de deux stades et une planche de cinq icônes par espèce, en PNG transparent 1536 × 1024. Les premiers appels de `image-chatgpt.mjs` ont signalé un service indisponible ou rendu des fichiers identiques pour des espèces différentes. Ces sorties ont été écartées. Les planches retenues viennent de la génération d’images intégrée à ChatGPT, sans API payante. Le premier papillon touchait le bord droit et sa teinte était mal ciblée. Le dessin retenu a été refait avec plus de marge.

Le détourage, la séparation, le cadrage, les changements de teinte et les vérifications passent par `outils-art/chaine.py` dans une racine temporaire. Pour les deux stades, centres de teinte du corps en degrés dans l’ordre des fiches de ce lot — 175, 19, 270, 229, 19, 326, 353, 250, 174 et 203. Le masque fourni à `variante` multiplie les rampes de saturation (0,12 à 0,26, ou 0,28 à 0,46 pour Mottine et Volin) et de clarté (0,37 à 0,54). La plage de teinte est de 14 à 29 degrés, de 20 à 34 pour Lumite. Cela évite de prendre les outils pour le pelage. Les demandes reproduisent les sujets et la composition, sans garantie d’un dessin identique au pixel près.

Lecture des planches de contrôle — « barre 48 px », « stade 1 », « rare 1 », « rare 2 », « brillante », « stade 2 », puis les mêmes variantes. Les 50 icônes ont été relues à 128 px et à 40 px sur fond sombre et clair. Les aplats, reflets blancs et contours prune sont plus simples que les textures des dix premières espèces. À 48 px, certains détails secondaires comme les points des joues et les coutures disparaissent. Les accessoires qui portent l’évolution restent visibles.

## tamisou · Tamisou → Criblou

[Pokédex 026](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/026.png) · [Pokédex 702](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/702.png) · [Pokédex 659](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/659.png) · [Patamon](https://digimon.net/reference_en/detail.php?directory_name=patamon)

**Avis** — La queue fine et les oreilles dressées rapprochent la gerboise des rongeurs 026 et 702. Le 659 a des oreilles en mains. Ici les oreilles ont un creux corail, les pieds sont deux larges chaussons et la queue dessine une boucle lestée d’un losange. Le petit est assis avec son tamis. L’adulte bondit avec une trieuse à trois plateaux. Aucun casque ni véhicule à chenilles comme chez Bouloche.

## mottine · Mottine → Semotte

[Pokédex 399](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/399.png) · [Pokédex 505](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/505.png) · [Pokédex 819](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/819.png)

**Avis** — Les incisives et le museau clair rappellent le 399. Mottine se tient debout, sans la collerette du 399, le masque du 505 ou la haute queue du 819. Le grand radis rond occupe le ventre du petit. Adulte, la marmotte en salopette pousse un semoir rose à roue unique. Le radis et sa roue distinguent aussi ce profil du tracteur de Patatou.

**Retouche du stade 1 · 18 décembre 2026** — Les touffes de la joue, des pattes et du flanc se superposent avec une ombre douce. Les incisives restent le point commun avec le nº 399. Le radis serré contre le ventre, la queue courte et la pose debout la distinguent de sa collerette, du masque du nº 505 et de la queue haute du nº 819. Pelage à 19°, plage 14–29°, rampe de saturation 0,28–0,46, renforcée sur le ventre crème. La rampe de clarté supplémentaire est limitée aux yeux et au nez pour garder les ombres des touffes. Museau et queue protégés. Variantes verte, violette et or. Même canal alpha pour les quatre portraits. Comparaison limitée aux illustrations citées ci-dessus. Voir `_retouches_stade1` dans `art/demandes.json` pour la référence et la demande de retouche ChatGPT.

## arroki · Arroki → Cornaverse

[Pokédex 672](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/672.png) · [Pokédex 673](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/673.png) · [Pokédex 832](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/832.png) · [Goatmon](https://digimon.net/reference_en/detail.php?directory_name=goatmon)

**Avis** — Les cornes et les sabots sont communs aux caprins. Les 672 et 673 ont une masse de feuilles et le 832 une épaisse toison. Goatmon a des cornes en arc et une tête cuirassée. Ici les cornes du petit finissent en pommes d’arrosoir. Chez l’adulte, les deux grandes arches partent du tonneau, au-dessus des petites cornes. Les gouttelettes détachées du dessin brut ont disparu au nettoyage. Le centre de teinte du violet a été fixé à 270° pour que la brillante soit platine et se distingue de la rare orange.

## plumail · Plumail → Timbray

[Pokédex 821](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/821.png) · [Pokédex 441](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/441.png) · [Pokédex 225](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/225.png) · [Piyomon](https://digimon.net/reference_en/detail.php?directory_name=piyomon) · [Muchomon](https://digimon.net/reference_en/detail.php?directory_name=muchomon)

**Avis** — Le 821 partage le plumage bleu et le 225 le thème de la livraison. Ni la tête en note du 441, ni les serres et la longue plume de Piyomon ne se retrouvent ici. Le geai est posé sur un tampon carré, avec deux plumes de queue dentelées comme des timbres. La casquette, la sacoche pleine de lettres et le rouleau prolongent le profil en vol. Le bec court est distinct de celui d’Ornisoc.

## volin · Volin → Pliavol

[Pokédex 587](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/587.png) · [Pokédex 417](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/417.png) · [Pokédex 820](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/820.png) · [Patamon](https://digimon.net/reference_en/detail.php?directory_name=patamon)

**Avis** — Le 587 est la comparaison la plus proche en vol. La membrane de Volin est plissée et bordée d’or, les oreilles sont rondes et la queue est un éventail sans rayure, loin des queues hérissées du 417 et du 820. Au sol il présente un cerf-volant. En vol ses quatre pattes tendent la voilure, une bobine traverse le ventre et trois nœuds longent la queue. Patamon vole avec ses oreilles.

## lumite · Lumite → Luméole

[Pokédex 049](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/049.png) · [Pokédex 414](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/414.png) · [Pokédex 873](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/873.png) · [Morphomon](https://digimon.net/reference_en/detail.php?directory_name=morphomon)

**Avis** — Les ailes larges des 049, 414 et 873 et de Morphomon sont les points communs. Lumite replie d’abord une aile marquée d’un croissant et porte une lanterne en pendentif. À l’évolution, quatre fenêtres cintrées se déploient autour du visage et les pattes portent la grande lanterne. Les deux antennes en plumes dorées et la collerette abricot restent visibles.

**Retouche du stade 2 · 18 décembre 2026** — Des ombres bordent les nervures dorées et séparent les deux paires d’ailes. Les reflets traversent les vitres. Les quatre fenêtres cintrées et la lanterne tenue à deux pattes distinguent toujours cette forme des ailes pâles du nº 049, effilées du nº 873 ou étalées du nº 414 et des ailes bleues de Morphomon. Teinte 326°, plage 20–34°, rampe de saturation 0,12–0,26. Pour ce stade retouché, seule la rampe de clarté de `variante` protège les ombres. La seconde rampe des planches initiales laissait des taches violettes dans les ailes recolorées. Comparaison limitée aux illustrations citées ci-dessus. Les variantes verte, bleue et or conservent le même canal alpha. Voir `_retouches_stade2` dans `art/demandes.json` pour la référence et la demande de retouche ChatGPT.

## filili · Filili → Tisseline

[Pokédex 595](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/595.png) · [Pokédex 917](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/917.png) · [Pokédex 168](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/168.png) · [Dokugumon](https://digimon.net/reference_en/detail.php?directory_name=dokugumon)

**Avis** — Le 917 associe aussi araignée et fil. Chez lui, une boule blanche surplombe une petite tête jaune et des pattes fines. Ici la tête rose, le nœud menthe, les moufles rondes et la bobine occupent l’avant. L’évolution porte un métier en bois et un ruban à carreaux. Les pattes ne sont ni pointues comme chez le 168 et Dokugumon, ni enfouies dans la fourrure jaune du 595. Tricopaga reste reconnaissable à son cou et à ses sabots.

## pistoupi · Pistoupi → Moulinou

[Pokédex 572](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/572.png) · [Pokédex 573](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/573.png) · [Pokédex 183](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/183.png) · [Cutemon](https://digimon.net/reference_en/detail.php?directory_name=cutemon)

**Avis** — Les oreilles et la queue touffue rapprochent le chinchilla des 572 et 573. Ses oreilles presque circulaires à cœur pêche, la pointe crème de la queue et les deux traits sur les joues changent le profil. Le 183 a une boule au bout d’une queue filiforme et Cutemon de longues oreilles. Le petit sort du mortier. L’adulte actionne un moulin à quatre pales. Ni clé ni queue mécanique comme chez Bricolin.

## edelune · Édelune → Infuselle

[Pokédex 829](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/829.png) · [Pokédex 855](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/855.png) · [Pokédex 182](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/182.png) · [Floramon](https://digimon.net/reference_en/detail.php?directory_name=floramon)

**Avis** — Les 829 et 182 et Floramon portent les fleurs au-dessus du visage. Ici le visage turquoise est au centre de l’étoile de pétales en feutre, sous trois pompons jaunes. Le petit tient une tasse et l’adulte porte une double couronne autour du visage. La théière évoque le 855, mais son anse et son bec encadrent ici le bas du corps, sous une grande tête florale qui reste entière.

## moussel · Moussel → Fouettine

[Pokédex 685](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/685.png) · [Pokédex 869](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/869.png) · [Pokédex 333](https://www.pokemon.com/static-assets/content-assets/cms2/img/pokedex/full/333.png) · [Shortmon](https://digimon.net/reference_en/detail.php?directory_name=shortmon)

**Avis** — La cerise et le glaçage rappellent le thème des 685 et 869. Le 333 porte les nuages sur les ailes et Shortmon a une tête en part de gâteau. Chez Moussel, le nuage bleu forme le corps entier, avec des pieds en gouttes et une poche à douille. L’adulte est étagé dans un bol de cuivre roulant, avec deux fouets à droite. Sa forme se distingue du petit pain coiffé de Baobo.
