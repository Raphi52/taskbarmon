## Carburant automatique et Maîtrise du Village (scripts/jeu/carburant.gd, branché dans scripts/jeu/partie.gd) :
## Festin, surchauffe de la couveuse, 2e couveuse, trop-plein vers la Maîtrise, hors ligne 8 h, sauvegarde, Carnet.
extends "res://tests/cas_de_test.gd"

const Partie := preload("res://scripts/jeu/partie.gd")
const HUIT_HEURES := 8.0 * 3600.0


func _neuve(graine: int = 13) -> Partie:
	var p := Partie.new()
	sans_chance(p)
	p.hasard.seed = graine
	p.nouvelle()
	# Chaque réglage du carburant se mesure seul ; « Tout seul » a son fichier, test_tout_seul.gd.
	p.activer_tout_seul(false)
	return p


## Une partie sans travailleur : seuls les brûleurs font bouger les stocks.
func _vide() -> Partie:
	var p := _neuve()
	p.creatures.clear()
	p.aventuriers.clear()
	return p


func _cuisinier(p: Partie) -> Dictionary:
	# Seul Mon du village : il va de lui-même à son métier.
	var cuisinier := p.ajouter_creature("baobo", 1, 0, "capture")
	verifier_egal(cuisinier.poste, "cuisine", "un cuisinier à la Cuisine")
	return cuisinier


func _relue(p: Partie) -> Partie:
	var suite := Partie.new()
	sans_chance(suite)
	suite.depuis_dict(JSON.parse_string(JSON.stringify(p.vers_dict())))
	return suite


func test_festin_reste_accessible_et_significatif_pour_un_cuisinier_du_niveau_du_poste() -> void:
	var precedent := 0.0
	for niveau: int in range(1, 11):
		var p := _vide()
		p.village.niveaux.cuisine = niveau
		var mon := p.ajouter_creature("baobo", niveau, 0, "capture")
		mon.potentiel.cuisine = 0
		var brut: float = p.revenus().cuisine
		var cout := p.carburant.plats_par_heure(niveau)
		var part := cout / brut
		if niveau in [1, 5, 10]:
			print("Festin niv %d : %.0f / %.3f plats/h (%.1f %%)" % [niveau, cout, brut, 100.0 * part])
		verifier(cout > precedent and part >= 0.15 and part <= 0.75, "un cuisinier suffit au niveau %d" % niveau)
		verifier(niveau == 1 or part >= 0.25, "coût significatif dès le niveau 2")
		verifier(niveau < 5 or part >= 0.4, "au moins 40 % d'un cuisinier à partir du niveau 5")
		precedent = cout
		p.activer_festin(true)
		p.crediter("plats", cout / 60.0)
		verifier_egal(p.consommation_par_heure().plats, cout, "coût annoncé")
		p.simuler_hors_ligne(60.0)
		verifier(absf(p.ressources.plats - brut / 60.0) < 0.001, "une minute de Festin payée au niveau %d" % niveau)


