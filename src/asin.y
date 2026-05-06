%{
#include <stdio.h>
#include <string.h>
#include "header.h"
#include "libtds.h"
#include "libgci.h"

int old_dvar;   
int mains = 0;

#ifndef TALLA_SEGENLACES
#define TALLA_SEGENLACES 2
#endif
%}

%union {
    char *ident;
    int cent; 
    struct {
        int t;
        int d;  
    } gci;   
    int dom;
    int op;
    struct {
        int label_cond;
        int label_inc;
        int list_true;
        int list_false;
    } for_struct;
    struct {
        int list_inctop;
        int list_gotos;
    } prog_init;
}

%token PARA_ PARC_ MAS_ MENOS_ POR_ DIV_ IN_
%token <cent> CTE_
%token <ident> ID_
%token ASIG_ MENOR_ MAYOR_ MEI_ MAI_ IG_ NIG_ AND_ OR_ TRUE_ FALSE_ INT_
%token LLA_ LLC_ CA_ CC_ PCOMA_ COMA_
%token BOOL_ IF_ ELSE_ FOR_ READ_ PRINT_ RETURN_

%type <cent> listInst inst instExpre instEntSal instSelec declaVarLocal
%type <gci> tipoSimp const
%type <gci> expreOP expre expreLogic expreIgual expreRel expreAd expreMul expreUna expreSufi 
%type <gci> bloque
%type <dom> paramForm listParamForm paramAct listParamAct 
%type <op> opUna opMul opAd opRel opIgual opLogic
%type <for_struct> instIter

%%

programa
    : {
        niv = 0;
        dvar = 0;         
        cargaContexto(0);
        si = 0; 
        
        $<prog_init>$.list_inctop = creaLans(si);
        emite(INCTOP, crArgNul(), crArgNul(), crArgEnt(-1)); 
        
        $<prog_init>$.list_gotos = creaLans(si);
        emite(GOTOS, crArgNul(), crArgNul(), crArgEtq(-1)); 
    }
    listDecla {
        SIMB sim = obtTdS("main");
        if (sim.t == T_ERROR || sim.ref < 0)
            yyerror("No existe la función main");
        if(mains > 1)
            yyerror("Más de una función main declarada");
        
        completaLans($<prog_init>1.list_inctop, crArgEnt(dvar));
        completaLans($<prog_init>1.list_gotos, crArgEtq(sim.d));
    }
    ;

listDecla
    : decla
    | listDecla decla
    ;

decla
    : declaVar
    | declaFunc
    ;

declaVar
    : tipoSimp ID_ PCOMA_ {
        if (!insTdS($2, VARIABLE, $1.t, niv, dvar, -1))
            yyerror("Identificador repetido");
        else 
            dvar += TALLA_TIPO_SIMPLE; 
    }
    | tipoSimp ID_ ASIG_ const PCOMA_ {
        if (!insTdS($2, VARIABLE, $1.t, niv, dvar, -1))
            yyerror("Identificador repetido");
        else {
             if(!(($1.t == T_ENTERO && $4.t == T_ENTERO) || ($1.t == T_LOGICO && $4.t == T_LOGICO))){
                yyerror("Error de tipos en inicialización");
             }
             emite(EASIG, crArgEnt($4.d), crArgNul(), crArgPos(niv, dvar));
             dvar += TALLA_TIPO_SIMPLE;
        }
    }
    | tipoSimp ID_ CA_ CTE_ CC_ PCOMA_ {
        int nelem = $4;
        if (nelem <= 0) {yyerror("Talla inapropiada del array"); nelem = 0;}

        int ref = insTdA($1.t, nelem);
        if (!insTdS($2, VARIABLE, T_ARRAY, niv, dvar, ref))
            yyerror("Identificador repetido");
        else 
            dvar += nelem * TALLA_TIPO_SIMPLE;
    }
    ;

const
    : CTE_ { $$.t = T_ENTERO; $$.d = $1; }
    | TRUE_ { $$.t = T_LOGICO; $$.d = 1; }
    | FALSE_ { $$.t = T_LOGICO; $$.d = 0; }
    ;

tipoSimp
    : INT_ { $$.t = T_ENTERO; }
    | BOOL_ { $$.t = T_LOGICO; }
    ;

