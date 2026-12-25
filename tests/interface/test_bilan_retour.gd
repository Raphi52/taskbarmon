## Partie jetable, horodatage réel et parcours depuis la patte de la bande.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Parcours := preload("res://tests/interface/test_parcours_carnet.gd")
const Panneau := Parcours.Panneau
const Partie := Panneau.Partie
const Onglet := Panneau.Onglet
const Langues := Panneau.Langues
const Jeu := Panneau.Jeu

var parcours := Parcours.new()
var essai := parcours.essai
var depart := Partie.new()


func _init() -> void:
	depart.hasard.seed = 7
	DepartTrio.nouvelle(depart)


func _charger(absence: float) -> void:
	var racine := (Engine.get_main_loop() as SceneTree).root
	essai.fenetre_initiale = Rect2i(racine.position, racine.size)
	essai.taille_logique = racine.content_scale_size
	essai.original = ProjectSettings.get_setting(Jeu.REGLAGE_SAUVEGARDE)
	essai.chemin = "user://tests/retour-%d" % Time.get_ticks_usec()
	var chemin := essai.chemin.path_join("partie.json")
	ProjectSettings.set_setting(Jeu.REGLAGE_SAUVEGARDE, chemin)
	if absence != 0:
		verifier(depart.sauvegarder(chemin, Time.get_unix_time_from_system() - absence), "sauvegarde datée")
	essai.bande = load("res://scenes/bande.tscn").instantiate()
	racine.add_child(essai.bande)
	DepartTrio.completer(essai.bande.get_node("Jeu").partie)
	essai.jeu = essai.bande.get_node("Jeu")
	essai.ui = essai.bande.get_node("Interface")
	essai.ui.demarrage.executeur = func(_args: PackedStringArray) -> int: return 1
	essai._vue("aventure")
	verifier(not essai.ui.panneau_ouvert(), "aucune fenêtre au lancement")


func _fin() -> void:
	parcours._fin()
	echecs.append_array(parcours.echecs)


func test_trente_heures_puis_sept_secondes_en_aventure() -> void:
	# Garantir la production des quatre ressources sans dépendre de l'espèce des éclosions.
	depart.ajouter_creature("baobo", 1, 0, "capture")
	_charger(30 * 3600)
	var jeu := essai.jeu
	var p := jeu.partie
	var b := jeu.bilan_retour.duplicate(true)
	verifier_egal(b.secondes, 28800.0, "30 h d'absence, 8 h créditées")
	verifier_egal(p.aventure.vers_dict(), depart.aventure.vers_dict(), "aucun boss, record ni tampon")
	verifier_egal(p.creatures.size(), depart.creatures.size() + b.naissances, "naissances réelles")
	verifier(b.naissances > 0, "au moins une naissance sur la sauvegarde datée")
	for c: Dictionary in p.creatures:
		verifier(not c.boss and c.variante == 0, "aucun boss ni rare")
	verifier_egal(jeu._service.tirages_demandes, 0, "aucun tirage")
	# Les Essences de biome ne s'obtiennent qu'en aventure, jamais pendant l'absence.
	for poste: Dictionary in p.postes():
		var id: String = poste.ressource
		verifier(b.gains[id] > 0.0, "gain à afficher avec le signe + pour " + id)
		verifier_egal(b.gains[id], p.ressources[id] - depart.ressources[id], "variation réelle " + id)
	jeu._process(7.0)
	verifier(essai.ui._retour_a_lire and not essai.ui.panneau_ouvert(), "signal sans fenêtre après six secondes")
	var etat := p.vers_dict()
	var hasard := p.hasard.state
	parcours._ouvrir()
	var v := parcours.vue
	verifier(v._repere_retour.is_visible_in_tree(), "Ressources signalé depuis Adventure")
	parcours._clic(v._boutons_onglets[Onglet.RESSOURCES])
	verifier(v.bilan_retour.is_visible_in_tree(), "reçu encore visible dans Ressources après sept secondes")
	verifier(not v._repere_retour.visible and not essai.ui._retour_a_lire, "les deux repères s'éteignent")
	for code: String in Langues.CODES:
		parcours._clic(v._boutons_onglets[Onglet.REGLAGES])
		parcours._clic(v._boutons_langues[code])
		parcours._clic(v._boutons_onglets[Onglet.RESSOURCES])
		var recu := v.bilan_retour
		verifier_egal(TranslationServer.get_locale(), code, "langue appliquée")
		verifier_egal(recu._titre.text, Langues.texte("RETOUR_TITRE"), "titre traduit")
		var huit := Langues.texte("RETOUR_HEURES", [8])
		verifier_egal(recu._duree.text, Langues.texte("RETOUR_PLAFOND", [huit]), "durée créditée et plafond")
		verifier_egal(recu._naissances.text, Langues.texte("RETOUR_NAISSANCES", [b.naissances]), "éclosions")
		# Les stocks du village affichés au retour ; les Essences de biome ne s'y montrent pas.
		for id: String in recu._ressources:
			verifier_egal(recu._variations[id].text, "+" + Panneau.FicheMon.Village.stock(b.gains[id]), "net " + id)
			verifier_egal(v._lignes_ressources[id].quantite.text, Panneau.FicheMon.Village.stock(p.ressources[id]), "stock " + id)
		verifier(not recu._conseil.get_rect().intersects(recu.action.get_rect()), "conseil lisible " + code)
		verifier(recu.get_global_rect().encloses(recu.action.get_global_rect()), "bouton dans la feuille")
	parcours._clic(v._fermer)
	parcours._ouvrir()
	v = parcours.vue
	verifier(v._repere_retour == null, "pas de rappel à la réouverture")
	parcours._clic(v._boutons_onglets[Onglet.RESSOURCES])
	verifier(v.bilan_retour.is_visible_in_tree(), "reçu accessible à la réouverture")
	verifier_egal(jeu.bilan_retour, b, "même reçu")
	verifier_egal(p.vers_dict(), etat, "aucun second crédit, aucune nouvelle naissance")
	verifier_egal(p.hasard.state, hasard, "aucun tirage à la consultation")
	_fin()


