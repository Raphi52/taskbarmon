## La partie : tout l'état du jeu et ses règles, sans rien dessiner (scripts/jeu/jeu.gd la montre sur la bande).
##
## Boucle (AGENTS.md, Boucle) : les créatures travaillent seules à leur poste (mine, ferme, atelier, cuisine) et
## produisent des ressources ; la couveuse les consomme et fait éclore des œufs ; une créature sauvage passe de
## temps en temps, jeu ouvert seulement, et l'équipe tente de l'attraper seule (chance selon sa force) ; les
## niveaux se gagnent en travaillant, et un niveau fixé fait évoluer au stade 2.
## Les captures et naissances sont immédiates. Jeu relaie les victoires et éclosions en jeu ouvert à Steam.
## Le village et l'aventure partagent la même équipe, les stocks, les niveaux et la sauvegarde.
extends RefCounted

## origine : "depart", "eclosion", "reproduction", "combinaison", "capture", "boss" ou "rare".
signal creature_ajoutee(creature: Dictionary, origine: String)
## Une fois par boss vaincu, même en rejeu. La capture est alors vide. Jamais pendant le rattrapage.
signal victoire_boss(espece: String, id_rencontre: int, capture: Dictionary)
## Une émission par attaque jouée, y compris au milieu d'une rencontre, jamais pendant un aperçu.
signal speciale_declenchee(attaque: Dictionary)
## Un coup d'aventure vient d'être porté, avant ses gains : le Mon qui l'a donné, sa spéciale, dégâts et riposte.
signal coup_porte(coup: Dictionary)
## Butin d'une victoire en aventure, lié au compte (jamais ProprieteSteam) : Essence de biome et/ou pièce.
## {carte, biome, type, essence, essences (créditées), piece (id, 0 si aucune), recette, qualite}.
signal butin_obtenu(details: Dictionary)
signal niveau_gagne(creature: Dictionary)
signal evolution(creature: Dictionary)
signal oeuf_commence(oeuf: Dictionary)
## Une sauvage arrive sur la bande ({espece, niveau}, plus {vigoureuse, potentiel} si elle porte ce trait) : celui qui la montre appelle tenter_capture quand
## l'équipe la rejoint. Sans personne pour la montrer (sans écran), elle passe sans être attrapée.
signal sauvage_apparue(sauvage: Dictionary)
signal sauvage_resolue(sauvage: Dictionary, capturee: bool)
## La répartition des créatures entre les postes a changé (arrivée, montée de niveau...).
signal postes_changes
signal propriete_changee(inventaire: ProprieteSteam)
## Le trop-plein a fait franchir un ou plusieurs rangs de Maîtrise du Village (rang atteint).
signal maitrise_montee(rang: int)
## Un ou plusieurs succès viennent d'être gagnés (scripts/jeu/succes.gd).
signal succes_gagnes

const JournalDuels := preload("res://scripts/croisement/journal_duels.gd")
const CHEMIN_ESPECES := "res://donnees/especes.json"
const CHEMIN_EQUILIBRAGE := "res://donnees/equilibrage.json"
## 3 : places d'équipe à débloquer (talent Renfort). Une sauvegarde plus ancienne garde ses trois places.
const VERSION_SAUVEGARDE := 3
## Douze caractères tiennent dans la ligne d'un Mon au Village, même en chinois.
const SURNOM_MAX := 12
const ProprieteSteam := preload("res://scripts/jeu/propriete_steam.gd")
const Aventure := preload("res://scripts/jeu/aventure.gd")
const Village := preload("res://scripts/jeu/village.gd")
const Atelier := preload("res://scripts/jeu/atelier.gd")
const Caracteristiques := preload("res://scripts/jeu/caracteristiques.gd")
const Competences := preload("res://scripts/jeu/competences.gd")
const Reproduction := preload("res://scripts/jeu/reproduction.gd")
const Combinateur := preload("res://scripts/jeu/combinateur.gd")
const Carburant := preload("res://scripts/jeu/carburant.gd")
const TalentsVillage := preload("res://scripts/jeu/talents_village.gd")
const Succes := preload("res://scripts/jeu/succes.gd")
const Onglets := preload("res://scripts/jeu/onglets.gd")
const CHEMIN_AVENTURE := "res://donnees/aventure.json"
## Pas comptable commun aux taux horaires, aux secondes et aux 15 images/s. Le lecteur JSON
## peut décaler le dernier bit d'un flottant. Une unité vaut 1/100 000 de point par heure pendant 1 s.
const PRECISION := float(Atelier.UNITES_PAR_SECONDE)

var aventure: Aventure
var competences := Competences.new(lire_json(Competences.CHEMIN))
var _regles_aventure: Dictionary
## Bonus de récolte avant le passage au cumul additif (donnees/recettes.json avant le rééquilibrage).
## Uniquement pour vérifier un ancien carnet, jamais pour équiper ou produire.
const BONUS_HISTORIQUES := {
	"panier": 0.6, "casque": 0.5, "gants": 1.1, "tablier": 1.15, "toque": 0.5, "arrosoir": 0.7,
	"plastron": 0.75, "cuirasse": 1.05, "bourgeon": 0.7, "champignon": 1.2, "grelot": 0.75,
	"foulard": 1.1, "collier": 0.4, "sacoche": 0.5, "hotte": 0.8, "ailes": 1.2, "bottes": 1.1,
	"sabots": 0.4, "patins": 0.8, "chaussons": 0.75}
var _bonus_historiques: Dictionary = {}
var village: Village
var atelier: Atelier
var aventuriers: Array[int] = []
var fraction_seconde := 0.0
var _hors_ligne := false
var _uid_eclosion_ouverte := 0

## donnees/equilibrage.json.
var reglages: Dictionary = {}
## Fiches de donnees/especes.json, par id.
var especes: Dictionary = {}
var ressources: Dictionary = {}
## Poste vide pour un aventurier ou une créature au repos. Le potentiel est indépendant du niveau.
var creatures: Array[Dictionary] = []
## Une case par place de couveuse (1, ou 2 une fois la 2e débloquée). {} = place vide ; sinon
## {espece, avancement, duree} en secondes « réelles » (jeu ouvert et surchauffe : plus vite).
var oeufs: Array[Dictionary] = [{}]
## La première place, telle que l'écrivaient les sauvegardes et l'interface d'avant la 2e couveuse.
var oeuf: Dictionary:
	get:
		return oeufs[0]
	set(valeur):
		oeufs[0] = valeur
## Festin, surchauffe, 2e couveuse et Maîtrise du Village (scripts/jeu/carburant.gd).
var carburant: Carburant
var _talents_village := TalentsVillage.new()
var reproduction := Reproduction.new()
var combinateur := Combinateur.new()
var en_duel: Callable
var duels := JournalDuels.new()
## Boss de la semaine entre amis (scripts/croisement/boss_semaine.gd) : frappé à chaque passage du croisement.
const BossSemaine := preload("res://scripts/croisement/boss_semaine.gd")
var boss_semaine := BossSemaine.new()
## Secondes de jeu ouvert avant la prochaine sauvage.
var prochain_sauvage: float = 0.0
var prochain_uid: int = 1
var hasard: RandomNumberGenerator = RandomNumberGenerator.new()
## Tirages du butin de biome, séparés des sauvages et de la fabrication pour ne pas décaler leurs suites.
var hasard_butin: RandomNumberGenerator = RandomNumberGenerator.new()
## Trait et potentiel des sauvages vigoureuses. Séparés aussi : ni leur espèce, ni leur niveau, ni leur heure n'en dépendent.
var hasard_vigueur: RandomNumberGenerator = RandomNumberGenerator.new()
## Vrai dès la première sauvage venue. Celle-là, au début du jeu, reste toujours ordinaire.
var sauvage_deja_venue := false
var succes := Succes.new()
## Onglets du panneau encore fermés ou jamais visités. Tout est ouvert tant que le jeu n'appelle pas debuter().
var onglets := Onglets.new()
## Les scénarios qui isolent la fabrication peuvent couper les tirages sur leur seule partie.
var butin_actif := true
var steam := ProprieteSteam.new()
var demonstration := false
var _trio_demo: Array[int] = []
var version_future := false
var conflit_sauvegarde := false
var _chemin_lu := ""
var _empreinte_lue := ""


func _init(p_reglages: Dictionary = {}, p_especes: Dictionary = {}) -> void:
	hasard.randomize()
	hasard_butin.randomize()
	hasard_vigueur.randomize()
	duels.ajoute.connect(relever_succes)
	propriete_changee.connect(relever_succes.unbind(1))
	_regles_aventure = lire_json(CHEMIN_AVENTURE)
	aventure = Aventure.new(_regles_aventure, 1, _attaques_gisement)
	reglages = p_reglages if not p_reglages.is_empty() else lire_json(CHEMIN_EQUILIBRAGE)
	var fiches: Dictionary = p_especes if not p_especes.is_empty() else lire_json(CHEMIN_ESPECES)
	for fiche: Variant in fiches.get("especes", []):
		if fiche is Dictionary:
			especes[str((fiche as Dictionary).get("id", ""))] = fiche
	village = Village.new(reglages, especes, aventure.boss_vaincus)
	carburant = Carburant.new(reglages.get("carburant", {}))
	atelier = Atelier.new(lire_json("res://donnees/recettes.json"))
	atelier.niveau = _niveau_atelier
	atelier.carte_debloquee = _niveau_debloque
	boss_semaine.configurer(lire_json(BossSemaine.CHEMIN_REGLAGES).get("boss_semaine"), _regles_aventure.get("niveaux"))


func _niveau_atelier() -> int:
	return village.niveaux.atelier


func _niveau_debloque() -> int:
	return aventure.niveau_debloque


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
	steam = ProprieteSteam.new()
	aventure.depuis_dict({})
	village.depuis_dict({})
	atelier.depuis_dict({})
	_bonus_historiques.clear()
	duels.entrees.clear()
	boss_semaine.depuis_dict(null)
	aventuriers.clear()
	fraction_seconde = 0.0
	creatures.clear()
	carburant.depuis_dict({})
	_talents_village.depuis_dict({})
	# La démo montre l'équipe complète qu'elle a toujours montrée.
	if demonstration:
		_talents_village.offrir_places()
	oeufs.assign([{}])
	reproduction.depuis_dict({}, especes)
	combinateur.depuis_dict({}, especes, _niveau_max())
	succes.depuis_dict([])
	onglets.depuis_dict({})
	sauvage_deja_venue = false
	prochain_uid = 1
	ressources = _ressources_vides()
	for nom: String in (depart.get("ressources", {}) as Dictionary):
		ressources[nom] = float(depart["ressources"][nom])
	for espece: Variant in depart.get("especes", []):
		ajouter_creature(str(espece), 1, 0, "depart")
	_equipe_initiale()
	prochain_sauvage = float(_regle("sauvages", "premier_passage_secondes", 90))


# --- Le temps qui passe ------------------------------------------------------------------------------------------

## Les stocks du village, puis les Essences de biome (liées au compte) dans la même caisse.
func _ressources_vides() -> Dictionary:
	var vides := {}
	for poste: Dictionary in postes():
		vides[str(poste["ressource"])] = 0.0
	for essence: String in aventure.essences():
		vides[essence] = 0.0
	return vides


static func _quantite(valeur: float) -> float:
	return roundf(valeur * PRECISION) / PRECISION


## Fait avancer la partie de `secondes`. `ouvert` : jeu ouvert (sauvages, rares, couveuse accélérée) ou hors ligne.
func avancer(secondes: float, ouvert: bool) -> Dictionary:
	var resultat := {"speciales": []}
	if secondes <= 0.0:
		return resultat
	if not ouvert:
		# La rencontre reste exactement en place. Pendant l'absence, tous rentrent au village.
		simuler_hors_ligne(secondes)
		return resultat
	_fabriquer_pendant(secondes)
	# Le village et les récompenses avancent dans le même ordre quel que soit le découpage des images.
	var total: float = _quantite(fraction_seconde + secondes)
	var pas: int = floori(total)
	fraction_seconde = _quantite(total - pas)
	for i: int in pas:
		var festin := festin_actif()
		_travailler_et_couver(1.0, true)
		_incuber(1.0)
		prochain_sauvage = _quantite(prochain_sauvage - 1.0)
		if prochain_sauvage <= 0.0:
			programmer_sauvage()
			if not especes.is_empty():
				sauvage_apparue.emit(_nouvelle_sauvage())
		# La victoire sauvegarde immédiatement, après toutes les horloges de cette seconde.
		_explorer(resultat.speciales, festin)
		relever_onglets()
	return resultat


func _equipe_en_route() -> Array[Dictionary]:
	var equipe: Array[Dictionary] = []
	for uid: int in aventuriers:
		var membre: Dictionary = trouver(uid)
		if not membre.is_empty() and membre.poste == "":
			equipe.append(membre)
	return equipe


## Les forces du prochain coup, pour l'annoncer (Aventure.prochains_tours).
func forces_en_route() -> Dictionary:
	return _forces_equipe(_equipe_en_route(), _priorites_du_tour())


func _explorer(speciales: Array, festin: bool) -> void:
	var equipe := _equipe_en_route()
	if equipe.is_empty():
		return
	# Un record joué pendant le Festin reste crédible même une fois le Festin éteint (Carnet).
	if festin:
		carburant.festin_niveau = maxi(carburant.festin_niveau, _niveau_cuisine())
	var forces := _forces_equipe(equipe, _priorites_du_tour(), festin)
	var seconde := aventure.avancer(forces[aventure.aptitude()], forces)
	# fix-ok: Jeu._process ne lit pas le retour d'avancer. La bande reçoit aussi les coups simultanés.
	for attaque: Dictionary in seconde.speciales:
		speciales.append(attaque)
		speciale_declenchee.emit(attaque)
	if not seconde.coup.is_empty():
		coup_porte.emit(seconde.coup)
	var gain: Dictionary = seconde.gain
	if gain.is_empty() or gain.defaite:
		return
	var ressource := ressource_du_poste(gain.poste)
	ressources[ressource] = _appliquer_gain(gain, ressources[ressource], ressource)
	for membre: Dictionary in equipe:
		gagner_xp(membre, _xp_aventure(membre, gain.xp, festin))
	var capture := {}
	if gain.type == "boss":
		if gain.ascension == 1:
			aventure.carnet.enregistrer(gain)
		else:
			# Tampons et records restent ceux du palier 1.
			gain.nouveaux_tampons = []
		if gain.capture:
			aventure.boss_vaincus[gain.espece] = prochain_uid
			capture = ajouter_creature(gain.espece, 1, 0, "boss")
	_butin_de_biome(gain)
	if gain.type == "boss":
		relever_succes()
		# Jeu sauvegarde dès ce signal. Le tirage et son état doivent déjà être acquis.
		victoire_boss.emit(gain.espece, gain.id_rencontre, capture)


