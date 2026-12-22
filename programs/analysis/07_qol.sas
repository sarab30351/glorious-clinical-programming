/*==============================================================*
 | File: 07_qol.sas
 | Purpose: T14.2.4 and F14.2.1 - Quality of life
 | Study: GLORIOUS
 | Input: ADQS
 | SAP: Sections 15-16
 *==============================================================*/

%include "%sysget(HOME)/GLORIOUS/programs/00_setup.sas";
%include "&root./macros/glorious_style.sas";
%include "&root./macros/glorious_report.sas";


/* 1. Prepare ITT questionnaire data */

data work.qol;
    set adam.adqs;
    where ITTFL='Y';
run;


/* 2. Validate parameter and visit structure */

proc sql;

    select PARAMCD,
           AVISITN,
           AVISIT,
           TRT01PN,
           count(*) as N_Records,
           count(distinct USUBJID) as N_Subjects,
           sum(missing(AVAL)) as Missing,
           sum(ANL01FL='Y') as N_Analysis

    from work.qol

    group by PARAMCD, AVISITN, AVISIT, TRT01PN;

quit;


/* 3. Check record uniqueness */

proc sql;

    select USUBJID,
           PARAMCD,
           AVISITN,
           count(*) as N

    from work.qol

    group by USUBJID, PARAMCD, AVISITN
    having count(*) > 1;

quit;


/* 4. Validate missingness flags */

proc sql;

    select count(*) as N_Records,
           sum(missing(AVAL)) as Missing_Scores,

           sum(missing(AVAL) ne
               (MISSINGFL='Y')) as Flag_Mismatches

    from work.qol;

quit;
/* 5. Participant-level HF-QoL availability */

proc sql;

    create table work.qol_availability as

    select USUBJID,
           TRT01PN,
           count(AVAL) as N_Observed

    from work.qol

    where PARAMCD='HFQOL'

    group by USUBJID, TRT01PN;

quit;

proc freq data=work.qol_availability;
    tables TRT01PN*N_Observed /
        norow nocol nopercent;
run;


/* 6. Prepare HF-QoL model dataset */

data work.hfqol_model;
    set work.qol;

    where PARAMCD='HFQOL'
          and ANL01FL='Y'
          and AVISITN in (2,3);
run;


/* 7. Validate model input */

proc sql;

    select TRT01PN,
           count(*) as N_Records,
           count(distinct USUBJID) as N_Subjects,
           sum(missing(AVAL)) as Missing_Outcome,
           sum(missing(BASE)) as Missing_Baseline,

           sum(missing(HRSTATN) or missing(SITEID))
               as Missing_Covariates

    from work.hfqol_model

    group by TRT01PN;

quit;
/* 8. Observed questionnaire scores */

proc means data=work.qol
    nway n nmiss mean std median q1 q3 min max
    maxdec=2;

    class PARAMCD AVISITN TRT01PN;
    var AVAL;

    output out=work.qol_descriptive(
        drop=_TYPE_ _FREQ_)
        n=N
        nmiss=N_Missing
        mean=Mean
        std=SD
        median=Median
        q1=Q1
        q3=Q3
        min=Minimum
        max=Maximum;

run;
/* 9. Sort repeated measurements */

proc sort data=work.hfqol_model;
    by USUBJID AVISITN;
run;
/* 10. Fit prespecified HF-QoL MMRM */

ods output
    ConvergenceStatus=work.qol_convergence
    CovParms=work.qol_covariance
    Tests3=work.qol_tests
    SolutionF=work.qol_parameters
    LSMeans=work.qol_lsmeans
    Diffs=work.qol_diffs
    LSMEstimates=work.qol_treatment_effects
    Contrasts=work.qol_joint;

proc mixed data=work.hfqol_model
    method=reml order=internal;

    class USUBJID TRT01PN AVISITN
          HRSTATN SITEID;

    model AVAL =
        TRT01PN
        AVISITN
        TRT01PN*AVISITN
        BASE
        HRSTATN
        SITEID
        / solution ddfm=kr;

    repeated AVISITN /
        subject=USUBJID
        type=un
        r rcorr;

    /* Adjusted means and pairwise comparisons */

    lsmeans TRT01PN*AVISITN / diff cl;

    /* Visit-specific effects and joint profile test */

    lsmestimate TRT01PN*AVISITN
        'Cycle 4: Methyl vs Placebo' -1  0  1  0,
        'End: Methyl vs Placebo'      0 -1  0  1
        / cl joint;

