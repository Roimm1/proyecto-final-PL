%{
#include "netconfigFunciones.h"

extern int yylex(void);
void yyerror(char const *msg);
%}

%union {
	char *cadena;
}

%token HOSTS FIN SWITCH ROUTER IP LOOPBACK
%token GROUP_VARS USUARIO PASSWORD BECOME YES NO
%token PLAYBOOK DISPOSITIVO INTERFAZ DIRECCION MASCARA ACTIVAR DESACTIVAR
%token BACKUP RECUPERAR SHOW INTERFACES CONFIGURACION VERSION CDP LLDP
%token MODO ACCESS TRUNK VLAN NOMBRE SPANNING_TREE RAPID_PVST VTP TRANSPARENTE
%token OSPF RED AREA PASIVA ACL PERMIT DENY TCP UDP ANY PUERTO
%token COMANDO BLOQUE SUBCOMANDO
%token <cadena> IPV4 ID CADENA NUMERO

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
	| bloquePlaybook
	;

bloqueHosts : HOSTS listaDispositivos FIN HOSTS
	{ generarHosts(); estado.tieneHosts = true; }
	;

listaDispositivos : listaDispositivos dispositivo
	| dispositivo
	;

dispositivo : SWITCH ID IP IPV4 loopbackOpcional
	{
		strcpy(estado.nombreActual, $2);
		validarIP($4);
		strcpy(estado.ipActual, $4);
		if (estado.tieneLoopback) {
			validarIP(estado.loopbackActual);
			agregarSwitch(estado.nombreActual, estado.ipActual, estado.loopbackActual);
		}
		else agregarSwitch(estado.nombreActual, estado.ipActual, NULL);
		estado.tieneLoopback = false;
	}
	| SWITCH ID error
		{ yyerror("Se esperaba IP seguido de una direccion tras el nombre del switch."); }
	| ROUTER ID IP IPV4 loopbackOpcional
	{
		strcpy(estado.nombreActual, $2);
		validarIP($4);
		strcpy(estado.ipActual, $4);
		if (estado.tieneLoopback) {
			validarIP(estado.loopbackActual);
			agregarRouter(estado.nombreActual, estado.ipActual, estado.loopbackActual);
		}
		else agregarRouter(estado.nombreActual, estado.ipActual, NULL);
		estado.tieneLoopback = false;
	}
	| ROUTER ID error
		{ yyerror("Se esperaba IP seguido de una direccion tras el nombre del router."); }
	;

loopbackOpcional : LOOPBACK IPV4
	{
		strcpy(estado.loopbackActual, $2);
		estado.tieneLoopback = true;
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
		if (estado.tieneGvUsuario) yyerror("El campo USUARIO aparece mas de una vez en GROUP_VARS.");
		strcpy(estado.gvUsuario, $2);
		estado.tieneGvUsuario = true;
	}
	| PASSWORD ID
	{
		if (estado.tieneGvPassword) yyerror("El campo PASSWORD aparece mas de una vez en GROUP_VARS.");
		strcpy(estado.gvPassword, $2);
		estado.tieneGvPassword = true;
	}
	| BECOME YES
	{
		if (estado.tieneGvBecome) yyerror("El campo BECOME aparece mas de una vez en GROUP_VARS.");
		strcpy(estado.gvBecome, "yes");
		estado.tieneGvBecome = true;
	}
	| BECOME NO
	{
		if (estado.tieneGvBecome) yyerror("El campo BECOME aparece mas de una vez en GROUP_VARS.");
		strcpy(estado.gvBecome, "no");
		estado.tieneGvBecome = true;
	}
	;

bloquePlaybook : PLAYBOOK { iniciarPlaybook(); } opcionBackup opcionRecuperar listaDispositivos_playbook FIN PLAYBOOK
	{ cerrarPlaybook(); estado.tienePlaybook = true; }
	;

