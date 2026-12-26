## Une recette désigne le même objet dans le sac, la fabrication et Mon équipe.
extends RefCounted

const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Village := preload("res://scripts/interface/village.gd")

## Ordre d'affichage et objet qui représente chaque emplacement.
const PLACES := {"tete": "casque", "corps": "plastron", "main": "maillet",
	"cou": "grelot", "dos": "sacoche", "pieds": "bottes"}


static func nom(id: String) -> String:
	return Langues.texte("OBJET_" + id.to_upper())


static func aide_retour(rendu: Dictionary, manque: Dictionary) -> String:
	var montants := rendu if manque.is_empty() else manque
	var lignes: PackedStringArray = []
	for id: String in montants:
		lignes.append("%s%s %s" % ["+" if manque.is_empty() else "", Langues.nombre(ceilf(montants[id])), Langues.ressource(id)])
	var detail := " · ".join(lignes)
	return detail if manque.is_empty() else Langues.texte("ATELIER_LIBERER", [detail])


static func emplacement(place: String) -> String:
	return Langues.texte("EQUIPE_" + place.to_upper())


static func couleur(rang: int) -> Color:
	return Style.QUALITES[rang]


static func qualite(rang: int, qualites: Array) -> String:
	return Langues.texte("QUALITE_" + str(qualites[rang].id).to_upper())


static func pourcent(valeur: float) -> String:
	return Langues.texte("ATELIER_POURCENT", [roundi(100 * valeur)])


static func effet(cle: String, court := false) -> String:
	if cle == "recolte":
		return Langues.texte("EXP_RECOLTE" if court else "ATELIER_RECOLTE")
	return Village.nom(cle)


static func bonus(recette: Dictionary, valeur: float, court := false) -> String:
	return Langues.texte("ATELIER_BONUS", [effet(recette.effet, court), roundi(100 * valeur)])


## Ligne du dernier butin de biome (signal butin_obtenu de scripts/jeu/partie.gd) : Essence et pièce de boss.
static func butin(details: Dictionary, qualites: Array) -> String:
	var morceaux: PackedStringArray = []
	if int(details.get("essences", 0)) > 0:
		morceaux.append("+%d %s" % [int(details.essences), Langues.ressource(str(details.essence))])
	if int(details.get("piece", 0)) != 0 and str(details.get("recette", "")) != "":
		var rang := clampi(int(details.get("qualite", 0)), 0, qualites.size() - 1)
		morceaux.append("%s (%s)" % [nom(details.recette), qualite(rang, qualites)])
	var cle := "BUTIN_BOSS" if str(details.get("type", "")) == "boss" else "BUTIN_DERNIER"
	return Langues.texte(cle, [" · ".join(morceaux)])


static func detail(id: String) -> String:
	return Langues.texte("DETAIL_" + id.to_upper())


## L'image d'un équipement, d'une ressource ou d'une Essence : assets/objets/, faites par outils-art/objets.py.
static func illustration(id: String) -> Texture2D:
	return load("res://assets/objets/%s.png" % id) as Texture2D
