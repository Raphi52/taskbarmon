## Même souris que pour le glisser-déposer. Inclure les deux boutons sous la liste.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Village := preload("res://tests/interface/test_village.gd")
const Panneau := preload("res://scripts/interface/panneau.gd")
const Bande := preload("res://scripts/bande.gd")
const Interface := preload("res://scripts/interface/interface.gd")
const Apercu := preload("res://scripts/interface/apercu_panneau.gd")


func test_apercu_montre_la_vue_demandee() -> void:
	Panneau.Langues.charger_traductions()
	var cas := Village.new()
	cas._monter()
	var vue := cas.panneau
	for nom: String in Panneau.Onglet.keys():
		var id: int = Panneau.Onglet[nom]
		verifier(Apercu.montrer_vue(vue, nom.to_lower()), "aperçu reconnu " + nom)
		verifier(vue.onglet == id and vue._pages[id].is_visible_in_tree() and not vue.aventure.visible,
			"aperçu actif " + nom)
		verifier(Apercu.montrer_vue(vue, "aventure") and vue.aventure.is_visible_in_tree(), "retour au direct")
	for ecran: String in Apercu.ECRANS:
		verifier(Apercu.montrer_vue(vue, "aventure") and Apercu.montrer_vue(vue, ecran), "écran reconnu " + ecran)
		var ouverts := {"fiche": vue.fiche_mon._commerce, "competences": vue.fiche_mon.arbre, "menu": vue.fiche_mon.menu,
			"duels": vue.duels, "carnet": vue.expedition.carnet, "succes": vue.expedition.succes, "guide": vue._guide,
			"licences": vue._notices}
		verifier(ouverts[ecran] != null and ouverts[ecran].is_visible_in_tree(), "écran ouvert " + ecran)
	verifier(not Apercu.montrer_vue(vue, "absent"), "un onglet inconnu ne valide pas une capture")
	cas._demonter()


func test_apercu_accepte_toutes_les_pages_et_les_langues() -> void:
	var vues := Apercu.liste("tout", Apercu.noms_des_vues())
	var langues := Apercu.liste("tout", Panneau.Langues.CODES)
	verifier(vues.size() == Panneau.Onglet.size() + 3 + Apercu.ECRANS.size(), "dix pages, combinateur, nurserie et les écrans qu'elles ouvrent : %s" % [vues])
	verifier(langues.size() == 3, "les trois langues")
	verifier(Apercu.erreur_de_demande(vues, langues, "C:/x/page.png").is_empty(), "la série complète est acceptée")
	verifier(Apercu.liste("village, collection,village", vues) == (["village", "collection"] as Array[String]), "liste sans doublon")
	verifier(Apercu.fichier_de_vue("C:/x/page.png", "village", "zh_CN") == "C:/x/page-village-zh_CN.png", "un fichier par vue")
	var une: Array[String] = ["village"]
	var absente: Array[String] = ["absent"]
	verifier(not Apercu.erreur_de_demande(absente, langues, "C:/x/page.png").is_empty(), "onglet inconnu refusé")
	verifier(not Apercu.erreur_de_demande(une, absente, "C:/x/page.png").is_empty(), "langue inconnue refusée")
	verifier(not Apercu.erreur_de_demande(vues, langues, "").is_empty(), "une série sans --png est refusée")
	verifier(Apercu.erreur_de_demande(une, ["fr"] as Array[String], "").is_empty(), "une seule vue s'ouvre sans --png")


func test_reglages_accessibles_par_tab_et_retour_des_licences() -> void:
	Panneau.Langues.charger_traductions()
	var cas := Village.new()
	cas._monter()
	var vue := cas.panneau
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.REGLAGES])
	var attendus: Array = vue._vues.duplicate()
	attendus.append_array([vue._case_dessus, vue._case_son, vue._case_masquer, vue._case_flashs])
	attendus.append_array(vue._boutons_langues.values())
	vue._licences.grab_focus()
	for i: int in 18:
		_touche_collection(cas, KEY_TAB)
		var actif := cas.vue.gui_get_focus_owner()
		if actif is BaseButton:
			verifier(not actif.disabled, "Tab évite les options indisponibles")
		if actif in attendus:
			attendus.erase(actif)
			verifier(actif.get_theme_stylebox("focus") is StyleBoxFlat, "repère visible du réglage")
		if actif == vue._case_son and not vue.reglages.son:
			_touche_collection(cas, KEY_SPACE)
		if actif == vue._licences:
			break
	verifier_egal(attendus.size(), 0, "réglages inaccessibles avec Tab")
	verifier(vue.reglages.son, "Espace active le son")
	cas._cliquer(vue._licences)
	verifier(vue._notices.is_visible_in_tree() and vue._notices.has_focus(), "licences au clavier")
	verifier(vue._notices.get_v_scroll_bar().get_combined_minimum_size().x > 0, "barre de lecture des licences")
	_touche_collection(cas, KEY_ESCAPE)
	verifier(vue._options.is_visible_in_tree() and vue._licences.has_focus(), "retour aux options")
	vue.reglages.vue = "grand"
	vue.rafraichir()
	verifier(vue._case_dessus.disabled and vue._case_dessus.button_pressed,
		"le grand format se place toujours au-dessus de la barre")
	var poignees := Panneau.Langues.texte("BANDE_AIDE")
	verifier(not vue._aide_bande.text.contains(poignees), "aucune poignée sur la bande en grand format")
	vue.reglages.vue = "aventure"
	vue.rafraichir()
	verifier(not vue._case_dessus.disabled and not vue._case_dessus.button_pressed, "placement compact conservé")
	cas._cliquer(vue._case_masquer)
	verifier(not vue._aide_bande.text.contains(poignees), "aucune poignée lorsque la bande est masquée")
	cas._cliquer(vue._case_masquer)
	verifier(vue._aide_bande.text.contains(poignees), "les poignées sont disponibles au retour de la bande")
	cas._demonter()