opcionBackup : BACKUP
	{
		if (estado.tieneRecuperar) yyerror("No se puede usar BACKUP y RECUPERAR a la vez.");
		estado.tieneBackup = true;
		generarBackups();
	}
	| /* vacio */
	;

opcionRecuperar : listaRecuperar
	| /* vacio */
	;

listaRecuperar : listaRecuperar RECUPERAR ID
	{
		if (estado.tieneBackup) yyerror("No se puede usar BACKUP y RECUPERAR a la vez.");
		estado.tieneRecuperar = true;
		generarTaskRecuperar($3);
	}
	| RECUPERAR ID
	{
		if (estado.tieneBackup) yyerror("No se puede usar BACKUP y RECUPERAR a la vez.");
		estado.tieneRecuperar = true;
		generarTaskRecuperar($2);
	}
	;

listaDispositivos_playbook : listaDispositivos_playbook dispositivoPlaybook
	| dispositivoPlaybook
	;

dispositivoPlaybook : DISPOSITIVO ROUTER ID
	{
		strcpy(estado.tipoDispositivoActual, "router");
		strcpy(estado.nombreDispositivoActual, $3);
		validarDispositivoEnHosts($3, "router");
	}
	listaConfigRouter FIN DISPOSITIVO
	| DISPOSITIVO SWITCH ID
	{
		strcpy(estado.tipoDispositivoActual, "switch");
		strcpy(estado.nombreDispositivoActual, $3);
		validarDispositivoEnHosts($3, "switch");
	}
	listaConfigSwitch FIN DISPOSITIVO
	;

listaConfigRouter : listaConfigRouter configRouter
	| /* vacio */
	;

configRouter : bloqueInterfazRouter
	| bloqueOspf
	| bloqueAcl
	| CDP ACTIVAR
		{ generarTaskCdpLldp("cdp"); }
	| LLDP ACTIVAR
		{ generarTaskCdpLldp("lldp"); }
	| bloqueShow
	| COMANDO CADENA
		{ generarTaskComando($2); }
	| bloqueComandoGenerico
	;

listaConfigSwitch : listaConfigSwitch configSwitch
	| /* vacio */
	;

configSwitch : bloqueInterfazSwitch
	| VLAN NUMERO NOMBRE ID
		{ generarTaskVlan($2, $4); }
	| VLAN NUMERO
		{ generarTaskVlan($2, NULL); }
	| SPANNING_TREE RAPID_PVST
		{ generarTaskSpanningTree("rapid-pvst"); }
	| VTP TRANSPARENTE
		{ generarTaskVtp("transparent"); }
	| CDP ACTIVAR
		{ generarTaskCdpLldp("cdp"); }
	| LLDP ACTIVAR
		{ generarTaskCdpLldp("lldp"); }
	| bloqueShow
	| COMANDO CADENA
		{ generarTaskComando($2); }
	| bloqueComandoGenerico
	;

bloqueInterfazRouter : INTERFAZ ID
	{
		strcpy(estado.interfazActual, $2);
		estado.tieneDireccion = false;
		estado.activarInterfaz = true;
	}
	listaConfigInterfazRouter FIN INTERFAZ
	{
		if (!estado.tieneDireccion)
			yyerror("Se esperaba DIRECCION dentro de INTERFAZ para un router.");
		generarTaskInterfazRouter(estado.interfazActual, estado.ipInterfazActual, estado.mascaraInterfazActual, estado.activarInterfaz);
	}
	;

listaConfigInterfazRouter : listaConfigInterfazRouter configInterfazRouter
	| /* vacio */
	;

configInterfazRouter : DIRECCION IPV4 MASCARA IPV4
	{
		strcpy(estado.ipInterfazActual, $2);
		strcpy(estado.mascaraInterfazActual, $4);
		estado.tieneDireccion = true;
	}
	| ACTIVAR   { estado.activarInterfaz = true; }
	| DESACTIVAR { estado.activarInterfaz = false; }
	;