func test_festin_brule_les_plats_s_arrete_seul_et_reprend_seul() -> void:
	var p := _vide()
	verifier(not p.carburant.festin and not p.festin_actif(), "Festin éteint au départ")
	p.activer_festin(true)
	p.ressources.plats = 0.0
	verifier(not p.festin_actif(), "sans plats, le Festin attend")
	verifier_egal([p.facteur_xp(), p.facteur_festin_aventure()], [1.0, 1.0], "aucun bonus sans plats")
	p.ressources.plats = 10.0
	verifier(p.festin_actif(), "des plats : le Festin brûle")
	verifier(is_equal_approx(p.facteur_xp(), 1.3) and is_equal_approx(p.facteur_festin_aventure(), 1.15),
		"Cuisine niv 1 : +30 % XP, +15 % aventure")
	# Le premier niveau reste à 12 plats/h.
	p.simuler_hors_ligne(1800.0)
	verifier(is_equal_approx(p.ressources.plats, 4.0), "6 plats brûlés en 30 min (reste %.3f)" % p.ressources.plats)
	p.village.niveaux.cuisine = p.village.niveau_max()
	verifier(is_equal_approx(p.facteur_xp(), 1.6) and is_equal_approx(p.facteur_festin_aventure(), 1.3),
		"Cuisine au niveau max : +60 % XP, +30 % aventure")
	p.simuler_hors_ligne(3600.0)
	verifier_egal(p.ressources.plats, 0.0, "stock épuisé, jamais négatif")
	verifier(not p.festin_actif(), "pause silencieuse à 0 plat")
	# Zéro clic : un cuisinier remplit le stock et le Festin repart de lui-même.
	p.village.niveaux.cuisine = 1
	var cuisinier := _cuisinier(p)
	p.simuler_hors_ligne(600.0)
	verifier(p.ressources.plats > 0.0 and p.festin_actif(), "le Festin reprend tout seul (%.2f plats)" % p.ressources.plats)
	# Le Festin accélère l'XP du travail par rapport à une même partie sans Festin.
	var sans := _relue(p)
	sans.activer_festin(false)
	var xp_avant: float = cuisinier.xp
	var niveau_avant: int = cuisinier.niveau
	p.simuler_hors_ligne(60.0)
	sans.simuler_hors_ligne(60.0)
	var autre := sans.trouver(cuisinier.uid)
	verifier_egal([cuisinier.niveau, autre.niveau], [niveau_avant, niveau_avant], "même niveau sur la minute")
	verifier(is_equal_approx((cuisinier.xp - xp_avant) / (autre.xp - xp_avant), 1.3), "XP du travail ×1,3 pendant le Festin")


func test_festin_renforce_l_aventure_et_entre_dans_les_previsions() -> void:
	var p := _neuve()
	var avant := p.prevoir_aventure()
	var force_avant: float = p.forces_aventure(p.trouver(1)).combat
	p.activer_festin(true)
	p.ressources.plats = 500.0
	var apres := p.prevoir_aventure()
	verifier(is_equal_approx(p.forces_aventure(p.trouver(1)).combat, force_avant * 1.15), "dégâts +15 % (Cuisine niv 1)")
	verifier(apres.duree > 0 and apres.duree <= avant.duree, "parcours prévu pas plus long (%d → %d s)" % [avant.duree, apres.duree])
	verifier(apres.revenus.cuisine < avant.revenus.cuisine, "prévision : les plats brûlés sortent du revenu de la Cuisine")
	var cartes := p.prevoir_cartes()
	verifier_egal([cartes.hypotheses.festin, cartes.hypotheses.surchauffe, cartes.hypotheses.trop_plein],
		[true, 1, false], "hypothèses du carburant annoncées")


func test_surchauffe_x3_brule_en_continu_et_s_arrete_seule() -> void:
	var p := _vide()
	p.ressources.merge({"minerai": 1000.0, "recolte": 1000.0, "outils": 1000.0}, true)
	p.oeuf = {"espece": "capioche", "avancement": 0.0, "duree": 3600.0}
	verifier(not p.choisir_surchauffe(4) and not p.choisir_surchauffe(0), "trois niveaux seulement")
	verifier(p.choisir_surchauffe(3), "surchauffe niveau 3")
	verifier_egal(p.secondes_avant_eclosion(false), 1200, "hors ligne : 1 h d'œuf en 20 min")
	p.simuler_hors_ligne(1140.0)
	verifier_egal(p.oeuf.avancement, 3420.0, "×3 hors ligne")
	verifier(absf(p.ressources.minerai - (1000.0 - 120.0 * 1140.0 / 3600.0)) < 0.01, "minerai brûlé en continu (%.3f)" % p.ressources.minerai)
	verifier(absf(p.ressources.outils - (1000.0 - 60.0 * 1140.0 / 3600.0)) < 0.01, "outils brûlés en continu")
	var naissances: Array[Dictionary] = []
	p.creature_ajoutee.connect(func(c: Dictionary, origine: String) -> void:
		if origine == "eclosion":
			naissances.append(c))
	p.simuler_hors_ligne(60.0)
	verifier_egal(naissances.size(), 1, "éclosion au bout de 20 min")
	verifier_egal(naissances[0].variante if not naissances.is_empty() else -1, 0, "la surchauffe ne fait jamais naître de rare")
	# Jeu ouvert : ×3 de la couveuse, puis ×3 de la surchauffe.
	var q := _vide()
	q.ressources.merge({"minerai": 1000.0, "recolte": 1000.0, "outils": 1000.0}, true)
	q.oeuf = {"espece": "capioche", "avancement": 0.0, "duree": 3600.0}
	q.choisir_surchauffe(3)
	q.avancer(10.0, true)
	verifier_egal(q.oeuf.avancement, 90.0, "×9 jeu ouvert")
	# Sans minerai, la surchauffe se tait : la couveuse reprend sa vitesse normale, sans clic.
	q.ressources.minerai = 0.0
	q.avancer(10.0, true)
	verifier_egal([q.oeuf.avancement, q.ressources.minerai], [120.0, 0.0], "pause silencieuse faute de minerai")
	q.ressources.minerai = 100.0
	q.avancer(10.0, true)
	verifier_egal(q.oeuf.avancement, 210.0, "reprise seule dès que le minerai revient")


