/*==============================================================*
 | File: 05_sensitivity.sas
 | Purpose: T14.2.2 - Primary endpoint sensitivity analyses
 | Study: GLORIOUS
 | Input: ADSL, ADHFS
 | SAP: Sections 10-12
 *==============================================================*/

ods pdf close;
ods rtf close;
ods printer close;

options nodate nonumber;

title;
footnote;

%include "%sysget(HOME)/GLORIOUS/programs/00_setup.sas";
%include "&root./macros/glorious_style.sas";
%include "&root./macros/glorious_report.sas";


/* 1. Prepare participant-level HFS information */

proc sort data=adam.adhfs(
    where=(PARAMCD in (
        'HFS2PLUS', 'HFSFINAL', 'NHFSMOD',
        'HFSCYC1', 'HFSCYC2', 'HFSCYC3', 'HFSCYC4',
        'HFSCYC5', 'HFSCYC6', 'HFSCYC7', 'HFSCYC8'
    )))
    out=work.sens_hfs_long;

    by USUBJID;

run;

proc transpose data=work.sens_hfs_long
    out=work.sens_hfs(drop=_NAME_);

    by USUBJID;
    id PARAMCD;
    var AVAL;

run;


/* 2. Construct sensitivity analysis dataset */

proc sql;

    create table work.sens as

    select a.*,
           b.HFS2PLUS,
           b.HFSFINAL,
           b.NHFSMOD,
           b.HFSCYC1,
           b.HFSCYC2,
           b.HFSCYC3,
           b.HFSCYC4,
           b.HFSCYC5,
           b.HFSCYC6,
           b.HFSCYC7,
           b.HFSCYC8

    from adam.adsl as a

    left join work.sens_hfs as b
        on a.USUBJID = b.USUBJID

    where a.ITTFL = 'Y';

quit;


/* 3. Validate sensitivity analysis dataset */

proc sql;

    select TRT01PN,
           count(*) as N,
           count(distinct USUBJID) as N_Subjects,
           sum(missing(HFS2PLUS)) as Missing_Endpoint,
           sum(missing(NHFSMOD)) as Missing_Modification,
           sum(missing(COMPLPCT)) as Missing_Compliance,
           sum(PPFL='Y') as N_PP,
           sum(PPFL='N') as Excluded_PP

    from work.sens

    group by TRT01PN;

quit;


/* 4. Validate operational PP definition */

proc sql;

    select count(*) as PP_Definition_Mismatches

    from work.sens

    where (PPFL='Y') ne
          (not missing(COMPLPCT) and COMPLPCT >= 80);

quit;
/* 5. Compare ITT and PP event counts */

proc sql;

    select TRT01PN,
           PPFL,
           count(*) as N,
           sum(HFS2PLUS=1) as Events,
           mean(HFS2PLUS)*100 as Risk_Pct
               format=6.2

    from work.sens

    group by TRT01PN, PPFL;

quit;


/* 6. Review participants with low compliance */

proc print data=work.sens noobs;

    where PPFL='N';

    var USUBJID TRT01PN COMPLPCT
        HFSFINAL HFS2PLUS NHFSMOD;

run;


/* 7. Review non-HFS treatment modifications */

proc print data=work.sens noobs;

    where NHFSMOD > 0;

    var USUBJID TRT01PN NHFSMOD
        HFSFINAL CAPDOSE COMPLPCT
        HFSCYC1-HFSCYC8;

run;
/* 8. Construct reconstructed PP population */

data work.pp;
    set work.sens;
    where PPFL='Y';
run;


/* 9. Check centre-level outcome distribution */

proc freq data=work.pp;
    tables SITEID*HFS2PLUS / norow nocol nopercent;
run;


/* 10. Fit PP logistic regression */

ods output
    ConvergenceStatus=work.pp_convergence
    ParameterEstimates=work.pp_parameters;

proc logistic data=work.pp;

    class TRT01PN(ref='0')
          HRSTATN(ref=first)
          SITEID(ref='1') / param=ref;

    model HFS2PLUS(event='1') =
          TRT01PN HRSTATN SITEID;

    store work.pp_model;

