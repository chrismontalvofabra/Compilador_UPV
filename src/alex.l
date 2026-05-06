%{
#include <stdio.h>
#include <string.h>
#include "header.h"
#include "asin.h"


extern int verbosidad;
static int inicioLinea = 1;
static int linea_impresa = 1;
#define retornar(x) { if (verbosidad) echo_with_lineno(); return x ; }

static void echo_with_lineno(void) {
  const char *p = yytext;
  size_t len = (size_t) yyleng;
  const char *end = p + len;

  while (p < end) {
    if (inicioLinea) {
      fprintf(stdout, "%3d.- ", linea_impresa);
      inicioLinea = 0;
    }
    const char *nl = memchr(p, '\n', (size_t)(end - p));
    if (nl) {
      fwrite(p, 1, (size_t)((nl - p) + 1), stdout);
      linea_impresa++;
      inicioLinea = 1;
      p = nl + 1;
    } else {
      fwrite(p, 1, (size_t)(end - p), stdout);
      break;
    }
  }
}
%}
%option yylineno
delimitador     [ \t\r\n]+
digito          [0-9]
entero          {digito}+
real            ({entero}"."{digito}*|"."{digito}+|{entero}".")
minuscula       [a-z]
mayuscula       [A-Z]
variable        ({minuscula}|{mayuscula})({minuscula}|{mayuscula}|{entero}|_)*
comentario      "//".*
%%
{delimitador}           { if (verbosidad) echo_with_lineno(); }
{comentario}            { if (verbosidad) echo_with_lineno(); }

"&&"                    { retornar (AND_) ; }
"||"                    { retornar (OR_) ; }
"=="                    { retornar (IG_) ; }
"!="                    { retornar (NIG_) ; }
"<="                    { retornar (MEI_) ; }
">="                    { retornar (MAI_) ; }

"+"                     { retornar (MAS_) ; }
"-"                     { retornar (MENOS_) ; }
"*"                     { retornar (POR_) ; }
"/"                     { retornar (DIV_) ; }
"("                     { retornar (PARA_) ; }
")"                     { retornar (PARC_) ; }

"="                     { retornar (ASIG_) ; }
"<"                     { retornar (MENOR_) ; }
">"                     { retornar (MAYOR_) ; }
"{"                     { retornar (LLA_); }
"}"                     { retornar (LLC_); }
"["                     { retornar (CA_); }
"]"                     { retornar (CC_); }
"!"                     { retornar (IN_); }
";"                     { retornar (PCOMA_); }
","                     { retornar (COMA_); }
"id"                    { retornar (ID_); }
"int"                   { retornar (INT_); }
"bool"                  { retornar (BOOL_); }
"true"                  { retornar (TRUE_); }
"false"                 { retornar (FALSE_); }
"if"                    { retornar (IF_); }
"else"                  { retornar (ELSE_); }
"for"                   { retornar (FOR_); }
"read"                  { retornar (READ_); }
"print"                 { retornar (PRINT_); }
"return"                { retornar (RETURN_); }
{variable}              { yylval.ident = strdup(yytext); retornar (ID_); }
{real}                  { yylval.cent = (int) atof(yytext); retornar (CTE_) ; }
{entero}                { yylval.cent = atoi(yytext); retornar (CTE_) ; }

. {
  char buf[64];
  snprintf(buf, sizeof(buf), "Caracter desconocido '%c'", yytext[0]);
  yyerror(buf);
}
%%