## Essences et pièce directe : liées au compte, jamais dans l'inventaire Steam.
func _butin_de_biome(gain: Dictionary) -> void:
	if not butin_actif:
		return
	var tirage := aventure.tirer_butin(gain, hasard_butin)
	if tirage.is_empty():
		return
	var details := tirage.duplicate()
	details.essences = 0
	details.piece = 0
	details.recette = ""
	if int(tirage.essences) > 0:
		details.essences = int(crediter(tirage.essence, float(tirage.essences)))
	if int(tirage.qualite) >= 0:
		var modeles: Array[String] = []
		for nom: String in atelier.recettes:
			if atelier.palier(nom) == int(tirage.palier) and atelier.recette_debloquee(nom):
				modeles.append(nom)
		if not modeles.is_empty():
			details.recette = modeles[hasard_butin.randi_range(0, modeles.size() - 1)]
			details.piece = atelier.ajouter_piece(details.recette, int(tirage.qualite))
	if details.piece == 0:
		details.qualite = -1
	if details.piece != 0:
		relever_succes()
	if details.essences > 0 or details.piece != 0:
		butin_obtenu.emit(details)


## Rattrape le temps passé jeu fermé, plafonné (equilibrage.json, temps.hors_ligne_max_heures) : travail,
## niveaux, couveuse au rythme réel. Ni sauvage ni rare. Rend le bilan (secondes comptées, gains, naissances).
func simuler_hors_ligne(secondes: float) -> Dictionary:
	var temps: Dictionary = reglages.get("temps", {})
	var duree: float = clampf(secondes, 0.0, float(temps.get("hors_ligne_max_heures", 8)) * 3600.0)
	var pas: float = maxf(1.0, float(temps.get("pas_hors_ligne_secondes", 60)))
	var avant: Dictionary = ressources.duplicate()
	var nombre_avant: int = creatures.size()
	var rang_avant := carburant.rang
	var verse_avant := carburant.verse
	if duree > 0.0:
		_rattraper(duree, pas)
		relever_succes()
	var gains: Dictionary = {}
	for nom: String in ressources:
		gains[nom] = float(ressources[nom]) - float(avant.get(nom, 0.0))
	# Le trop-plein n'est pas perdu : il est compté à part, versé à la Maîtrise.
	return {"secondes": duree, "gains": gains, "naissances": creatures.size() - nombre_avant,
		"maitrise": {"rang": carburant.rang, "rangs": carburant.rang - rang_avant,
			"verse": _quantite(carburant.verse - verse_avant)}}


## L'étape qui rend chaque onglet utile. Un œuf commencé pendant une absence se voit à la première seconde du retour.
func relever_onglets() -> void:
	if onglets.fermes.is_empty():
		return
	onglets.relever(aventure.boss_vaincus.size(), {
		"talents": "talents" in onglets.fermes and talent_village_payable(),
		"collection": sauvage_deja_venue,
		"expedition": aventure.dernier_gain.get("defaite", false),
		"ressources": oeufs.any(func(o: Dictionary) -> bool: return not o.is_empty()),
		"inventaire": not atelier.pieces.is_empty(),
	})


## La démo et une partie que ce jeu ne sait pas lire ne donnent rien.
func relever_succes() -> void:
	if not sans_droit_aux_succes() and succes.relever(self):
		succes_gagnes.emit()


func sans_droit_aux_succes() -> bool:
	return demonstration or version_future


func _gagner_succes(id: String) -> void:
	if not sans_droit_aux_succes() and succes.gagner(id):
		succes_gagnes.emit()


## Une commande livre ses pièces sans signal : le sac qui grandit suffit à le savoir.
func _fabriquer_pendant(secondes: float) -> void:
	var avant := atelier.pieces.size()
	atelier.avancer(secondes)
	if atelier.pieces.size() != avant:
		relever_succes()


func _rattraper(duree: float, pas: float) -> void:
	_hors_ligne = true
	atelier.avancer(duree)
	affecter()
	var maximum := _niveau_max()
	while duree > 0.0:
		var morceau: float = minf(pas, duree)
		# Le Festin et la Maîtrise peuvent changer d'un morceau à l'autre.
		var facteur := facteur_xp()
		# La production et les postes peuvent changer à chaque niveau.
		for c: Dictionary in creatures:
			if c.poste != "" and c.niveau < maximum:
				var xp_seconde := _xp_travail_par_seconde(c.niveau) * facteur
				var manque := _quantite(xp_pour_niveau(c.niveau) - c.xp)
				if manque > 0.0 and xp_seconde > 0.0:
					morceau = minf(morceau, manque / xp_seconde)
		# Dès la naissance à la nurserie, les parents peuvent retravailler.
		if not reproduction.oeuf.is_empty() and reproduction.oeuf.restant > 0.0:
			morceau = minf(morceau, reproduction.oeuf.restant)
		_travailler_et_couver(morceau, false)
		_incuber(morceau)
		duree -= morceau
	_hors_ligne = false
	affecter()


func programmer_sauvage() -> void:
	var regles: Dictionary = reglages.get("sauvages", {})
	prochain_sauvage = _quantite(hasard.randf_range(float(regles.get("intervalle_min_minutes", 20)),
		float(regles.get("intervalle_max_minutes", 40))) * 60.0)


# --- Travail, niveaux, évolution --------------------------------------------------------------------------------

## Plafond de stock évolutif d'une ressource selon le niveau de son bâtiment (9 999 niv 1 → 40 000 niv 10).
func plafond_ressource(ressource: String) -> float:
	var poste := village.poste_de_ressource(ressource)
	return village.plafond_stock(poste) if poste != "" else float(reglages.get("plafond_stock", INF))


## Caisse commune au village, à l'aventure et aux duels. Un ancien excédent reste
## dépensable. Les animations annoncent uniquement ce qui entre dans le stock.
func crediter(ressource: String, quantite: float) -> float:
	var avant: float = ressources.get(ressource, 0.0)
	var credit := _credit(avant, quantite, ressource)
	ressources[ressource] = credit.apres
	_verser_maitrise(credit.maitrise)
	return _quantite(credit.apres - avant)


func _apres_credit(avant: float, quantite: float, ressource: String = "") -> float:
	var plafond: float = plafond_ressource(ressource) if ressource != "" else float(reglages.get("plafond_stock", INF))
	return minf(maxf(avant, plafond), _quantite(avant + quantite))


## Trop-plein allumé : sur une ressource du village, ce qui dépasserait le seuil (80 % du plafond) part à la
## Maîtrise au lieu d'être perdu au plafond. Un ancien stock au-dessus du seuil reste dépensable.
## Rend {apres, maitrise}, sans rien changer : la projection d'aventure s'en sert aussi.
func _credit(avant: float, quantite: float, ressource: String) -> Dictionary:
	if quantite > 0.0 and carburant.trop_plein() and village.poste_de_ressource(ressource) != "":
		var seuil := _quantite(plafond_ressource(ressource) * carburant.seuil())
		var cible := _quantite(avant + quantite)
		if cible > seuil:
			var garde := maxf(avant, seuil)
			return {"apres": garde, "maitrise": _quantite(cible - garde)}
	return {"apres": _apres_credit(avant, quantite, ressource), "maitrise": 0.0}


func _verser_maitrise(points: float) -> void:
	if points > 0.0 and carburant.verser(points) > 0:
		maitrise_montee.emit(carburant.rang)


## `verser` faux : projection, la jauge de Maîtrise ne bouge pas (gain.maitrise dit ce qu'elle recevrait).
func _appliquer_gain(gain: Dictionary, avant: float, ressource: String = "", verser: bool = true) -> float:
	var cible := ressource if ressource != "" else ressource_du_poste(str(gain.get("poste", "")))
	var credit := _credit(avant, gain.obtenu, cible)
	var apres: float = credit.apres
	gain.credite = _quantite(apres - avant)
	gain.maitrise = credit.maitrise
	if verser:
		_verser_maitrise(credit.maitrise)
	# Il peut manquer 0,25 pour remplir le stock et 1 au compteur entier.
	gain.quantite = int(apres) - int(avant)
	return apres


func _xp_travail_par_seconde(niveau: int) -> float:
	var travail: Dictionary = reglages.get("travail", {})
	var taux := float(travail.get("xp_par_heure", 30.0))
	# fix-ok: en jeu ouvert le palier du niveau 9 abaissait le poste à 9 XP/h face à 104,3 en aventure.
	if _hors_ligne:
		var paliers: Dictionary = travail.get("xp_par_heure_hors_ligne", {})
		taux = float(paliers.get(str(niveau), taux))
	return taux / 3600.0


# --- Carburant automatique et Maîtrise ---------------------------------------------------------------------

## Le Festin paie une seconde entière avant la production de la Cuisine.
func festin_actif() -> bool:
	return carburant.festin and float(ressources.get("plats", 0.0)) >= _cout_festin(1.0)


func _cout_festin(secondes: float) -> float:
	return _quantite(carburant.plats_par_heure(_niveau_cuisine()) * secondes / 3600.0)


func _niveau_cuisine() -> int:
	return int(village.niveaux.get("cuisine", 1))


## Le travail et son rattrapage partagent le même taux. L'aventure a sa propre spécialité.
func facteur_xp(actif: bool = festin_actif(), en_aventure: bool = false) -> float:
	var festin := 1.0 + carburant.bonus_xp_festin(_niveau_cuisine(), village.niveau_max()) if actif else 1.0
	return festin * carburant.facteur_maitrise() * _talents_village.facteur("xp_aventure" if en_aventure else "xp_travail")


## Dégâts et récolte en aventure pendant le Festin.
func facteur_festin_aventure(actif: bool = festin_actif()) -> float:
	return 1.0 + carburant.bonus_aventure_festin(_niveau_cuisine(), village.niveau_max()) if actif else 1.0


## Le plus fort Festin qui a nourri une aventure : borne des records. Sans Festin joué, les bornes restent serrées.
func _facteur_festin_max() -> float:
	if carburant.festin_niveau <= 0:
		return 1.0
	return 1.0 + carburant.bonus_aventure_festin(carburant.festin_niveau, village.niveau_max())


func activer_festin(actif: bool) -> void:
	carburant.festin = actif


func activer_maitrise_auto(actif: bool) -> void:
	carburant.maitrise_auto = actif


func activer_tout_seul(actif: bool) -> void:
	carburant.tout_seul = actif


func choisir_surchauffe(niveau: int) -> bool:
	return carburant.choisir_surchauffe(niveau)


func places_couveuse() -> int:
	return carburant.places_couveuse()


func cout_couveuse_2() -> Dictionary:
	return {} if carburant.couveuse_2 else carburant.cout_couveuse_2()


func peut_debloquer_couveuse_2() -> bool:
	var cout := cout_couveuse_2()
	return not cout.is_empty() and peut_payer(cout)


## Une fois pour toutes : deux œufs couvent alors en même temps.
func debloquer_couveuse_2() -> bool:
	if not peut_debloquer_couveuse_2() or not payer(cout_couveuse_2()):
		return false
	carburant.couveuse_2 = true
	_ajuster_couveuses()
	return true


func _ajuster_couveuses() -> void:
	while oeufs.size() < places_couveuse():
		oeufs.append({})
	if oeufs.size() > places_couveuse():
		oeufs.resize(places_couveuse())


static func _oeufs_en_cours(places: Array[Dictionary]) -> int:
	var nombre := 0
	for o: Dictionary in places:
		if not o.is_empty() and o.avancement < o.duree:
			nombre += 1
	return nombre


## Ce que les brûleurs allumés consomment en ce moment, par ressource et par heure.
func consommation_par_heure() -> Dictionary:
	var conso := {}
	if festin_actif():
		conso.plats = carburant.plats_par_heure(_niveau_cuisine())
	var chauffe := _pas_surchauffe(1.0, _vitesse_couveuse(true))
	if not chauffe.is_empty():
		var debit := _cout_surchauffe(3600.0, chauffe.nombre)
		for nom: String in debit:
			conso[nom] = float(conso.get(nom, 0.0)) + debit[nom]
	return conso


## Devis sans paiement, commun à tous les œufs jusqu'à la première éclosion.
## Le dernier pas peut coûter moins qu'une seconde entière.
func _pas_surchauffe(secondes: float, vitesse: float, places: Array[Dictionary] = oeufs,
		stocks: Dictionary = ressources) -> Dictionary:
	if carburant.surchauffe <= 1 or vitesse <= 0.0:
		return {}
	var nombre := _oeufs_en_cours(places)
	if nombre == 0:
		return {}
	var acceleree := vitesse * carburant.vitesse_surchauffe()
	if acceleree <= vitesse:
		return {}
	var duree := minf(secondes, _prochaine_eclosion(acceleree, places))
	var cout := _cout_surchauffe(duree, nombre)
	if not _payable(cout, stocks):
		return {}
	return {"nombre": nombre, "vitesse": acceleree, "secondes": duree, "cout": cout}


## Coût de la surchauffe de `nombre` œufs pendant `secondes`, {} au niveau 1.
func _cout_surchauffe(secondes: float, nombre: int) -> Dictionary:
	var cout := {}
	var par_heure := carburant.cout_surchauffe_par_heure()
	for nom: String in par_heure:
		cout[nom] = _quantite(float(par_heure[nom]) * nombre * secondes / 3600.0)
	return cout


func _travailler(secondes: float, festin: bool) -> void:
	if secondes <= 0.0:
		return
	var duree_xp := secondes * facteur_xp(festin)
	var reorganiser := false
	var lieux := {}
	for creature: Dictionary in creatures:
		var poste: String = creature["poste"]
		if poste == "":
			continue
		if not lieux.has(poste):
			lieux[poste] = _lieu(poste)
		var lieu: Dictionary = lieux[poste]
		crediter(lieu.ressource, _production(creature, poste, lieu) * secondes)
		var xp := _xp_travail_par_seconde(creature.niveau) * duree_xp
		if _ajouter_xp(creature, xp, true):
			reorganiser = true
	# Tous ont travaillé le même intervalle sur leur poste de départ.
	if reorganiser:
		affecter()


func stats(creature: Dictionary) -> Dictionary:
	var valeurs := Caracteristiques.stats(creature, metier(creature), reglages.get("travail", {}), _bonus_metier(creature))
	for cle: String in valeurs:
		valeurs[cle] *= atelier.facteur(creature, cle)
	return valeurs


