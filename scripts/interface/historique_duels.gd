## Relecture locale. Seules les données des manches enregistrées font avancer les jauges.
## En tête de la liste, le boss de la semaine entre amis (scripts/croisement/boss_semaine.gd) : ses points de vie, les
## dégâts de chacun et les paliers déjà crédités. Montré à la place du duel quand il est choisi, ou s'il n'y a aucun duel.
extends Control

signal retour

const Partie := preload("res://scripts/jeu/partie.gd")
const Portrait := preload("res://scripts/jeu/creature_jeu.gd")
const Style := preload("res://scripts/interface/style.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Pose := preload("res://scripts/interface/pose.gd")
## Reçoit le panneau entier et pose son contenu dans Panneau.ZONE_PAGE.
var page_refaite := true
const DUREE := 0.85
const ISSUES := {"joueur": "CROISEMENT_VICTOIRE", "fantome": "CROISEMENT_DEFAITE", "egalite": "CROISEMENT_EGALITE"}
## Lignes de la liste : le boss de la semaine, puis les derniers duels.
const HAUT_LIGNE := 78
const PAS_LIGNE := 90
const LISTE := Rect2(112, 62, 292, 528)
## L'affiche : le camp du joueur en bleu à gauche, l'adversaire en corail à droite.
const AFFICHE := Rect2(422, 62, 764, 528)
const CAMPS := {"joueur": Rect2(422, 112, 374, 318), "fantome": Rect2(812, 112, 374, 318)}
const PALES := {"joueur": Color("dfe8ff"), "fantome": Color("ffe1e1")}
const PIED := 340.0
const COULEURS_ISSUES := {"joueur": Style.REUSSITE, "fantome": Style.DANGER, "egalite": Style.INFO}
const PARTS_MONTREES := 5
const PALIERS_MONTRES := 4

var partie: Partie
var lignes: Array[Button] = []
var camps := {}
var manche := 0
var duel := {}
var lecture: Button
var precedent: Button
var suivant: Button
var fermer: Button
var _titre: Label
var _vide: Label
var _scene := Control.new()
var _issue: Label
var _compteur: Label
var _butin: Label
var _temps := 0.0
var _frappe: Tween
var ligne_boss: Button
## Vrai quand le joueur a choisi le boss : un duel qui arrive ne le remplace pas. Montré faute de duel, il cède la place.
var _boss_choisi := false
var _vue_boss := Control.new()
var _boss_titre: Label
var _boss_portrait: Portrait
var _boss_aide: Label
var _boss_fin: Label
var _boss_pv: Label
var _boss_jauge := ProgressBar.new()
var _boss_parts_titre: Label
## Le classement des dégâts : une rangée par joueur, le nom à gauche et ses dégâts à droite.
var _boss_parts: Array[Label] = []
var _boss_autres: Label
var _boss_paliers: Array[Label] = []


func _init(p: Partie) -> void:
	partie = p
	set_process(false)
	_titre = Style.titre_page(self)
	fermer = Pose.bouton(self, Rect2(954, 14, 134, 36), retour.emit, 15)
	Style.bouton_secondaire(fermer, 15)
	ligne_boss = _ligne(0, _choisir_boss.bind(true))
	for i: int in Partie.JournalDuels.LIMITE:
		lignes.append(_ligne(i + 1, _choisir.bind(i)))
	_vide = Pose.texte(self, Rect2(LISTE.position + Vector2(0, PAS_LIGNE), Vector2(LISTE.size.x, 110)), 16, Style.SECONDAIRE)
	_vide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_vide.add_theme_stylebox_override("normal", Style.boite(Style.BLANC, Color.TRANSPARENT, 0, 18, 14, 8))
	_poser_boss()
	add_child(_scene)
	_scene.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_scene.mouse_filter = MOUSE_FILTER_IGNORE
	_issue = _pastille(_scene, Rect2(614, 62, 380, 40), 20, Style.RAIL, Style.BLANC)
	_camp("joueur")
	_camp("fantome")
	var vs := _pastille(_scene, Rect2(776, 238, 56, 56), 21, Style.RAIL, Style.BLANC, 28)
	vs.text = Langues.texte("CROISEMENT_VS")
	_butin = _pastille(_scene, Rect2(AFFICHE.position.x, 442, AFFICHE.size.x, 48), 16, Style.BLANC, Style.ENCRE)
	_carte(_scene, Rect2(AFFICHE.position.x, 502, AFFICHE.size.x, 88), Style.carte())
	_compteur = Pose.texte(_scene, Rect2(440, 522, 220, 48), 18, Style.ENCRE)
	precedent = Pose.bouton(_scene, Rect2(676, 520, 72, 52), _pas.bind(-1), 23)
	precedent.text = "←"
	lecture = Pose.bouton(_scene, Rect2(760, 520, 262, 52), _lire, 18)
	suivant = Pose.bouton(_scene, Rect2(1034, 520, 72, 52), _pas.bind(1), 23)
	suivant.text = "→"
	Style.bouton_secondaire(precedent, 23)
	Style.bouton_principal(lecture, 18)
	Style.bouton_secondaire(suivant, 23)
	partie.duels.ajoute.connect(_ajout)
	partie.boss_semaine.modifie.connect(_sur_boss)


static func _carte(parent: Control, cadre: Rect2, forme: StyleBox) -> Panel:
	var p := Panel.new()
	p.mouse_filter = MOUSE_FILTER_IGNORE
	p.position = cadre.position
	p.size = cadre.size
	p.add_theme_stylebox_override("panel", forme)
	parent.add_child(p)
	return p


static func _pastille(parent: Control, cadre: Rect2, taille: int, fond: Color, encre: Color, rayon := 16) -> Label:
	var l := Pose.texte(parent, cadre, taille, encre)
	l.add_theme_font_override("font", Style.fonte(800))
	l.add_theme_stylebox_override("normal", Style.boite(fond, Color.TRANSPARENT, 0, rayon, 10, 0))
	return l


## Une carte de la liste : le Mon à gauche, deux lignes de texte, et un point à la couleur du résultat.
func _ligne(rang: int, rappel: Callable) -> Button:
	var b := Pose.bouton(self, Rect2(LISTE.position + Vector2(0, rang * PAS_LIGNE), Vector2(LISTE.size.x, HAUT_LIGNE)), rappel, 16)
	b.toggle_mode = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var boss := rang == 0
	var fond := Style.RAIL if boss else Style.BLANC
	for etat: String in ["normal", "pressed", "hover", "hover_pressed"]:
		var choisi := etat.contains("pressed")
		var forme := Style.boite(fond if etat != "hover" else fond.lerp(Style.INFO, 0.14),
			Style.JAUNE if choisi else Color.TRANSPARENT, 4 if choisi else 0, 18, 12, 4)
		forme.content_margin_left = 84
		forme.content_margin_right = 30
		b.add_theme_stylebox_override(etat, forme)
	Style._encre(b, Style.BLANC if boss else Style.ENCRE, Style.SECONDAIRE)
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_portrait(b, Vector2(46, 68), 1.45)
	if not boss:
		_carte(b, Rect2(LISTE.size.x - 28, HAUT_LIGNE * 0.5 - 6, 12, 12), Style.boite(Style.INFO, Color.TRANSPARENT, 0, 6, 0, 0)).name = "Issue"
	return b


## La vue du boss occupe la place du duel : portrait sur son socle, points de vie, dégâts de chacun, paliers.
func _poser_boss() -> void:
	add_child(_vue_boss)
	_vue_boss.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_vue_boss.mouse_filter = MOUSE_FILTER_IGNORE
	_vue_boss.hide()
	_boss_titre = _pastille(_vue_boss, Rect2(514, 62, 580, 40), 20, Style.RAIL, Style.BLANC)
	var gauche: Rect2 = CAMPS.joueur
	_carte(_vue_boss, gauche, Style.boite(PALES.fantome, Color.TRANSPARENT, 0, 20, 0, 0))
	var socle := Style.Socle.new(0.8)
	socle.position = Vector2(gauche.get_center().x - 150, 264)
	socle.size = Vector2(300, 60)
	_vue_boss.add_child(socle)
	_boss_portrait = _portrait(_vue_boss, Vector2(gauche.get_center().x, 298), 4.5)
	_boss_fin = _pastille(_vue_boss, Rect2(gauche.position.x + 42, 312, 290, 30), 15, Style.RAIL, Style.BLANC, 14)
	_boss_aide = Pose.texte(_vue_boss, Rect2(gauche.position.x + 12, 346, gauche.size.x - 24, 80), 13, Style.ENCRE, false)
	_boss_aide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var droite: Rect2 = CAMPS.fantome
	_carte(_vue_boss, droite, Style.carte())
	_boss_pv = Pose.texte(_vue_boss, Rect2(droite.position.x + 16, 118, droite.size.x - 32, 28), 17, Style.ENCRE)
	Style.barre(_boss_jauge, Style.DANGER)
	_boss_jauge.position = Vector2(droite.position.x + 16, 148)
	_boss_jauge.size = Vector2(droite.size.x - 32, 14)
	_vue_boss.add_child(_boss_jauge)
	_boss_parts_titre = Pose.texte(_vue_boss, Rect2(droite.position.x + 16, 168, droite.size.x - 32, 28), 15, Style.SECONDAIRE)
	for i: int in PARTS_MONTREES:
		var rangee := _pastille(_vue_boss, Rect2(droite.position.x + 16, 200 + i * 40, droite.size.x - 32, 35), 15, Style.BOUTON_CLAIR, Style.ENCRE, 12)
		rangee.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		rangee.clip_text = true
		var degats := Pose.texte(rangee, Rect2(rangee.size.x - 122, 0, 110, 35), 16, Style.ENCRE, true, HORIZONTAL_ALIGNMENT_RIGHT)
		degats.name = "Degats"
		_boss_parts.append(rangee)
	_boss_autres = Pose.texte(_vue_boss, Rect2(droite.position.x + 16, 399, droite.size.x - 32, 28), 13, Style.SECONDAIRE)
	for i: int in PALIERS_MONTRES:
		var palier := _pastille(_vue_boss, Rect2(AFFICHE.position.x + i * 193, 442, 185, 148), 15, Style.BLANC, Style.SECONDAIRE, 20)
		palier.clip_text = true
		_boss_paliers.append(palier)


func _portrait(parent: Control, pied: Vector2, taille: float) -> Portrait:
	var v := Portrait.new()
	v.process_mode = PROCESS_MODE_DISABLED
	v.sauvage = true
	v.position = pied
	v.scale = Vector2.ONE * taille
	parent.add_child(v)
	return v


func _camp(id: String) -> void:
	var cadre: Rect2 = CAMPS[id]
	var x := cadre.get_center().x
	_carte(_scene, cadre, Style.boite(PALES[id], Color.TRANSPARENT, 0, 20, 0, 0))
	var nom := Pose.texte(_scene, Rect2(cadre.position.x + 16, 118, cadre.size.x - 32, 32), 18, Style.ENCRE)
	nom.add_theme_font_override("font", Style.fonte(800))
	var vie := ProgressBar.new()
	Style.barre(vie, Style.REUSSITE, Style.BLANC)
	vie.position = Vector2(cadre.position.x + 28, 152)
	vie.size = Vector2(cadre.size.x - 56, 16)
	_scene.add_child(vie)
	var socle := Style.Socle.new(0.8)
	socle.position = Vector2(x - 150, PIED - 34)
	socle.size = Vector2(300, 60)
	_scene.add_child(socle)
	var v := _portrait(_scene, Vector2(x, PIED), 4.8)
	var degats := _pastille(_scene, Rect2(x + (84 if id == "fantome" else -152), 182, 68, 40), 21, Style.DANGER_TEXTE, Style.BLANC)
	var mon := _pastille(_scene, Rect2(x - 150, 384, 300, 34), 16, Style.BLANC, Style.ENCRE)
	camps[id] = {"nom": nom, "vie": vie, "portrait": v, "degats": degats, "mon": mon, "x": x}


func _habiller(v: Portrait, membre: Dictionary, seuil: int) -> void:
	var fiche: Dictionary = partie.especes[membre.espece]
	var taille := v.scale
	v.configurer(fiche, {"stade": 2 if membre.niveau >= seuil else 1, "variante": membre.variante},
		partie.decalage_teinte(fiche, membre.variante), false)
	v.scale = taille


func ouvrir() -> void:
	show()
	fermer.text = Langues.texte("CARNET_RETOUR")
	_titre.text = Langues.texte("DUELS_TITRE")
	_vide.text = Langues.texte("DUELS_VIDE")
	precedent.tooltip_text = Langues.texte("DUELS_AVANT")
	suivant.tooltip_text = Langues.texte("DUELS_APRES")
	ligne_boss.tooltip_text = Langues.texte("BOSS_SEMAINE_AIDE")
	_boss_choisi = false
	_vide.visible = partie.duels.entrees.is_empty()
	if not _vide.visible:
		_choisir(0)
		lecture.grab_focus()
	else:
		_choisir_boss()
		fermer.grab_focus()


func _ajout() -> void:
	if not visible:
		return
	_vide.visible = partie.duels.entrees.is_empty()
	if _vue_boss.visible and _boss_choisi:
		_choisir_boss(true)
		return
	if duel.is_empty() or not partie.duels.entrees.any(func(d: Dictionary) -> bool: return is_same(d, duel)):
		ouvrir()
	else:
		_liste()


## Le boss a changé (coup d'un passage, part d'un ami, palier crédité) : sa ligne et sa vue suivent sans clic.
func _sur_boss() -> void:
	if not visible:
		return
	_liste()
	if _vue_boss.visible:
		_montrer_boss()


func _liste() -> void:
	var boss := partie.boss_semaine
	ligne_boss.set_pressed_no_signal(_vue_boss.visible)
	ligne_boss.text = "%s\n%s" % [Langues.texte("BOSS_SEMAINE_TITRE"),
		Langues.texte("BOSS_SEMAINE_LIGNE", [floori(boss.total() * 100.0 / boss.pv_max)])]
	ligne_boss.clip_text = true
	_habiller_boss(ligne_boss.get_child(0))
	for i: int in lignes.size():
		var b := lignes[i]
		b.visible = i < partie.duels.entrees.size()
		if b.visible:
			var d := partie.duels.entrees[i]
			b.set_pressed_no_signal(is_same(duel, d))
			b.text = "%s\n%s" % [d.nom, Langues.texte(ISSUES[d.vainqueur])]
			b.clip_text = true
			b.tooltip_text = d.nom
			(b.get_node("Issue") as Panel).add_theme_stylebox_override("panel",
				Style.boite(COULEURS_ISSUES[d.vainqueur], Color.TRANSPARENT, 0, 6, 0, 0))
			_habiller(b.get_child(0), d.fantome[d.manches[0].fantome], d.seuil)


func _choisir(index: int) -> void:
	set_process(false)
	_boss_choisi = false
	duel = partie.duels.entrees[index]
	_vue_boss.hide()
	_scene.show()
	_liste()
	var gains: PackedStringArray = [Langues.texte("DUELS_GAINS")]
	for id: String in duel.gains:
		gains.append("+%s %s" % [str(duel.gains[id]).trim_suffix(".0"), Langues.ressource(id)])
	_butin.text = "   ·   ".join(gains)
	_ajuster_dans(_butin, 16)
	_montrer(0)


func _choisir_boss(par_le_joueur := false) -> void:
	_boss_choisi = _boss_choisi or par_le_joueur
	set_process(false)
	duel = {}
	_scene.hide()
	_vue_boss.show()
	partie.boss_semaine.actualiser()
	_liste()
	_montrer_boss()


func _habiller_boss(v: Portrait) -> void:
	var espece := partie.boss_semaine.boss()
	v.visible = partie.especes.has(espece)
	if v.visible:
		_habiller(v, {"espece": espece, "niveau": 1, "variante": 0}, 1)


func _montrer_boss() -> void:
	var boss := partie.boss_semaine
	var espece := boss.boss()
	var nom := Langues.nom_espece(partie.especes[espece], 2) if partie.especes.has(espece) else ""
	_boss_titre.text = "%s   ·   %s" % [Langues.texte("BOSS_SEMAINE_TITRE"), nom] if nom != "" \
		else Langues.texte("BOSS_SEMAINE_TITRE")
	_ajuster_dans(_boss_titre, 20)
	_boss_aide.text = Langues.texte("BOSS_SEMAINE_AIDE")
	_habiller_boss(_boss_portrait)
	_boss_fin.text = Langues.texte("BOSS_SEMAINE_FIN", [_duree(boss.secondes_restantes())])
	_ajuster_dans(_boss_fin, 15)
	_boss_pv.text = Langues.texte("BOSS_SEMAINE_PV", [boss.restants(), boss.pv_max])
	Pose.ajuster(_boss_pv, 17)
	_boss_jauge.max_value = boss.pv_max
	_boss_jauge.value = boss.restants()
	_boss_parts_titre.text = Langues.texte("BOSS_SEMAINE_PARTS")
	Pose.ajuster(_boss_parts_titre, 15)
	var classement := boss.classement()
	var montres: Array[Dictionary] = classement.slice(0, PARTS_MONTREES)
	if not montres.any(func(l: Dictionary) -> bool: return l.moi):
		montres = classement.slice(0, PARTS_MONTREES - 1)
		montres.append(classement.filter(func(l: Dictionary) -> bool: return l.moi)[0])
	for i: int in _boss_parts.size():
		var rangee := _boss_parts[i]
		rangee.visible = i < montres.size()
		if not rangee.visible:
			continue
		var ligne := montres[i]
		rangee.text = "%d   %s" % [classement.find(ligne) + 1, Langues.texte("CROISEMENT_TOI") if ligne.moi else str(ligne.nom)]
		# Le joueur se retrouve d'un coup d'œil parmi ses amis.
		rangee.add_theme_stylebox_override("normal", Style.boite(Style.JAUNE if ligne.moi else Style.BOUTON_CLAIR, Color.TRANSPARENT, 0, 12, 12, 0))
		(rangee.get_node("Degats") as Label).text = str(ligne.degats)
	_boss_autres.text = Langues.texte("BOSS_SEMAINE_AUTRES", [classement.size() - montres.size()]) \
		if classement.size() > montres.size() else ""
	for i: int in _boss_paliers.size():
		var etiquette := _boss_paliers[i]
		etiquette.visible = i < boss.paliers.size()
		if not etiquette.visible:
			continue
		var palier: Dictionary = boss.paliers[i]
		var gains := PackedStringArray([Langues.texte("BOSS_SEMAINE_PALIER", [palier.pourcent])])
		for id: String in palier.gains:
			gains.append("+%s %s" % [str(palier.gains[id]).trim_suffix(".0"), Langues.ressource(id)])
		etiquette.text = "\n".join(gains)
		var atteint: bool = boss.donnes.has(int(palier.pourcent))
		etiquette.add_theme_stylebox_override("normal", Style.boite(Style.JAUNE if atteint else Style.BLANC, Color.TRANSPARENT, 0, 20, 10, 0))
		etiquette.add_theme_color_override("font_color", Style.ENCRE if atteint else Style.SECONDAIRE)
		# Tient en largeur (Pose.ajuster) et en hauteur : un palier peut donner jusqu'à cinq ressources.
		_ajuster_dans(etiquette, mini(15, floori(112.0 / (gains.size() * 1.35))))


## Comme Pose.ajuster, en laissant au texte la marge du cadre de chaque côté.
static func _ajuster_dans(l: Label, taille: int, marge := 12.0) -> void:
	var largeur := l.get_theme_font("font").get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	l.add_theme_font_size_override("font_size", mini(taille, floori(taille * (l.size.x - 2.0 * marge) / maxf(1.0, largeur))))


## « 2 j 5 h » jusqu'au prochain boss, ou heures et minutes le dernier jour.
static func _duree(secondes: int) -> String:
	if secondes >= 86400:
		return Langues.texte("BOSS_SEMAINE_JOURS", [floori(secondes / 86400.0), floori((secondes % 86400) / 3600.0)])
	return Langues.duree(maxi(60, secondes - secondes % 60))


func _lire() -> void:
	_temps = 0.0
	set_process(not is_processing())
	_montrer(0 if manche == duel.manches.size() else manche)


func _pas(sens: int) -> void:
	set_process(false)
	_montrer(clampi(manche + sens, 0, duel.manches.size()))


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not is_processing():
		return
	_temps += delta
	if _temps >= DUREE:
		_temps = 0.0
		_montrer(manche + 1)
		_frappe = create_tween()
		_frappe.tween_method(_animer_coup, 0.0, 1.0, 0.32)


## Le coup appartient aux deux portraits de la manche affichée, même pour le dernier K.-O.
func _animer_coup(t: float) -> void:
	var choc := sin(PI * t)
	for id: String in camps:
		var vue: Dictionary = camps[id]
		vue.portrait.position = Vector2(vue.x + (28 if id == "joueur" else -28) * choc, PIED - 13 * choc)


func _montrer(numero: int) -> void:
	if _frappe != null:
		_frappe.kill()
	manche = numero
	var fin: bool = manche == duel.manches.size()
	if fin:
		set_process(false)
	var m: Dictionary = duel.manches[maxi(0, manche - 1)]
	for id: String in camps:
		var vue: Dictionary = camps[id]
		var c: Dictionary = duel[id][m[id]]
		var equipe := Langues.texte("CROISEMENT_TOI") if id == "joueur" else str(duel.nom)
		var total: int = duel["pv_max_" + id]
		var pv: int = total if manche == 0 else m["pv_" + id]
		vue.nom.text = "%s   ·   %d/%d" % [equipe, pv, total]
		Pose.ajuster(vue.nom, 18)
		vue.vie.max_value = total
		vue.vie.value = pv
		Style.barre(vue.vie, Style.DANGER if pv < total * Style.BarreVie.ROUGE_SOUS else Style.REUSSITE, Style.BLANC)
		vue.portrait.position = Vector2(vue.x, PIED)
		_habiller(vue.portrait, c, duel.seuil)
		vue.mon.text = "%s   ·   %s" % [Langues.nom_espece(partie.especes[c.espece], vue.portrait.stade),
			Langues.texte("FICHE_NIVEAU", [c.niveau])]
		vue.degats.visible = manche > 0
		vue.degats.text = "−%d" % m["degats_au_" + id]
	_issue.text = Langues.texte(ISSUES[duel.vainqueur]) if fin or manche == 0 else Langues.texte("DUELS_TITRE")
	var fond := Style.RAIL
	if fin or manche == 0:
		fond = {"joueur": Style.REUSSITE_TEXTE, "fantome": Style.DANGER_TEXTE, "egalite": Style.RAIL}[duel.vainqueur]
	_issue.add_theme_stylebox_override("normal", Style.boite(fond, Color.TRANSPARENT, 0, 16, 10, 0))
	_compteur.text = Langues.texte("DUELS_MANCHE", [manche, duel.manches.size()])
	lecture.text = Langues.texte("DUELS_PAUSE" if is_processing() else
		("DUELS_REVOIR" if manche == 0 or fin else "DUELS_REPRENDRE"))
	Style.desactiver(precedent, manche == 0)
	Style.desactiver(suivant, fin)
