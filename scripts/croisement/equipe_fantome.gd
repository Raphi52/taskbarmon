## Équipe-fantôme (AGENTS.md, Différence 3 : ta barre croise celle des autres) : l'équipe du joueur résumée en un petit
## fichier — espèces, variantes, niveaux de ses meilleures créatures — que Steam publie avec son score de classement
## (ServiceEnLigne.publier_equipe_fantome). Celle d'un ami revient par ServiceEnLigne.demander_fantomes et traverse la
## bande (scripts/croisement/croisement.gd).
##
## Format (UTF-8, JSON aux clés triées, même équipe = mêmes octets) :
##   {"equipe":[{"espece":"bouloche","niveau":12,"variante":0}, ...],"v":1}
## Un membre qui porte des accessoires décoratifs ajoute « acc », leurs numéros du catalogue Steam : "acc":[5002,5001].
## Le champ est facultatif : la version reste 1, un ancien fichier se lit toujours et un ancien jeu ignore le champ.
## De même, « boss » porte la part du joueur au boss de la semaine (scripts/croisement/boss_semaine.gd) : ses dégâts
## cumulés et le numéro de la semaine, "boss":{"d":1234,"s":2972}. Absent tant que le joueur n'a pas frappé.
## Le fichier d'un ami vient d'un autre PC : il est relu sans confiance (taille, version, espèces connues, niveaux et
## variantes bornés). Un fichier refusé ne fait pas passer de fantôme ; il n'est jamais une erreur du jeu.
extends RefCounted

const Cosmetiques := preload("res://scripts/jeu/cosmetiques.gd")

const VERSION := 1
## Créatures d'une équipe-fantôme : les meilleures de l'équipe, pas toute l'équipe.
const TAILLE_EQUIPE := 5
## Un fichier plus gros n'est pas lu (5 créatures tiennent en ~350 octets, accessoires compris).
const OCTETS_MAX := 1024
## Variantes rares 1..3 (0 = normale), comme especes.json.
const VARIANTE_MAX := 3
## Borne du champ « boss » relu (dégâts, semaine) : une valeur plus grande est ramenée à elle.
const BOSS_MAX := 1000000000


## Le boss capturé et toutes ses variantes occupent une seule place en compétition.
## Le niveau gagné ici départage les exemplaires. À égalité la capture locale reste.
## Un bébé ou une sauvage de la même espèce est un individu indépendant.
static func pour_competition(creatures: Array) -> Array[Dictionary]:
	var equipe: Array[Dictionary] = []
	var places := {}
	for c: Variant in creatures:
		if not c is Dictionary:
			continue
		if c.get("boss", false) and c.has("espece"):
			if places.has(c.espece):
				var rang: int = places[c.espece]
				var autre := equipe[rang]
				if c.niveau > autre.niveau or (c.niveau == autre.niveau and autre.has("objet_steam") and not c.has("objet_steam")):
					equipe[rang] = c
				continue
			places[c.espece] = equipe.size()
		equipe.append(c)
	return equipe


## Les créatures de la partie qui forment l'équipe-fantôme : les plus hauts niveaux d'abord, à égalité la plus
## ancienne (uid). Une rare ne passe pas avant (rien de ce qui se vend ne rend plus fort, AGENTS.md Modèle).
static func choisir(creatures: Array) -> Array[Dictionary]:
	var liste: Array[Dictionary] = []
	for creature: Dictionary in pour_competition(creatures):
		if not creature.get("en_nurserie", false):
			liste.append(creature)
	liste.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.get("niveau", 1)) != int(b.get("niveau", 1)):
			return int(a.get("niveau", 1)) > int(b.get("niveau", 1))
		return int(a.get("uid", 0)) < int(b.get("uid", 0)))
	return liste.slice(0, TAILLE_EQUIPE)


## Le résumé publié : [{espece, variante, niveau}] des créatures choisies, et leurs « accessoires » s'il y en a.
static func resumer(creatures: Array) -> Array[Dictionary]:
	var equipe: Array[Dictionary] = []
	for creature: Dictionary in choisir(creatures):
		equipe.append({"espece": str(creature.get("espece", "")), "variante": int(creature.get("variante", 0)),
			"niveau": int(creature.get("niveau", 1))})
		if not creature.get("accessoires", {}).is_empty():
			equipe[-1].accessoires = creature.accessoires.duplicate()
	return equipe