func test_surchauffe_prevue_seulement_si_le_prochain_pas_est_payable() -> void:
	var p := _neuve()
	p.choisir_surchauffe(3)
	verifier_egal(p.consommation_par_heure(), {}, "aucune dépense à vide")
	p.oeuf = {"espece": "capioche", "avancement": 0.0, "duree": 90.0}
	var tarif := p.carburant.cout_surchauffe_par_heure()
	for nom: String in tarif:
		p.ressources[nom] = Partie._quantite(tarif[nom] / 3600.0)
	var seuil: float = p.ressources.outils
	p.ressources.outils = Partie._quantite(seuil - 0.00001)
	var avant := p.ressources.duplicate()
	verifier_egal(p.consommation_par_heure(), {}, "un ingrédient juste sous le seuil bloque toute la chauffe")
	verifier_egal(p.prevoir_aventure().revenus, p.revenus(), "aucun retrait fictif dans la prévision")
	verifier_egal(p.prevoir_cartes().hypotheses.surchauffe, 1, "sans stock la prévision reste à vitesse normale")
	verifier_egal(p.secondes_avant_eclosion(true), 30, "vitesse normale sans outils")
	p.avancer(1.0, true)
	verifier_egal([p.oeuf.avancement, p.ressources], [3.0, avant], "aucun paiement partiel")
	p.ressources.outils = seuil
	avant = p.ressources.duplicate()
	var bruts := p.revenus()
	var projet := p.prevoir_cartes()
	verifier_egal(projet.hypotheses.surchauffe, 3, "la prévision reprend la surchauffe au seuil")
	verifier_egal(projet.get("revenus_bruts"), bruts, "la simulation conserve la production brute")
	verifier_egal(projet.revenus.mine, bruts.mine - tarif.minerai, "le village annonce le net")
	verifier_egal(p.secondes_avant_eclosion(true), 10, "reprise au seuil exact")
	verifier_egal([p.ressources, p.oeuf.avancement], [avant, 3.0], "prévoir ne paie ni ne couve")
	p.avancer(1.0, true)
	verifier_egal(p.oeuf.avancement, 12.0, "un pas accéléré après réapprovisionnement")
	for nom: String in tarif:
		verifier_egal(p.ressources[nom], 0.0, "un paiement exact pour " + nom)
	p.choisir_surchauffe(1)
	p.ressources.merge(avant, true)
	verifier_egal(p.consommation_par_heure(), {}, "surchauffe éteinte même avec du stock")


func test_surchauffe_commune_aux_seuls_oeufs_en_cours() -> void:
	var p := _vide()
	p.choisir_surchauffe(3)
	p.carburant.couveuse_2 = true
	p.oeuf = {"espece": "capioche", "avancement": 0.0, "duree": 90.0}
	p.oeufs.append({})
	var tarif := p.carburant.cout_surchauffe_par_heure()
	for nom: String in tarif:
		p.ressources[nom] = Partie._quantite(tarif[nom] / 3600.0)
	verifier_egal(p.consommation_par_heure(), tarif, "une place vide ne brûle rien")
	p.oeufs[1] = {"espece": "baobo", "avancement": 90.0, "duree": 90.0}
	verifier_egal(p.consommation_par_heure(), tarif, "un œuf achevé par un clic ne chauffe plus")
	p.oeufs[1].avancement = 0.0
	var avant := p.ressources.duplicate()
	verifier_egal(p.consommation_par_heure(), {}, "assez pour un œuf mais pas pour les deux")
	p.avancer(1.0, true)
	verifier_egal([p.ressources, p.oeuf.avancement, p.oeufs[1].avancement], [avant, 3.0, 3.0], "pause commune")
	for nom: String in tarif:
		p.ressources[nom] = Partie._quantite(2.0 * tarif[nom] / 3600.0)
	var debit := p.consommation_par_heure()
	for nom: String in tarif:
		verifier_egal(debit.get(nom), 2.0 * tarif[nom], "deux œufs actifs pour " + nom)
	p.avancer(1.0, true)
	verifier_egal([p.oeuf.avancement, p.oeufs[1].avancement], [12.0, 12.0], "reprise commune")
	verifier_egal(p.consommation_par_heure(), {}, "arrêt immédiat à épuisement")


