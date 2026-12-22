/* GLORIOUS: Import and inspect ADSL */

proc import datafile="&root./data/adsl.csv"
    out=work.adsl_preview
    dbms=csv
    replace;
    guessingrows=max;
    getnames=yes;
run;

proc contents data=work.adsl_preview varnum;
run;
/* Correct variable type inferred during CSV import */

data work.adsl;
    set work.adsl_preview(rename=(TRT01AN=TRT01AN_old));

    length TRT01AN 8;
    TRT01AN = input(TRT01AN_old, best32.);

    drop TRT01AN_old;
run;

proc contents data=work.adsl varnum;
run;
/* QC: Subject uniqueness and population counts */

proc sql;
    select count(*) as N_Records,
           count(distinct USUBJID) as N_Subjects,
           sum(ITTFL = 'Y') as N_ITT,
           sum(PPFL = 'Y') as N_PP,
           sum(missing(TRT01AN)) as N_Missing_TRT01AN
    from work.adsl;
quit;

proc freq data=work.adsl;
    tables TRT01PN ITTFL PPFL / missing;
run;
/* QC: Verify unchanged variables after type correction */

proc compare
    base=work.adsl_preview(drop=TRT01AN)
    compare=work.adsl(drop=TRT01AN)
    method=absolute criterion=0;
    id USUBJID;
run;
/* Save validated ADSL to permanent library */

data adam.adsl;
    set work.adsl;
run;

/* QC: Verify permanent copy */

proc compare base=work.adsl
             compare=adam.adsl;
run;
/* Import remaining datasets for inspection */

%macro import_csv(ds);

    proc import datafile="&root./data/&ds..csv"
        out=work.&ds.
        dbms=csv
        replace;
        guessingrows=max;
        getnames=yes;
    run;

    proc contents data=work.&ds. varnum;
    run;

%mend import_csv;

%import_csv(adhfs);
%import_csv(adqs);
%import_csv(adtte);
%import_csv(fa);
/* Correct numeric attributes in ADQS */

data work.adqs_fixed;
    set work.adqs(rename=(
        TRT01PN=TRT01PN_old
        HRSTATN=HRSTATN_old
        QSSEQ=QSSEQ_old
    ));

    TRT01PN = input(TRT01PN_old, best32.);
    HRSTATN = input(HRSTATN_old, best32.);
    QSSEQ   = input(QSSEQ_old, best32.);

    drop TRT01PN_old HRSTATN_old QSSEQ_old;
run;
/* Convert character dates into SAS numeric dates */

data work.adtte_fixed;
    set work.adtte(rename=(
        STARTDT=STARTDT_old
        ADT=ADT_old
    ));

    STARTDT = input(STARTDT_old, yymmdd10.);
    ADT     = input(ADT_old, yymmdd10.);

    format STARTDT ADT yymmdd10.;

    drop STARTDT_old ADT_old;
run;
/* Correct numeric attributes in FA */

data work.fa_fixed;
    set work.fa(rename=(
        FASEQ=FASEQ_old
        FASTRESN=FASTRESN_old
        VISITNUM=VISITNUM_old
    ));

    FASEQ    = input(FASEQ_old, best32.);
    FASTRESN = input(FASTRESN_old, best32.);
    VISITNUM = input(VISITNUM_old, best32.);

    drop FASEQ_old FASTRESN_old VISITNUM_old;
run;
/* QC: Missing values after conversion */

proc sql;

    select count(*) as N_Records,
           sum(missing(TRT01PN)) as Miss_TRT01PN,
           sum(missing(HRSTATN)) as Miss_HRSTATN,
           sum(missing(QSSEQ)) as Miss_QSSEQ
    from work.adqs_fixed;

    select count(*) as N_Records,
           sum(missing(STARTDT)) as Miss_STARTDT,
           sum(missing(ADT)) as Miss_ADT,
           sum(ADT - STARTDT ne AVAL) as Date_Discrepancies
    from work.adtte_fixed;

    select count(*) as N_Records,
           sum(missing(FASEQ)) as Miss_FASEQ,
           sum(missing(FASTRESN)) as Miss_FASTRESN,
           sum(missing(VISITNUM)) as Miss_VISITNUM
    from work.fa_fixed;

quit;
/* QC: Compare variables unaffected by type conversion */

%macro compare_fixed(ds, exclude);

    proc compare
        base=work.&ds.(drop=&exclude.)
        compare=work.&ds._fixed(drop=&exclude.)
        method=absolute criterion=0;
    run;

%mend compare_fixed;

%compare_fixed(adqs, TRT01PN HRSTATN QSSEQ);
%compare_fixed(adtte, STARTDT ADT);
%compare_fixed(fa, FASEQ FASTRESN VISITNUM);
/* QC: Identify duplicate or missing record keys */

%macro check_key(ds, seq);

    proc sql;
        select USUBJID, &seq., count(*) as N
        from work.&ds.
        group by USUBJID, &seq.
        having calculated N > 1
            or missing(USUBJID)
            or missing(&seq.);
    quit;

%mend check_key;

%check_key(adhfs, ASEQ);
%check_key(adqs_fixed, ASEQ);
%check_key(adtte_fixed, ASEQ);
%check_key(fa_fixed, FASEQ);
/* QC: Cross-dataset consistency against ADSL */

%macro check_consistency(ds);

    proc sql;
        select "&ds." as Dataset,
               count(distinct a.USUBJID) as N_Subjects,
               sum(missing(b.USUBJID)) as Unmatched,
               sum(a.TRT01PN ne b.TRT01PN) as TRT_Mismatch,
               sum(a.HRSTATN ne b.HRSTATN) as HR_Mismatch,
               sum(a.SITEID ne b.SITEID) as Site_Mismatch,
               sum(a.ITTFL ne b.ITTFL) as ITT_Mismatch,
               sum(a.PPFL ne b.PPFL) as PP_Mismatch
        from work.&ds. as a
        left join adam.adsl as b
            on a.USUBJID = b.USUBJID;
    quit;

%mend check_consistency;

%check_consistency(adhfs);
%check_consistency(adqs_fixed);
%check_consistency(adtte_fixed);
/* QC: FA subject coverage */

proc sql;
    select count(distinct a.USUBJID) as N_Subjects,
           sum(missing(b.USUBJID)) as Unmatched
    from work.fa_fixed as a
    left join adam.adsl as b
        on a.USUBJID = b.USUBJID;
quit;
/* Save validated analysis datasets */

data adam.adhfs;
    set work.adhfs;
run;

data adam.adqs;
    set work.adqs_fixed;
run;

data adam.adtte;
    set work.adtte_fixed;
run;

/* QC: Verify permanent copies */

proc compare base=work.adhfs
             compare=adam.adhfs;
run;

proc compare base=work.adqs_fixed
             compare=adam.adqs;
run;

proc compare base=work.adtte_fixed
             compare=adam.adtte;
run;
/* Save validated SDTM input permanently */

data sdtm.fa;
    set work.fa_fixed;
run;

/* QC: Verify permanent copy */

proc compare base=work.fa_fixed
             compare=sdtm.fa
             method=exact;
run;