declaFunc
    : tipoSimp ID_ {
        old_dvar = dvar; 
        dvar = -TALLA_SEGENLACES; 
        niv++;
        cargaContexto(niv);
        if (strcmp($2, "main") == 0) mains++;
    }
    PARA_ paramForm {
        if (!insTdS($2, FUNCION, $1.t, niv-1, si, $5))
            yyerror("Función repetida");
    }
    PARC_ bloque {
        if ($8.t != T_ERROR && $8.t != $1.t) {
            yyerror("Tipo de retorno incorrecto");
        }
        if (strcmp($2, "main") == 0) {
             emite(FIN, crArgNul(), crArgNul(), crArgNul());
        } else {
             emite(RET, crArgNul(), crArgNul(), crArgNul());
        }
        descargaContexto(niv);
        niv--;
        dvar = old_dvar; 
    }
;

paramForm
    : { $$ = insTdD(-1, T_VACIO); }
    | listParamForm { $$ = $1; }
    ;

listParamForm
    : tipoSimp ID_ {
        dvar -= TALLA_TIPO_SIMPLE;
        if (!insTdS($2, PARAMETRO, $1.t, niv, dvar, -1))
            yyerror("Identificador repetido");
        $$ = insTdD(-1, $1.t); 
    }
    | tipoSimp ID_ COMA_ listParamForm {
        dvar -= TALLA_TIPO_SIMPLE;
        if (!insTdS($2, PARAMETRO, $1.t, niv, dvar, -1))
            yyerror("Identificador repetido");
        $$ = insTdD($4, $1.t); 
    }
;

bloque
    : LLA_ {
        emite(PUSHFP, crArgNul(), crArgNul(), crArgNul());
        emite(FPTOP, crArgNul(), crArgNul(), crArgNul());
        $<cent>$ = creaLans(si); 
        emite(INCTOP, crArgNul(), crArgNul(), crArgEnt(-1)); 
        dvar = 0; 
    }
    declaVarLocal listInst RETURN_ expre PCOMA_ LLC_ {
        $$.t = $6.t;
        INF inf = obtTdD(-1); 
        int dir_retorno = TALLA_SEGENLACES + inf.tsp + TALLA_TIPO_SIMPLE;
        emite(EASIG, crArgPos(niv, $6.d), crArgNul(), crArgPos(niv, -dir_retorno));
        completaLans($<cent>2, crArgEnt(dvar));
        emite(TOPFP, crArgNul(), crArgNul(), crArgNul());
        emite(FPPOP, crArgNul(), crArgNul(), crArgNul());
    }
    ;

declaVarLocal
    : { $$ = 0; }
    | declaVarLocal declaVar { $$ = 0; }
    ;

listInst
    : 
    | listInst inst { $$ = 0; }
    ;

inst
    : LLA_ listInst LLC_ { $$ = 0; }
    | instExpre { $$ = $1; }
    | instEntSal { $$ = $1; }
    | instSelec { $$ = $1; }
    | instIter { $$ = 0; } 
    ;

instExpre
    : expre PCOMA_ { $$ = 0; }
    | PCOMA_ { $$ = 0; }
    ;

instEntSal
    : READ_ PARA_ ID_ PARC_ PCOMA_ {
        SIMB sim = obtTdS($3);
        if(sim.t == T_ERROR) yyerror("Objeto no declarado");
        else if (sim.t != T_ENTERO) yyerror("Read solo admite enteros");
        emite(EREAD, crArgNul(), crArgNul(), crArgPos(sim.n, sim.d));
        $$ = 0;
    }
    | PRINT_ PARA_ expre PARC_ PCOMA_ {
        if ($3.t != T_ENTERO && $3.t != T_ERROR) yyerror("Print solo admite enteros");
        emite(EWRITE, crArgNul(), crArgNul(), crArgPos(niv, $3.d));
        $$ = 0;
    }
    ;

