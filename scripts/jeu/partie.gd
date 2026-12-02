## La partie : tout l'état du jeu et ses règles, sans rien dessiner (scripts/jeu/jeu.gd la montre sur la bande).
##
## Boucle (AGENTS.md, Boucle) : les créatures travaillent seules à leur poste (mine, ferme, atelier, cuisine) et
## produisent des ressources ; la couveuse les consomme et fait éclore des œufs ; une créature sauvage passe de
## temps en temps, jeu ouvert seulement, et l'équipe tente de l'attraper seule (chance selon sa force) ; les
## niveaux se gagnent en travaillant, et un niveau fixé fait évoluer au stade 2.
## Rares : la partie ne les tire jamais ; à chaque naissance JEU OUVERT, elle appelle demandeur_rare
## (ServiceEnLigne.demander_tirage_rare), et ajouter_rare() accueille la réponse. Hors ligne : ni rare, ni sauvage.
## Tous les nombres viennent de donnees/equilibrage.json ; les espèces, de donnees/especes.json.
extends RefCounted

## origine : "depart", "eclosion", "capture" ou "rare".
signal creature_ajoutee(creature: Dictionary, origine: String)
signal niveau_gagne(creature: Dictionary)
signal evolution(creature: Dictionary)
signal oeuf_commence(oeuf: Dictionary)
## Une sauvage arrive sur la bande ({espece, niveau}) : celui qui la montre appelle tenter_capture quand
## l'équipe la rejoint. Sans personne pour la montrer (sans écran), elle passe sans être attrapée.
signal sauvage_apparue(sauvage: Dictionary)
signal sauvage_resolue(sauvage: Dictionary, capturee: bool)
## La répartition des créatures entre les postes a changé (arrivée, montée de niveau...).
signal postes_changes

const CHEMIN_ESPECES := "res://donnees/especes.json"
const CHEMIN_EQUILIBRAGE := "res://donnees/equilibrage.json"
const VERSION_SAUVEGARDE := 1

## donnees/equilibrage.json.
var reglages: Dictionary = {}
## Fiches de donnees/especes.json, par id.
var especes: Dictionary = {}
var ressources: Dictionary = {}
## Une créature : {uid, espece, niveau, xp, stade (1 ou 2), variante (0 = normale, 1..3 = rare), poste ("" = au repos)}.
var creatures: Array[Dictionary] = []
## {} = couveuse vide ; sinon {espece, avancement, duree} en secondes « réelles » (jeu ouvert : plus vite).
var oeuf: Dictionary = {}
## Secondes de jeu ouvert avant la prochaine sauvage.
var prochain_sauvage: float = 0.0
var prochain_uid: int = 1
var hasard: RandomNumberGenerator = RandomNumberGenerator.new()
## Appelée à chaque naissance jeu ouvert, jamais hors ligne (le jeu y branche ServiceEnLigne.demander_tirage_rare).
var demandeur_rare: Callable = Callable()


func _init(p_reglages: Dictionary = {}, p_especes: Dictionary = {}) -> void:
	hasard.randomize()
	reglages = p_reglages if not p_reglages.is_empty() else lire_json(CHEMIN_EQUILIBRAGE)
	var fiches: Dictionary = p_especes if not p_especes.is_empty() else lire_json(CHEMIN_ESPECES)
	for fiche: Variant in fiches.get("especes", []):
		if fiche is Dictionary:
			especes[str((fiche as Dictionary).get("id", ""))] = fiche


static func lire_json(chemin: String) -> Dictionary:
	if not FileAccess.file_exists(chemin):
		return {}
	# fix-ok: JSON.parse_string écrit « ERROR: Parse JSON failed » sur une sauvegarde abîmée, et lancer-tests.ps1
	# compte cette ligne comme une erreur (mesuré le 2026-12-02 : banc en code 1). JSON.parse rend un code, sans erreur.
	var lecteur: JSON = JSON.new()
	if lecteur.parse(FileAccess.get_file_as_string(chemin)) != OK:
		push_warning("%s illisible (ligne %d) : %s" % [chemin, lecteur.get_error_line(), lecteur.get_error_message()])
		return {}
	return lecteur.data if lecteur.data is Dictionary else {}