func test_debits_de_couveuse_et_acces_au_carnet_sans_achat_possible() -> void:
	for id: String in depart.reglages.couveuse.cout:
		depart.ressources[id] = float(depart.reglages.couveuse.cout[id])
	_charger(90)
	parcours._ouvrir()
	var v := parcours.vue
	parcours._clic(v._boutons_onglets[Onglet.RESSOURCES])
	var recu := v.bilan_retour
	var p := essai.jeu.partie
	verifier(not p.oeuf.is_empty() and recu._duree.text.contains("1 min"), "couveuse démarrée, courte absence")
	for id: String in depart.reglages.couveuse.cout:
		var net: float = p.ressources[id] - depart.ressources[id]
		verifier(net < 0, "le coût dépasse la production " + id)
		verifier_egal(recu._variations[id].text, Panneau.FicheMon.Village.stock(net), "débit " + id)
	verifier_egal(recu._variations.plats.text, "0", "pas de gain inventé")
	verifier_egal(recu._ressources.plats.text, Langues.ressource("plats"), "zéro ne signifie pas plein")
	verifier_egal(recu.poste, "", "aucune fausse offre")
	var avant := p.vers_dict()
	parcours._clic(recu.action)
	verifier(v.expedition.carnet.is_visible_in_tree(), "le carnet est consultable")
	verifier_egal(p.vers_dict(), avant, "consulter le carnet ne change pas la partie")
	_fin()


func test_stocks_pleins_et_amelioration_reelle_sans_recalcul_du_recu() -> void:
	for id: String in depart.ressources:
		depart.ressources[id] = depart.reglages.plafond_stock
	_charger(30 * 3600)
	essai.ui.reglages.objectif = "atelier"
	parcours._ouvrir()
	var v := parcours.vue
	var p := essai.jeu.partie
	var avant := p.vers_dict()
	parcours._clic(v._boutons_onglets[Onglet.RESSOURCES])
	var recu := v.bilan_retour
	for id: String in recu._ressources:
		verifier_egal(recu._ressources[id].text, Langues.texte("GAIN_PLEIN", [Langues.ressource(id)]), "plein " + id)
		verifier_egal(recu._variations[id].text, "0", "aucun gain fictif " + id)
	verifier_egal(recu.poste, "atelier", "priorité au bâtiment suivi")
	parcours._clic(recu.action)
	var village := v.fiche_mon.village
	var achat: Button = village.lignes.atelier.hausse
	verifier(village.is_visible_in_tree() and not achat.disabled and village.objectif == "atelier", "offre achetable")
	verifier_egal(p.vers_dict(), avant, "seul le joueur achète")
	parcours._clic(achat)
	parcours._clic(v._boutons_onglets[Onglet.RESSOURCES])
	verifier(p.ressources.outils < depart.ressources.outils, "le stock présent a baissé")
	verifier_egal(recu._ressources.outils.text, Langues.texte("GAIN_PLEIN", [Langues.ressource("outils")]), "plein au retour")
	verifier_egal(recu._variations.outils.text, "0", "l'achat n'est pas imputé à l'absence")
	verifier(p.ameliorer("atelier"), "palier suivant payé")
	p.village.niveaux.atelier = p.village.niveau_max()
	v._process(1.0)
	verifier_egal(recu.poste, "mine", "conseil actualisé, aucun achat proposé au niveau maximal")
	verifier_egal(essai.ui.reglages.objectif, "atelier", "conseil sans changer l'objectif suivi")
	_fin()


