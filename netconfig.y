%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdbool.h>
#include <sys/stat.h>

extern int numLinea;
extern int yylex(void);
void yyerror(char const *msg);

typedef struct {
	char nombre[64];
	char ip[20];
	char loopback[20];
} Dispositivo;

Dispositivo *switches = NULL;
Dispositivo *routers  = NULL;
int numSwitches   = 0;
int numRouters    = 0;
char nombreActual[64];
char ipActual[20];
char loopbackActual[20];
bool tieneLoopback = false;
char gvUsuario[64]  = "sshuser";
char gvPassword[64] = "cisco";
char gvBecome[4]    = "yes";
bool tieneGvUsuario  = false;
bool tieneGvPassword = false;
bool tieneGvBecome   = false;

bool validarOctetos(char *ip) {
	int primerOcteto, segundoOcteto, tercerOcteto, cuartoOcteto;
	if (sscanf(ip, "%d.%d.%d.%d", &primerOcteto, &segundoOcteto, &tercerOcteto, &cuartoOcteto) != 4) return false;
	return (primerOcteto >= 0 && primerOcteto <= 255 && segundoOcteto >= 0 && segundoOcteto <= 255 && tercerOcteto >= 0 && tercerOcteto <= 255 && cuartoOcteto >= 0 && cuartoOcteto <= 255);
}

void comprobarIPReservada(char *ip) {
	int primerOcteto, segundoOcteto, tercerOcteto, cuartoOcteto;
	sscanf(ip, "%d.%d.%d.%d", &primerOcteto, &segundoOcteto, &tercerOcteto, &cuartoOcteto);
	if (primerOcteto == 0) {
		fprintf(stderr, "Error en linea %d. La IP %s es una direccion no especificada (0.x.x.x).\n", numLinea, ip);
		exit(1);
	}
	if (primerOcteto == 127) {
		fprintf(stderr, "Error en linea %d. La IP %s es una direccion de loopback del sistema (127.x.x.x).\n", numLinea, ip);
		exit(1);
	}
	if (primerOcteto == 169 && segundoOcteto == 254) {
		fprintf(stderr, "Error en linea %d. La IP %s es una direccion APIPA de autoconfiguracion (169.254.x.x).\n", numLinea, ip);
		exit(1);
	}
	if (primerOcteto >= 224 && primerOcteto <= 239) {
		fprintf(stderr, "Error en linea %d. La IP %s es una direccion multicast (224.x.x.x - 239.x.x.x).\n", numLinea, ip);
		exit(1);
	}
	if (primerOcteto == 255 && segundoOcteto == 255 && tercerOcteto == 255 && cuartoOcteto == 255) {
		fprintf(stderr, "Error en linea %d. La IP %s es la direccion de broadcast limitado (255.255.255.255).\n", numLinea, ip);
		exit(1);
	}
}

bool ipDuplicada(char *ip) {
	for (int i = 0; i < numSwitches; i++) {
		if (strcmp(switches[i].ip, ip) == 0) return true;
		if (switches[i].loopback[0] != '\0' && strcmp(switches[i].loopback, ip) == 0) return true;
	}
	for (int i = 0; i < numRouters; i++) {
		if (strcmp(routers[i].ip, ip) == 0) return true;
		if (routers[i].loopback[0] != '\0' && strcmp(routers[i].loopback, ip) == 0) return true;
	}
	return false;
}

void validarIP(char *ip) {
	if (!validarOctetos(ip)) {
		fprintf(stderr, "Error en linea %d. La IP %s tiene octetos fuera del rango 0-255.\n", numLinea, ip);
		exit(1);
	}
	comprobarIPReservada(ip);
	if (ipDuplicada(ip)) {
		fprintf(stderr, "Error en linea %d. La IP %s ya esta asignada a otro dispositivo.\n", numLinea, ip);
		exit(1);
	}
}

void agregarSwitch(char *nombre, char *ip, char *loopback) {
	switches = realloc(switches, (numSwitches + 1) * sizeof(Dispositivo));
	strcpy(switches[numSwitches].nombre, nombre);
	strcpy(switches[numSwitches].ip, ip);
	if (loopback != NULL) strcpy(switches[numSwitches].loopback, loopback);
	else switches[numSwitches].loopback[0] = '\0';
	numSwitches++;
}

void agregarRouter(char *nombre, char *ip, char *loopback) {
	routers = realloc(routers, (numRouters + 1) * sizeof(Dispositivo));
	strcpy(routers[numRouters].nombre, nombre);
	strcpy(routers[numRouters].ip, ip);
	if (loopback != NULL) strcpy(routers[numRouters].loopback, loopback);
	else routers[numRouters].loopback[0] = '\0';
	numRouters++;
}

void inicializarDirectorios() {
	mkdir("configuracion", 0775);
	mkdir("configuracion/group_vars", 0775);
}

void generarHosts() {
	FILE *f = fopen("configuracion/hosts", "w");
	if (f == NULL) {
		fprintf(stderr, "ERROR: No se pudo crear el fichero hosts.\n");
		return;
	}
	fprintf(f, "[switches]\n");
	for (int i = 0; i < numSwitches; i++) {
		fprintf(f, "%s ansible_host=%s", switches[i].nombre, switches[i].ip);
		if (switches[i].loopback[0] != '\0') fprintf(f, " loopback_ip=%s", switches[i].loopback);
		fprintf(f, "\n");
	}
	fprintf(f, "\n[routers]\n");
	for (int i = 0; i < numRouters; i++) {
		fprintf(f, "%s ansible_host=%s", routers[i].nombre, routers[i].ip);
		if (routers[i].loopback[0] != '\0') fprintf(f, " loopback_ip=%s", routers[i].loopback);
		fprintf(f, "\n");
	}
	fprintf(f, "\n[cisco:children]\nswitches\nrouters\n");
	fclose(f);
	printf("Fichero configuracion/hosts generado correctamente.\n");
}