func test_surchauffe_derniere_fraction_avant_eclosion() -> void:
	var p := _vide()
	p.choisir_surchauffe(3)
	p.oeuf = {"espece": "capioche", "avancement": 85.5, "duree": 90.0}
	var tarif := p.carburant.cout_surchauffe_par_heure()
	for nom: String in tarif:
		p.ressources[nom] = Partie._quantite(tarif[nom] * 0.5 / 3600.0)
	verifier_egal(p.consommation_par_heure(), tarif, "la dernière fraction est payable")
	verifier_egal(p.secondes_avant_eclosion(true), 1, "une demi-seconde accélérée suffit")
	# Le nouveau mineur produit déjà pendant le reste de la seconde.
	var a_la_naissance := {}
	p.creature_ajoutee.connect(func(_c: Dictionary, origine: String) -> void:
		if origine == "eclosion":
			a_la_naissance.merge(p.ressources), CONNECT_ONE_SHOT)
	p.avancer(1.0, true)
	verifier(p.oeuf.is_empty(), "éclosion au pas annoncé")
	verifier_egal(p.consommation_par_heure(), {}, "plus de débit après éclosion")
	for nom: String in tarif:
		verifier_egal(a_la_naissance.get(nom), 0.0, "seule la dernière fraction est payée pour " + nom)


func _carte_en_surchauffe() -> Partie:
	var p := _neuve()
	p.butin_actif = false
	p.choisir_surchauffe(3)
	p.ressources.minerai = p.plafond_ressource("minerai")
	p.ressources.recolte = 3.0
	p.ressources.outils = 3.0
	p.oeuf = {"espece": "baobo", "avancement": 85.5, "duree": 90.0}
	return p


func _etat_prevision(p: Partie) -> Array:
	return [p.vers_dict(), p.hasard.state, p.hasard_butin.state, p.atelier.hasard.state]


## Le tour réel fixe les instants et les montants, indépendamment des deux prévisions.
func _verifier_tour(p: Partie, cas: String) -> void:
	var signaux: Array[String] = []
	p.oeuf_commence.connect(func(_o: Dictionary) -> void: signaux.append("ponte"))
	p.creature_ajoutee.connect(func(_c: Dictionary, origine: String) -> void: signaux.append(origine))
	p.maitrise_montee.connect(func(_rang: int) -> void: signaux.append("maîtrise"))
	var avant := _etat_prevision(p).duplicate(true)
	var carte: Dictionary = p.prevoir_cartes().cartes[1]
	verifier(_etat_prevision(p) == avant and signaux.is_empty(), cas + " : cartes sans effet")
	var solo := p.prevoir_aventure()
	verifier(_etat_prevision(p) == avant and signaux.is_empty(), cas + " : aventure sans effet")
	verifier_egal([solo.gains, solo.credite, solo.maitrise], [carte.gains, carte.credite, carte.maitrise],
		cas + " : même prévision pour la carte en cours")
	var secondes := 0
	var recus: Array = []
	var minerai := 0.0
	var maitrise := 0.0
	while p.aventure.repos == 0 and secondes < 600:
		var id := p.aventure.id_rencontre
		p.avancer(1.0, true)
		secondes += 1
		if p.aventure.id_rencontre == id:
			continue
		var gain := p.aventure.dernier_gain
		var nom := p.ressource_du_poste(gain.poste)
		recus.append([secondes, nom, gain.credite])
		if nom == "minerai":
			minerai = Partie._quantite(minerai + gain.credite)
		maitrise = Partie._quantite(maitrise + gain.maitrise)
	verifier(p.aventure.repos > 0 and not recus.is_empty() and carte.brut.minerai > 0, cas + " : tour joué")
	var annonces: Array = []
	for gain: Dictionary in carte.gains:
		annonces.append([gain.seconde, gain.ressource, gain.credite])
	verifier_egal(annonces, recus, cas + " : crédits à chaque rencontre")
	verifier_egal([carte.credite.minerai, carte.maitrise], [minerai, maitrise], cas + " : minerai et Maîtrise")