run;

ods output close;


/* Inspect visit-specific treatment effects */

proc print data=work.qol_treatment_effects noobs;
run;


/* Inspect joint treatment-profile test */

proc print data=work.qol_joint noobs;
run;
/* 11. Assemble observed and adjusted mean scores */

data work.qol_report_long;

    set work.qol_descriptive(in=d)
        work.qol_lsmeans(in=l);

    length section $60 item $40 value $40;

    select(AVISITN);
        when(1) item='Baseline';
        when(2) item='End of cycle 4';
        when(3) item='End of treatment';
        otherwise item='Unexpected visit';
    end;

    if d then do;

        select(PARAMCD);

            when('HFQOL') do;
                section='Observed HF-QoL scores';
                rownum=AVISITN;
            end;

            when('C30TOT') do;
                section='QLQ-C30 source-reported total';
                rownum=7+AVISITN;
            end;

            when('BR23TOT') do;
                section='QLQ-BR23 source-reported total';
                rownum=10+AVISITN;
            end;

            otherwise delete;

        end;

        value=catx(' ',put(Mean,7.2),
            cats('(',put(SD,7.2),')'));

    end;

    else if l then do;

        section='Adjusted HF-QoL scores';
        rownum=AVISITN+2;

        value=catx(' ',put(Estimate,7.2),
            cats('(',catx(', ',
                put(Lower,7.2),
                put(Upper,7.2)),')'));

    end;

    keep section rownum item TRT01PN value;

run;


/* 12. Transpose treatment arms */

proc sort data=work.qol_report_long;
    by rownum section item TRT01PN;
run;

proc transpose data=work.qol_report_long
    out=work.qol_arm_rows(drop=_NAME_)
    prefix=arm;

    by rownum section item;
    id TRT01PN;
    var value;

run;


/* 13. Format adjusted treatment contrasts */

data work.qol_contrast_rows;

    set work.qol_treatment_effects;

    length effect_text $40 p_text $10;

    if index(Label,'Cycle 4:')=1 then rownum=4;
    else if index(Label,'End:')=1 then rownum=5;
    else delete;

    effect_text=catx(' ',put(Estimate,7.2),
        cats('(',catx(', ',
            put(Lower,7.2),
            put(Upper,7.2)),')'));

    p_text=strip(put(Probt,pvalue6.4));

    keep rownum effect_text p_text;

run;

proc sort data=work.qol_contrast_rows;
    by rownum;
run;

data work.qol_combined;

    merge work.qol_arm_rows
          work.qol_contrast_rows;

    by rownum;

run;


/* 14. Joint and interaction test results */

data work.qol_test_rows;

    set work.qol_joint(in=j)
        work.qol_tests(in=t);

    length section $60 item $40 p_text $10;

    section='Overall HF-QoL inference';

    if j then do;
        rownum=6;
        item='Joint treatment-profile test';
    end;

    else if t and Effect='TRT01PN*AVISITN' then do;
        rownum=7;
        item='Treatment-by-visit interaction';
    end;

    else delete;

    p_text=strip(put(ProbF,pvalue6.4));

    keep section rownum item p_text;

run;


/* 15. Final reporting dataset */

data work.qol_final;
    set work.qol_combined
        work.qol_test_rows;
run;

proc sort data=work.qol_final;
    by rownum;
run;

proc print data=work.qol_final noobs;
run;
/* 16. Validate QoL reporting dataset */

proc sql;

    select count(*) as N_Rows,
           count(distinct rownum) as Unique_Rows,

           sum(rownum not in (6,7)
               and (missing(arm0) or missing(arm1)))
               as Missing_Arm_Values,

           sum(rownum in (4,5)
               and missing(effect_text))
               as Missing_Contrasts,

           sum(rownum in (4,5,6,7)
               and missing(p_text))
               as Missing_PValues

    from work.qol_final;

quit;
/* 17. Generate T14.2.4 */

proc optsave out=work.qol_saved_options;
run;

%glorious_open(
    outname=T14.2.4_Quality_of_Life,
    tableid=Table 14.2.4,
    title=Quality-of-life outcomes,
    subtitle=ITT population - available observations,
    population=,
    foot1=Observed scores are mean (SD).,
    foot2=Adjusted means and differences are presented with 95% CIs.,
    foot3=Treatment differences compare methylcobalamin with placebo.
);

