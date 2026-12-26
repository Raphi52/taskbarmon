## Les trois places du combinateur. Un clic sur une carte met le Mon dans une place, un clic sur la place l'en sort.
## Le tirage ne change que les potentiels.
extends "res://scripts/interface/cadre_collection.gd"

signal voir_competences(uid: int)

const MONS := Partie.Combinateur.MONS
const DUREE_TIRAGE := 1.1

## L'espèce ouverte dans la grille, "" devant toutes les espèces.
var espece := "":
	set(valeur):
		espece = valeur
		_actualiser_faibles()
## Le dernier Mon sorti, jusqu'au choix suivant. Les notes de ceux qui l'ont donné restent affichées à côté.
var sorti := {}
var faibles: Button
var lancer: Button
## Les compétences du Mon sorti : ses points attendent souvent d'être placés.
var competences := Pousse.new()
var regle: Label
var nom: Label
var niveau: Label
var _entres: Array[Dictionary] = []
var _tirage: Tween


func _init(p: Partie) -> void:
	super(p)
	minimum = MONS
	for i: int in MONS:
		_ajouter_place((PLACE.x + 13) * i)
	_dessin(self, Vector2(110, 134), _portrait)
	nom = Pose.texte(self, Rect2(200, 40, 150, 34), 22, Style.BLANC)
	Style.texte_clair(nom, 22, 800)
	niveau = Pose.texte(self, Rect2(200, 74, 150, 26), 16, Style.BLANC)
	Style.texte_clair(niveau, 16)
	competences.position = Vector2(200, 106)
	competences.size = Vector2(40, 40)
	competences.pressed.connect(func() -> void: voir_competences.emit(sorti.uid))
	add_child(competences)
	_ajouter_entetes(182)
	for i: int in MONS:
		_lignes.append(_rangee(206 + 27 * i, 26, 15))
	_ajouter_filet(294)
	resultat = _rangee(301, 42, 24)
	resultat[0].text = "="
	regle = Pose.texte(self, Rect2(BORD, 352, 322, 92), 14, Style.SECONDAIRE, false)
	regle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	faibles = Pose.bouton(self, Rect2(BORD, 458, 122, 52), _placer_faibles, 14)
	Style.bouton_secondaire(faibles, 14)
	faibles.name = "PlusFaibles"
	faibles.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lancer = Pose.bouton(self, Rect2(146, 458, 190, 52), _lancer, 18)
	Style.bouton_principal(lancer, 18)
	lancer.name = "Combiner"
	actualiser()


func refus(uid: int) -> String:
	return partie.refus_combinaison(uid)


func consigne(pile: String) -> String:
	if pile.is_empty():
		return Langues.texte("COMBI_ESPECE", [MONS])
	return Langues.texte("COMBI_CHOISIR", [Langues.nom_espece(partie.especes[pile]), MONS])


## Entre dans la première place libre, ou en sort. Une autre espèce recommence le choix.
func basculer(uid: int) -> void:
	if not sorti.is_empty():
		vider()
	if choix.has(uid):
		choix.erase(uid)
	elif refus(uid) == "":
		if not choix.is_empty() and partie.trouver(choix[0]).espece != partie.trouver(uid).espece:
			choix.clear()
		if choix.size() < MONS:
			choix.append(uid)
	actualiser()
	selection_changee.emit()


func vider() -> void:
	if _tirage != null:
		_tirage.kill()
		_tirage = null
	choix.clear()
	_entres.clear()
	sorti = {}


## Remplace le choix en cours. Rien n'est combiné : les trois se voient et se changent avant.
func _placer_faibles() -> void:
	vider()
	choix = partie.plus_faibles(espece)
	actualiser()
	selection_changee.emit()


func _lancer() -> void:
	if not sorti.is_empty():
		vider()
	elif partie.prevoir_combinaison(choix) == "":
		var entres: Array[Dictionary] = []
		for uid: int in choix:
			entres.append(partie.trouver(uid))
		sorti = partie.combiner(choix)
		choix.clear()
		_entres = entres
		if is_inside_tree():
			_tirage = create_tween()
			_tirage.tween_method(_rouler, 0.0, 1.0, DUREE_TIRAGE)
		modification.emit()
	actualiser()
	selection_changee.emit()


## Les cinq chiffres s'arrêtent l'un après l'autre. Le tirage est déjà fait et enregistré.
func _rouler(avance: float) -> void:
	for i: int in CLES.size():
		if avance < (i + 1.0) / CLES.size():
			_noter(resultat[i + 1], randi_range(0, 100))
		else:
			_noter(resultat[i + 1], sorti.potentiel[CLES[i]])


func actualiser() -> void:
	# Un duel ou une équipe changée ailleurs peut reprendre un Mon déjà placé.
	choix = choix.filter(func(uid: int) -> bool: return refus(uid) == "")
	var fini := not sorti.is_empty()
	for i: int in MONS:
		var c: Dictionary = partie.trouver(choix[i]) if i < choix.size() else {}
		places[i].visible = not fini
		_remplir_place(i, c, "+", "#%d" % c.get("uid", 0))
	_montrer_sorti(sorti, 130)
	nom.visible = fini
	niveau.visible = fini
	competences.visible = fini
	if fini:
		nom.text = _titre(sorti)
		Pose.ajuster_nom(nom, 22)
		niveau.text = Langues.texte("FICHE_NIVEAU", [sorti.niveau])
		competences.compter(partie.competences.disponibles(sorti))
	_traduire_entetes()
	_actualiser_notes()
	var pret := choix.size() == MONS
	regle.text = Langues.texte("COMBI_SUITE" if fini else ("COMBI_PRET" if pret else "COMBI_REGLE"))
	regle.add_theme_color_override("font_color", Style.DANGER_TEXTE if pret else Style.SECONDAIRE)
	lancer.text = Langues.texte("COMBI_ENCORE") if fini else Langues.texte("COMBI_LANCER")
	if not fini and not pret:
		lancer.text += "  %d/%d" % [choix.size(), MONS]
	Pose.ajuster_bouton(lancer, 18)
	Style.desactiver(lancer, not fini and not pret)
	_actualiser_faibles()


func _actualiser_faibles() -> void:
	faibles.text = Langues.texte("COMBI_FAIBLES", [MONS])
	faibles.tooltip_text = Langues.texte("COMBI_FAIBLES_AIDE")
	Style.desactiver(faibles, partie.plus_faibles(espece).is_empty())


func _actualiser_notes() -> void:
	var mons := _entres.duplicate()
	for uid: int in choix:
		mons.append(partie.trouver(uid))
	var essai := partie.trouver(_survol) if sorti.is_empty() and not choix.has(_survol) and mons.size() < MONS else {}
	if not essai.is_empty():
		mons.append(essai)
	for i: int in MONS:
		var c: Dictionary = mons[i] if i < mons.size() else {}
		_noter_ligne(_lignes[i], c, not essai.is_empty() and c == essai)
	if _tirage != null and _tirage.is_running():
		return
	for j: int in CLES.size():
		if sorti.is_empty():
			resultat[j + 1].text = "?"
			resultat[j + 1].add_theme_color_override("font_color", Style.SECONDAIRE)
			resultat[j + 1].modulate.a = 1.0
		else:
			_noter(resultat[j + 1], sorti.potentiel[CLES[j]])