## Une seule aptitude : chaque seconde, chaque Mon au travail relit celle de son poste.
func _stat(creature: Dictionary, cle: String) -> float:
	return Caracteristiques.stat(creature, cle, metier(creature), reglages.get("travail", {}), _bonus_metier(creature)) \
		* atelier.facteur(creature, cle)


func _bonus_metier(creature: Dictionary) -> float:
	return float(aventure.specialites.get(creature.espece, 0.0)) if creature.boss else 0.0


## Le panier ne s'applique qu'aux récoltes du parcours. Les outils de métier, eux,
## renforcent l'aptitude correspondante au village comme en aventure.
func forces_aventure(creature: Dictionary, priorite: String = creature.priorite) -> Dictionary:
	return _forces_avec_bonus(creature, priorite, competences.bonus(creature))


## `festin` : facteur du Festin sur les dégâts et la récolte (par défaut, celui qui brûle en ce moment).
func _forces_avec_bonus(creature: Dictionary, priorite: String, bonus: Dictionary, festin: float = NAN) -> Dictionary:
	if is_nan(festin):
		festin = facteur_festin_aventure()
	var valeurs := stats(creature)
	valeurs.combat *= (1.0 + bonus.force / 100.0) * festin
	var facteur: float = atelier.facteur(creature, Aventure.RECOLTE) * (1.0 + bonus.recolte / 100.0) * festin
	valeurs.combat *= aventure.part_du_role(priorite, Aventure.COMBAT)
	facteur *= aventure.part_du_role(priorite, Aventure.RECOLTE)
	for cle: String in valeurs:
		if cle != Aventure.COMBAT:
			valeurs[cle] *= facteur
	return valeurs


func _forces_equipe(membres: Array[Dictionary], priorites: Dictionary = {}, festin: bool = festin_actif()) -> Dictionary:
	var forces := {"attaques": [], "riposte": 0, "effectif": membres.size(), "recolteurs": 0,
		"membres": membres.map(func(m: Dictionary) -> int: return m.uid)}
	var tous_evolues := true
	var facteur := facteur_festin_aventure(festin)
	for membre: Dictionary in membres:
		var bonus := competences.bonus(membre)
		if membre.stade < 2:
			tous_evolues = false
		forces.attaques.append_array(bonus.attaques)
		forces.riposte += bonus.riposte
		var priorite: String = priorites.get(membre.uid, membre.priorite)
		if priorite == Aventure.RECOLTE:
			forces.recolteurs += 1
		var valeurs := _forces_avec_bonus(membre, priorite, bonus, facteur)
		for cle: String in valeurs:
			forces[cle] = float(forces.get(cle, 0.0)) + float(valeurs[cle])
	# Les prévisions jouent sur une aventure neuve. Transmettre les acquis de
	# la vraie équipe pour les y appliquer aussi, sans changer ses priorités.
	if forces.recolteurs > 1:
		if aventure.boss_vaincus.size() == aventure.niveaux.size():
			forces.appui = aventure.priorites.appui_apres_campagne
		elif tous_evolues:
			forces.appui = aventure.priorites.appui_normal
	return forces


## Un Mon peut avoir changé de priorité, de pièce et de rangs depuis son record.
## Forces sans pièce : _attaques_gisement ajoute ensuite les pièces fabriquées.
func _forces_max_recolte(mon: Dictionary) -> Dictionary:
	var porteur := mon.duplicate()
	porteur.equipements = Atelier.TENUE_VIDE
	if not porteur.has("potentiel"):
		porteur.boss = true
		porteur.potentiel = Caracteristiques.shiny(mon.espece, mon.variante, metier(mon), reglages.rares.garanties)
	var passif := 0
	for fiche: Dictionary in competences.arbre(mon.espece):
		var rang := mini(competences.points(mon), int(fiche.rangs))
		if fiche.effet == "recolte" and rang > 0:
			passif = int(fiche.valeurs[rang - 1])
	# Un record a pu être joué pendant le Festin : la borne le compte, même s'il est éteint depuis.
	return _forces_avec_bonus(porteur, Aventure.RECOLTE, {"force": 0, "recolte": passif}, _facteur_festin_max())


## Figer une seule fois les pièces qui existaient avant la réduction des bonus.
## Leurs qualités et affûtages restent vérifiables même après une vente ou une fusion.
func _relire_bonus_historiques(donnees: Dictionary) -> void:
	_bonus_historiques.clear()
	var archive: Variant = donnees.get("bonus_historiques")
	if not donnees.has("bonus_historiques") and donnees.has("atelier"):
		var catalogue := lire_json("res://donnees/recettes.json")
		for nom: String in BONUS_HISTORIQUES:
			catalogue.recettes[nom].bonus = BONUS_HISTORIQUES[nom]
		var ancien := Atelier.new(catalogue)
		ancien.depuis_dict(donnees.atelier)
		archive = {}
		for nom: String in BONUS_HISTORIQUES:
			archive[nom] = ancien.meilleurs_bonus(nom)
	if not archive is Dictionary:
		return
	for nom: String in BONUS_HISTORIQUES:
		if not archive.get(nom) is Array:
			continue
		var nombre := atelier.meilleurs_rangs(nom).size()
		var plafond := roundf(100.0 * float(BONUS_HISTORIQUES[nom]) * 3.0 * 1.75) / 100.0
		for valeur: Variant in archive[nom].slice(0, nombre):
			if (valeur is float or valeur is int) and is_finite(valeur) and valeur > 0 and valeur <= plafond:
				_bonus_historiques.get_or_add(nom, []).append(float(valeur))


## Un facteur par membre du trio. Pour chaque emplacement, la meilleure
## pièce va au plus fort, la suivante au deuxième, etc. Les gants et le
## panier se disputent la main, le casque multiplie l'effet du panier.
func _bonus_des_pieces(poste: String, historique := false) -> Array[float]:
	var par_place := {}
	var recolte := {}
	var metier := {}
	for nom: String in atelier.recettes:
		var recette: Dictionary = atelier.recettes[nom]
		if recette.effet == poste or (poste != Aventure.COMBAT and recette.effet == Aventure.RECOLTE):
			# Qualité et affûtage : un record joué avec une pièce affûtée reste crédible.
			var disponibles: Array = _bonus_historiques.get(nom, []) if historique else atelier.meilleurs_bonus(nom)
			for bonus: float in disponibles:
				par_place.get_or_add(recette.emplacement, []).append(bonus)
				if not historique:
					var effet := recolte if recette.effet == Aventure.RECOLTE else metier
					effet.get_or_add(recette.emplacement, []).append(bonus)
	var facteurs: Array[float] = []
	facteurs.resize(Aventure.MAX_AVENTURIERS)
	facteurs.fill(1.0)
	for liste: Array in par_place.values():
		_cumuler_meilleurs(facteurs, liste, historique)
	if historique:
		return facteurs
	# (1 + récolte) × (1 + métier) : après les bonus simples, borner les produits
	# entre emplacements distincts. Une seule combinaison par paire et par porteur.
	var paires := {}
	for liste: Array in metier.values():
		liste.sort()
	for place: String in recolte:
		var a: Array = recolte[place]
		a.sort()
		for autre: String in metier:
			if place == autre:
				continue
			var b: Array = metier[autre]
			var cle := [place, autre] if place < autre else [autre, place]
			var produits: Array = paires.get_or_add(cle, [])
			for i: int in mini(a.size(), b.size()):
				produits.append(a[-1 - i] * b[-1 - i])
	for produits: Array in paires.values():
		_cumuler_meilleurs(facteurs, produits, false)
	return facteurs


static func _cumuler_meilleurs(facteurs: Array[float], valeurs: Array, historique: bool) -> void:
	valeurs.sort()
	for i: int in mini(valeurs.size(), facteurs.size()):
		var bonus: float = valeurs[-1 - i]
		facteurs[i] += bonus * facteurs[i] if historique else bonus


## Une vente confirmée laisse un numéro vacant. Seules les variantes des
## boss déjà battus sur un compte ont pu jouer avant de quitter le suivi.
func _anciens_porteurs(victoires: Dictionary) -> Array[Dictionary]:
	var possibles := {}
	for liste: Array in victoires.values():
		for espece: String in liste:
			possibles[espece] = true
	var porteurs: Array[Dictionary] = []
	for espece: String in possibles:
		for variante: int in range(1, reglages.rares.garanties.size() + 1):
			porteurs.append({"espece": espece, "variante": variante, "niveau": _niveau_max(), "stade": 2})
	return porteurs


## Seuls les auteurs possibles à l'époque comptent pour les anciens records.
## Les apparences achetées aujourd'hui ne peuvent jamais en relever les bornes.
func _attaques_gisement() -> Dictionary:
	var attaques: Array[Dictionary] = []
	var stade := 2
	var candidats := creatures.duplicate()
	candidats.append_array(steam.anciens)
	var vendus := mini(Aventure.MAX_AVENTURIERS, prochain_uid - 1 - candidats.size() - combinateur.nombre())
	candidats.append_array(combinateur.anciens())
	if vendus > 0:
		candidats.append_array(_anciens_porteurs(steam.victoires))
	# Même stock pour tous les candidats, sans les commandes en cours.
	var facteurs := {}
	for poste: String in Caracteristiques.APTITUDES:
		facteurs[poste] = _bonus_des_pieces(poste)
		if not _bonus_historiques.is_empty():
			var anciens := _bonus_des_pieces(poste, true)
			for i: int in anciens.size():
				facteurs[poste][i] = maxf(facteurs[poste][i], anciens[i])
	var libre := {"valeur": 0}
	var avec_attaque := {}
	var profils := {"libre": libre}
	var vendue := {}
	# Par poste, les trois meilleures forces sans pièce : un trio compte trois Mons distincts.
	var nues_max := {}
	var nues_vendues := {}
	for mon: Dictionary in candidats:
		var nues := _forces_max_recolte(mon)
		for poste: String in nues:
			if mon.has("uid"):
				nues_max.get_or_add(poste, []).append(nues[poste])
			else:
				nues_vendues[poste] = maxf(nues_vendues.get(poste, 0.0), nues[poste])
		var attaque := competences.gisement_possible(mon)
		# Avec un coup sur chaque filon, seuls les auteurs d'une attaque
		# de période deux doivent occuper la même place sur les deux coups.
		var profil := {}
		if not attaque.is_empty() and attaque.periode == 2:
			profil = profils.get(mon.espece, {"valeur": 0})
			profil.valeur = maxi(profil.valeur, attaque.valeur)
			profils[mon.espece] = profil
		for poste: String in nues:
			libre[poste] = maxf(libre.get(poste, 0.0), nues[poste])
			if not attaque.is_empty():
				avec_attaque[poste] = maxf(avec_attaque.get(poste, 0.0), nues[poste])
			if not profil.is_empty():
				profil[poste] = maxf(profil.get(poste, 0.0), nues[poste])
		if not attaque.is_empty():
			stade = mini(stade, attaque.stade)
			if mon.has("uid"):
				attaques.append(attaque)
			elif vendue.is_empty() or attaque.periode < vendue.periode \
					or (attaque.periode == vendue.periode and attaque.valeur > vendue.valeur):
				vendue = attaque
	# Les variantes possibles sont des alternatives, pas des participants supplémentaires.
	for poste: String in nues_vendues:
		for i: int in vendus:
			nues_max.get_or_add(poste, []).append(nues_vendues[poste])
	if not vendue.is_empty():
		for i: int in vendus:
			attaques.append(vendue)
	# À cadence identique, la quatrième valeur ne peut améliorer aucun trio.
	# Limiter le calcul par carte, même avec des centaines de doublons.
	attaques.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.valeur > b.valeur)
	var effectifs := {}
	var meilleures: Array[Dictionary] = []
	for attaque: Dictionary in attaques:
		var nombre: int = effectifs.get(attaque.periode, 0)
		if nombre < Aventure.MAX_AVENTURIERS:
			effectifs[attaque.periode] = nombre + 1
			meilleures.append(attaque)
	# fix-ok: en prêtant la force du niveau 1 à une attaque du stade 2, le carnet
	# acceptait 156 sur la Mine. Reprendre les stats au déblocage, sans aucun bonus.
	var debut := {"niveau": _niveau_evolution() if stade == 2 else 2, "stade": stade, "potentiel": {}}
	for cle: String in Caracteristiques.APTITUDES:
		debut.potentiel[cle] = 0
	var base := Caracteristiques.stats(debut, "", reglages.get("travail", {}), 0.0)
	var minimum := maxi(1, floori(base.mine * aventure.priorites.recolte_combattant))
	# Une même pièce ne peut contribuer qu'à l'une des trois tenues.
	var trio_max := {}
	for poste: String in nues_max:
		trio_max[poste] = Aventure.force_equipee(nues_max[poste], facteurs[poste])
	return {"attaques": meilleures, "minimum": minimum, "forces_nues": libre, "trio_max": trio_max, "facteurs": facteurs,
		"avec_attaque": avec_attaque, "profils": profils.values()}


func _xp_aventure(membre: Dictionary, xp: float, festin: bool = festin_actif()) -> float:
	return xp * (1.0 + competences.bonus(membre).xp / 100.0) * facteur_xp(festin, true)


func duree_parcours(equipe: Array = aventuriers) -> int:
	return prevoir_aventure(equipe).get("duree", -1)


## En progression libre, l'équipe que le jeu a formée seul (départ, Tout auto, places de Renfort remplies) peut
## jouer le défi de récolte une fois le chrono acquis. Ni équipement ni préférences ne changent.
func _priorites_du_tour() -> Dictionary:
	if aventure.ascension != 1 or aventure.carte_ciblee != 0 or aventure.boss_vaincus.size() != aventure.niveaux.size() \
			or aventure.carnet.carte(aventure.niveau).objectif != Aventure.RECOLTE:
		return {}
	# La démo choisit trois aventuriers parmi sept Mons. Comme en partie, un autre Mon, même
	# de la même espèce, est un choix du joueur à respecter.
	if aventuriers != (_trio_demo if demonstration else _equipe_automatique()):
		return {}
	var choix := {}
	for uid: int in aventuriers:
		var membre := trouver(uid)
		if membre.is_empty() or membre.priorite != _priorite(membre.espece):
			return {}
		choix[uid] = Aventure.RECOLTE
	return choix


## Estimation de la carte en cours, y compris les priorités du retour automatique.
func prevoir_aventure(equipe: Array = aventuriers, priorites: Dictionary = {}) -> Dictionary:
	if equipe == aventuriers and priorites.is_empty():
		priorites = _priorites_du_tour()
	var projet := _preparer_equipe(equipe, priorites)
	if projet.refus == "":
		projet.merge(_parcours(aventure.niveau, projet, priorites, aventure.ascension))
	return projet