func test_previsions_au_plafond_apres_la_derniere_fraction() -> void:
	for court: bool in [true, false]:
		for limite: bool in [true, false]:
			var p := _carte_en_surchauffe()
			if not court:
				p.oeuf = {"espece": "baobo", "avancement": 0.0, "duree": 3600.0}
			if limite:
				p.ressources.outils = 3.0 * p._cout_surchauffe(1.0, 1).outils
			var cas := ("éclosion à 0,5 s" if court else "œuf long") + (" / 3 s" if limite else " / réserve large")
			_verifier_tour(p, cas)
			verifier_egal(p.oeuf.is_empty(), court, cas + " : aucune ponte de remplacement")


func test_previsions_fraction_payable_et_deux_eclosions_decalees() -> void:
	var p := _carte_en_surchauffe()
	p.ressources.outils = p._cout_surchauffe(0.5, 1).outils
	_verifier_tour(p, "juste la dernière demi-seconde")
	verifier_egal(p.ressources.outils, 0.0, "fraction payée au seuil exact")
	p = _carte_en_surchauffe()
	p.carburant.couveuse_2 = true
	p.oeufs.append({"espece": "baobo", "avancement": 83.25, "duree": 90.0})
	_verifier_tour(p, "deux œufs à 0,5 s puis 0,75 s")
	verifier_egal(p.oeufs, [{}, {}], "les deux places se libèrent dans la même seconde")


func test_previsions_pause_et_reprise_avec_la_production_de_l_atelier() -> void:
	var p := _carte_en_surchauffe()
	p.oeuf.avancement = 0.0
	p.ressources.outils = 0.0
	p.ajouter_creature("bricolin", 10, 0, "capture")
	verifier(p.revenus().atelier > 0.0 and p.consommation_par_heure().is_empty(), "pas d'avance sur les outils")
	_verifier_tour(p, "reprise après production d'outils")
	verifier(p.oeuf.is_empty() and p.ressources.outils > 0.0, "reprise et éclosion avant le repos")


func test_deuxieme_couveuse_deux_oeufs_en_meme_temps() -> void:
	var p := _vide()
	verifier_egal(p.places_couveuse(), 1, "une place au départ")
	var cout := p.cout_couveuse_2()
	verifier(not cout.is_empty() and not p.debloquer_couveuse_2(), "palier de ressources exigé")
	for nom: String in cout:
		p.ressources[nom] = float(cout[nom]) + 100.0
	verifier(p.debloquer_couveuse_2(), "2e couveuse débloquée")
	verifier_egal([p.places_couveuse(), p.oeufs.size(), p.cout_couveuse_2(), p.debloquer_couveuse_2()],
		[2, 2, {}, false], "une seule fois")
	verifier_egal(p.ressources.minerai, 100.0, "palier payé")
	var naissances: Array[String] = []
	p.creature_ajoutee.connect(func(_c: Dictionary, origine: String) -> void: naissances.append(origine))
	p.simuler_hors_ligne(60.0)
	verifier(not p.oeufs[0].is_empty() and not p.oeufs[1].is_empty(), "deux œufs couvent ensemble")
	verifier_egal(p.oeuf, p.oeufs[0], "l'ancien champ « oeuf » reste la première place")
	verifier_egal(p.avancement_oeufs().size(), 2, "un avancement par place")
	var relue := _relue(p)
	verifier_egal([relue.places_couveuse(), relue.oeufs], [2, p.oeufs], "les deux places se relisent")
	p.simuler_hors_ligne(3.0 * 3600.0)
	verifier_egal(naissances, ["eclosion", "eclosion"], "les deux éclosent au bout de 3 h")