instSelec
    : IF_ PARA_ expre PARC_ {
        if ($3.t != T_LOGICO && $3.t != T_ERROR) yyerror("IF requiere lógico");
        $<cent>$ = creaLans(si);
        emite(EIGUAL, crArgPos(niv, $3.d), crArgEnt(0), crArgEtq(-1));
    }
    inst {
        $<cent>$ = creaLans(si);
        emite(GOTOS, crArgNul(), crArgNul(), crArgEtq(-1));
        completaLans($<cent>5, crArgEtq(si));
    }
    ELSE_ inst {
        completaLans($<cent>7, crArgEtq(si));
        $$ = 0;
    }
    ;

instIter
    : FOR_ PARA_ expreOP PCOMA_ {
        $<for_struct>$.label_cond = si; 
    }
    expre PCOMA_ {
        if ($6.t != T_LOGICO && $6.t != T_ERROR) yyerror("FOR requiere lógico");
        $<for_struct>$.list_false = creaLans(si);
        emite(EIGUAL, crArgPos(niv, $6.d), crArgEnt(0), crArgEtq(-1));
        $<for_struct>$.list_true = creaLans(si);
        emite(GOTOS, crArgNul(), crArgNul(), crArgEtq(-1));
        $<for_struct>$.label_inc = si;
        $<for_struct>$.label_cond = $<for_struct>5.label_cond;
    }
    expreOP PARC_ {
        emite(GOTOS, crArgNul(), crArgNul(), crArgEtq($<for_struct>8.label_cond));
        completaLans($<for_struct>8.list_true, crArgEtq(si));
        $<for_struct>$.label_inc = $<for_struct>8.label_inc;
        $<for_struct>$.list_false = $<for_struct>8.list_false;
    } 
    inst {
        emite(GOTOS, crArgNul(), crArgNul(), crArgEtq($<for_struct>11.label_inc));
        completaLans($<for_struct>11.list_false, crArgEtq(si));
    }
    ;

expreOP
    : { $$.t = T_VACIO; }
    | expre { $$.t = $1.t; $$.d = $1.d; }
    ;

expre
    : expreLogic { $$.t = $1.t; $$.d = $1.d; }
    | ID_ ASIG_ expre {   
        SIMB sim = obtTdS($1);
        if(sim.t == T_ERROR) { yyerror("Objeto no declarado"); $$.t = T_ERROR; }
        else if ($3.t == T_ERROR) { $$.t = T_ERROR; } 
        else if (sim.t != $3.t) { yyerror("Tipos incompatibles"); $$.t = T_ERROR; }
        else {
            $$.t = sim.t; $$.d = sim.d;
            emite(EASIG, crArgPos(niv, $3.d), crArgNul(), crArgPos(sim.n, sim.d));
        }
    }
    | ID_ CA_ expre CC_ ASIG_ expre {   
        SIMB sim = obtTdS($1);
        if (sim.t != T_ARRAY) { yyerror("No es array"); $$.t = T_ERROR; }
        else {
            DIM dim = obtTdA(sim.ref);
            if ($3.t != T_ENTERO) yyerror("Índice entero requerido");
            if (dim.telem != $6.t) yyerror("Tipos incompatibles");
            $$.t = dim.telem; $$.d = $6.d;
            emite(EVA, crArgPos(sim.n, sim.d), crArgPos(niv, $3.d), crArgPos(niv, $6.d));
        }
    }
    ;

expreLogic
    : expreIgual { $$.t = $1.t; $$.d = $1.d; }
    | expreLogic opLogic expreIgual {
        if ($1.t != T_LOGICO || $3.t != T_LOGICO) { yyerror("Tipos lógicos requeridos"); $$.t = T_ERROR; }
        else {
            $$.t = T_LOGICO; $$.d = creaVarTemp();
            if ($2 == AND_) {
                emite(EMULT, crArgPos(niv, $1.d), crArgPos(niv, $3.d), crArgPos(niv, $$.d));
            } else {
                emite(ESUM, crArgPos(niv, $1.d), crArgPos(niv, $3.d), crArgPos(niv, $$.d));
                emite(EMEN, crArgPos(niv, $$.d), crArgEnt(1), crArgEtq(si+2));
                emite(EASIG, crArgEnt(1), crArgNul(), crArgPos(niv, $$.d));
            }
        }
    }
    ;