func test_tab_saute_les_actions_impossibles_du_village() -> void:
	Panneau.Langues.charger_traductions()
	var cas := Village.new()
	cas._monter()
	var vue := cas.panneau
	var fiche := vue.fiche_mon
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.VILLAGE])
	fiche.propriete.grab_focus()
	for i: int in 40:
		_touche_collection(cas, KEY_TAB)
		var actif := cas.vue.gui_get_focus_owner() as BaseButton
		if actif == fiche.propriete:
			break
		if actif != null:
			verifier(not actif.disabled, "Tab sur une action indisponible " + actif.text)
	verifier(fiche.propriete.has_focus(), "tour complet")
	cas._demonter()


func test_retour_depuis_le_guide_les_competences_et_la_propriete() -> void:
	Panneau.Langues.charger_traductions()
	var cas := Village.new()
	cas._monter()
	var vue := cas.panneau
	var fiche := vue.fiche_mon
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.VILLAGE])
	cas._cliquer(fiche.competences)
	_touche_collection(cas, KEY_F1)
	_touche_collection(cas, KEY_ESCAPE)
	verifier(fiche.arbre != null and fiche.arbre.is_visible_in_tree(), "le guide préserve les compétences")
	_touche_collection(cas, KEY_ESCAPE)
	verifier(fiche.village.is_visible_in_tree() and fiche.competences.has_focus(), "Échap revient au village")
	cas._cliquer(fiche.propriete)
	verifier(fiche._commerce.is_visible_in_tree(), "détails de propriété")
	_touche_collection(cas, KEY_BACKSPACE)
	verifier(fiche.village.is_visible_in_tree() and fiche.propriete.has_focus(), "retour depuis la propriété")
	cas._demonter()


func test_raccourci_expedition_depuis_equipe_ouvre_la_preparation() -> void:
	Panneau.Langues.charger_traductions()
	var cas := Village.new()
	cas._monter()
	var vue := cas.panneau
	vue._ouvrir_carnet(1)
	cas._disposer(vue)
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.EQUIPE])
	cas._cliquer(vue.mon_equipe._boutons.expedition)
	verifier(vue.expedition._preparation.is_visible_in_tree(), "Expédition depuis l'équipe retrouve la préparation")
	cas._demonter()


## Refaire ses quarante cartes à chaque onglet ouvert et à chaque naissance ralentissait toutes les autres pages.
func test_la_collection_fermee_attend_son_ouverture_pour_se_refaire() -> void:
	var cas := Village.new()
	cas._monter()
	var vue := cas.panneau
	vue.montrer_onglet(Panneau.Onglet.COLLECTION)
	var espece: String = vue.collection.ids().filter(func(id: String) -> bool: return not vue.collection.est_obtenue(id))[0]
	var cartes := vue._grille.get_children()
	for page: int in [Panneau.Onglet.VILLAGE, Panneau.Onglet.INVENTAIRE]:
		vue.montrer_onglet(page)
	var mon := cas.p.ajouter_creature(espece, 1, 0, "oeuf")
	verifier_egal(vue._grille.get_children(), cartes, "page fermée : aucune carte refaite")
	vue.montrer_onglet(Panneau.Onglet.COLLECTION)
	verifier_egal((vue._grille.get_node("Carte_" + espece) as Panneau.Carte).uid, mon.uid, "page rouverte : le nouveau Mon est là")
	cas._demonter()


func test_duel_dans_la_grille_generale_garde_le_clavier_et_le_defilement() -> void:
	var cas := Village.new()
	cas._monter()
	var vue := cas.panneau
	var espece: String = vue.collection.ids()[12]
	var uid: int = cas.p.ajouter_creature(espece, 4, 0, "capture").uid
	for i: int in 3:
		cas.p.ajouter_creature(espece, 5, 0, "capture")
	var defilement := vue._grille.get_parent() as ScrollContainer
	for mode: Panneau.Vue in [Panneau.Vue.COMBINATEUR, Panneau.Vue.NURSERIE]:
		vue.montrer_collection(mode)
		cas._disposer(vue)
		var carte := vue._grille.get_node("Carte_" + espece) as Panneau.Carte
		carte.grab_focus()
		defilement.scroll_vertical = 250
		var nombre := carte.nombre
		for duel: bool in [true, false]:
			cas.p.en_duel = func(id: int) -> bool: return duel and id == uid
			vue._process(1.1)
			cas._disposer(vue)
			carte = vue._grille.get_node("Carte_" + espece) as Panneau.Carte
			verifier_egal(carte.nombre, nombre - int(duel), "le compteur suit le duel en vitrine")
			verifier(carte.has_focus() and vue._active == carte, "l'espèce encore accessible garde le clavier")
			verifier_egal(defilement.scroll_vertical, 250, "la vitrine reste sur la même ligne")
	cas._demonter()


