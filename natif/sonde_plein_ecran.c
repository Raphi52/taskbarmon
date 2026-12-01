/*
 * Sonde du plein écran de Taskbar Mon.
 *
 * Pourquoi un programme à part : Godot ne voit pas les fenêtres des autres programmes, et la bande doit se
 * masquer quand une application est en plein écran. Le jeu lance cette sonde avec OS.execute_with_pipe et lui
 * écrit une ligne par interrogation ; elle répond aussitôt par UNE ligne JSON qui décrit la fenêtre au premier
 * plan. La décision (plein écran ou non) reste dans le jeu : scripts/plein_ecran.gd, couverte par les tests.
 *
 * Réponse :
 *   {"quns":5,"fenetre":[x,y,l,h],"ecran":[x,y,l,h],"principal":true,"barre_titre":true,"classe":"..."}
 *   quns        : SHQueryUserNotificationState (3 = jeu Direct3D en plein écran exclusif, 4 = mode présentation)
 *   fenetre     : cadre visible de la fenêtre au premier plan (DWMWA_EXTENDED_FRAME_BOUNDS), pixels physiques
 *   ecran       : écran qui porte cette fenêtre (rcMonitor), pixels physiques
 *   principal   : cet écran est l'écran principal (celui de la bande)
 *   barre_titre : la fenêtre a une barre de titre (une fenêtre agrandie en a une, un plein écran non)
 *   classe      : classe Windows de la fenêtre (le bureau et la barre des tâches sont exclus par le jeu)
 *
 * Fin : stdin fermé (le jeu s'est arrêté) ou ligne commençant par « q ».
 * Construire : natif\construire.ps1 (MSVC).
 */
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <shellapi.h>
#include <dwmapi.h>
#include <fcntl.h>
#include <io.h>
#include <stdio.h>

static void nettoyer_classe(char *texte) {
	for (char *c = texte; *c; c++) {
		if (*c == '"' || *c == '\\' || (unsigned char)*c < 0x20 || (unsigned char)*c > 0x7e) {
			*c = '_';
		}
	}
}

static void repondre(void) {
	QUERY_USER_NOTIFICATION_STATE quns = (QUERY_USER_NOTIFICATION_STATE)0;
	if (FAILED(SHQueryUserNotificationState(&quns))) {
		quns = (QUERY_USER_NOTIFICATION_STATE)0;
	}
	RECT fenetre = { 0, 0, 0, 0 };
	RECT ecran = { 0, 0, 0, 0 };
	int principal = 0;
	int barre_titre = 0;
	char classe[128] = "";
	HWND premier_plan = GetForegroundWindow();
	if (premier_plan != NULL) {
		if (FAILED(DwmGetWindowAttribute(premier_plan, DWMWA_EXTENDED_FRAME_BOUNDS, &fenetre, sizeof fenetre))) {
			GetWindowRect(premier_plan, &fenetre);
		}
		MONITORINFO infos;
		infos.cbSize = sizeof infos;
		if (GetMonitorInfoW(MonitorFromWindow(premier_plan, MONITOR_DEFAULTTONEAREST), &infos)) {
			ecran = infos.rcMonitor;
			principal = (infos.dwFlags & MONITORINFOF_PRIMARY) != 0;
		}
		barre_titre = (GetWindowLongW(premier_plan, GWL_STYLE) & WS_CAPTION) == WS_CAPTION;
		GetClassNameA(premier_plan, classe, (int)sizeof classe);
		nettoyer_classe(classe);
	}
	printf("{\"quns\":%d,\"fenetre\":[%ld,%ld,%ld,%ld],\"ecran\":[%ld,%ld,%ld,%ld],"
		"\"principal\":%s,\"barre_titre\":%s,\"classe\":\"%s\"}\n",
		(int)quns,
		fenetre.left, fenetre.top, fenetre.right - fenetre.left, fenetre.bottom - fenetre.top,
		ecran.left, ecran.top, ecran.right - ecran.left, ecran.bottom - ecran.top,
		principal ? "true" : "false", barre_titre ? "true" : "false", classe);
	fflush(stdout);
}

int main(void) {
	/* Mêmes pixels physiques que Godot (qui est « per-monitor DPI aware ») : sans cela, à 150 % d'échelle,
	   Windows rendrait des coordonnées réduites et un plein écran ne couvrirait plus l'écran mesuré. */
	SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2);
	/* « \n » seul : le jeu lit les lignes avec FileAccess.get_line. */
	_setmode(_fileno(stdout), _O_BINARY);
	char ligne[64];
	while (fgets(ligne, (int)sizeof ligne, stdin) != NULL) {
		if (ligne[0] == 'q') {
			break;
		}
		repondre();
	}
	return 0;
}