## Comparaison de tours entiers, pas du reliquat d'une rencontre interrompue.
## Les revenus/h des résidents (constants) prennent de la place dans le stock,
## mais seuls les crédits du trio comptent par minute. Aucune dépense anticipée.
func prevoir_cartes(equipe: Array = aventuriers, priorites: Dictionary = {}, palier := 1) -> Dictionary:
	var projet := _preparer_equipe(equipe, priorites)
	if projet.refus != "":
		return projet
	var cartes := {}
	for numero: int in range(1, aventure.niveaux.size() + 1):
		cartes[numero] = _parcours(numero, projet, priorites, palier)
	projet.cartes = cartes
	projet.ascension = palier
	projet.besoins = _besoins(cartes)
	projet.hypotheses = {"tour_complet": true, "xp": true, "repos": true,
		"plafond_stock": reglages.get("plafond_stock", INF), "revenus_constants": true,
		"gains_du_trio_seul": true, "depenses": false, "festin": festin_actif(),
		"surchauffe": 1 if _pas_surchauffe(1.0, _vitesse_couveuse(true)).is_empty() else carburant.surchauffe,
		"trop_plein": carburant.trop_plein(), "maitrise_rang": carburant.rang}
	return projet


func _preparer_equipe(equipe: Array, priorites: Dictionary) -> Dictionary:
	var choix := _disponibles(equipe)
	if choix.is_empty() or choix.size() != equipe.size():
		return {"refus": "equipe"}
	for uid: Variant in priorites:
		if not choix.has(uid) or priorites[uid] not in [Aventure.COMBAT, Aventure.RECOLTE]:
			return {"refus": "priorite"}
	return _projection(choix, priorites)


func _projection(equipe: Array[int], priorites: Dictionary, uid: int = 0, role: String = "") -> Dictionary:
	var repartition := village.repartir(creatures, reproduction.absents(equipe), uid, role)
	if not reproduction.oeuf.is_empty() and not _a_un_travailleur(repartition):
		return {"refus": "travail"}
	var membres: Array[Dictionary] = []
	for id: int in equipe:
		membres.append(trouver(id))
	var forces := _forces_equipe(membres, priorites)
	var bruts := revenus(repartition)
	return {"refus": "", "equipe": equipe, "poste": repartition.get(uid, ""),
		"forces": forces, "revenus": revenus_nets(bruts), "revenus_bruts": bruts}


## Une seconde du village à revenus constants. Seuls les œufs déjà présents couvent :
## chaque éclosion libère sa place sans achat, tirage ni nouveau travailleur.
func _prevoir_production(stocks: Dictionary, production: Dictionary, places: Array[Dictionary], vitesse: float) -> void:
	var reste := 1.0
	while reste > 0.0:
		var pas := reste
		var allure := vitesse
		if not places.is_empty():
			var chauffe := _pas_surchauffe(reste, vitesse, places, stocks)
			if not chauffe.is_empty():
				pas = chauffe.secondes
				allure = chauffe.vitesse
				for nom: String in chauffe.cout:
					stocks[nom] = _quantite(stocks[nom] - chauffe.cout[nom])
			elif vitesse > 0.0:
				pas = minf(reste, _prochaine_eclosion(vitesse, places))
		for nom: String in production:
			stocks[nom] = _credit(stocks[nom], production[nom] * pas, nom).apres
		for i: int in range(places.size() - 1, -1, -1):
			if _avancer_oeuf(places[i], pas, allure):
				places.remove_at(i)
		reste -= pas


## Joue les vraies rencontres sans signaux, tirages, captures ni changements sur les Mons.
## En défaite : les prises acquises restent visibles, le temps va jusqu'au repli inclus.
func _parcours(numero: int, projet: Dictionary, priorites: Dictionary, palier: int) -> Dictionary:
	var essai: Aventure = Aventure.essai(_regles_aventure, numero, palier, aventure.secondes_par_coup)
	var membres: Array[Dictionary] = []
	for uid: int in projet.equipe:
		membres.append(trouver(uid).duplicate())
	var forces: Dictionary = projet.forces
	var fiche: Dictionary = aventure.paliers.cartes(palier)[numero - 1]
	var richesse: Dictionary = fiche.get("richesse", {}).duplicate()
	var dominante: String = fiche.postes[0]
	for poste: String in fiche.postes:
		if richesse.get(poste, 1.0) > richesse.get(dominante, 1.0):
			dominante = poste
	var brut := {}
	var credite := {}
	var par_minute := {}
	# Ce que le trop-plein verserait à la Maîtrise pendant ce tour, sans rien verser.
	var maitrise := 0.0
	# Toute la caisse, Essences comprises : la projection ne tire aucun butin, elles y restent à 0.
	for nom: String in ressources:
		brut[nom] = 0
		credite[nom] = 0.0
	var gains: Array[Dictionary] = []
	var duree := 0
	var vie_min := essai.vie_max
	# Chaque carte part du même village et fait évoluer ses propres stocks et œufs.
	var stocks := ressources.duplicate()
	var places: Array[Dictionary] = []
	for o: Dictionary in oeufs:
		if not o.is_empty() and o.avancement < o.duree:
			places.append(o.duplicate())
	var vitesse := _vitesse_couveuse(true)
	var production := {}
	for poste: Dictionary in postes():
		if projet.revenus_bruts[poste.id] > 0.0:
			production[poste.ressource] = _quantite(projet.revenus_bruts[poste.id] / 3600.0)
	var festin := festin_actif()
	var prix := _cout_festin(1.0)
	while essai.repos == 0:
		var nourri: bool = carburant.festin and stocks.get("plats", 0.0) >= prix
		if nourri != festin:
			festin = nourri
			forces = _forces_equipe(membres, priorites, festin)
		if nourri:
			stocks.plats = _quantite(stocks.plats - prix)
		_prevoir_production(stocks, production, places, vitesse)
		var gain: Dictionary = essai.avancer(forces[essai.aptitude()], forces).gain
		duree += 1
		if gain.is_empty():
			continue
		vie_min = mini(vie_min, gain.vie)
		var nom := ressource_du_poste(gain.poste)
		stocks[nom] = _appliquer_gain(gain, stocks[nom], nom, false)
		maitrise = _quantite(maitrise + gain.maitrise)
		brut[nom] += gain.obtenu
		credite[nom] = _quantite(credite[nom] + gain.credite)
		gains.append({"type": gain.type, "poste": gain.poste, "ressource": nom, "obtenu": gain.obtenu,
			"credite": gain.credite, "quantite": gain.quantite, "seconde": duree, "defaite": gain.defaite})
		if essai.repos == 0:
			var monte := false
			for membre: Dictionary in membres:
				if _ajouter_xp(membre, _xp_aventure(membre, gain.xp, festin), false):
					monte = true
			if monte:
				forces = _forces_equipe(membres, priorites, festin)
	var cycle := duree + essai.repos
	for nom: String in credite:
		par_minute[nom] = credite[nom] * 60.0 / cycle
	var defaite: bool = essai.dernier_gain.defaite
	# Le chrono prédit est celui du carnet. Le cycle, les stocks et les débits
	# restent calculés avec le temps réellement écoulé au village.
	return {"numero": numero, "ascension": palier, "nom": fiche.nom, "boss": fiche.boss, "accessible": numero <= aventure.cartes_ouvertes(palier),
		"richesse": richesse, "dominante": ressource_du_poste(dominante), "gains": gains,
		"brut": brut, "credite": credite, "par_minute": par_minute, "vie_min": vie_min, "maitrise": maitrise,
		"recolte_parcours": essai.dernier_gain.get("recolte_parcours", 0),
		"defaite": defaite, "etape_echec": essai.dernier_gain.etape if defaite else -1,
		"duree": -1 if defaite else essai.dernier_gain.temps_parcours, "repos": essai.repos, "cycle": cycle}


## Le coût commence par la ressource locale. Dès qu'elle suffit, guider vers
## le premier autre ingrédient manquant, même en l'absence d'aventuriers.
func besoin_amelioration(id: String) -> Dictionary:
	var offre := village.amelioration(id)
	if offre.is_empty():
		return {}
	var nom := ressource_du_poste(id)
	for res: String in offre.cout:
		if ressources[res] < offre.cout[res]:
			nom = res
			break
	var stock: float = ressources[nom]
	offre.merge({"ressource": nom, "stock": stock, "manque": _quantite(maxf(0.0, offre.cout[nom] - stock)),
		"niveau": village.niveaux[id], "places_actuelles": village.places(id), "bonus_actuel": village.bonus(id),
		"carte": 0, "par_minute": 0.0})
	return offre


func _besoins(cartes: Dictionary) -> Dictionary:
	var besoins := {}
	for poste: Dictionary in postes():
		var offre := besoin_amelioration(poste.id)
		if offre.is_empty():
			continue
		if offre.manque > 0.0:
			var nom: String = offre.ressource
			for carte: Dictionary in cartes.values():
				if carte.accessible and not carte.defaite and carte.par_minute[nom] > offre.par_minute:
					offre.carte = carte.numero
					offre.par_minute = carte.par_minute[nom]
		besoins[poste.id] = offre
	return besoins


## Production d'une créature à son poste (unités par seconde).
func production_par_seconde(creature: Dictionary) -> float:
	return _production(creature, creature.poste)


## Ce qu'un poste apporte à tous ceux qui y travaillent : relu une fois par pas, pas une fois par Mon.
func _lieu(poste: String) -> Dictionary:
	return {"ressource": ressource_du_poste(poste), "bonus": 1.0 + village.bonus(poste),
		"talents": _talents_village.facteur(poste)}


func _production(creature: Dictionary, poste: String, lieu: Dictionary = {}) -> float:
	if poste == "":
		return 0.0
	if lieu.is_empty():
		lieu = _lieu(poste)
	var travail: Dictionary = reglages.get("travail", {})
	var taux: float = float(travail.get("production_par_heure", 60.0)) / 3600.0
	taux *= _stat(creature, poste) / 10.0
	taux *= lieu.bonus * carburant.facteur_maitrise()
	taux *= lieu.talents
	if poste != metier(creature):
		taux *= float(travail.get("efficacite_hors_metier", 0.5))
	else:
		taux *= 1.0 + competences.passif(creature, "metier") / 100.0
	return _quantite(taux)


## `utiles` : ne calculer que ces postes-là, les autres restent à 0.
func revenus(repartition: Dictionary = {}, utiles: Dictionary = {}) -> Dictionary:
	var taux := {}
	for poste: Dictionary in postes():
		taux[poste.id] = 0.0
	for c: Dictionary in creatures:
		var id: String = repartition.get(c.uid, c.poste)
		if id != "" and (utiles.is_empty() or utiles.has(id)):
			taux[id] += _production(c, id) * 3600.0
	return taux


## Le solde affiché ne modifie ni la production de la simulation ni les stocks.
func revenus_nets(bruts: Dictionary) -> Dictionary:
	var nets := bruts.duplicate()
	var conso := consommation_par_heure()
	for poste: Dictionary in postes():
		nets[poste.id] -= float(conso.get(poste.ressource, 0.0))
	return nets


func _niveau_max() -> int:
	return maxi(1, int(_regle("niveaux", "niveau_max", 30)))


func _niveau_evolution() -> int:
	return int(_regle("niveaux", "niveau_evolution", 10))


## XP pour passer du niveau `niveau` au suivant.
func xp_pour_niveau(niveau: int) -> float:
	var regles: Dictionary = reglages.get("niveaux", {})
	var paliers: Array = regles.get("xp_avant_evolution", [])
	if niveau >= 1 and niveau < _niveau_evolution() and niveau <= paliers.size():
		return float(paliers[niveau - 1])
	return _quantite(float(regles.get("xp_base", 20.0)) * pow(float(regles.get("croissance", 1.25)), niveau - 1))


func gagner_xp(creature: Dictionary, xp: float) -> void:
	if not creature.has("objet_steam") and _ajouter_xp(creature, xp, true):
		affecter()


func _ajouter_xp(creature: Dictionary, xp: float, notifier: bool) -> bool:
	var niveau_max := _niveau_max()
	creature["xp"] = _quantite(float(creature["xp"]) + xp)
	var monte: bool = false
	while int(creature["niveau"]) < niveau_max and float(creature["xp"]) >= xp_pour_niveau(int(creature["niveau"])):
		creature["xp"] = _quantite(float(creature["xp"]) - xp_pour_niveau(int(creature["niveau"])))
		creature["niveau"] = int(creature["niveau"]) + 1
		monte = true
		var evolue := _verifier_evolution(creature)
		if notifier:
			niveau_gagne.emit(creature)
			if evolue:
				evolution.emit(creature)
			if evolue or creature.niveau == niveau_max:
				relever_succes()
	if int(creature["niveau"]) >= niveau_max:
		creature["xp"] = 0.0
	return monte


func _verifier_evolution(creature: Dictionary) -> bool:
	var evolue := int(creature.stade) == 1 and int(creature.niveau) >= _niveau_evolution()
	if evolue:
		creature["stade"] = 2
	if creature.get("auto_competences", true):
		competences.automatique(creature)
	return evolue


# --- Couveuse ------------------------------------------------------------------------------------------------

## Le dernier ingrédient fixe l'instant où la couveuse peut payer. Mesurer
## les quantités avec la même précision que le stock, y compris au seuil.
func _attente_couveuse(cout: Dictionary) -> float:
	var manques := {}
	for poste: Dictionary in postes():
		var nom: String = poste.ressource
		var manque := _quantite(float(cout.get(nom, 0.0)) - float(ressources.get(nom, 0.0)))
		if manque > 0.0:
			manques[poste.id] = manque
	if manques.is_empty():
		return 0.0
	var taux := revenus_nets(revenus({}, manques))
	var attente := 0.0
	for id: String in manques:
		var debit := _quantite(taux[id] / 3600.0)
		if debit <= 0.0:
			return INF
		attente = maxf(attente, manques[id] / debit)
	return attente


func _vitesse_couveuse(ouvert: bool) -> float:
	var vitesse := float(_regle("couveuse", "acceleration_jeu_ouvert", 3)) if ouvert else 1.0
	return vitesse * _talents_village.facteur("jeu_ouvert" if ouvert else "hors_ligne")


## Vitesse affichée : avec la surchauffe si le stock la paie en ce moment.
func _vitesse_annoncee(ouvert: bool) -> float:
	var vitesse := _vitesse_couveuse(ouvert)
	var chauffe := _pas_surchauffe(1.0, vitesse)
	return chauffe.get("vitesse", vitesse)


## L'œuf le plus avancé, {} si toutes les places sont vides.
func _oeuf_suivi() -> Dictionary:
	var suivi := {}
	for o: Dictionary in oeufs:
		if not o.is_empty() and (suivi.is_empty() or o.duree - o.avancement < suivi.duree - suivi.avancement):
			suivi = o
	return suivi