bloqueInterfazSwitch : INTERFAZ ID
	{
		strcpy(estado.interfazActual, $2);
		estado.tieneModo = false;
		estado.tieneVlanInterfaz = false;
	}
	listaConfigInterfazSwitch FIN INTERFAZ
	{
		if (!estado.tieneModo)
			yyerror("Se esperaba MODO dentro de INTERFAZ para un switch.");
		generarTaskInterfazSwitch(estado.interfazActual, estado.modoInterfazActual, estado.tieneVlanInterfaz ? estado.vlanInterfazActual : NULL);
	}
	;

listaConfigInterfazSwitch : listaConfigInterfazSwitch configInterfazSwitch
	| /* vacio */
	;

configInterfazSwitch : MODO ACCESS
	{
		strcpy(estado.modoInterfazActual, "access");
		estado.tieneModo = true;
	}
	| MODO TRUNK
	{
		strcpy(estado.modoInterfazActual, "trunk");
		estado.tieneModo = true;
	}
	| VLAN NUMERO
	{
		strcpy(estado.vlanInterfazActual, $2);
		estado.tieneVlanInterfaz = true;
	}
	;

bloqueOspf : OSPF NUMERO
	{ strcpy(estado.ospfProceso, $2); }
	listaConfigOspf FIN OSPF
	{ generarTaskOspf(); }
	;

listaConfigOspf : listaConfigOspf configOspf
	| /* vacio */
	;

configOspf : RED IPV4 MASCARA IPV4 AREA NUMERO
	{ agregarRedOspf($2, $4, $6); }
	| PASIVA ID
	{ agregarPasivaOspf($2); }
	;

bloqueAcl : ACL ID
	{ strcpy(estado.aclNombre, $2); }
	listaReglas FIN ACL
	{ generarTaskAcl(); }
	;

listaReglas : listaReglas regla
	| regla
	;

regla : PERMIT TCP IPV4 IPV4 ANY PUERTO NUMERO
	{ agregarReglaAcl("permit", "tcp", $3, $4, $7); }
	| PERMIT UDP IPV4 IPV4 ANY PUERTO NUMERO
	{ agregarReglaAcl("permit", "udp", $3, $4, $7); }
	| DENY TCP ANY ANY PUERTO NUMERO
	{ agregarReglaAcl("deny", "tcp", "any", "any", $6); }
	| DENY UDP ANY ANY PUERTO NUMERO
	{ agregarReglaAcl("deny", "udp", "any", "any", $6); }
	;

bloqueShow : SHOW INTERFACES
	{ generarTaskShow("show interfaces", "interfaces"); }
	| SHOW CONFIGURACION
	{ generarTaskShow("show running-config", "configuracion"); }
	| SHOW VERSION
	{ generarTaskShow("show version", "version"); }
	| SHOW IP
	{ generarTaskShow("show ip interface brief", "ip_interface_brief"); }
	;

bloqueComandoGenerico : BLOQUE CADENA
	{ strcpy(estado.bloqueParents, $2); }
	listaSubcomandos FIN BLOQUE
	{ generarTaskBloqueGenerico(); }
	;

listaSubcomandos : listaSubcomandos SUBCOMANDO CADENA
	{ agregarSubcomando($3); }
	| SUBCOMANDO CADENA
	{ agregarSubcomando($2); }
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
	if (!estado.tienePlaybook) {
		fprintf(stderr, "Error. Es obligatorio declarar un bloque PLAYBOOK.\n");
		exit(1);
	}
	if (argc == 2) fclose(yyin);
	free(estado.switches);
	free(estado.routers);
	return 0;
}

void yyerror(char const *msg) {
	if (strcmp(msg, "syntax error") == 0) return;
	fprintf(stderr, "Error en linea %d. %s\n", numLinea, msg);
	exit(1);
}