void generarGroupVars() {
	FILE *f = fopen("configuracion/group_vars/cisco.yml", "w");
	if (f == NULL) {
		fprintf(stderr, "ERROR: No se pudo crear el fichero group_vars/cisco.yml.\n");
		return;
	}
	fprintf(f, "ansible_ssh_user: %s\n", gvUsuario);
	fprintf(f, "ansible_password: %s\n", gvPassword);
	fprintf(f, "ansible_become: %s\n", gvBecome);
	fprintf(f, "ansible_connection: network_cli\n");
	fprintf(f, "ansible_network_os: ios\n");
	fprintf(f, "ansible_become_method: enable\n");
	fprintf(f, "ansible_ssh_common_args: '-o StrictHostKeyChecking=no'\n");
	fclose(f);
	printf("Fichero configuracion/group_vars/cisco.yml generado correctamente.\n");
}

void generarAnsibleCfg() {
	FILE *f = fopen("configuracion/ansible.cfg", "w");
	if (f == NULL) {
		fprintf(stderr, "ERROR: No se pudo crear el fichero ansible.cfg.\n");
		return;
	}
	fprintf(f, "[defaults]\n");
	fprintf(f, "inventory=/etc/ansible/hosts\n");
	fclose(f);
	printf("Fichero configuracion/ansible.cfg generado correctamente.\n");
}
%}

%union {
	char *cadena;
}

%token HOSTS FIN SWITCH ROUTER IP LOOPBACK
%token GROUP_VARS USUARIO PASSWORD BECOME YES NO
%token <cadena> IPV4 ID

%start programa

%%

programa : listaBloques
	{ generarGroupVars(); generarAnsibleCfg(); }
	;

listaBloques : listaBloques bloque
	| /* vacio */
	;

bloque : bloqueHosts
	| bloqueGroupVars
	;

bloqueHosts : HOSTS listaDispositivos FIN HOSTS
	{ generarHosts(); free(switches); free(routers); }
	;

listaDispositivos : listaDispositivos dispositivo
	| dispositivo
	;

dispositivo : SWITCH ID IP IPV4 loopbackOpcional
	{
		strcpy(nombreActual, $2);
		validarIP($4);
		strcpy(ipActual, $4);
		if (tieneLoopback) {
			validarIP(loopbackActual);
			agregarSwitch(nombreActual, ipActual, loopbackActual);
		}
		else agregarSwitch(nombreActual, ipActual, NULL);
		tieneLoopback = false;
	}
	| SWITCH ID error
		{ yyerror("Se esperaba IP seguido de una direccion tras el nombre del switch."); }
	| ROUTER ID IP IPV4 loopbackOpcional
	{
		strcpy(nombreActual, $2);
		validarIP($4);
		strcpy(ipActual, $4);
		if (tieneLoopback) {
			validarIP(loopbackActual);
			agregarRouter(nombreActual, ipActual, loopbackActual);
		}
		else agregarRouter(nombreActual, ipActual, NULL);
		tieneLoopback = false;
	}
	| ROUTER ID error
		{ yyerror("Se esperaba IP seguido de una direccion tras el nombre del router."); }
	;

loopbackOpcional : LOOPBACK IPV4
	{
		strcpy(loopbackActual, $2);
		tieneLoopback = true;
	}
	|
	;

bloqueGroupVars : GROUP_VARS listaGroupVars FIN GROUP_VARS
	;

listaGroupVars : listaGroupVars campoGroupVars
	| 
	;

campoGroupVars : USUARIO ID
	{
		if (tieneGvUsuario) yyerror("El campo USUARIO aparece mas de una vez en GROUP_VARS.");
		strcpy(gvUsuario, $2);
		tieneGvUsuario = true;
	}
	| PASSWORD ID
	{
		if (tieneGvPassword) yyerror("El campo PASSWORD aparece mas de una vez en GROUP_VARS.");
		strcpy(gvPassword, $2);
		tieneGvPassword = true;
	}
	| BECOME YES
	{
		if (tieneGvBecome) yyerror("El campo BECOME aparece mas de una vez en GROUP_VARS.");
		strcpy(gvBecome, "yes");
		tieneGvBecome = true;
	}
	| BECOME NO
	{
		if (tieneGvBecome) yyerror("El campo BECOME aparece mas de una vez en GROUP_VARS.");
		strcpy(gvBecome, "no");
		tieneGvBecome = true;
	}
	;

%%

int main(int argc, char *argv[]) {
	extern FILE *yyin;
	switch (argc) {
		case 1:
			yyin = stdin;
			break;
		case 2:
			yyin = fopen(argv[1], "r");
			if (yyin == NULL) {
				fprintf(stderr, "ERROR: No se pudo abrir '%s'\n", argv[1]);
				return 1;
			}
			break;
		default:
			fprintf(stderr, "Uso: %s [fichero_entrada]\n", argv[0]);
			return 1;
	}
	inicializarDirectorios();
	yyparse();
	if (argc == 2) fclose(yyin);
	return 0;
}

void yyerror(char const *msg) {
	if (strcmp(msg, "syntax error") == 0) return;
	fprintf(stderr, "Error en linea %d. %s\n", numLinea, msg);
	exit(1);
}