func test_duel_dans_une_longue_pile_garde_le_clavier_et_le_defilement() -> void:
	var cas := Village.new()
	cas._monter()
	var vue := cas.panneau
	var ids: Array[int] = []
	for i: int in 20:
		ids.append(cas.p.ajouter_creature("ratelou", 4, 0, "capture").uid)
	var defilement := vue._grille.get_parent() as ScrollContainer
	for mode: Panneau.Vue in [Panneau.Vue.COMBINATEUR, Panneau.Vue.NURSERIE]:
		vue.montrer_collection(mode)
		cas._disposer(vue)
		cas._cliquer(vue._grille.get_node("Carte_ratelou"))
		cas._disposer(vue)
		var cible := "Carte_%d" % ids[11]
		var voisine := "Carte_%d" % ids[12]
		defilement.scroll_vertical = 400
		cas._disposer(vue)
		cas._cliquer(vue._grille.get_node(cible))
		cas._cliquer(vue._grille.get_node(voisine))
		var y := defilement.scroll_vertical
		verifier(y > 0 and vue._machine.choix.has(ids[11]) and vue._machine.choix.has(ids[12]), "deux choix après défilement")
		for duel: bool in [true, false]:
			cas.p.en_duel = func(uid: int) -> bool: return duel and uid == ids[11]
			vue._process(1.1)
			cas._disposer(vue)
			var carte := vue._grille.get_node(cible) as Panneau.Carte
			var gardee := vue._grille.get_node(voisine) as Panneau.Carte
			verifier(gardee.has_focus() and gardee.choisie and vue._machine.choix.has(ids[12]), "clavier et sélection conservés")
			verifier_egal(defilement.scroll_vertical, y, "même position après le changement de disponibilité")
			verifier(not carte.choisie and not vue._machine.choix.has(ids[11]), "le Mon retiré ne revient pas tout seul")
			verifier_egal(carte.refus, "duel" if duel else "", "refus de l'exemplaire")
			verifier_egal(carte.focus_mode, Control.FOCUS_NONE if duel else Control.FOCUS_ALL, "clavier selon disponibilité")
			var raison := Panneau.Langues.texte("COMBI_DUEL")
			verifier_egal(carte.niveau.text, raison if duel else carte.detail, "raison puis retour du niveau")
			verifier_egal(carte.tooltip_text.contains(raison), duel, "l'infobulle suit le refus")
			var id := carte.get_instance_id()
			vue._process(1.1)
			verifier_egal(vue._grille.get_node(cible).get_instance_id(), id, "aucun remplacement sans changement")
			cas._cliquer(carte)
			verifier_egal(vue._machine.choix.has(ids[11]), not duel, "clic refusé puis accepté")
		cas.p.en_duel = Callable()
		cas._cliquer(vue._retour_collection)
	verifier_egal(ids.filter(func(uid: int) -> bool: return not cas.p.trouver(uid).is_empty()).size(), 20, "aucun Mon consommé")
	cas._demonter()


func test_collection_clavier_entre_dans_la_pile_et_retrouve_le_meme_mon() -> void:
	Panneau.Langues.charger_traductions()
	var cas := Village.new()
	cas._monter()
	var vue := cas.panneau
	var mon := cas.p.ajouter_creature("bouloche", 4, 0, "capture")
	cas._disposer(vue)
	vue._grille.get_node("Carte_bouloche").grab_focus()
	_touche_collection(cas, KEY_ENTER)
	verifier_egal(vue._pile, "bouloche", "Entrée ouvre la pile")
	verifier(vue._active.has_focus(), "le premier Mon reçoit le clavier")
	var cible := vue._grille.get_node("Carte_%d" % mon.uid) as Control
	cible.grab_focus()
	cas.p.ajouter_creature("bouloche", 1, 0, "capture")
	cas._disposer(vue)
	verifier(vue._active.uid == mon.uid and vue._active.has_focus(), "une arrivée conserve le choix au clavier")
	var voisine := vue._grille.get_child(0) as Control
	cas._bouger(voisine.get_global_rect().get_center())
	verifier(vue._active == voisine, "survol d'un autre portrait")
	cas.p.ajouter_creature("patatou", 1, 0, "capture")
	cas._disposer(vue)
	verifier(vue._grille.get_node("Carte_%d" % mon.uid).has_focus(), "le survol ne perd pas le choix au clavier")
	_touche_collection(cas, KEY_ESCAPE)
	verifier(vue._pile.is_empty() and vue._active.has_focus() and vue._active.fiche.id == "bouloche",
		"Échap retrouve la même espèce dans la collection")
	_touche_collection(cas, KEY_ENTER)
	_touche_collection(cas, KEY_F1)
	cas.p.ajouter_creature("patatou", 1, 0, "capture")
	cas._disposer(vue)
	_touche_collection(cas, KEY_BACKSPACE)
	verifier(not vue._guide.visible and vue._pile == "bouloche" and vue._active.has_focus(),
		"Retour arrière quitte le guide sans fermer la pile en dessous")
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.ATELIER])
	var bouton := vue.atelier.boutons.brassard as Button
	bouton.grab_focus()
	cas.p.ajouter_creature("bouloche", 1, 0, "capture")
	verifier(bouton.has_focus(), "une naissance ne prend pas le clavier à la fabrication")
	cas._demonter()


