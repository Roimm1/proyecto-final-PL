#include "netconfigFunciones.h"

EstadoCompilador estado;
ConfigOspf  ospfActual;
ConfigAcl   aclActual;
ConfigBloque bloqueActual;
FILE *fPlaybook = NULL;
int numTask = 1;

char interfazActual[64];
char ipInterfazActual[20];
char mascaraInterfazActual[20];
bool activarInterfaz = true;
char modoInterfazActual[10];
char vlanInterfazActual[10];
bool tieneVlanInterfaz = false;
bool tieneDireccion = false;
bool tieneModo = false;
char nombreActual[64];
char ipActual[20];
char loopbackActual[20];
bool tieneLoopback = false;

/* Inicializacion */

void inicializarEstado() {
	estado.switches       = NULL;
	estado.routers        = NULL;
	estado.numSwitches    = 0;
	estado.numRouters     = 0;
	estado.tieneHosts     = false;
	estado.tienePlaybook  = false;
	estado.tieneBackup    = false;
	estado.tieneRecuperar = false;
	estado.tieneGvUsuario  = false;
	estado.tieneGvPassword = false;
	estado.tieneGvBecome   = false;
	strcpy(estado.gvUsuario,  "sshuser");
	strcpy(estado.gvPassword, "cisco");
	strcpy(estado.gvBecome,   "yes");
}

void inicializarDirectorios() {
	mkdir("configuracion", 0775);
	mkdir("configuracion/group_vars", 0775);
}

/* Validaciones IP */

bool validarOctetos(char *ip) {
	int a, b, c, d;
	if (sscanf(ip, "%d.%d.%d.%d", &a, &b, &c, &d) != 4) return false;
	return (a >= 0 && a <= 255 && b >= 0 && b <= 255 &&
	        c >= 0 && c <= 255 && d >= 0 && d <= 255);
}

void comprobarIPReservada(char *ip) {
	int p1, p2, p3, p4;
	sscanf(ip, "%d.%d.%d.%d", &p1, &p2, &p3, &p4);
	if (p1 == 0)
		{ fprintf(stderr, "Error en linea %d. La IP %s es una direccion no especificada (0.x.x.x).\n", numLinea, ip); exit(1); }
	if (p1 == 127)
		{ fprintf(stderr, "Error en linea %d. La IP %s es una direccion de loopback del sistema (127.x.x.x).\n", numLinea, ip); exit(1); }
	if (p1 == 169 && p2 == 254)
		{ fprintf(stderr, "Error en linea %d. La IP %s es una direccion APIPA de autoconfiguracion (169.254.x.x).\n", numLinea, ip); exit(1); }
	if (p1 >= 224 && p1 <= 239)
		{ fprintf(stderr, "Error en linea %d. La IP %s es una direccion multicast (224.x.x.x - 239.x.x.x).\n", numLinea, ip); exit(1); }
	if (p1 == 255 && p2 == 255 && p3 == 255 && p4 == 255)
		{ fprintf(stderr, "Error en linea %d. La IP %s es la direccion de broadcast limitado (255.255.255.255).\n", numLinea, ip); exit(1); }
}

bool ipDuplicada(char *ip) {
	for (int i = 0; i < estado.numSwitches; i++) {
		if (strcmp(estado.switches[i].ip, ip) == 0) return true;
		if (estado.switches[i].loopback[0] != '\0' && strcmp(estado.switches[i].loopback, ip) == 0) return true;
	}
	for (int i = 0; i < estado.numRouters; i++) {
		if (strcmp(estado.routers[i].ip, ip) == 0) return true;
		if (estado.routers[i].loopback[0] != '\0' && strcmp(estado.routers[i].loopback, ip) == 0) return true;
	}
	return false;
}

void validarIP(char *ip) {
	if (!validarOctetos(ip))
		{ fprintf(stderr, "Error en linea %d. La IP %s tiene octetos fuera del rango 0-255.\n", numLinea, ip); exit(1); }
	comprobarIPReservada(ip);
	if (ipDuplicada(ip))
		{ fprintf(stderr, "Error en linea %d. La IP %s ya esta asignada a otro dispositivo.\n", numLinea, ip); exit(1); }
}

/* Gestion dispositivos */