## Partie neuve : l'équipe et les ressources de départ (equilibrage.json, depart).
func nouvelle() -> void:
	var depart: Dictionary = reglages.get("depart", {})
	creatures.clear()
	oeuf = {}
	prochain_uid = 1
	ressources = {}
	for poste: Dictionary in postes():
		ressources[str(poste["ressource"])] = 0.0
	for nom: String in (depart.get("ressources", {}) as Dictionary):
		ressources[nom] = float(depart["ressources"][nom])
	for espece: Variant in depart.get("especes", []):
		ajouter_creature(str(espece), 1, 0, "depart")
	programmer_sauvage()


# --- Le temps qui passe ------------------------------------------------------------------------------------------

## Fait avancer la partie de `secondes`. `ouvert` : jeu ouvert (sauvages, rares, couveuse accélérée) ou hors ligne.
func avancer(secondes: float, ouvert: bool) -> void:
	if secondes <= 0.0:
		return
	_travailler(secondes)
	_couver(secondes, ouvert)
	if ouvert:
		prochain_sauvage -= secondes
		if prochain_sauvage <= 0.0:
			programmer_sauvage()
			if not especes.is_empty():
				sauvage_apparue.emit({"espece": _espece_au_hasard(), "niveau": _niveau_sauvage()})


## Rattrape le temps passé jeu fermé, plafonné (equilibrage.json, temps.hors_ligne_max_heures) : travail,
## niveaux, couveuse au rythme réel. Ni sauvage ni rare. Rend le bilan (secondes comptées, gains, naissances).
func simuler_hors_ligne(secondes: float) -> Dictionary:
	var temps: Dictionary = reglages.get("temps", {})
	var duree: float = clampf(secondes, 0.0, float(temps.get("hors_ligne_max_heures", 8)) * 3600.0)
	var pas: float = maxf(1.0, float(temps.get("pas_hors_ligne_secondes", 60)))
	var avant: Dictionary = ressources.duplicate()
	var nombre_avant: int = creatures.size()
	var reste: float = duree
	while reste > 0.0:
		var morceau: float = minf(pas, reste)
		avancer(morceau, false)
		reste -= morceau
	var gains: Dictionary = {}
	for nom: String in ressources:
		gains[nom] = float(ressources[nom]) - float(avant.get(nom, 0.0))
	return {"secondes": duree, "gains": gains, "naissances": creatures.size() - nombre_avant}


func programmer_sauvage() -> void:
	var regles: Dictionary = reglages.get("sauvages", {})
	prochain_sauvage = hasard.randf_range(float(regles.get("intervalle_min_minutes", 20)),
		float(regles.get("intervalle_max_minutes", 40))) * 60.0


# --- Travail, niveaux, évolution --------------------------------------------------------------------------------

func _travailler(secondes: float) -> void:
	var xp_seconde: float = float(_regle("travail", "xp_par_heure", 30.0)) / 3600.0
	for creature: Dictionary in creatures:
		var poste: String = creature["poste"]
		if poste == "":
			continue
		var ressource: String = ressource_du_poste(poste)
		ressources[ressource] = float(ressources.get(ressource, 0.0)) + production_par_seconde(creature) * secondes
		gagner_xp(creature, xp_seconde * secondes)


## Production d'une créature à son poste (unités par seconde) : niveau, stade, et métier préféré ou non.
func production_par_seconde(creature: Dictionary) -> float:
	if creature["poste"] == "":
		return 0.0
	var travail: Dictionary = reglages.get("travail", {})
	var taux: float = float(travail.get("production_par_heure", 60.0)) / 3600.0
	taux *= 1.0 + float(travail.get("bonus_par_niveau", 0.1)) * (int(creature["niveau"]) - 1)
	if int(creature["stade"]) == 2:
		taux *= float(travail.get("multiplicateur_stade2", 1.5))
	if creature["poste"] != metier(creature):
		taux *= float(travail.get("efficacite_hors_metier", 0.5))
	return taux


## XP pour passer du niveau `niveau` au suivant.
func xp_pour_niveau(niveau: int) -> float:
	var regles: Dictionary = reglages.get("niveaux", {})
	return float(regles.get("xp_base", 20.0)) * pow(float(regles.get("croissance", 1.25)), niveau - 1)


func gagner_xp(creature: Dictionary, xp: float) -> void:
	var regles: Dictionary = reglages.get("niveaux", {})
	var niveau_max: int = int(regles.get("niveau_max", 30))
	creature["xp"] = float(creature["xp"]) + xp
	var monte: bool = false
	while int(creature["niveau"]) < niveau_max and float(creature["xp"]) >= xp_pour_niveau(int(creature["niveau"])):
		creature["xp"] = float(creature["xp"]) - xp_pour_niveau(int(creature["niveau"]))
		creature["niveau"] = int(creature["niveau"]) + 1
		monte = true
		niveau_gagne.emit(creature)
		_verifier_evolution(creature)
	if int(creature["niveau"]) >= niveau_max:
		creature["xp"] = 0.0
	if monte:
		affecter()