run;

ods output close;
/* 11. Construct counterfactual scenarios */

data work.pp_counterfactual;
    set work.pp;

    TRT01PN=0;
    output;

    TRT01PN=1;
    output;

run;


/* 12. Predict counterfactual risks */

proc plm restore=work.pp_model;

    score data=work.pp_counterfactual
          out=work.pp_predicted
          predicted=PredRisk / ilink;

run;


/* 13. Validate predictions */

proc sql;

    select TRT01PN,
           count(*) as N,
           count(distinct USUBJID) as N_Subjects,
           sum(missing(PredRisk)) as Missing_Predictions,
           sum(PredRisk < 0 or PredRisk > 1)
               as Invalid_Predictions

    from work.pp_predicted
    group by TRT01PN;

quit;


/* 14. Calculate standardized risks */

proc sql;

    create table work.pp_risks as

    select TRT01PN,
           count(*) as N,
           mean(PredRisk) as Risk

    from work.pp_predicted
    group by TRT01PN;

quit;


/* 15. Calculate adjusted PP effects */

proc sql;

    create table work.pp_effects as

    select a.Risk as Risk_Placebo,
           b.Risk as Risk_Methyl,
           b.Risk-a.Risk as Adjusted_RD,
           b.Risk/a.Risk as Adjusted_RR

    from work.pp_risks as a,
         work.pp_risks as b

    where a.TRT01PN=0 and b.TRT01PN=1;

quit;

proc print data=work.pp_effects noobs;
    format _numeric_ 12.6;
run;
/* 16. Prepare variance estimation inputs */

proc sql;
    create table work.pp_variance_input as
    select a.USUBJID,
           a.TRT01PN,
           a.HRSTATN,
           a.SITEID,
           a.HFS2PLUS,
           b.PredRisk as P0,
           c.PredRisk as P1

    from work.pp as a

    inner join work.pp_predicted as b
        on a.USUBJID=b.USUBJID and b.TRT01PN=0

    inner join work.pp_predicted as c
        on a.USUBJID=c.USUBJID and c.TRT01PN=1;
quit;


/* Reconstruct the logistic regression design matrix */

data work.pp_variance_input;
    set work.pp_variance_input;

    Intercept=1;

    array sites[6] Site2-Site7;

    do j=1 to 6;
        sites[j]=(strip(vvalue(SITEID))=
                  strip(put(j+1,8.)));
    end;

    drop j;
run;


/* 17. Empirical sandwich variance estimation */

