/* 1. Project setup */

%include "%sysget(HOME)/GLORIOUS/programs/00_setup.sas";

%include "&root./macros/glorious_style.sas";
%include "&root./macros/glorious_report.sas";

/* 2. Prepare ITT survival dataset */

data work.surv_input;
    set adam.adtte;
    where ITTFL = 'Y'
      and ANL01FL = 'Y'
      and PARAMCD in ('DFS', 'OS');
run;

/* 3. Validate analysis records */

proc sql;
    select PARAMCD,
           TRT01PN,
           count(*) as N,
           count(distinct USUBJID) as Participants,
           sum(CNSR = 0) as Events,
           sum(CNSR = 1) as Censored,
           sum(missing(AVAL) or AVAL < 0) as Invalid_Time,
           sum(missing(CNSR) or CNSR not in (0,1))
               as Invalid_CNSR
    from work.surv_input
    group by PARAMCD, TRT01PN;
quit;
ods graphics on;

proc sort data=work.surv_input;
    by PARAMCD;
run;

proc lifetest data=work.surv_input
    plots=survival(atrisk=0 180 365 730 1095);

    by PARAMCD;
    time AVAL*CNSR(1);
    strata TRT01PN;

run;
/* 5. Survival estimates at 1 and 2 years */

proc lifetest data=work.surv_input
    timelist=365 730
    outsurv=work.surv_landmarks
    reduceout
    conftype=loglog
    noprint;

    by PARAMCD;
    time AVAL*CNSR(1);
    strata TRT01PN;

run;

proc print data=work.surv_landmarks noobs;
run;
/* 6.1. Survival figure style */

proc format;
    value survtrt
        0 = 'Placebo'
        1 = 'Methylcobalamin';
run;

proc template;
    define style styles.glorious_survival;
        parent = styles.glorious_plum;

        style GraphData1 from GraphData1 /
            contrastcolor = cx68616A
            color = cxD9D5D8
            linestyle = 2;

        style GraphData2 from GraphData2 /
            contrastcolor = cx5B2C4A
            color = cxC8A7BD
            linestyle = 1;

    end;
run;
/* 6.2. Reusable survival figure macro */

%macro survival_figure(endpoint, outname, figid, heading);

    options nodate nonumber;
ods noproctitle;

ods printer printer=png300
    file="&root./outputs/&outname..png"
    style=styles.glorious_survival;

    ods pdf file="&root./outputs/&outname..pdf"
        style=styles.glorious_survival;

    ods graphics on /
        reset=index
        imagename="&outname"
        outputfmt=png
        attrpriority=none
        width=6.6in
        height=4.6in;

    title1 "&figid";
    title2 "&heading";
    title3 "ITT population";

    footnote1 "Pointwise 95% confidence intervals.";
    footnote2 "Supportive analysis; interpretation limited by few events.";
    
    %if &endpoint = DFS %then %do;
    footnote3 "DFS censoring is based on released follow-up dates.";
%end;

    ods select SurvivalPlot;

    proc lifetest data=work.surv_input
        conftype=loglog
        plots=survival(
            cl
            atrisk(outside maxlen=20 atrisktickonly)
            =0 365 730 1000
        );

        where PARAMCD="&endpoint";

        time AVAL*CNSR(1);
        strata TRT01PN / order=internal notest;

        format TRT01PN survtrt.;
        label AVAL="Days since randomization"
              TRT01PN="Randomized treatment";

    run;

    ods pdf close;
    ods printer close;
ods proctitle;
    ods select all;

    title;
    footnote;

%mend survival_figure;


/* 6.3. Generate DFS and OS figures */

%survival_figure(
    DFS,
    F14.2.2_DFS,
    Figure 14.2.2,
    Disease-free survival
);

%survival_figure(
    OS,
    F14.2.3_OS,
    Figure 14.2.3,
    Overall survival
);
/* 7.1. Survival counts */