func _touche_collection(cas: Village, code: Key) -> void:
	for appui: bool in [true, false]:
		var evt := InputEventKey.new()
		evt.keycode = code
		evt.pressed = appui
		cas.vue.push_input(evt, true)
	cas._disposer(cas.panneau)


func test_guide_au_clavier_et_a_la_souris_dans_les_trois_langues() -> void:
	Panneau.Langues.charger_traductions()
	var avant := TranslationServer.get_locale()
	var cas := Village.new()
	cas._monter()
	var vue := cas.panneau
	var etat := cas.p.vers_dict()
	for langue: String in Panneau.Langues.CODES:
		Panneau.Langues.choisir(langue)
		cas._cliquer(vue._direct)
		cas._cliquer(vue._aide)
		var guide := vue._guide
		verifier(guide != null and guide.is_visible_in_tree(), "clic sur le point d'interrogation " + langue)
		if guide == null:
			break
		verifier(guide.carnet.has_focus(), "le premier objectif reçoit le clavier")
		for i: int in 3:
			var texte := guide._aides[i]
			verifier(texte.get_global_rect().end.y <= guide._progres[i].get_global_rect().position.y,
				"conseil entier au-dessus du progrès " + langue)
		cas._cliquer(guide.village)
		verifier(vue.fiche_mon.village.is_visible_in_tree(), "accès au village")
		_touche_collection(cas, KEY_F1)
		cas._cliquer(guide.ressources)
		verifier(vue._oeuf.is_visible_in_tree(), "accès à la couveuse")
		_touche_collection(cas, KEY_F1)
		_touche_collection(cas, KEY_ESCAPE)
		verifier(not guide.visible and vue._oeuf.is_visible_in_tree(), "Échap revient à la page d'origine")
		cas._cliquer(vue._aide)
		cas._cliquer(guide.carnet)
		verifier(vue.expedition.carnet != null and vue.expedition.carnet.is_visible_in_tree(), "carnet ouvert")
		verifier_egal(cas.p.vers_dict(), etat, "aucun changement de partie en consultant les objectifs")
	cas._demonter()
	TranslationServer.set_locale(avant)


func test_le_guide_rend_le_clavier_au_mon_choisi() -> void:
	Panneau.Langues.charger_traductions()
	var cas := Village.new()
	cas._monter()
	cas.p.ajouter_creature("bouloche", 1, 0, "capture")
	cas._disposer(cas.panneau)
	var choix := cas.panneau._grille.get_node("Carte_bouloche") as Control
	choix.grab_focus()
	_touche_collection(cas, KEY_F1)
	verifier(cas.panneau._guide.carnet.has_focus(), "le guide reçoit les touches")
	_touche_collection(cas, KEY_ESCAPE)
	verifier(choix.has_focus(), "Échap revient au même portrait")
	_touche_collection(cas, KEY_ENTER)
	verifier_egal(cas.panneau._pile, "bouloche", "Entrée ouvre la pile après le guide")
	cas._demonter()


func test_le_guide_suit_la_carte_le_stock_et_le_temps_reel_de_l_oeuf() -> void:
	var avant := TranslationServer.get_locale()
	Panneau.Langues.choisir("fr")
	var p := Panneau.Partie.new()
	DepartTrio.nouvelle(p)
	var guide := Panneau.Guide.new()
	p.ressources.minerai = 11.99
	guide.actualiser(p, "mine")
	verifier(guide._progres[0].text.contains("Carte 1"), "destination du carnet")
	verifier(guide._progres[1].text.contains("11,99"), "le prix est presque atteint")
	p.oeuf = {"espece": "bouloche", "avancement": 0.0, "duree": 10800.0}
	guide.actualiser(p, "mine")
	verifier(guide._aides[2].text.contains("1 h") and guide._aides[2].text.contains("3 h"),
		"les deux durées remplacent le coût déjà payé")
	p.rechauffer_oeuf()
	guide.actualiser(p, "mine")
	verifier(guide._aides[2].text.contains("59 min"), "le coup de pouce retire une minute en jeu")
	for niveau: Dictionary in p.aventure.niveaux:
		p.aventure.boss_vaincus[niveau.boss] = 1
		p.aventure.carnet.enregistrer({"niveau": p.aventure.niveaux.find(niveau) + 1, "espece": niveau.boss,
			"capture": true, "temps_parcours": int(niveau.seuil_secondes), "recolte_parcours": int(niveau.seuil_recolte)})
	for poste: String in p.village.niveaux:
		while not p.village.amelioration(poste).is_empty():
			p.village.niveaux[poste] += 1
	guide.actualiser(p, "mine")
	verifier_egal(guide._aides[0].text, Panneau.Langues.texte("CARNET_COMPLET"), "le voyage est terminé")
	verifier_egal(guide._aides[1].text, Panneau.Langues.texte("VILLAGE_GUIDE"), "plus d'amélioration impossible")
	guide.free()
	TranslationServer.set_locale(avant)


