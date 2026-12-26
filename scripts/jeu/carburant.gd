## Carburant automatique et Maîtrise du Village (AGENTS.md, Économie, points 3 et 4) : réglages et état des
## brûleurs, sans toucher aux stocks. scripts/jeu/partie.gd paie, crédite et applique les bonus.
## Rien ne s'achète ni ne part sur le marché Steam : tout reste lié au compte.
##
## - Festin (interrupteur) : tant que la Cuisine a des plats, il en brûle un débit horaire fixé selon son
##   niveau ; en échange, XP et forces d'aventure montent selon ce niveau. Sans plats, il attend en silence.
## - Surchauffe de la couveuse (1, 2 ou 3) : au-delà de 1, chaque œuf qui couve brûle minerai, récolte et outils
##   pour aller plus vite. Le tirage des rares (Steam) n'en dépend jamais.
## - 2e couveuse : déblocable une fois, contre un palier de ressources.
## - Trop-plein (interrupteur) : ce qui dépasserait 80 % du plafond d'une ressource du village va à la Maîtrise,
##   rang infini, +1 % de production du village et d'XP par rang.
## - Tout seul (interrupteur, allumé dès le départ) : les bâtiments s'améliorent sans clic et le trop-plein est
##   allumé. Éteint, le trop-plein suit son propre interrupteur.
extends RefCounted

var tout_seul := true
var festin := false
## 1 = vitesse normale, sans consommation.
var surchauffe := 1
var maitrise_auto := false
var couveuse_2 := false
var rang := 0
## Points versés vers le rang suivant.
var jauge := 0.0
## Total versé depuis le début (bilan).
var verse := 0.0
## Plus haut niveau de Cuisine auquel le Festin a nourri une aventure (0 = jamais) : borne des records du Carnet.
var festin_niveau := 0
var _regles: Dictionary


## `regles` : section « carburant » de donnees/equilibrage.json.
func _init(regles: Dictionary) -> void:
	_regles = regles


func depuis_dict(d: Variant) -> void:
	var donnees: Dictionary = d if d is Dictionary else {}
	# Une partie d'avant ce réglage s'allume aussi.
	tout_seul = not is_same(donnees.get("tout_seul"), false)
	festin = donnees.get("festin", false) == true
	maitrise_auto = donnees.get("maitrise_auto", false) == true
	couveuse_2 = donnees.get("couveuse_2", false) == true
	surchauffe = clampi(_entier(donnees.get("surchauffe", 1), 1), 1, niveaux_surchauffe())
	rang = maxi(0, _entier(donnees.get("rang", 0), 0))
	jauge = maxf(0.0, _nombre(donnees.get("jauge", 0.0)))
	verse = maxf(0.0, _nombre(donnees.get("verse", 0.0)))
	festin_niveau = maxi(0, _entier(donnees.get("festin_niveau", 0), 0))
	# Une jauge trop pleine (réglage changé depuis) se convertit en rangs.
	verser(0.0)


func vers_dict() -> Dictionary:
	return {"tout_seul": tout_seul, "festin": festin, "surchauffe": surchauffe, "maitrise_auto": maitrise_auto,
		"couveuse_2": couveuse_2, "rang": rang, "jauge": jauge, "verse": verse, "festin_niveau": festin_niveau}


## Le trop-plein part à la Maîtrise : par « Tout seul », ou par son propre interrupteur.
func trop_plein() -> bool:
	return tout_seul or maitrise_auto


static func _nombre(valeur: Variant) -> float:
	return float(valeur) if (valeur is int or valeur is float) and is_finite(valeur) else 0.0


static func _entier(valeur: Variant, defaut: int) -> int:
	return int(valeur) if (valeur is int or valeur is float) and is_finite(valeur) else defaut


# --- Festin -------------------------------------------------------------------------------------------------

func _festin() -> Dictionary:
	return _regles.get("festin", {})


## 0 au niveau 1 de la Cuisine, 1 à son niveau maximal.
static func _part(niveau: int, niveau_max: int) -> float:
	return clampf(float(niveau - 1) / maxf(1.0, float(niveau_max - 1)), 0.0, 1.0)


func plats_par_heure(niveau_cuisine: int) -> float:
	var couts: Array = _festin().get("plats_par_heure", [12])
	return float(couts[clampi(niveau_cuisine - 1, 0, couts.size() - 1)])


func bonus_xp_festin(niveau_cuisine: int, niveau_max: int) -> float:
	return lerpf(float(_festin().get("xp_base", 0.3)), float(_festin().get("xp_max", 0.6)),
		_part(niveau_cuisine, niveau_max))


## Dégâts et récolte en aventure.
func bonus_aventure_festin(niveau_cuisine: int, niveau_max: int) -> float:
	return lerpf(float(_festin().get("aventure_base", 0.15)), float(_festin().get("aventure_max", 0.3)),
		_part(niveau_cuisine, niveau_max))


# --- Surchauffe et couveuses --------------------------------------------------------------------------------

func _niveaux() -> Array:
	return _regles.get("surchauffe", {}).get("niveaux", [{"vitesse": 1}])


func niveaux_surchauffe() -> int:
	return maxi(1, _niveaux().size())


func choisir_surchauffe(niveau: int) -> bool:
	if niveau < 1 or niveau > niveaux_surchauffe():
		return false
	surchauffe = niveau
	return true


## Multiplicateur de la surchauffe choisie, quand elle est payée.
func vitesse_surchauffe() -> float:
	return maxf(1.0, float(_niveaux()[surchauffe - 1].get("vitesse", 1)))


## Ce que brûle UN œuf en une heure de couvaison à la surchauffe choisie ({} au niveau 1).
func cout_surchauffe_par_heure() -> Dictionary:
	return (_niveaux()[surchauffe - 1].get("cout_par_heure", {}) as Dictionary).duplicate()


func places_couveuse() -> int:
	return 2 if couveuse_2 else 1


func cout_couveuse_2() -> Dictionary:
	return (_regles.get("couveuse_2", {}).get("cout", {}) as Dictionary).duplicate()


# --- Maîtrise du Village ------------------------------------------------------------------------------------

func _maitrise() -> Dictionary:
	return _regles.get("maitrise", {})


## Part du plafond au-delà de laquelle le trop-plein part à la Maîtrise.
func seuil() -> float:
	return clampf(float(_maitrise().get("seuil", 0.8)), 0.0, 1.0)


## Points pour passer du rang `r` au suivant : croissance douce, sans fin.
func cout_rang(r: int) -> float:
	return maxf(1.0, roundf(float(_maitrise().get("cout_base", 1000)) * pow(float(_maitrise().get("croissance", 1.06)), r)))


## Rend le nombre de rangs franchis.
func verser(points: float) -> int:
	jauge += maxf(0.0, points)
	verse += maxf(0.0, points)
	var gagnes := 0
	while jauge >= cout_rang(rang):
		jauge -= cout_rang(rang)
		rang += 1
		gagnes += 1
	return gagnes


## Production du village et XP de tous les Mons.
func facteur_maitrise() -> float:
	return 1.0 + rang * float(_maitrise().get("bonus_par_rang", 0.01))
