# Dessiner des Mons

```
python outils-art/chaine.py mons art/demandes/<série>.json [id | id-stade1 ...] [--refaire]
```
Une commande fait tout : elle demande à ChatGPT les dessins qui manquent, les contrôle, écrit `assets/creatures/<id>/`
(512 px, plus 3 rares par stade), les teintes dans `donnees/especes.json`, et la planche `art/planches/<série>.jpg`.

| Code | Sens |
|---|---|
| 0 | tout est dans le jeu |
| 1 | au moins un Mon refusé ou en attente : la raison est affichée |
| 2 | fichier de demandes mal écrit |
| 6 | limite de ChatGPT atteinte : relancer plus tard, seuls les dessins manquants sont redemandés |

## Le fichier de demandes
Un fichier par série (`art/demandes/mine.json`…), pour que deux séries avancent sans se gêner. Modèle : `premiers.json`.

```json
{"mons": [
  {"id": "mirelou", "stade": 2, "description": "…", "reference": "art/cible/v2/geolynx.png"},
  {"id": "mirelou", "stade": 1, "description": "The baby of the creature in the reference image: …",
   "reference": "art/sources/mons/mirelou-stade2.png"}
]}
```
- `description` : en anglais, seulement ce qui est propre au Mon. Le texte de rendu de `art/direction-artistique.md` et la
  vue (tourné vers la droite, une seule créature) sont ajoutés seuls. Jamais de nom de licence.
- `reference` : une image cible, ou l'adulte du même fichier : il est alors dessiné en premier.
- `source` à la place de `reference` : un dessin déjà fait, pris tel quel. `"miroir": true` s'il regarde à gauche.
- `flottants` : nombre de morceaux détachés voulus (gouttes, étincelles). 0 par défaut.

Un dessin est **refusé** s'il touche un bord, est coupé net, a un morceau flottant non voulu, est trop petit ou n'a pas de
trait noir. Il part dans `.autowin-tmp/refusees/` et est redemandé (3 essais). La source haute définition reste dans
`art/sources/mons/<id>-stadeN.png` ; `--refaire` en demande une autre.

## Les rares
Seul le corps change de teinte ; trait noir, yeux et autres couleurs restent. Troisième rare : or, ou platine si le Mon ou
une de ses rares est déjà dorée. **Regarder la planche**, puis régler si besoin dans la demande :
- `teinte_corps` (degrés) : la couleur à changer quand ce n'est pas la plus étendue ;
- `tolerance` `[plein, rien]` (degrés) : la resserrer si une couleur voisine change aussi ;
- `rares` `[t1, t2]` : les deux teintes rares ;
- `proteger` `[[gauche, haut, droite, bas]]` (parts de l'image) : zones à laisser telles quelles.

## Ensuite
1. Accessoires : `python outils-art/accessoires.py ancrages`, puis `… planche <dossier> <id…>`. Un casque ou une écharpe
   mal posé se corrige dans `CORRECTIONS` de `accessoires.py`, jamais dans le JSON.
2. Ressemblance : comparer aux créatures officielles et écrire l'**Avis** dans `art/ressemblance.md`.
3. `python outils-art/chaine.py verifier` (0 = bon).

Les anciennes images `-nu` (Mon sans son chapeau) s'effacent quand le Mon est redessiné : retirer alors l'espèce de la
liste de `tests/jeu/test_cosmetiques.gd`.

## Les petits objets
Équipements, ressources, essences, œufs, accessoires et nids se font par planches de plusieurs objets, décrites dans
`art/sources/objets/demandes.json` : `python outils-art/objets.py generer`, `decouper`, `planche <image>` (à relire à 128 et
48 px), `verifier` (0 = bon). Un nouvel objet : une ligne dans une planche, puis `generer <planche> --refaire`. Changer
l'écharpe ou le casque oblige à relire leur pose avec `accessoires.py planche`.

Tests : `python -I -m unittest discover -s outils-art -p "test_*.py"`.