func test_noms_des_langues_avec_le_theme_du_panneau_des_son_premier_affichage() -> void:
	var partie := Panneau.Partie.new()
	DepartTrio.nouvelle(partie)
	var collection := Panneau.Collection.new()
	collection.suivre(partie)
	var panneau := Panneau.new()
	panneau.preparer(partie, collection, Panneau.Reglages.new(), null)
	var chinois := panneau._boutons_langues["zh_CN"] as Button
	verifier_egal(chinois.text, "", "pas de mesure de 简体中文 avant le rattachement au thème")
	var vue := SubViewport.new()
	vue.size = Panneau.TAILLE
	(Engine.get_main_loop() as SceneTree).root.add_child(vue)
	vue.add_child(panneau)
	for code: String in Panneau.Langues.CODES:
		var bouton := panneau._boutons_langues[code] as Button
		verifier_egal(bouton.text, Panneau.Langues.NOMS_NATIFS[code], "libellé natif dès le premier dessin " + code)
	panneau.montrer_onglet(Panneau.Onglet.REGLAGES)
	verifier(chinois.is_visible_in_tree() and not chinois.disabled, "sélecteur de chinois accessible")
	vue.free()


func test_le_carnet_prepare_les_lettres_avant_son_premier_dessin() -> void:
	var partie := Panneau.Partie.new()
	DepartTrio.nouvelle(partie)
	var carnet := Panneau.Expedition.CarnetVoyage.new(partie)
	var vue := SubViewport.new()
	vue.size = Panneau.TAILLE
	(Engine.get_main_loop() as SceneTree).root.add_child(vue)
	vue.add_child(carnet)
	# Une police neuve empêche les autres tests de fournir les lettres du titre.
	var police := (load(Panneau.Langues.CHEMIN_POLICE) as FontFile).duplicate() as FontFile
	var titre := carnet._textes["titre"]
	titre.add_theme_font_override("font", police)
	var taille := titre.get_theme_font_size("font_size")
	var serveur := TextServerManager.get_primary_interface()
	var fonte := police.get_rids()[0]
	var cle := Vector2i(taille, 0)
	var attendu := Panneau.Langues.texte("CARNET_TITRE")
	var lettre := serveur.font_get_glyph_index(fonte, taille, attendu.unicode_at(0), 0)
	verifier(lettre > 0 and lettre not in serveur.font_get_glyph_list(fonte, cle),
		"première lettre du titre absente avant la mise à jour")
	carnet.actualiser(partie.prevoir_cartes(), {}, -1)
	verifier_egal(titre.text, attendu, "titre inchangé")
	verifier(lettre > 0 and lettre in serveur.font_get_glyph_list(fonte, cle),
		"première lettre du carnet prête avant le dessin")
	vue.free()


func test_sept_lignes_au_depart_et_a_la_fin_par_la_molette() -> void:
	var locale := TranslationServer.get_locale()
	Panneau.Langues.charger_traductions()
	var cas := Village.new()
	cas._monter()
	var fiche := cas.panneau.fiche_mon
	for nombre: int in [10, 12]:
		while cas.p.creatures.size() < nombre:
			cas.p.ajouter_creature(cas.p.especes.keys()[cas.p.creatures.size() % 10], 1, 0, "capture")
		for langue: String in Panneau.Langues.CODES:
			Panneau.Langues.choisir(langue)
			var contexte := "%s village × %d" % [langue, nombre]
			cas._cliquer(cas.panneau._boutons_onglets[Panneau.Onglet.VILLAGE])
			var barre := fiche._defilement.get_v_scroll_bar()
			verifier(barre.is_visible_in_tree() and barre.get_combined_minimum_size().x > 0,
				contexte + " barre de défilement visible")
			for debut: int in [1, nombre - 6]:
				_defiler(cas, debut == 1)
				var cadre := fiche._defilement.get_global_rect()
				for id: int in range(debut, debut + 7):
					verifier(cadre.encloses(fiche._boutons[id].get_global_rect()),
						"%s ligne %d coupée dans %d px" % [contexte, id, cadre.size.y])
				var cible := 1 if debut == 1 else nombre
				cas._cliquer(fiche._boutons[cible])
				verifier_egal(fiche.uid, cible, contexte + " sélection")
			cas._cliquer(fiche.propriete)
			verifier(fiche._commerce.is_visible_in_tree() and fiche.statut.text != "", contexte + " propriété")
			verifier(not fiche._defilement.get_global_rect().intersects(fiche._boutons[nombre - 7].get_global_rect()),
				contexte + " pas de huitième ligne coupée dans la fiche")
			cas._cliquer(fiche.propriete)
			verifier(fiche._comparer.is_visible_in_tree(), contexte + " retour")
	cas._demonter()
	TranslationServer.set_locale(locale)