func test_trop_plein_au_dela_de_80_pour_cent_va_a_la_maitrise_sans_rien_perdre() -> void:
	var p := _vide()
	var plafond := p.plafond_ressource("minerai")
	var seuil := plafond * 0.8
	verifier_egal(p.crediter("minerai", plafond * 2.0), plafond, "trop-plein éteint : le plafond coupe")
	p.ressources.minerai = 0.0
	p.activer_maitrise_auto(true)
	var rangs: Array[int] = []
	p.maitrise_montee.connect(func(r: int) -> void: rangs.append(r))
	var verse := 0.0
	for i: int in 30:
		p.crediter("minerai", 1000.0)
		p.crediter("recolte", 1000.0)
		verse += 2000.0
	verifier(absf(p.ressources.minerai - seuil) < 0.001 and absf(p.ressources.recolte - seuil) < 0.001,
		"le stock s'arrête à 80 %% du plafond (%.2f)" % p.ressources.minerai)
	verifier(absf(p.ressources.minerai + p.ressources.recolte + p.carburant.verse - verse) < 0.01,
		"0 ressource perdue : stock + Maîtrise = tout ce qui est entré")
	verifier(p.carburant.rang > 0 and not rangs.is_empty() and rangs.back() == p.carburant.rang, "rangs franchis et annoncés")
	verifier(p.carburant.cout_rang(1) > p.carburant.cout_rang(0), "coût progressif")
	var deja := p.carburant.verse
	p.ressources.plats = 100.0
	verifier_egal([p.crediter("plats", -5.0), p.carburant.verse], [-5.0, deja], "une dépense ne verse rien à la Maîtrise")
	var essence: String = p.aventure.essences()[0]
	p.crediter(essence, 50.0)
	verifier_egal(p.ressources[essence], 50.0, "les Essences ne passent jamais à la Maîtrise")
	# +1 % de production du village et d'XP par rang.
	var mon := _cuisinier(p)
	var avec := p.production_par_seconde(mon)
	var rang := p.carburant.rang
	p.carburant.rang = 0
	var sans := p.production_par_seconde(mon)
	p.carburant.rang = rang
	verifier(absf(avec / sans - (1.0 + 0.01 * rang)) < 0.001, "production ×(1 + 1 %% × %d rangs)" % rang)
	verifier(is_equal_approx(p.facteur_xp(), 1.0 + 0.01 * rang), "XP globale +1 % par rang")


func test_chaque_poste_finance_ses_neuf_achats_avec_le_trop_plein_actif() -> void:
	# Le fournisseur de la seconde ressource reste au niveau 1, quel que soit l'ordre choisi.
	for id: String in ["mine", "ferme", "atelier", "cuisine"]:
		var p := _neuve()
		p.activer_maitrise_auto(true)
		for niveau: int in range(2, 11):
			var palier := "%s niv %d" % [id, niveau]
			var cout: Dictionary = p.village.amelioration(id).cout
			verifier_egal(cout.size(), 2 if niveau >= 5 else 1, palier + " nombre de ressources")
			var reste := p.ressources.duplicate()
			for nom: String in cout:
				var seuil := Partie._quantite(p.plafond_ressource(nom) * 0.8)
				var verse := p.carburant.verse
				p.crediter(nom, seuil - 0.25 - p.ressources[nom])
				verifier_egal([p.ressources[nom], p.carburant.verse], [seuil - 0.25, verse], palier + " sous le seuil")
				verifier_egal(p.crediter(nom, 0.5), 0.25, palier + " gain à cheval sur le seuil")
				verifier_egal([p.ressources[nom], p.carburant.verse], [seuil, verse + 0.25], palier + " surplus converti")
				verifier(cout[nom] <= seuil, "%s : %s coûte %d pour %.2f disponibles" % [palier, nom, cout[nom], seuil])
				reste[nom] = Partie._quantite(seuil - cout[nom])
			var avant := p.carburant.verse
			var besoin: Dictionary = p.prevoir_cartes().besoins[id]
			verifier_egal([besoin.cout, besoin.manque, besoin.carte], [cout, 0.0, 0], palier + " prévu payable")
			verifier(p.ameliorer(id), palier + " payé avec les gains")
			verifier_egal([p.village.niveaux[id], p.ressources, p.carburant.verse],
				[niveau, reste, avant], palier + " débit exact, sans versement supplémentaire")
		verifier_egal(p.village.plafond_stock(id), 40000.0, id + " plafond final")


