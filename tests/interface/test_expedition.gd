## Même souris locale que les tests de dépôt : aucun appel direct aux actions des boutons.
extends "res://tests/cas_de_test.gd"

const Souris := preload("res://tests/interface/test_village.gd")
const Panneau := preload("res://scripts/interface/panneau.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const Langues := preload("res://scripts/interface/langues.gd")

var cas := Souris.new()
var p := cas.p
var vue := cas.panneau
var e: Panneau.Expedition
var langue := TranslationServer.get_locale()


func _debut(neuve := true) -> void:
	Langues.choisir("fr")
	cas._monter()
	if neuve:
		p.nouvelle()
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.EXPEDITION])
	e = vue.expedition
	verifier(e.is_visible_in_tree(), "page principale visible")


func _fin() -> void:
	cas._demonter()
	TranslationServer.set_locale(langue)


func _clic(id: String) -> void:
	var b: Button = e._boutons[id]
	verifier(b.is_visible_in_tree() and not b.disabled, "clic possible sur " + id)
	cas._cliquer(b)


func test_mine_depuis_le_premier_combat_jusqu_au_palier_suivant() -> void:
	_debut()
	verifier_egal(e._textes.stock.text, "Minerai 0 / 12 · Manque 12", "besoin de départ")
	verifier_egal(e._textes.carte.text, "1 · Mine de miel", "destination")
	verifier_egal(e._textes.richesse.text, "Minerai ×1.00  ·  Récolte ×0.88", "deux richesses")
	var avant := p.vers_dict()
	_clic("suivante")
	verifier(e._boutons.lancer.disabled and e._boutons.rester.disabled, "carte 2 verrouillée")
	verifier_egal(e._textes.carte.text, "2 · Forge aux lucioles", "nom de la carte verrouillée")
	_clic("conseil")
	verifier_egal(e.numero, 1, "retour à la carte proposée")
	for i: int in 3:
		verifier_egal(e._portraits["place%d" % i].uid, p.aventuriers[i], "portrait de la vraie équipe")
		if i > 0:
			_clic("recolte%d" % i)
		var attendu := p.prevoir_cartes(p.aventuriers, e.priorites)
		var carte: Dictionary = attendu.cartes[1]
		verifier_egal(e._textes.equipe.text, "Priorités · Combat %d + Récolte %d" % [2 - i, i + 1], "priorités en clair")
		verifier(e._textes.debit.text.contains("%.1f/min" % carte.par_minute.minerai), "minerai par minute")
		verifier(e._textes.issue.text.contains("%d s" % carte.cycle), "tour avec repos")
		verifier(e._textes.issue.text.contains("%d PV" % carte.vie_min), "survie au boss")
		verifier_egal(p.vers_dict(), avant, "comparer ne change rien au jeu")
	_clic("lancer")
	verifier_egal(p.aventure.carte_ciblee, 1, "boucle réellement lancée")
	for uid: int in p.aventuriers:
		verifier_egal(p.trouver(uid).priorite, "recolte", "priorité appliquée à effectif complet")
	var relue := Partie.new()
	relue.depuis_dict(p.vers_dict())
	verifier_egal(relue.aventure.carte_ciblee, 1, "boucle conservée")
	verifier_egal(relue.trouver(3).priorite, "recolte", "priorité conservée")
	for seconde: int in 90:
		p.avancer(1, true)
		if p.ressources.minerai >= 12:
			break
	vue._process(1.0)
	var stock: float = p.ressources.minerai
	verifier(stock >= 12 and e._textes.stock.text.contains("Prêt"), "vrai butin visible sans changer de page")
	verifier(e._textes.gain.text.begins_with("Reçu +"), "gain reçu distinct de la prévision")
	_clic("village")
	var village := vue.fiche_mon.village
	verifier(village.is_visible_in_tree() and village.objectif == "mine", "accès au bon bâtiment")
	cas._cliquer(village.lignes.mine.hausse)
	verifier_egal(p.ressources.minerai, stock - 12, "prix exact")
	verifier_egal(p.village.places("mine"), 4, "nouvelle place")
	verifier_egal(p.village.bonus("mine"), 0.2, "production")
	verifier(village._effet.text.contains("3 → 4") and village._effet.text.contains("+20 %"), "bénéfice visible")
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.EXPEDITION])
	verifier(e._textes.stock.text.contains("/ 45") and e._textes.benefice.text.contains("4 → 5"), "nouveau besoin")
	_fin()