void agregarSwitch(char *nombre, char *ip, char *loopback) {
	estado.switches = realloc(estado.switches, (estado.numSwitches + 1) * sizeof(Dispositivo));
	strcpy(estado.switches[estado.numSwitches].nombre, nombre);
	strcpy(estado.switches[estado.numSwitches].ip, ip);
	if (loopback != NULL) strcpy(estado.switches[estado.numSwitches].loopback, loopback);
	else estado.switches[estado.numSwitches].loopback[0] = '\0';
	estado.numSwitches++;
}

void agregarRouter(char *nombre, char *ip, char *loopback) {
	estado.routers = realloc(estado.routers, (estado.numRouters + 1) * sizeof(Dispositivo));
	strcpy(estado.routers[estado.numRouters].nombre, nombre);
	strcpy(estado.routers[estado.numRouters].ip, ip);
	if (loopback != NULL) strcpy(estado.routers[estado.numRouters].loopback, loopback);
	else estado.routers[estado.numRouters].loopback[0] = '\0';
	estado.numRouters++;
}

void validarDispositivoEnHosts(char *nombre, char *tipo) {
	if (!estado.tieneHosts) return;
	if (strcmp(tipo, "router") == 0) {
		for (int i = 0; i < estado.numRouters; i++)
			if (strcmp(estado.routers[i].nombre, nombre) == 0) return;
		fprintf(stderr, "Error en linea %d. El dispositivo %s no esta declarado como ROUTER en HOSTS.\n", numLinea, nombre);
		exit(1);
	}
	if (strcmp(tipo, "switch") == 0) {
		for (int i = 0; i < estado.numSwitches; i++)
			if (strcmp(estado.switches[i].nombre, nombre) == 0) return;
		fprintf(stderr, "Error en linea %d. El dispositivo %s no esta declarado como SWITCH en HOSTS.\n", numLinea, nombre);
		exit(1);
	}
}

/* Generacion ficheros Ansible */

void generarHosts() {
	FILE *f = fopen("configuracion/hosts", "w");
	if (f == NULL) { fprintf(stderr, "ERROR: No se pudo crear el fichero hosts.\n"); return; }
	fprintf(f, "[switches]\n");
	for (int i = 0; i < estado.numSwitches; i++) {
		fprintf(f, "%s ansible_host=%s", estado.switches[i].nombre, estado.switches[i].ip);
		if (estado.switches[i].loopback[0] != '\0') fprintf(f, " loopback_ip=%s", estado.switches[i].loopback);
		fprintf(f, "\n");
	}
	fprintf(f, "\n[routers]\n");
	for (int i = 0; i < estado.numRouters; i++) {
		fprintf(f, "%s ansible_host=%s", estado.routers[i].nombre, estado.routers[i].ip);
		if (estado.routers[i].loopback[0] != '\0') fprintf(f, " loopback_ip=%s", estado.routers[i].loopback);
		fprintf(f, "\n");
	}
	fprintf(f, "\n[cisco:children]\nswitches\nrouters\n");
	fclose(f);
	printf("Fichero configuracion/hosts generado correctamente.\n");
}

void generarGroupVars() {
	FILE *f = fopen("configuracion/group_vars/cisco.yml", "w");
	if (f == NULL) { fprintf(stderr, "ERROR: No se pudo crear el fichero group_vars/cisco.yml.\n"); return; }
	fprintf(f, "ansible_ssh_user: %s\n", estado.gvUsuario);
	fprintf(f, "ansible_password: %s\n", estado.gvPassword);
	fprintf(f, "ansible_become: %s\n", estado.gvBecome);
	fprintf(f, "ansible_connection: network_cli\n");
	fprintf(f, "ansible_network_os: ios\n");
	fprintf(f, "ansible_become_method: enable\n");
	fprintf(f, "ansible_ssh_common_args: '-o StrictHostKeyChecking=no'\n");
	fclose(f);
	printf("Fichero configuracion/group_vars/cisco.yml generado correctamente.\n");
}

void generarAnsibleCfg() {
	FILE *f = fopen("configuracion/ansible.cfg", "w");
	if (f == NULL) { fprintf(stderr, "ERROR: No se pudo crear el fichero ansible.cfg.\n"); return; }
	fprintf(f, "[defaults]\ninventory=/etc/ansible/hosts\n");
	fclose(f);
	printf("Fichero configuracion/ansible.cfg generado correctamente.\n");
}

/* Escritura base de tasks */

void whenDispositivo(char *buf, int size) {
	snprintf(buf, size, "inventory_hostname == '%s'", estado.dispositivoActual);
}

void nombreTask(char *buf, int size, char *accion) {
	snprintf(buf, size, "%s EN %s", accion, estado.dispositivoActual);
}

