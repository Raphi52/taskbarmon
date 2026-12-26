## Les poses du combat, en pur calcul : un temps entre, une pose sort. Rien n'est gardé, tout se teste sans écran.
## `t` se compte en secondes autour du contact : négatif avant, zéro au coup, positif après.
extends RefCounted

## Le flash se joue avant le coup, l'attaque part à DEPART et touche à zéro.
const FLASH_DEBUT := -1.42
const FLASH := 1.12
const DEPART := -0.16
const ANTICIPATION := -0.46
const RETOUR := 0.52
const RETOUR_SPECIAL := 0.86
## La riposte, comptée depuis le coup de l'équipe. Le flash du boss la retarde.
const RIPOSTE := 0.78
const FLASH_BOSS := 0.42
const RIPOSTE_BOSS := 1.72
## Sous cette durée de coup (démonstration), la scène garde les élans sans flash.
const COUP_LENT := 2.6


class Pose:
	## 0 : à sa place. 1 : là où il frappe (au contact, ou en avant-scène pour une spéciale). Négatif : il prend son élan.
	var avance := 0.0
	var saut := 0.0
	var etire := Vector2.ONE
	var penche := 0.0
	var biais := 0.0
	## Décalage en part de sa taille, dans le sens opposé à la cible.
	var recul := 0.0


static func cloche(t: float, debut: float, fin: float, fondu: float) -> float:
	return clampf((t - debut) / fondu, 0.0, 1.0) * clampf((fin - t) / fondu, 0.0, 1.0)


static func sortie(t: float) -> float:
	return 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 4.0)


## Au repos : il respire, se balance d'un pied sur l'autre, tourne le regard vers l'adversaire et sautille parfois.
static func repos(temps: float, rang: int) -> Pose:
	var p := Pose.new()
	var souffle := sin(temps * 2.7 + rang * 1.7)
	p.etire = Vector2(1.0 - 0.012 * souffle, 1.0 + 0.020 * souffle)
	p.penche = 0.018 * sin(temps * 1.1 + rang * 2.3)
	var cycle := fposmod(temps + rang * 2.9, 7.0)
	var regard := smoothstep(3.6, 3.95, cycle) * (1.0 - smoothstep(5.2, 5.6, cycle))
	p.biais = 0.055 * regard + 0.014 * sin(temps * 1.7 + rang)
	p.etire.x *= 1.0 - 0.025 * regard
	var bond := clampf((cycle - 0.4) / 0.46, 0.0, 1.0)
	p.saut = 0.045 * sin(PI * bond)
	var appui := cloche(cycle, 0.22, 0.4, 0.09) + cloche(cycle, 0.86, 1.04, 0.09)
	p.etire *= Vector2(1.0 + 0.035 * appui, 1.0 - 0.045 * appui)
	return p


## Celui qui frappe : il se jette sur la cible, ou s'avance à l'abri du flash et lance sa spéciale à distance.
static func frappe(t: float, speciale: bool) -> Pose:
	var p := Pose.new()
	if speciale:
		return _lance(t)
	if t < ANTICIPATION or t > RETOUR:
		return p
	if t < DEPART:
		var u := smoothstep(ANTICIPATION, DEPART - 0.06, t)
		p.avance = -0.10 * u
		p.etire = Vector2(1.0 + 0.11 * u, 1.0 - 0.13 * u)
		p.penche = -0.10 * u
		p.biais = -0.12 * u
	elif t < 0.0:
		var u := inverse_lerp(DEPART, 0.0, t)
		p.avance = lerpf(-0.10, 1.0, u * u)
		p.saut = 0.16 * sin(PI * u)
		p.etire = Vector2(1.0 + 0.20 * sin(PI * minf(1.0, u * 1.3)), 1.0 - 0.10 * u)
		p.penche = lerpf(-0.10, 0.16, u)
		p.biais = lerpf(-0.12, 0.16, u)
	else:
		var u := smoothstep(0.12, RETOUR, t)
		var choc := 1.0 - smoothstep(0.0, 0.14, t)
		p.avance = 1.0 - u
		p.saut = 0.10 * sin(PI * u)
		p.etire = Vector2(1.0 - 0.13 * choc, 1.0 + 0.10 * choc)
		p.penche = 0.16 * (1.0 - u)
		p.biais = 0.10 * (1.0 - u)
	return p


## Déjà en avant-scène quand la bande s'ouvre : il se ramasse, se détend au départ, puis rentre d'un bond.
static func _lance(t: float) -> Pose:
	var p := Pose.new()
	if t < -0.62 or t > RETOUR_SPECIAL:
		return p
	var retour := smoothstep(0.46, RETOUR_SPECIAL, t)
	p.avance = smoothstep(-0.62, -0.34, t) - retour
	var ramasse := smoothstep(-0.42, DEPART - 0.02, t) * (1.0 - smoothstep(DEPART - 0.02, DEPART + 0.06, t))
	var detente := smoothstep(DEPART, DEPART + 0.07, t) * (1.0 - smoothstep(0.16, 0.42, t))
	p.etire = Vector2(1.0 + 0.12 * ramasse + 0.10 * detente, 1.0 - 0.14 * ramasse + 0.03 * detente)
	p.penche = -0.09 * ramasse + 0.09 * detente
	p.biais = -0.12 * ramasse + 0.13 * detente
	# Le recul de l'attaque, puis le bond du retour.
	p.recul = 0.05 * detente
	p.saut = 0.16 * sin(PI * retour)
	return p


## Celui qui encaisse, du contact au retour en place. `force` : 1 pour un coup, plus pour une spéciale.
static func encaisse(t: float, force: float) -> Pose:
	var p := Pose.new()
	if t < 0.0 or t > 0.7:
		return p
	var elan := sortie(t / 0.12) * (1.0 - smoothstep(0.22, 0.7, t))
	p.recul = (0.11 * elan + 0.018 * sin(t * 74.0) * (1.0 - t / 0.7)) * force
	p.penche = -0.10 * elan * force
	p.etire = Vector2(1.0 - 0.11 * elan, 1.0 + 0.05 * elan) if t > 0.07 else Vector2(1.12, 0.86)
	return p


## Rien ne bouge avant le contact, puis la secousse s'éteint vite.
static func secousse(t: float, force: float) -> Vector2:
	if t < 0.0 or t > 0.5:
		return Vector2.ZERO
	var reste := pow(1.0 - t / 0.5, 2.0) * force
	return Vector2(sin(t * 82.0), 0.7 * cos(t * 67.0)) * reste


## Obscurité de la scène, du début du flash à la fin de l'impact.
static func obscurite(t: float) -> float:
	return smoothstep(FLASH_DEBUT, FLASH_DEBUT + 0.16, t) * (1.0 - smoothstep(0.34, 0.66, t))