func _verifier_evolution(creature: Dictionary) -> void:
	if int(creature["stade"]) == 1 and int(creature["niveau"]) >= int(_regle("niveaux", "niveau_evolution", 10)):
		creature["stade"] = 2
		evolution.emit(creature)


# --- Couveuse ------------------------------------------------------------------------------------------------

func _couver(secondes: float, ouvert: bool) -> void:
	var regles: Dictionary = reglages.get("couveuse", {})
	if oeuf.is_empty():
		var cout: Dictionary = regles.get("cout", {})
		if especes.is_empty() or not peut_payer(cout):
			return
		for nom: String in cout:
			ressources[nom] = float(ressources.get(nom, 0.0)) - float(cout[nom])
		oeuf = {"espece": _espece_au_hasard(), "avancement": 0.0, "duree": float(regles.get("duree_heures", 3)) * 3600.0}
		oeuf_commence.emit(oeuf)
	oeuf["avancement"] = float(oeuf["avancement"]) + secondes * (float(regles.get("acceleration_jeu_ouvert", 3)) if ouvert else 1.0)
	if float(oeuf["avancement"]) < float(oeuf["duree"]):
		return
	var espece: String = oeuf["espece"]
	oeuf = {}
	ajouter_creature(espece, 1, 0, "eclosion")
	# Une naissance jeu ouvert peut être rare : c'est le service en ligne qui tire, jamais la partie.
	if ouvert and demandeur_rare.is_valid():
		demandeur_rare.call()


func peut_payer(cout: Dictionary) -> bool:
	for nom: String in cout:
		if float(ressources.get(nom, 0.0)) < float(cout[nom]):
			return false
	return true


## Œuf réchauffé (clic sur la couveuse) : quelques minutes d'avance. Faux si la couveuse est vide.
func rechauffer_oeuf() -> bool:
	if oeuf.is_empty():
		return false
	oeuf["avancement"] = float(oeuf["avancement"]) + float(_regle("coup_de_pouce", "recolte_minutes", 3)) * 60.0
	return true


## Avancement de l'œuf (0..1), -1 si la couveuse est vide.
func avancement_oeuf() -> float:
	if oeuf.is_empty():
		return -1.0
	return clampf(float(oeuf["avancement"]) / maxf(1.0, float(oeuf["duree"])), 0.0, 1.0)


# --- Sauvages ----------------------------------------------------------------------------------------------

## Force de l'équipe au travail : somme des niveaux, le stade 2 compte plus.
func force_equipe() -> float:
	var force: float = 0.0
	for creature: Dictionary in creatures:
		if creature["poste"] != "":
			force += int(creature["niveau"]) * (float(_regle("capture", "multiplicateur_stade2", 1.5)) if int(creature["stade"]) == 2 else 1.0)
	return force


## Chance que l'équipe attrape une sauvage de ce niveau : force de l'équipe contre force de la sauvage, bornée.
func chance_capture(niveau_sauvage: int) -> float:
	var regles: Dictionary = reglages.get("capture", {})
	var equipe: float = force_equipe()
	var sauvage: float = maxf(1.0, float(niveau_sauvage)) * float(regles.get("poids_sauvage", 2.0))
	return clampf(equipe / (equipe + sauvage), float(regles.get("chance_min", 0.1)), float(regles.get("chance_max", 0.9)))


## L'équipe tente d'attraper la sauvage, seule, sans objet lancé. Attrapée : elle rejoint l'équipe à son niveau.
func tenter_capture(sauvage: Dictionary) -> bool:
	var capturee: bool = hasard.randf() < chance_capture(int(sauvage.get("niveau", 1)))
	if capturee:
		ajouter_creature(str(sauvage["espece"]), int(sauvage.get("niveau", 1)), 0, "capture")
	sauvage_resolue.emit(sauvage, capturee)
	return capturee


func _niveau_sauvage() -> int:
	var total: int = 0
	var nombre: int = 0
	for creature: Dictionary in creatures:
		if creature["poste"] != "":
			total += int(creature["niveau"])
			nombre += 1
	var moyenne: int = roundi(float(total) / nombre) if nombre > 0 else 1
	var ecart: int = int(_regle("sauvages", "ecart_niveau", 2))
	return maxi(1, moyenne + hasard.randi_range(-ecart, ecart))