## Le village progresse à la seconde entière en jeu et en continu pendant l'absence.
func secondes_avant_eclosion(ouvert: bool) -> int:
	var vitesse := _vitesse_annoncee(ouvert)
	var suivi := _oeuf_suivi()
	if suivi.is_empty() or vitesse <= 0.0:
		return -1
	var restant := maxf(0.0, suivi.duree - suivi.avancement)
	if not ouvert:
		return ceili(restant / vitesse)
	var prochain_pas := maxi(1, ceili(restant / vitesse))
	var facteur := float(_regle("demo", "facteur_temps", 60)) if demonstration else 1.0
	return ceili((prochain_pas - fraction_seconde) / facteur)


## Remplit les places vides tant que la caisse paie un œuf. Rend vrai si une place reste vide.
func _pondre(cout: Dictionary, duree: float) -> bool:
	for i: int in oeufs.size():
		if oeufs[i].is_empty():
			# Payer avant la production suivante libère de la place même au plafond.
			if not payer(cout):
				return true
			oeufs[i] = {"espece": _espece_au_hasard(), "avancement": 0.0, "duree": duree}
			oeuf_commence.emit(oeufs[i])
	return false


## Chaque place couve à la même vitesse ; la surchauffe se paie pas à pas et s'arrête seule faute de
## minerai, de récolte ou d'outils. Un œuf éclot à l'instant exact, et une place vide se remplit dès que la
## caisse peut payer, au milieu d'un pas si besoin.
func _travailler_et_couver(secondes: float, ouvert: bool) -> void:
	# Une éclosion peut fractionner le pas. Débiter une seule fois, avant les revenus.
	# Hors ligne, payer seulement les secondes couvertes, puis continuer sans bonus.
	var festin := festin_actif()
	var nourri := secondes if festin else 0.0
	if festin:
		var prix_festin := _cout_festin(secondes)
		if prix_festin > ressources.plats:
			nourri = secondes * float(ressources.plats) / prix_festin
			prix_festin = ressources.plats
		crediter("plats", -prix_festin)
	_ajuster_couveuses()
	# Un clic peut avoir achevé un œuf avant le début de ce pas.
	for i: int in oeufs.size():
		if not oeufs[i].is_empty() and oeufs[i].avancement >= oeufs[i].duree:
			_eclore(i, ouvert)
	var regles: Dictionary = reglages.get("couveuse", {})
	var cout: Dictionary = regles.get("cout", {})
	var duree := float(regles.get("duree_heures", 3)) * 3600.0
	var pondre := not especes.is_empty() and duree > 0.0
	# Une seule attente du dernier ingrédient entre deux éclosions : arrondi au 1/100 000, un manque infime
	# donnerait une attente dont la production arrondie vaut 0, et la boucle ne finirait jamais.
	var attendu := false
	while secondes > 0.0:
		var vide := pondre and _pondre(cout, duree)
		var pas := minf(secondes, nourri) if nourri > 0.0 else secondes
		var attente := INF
		if vide and not attendu:
			attendu = true
			attente = _attente_couveuse(cout)
			if attente > 0.0:
				pas = minf(pas, attente)
		var vitesse := _vitesse_couveuse(ouvert)
		var chauffe := _pas_surchauffe(pas, vitesse)
		if not chauffe.is_empty() and payer(chauffe.cout):
			pas = chauffe.secondes
			vitesse = chauffe.vitesse
		elif vitesse > 0.0:
			pas = minf(pas, _prochaine_eclosion(vitesse, oeufs))
		_travailler(pas, nourri > 0.0)
		nourri = maxf(0.0, nourri - pas)
		secondes -= pas
		if vitesse > 0.0:
			for i: int in oeufs.size():
				if _avancer_oeuf(oeufs[i], pas, vitesse):
					_eclore(i, ouvert)
					attendu = false
		# La place vide se paie à l'instant où le dernier ingrédient arrive, même en fin de pas.
		if vide and pas >= attente:
			_pondre(cout, duree)
	ameliorer_tout_seul()


static func _avancer_oeuf(o: Dictionary, pas: float, vitesse: float) -> bool:
	if o.is_empty() or vitesse <= 0.0:
		return false
	var restant: float = (o.duree - o.avancement) / vitesse
	o.avancement = _quantite(o.avancement + pas * vitesse)
	return pas >= restant or o.avancement >= o.duree


static func _prochaine_eclosion(vitesse: float, places: Array[Dictionary]) -> float:
	var prochaine := INF
	for o: Dictionary in places:
		if not o.is_empty() and o.avancement < o.duree:
			prochaine = minf(prochaine, (o.duree - o.avancement) / vitesse)
	return prochaine


func _eclore(place: int, ouvert: bool) -> void:
	var espece: String = oeufs[place]["espece"]
	oeufs[place] = {}
	_uid_eclosion_ouverte = prochain_uid if ouvert and not demonstration else 0
	ajouter_creature(espece, 1, 0, "eclosion")
	_uid_eclosion_ouverte = 0


## Seulement pendant le signal de cette couveuse. Ni un ajout manuel, ni une
## relecture du signal ou de la sauvegarde ne peut recréer la demande.
func prendre_eclosion(uid: int) -> bool:
	if uid <= 0 or uid != _uid_eclosion_ouverte:
		return false
	_uid_eclosion_ouverte = 0
	return true


## Toutes les espèces peuvent se croiser. Le village prête ses travailleurs pour
## la durée de l'incubation, sans retirer le dernier et sans changer les consignes.
func prevoir_reproduction(a: int, b: int) -> Dictionary:
	var regles: Dictionary = reglages.nurserie
	var offre := {"refus": "", "cout": {"plats": int(regles.plats)}, "duree": int(regles.duree_secondes),
		"gain": int(regles.gain_potentiel)}
	var premier := trouver(a)
	var second := trouver(b)
	if not reproduction.oeuf.is_empty():
		offre.refus = "occupe"
	elif a == 0 or b == 0:
		offre.refus = "choix"
	elif premier.is_empty() or second.is_empty():
		offre.refus = "absent"
	elif a == b:
		offre.refus = "identique"
	else:
		offre.objectifs = Reproduction.objectifs(premier, second, offre.gain)
		var absents := aventuriers.duplicate()
		absents.append_array([a, b])
		offre.refus = refus_parent(a)
		if offre.refus == "":
			offre.refus = refus_parent(b)
		if offre.refus == "" and not _a_un_travailleur(village.repartir(creatures, absents)):
			offre.refus = "travail"
		if offre.refus == "" and not peut_payer(offre.cout):
			offre.refus = "plats"
	return offre


## Pourquoi ce Mon ne peut pas devenir parent, "" s'il le peut.
func refus_parent(uid: int) -> String:
	return "absent" if trouver(uid).is_empty() else _occupation(uid)


## Ce qui retient déjà ce Mon ailleurs, "" s'il est libre.
func _occupation(uid: int) -> String:
	if reproduction.reserve(uid):
		return "nurserie"
	if aventuriers.has(uid):
		return "aventure"
	return "duel" if en_duel.is_valid() and en_duel.call(uid) else ""


func reproduire(a: int, b: int) -> bool:
	var offre := prevoir_reproduction(a, b)
	if offre.refus != "" or not payer(offre.cout):
		return false
	reproduction.commencer(trouver(a), trouver(b), offre, hasard)
	affecter(true)
	return true


func _incuber(secondes: float) -> void:
	var naissance := reproduction.avancer(secondes)
	if not naissance.is_empty():
		ajouter_creature(naissance.a.espece, 1, 0, "reproduction", naissance)


## Pourquoi ce Mon ne peut pas entrer dans le combinateur, "" s'il le peut. Un rare ne s'y perd jamais.
func refus_combinaison(uid: int) -> String:
	var c := trouver(uid)
	if steam.liee(uid) or c.get("variante", 0) > 0:
		return "rare"
	return "absent" if c.is_empty() else _occupation(uid)


## Les trois Mons libres les plus faibles de l'espèce, [] s'il en manque. Leurs pièces retournent au sac : elles ne
## comptent pas dans leur force.
func plus_faibles(espece: String) -> Array[int]:
	var forces := {}
	for c: Dictionary in creatures:
		if c.espece == espece and refus_combinaison(c.uid) == "":
			var nu := c.duplicate()
			nu.equipements = Atelier.TENUE_VIDE
			forces[c.uid] = stats(nu).values().reduce(func(a: float, b: float) -> float: return a + b)
	var uids: Array[int] = []
	uids.assign(forces.keys())
	uids.sort_custom(func(a: int, b: int) -> bool: return forces[a] < forces[b])
	return uids.slice(0, Combinateur.MONS) if uids.size() >= Combinateur.MONS else [] as Array[int]


func prevoir_combinaison(uids: Array[int]) -> String:
	if uids.size() != Combinateur.MONS:
		return "choix"
	for i: int in uids.size():
		var refus := refus_combinaison(uids[i])
		if refus != "":
			return refus
		if uids.find(uids[i]) != i:
			return "identique"
		if trouver(uids[i]).espece != trouver(uids[0]).espece:
			return "espece"
	return ""


## Leurs pièces retournent au sac d'elles-mêmes : seules les tenues des Mons présents font foi.
func combiner(uids: Array[int]) -> Dictionary:
	if prevoir_combinaison(uids) != "":
		return {}
	var meilleur := trouver(uids[0])
	var boss := false
	var herite := {}
	for uid: int in uids:
		var c := trouver(uid)
		# Un petit nom donné ne se perd pas : celui du meilleur Mon, sinon le premier trouvé.
		if c.has("surnom") and not herite.has("surnom"):
			herite.surnom = c.surnom
		boss = boss or c.boss
		if c.niveau > meilleur.niveau or (c.niveau == meilleur.niveau and c.xp > meilleur.xp):
			meilleur = c
		steam.oublier_porteur(uid)
		combinateur.noter(c)
		creatures.erase(c)
	# La victoire se prouve par le boss capturé. Le Mon sorti en devient le porteur.
	if boss:
		aventure.boss_vaincus[meilleur.espece] = prochain_uid
	if meilleur.has("surnom"):
		herite.surnom = meilleur.surnom
	herite.merge({"boss": boss, "xp": meilleur.xp, "potentiel": Combinateur.tirer(hasard)})
	return ajouter_creature(meilleur.espece, meilleur.niveau, 0, "combinaison", {}, herite)


func peut_payer(cout: Dictionary) -> bool:
	return _payable(cout, ressources)


static func _payable(cout: Dictionary, stock: Dictionary) -> bool:
	for nom: String in cout:
		var prix := float(cout[nom])
		if not stock.has(nom) or not is_finite(prix) or prix < 0.0 or float(stock[nom]) < prix:
			return false
	return true


## Une seule caisse pour la couveuse, les bâtiments et les commandes.
func payer(cout: Dictionary) -> bool:
	if not peut_payer(cout):
		return false
	for nom: String in cout:
		crediter(nom, -float(cout[nom]))
	return true


## Par identifiant stable. Le catalogue et les offres sont des copies pour l'écran.
func catalogue_talents_village() -> Dictionary:
	return _talents_village.catalogue()


func consulter_talent_village(id: String) -> Dictionary:
	return _talents_village.consulter(id, peut_payer)


func talent_village_payable() -> bool:
	return catalogue_talents_village().keys().any(func(id: String) -> bool: return consulter_talent_village(id).refus == "")


func acheter_talent_village(id: String) -> bool:
	var places := places_equipe()
	if not _talents_village.acheter(id, peut_payer, payer):
		return false
	if places_equipe() > places:
		_completer_equipe()
	return true


## Places de l'équipe d'aventure : une au départ, Renfort ouvre les suivantes (Task Bar Hero).
func places_equipe() -> int:
	return mini(Aventure.MAX_AVENTURIERS, 1 + _talents_village.bonus(TalentsVillage.PLACES))


## L'équipe que le jeu forme seul : les premiers Mons en consigne automatique, hors nurserie, autant que de places.
func _equipe_automatique() -> Array[int]:
	var choix: Array[int] = []
	for membre: Dictionary in creatures:
		if choix.size() == places_equipe():
			break
		if not reproduction.reserve(membre.uid) and membre.consigne == Village.AUTO:
			choix.append(membre.uid)
	return choix


## Une place achetée se remplit sans clic, du premier Mon libre en consigne automatique, comme l'équipe de départ.
## Un Mon placé ailleurs par le joueur reste à son poste.
func _completer_equipe() -> void:
	for membre: Dictionary in creatures:
		if aventuriers.size() >= places_equipe():
			return
		if aventuriers.has(membre.uid) or reproduction.reserve(membre.uid) or membre.consigne != Village.AUTO:
			continue
		var choix := aventuriers.duplicate()
		choix.append(membre.uid)
		choisir_aventuriers(choix, true)


## Pourcentage cumulé de la branche et de sa spécialité sur cette cible.
func bonus_talent_village(cible: String) -> int:
	return _talents_village.bonus(cible)


func ameliorer(poste: String) -> bool:
	var offre := village.amelioration(poste)
	if offre.is_empty() or not payer(offre.cout):
		return false
	village.niveaux[poste] += 1
	affecter()
	return true


## « Tout seul » : achète chaque amélioration payable, le bâtiment le moins avancé d'abord. Chaque ressource
## dépensée garde le prix du prochain œuf de chaque couveuse : le village ne retarde jamais une naissance.
func ameliorer_tout_seul() -> void:
	if not carburant.tout_seul:
		return
	var oeuf: Dictionary = reglages.get("couveuse", {}).get("cout", {})
	while true:
		var choix := ""
		for id: String in village.niveaux:
			if choix != "" and village.niveaux[id] >= village.niveaux[choix]:
				continue
			var cout: Dictionary = village.amelioration(id).get("cout", {})
			if cout.is_empty():
				continue
			for nom: String in cout:
				cout[nom] += float(oeuf.get(nom, 0.0)) * places_couveuse()
			if peut_payer(cout):
				choix = id
		if choix == "" or not ameliorer(choix):
			return


func fabriquer(recette: String, nombre := 1) -> bool:
	return atelier.commander(recette, payer, nombre)


## Le plus grand nombre payable d'un coup, dans la limite d'une commande.
func fabricables(recette: String) -> int:
	if not atelier.recette_debloquee(recette):
		return 0
	var nombre := atelier.quantite_max
	for ressource: String in atelier.recettes[recette].cout:
		nombre = mini(nombre, floori(float(ressources.get(ressource, 0.0)) / float(atelier.recettes[recette].cout[ressource])))
	return nombre


func annuler_commande(id: int) -> bool:
	return atelier.annuler(id, _rembourser)