expreIgual
    : expreRel { $$.t = $1.t; $$.d = $1.d; }
    | expreIgual opIgual expreRel {
        if ($1.t != $3.t) { yyerror("Tipos incompatibles"); $$.t = T_ERROR; }
        else { 
            $$.t = T_LOGICO; $$.d = creaVarTemp();
            emite(EASIG, crArgEnt(1), crArgNul(), crArgPos(niv, $$.d));
            int salto = si + 2;
            if ($2 == IG_) emite(EIGUAL, crArgPos(niv, $1.d), crArgPos(niv, $3.d), crArgEtq(salto));
            else emite(EDIST, crArgPos(niv, $1.d), crArgPos(niv, $3.d), crArgEtq(salto));
            emite(EASIG, crArgEnt(0), crArgNul(), crArgPos(niv, $$.d));
        }
    }
    ;

expreRel
    : expreAd { $$.t = $1.t; $$.d = $1.d; }
    | expreRel opRel expreAd {
        if ($1.t != T_ENTERO || $3.t != T_ENTERO) { yyerror("Enteros requeridos"); $$.t = T_ERROR; }
        else {
            $$.t = T_LOGICO; $$.d = creaVarTemp();
            emite(EASIG, crArgEnt(1), crArgNul(), crArgPos(niv, $$.d));
            int salto = si + 2;
            if ($2 == MAYOR_) emite(EMAY, crArgPos(niv, $1.d), crArgPos(niv, $3.d), crArgEtq(salto));
            else if ($2 == MENOR_) emite(EMEN, crArgPos(niv, $1.d), crArgPos(niv, $3.d), crArgEtq(salto));
            else if ($2 == MAI_) emite(EMAYEQ, crArgPos(niv, $1.d), crArgPos(niv, $3.d), crArgEtq(salto));
            else if ($2 == MEI_) emite(EMENEQ, crArgPos(niv, $1.d), crArgPos(niv, $3.d), crArgEtq(salto));
            emite(EASIG, crArgEnt(0), crArgNul(), crArgPos(niv, $$.d));
        }
    }
    ;

expreAd
    : expreMul { $$.t = $1.t; $$.d = $1.d; }
    | expreAd opAd expreMul {
        if ($1.t != T_ENTERO || $3.t != T_ENTERO) { yyerror("Enteros requeridos"); $$.t = T_ERROR; }
        else {
            $$.t = T_ENTERO; $$.d = creaVarTemp();
            if($2 == MAS_) emite(ESUM, crArgPos(niv, $1.d), crArgPos(niv, $3.d), crArgPos(niv, $$.d));
            else emite(EDIF, crArgPos(niv, $1.d), crArgPos(niv, $3.d), crArgPos(niv, $$.d));
        }
    }
    ;

expreMul
    : expreUna { $$.t = $1.t; $$.d = $1.d; }
    | expreMul opMul expreUna {
        if ($1.t != T_ENTERO || $3.t != T_ENTERO) { yyerror("Enteros requeridos"); $$.t = T_ERROR; }
        else {
            $$.t = T_ENTERO; $$.d = creaVarTemp();
            if($2 == POR_) emite(EMULT, crArgPos(niv, $1.d), crArgPos(niv, $3.d), crArgPos(niv, $$.d));
            else emite(EDIVI, crArgPos(niv, $1.d), crArgPos(niv, $3.d), crArgPos(niv, $$.d));
        }    
    }
    ;

expreUna
    : expreSufi { $$.t = $1.t; $$.d = $1.d; }
    | opUna expreUna {
        if ($2.t == T_ERROR) $$.t = T_ERROR;
        else if ($1 == MAS_) { $$.t = T_ENTERO; $$.d = $2.d; }
        else if ($1 == MENOS_) {
            if ($2.t != T_ENTERO) yyerror("Menos requiere entero");
            $$.t = T_ENTERO; $$.d = creaVarTemp();
            emite(ESIG, crArgPos(niv, $2.d), crArgNul(), crArgPos(niv, $$.d));
        }
        else if ($1 == IN_) { 
            if ($2.t != T_LOGICO) yyerror("NOT requiere lógico");
            $$.t = T_LOGICO; $$.d = creaVarTemp();
            emite(EDIF, crArgEnt(1), crArgPos(niv, $2.d), crArgPos(niv, $$.d));
        }
    }
    ;