# --- Équipe ------------------------------------------------------------------------------------------------

func ajouter_creature(espece: String, niveau: int, variante: int, origine: String) -> Dictionary:
	if not especes.has(espece):
		push_warning("Espèce inconnue ignorée : %s" % espece)
		return {}
	var creature: Dictionary = {"uid": prochain_uid, "espece": espece, "niveau": maxi(1, niveau), "xp": 0.0,
		"stade": 1, "variante": variante, "poste": ""}
	prochain_uid += 1
	creatures.append(creature)
	_verifier_evolution(creature)
	affecter()
	creature_ajoutee.emit(creature, origine)
	return creature


## Réponse du service en ligne (signal rare_obtenue) : la rare naît dans l'équipe, avec sa variante.
func ajouter_rare(espece: String, variante: int) -> Dictionary:
	return ajouter_creature(espece, 1, clampi(variante, 1, 3), "rare")


## Répartit l'équipe : chaque poste prend d'abord les créatures de son métier (rares, puis plus hauts niveaux),
## puis ses places libres se remplissent avec le reste (moins efficace hors métier). Le reste se repose.
func affecter() -> void:
	var avant: Array[String] = []
	for creature: Dictionary in creatures:
		avant.append(creature["poste"])
		creature["poste"] = ""
	var libres: Dictionary = {}
	for poste: Dictionary in postes():
		libres[str(poste["id"])] = int(poste.get("places", 3))
	var ordre: Array[Dictionary] = creatures.duplicate()
	ordre.sort_custom(_passe_avant)
	for creature: Dictionary in ordre:
		var prefere: String = metier(creature)
		if int(libres.get(prefere, 0)) > 0:
			creature["poste"] = prefere
			libres[prefere] = int(libres[prefere]) - 1
	for creature: Dictionary in ordre:
		if creature["poste"] != "":
			continue
		for poste: Dictionary in postes():
			var id: String = poste["id"]
			if int(libres[id]) > 0:
				creature["poste"] = id
				libres[id] = int(libres[id]) - 1
				break
	for i: int in creatures.size():
		if creatures[i]["poste"] != avant[i]:
			postes_changes.emit()
			return


static func _passe_avant(a: Dictionary, b: Dictionary) -> bool:
	var rare_a: bool = int(a["variante"]) > 0
	if rare_a != (int(b["variante"]) > 0):
		return rare_a
	if int(a["niveau"]) != int(b["niveau"]):
		return int(a["niveau"]) > int(b["niveau"])
	return int(a["uid"]) < int(b["uid"])


func trouver(uid: int) -> Dictionary:
	for creature: Dictionary in creatures:
		if int(creature["uid"]) == uid:
			return creature
	return {}


func metier(creature: Dictionary) -> String:
	return str((especes.get(creature["espece"], {}) as Dictionary).get("metier", ""))


func postes() -> Array[Dictionary]:
	var liste: Array[Dictionary] = []
	for poste: Variant in reglages.get("postes", []):
		if poste is Dictionary:
			liste.append(poste)
	return liste


func ressource_du_poste(poste_id: String) -> String:
	for poste: Dictionary in postes():
		if poste["id"] == poste_id:
			return poste["ressource"]
	return ""


# --- Coups de pouce (clics, jamais obligatoires) -------------------------------------------------------------

## Caresse d'une créature : un peu d'XP et une petite récolte de son poste. Rend {ressource, quantite, xp}.
func coup_de_pouce(uid: int) -> Dictionary:
	var creature: Dictionary = trouver(uid)
	if creature.is_empty():
		return {}
	var regles: Dictionary = reglages.get("coup_de_pouce", {})
	var xp: float = float(regles.get("xp", 2))
	gagner_xp(creature, xp)
	if creature["poste"] == "":
		return {"ressource": "", "quantite": 0.0, "xp": xp}
	var ressource: String = ressource_du_poste(creature["poste"])
	var quantite: float = production_par_seconde(creature) * float(regles.get("recolte_minutes", 3)) * 60.0
	ressources[ressource] = float(ressources.get(ressource, 0.0)) + quantite
	return {"ressource": ressource, "quantite": quantite, "xp": xp}