proc sql;
    create table work.surv_counts as
    select PARAMCD,
           TRT01PN,
           count(*) as N,
           sum(CNSR=0) as Events,
           sum(CNSR=1) as Censored,
           sum(AVAL >= 365) as Risk365,
           sum(AVAL >= 730) as Risk730
    from work.surv_input
    group by PARAMCD, TRT01PN;
quit;
/* 7.2. Construct reporting rows */

data work.surv_count_long;
    set work.surv_counts;

    length item $50 cell $40;

    rownum=1;
    item='Observed events, n';
    cell=strip(put(Events, 8.));
    output;

    rownum=2;
    item='Censored participants, n';
    cell=strip(put(Censored, 8.));
    output;

    rownum=4;
    item='At risk at 1 year, n';
    cell=strip(put(Risk365, 8.));
    output;

    rownum=6;
    item='At risk at 2 years, n';
    cell=strip(put(Risk730, 8.));
    output;

    keep PARAMCD TRT01PN rownum item cell;
run;

data work.surv_est_long;
    set work.surv_landmarks;

    length item $50 cell $40;

    if TIMELIST=365 then do;
        rownum=3;
        item='1-year survival, % (95% CI)';
    end;

    else if TIMELIST=730 then do;
        rownum=5;
        item='2-year survival, % (95% CI)';
    end;

    else delete;

    cell=catx(' ',
        put(100*SURVIVAL, 6.2),
        cats('(', catx(', ',
            put(100*SDF_LCL, 6.2),
            put(100*SDF_UCL, 6.2)), ')'));

    keep PARAMCD TRT01PN rownum item cell;
run;
/* 7.3. Assemble survival table */

data work.surv_long;
    set work.surv_count_long
        work.surv_est_long;

    length section $50;

    if PARAMCD='DFS' then
        section='Disease-free survival (DFS)';

    else if PARAMCD='OS' then
        section='Overall survival (OS)';

    format TRT01PN best12.;
run;

proc sort data=work.surv_long;
    by section rownum item;
run;

proc transpose data=work.surv_long
    out=work.surv_final(drop=_NAME_)
    prefix=arm;

    by section rownum item;
    id TRT01PN;
    var cell;

run;

/* QC */

proc sql;
    select count(*) as N_Rows,
           sum(missing(arm0)) as Missing_Placebo,
           sum(missing(arm1)) as Missing_Methyl
    from work.surv_final;
quit;

proc print data=work.surv_final noobs;
run;
/* 7.4. Generate final table */

%glorious_open(
    outname=T14.2.5_Survival_QC,
    tableid=Table 14.2.5,
    title=Survival outcomes,
    subtitle=By randomized treatment,
    population=ITT population,
    foot1=Kaplan-Meier estimates with pointwise 95% log-log confidence intervals.,
    foot2=Median survival was not reached for either endpoint in either arm.,
    foot3=DFS censoring uses released follow-up dates.
);

footnote4 j=l
    "Supportive analyses; interpretation is limited by few events.";

proc report data=work.surv_final nowd
    split='|'
    style(report)=[cellpadding=2 cellspacing=0]
    style(column)=[fontsize=9pt]
    style(header)=[fontsize=9pt];

    column section rownum item arm0 arm1;

    define section / order order=data noprint;
    define rownum / order order=internal noprint;

    define item / display "Endpoint / Statistic"
        format=$32.
        style(column)=[cellwidth=2.25in just=l]
        style(header)=[just=l];

    define arm0 / display "Placebo|(N=117)"
        format=$24.
        style(column)=[cellwidth=1.75in just=c];

    define arm1 / display "Methylcobalamin|(N=117)"
        format=$24.
        style(column)=[cellwidth=1.80in just=c];

    compute before section /
        style=[
            background=cxEDE3EA
            foreground=cx49263F
            fontweight=bold
            just=l
        ];

        line section $32.;

    endcomp;

run;
%glorious_close();