func test_centiemes_exacts_du_stock_au_prix_de_fabrication() -> void:
	_debut()
	p.ressources.minerai = 1.15
	e.actualiser()
	verifier_egal(e._textes.stock.text, "Minerai 1.15 / 12 · Manque 10.85", "stock de la mine")
	verifier_egal(Panneau.Expedition._quantite(1.11, true), "1.11", "manque exact sans centième ajouté")
	cas._cliquer(vue._boutons_onglets[Panneau.Onglet.ATELIER])
	var a := vue.atelier
	cas._cliquer(a.boutons.brassard)
	verifier(a.ingredients[0].compte.text == "1/4" and a.fabriquer.text.contains("3 Minerai"), "manque arrondi vers le haut : " + a.fabriquer.text)
	p.ressources.minerai = 4.0 - 1.0 / Partie.PRECISION
	p.ressources.recolte = 3.0
	a.actualiser()
	verifier(a.ingredients[0].compte.text == "3/4" and a.fabriquer.text.contains("1 Minerai") and a.fabriquer.disabled,
		"la dernière fraction avant le prix reste insuffisante")
	_fin()


func test_depart_automatique_et_choix_a_confirmer_sont_distincts() -> void:
	_debut()
	for code: String in Langues.CODES:
		Langues.choisir(code)
		vue.rafraichir()
		verifier(e._boutons.lancer.disabled and e._boutons.lancer.text.begins_with(Langues.texte("EXP_EN_ROUTE")),
			code + " aucune action nécessaire au départ")
		_clic("recolte1")
		verifier(not e._boutons.lancer.disabled and e._boutons.lancer.text.begins_with(Langues.texte("EXP_LANCER")),
			code + " confirmer le changement")
		_clic("annuler")
		_clic("avancer")
		verifier(e._boutons.lancer.disabled, code + " aucune confirmation inutile")
		_clic("atelier")
		verifier(e._textes.prevision.text.contains(Langues.ressource("outils") + " 0") and
			e._textes.prevision.text.contains(Langues.texte("CARTE_FORGE_LUCIOLES")), code + " source absente et solution")
		_clic("mine")
	Langues.choisir("fr")
	p.ressources.minerai = p.reglages.plafond_stock
	p.avancer(12, true)
	vue._process(1.0)
	verifier(e._textes.gain.text.contains("plein") and not e._textes.gain.text.contains("+0"), "stock saturé expliqué")
	_fin()


func test_repli_au_pic_annonce_puis_explique() -> void:
	_debut()
	var a := p.aventure
	for seconde: int in 3600:
		if a.niveau == 10 and a.repos == 0:
			break
		p.avancer(1, true)
	e.actualiser()
	_clic("recolte1")
	_clic("recolte2")
	verifier(e._textes.prevision.text.contains("combat") and e._textes.issue.text.contains("Repli"),
		"le joueur voit le risque et la solution avant de partir")
	_clic("lancer")
	for seconde: int in 120:
		p.avancer(1, true)
		if a.repos > 0:
			break
	verifier(a.dernier_gain.defaite and a.niveau == 9, "repli réel")
	for code: String in Langues.CODES:
		Langues.choisir(code)
		vue.rafraichir()
		verifier_egal(e._textes.gain.text, Langues.texte("EXP_REVERS", [a.dernier_gain.restant]), code + " vie ennemie")
		verifier(e._textes.gain.size.x <= 309, code + " bilan dans la colonne de la carte")
	_fin()


func test_une_ressource_encore_inaccessible_montre_la_carte_a_debloquer() -> void:
	_debut()
	var avant := p.vers_dict()
	for id: String in ["atelier", "cuisine"]:
		_clic(id)
		var numero := 2 if id == "atelier" else 3
		var nom := Langues.texte(p.aventure.niveaux[numero - 1].nom)
		verifier_egal(e._boutons.conseil.text, "À débloquer · " + nom, "première source pour " + id)
		_clic("conseil")
		verifier_egal(e.numero, numero, "aperçu de la carte verrouillée")
		verifier(e._boutons.lancer.disabled and e._boutons.rester.disabled, "aucun départ interdit")
		_clic("avancer")
		verifier_egal(e.numero, 1, "retour à la progression")
	verifier_egal(p.vers_dict(), avant, "aucune dépense ou partie modifiée")
	_fin()