func test_plafonds_au_retour_selon_la_ressource_et_le_niveau() -> void:
	var jeu := Jeu.new()
	jeu.partie = depart
	depart.activer_maitrise_auto(true)
	depart.ressources.essence_souterrains = depart.reglages.plafond_stock
	depart.ressources.essence_rivages = depart.reglages.plafond_stock - 0.25
	for cas: Array in [[1, 10000.0, true], [2, 10000.0, false], [2, 11500.0, true], [3, 11500.0, false]]:
		depart.village.niveaux.mine = cas[0]
		depart.ressources.minerai = cas[1]
		jeu._montrer_bilan(depart.simuler_hors_ligne(10))
		var bilan := jeu.bilan_retour
		var contexte := "mine niveau %d, stock %d" % [cas[0], cas[1]]
		verifier_egal(depart.ressources.minerai, cas[1], "même stock après conversion · " + contexte)
		verifier(bilan.maitrise.verse > 0, "trop-plein converti · " + contexte)
		verifier_egal("minerai" in bilan.pleins, cas[2], contexte)
		verifier("essence_souterrains" in bilan.pleins and "essence_rivages" not in bilan.pleins,
			"les essences gardent le plafond de base · " + contexte)
		var recu := Panneau.BilanRetour.new(depart, bilan)
		recu.traduire()
		var minerai := Langues.ressource("minerai")
		verifier_egal(recu._ressources.minerai.text, Langues.texte("GAIN_PLEIN", [minerai]) if cas[2] else minerai, contexte)
		recu.free()
	jeu.free()


func test_derniere_fraction_creditee_sans_arrondir_a_zero() -> void:
	depart.ressources.minerai = depart.reglages.plafond_stock - 0.004
	_charger(10)
	parcours._ouvrir()
	var v := parcours.vue
	parcours._clic(v._boutons_onglets[Onglet.RESSOURCES])
	var recu := v.bilan_retour
	verifier_egal(recu._ressources.minerai.text, Langues.texte("GAIN_PLEIN", [Langues.ressource("minerai")]), "plein au retour")
	verifier_egal(recu._variations.minerai.text, "+0.004", "seule la place libre est créditée")
	_fin()


func test_premier_lancement_sans_recu_ni_signal() -> void:
	_charger(0)
	parcours._ouvrir()
	var v := parcours.vue
	# Au premier lancement, cet onglet n'est pas encore dans la barre : le guide de poche y mène.
	parcours._clic(v._aide)
	parcours._clic(v._guide.ressources)
	verifier_egal(v.onglet, Onglet.RESSOURCES, "le guide ouvre Ressources")
	verifier(essai.jeu.bilan_retour.is_empty() and v.bilan_retour == null, "page initiale sans fausse absence")
	verifier(not essai.ui._retour_a_lire and v._repere_retour == null, "aucun repère")
	parcours._clic(v._boutons_onglets[Onglet.REGLAGES])
	var son := essai.ui.reglages.son
	parcours._clic(v._case_son)
	verifier_egal(essai.ui.reglages.son, not son, "réglages cliquables")
	_fin()


func test_horloge_en_arriere_sans_recu() -> void:
	_charger(-3600)
	verifier(essai.jeu.bilan_retour.is_empty() and not essai.ui._retour_a_lire, "aucune durée créditée")
	_fin()