## Récolte d'un poste (clic sur le poste) : quelques minutes du travail de tous ceux qui y sont.
func recolter_poste(poste_id: String) -> float:
	var quantite: float = 0.0
	for creature: Dictionary in creatures:
		if creature["poste"] == poste_id:
			quantite += production_par_seconde(creature) * float(_regle("coup_de_pouce", "recolte_minutes", 3)) * 60.0
	var ressource: String = ressource_du_poste(poste_id)
	if ressource != "":
		ressources[ressource] = float(ressources.get(ressource, 0.0)) + quantite
	return quantite


# --- Sauvegarde (user://, puis Steam Cloud) ---------------------------------------------------------------

func vers_dict() -> Dictionary:
	var equipe: Array[Dictionary] = []
	for creature: Dictionary in creatures:
		equipe.append({"uid": creature["uid"], "espece": creature["espece"], "niveau": creature["niveau"],
			"xp": creature["xp"], "stade": creature["stade"], "variante": creature["variante"]})
	return {"version": VERSION_SAUVEGARDE, "ressources": ressources.duplicate(), "creatures": equipe,
		"oeuf": oeuf.duplicate(), "prochain_sauvage": prochain_sauvage, "prochain_uid": prochain_uid}


func depuis_dict(donnees: Dictionary) -> void:
	ressources = {}
	for poste: Dictionary in postes():
		ressources[str(poste["ressource"])] = 0.0
	for nom: Variant in (donnees.get("ressources", {}) as Dictionary):
		ressources[str(nom)] = maxf(0.0, float(donnees["ressources"][nom]))
	creatures.clear()
	for fiche: Variant in donnees.get("creatures", []):
		if not fiche is Dictionary or not especes.has(str((fiche as Dictionary).get("espece", ""))):
			continue
		var f: Dictionary = fiche
		creatures.append({"uid": int(f.get("uid", 0)), "espece": str(f["espece"]), "niveau": maxi(1, int(f.get("niveau", 1))),
			"xp": maxf(0.0, float(f.get("xp", 0.0))), "stade": clampi(int(f.get("stade", 1)), 1, 2),
			"variante": clampi(int(f.get("variante", 0)), 0, 3), "poste": ""})
	var o: Dictionary = donnees.get("oeuf", {})
	oeuf = {} if o.is_empty() or not especes.has(str(o.get("espece", ""))) else {"espece": str(o["espece"]),
		"avancement": float(o.get("avancement", 0.0)), "duree": float(o.get("duree", 3600.0))}
	prochain_sauvage = float(donnees.get("prochain_sauvage", 0.0))
	prochain_uid = int(donnees.get("prochain_uid", 1))
	for creature: Dictionary in creatures:
		prochain_uid = maxi(prochain_uid, int(creature["uid"]) + 1)
	if prochain_sauvage <= 0.0:
		programmer_sauvage()
	affecter()


## Écrit la partie (JSON) avec l'heure de l'écriture, d'abord dans un fichier à côté puis par renommage :
## un arrêt brutal pendant l'écriture ne casse pas la sauvegarde précédente.
func sauvegarder(chemin: String, maintenant: float) -> bool:
	var donnees: Dictionary = vers_dict()
	donnees["horodatage"] = maintenant
	DirAccess.make_dir_recursive_absolute(chemin.get_base_dir())
	var provisoire: String = chemin + ".tmp"
	var fichier: FileAccess = FileAccess.open(provisoire, FileAccess.WRITE)
	if fichier == null:
		push_error("Sauvegarde impossible (%s) : %s" % [provisoire, error_string(FileAccess.get_open_error())])
		return false
	# Pleine précision : une partie relue est exactement celle qui a été écrite.
	fichier.store_string(JSON.stringify(donnees, "\t", true, true))
	fichier.close()
	return DirAccess.rename_absolute(provisoire, chemin) == OK


## Relit la partie, puis rattrape le temps passé depuis sa sauvegarde (hors ligne, plafonné).
## Rend le bilan hors ligne, ou {} sans sauvegarde lisible (la partie reste alors telle quelle).
func charger(chemin: String, maintenant: float) -> Dictionary:
	var donnees: Dictionary = lire_json(chemin)
	if donnees.is_empty():
		return {}
	depuis_dict(donnees)
	# Une horloge qui recule (heure changée à la main) ne fait rien gagner ni perdre.
	return simuler_hors_ligne(maxf(0.0, maintenant - float(donnees.get("horodatage", maintenant))))


func _espece_au_hasard() -> String:
	var ids: Array = especes.keys()
	return str(ids[hasard.randi_range(0, ids.size() - 1)])


func _regle(section: String, cle: String, defaut: Variant) -> Variant:
	return (reglages.get(section, {}) as Dictionary).get(cle, defaut)