func test_projection_puis_depense_d_un_ancien_stock_avec_maitrise() -> void:
	var p := _neuve()
	p.village.niveaux.mine = 9
	p.ressources.minerai = 36000.5
	p.activer_maitrise_auto(true)
	p = _relue(p)
	var avant := p.vers_dict()
	var carte: Dictionary = p.prevoir_cartes().cartes[1]
	verifier(carte.brut.minerai > 0, "la mine donne du minerai")
	verifier_egal([carte.credite.minerai, carte.maitrise], [0.0, float(carte.brut.minerai)], "seuls les gains iront à la Maîtrise")
	verifier_egal(p.vers_dict(), avant, "la prévision ne touche ni au stock ni à la Maîtrise")
	p.crediter("minerai", carte.brut.minerai)
	verifier_egal([p.ressources.minerai, p.carburant.verse], [36000.5, carte.maitrise], "ancien surplus intact")
	var cout: Dictionary = p.village.amelioration("mine").cout
	p.crediter("outils", cout.outils)
	verifier(p.ameliorer("mine"), "ancien stock dépensable")
	verifier_egal(p.ressources.minerai, 36000.5 - cout.minerai, "le solde ancien reste disponible")


func test_vingt_quatre_heures_sans_gaspillage_et_hors_ligne_plafonne_a_huit_heures() -> void:
	var p := _neuve(7)
	for espece: String in ["baobo", "poelpe", "trufine", "baobo", "poelpe", "trufine"]:
		p.ajouter_creature(espece, 20, 0, "capture")
	p.activer_maitrise_auto(true)
	p.activer_festin(true)
	p.choisir_surchauffe(2)
	var trente := _relue(p)
	var rangs_depart := p.carburant.rang
	var verse := 0.0
	for absence: int in 3:
		var bilan := p.simuler_hors_ligne(HUIT_HEURES)
		verifier_egal(bilan.secondes, HUIT_HEURES, "8 h comptées")
		verse += float(bilan.maitrise.verse)
		for nom: String in ["minerai", "recolte", "outils", "plats"]:
			verifier(p.ressources[nom] <= p.plafond_ressource(nom) * 0.8 + 0.001, "%s jamais au plafond" % nom)
	verifier(verse > 0.0 and p.carburant.rang > rangs_depart, "24 h : le trop-plein fait monter la Maîtrise (%d rangs)" % p.carburant.rang)
	verifier(absf(verse - p.carburant.verse) < 0.01, "le bilan compte tout ce qui est versé")
	# Plafond de 8 h, brûleurs allumés : 30 h d'absence valent 8 h.
	var huit := _relue(trente)
	huit.hasard.state = trente.hasard.state
	trente.simuler_hors_ligne(30.0 * 3600.0)
	huit.simuler_hors_ligne(HUIT_HEURES)
	verifier_egal(trente.vers_dict(), huit.vers_dict(), "même partie après 8 h ou 30 h, carburant compris")


func test_sauvegarde_garde_le_carburant_et_relit_les_anciennes_parties() -> void:
	effacer_partie_de_test()
	var p := _neuve()
	p.activer_festin(true)
	p.activer_maitrise_auto(true)
	p.choisir_surchauffe(3)
	p.carburant.couveuse_2 = true
	p.carburant.verser(2500.0)
	p.oeufs.assign([{"espece": "capioche", "avancement": 12.0, "duree": 100.0}, {"espece": "bouloche", "avancement": 3.0, "duree": 100.0}])
	var chemin := "user://tests/sauvegarde.json"
	verifier(p.sauvegarder(chemin, 1000.0), "sauvegarde écrite")
	var suite := Partie.new()
	sans_chance(suite)
	verifier(not suite.charger(chemin, 1000.0).is_empty(), "sauvegarde relue")
	verifier_egal(suite.carburant.vers_dict(), p.carburant.vers_dict(), "Festin, surchauffe, 2e couveuse et Maîtrise conservés")
	verifier_egal(suite.oeufs, p.oeufs, "deux œufs conservés")
	# Une partie d'avant le carburant : brûleurs éteints, une place, l'ancien œuf repris.
	var ancienne := p.vers_dict()
	ancienne.erase("carburant")
	ancienne.erase("oeufs")
	var vieille := Partie.new()
	vieille.depuis_dict(JSON.parse_string(JSON.stringify(ancienne)))
	verifier_egal([vieille.carburant.festin, vieille.carburant.surchauffe, vieille.carburant.maitrise_auto,
		vieille.carburant.rang, vieille.places_couveuse(), vieille.oeufs], [false, 1, false, 0, 1, [p.oeufs[0]]],
		"valeurs par défaut propres")
	# Des valeurs abîmées refusent la partie au lieu de la corrompre.
	for abime: Dictionary in [{"carburant": {"rang": "beaucoup"}}, {"oeufs": [{"espece": "capioche", "duree": null}]},
			{"oeufs": "deux"}]:
		var d := p.vers_dict()
		d.merge(abime, true)
		d.horodatage = 0.0
		verifier(Partie.ecrire_json(chemin, d, true), "écriture du cas abîmé")
		verifier(suite._lire_partie(chemin).is_empty(), "refus : %s" % JSON.stringify(abime))
	effacer_partie_de_test()