expreSufi
    : const { 
        $$.t = $1.t; 
        $$.d = creaVarTemp();
        emite(EASIG, crArgEnt($1.d), crArgNul(), crArgPos(niv, $$.d));
    }
    | PARA_ expre PARC_ { $$.t = $2.t; $$.d = $2.d; }
    | ID_ {
        SIMB sim = obtTdS($1);
        if (sim.t == T_ERROR) { yyerror("Identificador no declarado"); $$.t = T_ERROR; }
        else {
            $$.t = sim.t; $$.d = creaVarTemp();
            emite(EASIG, crArgPos(sim.n, sim.d), crArgNul(), crArgPos(niv, $$.d));
        }
    }
    | ID_ CA_ expre CC_ {
        SIMB sim = obtTdS($1);
        if (sim.t != T_ARRAY) yyerror("No es array");
        else if ($3.t != T_ENTERO) yyerror("Índice entero requerido");
        else {
            DIM d = obtTdA(sim.ref);
            $$.t = d.telem; $$.d = creaVarTemp();
            emite(EAV, crArgPos(sim.n, sim.d), crArgPos(niv, $3.d), crArgPos(niv, $$.d));
        }    
    }
    | ID_ PARA_ 
    {
        /* ACCIÓN INTERMEDIA: Reservar espacio para el retorno */
        SIMB sim = obtTdS($1);
        if (sim.t != T_ERROR) {
            INF fun = obtTdD(sim.ref);
            if (fun.tipo != T_ERROR && fun.tipo != T_VACIO) {
                /* Si la función devuelve algo, reservamos 1 espacio en la pila 
                   ANTES de apilar los parámetros */
                emite(INCTOP, crArgNul(), crArgNul(), crArgEnt(1));
            }
        }
    }
    paramAct PARC_ {
        SIMB sim = obtTdS($1);
        INF fun = obtTdD(sim.ref);
        if (fun.tipo == T_ERROR) yyerror("Función no válida");
        else if (!cmpDom(sim.ref, $4)) yyerror("Parámetros incorrectos");
        else {
            $$.t = fun.tipo;
            emite(CALL, crArgNul(), crArgNul(), crArgEtq(sim.d));
            if (fun.tsp > 0) emite(DECTOP, crArgNul(), crArgNul(), crArgEnt(fun.tsp));
            $$.d = creaVarTemp();
            emite(EPOP, crArgNul(), crArgNul(), crArgPos(niv, $$.d));
        }
    }
    ;

paramAct
    : { $$ = insTdD(-1, T_VACIO); }
    | listParamAct { $$ = $1; }
    ;

listParamAct
    : expre {
        /* CASO BASE: Emitir PUSH del argumento directamente */
        if ($1.t != T_ERROR) {
            emite(EPUSH, crArgNul(), crArgNul(), crArgPos(niv, $1.d));
            $$ = insTdD(-1, $1.t);
        }
    }
    | expre {
        /* ACCIÓN INTERMEDIA: PUSH del argumento ANTES de procesar el resto de la lista */
        if ($1.t != T_ERROR) {
            emite(EPUSH, crArgNul(), crArgNul(), crArgPos(niv, $1.d));
        }
    } COMA_ listParamAct {
        /* RECURSIÓN */
        if ($1.t != T_ERROR) {
            $$ = insTdD($4, $1.t);
        } else {
            $$ = $4;
        }
    }
;

opLogic: AND_ {$$ = AND_;} | OR_ {$$ = OR_;};
opIgual: IG_ {$$ = IG_;} | NIG_ {$$ = NIG_;};
opRel: MAYOR_ {$$ = MAYOR_;} | MENOR_ {$$ = MENOR_;} | MAI_ {$$ = MAI_;} | MEI_ {$$ = MEI_;};
opAd: MAS_ {$$ = MAS_;} | MENOS_ {$$ = MENOS_;};
opMul: POR_ {$$ = POR_;} | DIV_ {$$ = DIV_;};
opUna: MAS_ {$$ = MAS_;} | MENOS_ {$$ = MENOS_;} | IN_ {$$ = IN_;};