/* 0. Initialization */

%let root=/home/u64578214/GLORIOUS;
%let data=&root./data;

ods pdf file="&root./qc/Final_QC.pdf"
    style=journal;

title "GLORIOUS - Final QC";

/* 1. Document execution environment */

%put NOTE: SAS version = &SYSVLONG4;
%put NOTE: Operating system = &SYSSCPL;
%put NOTE: Execution date = &SYSDATE9;
%put NOTE: Project directory = &root.;

/* 2. Verify project directory */

filename project "&root.";

data work.project_inventory;
    length entry $256;

    did=dopen('project');

    if did > 0 then do;
        do i=1 to dnum(did);
            entry=dread(did,i);
            output;
        end;
        rc=dclose(did);
    end;
    else putlog "ERROR: Project directory not found.";

    keep entry;
run;

proc print data=work.project_inventory noobs;
run;

filename project clear;

/* 3. Import analysis datasets */

%macro import_adam(ds);

    %if %sysfunc(fileexist(&data./&ds..csv)) %then
        %let source=&data.;
    %else
        %let source=&root./adam;

    proc import datafile="&source./&ds..csv"
        out=work.&ds.
        dbms=csv replace;
        guessingrows=max;
    run;

%mend;

%import_adam(adsl);
%import_adam(adhfs);
%import_adam(adqs);
%import_adam(adtte);

/* 3.1. Standardize ADQS treatment variable */

data work.adqs;
    set work.adqs(rename=(TRT01PN=TRT01PN_raw));

    TRT01PN=input(cats(TRT01PN_raw),best32.);

    drop TRT01PN_raw;
run;

/* 4. Population reconciliation */

%macro population_qc(ds);

    proc sql;
        select "&ds." as dataset,
               TRT01PN,
               count(*) as records,
               count(distinct USUBJID) as participants
        from work.&ds.
        group by TRT01PN;
    quit;

%mend;

%population_qc(adsl);
%population_qc(adhfs);
%population_qc(adqs);
%population_qc(adtte);

/* 5. Participant and treatment consistency */

%macro link_qc(ds);

    proc sql;
        select "&ds." as dataset,
               sum(missing(a.USUBJID)) as unmatched_records,
               sum(case
                   when not missing(a.USUBJID)
                    and b.TRT01PN ne a.TRT01PN
                   then 1 else 0
               end) as treatment_mismatches
        from work.&ds. as b
        left join work.adsl as a
            on b.USUBJID = a.USUBJID;
    quit;

%mend;

%link_qc(adhfs);
%link_qc(adqs);
%link_qc(adtte);

/* 6. Duplicate logical record keys */

%macro duplicate_qc(ds, keys);

    proc sql;
        select "&ds." as dataset,
               count(*) as duplicate_keys
        from (
            select &keys., count(*) as n
            from work.&ds.
            group by &keys.
            having count(*) > 1
        ) as duplicates;
    quit;

%mend;

%duplicate_qc(adsl, USUBJID);
%duplicate_qc(adhfs, %str(USUBJID, PARAMCD));
%duplicate_qc(adqs, %str(USUBJID, PARAMCD, AVISITN));
%duplicate_qc(adtte, %str(USUBJID, PARAMCD));

/* 7.1. Primary endpoint consistency */

proc sql;
    select p.TRT01PN,
           count(*) as n,
           sum(p.AVAL=1) as primary_events,
           sum(f.AVAL in (2,3)) as events_from_grade,
           sum(p.AVAL ne (f.AVAL in (2,3))
               or missing(f.AVAL)) as mismatches
    from work.adhfs as p
    left join work.adhfs as f
        on p.USUBJID=f.USUBJID
       and f.PARAMCD="HFSFINAL"
    where p.PARAMCD="HFS2PLUS"
      and p.ITTFL="Y"
    group by p.TRT01PN;
quit;

/* 7.2. Survival endpoint consistency */

proc sql;
    select PARAMCD,
           TRT01PN,
           count(*) as n,
           sum(CNSR=0) as events,
           sum(CNSR=1) as censored,
           sum(CNSR not in (0,1)
               or missing(AVAL)
               or AVAL<0) as invalid_records
    from work.adtte
    group by PARAMCD, TRT01PN;
quit;

/* 7.3. Observed HF-QoL scores */

proc sql;
    select AVISITN,
           TRT01PN,
           count(AVAL) as observed,
           sum(missing(AVAL)) as missing_n,
           mean(AVAL) as mean format=8.2,
           std(AVAL) as sd format=8.2
    from work.adqs
    where PARAMCD="HFQOL"
    group by AVISITN, TRT01PN;
quit;

/* 8.1. Import FA */

proc import datafile="&data./fa.csv"
    out=work.fa
    dbms=csv replace;
    guessingrows=max;
run;

/* 8.2. Participant-level toxicity QC */

proc sql;
    create table work.qc_safety as
    select a.USUBJID,
           a.TRT01PN,
           count(f.FAOBJ) as records,
           count(distinct f.FAOBJ) as categories,
           max(input(cats(f.FASTRESN),best32.))
               as maxgrade
    from work.adsl as a
    left join work.fa as f
        on a.USUBJID=f.USUBJID
       and f.FACAT="TOXICITY ASSESSMENT"
       and f.FASCAT="RELEASED SUMMARY"
       and f.FATESTCD="TOXGR"
       and f.FAOBJ ne "HAND-FOOT SYNDROME"
    group by a.USUBJID, a.TRT01PN;
quit;

/* 8.3. Reconcile safety outcomes */

proc sql;
    select TRT01PN,
           count(*) as participants,
           sum(records) as records,
           sum(categories ne 15 or records ne 15)
               as incomplete_participants,
           sum(maxgrade>0) as any_toxicity,
           sum(maxgrade>=3) as severe_toxicity,
           sum(maxgrade=4) as grade4
    from work.qc_safety
    group by TRT01PN;
quit;

/* 9. Close QC report */

ods pdf close;
title;