## Joue la carte en cours jusqu'à la victoire contre le boss. Rend la récolte du tour.
func _jusqu_au_boss(p: Partie) -> int:
	for i: int in 900:
		p.avancer(1.0, true)
		if p.aventure.dernier_gain.get("type", "") == "boss":
			return int(p.aventure.dernier_gain.recolte_parcours)
	verifier(false, "victoire attendue")
	return -1


func test_un_record_du_festin_reste_valide_au_carnet() -> void:
	var sans := _neuve()
	var base := _jusqu_au_boss(sans)
	var p := _neuve()
	p.activer_festin(true)
	p.village.niveaux.cuisine = p.village.niveau_max()
	p.ressources.plats = 5000.0
	var avec := _jusqu_au_boss(p)
	verifier(avec > base, "le Festin enrichit la récolte du tour (%d → %d)" % [base, avec])
	var boss: String = p.aventure.niveaux[0].boss
	verifier_egal(p.aventure.carnet.carte(1).record_recolte, avec, "record enregistré")
	# Le Festin s'éteint : le record joué avec lui reste crédible à la relecture.
	p.activer_festin(false)
	var relue := _relue(p)
	verifier_egal(relue.aventure.carnet.carte(1).record_recolte, avec, "record du Festin accepté à la relecture")
	# La borne ne s'élargit que du Festin réellement joué : sans lui, elle reste celle d'avant.
	var d: Dictionary = JSON.parse_string(JSON.stringify(p.vers_dict()))
	var borne_festin := _plus_grand_record_relu(d, boss)
	d.carburant.festin_niveau = 0
	var borne_sans := _plus_grand_record_relu(d, boss)
	verifier(avec <= borne_festin and borne_sans < borne_festin,
		"borne du Carnet : %d sans Festin, %d avec (joué %d)" % [borne_sans, borne_festin, avec])


## Plus grande récolte que la relecture accepte pour le record de ce boss (carte 1).
func _plus_grand_record_relu(d: Dictionary, boss: String) -> int:
	var bas := 0
	var haut := 2000
	while haut - bas > 1:
		@warning_ignore("integer_division")
		var milieu := (bas + haut) / 2
		d.aventure.carnet[boss].recolte = milieu
		var suite := Partie.new()
		sans_chance(suite)
		suite.depuis_dict(d)
		if suite.aventure.carnet.carte(1).record_recolte == milieu:
			bas = milieu
		else:
			haut = milieu
	return bas


## Un manque d'un 1/100 000 avec une production énorme : l'attente arrondie ne crédite rien. La couveuse
## doit attendre une fois, puis laisser filer la seconde (avant correction, la boucle ne finissait jamais).
func test_un_manque_infime_ne_bloque_pas_la_couveuse() -> void:
	var p := _neuve()
	for espece: String in p.especes:
		p.ajouter_creature(espece, 20, 0, "capture")
	p.oeufs.assign([{}])
	var cout: Dictionary = p.reglages.couveuse.cout
	for nom: String in cout:
		p.ressources[nom] = float(cout[nom])
	p.ressources.minerai = float(cout.minerai) - 0.00001
	p.avancer(1.0, true)
	p.avancer(1.0, true)
	verifier(not p.oeuf.is_empty(), "l'œuf part dès que le minerai arrive, sans boucle infinie")
