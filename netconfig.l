%{
#include <stdlib.h>
#include "netconfig.tab.h"
int numLinea = 0;
%}

digito     [0-9]
octeto     {digito}{1,3}
ipv4       {octeto}"."{octeto}"."{octeto}"."{octeto}
id         [a-zA-Z][a-zA-Z0-9_]*

%%

"HOSTS"      { return HOSTS; }
"FIN"        { return FIN; }
"SWITCH"     { return SWITCH; }
"ROUTER"     { return ROUTER; }
"IP"         { return IP; }
"LOOPBACK"   { return LOOPBACK; }
"GROUP_VARS" { return GROUP_VARS; }
"USUARIO"    { return USUARIO; }
"PASSWORD"   { return PASSWORD; }
"BECOME"     { return BECOME; }
"yes"        { return YES; }
"no"         { return NO; }

{ipv4}       { yylval.cadena = strdup(yytext); return IPV4; }
{id}         { yylval.cadena = strdup(yytext); return ID; }

[ \t\r]      {}
\n           { numLinea++; }
.            {}

%%