## Le petit fichier d'une équipe (résumée ou non), avec la part du boss de la semaine {d, s} si elle est donnée.
static func vers_octets(equipe: Array, boss: Dictionary = {}) -> PackedByteArray:
	var lignes: Array = []
	for membre: Variant in equipe:
		if membre is Dictionary:
			lignes.append({"espece": str((membre as Dictionary).get("espece", "")),
				"variante": int((membre as Dictionary).get("variante", 0)),
				"niveau": int((membre as Dictionary).get("niveau", 1))})
			var codes := Cosmetiques.codes((membre as Dictionary).get("accessoires", {}))
			if not codes.is_empty():
				lignes[-1].acc = codes
	var fichier := {"v": VERSION, "equipe": lignes}
	if not boss.is_empty():
		fichier["boss"] = {"d": int(boss.get("d", 0)), "s": int(boss.get("s", 0))}
	return JSON.stringify(fichier, "", true).to_utf8_buffer()


## Relit le fichier d'un ami : l'équipe [{espece, variante, niveau}], ou [] s'il est refusé. Seules les espèces de
## `especes` (ids de especes.json) passent ; niveaux bornés à 1..niveau_max, variante inconnue = normale.
static func depuis_octets(octets: PackedByteArray, especes: PackedStringArray, niveau_max: int) -> Array[Dictionary]:
	return lire(octets, especes, niveau_max)["equipe"]


## Comme depuis_octets, plus la part du boss de la semaine : {equipe, boss}. `boss` vaut {d, s} (entiers ≥ 0) ou {}
## quand le champ manque, est mal formé, ou que l'équipe est refusée. La semaine est jugée par BossSemaine.
static func lire(octets: PackedByteArray, especes: PackedStringArray, niveau_max: int) -> Dictionary:
	var lu := {"equipe": _equipe_relue(octets, especes, niveau_max), "boss": {}}
	if (lu.equipe as Array).is_empty():
		return lu
	var lecteur: JSON = JSON.new()
	if lecteur.parse(octets.get_string_from_utf8()) != OK or not lecteur.data is Dictionary:
		return lu
	var champ: Variant = (lecteur.data as Dictionary).get("boss", null)
	if champ is Dictionary and _entier_positif((champ as Dictionary).get("d")) \
			and _entier_positif((champ as Dictionary).get("s")):
		lu.boss = {"d": int(minf(float((champ as Dictionary).d), BOSS_MAX)),
			"s": int(minf(float((champ as Dictionary).s), BOSS_MAX))}
	return lu


static func _equipe_relue(octets: PackedByteArray, especes: PackedStringArray, niveau_max: int) -> Array[Dictionary]:
	var equipe: Array[Dictionary] = []
	if octets.is_empty() or octets.size() > OCTETS_MAX:
		return equipe
	# JSON.parse rend un code sans écrire d'erreur (JSON.parse_string en écrirait une, et le banc la compterait).
	var lecteur: JSON = JSON.new()
	if lecteur.parse(octets.get_string_from_utf8()) != OK or not lecteur.data is Dictionary:
		return equipe
	var donnees: Dictionary = lecteur.data
	var membres: Variant = donnees.get("equipe", null)
	if not _est_nombre(donnees.get("v", null)) or int(donnees["v"]) != VERSION or not membres is Array \
			or (membres as Array).size() > TAILLE_EQUIPE:
		return equipe
	for membre: Variant in membres:
		if not membre is Dictionary:
			continue
		var fiche: Dictionary = membre
		var espece: Variant = fiche.get("espece", null)
		if not espece is String or not especes.has(espece) or not _est_nombre(fiche.get("niveau", null)):
			continue
		var variante: int = int(fiche.get("variante", 0)) if _est_nombre(fiche.get("variante", null)) else 0
		equipe.append({"espece": espece, "variante": variante if variante >= 0 and variante <= VARIANTE_MAX else 0,
			"niveau": clampi(int(fiche["niveau"]), 1, maxi(1, niveau_max))})
		var accessoires := Cosmetiques.depuis_codes(fiche.get("acc"))
		if not accessoires.is_empty():
			equipe[-1].accessoires = accessoires
	return equipe


static func _est_nombre(valeur: Variant) -> bool:
	return (valeur is float or valeur is int) and is_finite(float(valeur))


static func _entier_positif(valeur: Variant) -> bool:
	return _est_nombre(valeur) and float(valeur) >= 0.0 and float(valeur) == floorf(float(valeur))