## Comparer les stocks réels avant tout crédit, même si seule une fraction dépasse.
func place_a_liberer(rendu: Dictionary) -> Dictionary:
	var manque := {}
	for nom: String in rendu:
		var plafond := plafond_ressource(nom)
		var excedent: float = ressources[nom] - (plafond - rendu[nom])
		if excedent > 0.0:
			manque[nom] = excedent
	return manque


func _rembourser(rendu: Dictionary) -> bool:
	if not place_a_liberer(rendu).is_empty():
		return false
	for nom: String in rendu:
		crediter(nom, rendu[nom])
	return true


## Une copie pour que l'interface ne puisse pas déplacer une pièce en la lisant.
func equipements(uid: int) -> Dictionary:
	var c := trouver(uid)
	return {} if c.is_empty() else c.equipements.duplicate()


## Seules les tenues des Mons de la partie font foi.
## L'atelier peut lire tout le stock en une fois, sans tenir un deuxième inventaire.
func porteurs() -> Dictionary:
	var resultat := {}
	for c: Dictionary in creatures:
		for id: int in c.equipements.values():
			if id != 0:
				resultat[id] = c.uid
	return resultat


func porteur(piece: int) -> int:
	return porteurs().get(piece, 0)


func pieces_libres(emplacement: String = "") -> Array[int]:
	var libres: Array[int] = []
	var occupes := porteurs()
	for id: int in atelier.pieces:
		if not occupes.has(id) and (emplacement == "" or atelier.emplacement(id) == emplacement):
			libres.append(id)
	return libres


## La recette impose la destination. Tout vérifier avant de changer la tenue
## pour que l'ancienne pièce reste portée en cas d'échec.
func equiper(uid: int, piece: int, remplacer: bool = false) -> bool:
	var c := trouver(uid)
	var place := atelier.emplacement(piece)
	if c.is_empty() or not Atelier.TENUE_VIDE.has(place) or porteur(piece) != 0:
		return false
	if c.equipements[place] != 0 and not remplacer:
		return false
	c.equipements[place] = piece
	return true


func retirer(uid: int, emplacement: String = "") -> bool:
	var c := trouver(uid)
	if c.is_empty():
		return false
	# L'ancien appel sans cible reste possible uniquement sans ambiguïté.
	if emplacement == "":
		for place: String in c.equipements:
			if c.equipements[place] != 0:
				if emplacement != "":
					return false
				emplacement = place
	if c.equipements.get(emplacement, 0) == 0:
		return false
	c.equipements[emplacement] = 0
	return true


## Donner une pièce comme dans un sac de jeu de rôle : libre, elle remplace celle du Mon ;
## portée par un autre, les deux Mons échangent ce qu'ils ont à cette place.
func donner(uid: int, piece: int) -> bool:
	var ancien := porteur(piece)
	if ancien == 0:
		return equiper(uid, piece, true)
	var c := trouver(uid)
	var autre := trouver(ancien)
	if ancien == uid or c.is_empty() or autre.is_empty():
		return false
	var place := atelier.emplacement(piece)
	autre.equipements[place] = c.equipements[place]
	c.equipements[place] = piece
	return true


## Ce que la tenue apporte à ce que fait ce Mon en ce moment : sa priorité en aventure, sinon son poste.
func utilite(c: Dictionary) -> float:
	if not aventuriers.has(c.uid):
		var valeurs := stats(c)
		return 1000.0 * valeurs[c.poste if c.poste != "" else metier(c)] + valeurs.combat
	var forces := forces_aventure(c)
	var recolte := 0.0
	for cle: String in forces:
		if cle != Aventure.COMBAT:
			recolte += forces[cle]
	return 1000.0 * forces.combat + recolte if c.priorite == Aventure.COMBAT else 1000.0 * recolte + forces.combat


func avec_piece(c: Dictionary, place: String, piece: int) -> Dictionary:
	var essai := c.duplicate()
	essai.equipements = c.equipements.duplicate()
	essai.equipements[place] = piece
	return essai


## Conserver la pièce portée, sauf si le sac offre mieux.
func meilleure_piece(uid: int, place: String) -> int:
	var c := trouver(uid)
	if c.is_empty():
		return 0
	var choix: int = c.equipements[place]
	var score := utilite(c)
	var vus := {}
	for piece: int in pieces_libres(place):
		# Deux pièces de même effet et de même bonus se valent : une pile ne se mesure qu'une fois.
		var valeur := [atelier.recettes[atelier.pieces[piece]].effet, atelier.bonus_piece(piece)]
		if vus.has(valeur):
			continue
		vus[valeur] = true
		var essai := utilite(avec_piece(c, place, piece))
		# La priorité pèse 1000 dans le score. Une tolérance relative effacerait les petits gains secondaires.
		if essai > score and not is_zero_approx(essai - score):
			choix = piece
			score = essai
	return choix


## Nombre de places améliorées. Les pièces des autres Mons restent chez eux.
func equiper_au_mieux(uid: int) -> int:
	var changements := 0
	for place: String in Atelier.TENUE_VIDE:
		var piece := meilleure_piece(uid, place)
		if piece != 0 and equipements(uid)[place] != piece and equiper(uid, piece, true):
			changements += 1
	return changements


## Une pièce portée ou verrouillée n'est ni fondue ni recyclée.
func consommable(piece: int, portees: Dictionary = porteurs()) -> bool:
	return atelier.pieces.has(piece) and not portees.has(piece) and not atelier.verrous.has(piece)


func matieres(piece: int) -> Array[int]:
	var portees := porteurs()
	var resultat: Array[int] = []
	for id: int in atelier.pieces:
		if id != piece and atelier.identiques(piece, id) and consommable(id, portees):
			resultat.append(id)
	return resultat


func cout_fusion(piece: int) -> Dictionary:
	return atelier.cout_fusion(piece)


func peut_fusionner(piece: int) -> bool:
	if not atelier.pieces.has(piece) or atelier.rang(piece) >= atelier.qualites.size() - 1:
		return false
	return matieres(piece).size() >= atelier.fusion - 1 and peut_payer(atelier.cout_fusion(piece))


## La pièce visée monte d'une qualité là où elle est, même portée.
func fusionner(piece: int) -> bool:
	if not atelier.fusionner(piece, matieres(piece).slice(0, atelier.fusion - 1), payer):
		return false
	_apres_fusion()
	return true


func _apres_fusion() -> void:
	_gagner_succes(Succes.FUSION)
	relever_succes()


func cout_affutage(piece: int) -> Dictionary:
	return atelier.cout_affutage(piece)


func peut_affuter(piece: int) -> bool:
	var cout := atelier.cout_affutage(piece)
	return not cout.is_empty() and peut_payer(cout)


## +1 rang d'affûtage, payé sur la caisse commune (ressources et Essence du palier).
func affuter(piece: int) -> bool:
	return atelier.affuter(piece, payer)


## Du moins bon au meilleur : trois fusions d'un rang peuvent en permettre une du rang suivant.
func fusionner_tout() -> int:
	var total := 0
	for rang: int in atelier.qualites.size() - 1:
		for recette: String in atelier.recettes:
			var groupe := _consommables(recette, rang)
			while groupe.size() >= atelier.fusion:
				var gardee: int = groupe.pop_front()
				var fondues := groupe.slice(0, atelier.fusion - 1)
				if not atelier.fusionner(gardee, fondues, payer):
					break
				groupe = groupe.slice(atelier.fusion - 1)
				total += 1
	if total > 0:
		_apres_fusion()
	return total


func _consommables(recette: String, rang: int) -> Array[int]:
	var portees := porteurs()
	var groupe: Array[int] = []
	for id: int in atelier.pieces:
		if atelier.pieces[id] == recette and atelier.rang(id) == rang and consommable(id, portees):
			groupe.append(id)
	return groupe


func fusions_possibles() -> int:
	return prevoir_fusions().nombre


func prevoir_fusions() -> Dictionary:
	var portees := porteurs()
	var nombres := {}
	for id: int in atelier.pieces:
		if consommable(id, portees):
			var cle := [atelier.pieces[id], atelier.rang(id)]
			nombres[cle] = int(nombres.get(cle, 0)) + 1
	var budget := ressources.duplicate()
	var depenses := {}
	var suivant := {}
	var total := 0
	for rang: int in atelier.qualites.size() - 1:
		for recette: String in atelier.recettes:
			var disponibles := int(nombres.get([recette, rang], 0))
			var cout := atelier.cout_fusion_modele(recette, rang)
			while disponibles >= atelier.fusion:
				var payable := true
				for nom: String in cout:
					if float(budget.get(nom, 0.0)) < float(cout[nom]):
						payable = false
						break
				if not payable:
					if suivant.is_empty():
						suivant = cout
					break
				for nom: String in cout:
					budget[nom] = _quantite(float(budget[nom]) - float(cout[nom]))
					depenses[nom] = int(depenses.get(nom, 0)) + int(cout[nom])
				disponibles -= atelier.fusion
				nombres[[recette, rang + 1]] = int(nombres.get([recette, rang + 1], 0)) + 1
				total += 1
	return {"nombre": total, "cout": depenses, "suivant": suivant}


func recycler(liste: Array[int]) -> int:
	var portees := porteurs()
	var uniques := {}
	for piece: int in liste:
		if consommable(piece, portees):
			uniques[piece] = true
	return atelier.recycler(uniques, _rembourser)


## Le cadenas protège de la fusion et du recyclage, pas de l'équipement.
func verrouiller(liste: Array[int], ferme: bool) -> void:
	for piece: int in liste:
		if ferme and atelier.pieces.has(piece):
			atelier.verrous[piece] = true
		else:
			atelier.verrous.erase(piece)


## Le clic réchauffe l'œuf le plus avancé. Faux si la couveuse est vide.
func rechauffer_oeuf() -> bool:
	var suivi := _oeuf_suivi()
	if suivi.is_empty():
		return false
	suivi["avancement"] = _quantite(float(suivi["avancement"]) + _secondes_de_pouce())
	return true


## Avancement de l'œuf le plus avancé (0..1), -1 si la couveuse est vide.
func avancement_oeuf() -> float:
	return _avancement(_oeuf_suivi())


## Métier du Mon qui grandit dans cet œuf, par défaut le plus avancé ; vide sans œuf.
func metier_oeuf(oeuf := _oeuf_suivi()) -> String:
	return str(especes.get(oeuf.get("espece", ""), {}).get("metier", ""))


## Une valeur par place de couveuse, -1 pour une place vide.
func avancement_oeufs() -> Array[float]:
	var liste: Array[float] = []
	for o: Dictionary in oeufs:
		liste.append(_avancement(o))
	return liste


static func _avancement(o: Dictionary) -> float:
	if o.is_empty():
		return -1.0
	return clampf(float(o["avancement"]) / maxf(1.0, float(o["duree"])), 0.0, 1.0)


# --- Sauvages ----------------------------------------------------------------------------------------------

## Une sauvage peut passer avant la première capture. Les aventuriers comme les
## résidents actifs comptent une fois, même sans travailleur au village.
func force_equipe() -> float:
	var force: float = 0.0
	for creature: Dictionary in creatures:
		if creature.poste != "" or aventuriers.has(creature.uid):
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
		var trait_ := {}
		if sauvage.get("vigoureuse", false):
			trait_ = {"vigoureuse": true, "potentiel": sauvage.potentiel.duplicate()}
		ajouter_creature(str(sauvage["espece"]), int(sauvage.get("niveau", 1)), 0, "capture", {}, trait_)
		_gagner_succes(Succes.SAUVAGE)
	sauvage_resolue.emit(sauvage, capturee)
	return capturee


## La sauvage vit dans le décor que l'équipe explore.
## Une vigoureuse a au moins `potentiel_min` dans chaque aptitude, quand une naissance peut partir de 0.
## Jamais une variante rare : celles-là ne viennent que de Steam.
func _nouvelle_sauvage() -> Dictionary:
	var sauvage := {"espece": _espece_au_hasard(aventure.biome(aventure.niveau)), "niveau": _niveau_sauvage()}
	var regles: Dictionary = _regle("sauvages", "vigoureuse", {})
	if sauvage_deja_venue and hasard_vigueur.randf() < float(regles.get("chance", 0.0)):
		sauvage.vigoureuse = true
		sauvage.potentiel = {}
		for cle: String in Caracteristiques.APTITUDES:
			sauvage.potentiel[cle] = hasard_vigueur.randi_range(int(regles.potentiel_min), Caracteristiques.PLAFOND)
	sauvage_deja_venue = true
	return sauvage


func _niveau_sauvage() -> int:
	var total: int = 0
	var nombre: int = 0
	for creature: Dictionary in creatures:
		if creature.poste != "" or aventuriers.has(creature.uid):
			total += int(creature["niveau"])
			nombre += 1
	var moyenne: int = roundi(float(total) / nombre) if nombre > 0 else 1
	var ecart: int = int(_regle("sauvages", "ecart_niveau", 2))
	return clampi(moyenne + hasard.randi_range(-ecart, ecart), 1, _niveau_max())


# --- Équipe ------------------------------------------------------------------------------------------------

func ajouter_creature(espece: String, niveau: int, variante: int, origine: String, ascendance: Dictionary = {},
		herite: Dictionary = {}) -> Dictionary:
	if origine == "boss" and not aventure.specialites.has(espece):
		return {}
	if variante < 0 or variante > 3:
		return {}
	if variante != 0 and not demonstration and not ProjectSettings.get_setting(ProprieteSteam.Service.REGLAGE_SANS_STEAM, false):
		return {}
	if not especes.has(espece):
		push_warning("Espèce inconnue ignorée : %s" % espece)
		return {}
	var creature: Dictionary = {"uid": prochain_uid, "espece": espece, "niveau": clampi(niveau, 1, _niveau_max()), "xp": 0.0,
		"consigne": Village.AUTO, "equipements": Atelier.TENUE_VIDE.duplicate(), "priorite": _priorite(espece),
		"stade": 1, "variante": variante, "poste": "", "boss": origine == "boss",
		"potentiel": Caracteristiques.potentiel(prochain_uid, espece) if ascendance.is_empty() else Reproduction.potentiel(ascendance)}
	creature.merge(herite, true)
	if not ascendance.is_empty():
		creature.ascendance = ascendance
	if demonstration and variante != 0:
		creature.demo = true
		creature.boss = aventure.specialites.has(espece)
		creature.potentiel = Caracteristiques.shiny(espece, variante, metier(creature), reglages.rares.garanties)
	prochain_uid += 1
	creatures.append(creature)
	if _verifier_evolution(creature):
		evolution.emit(creature)
	# Un départ pendant l'incubation peut ne laisser qu'un travailleur à la
	# reprise. Reformer l'équipe dès la libération des parents, avant le signal.
	if not ascendance.is_empty() and aventuriers.is_empty():
		_equipe_initiale()
	else:
		# Les trois Mons combinés quittent la bande même si personne ne change de poste.
		affecter(origine == "combinaison")
	creature_ajoutee.emit(creature, origine)
	relever_succes()
	return creature