func _defiler(cas: Village, haut: bool) -> void:
	cas._bouger(cas.panneau.fiche_mon._defilement.get_global_rect().get_center())
	for i: int in 6:
		for presse: bool in [true, false]:
			var cran := InputEventMouseButton.new()
			cran.position = cas.souris
			cran.global_position = cas.souris
			cran.button_index = MOUSE_BUTTON_WHEEL_UP if haut else MOUSE_BUTTON_WHEEL_DOWN
			cran.pressed = presse
			cran.factor = 1.0
			cas.vue.push_input(cran, true)
	cas._disposer(cas.panneau)


func test_douze_mons_la_naissance_et_les_clics_de_la_bande() -> void:
	var locale := TranslationServer.get_locale()
	var ancien: String = ProjectSettings.get_setting(Panneau.Jeu.REGLAGE_SAUVEGARDE)
	ProjectSettings.set_setting(Panneau.Jeu.REGLAGE_SAUVEGARDE, "user://tests/bande-%d/partie.json" % Time.get_ticks_usec())
	var bande := (load("res://scenes/bande.tscn") as PackedScene).instantiate() as Bande
	(Engine.get_main_loop() as SceneTree).root.add_child(bande)
	DepartTrio.completer(bande.get_node("Jeu").partie)
	ProjectSettings.set_setting(Panneau.Jeu.REGLAGE_SAUVEGARDE, ancien)
	var jeu := bande.get_node("Jeu") as Panneau.Jeu
	var ui := bande.get_node("Interface") as Interface
	var p := jeu.partie
	verifier(p.choisir_aventuriers([3]), "les deux futurs parents rejoignent les postes")
	for espece: String in ["capioche", "patatou", "baobo", "ornisoc", "tricopaga", "poelpe", "bricolin", "baobo"]:
		p.ajouter_creature(espece, 1, 0, "capture")
	for largeur: int in [1064, 1920]:
		bande._rect_bande = Rect2i(0, 0, largeur, Bande.HAUTEUR)
		bande.place_changee.emit(bande._rect_bande.size)
		if largeur == 1064:
			p.oeuf = {"espece": "capioche", "avancement": 1.0, "duree": 10800.0}
			p.ressources.plats = 2.0
			verifier(p.reproduire(1, 2), "nurserie pendant une incubation automatique")
			p.reproduction.oeuf.restant = 1.0
			jeu._process(1.0)
			var petit := jeu.visuel(12)
			verifier(petit.intervalle_clic().y <= jeu.cadre_couveuse().position.x, "l'œuf voisin reste accessible")
			for image: int in 150:
				for v: Panneau.Jeu.CreatureJeu in jeu._visuels.values():
					if not jeu.affichage.heros.has(v.uid):
						v._process(1.0 / 15)
			verifier(absf(petit.position.x - jeu.centre_du_poste("mine")) < jeu._demi_poste(), "arrivée à la mine")
		for paire: Array in [[1, 4], [4, 12]]:
			var gauche := jeu.visuel(paire[0])
			var droite := jeu.visuel(paire[1])
			verifier(gauche.x_max + gauche.DEMI_LARGEUR * gauche.scale.x <= droite.x_min - droite.DEMI_LARGEUR * droite.scale.x + 0.001,
				"%d : zones des mineurs distinctes même au bout de leur marche" % largeur)
		for langue: String in Panneau.Langues.CODES:
			Panneau.Langues.choisir(langue)
			bande._mettre_a_jour_clics()
			var polygone := bande.get_window().mouse_passthrough_polygon
			var patte := ui.centre_du_bouton()
			for point: Vector2 in [patte, jeu.cadre_couveuse().get_center(), jeu.cadres_stocks()[0].get_center(),
					jeu.affichage.position + jeu.affichage._bouton().get_center()]:
				verifier(Geometry2D.is_point_in_polygon(point, polygone), "%s %d clic %s" % [langue, largeur, point])
			var libres := 0
			for x: int in largeur:
				if not Geometry2D.is_point_in_polygon(Vector2(x + 0.5, 32), polygone):
					libres += 1
			print("CLICS %s %d : %d colonnes traversantes" % [langue, largeur, libres])
			verifier(libres > 0, "espaces libres entre les commandes")
			verifier(not Geometry2D.is_point_in_polygon(Vector2(jeu.affichage.position.x - 12, 32), polygone),
				"espace traversant entre la couveuse et l'aventure")
			var clic := InputEventMouseButton.new()
			clic.position = patte
			clic.button_index = MOUSE_BUTTON_LEFT
			clic.pressed = true
			bande.get_viewport().push_input(clic, true)
			verifier(ui.panneau_ouvert(), "patte cliquable")
			ui.fermer_panneau()
		ui.reglages.bande_masquee = true
		ui._appliquer_bande_masquee()
		bande._mettre_a_jour_clics()
		verifier_egal(bande.get_window().mouse_passthrough_polygon,
			Bande.polygone_clics(ui.intervalles_clic(), largeur, Bande.HAUTEUR, Bande.GRILLE_CLIC),
			"mode discret, seule la patte conserve les clics")
		ui.reglages.bande_masquee = false
		ui._appliquer_bande_masquee()
	bande.free()
	TranslationServer.set_locale(locale)