/* Portrait PNG to prevent pagination */

ods printer close;

options orientation=portrait
        papersize=(9in 12in);

ods printer printer=png300
    file="&root./outputs/T14.2.4_Quality_of_Life.png"
    style=styles.glorious_plum;

footnote4 j=l
    "MMRM adjusts for baseline HF-QoL, HR status and study centre.";

footnote5 j=l
    "Available participants: placebo 116/117; methylcobalamin 114/117.";

footnote6 j=l
    "P-values are nominal and not adjusted for multiplicity.";

footnote7 j=l
    "EORTC totals are source-reported and have unverified scoring.";

proc report data=work.qol_final nowd
    split='|'
    style(report)=[cellpadding=2 cellspacing=0]
    style(column)=[fontsize=9pt]
    style(header)=[fontsize=9pt];

    column section rownum item arm0 arm1 effect_text p_text;

    define section / order order=data noprint;
    define rownum / order order=internal noprint;

    define item / display "Visit / Statistic"
        style(column)=[cellwidth=1.40in just=l]
        style(header)=[just=l];

    define arm0 / display "Placebo|(N=117)"
        style(column)=[cellwidth=1.35in just=c];

    define arm1 / display "Methylcobalamin|(N=117)"
        style(column)=[cellwidth=1.35in just=c];

    define effect_text / display "Difference|(95% CI)"
        style(column)=[cellwidth=1.45in just=c];

    define p_text / display "p-value"
        style(column)=[cellwidth=0.65in just=c];

    compute before section /
        style=[
            background=cxEDE3EA
            foreground=cx49263F
            fontweight=bold
            fontsize=9pt
            just=l
        ];

        line section $60.;

    endcomp;

run;

%glorious_close();

proc optload data=work.qol_saved_options;
run;
/* 18. Prepare adjusted QoL figure data */

data work.qol_plot;
    set work.qol_lsmeans;

    length Treatment $20;

    if TRT01PN=0 then Treatment='Placebo';
    else if TRT01PN=1 then Treatment='Methylcobalamin';

    keep TRT01PN Treatment AVISITN
         Estimate Lower Upper;
run;

proc sort data=work.qol_plot;
    by TRT01PN AVISITN;
run;


/* 19. Validate figure data */

proc sql;

    select count(*) as N_Rows,

           count(distinct TRT01PN) as N_Arms,

           count(distinct AVISITN) as N_Visits,

           sum(missing(Estimate) or
               missing(Lower) or
               missing(Upper) or
               Lower > Estimate or
               Upper < Estimate)
               as Invalid_Intervals

    from work.qol_plot;

quit;
/* 20. Generate F14.2.1 */

ods listing
    gpath="&root./outputs"
    image_dpi=300
    style=styles.glorious_plum;

ods pdf
    file="&root./outputs/F14.2.1_Adjusted_QoL.pdf"
    style=styles.glorious_plum;

ods graphics on /
    reset=index
    imagename="F14.2.1_Adjusted_QoL"
    outputfmt=png
    width=6in
    height=4in
    attrpriority=none;

title1 j=c "Figure 14.2.1";
title2 j=c "Adjusted HF-QoL trajectories";
title3 j=c "ITT population - available observations";

footnote1 j=l
    "Error bars represent pointwise 95% confidence intervals.";

footnote2 j=l
    "Higher HF-QoL scores indicate greater impairment.";

footnote3 j=l
    "MMRM adjusted for baseline HF-QoL, HR status and centre.";

proc sgplot data=work.qol_plot noborder;

    styleattrs
        datacontrastcolors=(cxA88A9F cx5B2C4A)
        datasymbols=(circlefilled squarefilled)
        datalinepatterns=(shortdash solid);

    series x=AVISITN y=Estimate /
        group=Treatment
        grouporder=data
        lineattrs=(thickness=2)
        name='trajectory';

    scatter x=AVISITN y=Estimate /
        group=Treatment
        grouporder=data
        yerrorlower=Lower
        yerrorupper=Upper
        markerattrs=(size=8);

    xaxis values=(2 3)
        valuesdisplay=("End of cycle 4"
                       "End of treatment")
        label="Visit";

    yaxis values=(0 to 20 by 5)
        label="Adjusted HF-QoL score"
        grid;

    keylegend 'trajectory' /
        location=outside
        position=bottom;

run;

ods pdf close;
ods listing close;

ods graphics / reset=all;

title;
footnote;