void escribirCabecera(char *nombre) {
	fprintf(fPlaybook, "    - name: \"TAREA %d: %s\"\n", numTask++, nombre);
	fprintf(fPlaybook, "      cisco.ios.ios_config:\n");
	fprintf(fPlaybook, "        lines:\n");
}

void escribirPie(char *parents, bool replaceBlock, char *when) {
	if (parents != NULL) fprintf(fPlaybook, "        parents: \"%s\"\n", parents);
	fprintf(fPlaybook, "        replace: %s\n", replaceBlock ? "block" : "line");
	fprintf(fPlaybook, "        save_when: modified\n");
	if (when != NULL) fprintf(fPlaybook, "      when: \"%s\"\n", when);
	fprintf(fPlaybook, "\n");
}

/* Generacion playbook */

void generarBackups() {
	fprintf(fPlaybook, "    - name: \"TAREA %d: CREAR DIRECTORIO DE BACKUPS\"\n", numTask++);
	fprintf(fPlaybook, "      ansible.builtin.file:\n");
	fprintf(fPlaybook, "        path: \"backups\"\n        state: \"directory\"\n        mode: 0775\n\n");
	fprintf(fPlaybook, "    - name: \"TAREA %d: GUARDAR CONFIGURACION INICIAL\"\n", numTask++);
	fprintf(fPlaybook, "      cisco.ios.ios_command:\n");
	fprintf(fPlaybook, "        commands: \"show running-config\"\n");
	fprintf(fPlaybook, "      register: backupInicial\n\n");
	fprintf(fPlaybook, "    - name: \"TAREA %d: REALIZAR BACKUP INICIAL\"\n", numTask++);
	fprintf(fPlaybook, "      ansible.builtin.copy:\n");
	fprintf(fPlaybook, "        content: \"{{ backupInicial.stdout[0] }}\"\n");
	fprintf(fPlaybook, "        dest: \"backups/{{ inventory_hostname }}_backupInicial_{{ '%%Y-%%m-%%d_%%H-%%M-%%S' | strftime }}.txt\"\n\n");
}

void iniciarPlaybook() {
	fPlaybook = fopen("configuracion/playbook.yml", "w");
	if (fPlaybook == NULL) { fprintf(stderr, "ERROR: No se pudo crear el fichero playbook.yml.\n"); exit(1); }
	fprintf(fPlaybook, "---\n- hosts: cisco\n  gather_facts: no\n  tasks:\n");
}

void cerrarPlaybook() {
	if (estado.tieneBackup) {
		fprintf(fPlaybook, "    - name: \"TAREA %d: GUARDAR CONFIGURACION FINAL\"\n", numTask++);
		fprintf(fPlaybook, "      cisco.ios.ios_command:\n");
		fprintf(fPlaybook, "        commands: \"show running-config\"\n");
		fprintf(fPlaybook, "      register: backupFinal\n\n");
		fprintf(fPlaybook, "    - name: \"TAREA %d: REALIZAR BACKUP FINAL\"\n", numTask++);
		fprintf(fPlaybook, "      ansible.builtin.copy:\n");
		fprintf(fPlaybook, "        content: \"{{ backupFinal.stdout[0] }}\"\n");
		fprintf(fPlaybook, "        dest: \"backups/{{ inventory_hostname }}ConfiguracionActual.txt\"\n");
	}
	fclose(fPlaybook);
	printf("Fichero configuracion/playbook.yml generado correctamente.\n");
}

void generarTaskInterfazRouter(char *interfaz, char *ip, char *mascara, bool activar) {
	char nombre[128], parents[128], when[128];
	snprintf(nombre,  sizeof(nombre),  "CONFIGURAR INTERFAZ %s EN %s", interfaz, estado.dispositivoActual);
	snprintf(parents, sizeof(parents), "interface %s", interfaz);
	whenDispositivo(when, sizeof(when));
	escribirCabecera(nombre);
	fprintf(fPlaybook, "          - \"ip address %s %s\"\n", ip, mascara);
	fprintf(fPlaybook, "          - \"%s\"\n", activar ? "no shutdown" : "shutdown");
	escribirPie(parents, false, when);
}

