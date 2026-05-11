%option noyywrap
%option yylineno
%option case-insensitive 

%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "parser.tab.h" 
%}

DIGIT      [0-9]
DIGITS     {DIGIT}+
FRACTION   \.{DIGITS}
EXPONENT   [eE][+-]?{DIGITS}
NUM        {DIGITS}({FRACTION})?({EXPONENT})?
LETTER     [a-zA-Z]
ID         {LETTER}({LETTER}|{DIGIT})*
ESPACO     [ \t\n\r]+

%%

"{"[^}]*"}"               { /* Ignora comentarios */ }

"program"   { return T_PROGRAM; }
"var"       { return T_VAR; }
"integer"   { return T_INTEGER; }
"real"      { return T_REAL; }
"procedure" { return T_PROCEDURE; }
"begin"     { return T_BEGIN; }
"end"       { return T_END; }
"if"        { return T_IF; }
"then"      { return T_THEN; }
"else"      { return T_ELSE; }
"while"     { return T_WHILE; }
"do"        { return T_DO; }
"not"       { return T_NOT; }

 /* AGORA OS OPERADORES TAMBEM ENVIAM O TEXTO DELES: */
"+"|"-"|"OR"              { yylval.str = strdup(yytext); return T_ADDOP; }
"*"|"/"|"DIV"|"MOD"|"AND" { yylval.str = strdup(yytext); return T_MULOP; }
"="|">"|"<"|">="|"<="|"<>" { yylval.str = strdup(yytext); return T_RELOP; }
":="                      { return T_ASSIGNOP; }

";"|":"|","|"("|")"|"."   { return yytext[0]; }

{ID}  { yylval.str = strdup(yytext); return T_ID; }
{NUM} { yylval.str = strdup(yytext); return T_NUM; }

{ESPACO}                  { /* Ignora espacos em branco */ }

.                         { printf("ERRO LEXICO (Linha %d): caractere '%s'\n", yylineno, yytext); }

%%