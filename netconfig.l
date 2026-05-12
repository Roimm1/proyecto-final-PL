%{
#include <stdlib.h>
#include "netconfig.tab.h"
int numLinea = 0;
%}

digito     [0-9]
octeto     {digito}{1,3}
ipv4       {octeto}"."{octeto}"."{octeto}"."{octeto}
id         [a-zA-Z][a-zA-Z0-9_./-]*
cadena     \"[^\"]*\"

%%

"HOSTS"          { return HOSTS; }
"GROUP_VARS"     { return GROUP_VARS; }
"PLAYBOOK"       { return PLAYBOOK; }
"FIN"            { return FIN; }
"SWITCH"         { return SWITCH; }
"ROUTER"         { return ROUTER; }
"IP"             { return IP; }
"LOOPBACK"       { return LOOPBACK; }
"USUARIO"        { return USUARIO; }
"PASSWORD"       { return PASSWORD; }
"BECOME"         { return BECOME; }
"yes"            { return YES; }
"no"             { return NO; }
"DISPOSITIVO"    { return DISPOSITIVO; }
"INTERFAZ"       { return INTERFAZ; }
"DIRECCION"      { return DIRECCION; }
"MASCARA"        { return MASCARA; }
"ACTIVAR"        { return ACTIVAR; }
"DESACTIVAR"     { return DESACTIVAR; }
"MODO"           { return MODO; }
"access"         { return ACCESS; }
"trunk"          { return TRUNK; }
"VLAN"           { return VLAN; }
"NOMBRE"         { return NOMBRE; }
"SPANNING-TREE"  { return SPANNING_TREE; }
"rapid-pvst"     { return RAPID_PVST; }
"VTP"            { return VTP; }
"transparente"   { return TRANSPARENTE; }
"OSPF"           { return OSPF; }
"RED"            { return RED; }
"AREA"           { return AREA; }
"PASIVA"         { return PASIVA; }
"ACL"            { return ACL; }
"PERMIT"         { return PERMIT; }
"DENY"           { return DENY; }
"tcp"            { return TCP; }
"udp"            { return UDP; }
"any"            { return ANY; }
"PUERTO"         { return PUERTO; }
"COMANDO"        { return COMANDO; }
"BLOQUE"         { return BLOQUE; }
"SUBCOMANDO"     { return SUBCOMANDO; }
"BACKUP"         { return BACKUP; }
"RECUPERAR"      { return RECUPERAR; }
"SHOW"           { return SHOW; }
"INTERFACES"     { return INTERFACES; }
"CONFIGURACION"  { return CONFIGURACION; }
"VERSION"        { return VERSION; }
"CDP"            { return CDP; }
"LLDP"           { return LLDP; }

{ipv4}           { yylval.cadena = strdup(yytext); return IPV4; }
{cadena}         { yylval.cadena = strdup(yytext + 1); yylval.cadena[strlen(yylval.cadena)-1] = '\0'; return CADENA; }
[0-9]+           { yylval.cadena = strdup(yytext); return NUMERO; }
{id}             { yylval.cadena = strdup(yytext); return ID; }

[ \t\r]          {}
\n               { numLinea++; }
.                {}

%%