## Onglet Ressources (Économie, Option D) : stock sur plafond, débit net des brûleurs, Essences, deux couveuses,
## Festin et Surchauffe. Les cadres tiennent dans la page, sans se chevaucher, dans les trois langues.
func test_ressources_plafond_debit_net_essences_couveuses_et_carburant() -> void:
	var langue := TranslationServer.get_locale()
	Panneau.Langues.charger_traductions()
	var cas := Village.new()
	cas._monter()
	var vue := cas.panneau
	var p := cas.p
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.RESSOURCES])
	verifier_egal(vue.essences.size(), 3, "les trois Essences de biome")
	p.ressources["essence_rivages"] = 7.0
	vue._remplir_ressources()
	verifier_egal(vue.essences.essence_rivages.text, "7", "stock d'Essence")
	verifier(vue.essences.essence_rivages.tooltip_text.contains(Panneau.Langues.texte("RESSOURCES_LIEES")), "liée au compte")
	var minerai: Dictionary = vue._lignes_ressources.minerai
	verifier_egal(minerai.plafond.text, Panneau.Langues.texte("RESSOURCES_PLAFOND", [roundi(p.plafond_ressource("minerai"))]),
		"plafond dynamique")
	# Festin : un clic l'allume ; sans plats, il attend (« en pause ») ; avec des plats, il brûle et le débit net baisse.
	p.ressources.plats = 0.0
	vue._remplir_ressources()
	verifier(not p.carburant.festin, "Festin éteint au départ")
	cas._cliquer(vue.festin)
	verifier(p.carburant.festin and vue.festin.button_pressed, "Festin allumé")
	verifier_egal(vue.etat_festin.text, Panneau.Langues.texte("CARBURANT_PAUSE"), "en pause sans plats")
	p.ressources.plats = 500.0
	vue._remplir_ressources()
	var brule: float = p.consommation_par_heure().get("plats", 0.0)
	verifier(brule > 0.0 and vue.etat_festin.text.contains(str(roundi(brule))), "débit de plats affiché")
	var net: float = p.revenus().cuisine - brule
	var cle := "RESSOURCES_PAR_HEURE" if net >= 0.0 else "RESSOURCES_PERTE_HEURE"
	verifier_egal(vue._lignes_ressources.plats.rythme.text, Panneau.Langues.texte(cle, [absf(net)]), "débit net des plats")
	# Surchauffe : ×3 choisi d'un clic, un seul bouton enfoncé, coût par œuf affiché.
	cas._cliquer(vue.surchauffes[2])
	verifier_egal(p.carburant.surchauffe, 3, "surchauffe ×3")
	verifier_egal(vue.surchauffes.map(func(b: Button) -> bool: return b.button_pressed), [false, false, true], "un seul choix")
	verifier_egal(vue._etat_surchauffe.text, Panneau.Langues.texte("CARBURANT_PAR_OEUF"), "débit par œuf")
	cas._cliquer(vue.surchauffes[0])
	verifier_egal(vue._etat_surchauffe.text, Panneau.Langues.texte("CARBURANT_GRATUIT"), "×1 gratuit")
	# Deuxième couveuse : verrouillée et refusée sans le palier, puis ouverte d'un clic.
	verifier(vue.debloquer_couveuse.is_visible_in_tree() and not vue.couveuses[1].etat.visible, "place 2 verrouillée")
	var cout := p.cout_couveuse_2()
	for r: String in cout:
		p.ressources[r] = 0.0
	vue._remplir_ressources()
	verifier(vue.debloquer_couveuse.disabled, "trop cher sans le palier")
	for r: String in cout:
		p.ressources[r] = float(cout[r])
	vue._remplir_ressources()
	cas._disposer(vue)
	cas._cliquer(vue.debloquer_couveuse)
	verifier_egal(p.places_couveuse(), 2, "deux couveuses")
	verifier(not vue.debloquer_couveuse.visible and vue.couveuses[1].etat.is_visible_in_tree(), "place 2 ouverte")
	for code: String in Panneau.Langues.CODES:
		Panneau.Langues.choisir(code)
		cas._disposer(vue)
		var page: Rect2 = vue._pages[Panneau.Onglet.RESSOURCES].get_global_rect()
		var cadres: Array[Rect2] = []
		for ligne: Dictionary in vue._lignes_ressources.values():
			cadres.append((ligne.nom as Control).get_parent().get_parent().get_global_rect())
		for cle_bloc: String in ["RESSOURCES_ESSENCES", "RESSOURCES_COUVEUSES", "CARBURANT_TITRE"]:
			var bloc := vue._pages[Panneau.Onglet.RESSOURCES].find_child(cle_bloc, true, false) as Control
			verifier(bloc.get_combined_minimum_size().x <= bloc.size.x + 0.5, "%s sans débordement en %s" % [cle_bloc, code])
			cadres.append(bloc.get_global_rect())
		for i: int in cadres.size():
			verifier(page.encloses(cadres[i]), "cadre %d dans la page en %s" % [i, code])
			for j: int in range(i + 1, cadres.size()):
				verifier(not cadres[i].intersects(cadres[j]), "cadres %d et %d séparés en %s" % [i, j, code])
	cas._demonter()
	Panneau.Langues.choisir(langue)