proc iml;

    use work.pp_variance_input;

    read all var {
        Intercept TRT01PN HRSTATN
        Site2 Site3 Site4 Site5 Site6 Site7
    } into X;

    read all var {HFS2PLUS TRT01PN P0 P1}
        into D;

    close work.pp_variance_input;

    n=nrow(X);
    k=ncol(X);

    y=D[,1];
    t=D[,2];
    p0=D[,3];
    p1=D[,4];

    p=(1-t)#p0+t#p1;

    X0=X;
    X1=X;

    X0[,2]=j(n,1,0);
    X1[,2]=j(n,1,1);

    /* Logistic score and information matrix */

    S=X#repeat(y-p,1,k);

    B=X`*(X#repeat(p#(1-p),1,k))/n;

    /* Standardized risks and gradients */

    R0=mean(p0);
    R1=mean(p1);

    G0=X0`*(p0#(1-p0))/n;
    G1=X1`*(p1#(1-p1))/n;

    /* Influence functions */

    IF0=p0-R0+S*solve(B,G0);
    IF1=p1-R1+S*solve(B,G1);

    IF_RD=IF1-IF0;
    IF_LogRR=IF1/R1-IF0/R0;

    /* Effects and standard errors */

    RD=R1-R0;
    RR=R1/R0;

    SE_RD=sqrt(mean(IF_RD##2)/n);
    SE_LogRR=sqrt(mean(IF_LogRR##2)/n);

    z=quantile("Normal",0.975);

    RD_LCL=RD-z*SE_RD;
    RD_UCL=RD+z*SE_RD;

    RR_LCL=exp(log(RR)-z*SE_LogRR);
    RR_UCL=exp(log(RR)+z*SE_LogRR);

    /* Numerical QC */

    MaxMeanScore=max(abs(S[+,]/n));
    MeanIF0=mean(IF0);
    MeanIF1=mean(IF1);

    print n MaxMeanScore MeanIF0 MeanIF1;

    /* Save results */

    create work.pp_ci var {
        n RD SE_RD RD_LCL RD_UCL
        RR SE_LogRR RR_LCL RR_UCL
    };

    append;
    close work.pp_ci;

quit;

proc print data=work.pp_ci noobs;
    format _numeric_ 12.6;
run;
/* 18. Non-HFS modification sensitivity scenarios */

data work.mod_scenarios;
    set work.sens;

    do Scenario=0 to 3;

        HFS_Sens=HFS2PLUS;

        if NHFSMOD > 0 then do;

            if TRT01PN=1 and Scenario in (1,3)
                then HFS_Sens=1;

            if TRT01PN=0 and Scenario in (2,3)
                then HFS_Sens=1;

        end;

        output;

    end;
run;


/* 19. Calculate scenario-specific crude effects */

proc sql;
    create table work.mod_effects as

    select Scenario,
           sum(TRT01PN=0) as N0,
           sum(TRT01PN=1) as N1,
           sum(TRT01PN=0 and HFS_Sens=1) as E0,
           sum(TRT01PN=1 and HFS_Sens=1) as E1

    from work.mod_scenarios
    group by Scenario;

quit;

data work.mod_effects;
    set work.mod_effects;

    Risk0=E0/N0;
    Risk1=E1/N1;

    RD=Risk1-Risk0;
    RR=Risk1/Risk0;

run;

proc print data=work.mod_effects noobs;
    format Risk0 Risk1 RD RR 12.6;
run;


/* 20. Validate scenario construction */

proc sql;

    select Scenario,
           count(*) as N,
           count(distinct USUBJID) as N_Subjects,
           sum(HFS_Sens ne HFS2PLUS) as Reclassified,
           sum(HFS_Sens < HFS2PLUS) as Lost_Events,
           sum(NHFSMOD=0 and HFS_Sens ne HFS2PLUS)
               as Invalid_Changes

    from work.mod_scenarios
    group by Scenario;

quit;
/* 21. Obtain reporting counts */

proc sql;
    create table work.sens_counts as
    select sum(TRT01PN=0) as ITT0,
           sum(TRT01PN=1) as ITT1,

           sum(TRT01PN=0 and missing(HFS2PLUS)) as M0,
           sum(TRT01PN=1 and missing(HFS2PLUS)) as M1,

           sum(TRT01PN=0 and PPFL='Y') as PP0,
           sum(TRT01PN=1 and PPFL='Y') as PP1,

           sum(TRT01PN=0 and PPFL='Y' and HFS2PLUS=1) as PE0,
           sum(TRT01PN=1 and PPFL='Y' and HFS2PLUS=1) as PE1

    from work.sens;
quit;


/* 22. Missing outcomes and PP reporting rows */

data work.sens_pp_rows;

    set work.sens_counts;
    set work.pp_effects;
    set work.pp_ci;

    length section $50 item $65
           arm0 arm1 $20 rd_text rr_text $30;

    section='Missing primary outcomes';

    rownum=1;
    item='Missing endpoints, n/N';

    arm0=cats(M0,'/',ITT0);
    arm1=cats(M1,'/',ITT1);

    output;

    section='Reconstructed per-protocol analysis';

    rownum=2;
    item='Observed events, n/N';

    arm0=cats(PE0,'/',PP0);
    arm1=cats(PE1,'/',PP1);

    output;

    rownum=3;
    item='Standardized risk (%)';

    arm0=strip(put(100*Risk_Placebo,6.2));
    arm1=strip(put(100*Risk_Methyl,6.2));

    output;

    call missing(arm0,arm1);

    rownum=4;
    item='Adjusted treatment effect';

    rd_text=strip(put(100*RD,7.2));
    rr_text=strip(put(RR,6.3));

    output;

    rownum=5;
    item='95% CI';

    rd_text=cats('(',catx(', ',
        put(100*RD_LCL,7.2),
        put(100*RD_UCL,7.2)),')');

    rr_text=cats('(',catx(', ',
        put(RR_LCL,6.3),
        put(RR_UCL,6.3)),')');

    output;

    keep section rownum item arm0 arm1 rd_text rr_text;

run;


/* 23. Treatment modification reporting rows */

data work.sens_scenario_rows;

    set work.mod_effects;

    length section $50 item $65
           arm0 arm1 $20 rd_text rr_text $30;

    section='Non-HFS treatment modification scenarios';

    rownum=6+Scenario;

    select(Scenario);

        when(0) item='S0: Observed outcomes';
        when(1) item='S1: Methyl non-events reassigned';
        when(2) item='S2: Placebo non-events reassigned';
        when(3) item='S3: All affected non-events reassigned';
        otherwise item='Unknown scenario';

    end;

    arm0=cats(E0,'/',N0);
    arm1=cats(E1,'/',N1);

    rd_text=strip(put(100*RD,7.2));
    rr_text=strip(put(RR,6.3));

    keep section rownum item arm0 arm1 rd_text rr_text;

run;


/* 24. Combine reporting rows */

data work.sens_final;
    set work.sens_pp_rows
        work.sens_scenario_rows;
run;

proc print data=work.sens_final noobs;
run;
/* 25. Validate reporting dataset */

proc sql;

    select count(*) as N_Rows,
           count(distinct rownum) as Unique_Rows,

           sum(rownum in (1,2,3,6,7,8,9)
               and (missing(arm0) or missing(arm1)))
               as Missing_Arm_Values,

           sum(rownum in (4,5,6,7,8,9)
               and (missing(rd_text) or missing(rr_text)))
               as Missing_Effects

    from work.sens_final;

quit;
/* 26. Generate T14.2.2 */

%glorious_open(
    outname=T14.2.2_Sensitivity,
    tableid=Table 14.2.2,
    title=Primary endpoint sensitivity analyses,
    subtitle=ITT and reconstructed PP populations,
    population=,
    foot1=Treatment effects compare methylcobalamin with placebo.,
    foot2=Missing-outcome sensitivity scenarios were not applicable.,
    foot3=PP population reconstructed using compliance of at least 80%.
);

footnote4 j=l
    "PP estimates use marginal standardization and empirical sandwich variance.";

footnote5 j=l
    "Modification scenarios report crude effects without confidence intervals.";

footnote6 j=l
    "Outcome reassignment was restricted to non-events with non-HFS modification.";

footnote7 j=l
    "RD = risk difference; RR = risk ratio; pp = percentage points.";

proc report data=work.sens_final nowd
    split='|'
    style(report)=[cellpadding=2 cellspacing=0]
    style(column)=[fontsize=9pt]
    style(header)=[fontsize=9pt];

    column section rownum item arm0 arm1 rd_text rr_text;

    define section / order order=data noprint;

    define rownum / order order=internal noprint;

    define item / display "Analysis"
        style(column)=[cellwidth=1.65in just=l]
        style(header)=[just=l];

    define arm0 / display "Placebo"
        style(column)=[cellwidth=0.75in just=c];

    define arm1 / display "Methylcobalamin"
        style(column)=[cellwidth=1.15in just=c];

    define rd_text / display "RD (pp)"
        style(column)=[cellwidth=1.05in just=c];

    define rr_text / display "RR"
        style(column)=[cellwidth=1.00in just=c];

    compute before section /
        style=[
            background=cxEDE3EA
            foreground=cx49263F
            fontweight=bold
            fontsize=9pt
            just=l
        ];

        line section $50.;

    endcomp;

run;

%glorious_close();