## Trouvaille locale pour les aperçus et les anciens scénarios de test. Aucune identité Steam.
func ajouter_rare(espece: String, variante: int) -> Dictionary:
	return ajouter_creature(espece, 1, clampi(variante, 1, 3), "rare")


func _priorite(espece: String, valeur: Variant = null) -> String:
	if valeur in [Aventure.COMBAT, Aventure.RECOLTE]:
		return valeur
	var priorites: Dictionary = reglages.get("depart", {}).get("priorites", {})
	if demonstration:
		priorites = reglages.get("demo", {}).get("priorites", priorites)
	return priorites.get(espece, Aventure.COMBAT)


func choisir_priorite(uid: int, priorite: String) -> bool:
	var c := trouver(uid)
	if c.is_empty() or reproduction.reserve(uid) or priorite not in [Aventure.COMBAT, Aventure.RECOLTE]:
		return false
	c.priorite = priorite
	return true


func preparer_aventure_demo(facteur_temps: float) -> void:
	_equipe_initiale()
	_trio_demo = aventuriers.duplicate()
	aventure.secondes_par_coup = maxi(1, roundi(aventure.secondes_demo_par_coup * facteur_temps))


func _equipe_initiale() -> void:
	var choix := _equipe_automatique()
	while not choix.is_empty():
		if choisir_aventuriers(choix):
			return
		choix.pop_back()
	affecter()


## À la migration, conserver les membres valides dans l'ordre. Pour un choix
## manuel, prevoir_aventure refuse toute liste qui perdrait un seul membre.
func _disponibles(uids: Array) -> Array[int]:
	var choix: Array[int] = []
	for valeur: Variant in uids:
		if not (valeur is int or valeur is float) or valeur != int(valeur):
			continue
		var uid := int(valeur)
		if choix.has(uid) or trouver(uid).is_empty() or reproduction.reserve(uid):
			continue
		choix.append(uid)
		if choix.size() == places_equipe():
			break
	return choix


func choisir_aventuriers(uids: Array, remplacement: bool = false) -> bool:
	var projet := prevoir_aventure(uids)
	if projet.refus != "":
		return false
	# Le remplaçant est absent du village mais retrouve sa consigne à son retour.
	if not remplacement:
		for uid: int in projet.equipe:
			trouver(uid).consigne = Village.AUTO
	aventuriers = projet.equipe
	affecter(true)
	return true


static func _a_un_travailleur(repartition: Dictionary) -> bool:
	for poste: String in repartition.values():
		if poste != "":
			return true
	return false


## Un aperçu est recalculé au dépôt : une naissance ou un changement d'équipe
## entre les deux ne peut ni dépasser la capacité ni évincer un choix explicite.
func prevoir(uid: int, role: String, sortant: int = 0) -> Dictionary:
	var projet := _projeter(uid, role, sortant)
	if projet.refus == "":
		projet.merge(_parcours(aventure.niveau, projet, {}, aventure.ascension))
	return projet


## Ce qui empêche ce déplacement, "" s'il est possible. Sans la carte simulée, qui prend presque tout le temps du calcul.
func refus_role(uid: int, role: String) -> String:
	return _projeter(uid, role).refus


func _projeter(uid: int, role: String, sortant: int = 0) -> Dictionary:
	var c := trouver(uid)
	var equipe := aventuriers.duplicate()
	if reproduction.reserve(uid):
		return {"refus": "nurserie"}
	if c.is_empty() or (not village.niveaux.has(role) and role not in [Village.RESERVE, Village.AUTO, Village.AVENTURE]):
		return {"refus": "inconnu"}
	if sortant != 0:
		if role != Village.AVENTURE or not equipe.has(sortant) or equipe.has(uid):
			return {"refus": "trio"}
		equipe[equipe.find(sortant)] = uid
	elif role == Village.AVENTURE:
		if not equipe.has(uid):
			if equipe.size() >= places_equipe():
				return {"refus": "trio"}
			equipe.append(uid)
	else:
		equipe.erase(uid)
		if equipe.is_empty():
			return {"refus": "dernier"}
	if village.niveaux.has(role):
		# Un remplaçant automatique peut déjà être sur place. Vérifier aussi
		# les consignes qui s'appliqueront au retour des parents.
		var occupes := 0
		var reserves := 0
		for membre: Dictionary in creatures:
			if membre.uid == uid:
				continue
			if membre.poste == role:
				occupes += 1
			if membre.consigne == role:
				reserves += 1
		if maxi(occupes, reserves) >= village.places(role):
			return {"refus": "plein"}
	return _projection(equipe, {}, uid, role)


func remplacer_aventurier(sortant: int, entrant: int) -> bool:
	return sortant != 0 and deplacer(entrant, Village.AVENTURE, sortant)


func deplacer(uid: int, role: String, sortant: int = 0) -> bool:
	var projet := prevoir(uid, role, sortant)
	if projet.refus != "":
		return false
	var c := trouver(uid)
	c.consigne = Village.AUTO if role == Village.AVENTURE else role
	aventuriers = projet.equipe
	affecter(true)
	return true


func automatique() -> void:
	aventuriers.clear()
	for c: Dictionary in creatures:
		if not reproduction.reserve(c.uid):
			c.consigne = Village.AUTO
	_equipe_initiale()


func affecter(equipe_changee: bool = false) -> void:
	var absents: Array[int] = []
	if not _hors_ligne:
		absents = aventuriers
	var repartition := village.repartir(creatures, reproduction.absents(absents))
	var change := equipe_changee
	for c: Dictionary in creatures:
		c.en_nurserie = reproduction.reserve(c.uid)
		if c.poste != repartition[c.uid]:
			change = true
			c.poste = repartition[c.uid]
	if change and not _hors_ligne:
		postes_changes.emit()


## Catalogue de l'interface uniquement. Les actions passent par trouver().
func fiches() -> Array[Dictionary]:
	var liste := creatures.duplicate()
	liste.append_array(steam.fiches())
	return liste


func fiche(uid: int) -> Dictionary:
	return steam.fiche(uid) if steam.liee(uid) else trouver(uid)


## Un petit nom propre : sans caractère invisible ni espace en trop, au plus SURNOM_MAX caractères.
static func surnom_propre(texte: Variant) -> String:
	if not texte is String:
		return ""
	var propre := ""
	for lettre: String in (texte as String):
		# Marques invisibles et sens d'écriture inversé : le nom doit se lire comme il s'écrit.
		var code := lettre.unicode_at(0)
		if code < 0x20 or (code >= 0x7F and code < 0xA0) or (code >= 0x200B and code <= 0x200F) \
				or (code >= 0x2028 and code <= 0x202E) or (code >= 0x2060 and code <= 0x206F) or code == 0xFEFF:
			continue
		propre += lettre
	return " ".join(propre.split(" ", false)).left(SURNOM_MAX).strip_edges()


## Le petit nom reste dans la partie : ni le résumé vu par les amis ni Steam ne le reçoivent. Vide = le nom de l'espèce.
func surnommer(uid: int, texte: String) -> bool:
	var creature := trouver(uid)
	var propre := surnom_propre(texte)
	if creature.is_empty() or creature.get("surnom", "") == propre:
		return false
	if propre.is_empty():
		creature.erase("surnom")
	else:
		creature.surnom = propre
	return true


func trouver(uid: int) -> Dictionary:
	for creature: Dictionary in creatures:
		if int(creature["uid"]) == uid:
			return creature
	return {}


func metier(creature: Dictionary) -> String:
	return str((especes.get(creature["espece"], {}) as Dictionary).get("metier", ""))


## Même couleur sur la bande, sur la fiche et dans les icônes de collection.
func decalage_teinte(fiche: Dictionary, variante: int) -> float:
	if variante <= 0:
		return 0.0
	for v: Variant in fiche.get("variantes", []):
		# La chaîne d'art nomme les couleurs (« or », « vert »…). Seule une valeur numérique est un angle.
		if v is Dictionary and int(v.get("indice", 0)) == variante and (v.get("teinte") is float or v.get("teinte") is int):
			return float(v.teinte)
	var teintes: Array = _regle("rares", "teintes", [0.33, 0.55, 0.8])
	return float(teintes[(variante - 1) % teintes.size()])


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
	if creature.is_empty() or reproduction.reserve(uid):
		return {}
	var xp := float(_regle("coup_de_pouce", "xp", 0.05))
	gagner_xp(creature, xp)
	if creature["poste"] == "":
		return {"ressource": "", "quantite": 0.0, "xp": xp}
	var ressource: String = ressource_du_poste(creature["poste"])
	var quantite: float = production_par_seconde(creature) * _secondes_de_pouce()
	return {"ressource": ressource, "quantite": crediter(ressource, quantite), "xp": xp}


func _secondes_de_pouce() -> float:
	return float(_regle("coup_de_pouce", "recolte_minutes", 0.075)) * 60.0


## Le clic sur un poste récolte une fraction du travail de tous ses occupants.
func recolter_poste(poste_id: String) -> float:
	var quantite: float = 0.0
	for creature: Dictionary in creatures:
		if creature["poste"] == poste_id:
			quantite += production_par_seconde(creature) * _secondes_de_pouce()
	var ressource: String = ressource_du_poste(poste_id)
	return crediter(ressource, quantite) if ressource != "" else 0.0


# --- Sauvegarde (user://, puis Steam Cloud) ---------------------------------------------------------------

func vers_dict() -> Dictionary:
	var equipe: Array[Dictionary] = []
	for creature: Dictionary in creatures:
		equipe.append({"uid": creature["uid"], "espece": creature["espece"], "niveau": creature["niveau"],
			"auto_competences": creature.auto_competences, "rangs": creature.rangs.duplicate(),
			"consigne": creature.consigne, "equipements": creature.equipements.duplicate(), "priorite": creature.priorite,
			"xp": creature["xp"], "stade": creature["stade"], "variante": creature["variante"],
			"potentiel": creature.potentiel.duplicate(), "boss": creature.boss})
		if creature.has("ascendance"):
			equipe[-1].ascendance = creature.ascendance.duplicate(true)
		if creature.has("vigoureuse"):
			equipe[-1].vigoureuse = true
		if creature.has("surnom"):
			equipe[-1].surnom = creature.surnom
	return {"version": VERSION_SAUVEGARDE, "ressources": ressources.duplicate(), "creatures": equipe,
		"bonus_historiques": _bonus_historiques.duplicate(true),
		"talents_village": _talents_village.vers_dict(),
		"reproduction": reproduction.oeuf.duplicate(true), "fondus": combinateur.vers_dict(), "steam": steam.vers_dict(),
		"village": village.niveaux.duplicate(), "atelier": atelier.vers_dict(), "duels": duels.entrees.duplicate(true),
		"boss_semaine": boss_semaine.vers_dict(),
		"aventure": aventure.vers_dict(), "aventuriers": aventuriers.duplicate(), "fraction_seconde": fraction_seconde,
		"oeuf": oeuf.duplicate(), "oeufs": oeufs.duplicate(true), "carburant": carburant.vers_dict(),
		"prochain_sauvage": prochain_sauvage, "sauvage_deja_venue": sauvage_deja_venue,
		"succes": succes.vers_dict(), "onglets": onglets.vers_dict(), "prochain_uid": prochain_uid}


## Le stade conditionne les rangs autorisés, y compris pour les anciens records.
## Il se déduit du niveau, comme en jeu : un stade 1 relu au niveau 30 ne
## regagnerait jamais de niveau pour évoluer.
func relire_progression(creature: Dictionary, fiche: Dictionary) -> void:
	var niveau := clampi(int(fiche.get("niveau", 1)), 1, _niveau_max())
	creature.niveau = niveau
	creature.stade = 2 if niveau >= _niveau_evolution() else 1
	competences.restaurer(creature, fiche)