func test_anglais_renfort_evolue_et_atelier() -> void:
	_debut()
	Langues.choisir("en")
	var c := p.ajouter_creature("tricopaga", p.reglages.niveaux.niveau_max, 0, "capture")
	c.potentiel.combat = 100
	c.potentiel.atelier = 100
	p.atelier.pieces[1] = "brassard"
	verifier(p.equiper(c.uid, 1), "renfort équipé")
	p.ajouter_creature("bricolin", 1, 0, "capture")
	_clic("atelier")
	_clic("conseil")
	_clic("modifier")
	var premier: Button = vue.mon_equipe._boutons.candidat0
	var second: Button = vue.mon_equipe._boutons.candidat1
	verifier(premier.text.contains("Alpacardigan") and premier.text.contains("Workshop"), "nom et spécialité")
	var police := premier.get_theme_font("font")
	var taille := premier.get_theme_font_size("font_size")
	var largeur := police.get_string_size(premier.text.get_slice("\n", 2), HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	var marges := premier.get_theme_stylebox("normal").get_minimum_size().x
	verifier(largeur + marges <= second.size.x, "ligne du renfort entier dans la largeur d’une carte : %s" % premier.text)
	cas._cliquer(vue.mon_equipe._boutons.expedition)
	verifier_egal(e._textes.equipe.text, "Team focus · Fight: 2 · Gather: 1", "répartition du trio initial")
	verifier_egal(e._boutons.combat1.text, "Fight", "action distincte de la statistique d’attaque")
	_fin()


func test_carte_verrouillee_dans_la_prevision_de_mon_equipe() -> void:
	_debut()
	for i: int in 6:
		_clic("suivante")
	_clic("recolte1")
	_clic("recolte2")
	_clic("modifier")
	var carte: Label = vue.mon_equipe._textes.carte
	for code: String in Langues.CODES:
		Langues.choisir(code)
		vue.rafraichir()
		verifier(carte.text.contains(Langues.texte("EXP_VERROU")), code + " carte verrouillée signalée dans Mon équipe")
		verifier(carte.get_minimum_size().x <= 494, code + " aperçu avec changement d'issue dans la colonne centrale")
	cas._cliquer(vue.mon_equipe._boutons.expedition)
	_clic("annuler")
	_clic("modifier")
	verifier(not carte.text.contains(Langues.texte("EXP_VERROU")), "retour à la carte jouée")
	_fin()


func test_dernier_renfort_par_les_fleches_avec_cent_mons() -> void:
	_debut()
	for i: int in 97:
		p.ajouter_creature("bouloche", 10, 0, "capture")
	e.actualiser()
	_clic("modifier")
	var t := vue.mon_equipe
	cas._cliquer(t._boutons.place1)
	for i: int in 24:
		cas._cliquer(t._boutons.apres)
	verifier(t._boutons.apres.disabled and not t._boutons.candidat1.visible, "dernier choix seul sur la page 25")
	for code: String in Langues.CODES:
		Langues.choisir(code)
		vue.rafraichir()
		verifier(t._textes.pages.text == "25 / 25" and t._boutons.candidat0.text.contains("#100"),
			code + " accès au dernier Mon")
		cas._cliquer(t._boutons.avant)
		cas._cliquer(t._boutons.apres)
	cas._cliquer(t._boutons.candidat0)
	cas._cliquer(t._boutons.composer)
	cas._cliquer(t._boutons.expedition)
	verifier_egal([e.equipe, p.aventuriers], [[1, 100, 3], [1, 2, 3]], "choix encore en aperçu")
	_clic("lancer")
	verifier_egal(p.aventuriers, [1, 100, 3], "le dernier remplace le deuxième")
	verifier_egal(p.trouver(100).poste, "", "le nouveau ne travaille pas deux fois")
	_fin()


func test_remplacement_et_perte_reelle_au_village() -> void:
	_debut(false)
	var entrant: int = p.aventure.boss_vaincus.tricopaga
	var ancien := p.vers_dict()
	var attendu := p.prevoir_cartes([1, entrant, 3])
	var taux: float = (attendu.revenus.atelier - p.revenus().atelier) / 60
	verifier(taux < 0, "résident productif avant échange")
	_clic("place1")
	_clic("modifier")
	var t := vue.mon_equipe
	cas._cliquer(t._boutons.candidat0)
	cas._cliquer(t._boutons.composer)
	verifier_egal(e.equipe, [1, entrant, 3], "le résident remplace uniquement le Mon choisi")
	verifier_egal(t._portraits.place1.uid, entrant, "portrait remplacé")
	verifier(t._boutons.candidat0.text.contains("Aventure"), "le sortant reste en aventure avant validation")
	cas._cliquer(t._boutons.expedition)
	verifier_egal(e._portraits.place1.uid, entrant, "même portrait en préparation")
	verifier(e._textes.residents.text.contains("Outils %+.2f" % taux), "outils perdus par minute")
	verifier(e._textes.debit.text.contains("%.1f/min" % attendu.cartes[e.numero].par_minute.outils), "gain du trio séparé")
	verifier_egal(p.vers_dict(), ancien, "les postes n’ont pas bougé")
	_clic("annuler")
	verifier_egal(e.equipe, p.aventuriers, "échange annulé")
	_clic("place1")
	_clic("modifier")
	cas._cliquer(t._boutons.candidat0)
	cas._cliquer(t._boutons.composer)
	cas._cliquer(t._boutons.expedition)
	_clic("recolte1")
	_clic("lancer")
	verifier_egal(p.aventuriers, [1, entrant, 3], "échange appliqué")
	verifier_egal(p.trouver(entrant).priorite, "recolte", "priorité du remplaçant")
	verifier_egal(p.revenus(), attendu.revenus, "les revenus annoncés sont effectifs")
	_clic("place1")
	_clic("fiche")
	verifier_egal(vue.fiche_mon.uid, entrant, "bonne fiche")
	_fin()


func test_reprendre_le_filon_apres_une_boucle_et_compter_un_seul_gain() -> void:
	_debut(false)
	var a := p.aventure
	p.avancer(a.repos, true)
	for seconde: int in 120:
		if a.niveau == 2 and a.etape == 3:
			break
		p.avancer(1, true)
	p.avancer(a.secondes_par_coup, true)
	var reste := a.restant
	var stock: float = p.ressources.minerai
	verifier(reste > 0 and reste < a.cible.total, "gisement entamé")
	vue._process(1.0)
	_clic("precedente")
	_clic("lancer")
	verifier_egal(a.carte_ciblee, 1, "récolte sur la carte précédente")
	verifier_egal(e._boutons.avancer.text, "Reprendre · 2", "retour à la progression réelle")
	_clic("avancer")
	verifier_egal(a.niveau, 1, "le retour est encore en aperçu")
	_clic("lancer")
	verifier_egal([a.niveau, a.etape, a.restant], [2, 3, reste], "gisement conservé")
	verifier(e._textes.actuel.text.contains("Minerai %d/" % reste) and e._textes.gain.text == "Récolte en cours", "reste visible")
	for seconde: int in 60:
		if a.etape == 4:
			break
		p.avancer(1, true)
	vue._process(1.0)
	verifier_egal(p.ressources.minerai - stock, a.dernier_gain.credite, "un seul crédit")
	verifier(e._textes.actuel.text.contains("Capioche") and e._textes.gain.text.begins_with("Reçu +%d Minerai" % a.dernier_gain.quantite),
		"nouvelle cible et reçu séparés")
	_fin()


func test_ancienne_partie_choix_manuel_maximum_et_cartes() -> void:
	_debut()
	var ancienne := p.vers_dict()
	ancienne.erase("aventuriers")
	for mon: Dictionary in ancienne.creatures:
		mon.erase("priorite")
	p.depuis_dict(ancienne)
	e.actualiser()
	verifier_egal(e.equipe, [3], "l'ancien départ est conservé")
	_clic("modifier")
	for i: int in [1, 2]:
		cas._cliquer(vue.mon_equipe._boutons["place%d" % i])
		cas._cliquer(vue.mon_equipe._boutons.candidat0)
		cas._cliquer(vue.mon_equipe._boutons.composer)
	cas._cliquer(vue.mon_equipe._boutons.expedition)
	verifier_egal(e.equipe, [3, 1, 2], "compléter les deux places")
	verifier_egal(p.aventuriers, [3], "choix encore en aperçu")
	_clic("lancer")
	_clic("atelier")
	var chemin := "user://tests/objectif-%d.cfg" % Time.get_ticks_usec()
	verifier(vue.reglages.enregistrer(chemin), "enregistrer le bâtiment")
	var r := Panneau.Reglages.new()
	r.charger(chemin)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(chemin))
	verifier_egal(r.objectif, "atelier", "objectif relu")
	for site: Dictionary in p.postes():
		p.crediter(site.ressource, 100)
		verifier(p.ameliorer(site.id) and p.ameliorer(site.id), "deux améliorations")
		# Les paliers 4 à 10 demandent une ressource secondaire : le bâtiment est porté au maximum.
		p.village.niveaux[site.id] = p.village.niveau_max()
	e.actualiser()
	verifier(e._textes.stock.text.contains("Niveau max") and e._boutons.conseil.disabled, "plus de coût fictif")
	verifier_egal(e.poste, "atelier", "objectif manuel gardé même au maximum")
	for code: String in Langues.CODES:
		Langues.choisir(code)
		vue.rafraichir()
		for i: int in range(1, 11):
			var numero := i if code != "zh_CN" else 11 - i
			if e.numero != numero:
				_clic("suivante" if numero > e.numero else "precedente")
			verifier_egal(e.numero, numero, "carte accessible en aperçu")
			verifier(e._textes.carte.text.ends_with(Langues.texte(p.aventure.niveaux[numero - 1].nom)), "nom traduit")
			verifier_egal(e._boutons.rester.disabled, numero > 1, "respect des verrous")
			verifier_egal(e._boss.espece_id, p.aventure.niveaux[numero - 1].boss, "portrait du boss")
			var cadre := Rect2(Vector2.ZERO, Vector2(Panneau.TAILLE))
			for controle: Control in e.get_children():
				if controle.visible:
					verifier(cadre.encloses(controle.get_global_rect()), "%s %d hors panneau : %s" % [code, numero, controle.name])
	_fin()
