%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

extern int yylex();
extern int yylineno;
extern char* yytext;
void yyerror(const char *s);

// --- GERADOR DE TEMPORARIAS E LABELS ---
int temp_count = 1;
char* new_temp() {
    char* t = (char*)malloc(10);
    sprintf(t, "t%d", temp_count++);
    return t;
}

int label_count = 1;
char* new_label() {
    char* l = (char*)malloc(10);
    sprintf(l, "L%d", label_count++);
    return l;
}

// --- TABELA DE SIMBOLOS ---
#define MAX_SYM 100
#define TYPE_INT 1
#define TYPE_REAL 2

typedef struct {
    char name[50];
    int type; 
} Symbol;

Symbol sym_table[MAX_SYM];
int sym_count = 0;
char temp_vars[20][50]; 
int temp_var_count = 0;

void add_symbol(char* name, int type) {
    for(int i=0; i<sym_count; i++) {
        if(strcmp(sym_table[i].name, name) == 0) return;
    }
    strcpy(sym_table[sym_count].name, name);
    sym_table[sym_count].type = type;
    sym_count++;
}

int get_type(char* name) {
    for(int i=0; i<sym_count; i++) {
        if(strcmp(sym_table[i].name, name) == 0) return sym_table[i].type;
    }
    return -1; 
}
%}

/* A UNION AGORA TEM UM STRUCT 'expr' PARA CARREGAR TIPO E O LOCAL DA VARIAVEL TEMPORARIA */
%union {
    char* str;
    int type;
    struct {
        char place[30];
        int type;
    } expr;
}

%token T_PROGRAM T_VAR T_INTEGER T_REAL T_PROCEDURE T_BEGIN T_END
%token T_IF T_THEN T_ELSE T_WHILE T_DO T_NOT T_ASSIGNOP
%token <str> T_ID T_NUM T_ADDOP T_MULOP T_RELOP

%type <type> Type
%type <expr> Expression SimpleExpression Term Factor

%expect 1 

%%

Program: Header Declarations Block '.' { 
    printf("\n>>> SUCESSO ABSOLUTO: Todas as fases do compilador concluidas!\n"); 
} ;

Header: T_PROGRAM T_ID ';' ;

Declarations: VariableDeclarationSection ProcedureDeclarations ;

VariableDeclarationSection: T_VAR VariableDeclarations | /* vazio */ ;

VariableDeclarations: VariableDeclarations VariableDeclaration | VariableDeclaration ;

VariableDeclaration: IdentifierList ':' Type ';' {
    for(int i = 0; i < temp_var_count; i++) {
        add_symbol(temp_vars[i], $3);
    }
    temp_var_count = 0; 
} ;

IdentifierList: IdentifierList ',' T_ID { strcpy(temp_vars[temp_var_count++], $3); }
              | T_ID { strcpy(temp_vars[temp_var_count++], $1); }
              ;

Type: T_INTEGER { $$ = TYPE_INT; } | T_REAL { $$ = TYPE_REAL; } ;

ProcedureDeclarations: ProcedureHeader Declarations Block ';' | /* vazio */ ;

ProcedureHeader: T_PROCEDURE T_ID ';' ;

Block: T_BEGIN Statements T_END ;

Statements: Statements ';' Statement | Statement ;

/* === GERACAO DE CODIGO: ATRIBUICOES E CONTROLE DE FLUXO === */
Statement: T_ID T_ASSIGNOP Expression {
            int id_type = get_type($1);
            if (id_type == -1) printf("ERRO SEMANTICO: '%s' nao declarada!\n", $1);
            else if (id_type == TYPE_INT && $3.type == TYPE_REAL) 
                printf("ERRO SEMANTICO: Tentando atribuir REAL em INTEGER.\n");
            
            // GERA O CODIGO DA ATRIBUICAO:
            printf("%s = %s\n", $1, $3.place);
         }
         | T_ID '(' ')' { printf("call %s\n", $1); }
         | Block
         
         /* O DESAFIO DO IF: INJETANDO LABELS NO MEIO DA REGRA */
         | T_IF Expression {
             $<str>$ = new_label(); // L1 (se a expressao for falsa, pula o THEN)
             printf("ifFalse %s goto %s\n", $2.place, $<str>$);
         } T_THEN Statement {
             $<str>$ = new_label(); // L2 (pula o ELSE para o fim)
             printf("goto %s\n", $<str>$);
             printf("%s:\n", $<str>3); // Imprime a label L1 aqui
         } ElseClause {
             printf("%s:\n", $<str>6); // Imprime a label L2 aqui
         }

         /* O DESAFIO DO WHILE */
         | T_WHILE {
             $<str>$ = new_label(); // Label de voltar pro inicio
             printf("%s:\n", $<str>$);
         } Expression {
             $<str>$ = new_label(); // Label para sair do loop
             printf("ifFalse %s goto %s\n", $3.place, $<str>$);
         } T_DO Statement {
             printf("goto %s\n", $<str>2); // Volta pro inicio
             printf("%s:\n", $<str>4); // Imprime a saida do loop
         }
         | /* vazio */
         ;

ElseClause: T_ELSE Statement | /* vazio */ ;

/* === GERACAO DE CODIGO: MATEMATICA === */
Expression: SimpleExpression T_RELOP SimpleExpression { 
            $$.type = TYPE_INT; 
            strcpy($$.place, new_temp());
            printf("%s = %s %s %s\n", $$.place, $1.place, $2, $3.place);
          }
          | SimpleExpression { $$ = $1; }
          ;

SimpleExpression: Term { $$ = $1; }
                | T_ADDOP Term { $$ = $2; }
                | SimpleExpression T_ADDOP Term {
                    if ($1.type == TYPE_REAL || $3.type == TYPE_REAL) $$.type = TYPE_REAL;
                    else $$.type = TYPE_INT;
                    
                    strcpy($$.place, new_temp());
                    printf("%s = %s %s %s\n", $$.place, $1.place, $2, $3.place);
                }
                ;

Term: Term T_MULOP Factor {
        if ($1.type == TYPE_REAL || $3.type == TYPE_REAL) $$.type = TYPE_REAL;
        else $$.type = TYPE_INT;

        strcpy($$.place, new_temp());
        printf("%s = %s %s %s\n", $$.place, $1.place, $2, $3.place);
    }
    | Factor { $$ = $1; }
    ;

Factor: T_ID { 
        strcpy($$.place, $1);
        $$.type = get_type($1); 
        if($$.type == -1) $$.type = TYPE_INT; // Evita travar
      }
      | T_NUM { 
          strcpy($$.place, $1);
          if (strchr($1, '.') != NULL) $$.type = TYPE_REAL; 
          else $$.type = TYPE_INT; 
      }
      | '(' Expression ')' { $$ = $2; }
      | T_NOT Factor { $$ = $2; }
      ;

%%

void yyerror(const char *s) {
    printf("ERRO SINTATICO (Linha %d): %s perto de '%s'\n", yylineno, s, yytext);
}

int main(int argc, char **argv) {
    printf("\n=== GERANDO CODIGO INTERMEDIARIO ===\n");
    yyparse(); 
    
    printf("\n--- TABELA DE SIMBOLOS GERADA ---\n");
    for(int i=0; i<sym_count; i++) {
        printf("Variavel: %-10s | Tipo: %s\n", sym_table[i].name, sym_table[i].type == TYPE_INT ? "INTEGER" : "REAL");
    }
    return 0;
}