func depuis_dict(donnees: Dictionary) -> void:
	aventuriers.clear()
	if donnees.has("etat_hasard"):
		hasard.state = int(donnees.etat_hasard)
	# Recharger ne redonne pas sa chance à la pièce en cours.
	if donnees.has("etat_fabrication"):
		atelier.hasard.state = int(donnees.etat_fabrication)
	if donnees.has("etat_butin"):
		hasard_butin.state = int(donnees.etat_butin)
	if donnees.has("etat_vigueur"):
		hasard_vigueur.state = int(donnees.etat_vigueur)
	succes.depuis_dict(donnees.get("succes"))
	onglets.depuis_dict(donnees.get("onglets"))
	# Une partie d'avant ce trait compte comme déjà visitée.
	sauvage_deja_venue = not is_same(donnees.get("sauvage_deja_venue"), false)
	village.depuis_dict(donnees.get("village", {}))
	# Avant le Carnet, qui borne ses records avec le Festin déjà joué. Anciennes sauvegardes : tout éteint.
	carburant.depuis_dict(donnees.get("carburant", {}))
	_talents_village.depuis_dict(donnees.get("talents_village"))
	# Avant la lecture de l'équipe, que places_equipe() borne.
	# Sauvegarde d'avant la version 3 : ses trois places restent ouvertes.
	if int(donnees.get("version", 1)) < 3:
		_talents_village.offrir_places()
	atelier.depuis_dict(donnees.get("atelier", {}))
	_relire_bonus_historiques(donnees)
	reproduction.depuis_dict(donnees.get("reproduction", {}), especes)
	combinateur.depuis_dict(donnees.get("fondus"), especes, _niveau_max())
	fraction_seconde = _quantite(clampf(float(donnees.get("fraction_seconde", 0.0)), 0.0, 1.0))
	# Les sauvegardes d'avant les biomes relisent leurs Essences à 0.
	ressources = _ressources_vides()
	duels.restaurer(donnees.get("duels"), especes, ressources)
	boss_semaine.depuis_dict(donnees.get("boss_semaine"))
	for nom: Variant in (donnees.get("ressources", {}) as Dictionary):
		ressources[str(nom)] = maxf(0.0, float(donnees["ressources"][nom]))
	creatures.clear()
	prochain_uid = maxi(1, int(donnees.get("prochain_uid", 1)))
	for fiche: Variant in donnees.get("creatures", []):
		if fiche is Dictionary:
			prochain_uid = maxi(prochain_uid, int(fiche.get("uid", 0)) + 1)
	var vus := {}
	var portes := {}
	var reserves := {}
	for fiche: Variant in donnees.get("creatures", []):
		if not fiche is Dictionary or not especes.has(str((fiche as Dictionary).get("espece", ""))):
			continue
		var f: Dictionary = fiche
		var uid := int(f.get("uid", 0))
		if uid <= 0 or vus.has(uid):
			uid = prochain_uid
			prochain_uid += 1
		vus[uid] = true
		var consigne := str(f.get("consigne", Village.AUTO))
		if village.niveaux.has(consigne) and reserves.get(consigne, 0) < village.places(consigne):
			reserves[consigne] = int(reserves.get(consigne, 0)) + 1
		elif consigne != Village.RESERVE:
			consigne = Village.AUTO
		creatures.append({"uid": uid, "espece": str(f["espece"]),
			"consigne": consigne, "equipements": atelier.relire_equipements(f, portes),
			"priorite": _priorite(f.espece, f.get("priorite")),
			"potentiel": Caracteristiques.potentiel(uid, f.espece, f.get("potentiel", {})),
			"boss": bool(f.get("boss", false)) and aventure.specialites.has(f.espece),
			"xp": maxf(0.0, float(f.get("xp", 0.0))),
			"variante": clampi(int(f.get("variante", 0)), 0, 3), "poste": ""})
		relire_progression(creatures[-1], f)
		if f.has("ascendance"):
			var parents := Reproduction.relire(f.ascendance, especes)
			if not parents.is_empty():
				creatures[-1].ascendance = parents
		if is_same(f.get("vigoureuse"), true):
			creatures[-1].vigoureuse = true
		var surnom := surnom_propre(f.get("surnom"))
		if not surnom.is_empty():
			creatures[-1].surnom = surnom
	# Vérifier chaque ancienne victoire dans la collection locale, avant de relire Steam.
	var parcours: Dictionary = donnees.get("aventure", {})
	aventure.relire_boss(parcours, trouver)
	steam = ProprieteSteam.new()
	if donnees.get("steam") is Dictionary:
		steam.depuis_dict(self, donnees.steam)
	# fix-ok: la carte seule ne distingue pas deux combats entamés. Depuis le
	# changement de PV, Partie écrit aussi cette archive, même vide.
	var format_pv := Aventure.Resistances.ACTUELLES if donnees.has("bonus_historiques") else Aventure.Resistances.ANCIENNES
	aventure.relire_parcours(parcours, format_pv)
	# Les sauvegardes d'avant le carburant : une seule place, l'ancien champ « oeuf ».
	var places: Array = donnees.oeufs if donnees.get("oeufs") is Array and not donnees.oeufs.is_empty() \
		else [donnees.get("oeuf", {})]
	oeufs.assign([])
	for i: int in places_couveuse():
		oeufs.append(_relire_oeuf(places[i] if i < places.size() else {}))
	prochain_sauvage = float(donnees.get("prochain_sauvage", 0.0))
	if int(donnees.get("version", 1)) >= 2:
		for nom: String in ressources:
			ressources[nom] = _quantite(ressources[nom])
		for creature: Dictionary in creatures:
			creature.xp = _quantite(creature.xp)
		for o: Dictionary in oeufs:
			if not o.is_empty():
				o.avancement = _quantite(o.avancement)
		prochain_sauvage = _quantite(prochain_sauvage)
	if prochain_sauvage <= 0.0:
		programmer_sauvage()
	var equipe: Array = donnees.aventuriers if donnees.get("aventuriers") is Array else []
	# Une place libre est un choix. Garder les membres disponibles dans leur ordre.
	aventuriers = _disponibles(equipe)
	if not aventuriers.is_empty():
		affecter(true)
	elif not equipe.is_empty():
		# Une ancienne équipe entièrement Steam ne doit pas bloquer l'aventure.
		for c: Dictionary in creatures:
			if choisir_aventuriers([c.uid], true):
				return
		affecter(true)
	else:
		# La v1 n'avait pas de liste. Conserver son départ avec le Mon de
		# l'atelier si disponible, sans vider les affectations du village.
		for c: Dictionary in creatures:
			if reproduction.reserve(c.uid) or c.consigne != Village.AUTO:
				continue
			if aventuriers.is_empty() or metier(c) == "atelier":
				aventuriers.assign([c.uid])
				if metier(c) == "atelier":
					break
		affecter(true)


func _relire_oeuf(o: Variant) -> Dictionary:
	if not o is Dictionary or o.is_empty() or not especes.has(str(o.get("espece", ""))):
		return {}
	return {"espece": str(o["espece"]), "avancement": float(o.get("avancement", 0.0)), "duree": float(o.get("duree", 3600.0))}


## Le JSON peut être lisible sans que les conversions de depuis_dict soient possibles.
## Vérifier avant toute mutation. Les champs absents des anciennes versions restent facultatifs.
static func _nombres_valides(bloc: Variant, cles: Array = []) -> bool:
	if not bloc is Dictionary:
		return false
	for cle: String in (bloc.keys() if cles.is_empty() else cles):
		var valeur: Variant = bloc.get(cle, 0)
		if not (valeur is int or valeur is float) or not is_finite(valeur):
			return false
	return true


static func _filiation_valide(bloc: Variant) -> bool:
	if not _nombres_valides(bloc, ["gain", "duree", "restant"]) or not _nombres_valides(bloc.get("cout", {})):
		return false
	for id: String in Reproduction.PARENTS:
		var parent: Variant = bloc.get(id, {})
		if not _nombres_valides(parent, ["uid"]) or not _nombres_valides(parent.get("potentiel", {})):
			return false
	return true


func _fiche_valide(fiche: Variant) -> bool:
	return _nombres_valides(fiche, ["uid", "niveau", "xp", "variante", "rang", "porteur"]) \
		and especes.has(fiche.get("espece")) and fiche.get("boss", false) is bool \
		and _nombres_valides(fiche.get("potentiel", {})) \
		and (not fiche.has("ascendance") or _filiation_valide(fiche.ascendance))


func _lire_partie(chemin: String, recuperer_fiches := false) -> Dictionary:
	var donnees := lire_json(chemin)
	var version: Variant = donnees.get("version", 1)
	if (version is float or version is int) and version > VERSION_SAUVEGARDE:
		version_future = true
		return {}
	if not donnees.get("creatures") is Array or not _nombres_valides(donnees,
			["version", "horodatage", "prochain_uid", "prochain_sauvage", "fraction_seconde"]):
		return {}
	if recuperer_fiches:
		donnees.creatures = donnees.creatures.filter(_fiche_valide)
	elif not donnees.creatures.all(_fiche_valide):
		return {}
	if donnees.creatures.is_empty():
		return {}
	for cle: String in ["etat_hasard", "etat_fabrication", "etat_butin", "etat_vigueur"]:
		if donnees.has(cle) and not str(donnees[cle]).is_valid_int():
			return {}
	for cle: String in ["ressources", "village"]:
		if not _nombres_valides(donnees.get(cle, {})):
			return {}
	if not _nombres_valides(donnees.get("oeuf", {}), ["avancement", "duree"]) \
			or not _filiation_valide(donnees.get("reproduction", {})):
		return {}
	var places: Variant = donnees.get("oeufs", [])
	if not places is Array or not places.all(func(o: Variant) -> bool: return _nombres_valides(o, ["avancement", "duree"])):
		return {}
	if not _nombres_valides(donnees.get("carburant", {}), ["surchauffe", "rang", "jauge", "verse"]):
		return {}
	var suivi: Variant = donnees.get("steam", {})
	if not _nombres_valides(suivi, ["remplacant"]) or not suivi.get("suivi", []) is Array \
			or not suivi.get("suivi", []).all(_fiche_valide) \
			or not suivi.get("anciens", []) is Array or not suivi.get("anciens", []).all(_fiche_valide):
		return {}
	var parcours: Variant = donnees.get("aventure", {})
	if not _nombres_valides(parcours, ["niveau", "niveau_debloque", "id_rencontre", "etape", "restant", "vie",
			"secondes", "plafond_gisement", "carte_ciblee", "niveau_progression", "repos"]):
		return {}
	if not _nombres_valides(parcours.get("dernier_gain", {}), ["id_rencontre", "niveau", "etape", "vie",
			"restant", "xp", "quantite", "obtenu", "credite", "temps_parcours", "recolte_parcours"]):
		return {}
	var fabrication: Variant = donnees.get("atelier", {})
	if not _nombres_valides(fabrication, ["prochain_id"]):
		return {}
	for groupe: String in ["pieces", "file"]:
		var objets: Variant = fabrication.get(groupe, [])
		if not objets is Array:
			return {}
		for objet: Variant in objets:
			if not _nombres_valides(objet, ["id", "reste", "nombre", "qualite", "affutage"]):
				return {}
	return donnees


## Conserver le dernier fichier jouable jusqu'au remplacement complet du suivant.
## Une partie illisible garde sa propre copie, sans évincer la sauvegarde de secours.
static func _mettre_a_l_abri(chemin: String, valide: bool) -> Error:
	if not FileAccess.file_exists(chemin):
		return OK
	if not valide:
		var archive := chemin + ".illisible-" + FileAccess.get_sha256(chemin)
		return DirAccess.copy_absolute(chemin, archive)
	var secours := chemin + ".bak"
	var copie := secours + ".%d.tmp" % OS.get_process_id()
	var erreur := DirAccess.copy_absolute(chemin, copie)
	if erreur != OK:
		return erreur
	return DirAccess.rename_absolute(copie, secours)


static func _empreinte(chemin: String) -> String:
	return FileAccess.get_sha256(chemin) if FileAccess.file_exists(chemin) else ""


func sans_ecriture() -> bool:
	return demonstration or version_future or conflit_sauvegarde


## Écrit la partie avec l'heure de l'écriture, d'abord dans un fichier à côté puis par renommage.
func sauvegarder(chemin: String, maintenant: float) -> bool:
	if sans_ecriture():
		return false
	if chemin == _chemin_lu:
		var actuelle := _empreinte(chemin)
		# Sans empreinte, garder la référence et réessayer. Seul un principal
		# absent dès le chargement peut être créé (première partie ou secours).
		if actuelle.is_empty():
			if not _empreinte_lue.is_empty() or FileAccess.file_exists(chemin):
				return false
		elif actuelle != _empreinte_lue:
			conflit_sauvegarde = true
			return false
	var valide := not _lire_partie(chemin).is_empty()
	if version_future:
		return false
	var donnees: Dictionary = vers_dict()
	donnees["horodatage"] = maintenant
	# Texte décimal : le lecteur JSON convertit les nombres en flottants et perdrait des bits.
	donnees["etat_hasard"] = str(hasard.state)
	donnees["etat_fabrication"] = str(atelier.hasard.state)
	donnees["etat_butin"] = str(hasard_butin.state)
	donnees["etat_vigueur"] = str(hasard_vigueur.state)
	if not ecrire_json(chemin, donnees, valide):
		return false
	_chemin_lu = chemin
	_empreinte_lue = _empreinte(chemin)
	conflit_sauvegarde = false
	return true


## Même protection pour la partie et l'historique de collection. Chaque processus
## prépare son propre fichier, sans tronquer le fichier en cours de lecture.
static func ecrire_json(chemin: String, donnees: Dictionary, valide: bool) -> bool:
	DirAccess.make_dir_recursive_absolute(chemin.get_base_dir())
	var provisoire := chemin + ".%d.tmp" % OS.get_process_id()
	var fichier: FileAccess = FileAccess.open(provisoire, FileAccess.WRITE)
	if fichier == null:
		push_error("Sauvegarde impossible (%s) : %s" % [provisoire, error_string(FileAccess.get_open_error())])
		return false
	# Pleine précision : une partie relue est exactement celle qui a été écrite.
	var ecrit := fichier.store_string(JSON.stringify(donnees, "\t", true, true))
	fichier.flush()
	var erreur := fichier.get_error()
	fichier.close()
	if not ecrit or erreur != OK:
		push_error("Écriture incomplète de %s" % provisoire)
		return false
	erreur = _mettre_a_l_abri(chemin, valide)
	if erreur == OK:
		erreur = DirAccess.rename_absolute(provisoire, chemin)
	if erreur != OK:
		push_error("Sauvegarde impossible (%s) : %s" % [chemin, error_string(erreur)])
	return erreur == OK


## Relit la partie, puis rattrape le temps passé depuis sa sauvegarde (hors ligne, plafonné).
## Rend le bilan hors ligne, ou {} sans sauvegarde lisible (la partie reste alors telle quelle).
func charger(chemin: String, maintenant: float) -> Dictionary:
	version_future = false
	conflit_sauvegarde = false
	_chemin_lu = chemin
	_empreinte_lue = _empreinte(chemin)
	var donnees := _lire_partie(chemin)
	if donnees.is_empty() and not version_future:
		donnees = _lire_partie(chemin + ".bak")
		if not donnees.is_empty():
			push_warning("Partie absente ou incomplète, reprise depuis %s.bak" % chemin)
		elif not version_future and not _empreinte_lue.is_empty():
			# Dernier recours uniquement. La prochaine écriture conservera l'original
			# comme illisible, sans jamais en faire la copie de secours.
			donnees = _lire_partie(chemin, true)
	if donnees.is_empty():
		return {}
	depuis_dict(donnees)
	relever_succes()
	# Une horloge qui recule (heure changée à la main) ne fait rien gagner ni perdre.
	return simuler_hors_ligne(maxf(0.0, maintenant - float(donnees.get("horodatage", maintenant))))


## `habitat` vide : toutes les espèces. Celles qui manquent comptent `chasse.poids_manquante` fois ; une espèce déjà
## dans un œuf ne manque plus, sinon deux couveuses couveraient la même. Un seul tirage, quel que soit le poids.
func _espece_au_hasard(habitat := "") -> String:
	var ids: Array = especes.keys().filter(func(id: String) -> bool:
		return habitat.is_empty() or especes[id].get("habitat", "") == habitat)
	if ids.is_empty():
		ids = especes.keys()
	var connues := succes.especes_connues(self)
	for oeuf_en_cours: Dictionary in oeufs:
		if not oeuf_en_cours.is_empty():
			connues[oeuf_en_cours.espece] = true
	var poids := maxi(1, int(_regle("chasse", "poids_manquante", 1)))
	var manquantes := ids.filter(func(id: String) -> bool: return not connues.has(id))
	var rang := hasard.randi_range(0, ids.size() + manquantes.size() * (poids - 1) - 1)
	return str(ids[rang] if rang < ids.size() else manquantes[(rang - ids.size()) % manquantes.size()])


func _regle(section: String, cle: String, defaut: Variant) -> Variant:
	return (reglages.get(section, {}) as Dictionary).get(cle, defaut)
