#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdbool.h>
#include <sys/stat.h>

#define MAX_REDES     32
#define MAX_PASIVAS   32
#define MAX_REGLAS    32
#define MAX_SUBCMDS   32

typedef struct {
	char nombre[64];
	char ip[20];
	char loopback[20];
} Dispositivo;

typedef struct {
	Dispositivo *switches;
	Dispositivo *routers;
	int numSwitches;
	int numRouters;
	bool tieneHosts;
	bool tienePlaybook;
	bool tieneBackup;
	bool tieneRecuperar;
	char gvUsuario[64];
	char gvPassword[64];
	char gvBecome[4];
	bool tieneGvUsuario;
	bool tieneGvPassword;
	bool tieneGvBecome;
	char dispositivoActual[64];
	char tipoActual[10];
} EstadoCompilador;

typedef struct {
	char proceso[10];
	char redes[MAX_REDES][20];
	char mascaras[MAX_REDES][20];
	char areas[MAX_REDES][10];
	int numRedes;
	char pasivas[MAX_PASIVAS][64];
	int numPasivas;
} ConfigOspf;

typedef struct {
	char nombre[64];
	char acciones[MAX_REGLAS][10];
	char protocolos[MAX_REGLAS][5];
	char origenes[MAX_REGLAS][20];
	char wildcards[MAX_REGLAS][20];
	char puertos[MAX_REGLAS][10];
	int numReglas;
} ConfigAcl;

typedef struct {
	char parents[128];
	char subcomandos[MAX_SUBCMDS][128];
	int numSubcomandos;
} ConfigBloque;

extern char interfazActual[64];
extern char ipInterfazActual[20];
extern char mascaraInterfazActual[20];
extern bool activarInterfaz;
extern char modoInterfazActual[10];
extern char vlanInterfazActual[10];
extern bool tieneVlanInterfaz;
extern bool tieneDireccion;
extern bool tieneModo;
extern char nombreActual[64];
extern char ipActual[20];
extern char loopbackActual[20];
extern bool tieneLoopback;
extern EstadoCompilador estado;
extern ConfigOspf ospfActual;
extern ConfigAcl aclActual;
extern ConfigBloque bloqueActual;
extern FILE *fPlaybook;
extern int numTask;
extern int numLinea;

void inicializarEstado();
void inicializarDirectorios();
bool validarOctetos(char *ip);
void comprobarIPReservada(char *ip);
bool ipDuplicada(char *ip);
void validarIP(char *ip);
void agregarSwitch(char *nombre, char *ip, char *loopback);
void agregarRouter(char *nombre, char *ip, char *loopback);
void validarDispositivoEnHosts(char *nombre, char *tipo);
void generarHosts();
void generarGroupVars();
void generarAnsibleCfg();
void whenDispositivo(char *buf, int size);
void nombreTask(char *buf, int size, char *accion);
void escribirCabecera(char *nombre);
void escribirPie(char *parents, bool replaceBlock, char *when);
void generarBackups();
void iniciarPlaybook();
void cerrarPlaybook();
void generarTaskInterfazRouter(char *interfaz, char *ip, char *mascara, bool activar);
void generarTaskInterfazSwitch(char *interfaz, char *modo, char *vlan);
void generarTaskVlan(char *id, char *nombre);
void generarTaskSpanningTree(char *modo);
void generarTaskVtp(char *modo);
void generarTaskCdpLldp(char *protocolo);
void generarTaskComando(char *comando);
void generarTaskOspf();
void agregarRedOspf(char *red, char *mascara, char *area);
void agregarPasivaOspf(char *interfaz);
void generarTaskAcl();
void agregarReglaAcl(char *accion, char *protocolo, char *origen, char *wildcard, char *puerto);
void generarTaskBloqueGenerico();
void agregarSubcomando(char *subcomando);
void generarTaskShow(char *comando, char *fichero);
void generarTaskRecuperar(char *nombre);