## Expédition et Aventure : biome et Essence de chaque carte, ligne discrète du dernier butin de boss.
func test_expedition_biome_de_la_carte_et_dernier_butin() -> void:
	var langue := TranslationServer.get_locale()
	Panneau.Langues.charger_traductions()
	var cas := Village.new()
	cas._monter()
	var vue := cas.panneau
	var p := cas.p
	vue.montrer_onglet(Panneau.Onglet.EXPEDITION)
	cas._disposer(vue)
	var e := vue.expedition
	for n: int in [1, 5, 10]:
		e._choisir_carte(n)
		verifier_egal(e._nom_biome.text, Panneau.Langues.texte("BIOME_" + p.aventure.biome(n).to_upper()), "biome de la carte %d" % n)
		verifier(e.biome.tooltip_text.contains(Panneau.Langues.ressource(p.aventure.essence_de_carte(n))), "Essence %d" % n)
		verifier(e._essence.texture != null, "icône de l'Essence %d" % n)
	verifier(not e._textes.butin.visible, "pas de butin avant le premier")
	var piece: int = p.atelier.ajouter_piece("gants", 2)
	p.butin_obtenu.emit({"carte": 1, "biome": "souterrains", "type": "boss", "essence": "essence_souterrains",
		"essences": 3, "palier": 1, "qualite": 2, "recette": "gants", "piece": piece})
	verifier(e._textes.butin.is_visible_in_tree(), "bannière du dernier butin")
	verifier(e._textes.butin.text.contains("+3 " + Panneau.Langues.ressource("essence_souterrains"))
		and e._textes.butin.text.contains(Panneau.Objets.nom("gants")), "Essence et pièce du boss")
	verifier_egal(vue.aventure.dernier_butin.get("piece"), piece, "le direct garde aussi le dernier butin")
	for code: String in Panneau.Langues.CODES:
		Panneau.Langues.choisir(code)
		e.actualiser()
		cas._disposer(vue)
		var butin: Label = e._textes.butin
		var mesure := butin.get_theme_font("font").get_string_size(butin.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			butin.get_theme_font_size("font_size")).x
		verifier(mesure <= butin.size.x, "dernier butin entier en %s" % code)
		verifier(e.biome.get_combined_minimum_size().x <= 184.0, "badge du biome dans la carte en %s" % code)
	cas._demonter()
	Panneau.Langues.choisir(langue)


## Avec le reçu du retour en bas de Ressources, les cartes perdent leur dessin : cartes, brûleurs et reçu ne se
## chevauchent jamais, dans les trois langues.
func test_ressources_avec_le_recu_du_retour_sans_chevauchement() -> void:
	var langue := TranslationServer.get_locale()
	Panneau.Langues.charger_traductions()
	var p := Panneau.Partie.new()
	sans_chance(p)
	DepartTrio.nouvelle(p)
	var bilan := p.simuler_hors_ligne(3600.0)
	bilan["pleins"] = [] as Array[String]
	var vue := SubViewport.new()
	vue.size = Panneau.TAILLE
	(Engine.get_main_loop() as SceneTree).root.add_child(vue)
	var collection := Panneau.Collection.new()
	collection.suivre(p)
	var panneau := Panneau.new()
	panneau.preparer(p, collection, Panneau.Reglages.new(), null, bilan)
	vue.add_child(panneau)
	verifier(panneau.bilan_retour != null, "reçu du retour construit")
	panneau.montrer_onglet(Panneau.Onglet.RESSOURCES)
	for code: String in Panneau.Langues.CODES:
		Panneau.Langues.choisir(code)
		_ranger(panneau)
		var page: Rect2 = panneau._pages[Panneau.Onglet.RESSOURCES].get_global_rect()
		var cadres: Array[Rect2] = [panneau.bilan_retour.get_global_rect()]
		for ligne: Dictionary in panneau._lignes_ressources.values():
			var carte := (ligne.nom as Control).get_parent().get_parent() as Control
			var colonne := (ligne.nom as Control).get_parent() as Control
			verifier(colonne.get_combined_minimum_size().y <= carte.size.y, "carte entière en %s" % code)
			cadres.append(carte.get_global_rect())
		for cle_bloc: String in ["RESSOURCES_ESSENCES", "RESSOURCES_COUVEUSES", "CARBURANT_TITRE"]:
			var bloc := panneau._pages[Panneau.Onglet.RESSOURCES].find_child(cle_bloc, true, false) as Control
			verifier(bloc.get_combined_minimum_size().y <= bloc.size.y + 0.5, "%s entier en %s" % [cle_bloc, code])
			cadres.append(bloc.get_global_rect())
		for i: int in cadres.size():
			verifier(page.encloses(cadres[i]), "cadre %d dans la page en %s" % [i, code])
			for j: int in range(i + 1, cadres.size()):
				verifier(not cadres[i].intersects(cadres[j]), "cadres %d et %d séparés en %s" % [i, j, code])
	vue.free()
	Panneau.Langues.choisir(langue)


static func _ranger(noeud: Node) -> void:
	if noeud is Container:
		noeud.notification(Container.NOTIFICATION_SORT_CHILDREN)
	for enfant: Node in noeud.get_children():
		if enfant is Control and enfant.visible:
			_ranger(enfant)