void generarTaskInterfazSwitch(char *interfaz, char *modo, char *vlan) {
	char nombre[128], parents[128], when[128];
	snprintf(nombre,  sizeof(nombre),  "CONFIGURAR INTERFAZ %s EN %s", interfaz, estado.dispositivoActual);
	snprintf(parents, sizeof(parents), "interface %s", interfaz);
	whenDispositivo(when, sizeof(when));
	escribirCabecera(nombre);
	fprintf(fPlaybook, "          - \"switchport mode %s\"\n", modo);
	if (vlan != NULL) fprintf(fPlaybook, "          - \"switchport access vlan %s\"\n", vlan);
	escribirPie(parents, false, when);
}

void generarTaskVlan(char *id, char *nombre_vlan) {
	char nombre[128], when[128];
	nombreTask(nombre, sizeof(nombre), "CONFIGURAR VLAN");
	whenDispositivo(when, sizeof(when));
	escribirCabecera(nombre);
	fprintf(fPlaybook, "          - \"vlan %s\"\n", id);
	if (nombre_vlan != NULL) fprintf(fPlaybook, "          - \" name %s\"\n", nombre_vlan);
	escribirPie(NULL, false, when);
}

void generarTaskSpanningTree(char *modo) {
	char nombre[128], when[128];
	nombreTask(nombre, sizeof(nombre), "CONFIGURAR SPANNING TREE");
	whenDispositivo(when, sizeof(when));
	escribirCabecera(nombre);
	fprintf(fPlaybook, "          - \"spanning-tree mode %s\"\n", modo);
	escribirPie(NULL, false, when);
}

void generarTaskVtp(char *modo) {
	char nombre[128], when[128];
	nombreTask(nombre, sizeof(nombre), "CONFIGURAR VTP");
	whenDispositivo(when, sizeof(when));
	escribirCabecera(nombre);
	fprintf(fPlaybook, "          - \"vtp mode %s\"\n", modo);
	escribirPie(NULL, false, when);
}

void generarTaskCdpLldp(char *protocolo) {
	char nombre[128], when[128];
	snprintf(nombre, sizeof(nombre), "ACTIVAR %s", protocolo);
	whenDispositivo(when, sizeof(when));
	escribirCabecera(nombre);
	fprintf(fPlaybook, "          - \"%s run\"\n", protocolo);
	escribirPie(NULL, false, when);
}

void generarTaskComando(char *comando) {
	char nombre[128], when[128];
	nombreTask(nombre, sizeof(nombre), "COMANDO");
	whenDispositivo(when, sizeof(when));
	escribirCabecera(nombre);
	fprintf(fPlaybook, "          - \"%s\"\n", comando);
	escribirPie(NULL, false, when);
}

void agregarRedOspf(char *red, char *mascara, char *area) {
	int i = ospfActual.numRedes;
	strcpy(ospfActual.redes[i],    red);
	strcpy(ospfActual.mascaras[i], mascara);
	strcpy(ospfActual.areas[i],    area);
	ospfActual.numRedes++;
}

void agregarPasivaOspf(char *interfaz) {
	strcpy(ospfActual.pasivas[ospfActual.numPasivas++], interfaz);
}

void generarTaskOspf() {
	char nombre[128], when[128];
	nombreTask(nombre, sizeof(nombre), "CONFIGURAR OSPF");
	whenDispositivo(when, sizeof(when));
	escribirCabecera(nombre);
	fprintf(fPlaybook, "          - \"router ospf %s\"\n", ospfActual.proceso);
	fprintf(fPlaybook, "          - \" passive-interface default\"\n");
	for (int i = 0; i < ospfActual.numRedes; i++)
		fprintf(fPlaybook, "          - \" network %s %s area %s\"\n",
			ospfActual.redes[i], ospfActual.mascaras[i], ospfActual.areas[i]);
	for (int i = 0; i < ospfActual.numPasivas; i++)
		fprintf(fPlaybook, "          - \" no passive-interface %s\"\n", ospfActual.pasivas[i]);
	escribirPie(NULL, false, when);
	ospfActual.numRedes = ospfActual.numPasivas = 0;
}

void agregarReglaAcl(char *accion, char *protocolo, char *origen, char *wildcard, char *puerto) {
	int i = aclActual.numReglas;
	strcpy(aclActual.acciones[i],   accion);
	strcpy(aclActual.protocolos[i], protocolo);
	strcpy(aclActual.origenes[i],   origen);
	strcpy(aclActual.wildcards[i],  wildcard);
	strcpy(aclActual.puertos[i],    puerto);
	aclActual.numReglas++;
}

void generarTaskAcl() {
	char nombre[256], parents[128], when[128];
	snprintf(nombre,  sizeof(nombre),  "CONFIGURAR ACL %s EN %s", aclActual.nombre, estado.dispositivoActual);
	snprintf(parents, sizeof(parents), "ip access-list extended ACL-%s", aclActual.nombre);
	whenDispositivo(when, sizeof(when));
	escribirCabecera(nombre);
	for (int i = 0; i < aclActual.numReglas; i++) {
		if (strcmp(aclActual.acciones[i], "permit") == 0)
			fprintf(fPlaybook, "          - \"%s %s %s %s any eq %s\"\n",
				aclActual.acciones[i], aclActual.protocolos[i],
				aclActual.origenes[i], aclActual.wildcards[i], aclActual.puertos[i]);
		else
			fprintf(fPlaybook, "          - \"%s %s any any eq %s log\"\n",
				aclActual.acciones[i], aclActual.protocolos[i], aclActual.puertos[i]);
	}
	escribirPie(parents, true, when);
	char nombre2[128];
	snprintf(nombre2, sizeof(nombre2), "APLICAR ACL %s A LINEAS VTY", aclActual.nombre);
	escribirCabecera(nombre2);
	fprintf(fPlaybook, "          - \"access-class ACL-%s in\"\n", aclActual.nombre);
	escribirPie("line vty 0 4", false, when);
	aclActual.numReglas = 0;
}

void agregarSubcomando(char *subcomando) {
	strcpy(bloqueActual.subcomandos[bloqueActual.numSubcomandos++], subcomando);
}

void generarTaskBloqueGenerico() {
	char nombre[128], when[128];
	nombreTask(nombre, sizeof(nombre), "BLOQUE");
	whenDispositivo(when, sizeof(when));
	escribirCabecera(nombre);
	for (int i = 0; i < bloqueActual.numSubcomandos; i++)
		fprintf(fPlaybook, "          - \"%s\"\n", bloqueActual.subcomandos[i]);
	escribirPie(bloqueActual.parents, false, when);
	bloqueActual.numSubcomandos = 0;
}

void generarTaskShow(char *comando, char *fichero) {
	char when[128];
	whenDispositivo(when, sizeof(when));
	fprintf(fPlaybook, "    - name: \"TAREA %d: SHOW %s EN %s\"\n", numTask++, fichero, estado.dispositivoActual);
	fprintf(fPlaybook, "      cisco.ios.ios_command:\n");
	fprintf(fPlaybook, "        commands: \"%s\"\n", comando);
	fprintf(fPlaybook, "      register: output_%s\n\n", fichero);
	fprintf(fPlaybook, "    - name: \"TAREA %d: GUARDAR %s EN %s\"\n", numTask++, fichero, estado.dispositivoActual);
	fprintf(fPlaybook, "      ansible.builtin.copy:\n");
	fprintf(fPlaybook, "        content: \"{{ output_%s.stdout[0] }}\"\n", fichero);
	fprintf(fPlaybook, "        dest: \"outputComandos/{{ inventory_hostname }}_%s.txt\"\n", fichero);
	fprintf(fPlaybook, "      when: \"%s\"\n\n", when);
}

void generarTaskRecuperar(char *nombre) {
	fprintf(fPlaybook, "    - name: \"TAREA %d: VALIDAR BACKUP DE %s\"\n", numTask++, nombre);
	fprintf(fPlaybook, "      ansible.builtin.stat:\n");
	fprintf(fPlaybook, "        path: \"backups/%sRecuperar.txt\"\n", nombre);
	fprintf(fPlaybook, "      register: estadoConfiguracion\n\n");
	fprintf(fPlaybook, "    - name: \"TAREA %d: LEER BACKUP DE %s\"\n", numTask++, nombre);
	fprintf(fPlaybook, "      ansible.builtin.slurp:\n");
	fprintf(fPlaybook, "        src: \"backups/%sRecuperar.txt\"\n", nombre);
	fprintf(fPlaybook, "      register: contenidoConfiguracion\n");
	fprintf(fPlaybook, "      when: estadoConfiguracion.stat.exists\n\n");
	fprintf(fPlaybook, "    - name: \"TAREA %d: APLICAR CONFIGURACION DE %s\"\n", numTask++, nombre);
	fprintf(fPlaybook, "      cisco.ios.ios_config:\n");
	fprintf(fPlaybook, "        lines: \"{{ contenidoConfiguracion.content | b64decode }}\"\n");
	fprintf(fPlaybook, "        save_when: modified\n");
	fprintf(fPlaybook, "      when: estadoConfiguracion.stat.exists\n\n");
}