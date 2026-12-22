/*==============================================================*
 | File: 04_primary_efficacy.sas
 | Purpose: T14.2.1 - Primary efficacy analysis
 | Study: GLORIOUS
 | Input: ADSL, ADHFS
 | Population: ITT
 | SAP: Sections 4, 7, 9 and 10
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


/* 1. Validate primary endpoint record uniqueness */

proc sql;

    select USUBJID, PARAMCD,
           count(*) as N_Records

    from adam.adhfs

    where PARAMCD in ('HFS2PLUS', 'HFSFINAL')

    group by USUBJID, PARAMCD

    having count(*) > 1;

quit;


/* 2. Construct primary ITT analysis dataset */

proc sql;

    create table work.primary as

    select a.USUBJID,
           a.TRT01PN,
           a.HRSTATN,
           a.SITEID,
           a.ITTFL,
           a.PPFL,
           b.AVAL as HFS2PLUS,
           b.ANL01FL,
           c.AVAL as HFSFINAL

    from adam.adsl as a

    left join adam.adhfs as b
        on a.USUBJID = b.USUBJID
        and b.PARAMCD = 'HFS2PLUS'

    left join adam.adhfs as c
        on a.USUBJID = c.USUBJID
        and c.PARAMCD = 'HFSFINAL'

    where a.ITTFL = 'Y';

quit;


/* 3. Validate primary endpoint and covariates */

proc sql;

    select TRT01PN,
           count(*) as N_Rows,
           count(distinct USUBJID) as N_Subjects,

           sum(missing(HFS2PLUS)) as Missing_Endpoint,

           sum(not missing(HFS2PLUS)
               and HFS2PLUS not in (0,1))
               as Invalid_Endpoint,

           sum(missing(HFSFINAL)
               or HFSFINAL not in (0,1,2,3)
               or missing(HFS2PLUS)
               or HFS2PLUS ne (HFSFINAL >= 2))
               as Grade_Check_Fail,

           sum(ANL01FL ne 'Y') as Invalid_Flag,

           sum(missing(HRSTATN)
               or missing(SITEID))
               as Missing_Covariates

    from work.primary

    group by TRT01PN;

quit;


/* 4. Inspect primary endpoint distribution */

proc freq data=work.primary;

    tables TRT01PN * HFS2PLUS
        / nocol nopercent missing;

run;
/* 5. Inspect events within study centres */

proc sql;

    select SITEID,
           TRT01PN,
           count(*) as N,
           sum(HFS2PLUS = 1) as Events,
           sum(HFS2PLUS = 0) as Non_Events

    from work.primary

    group by SITEID, TRT01PN;

quit;
/* 6. Fit adjusted logistic regression */

ods output
    ConvergenceStatus = work.model_convergence
    ParameterEstimates = work.model_parameters;

proc logistic data=work.primary;

    class TRT01PN (ref='0')
          HRSTATN (ref=first)
          SITEID  (ref='1')
          / param=ref;

    model HFS2PLUS(event='1') =
        TRT01PN
        HRSTATN
        SITEID;

store work.primary_model;
run;

ods output close;


/* Inspect convergence */

proc print data=work.model_convergence noobs;
run;


/* Inspect parameter estimates */

proc print data=work.model_parameters noobs;

run;
/* 7. Construct counterfactual prediction dataset */

data work.counterfactual;
    set work.primary;

    keep USUBJID TRT01PN HRSTATN SITEID;

    TRT01PN = 0;
    output;

    TRT01PN = 1;
    output;
run;

proc print data=work.counterfactual(obs=10) noobs;
run;
/* 8. Predict HFS risk under both treatment conditions */

proc plm restore=work.primary_model;

    score data=work.counterfactual
          out=work.predicted
          predicted=PredRisk / ilink;

run;

proc print data=work.predicted(obs=10) noobs;
run;
/* 9. QC of counterfactual predictions */

proc sql;

    select TRT01PN,
           count(*) as N_Predictions,
           count(distinct USUBJID) as N_Subjects,
           sum(missing(PredRisk)) as Missing,
           sum(not missing(PredRisk)
               and (PredRisk < 0 or PredRisk > 1))
               as Invalid,
           min(PredRisk) as Min_Risk,
           max(PredRisk) as Max_Risk

    from work.predicted

    group by TRT01PN;

quit;
/* 10. Calculate marginal standardized risks */

proc sql;

    create table work.standardized_risks as

    select TRT01PN,
           count(PredRisk) as N,
           mean(PredRisk) as Risk format=10.6

    from work.predicted

    group by TRT01PN;

quit;

proc print data=work.standardized_risks noobs;
run;
/* 11. Calculate adjusted RD and RR */

proc sql;

    create table work.adjusted_effects as

    select a.Risk as Risk_Placebo,
           b.Risk as Risk_Methyl,
           b.Risk - a.Risk as Adjusted_RD,
           b.Risk / a.Risk as Adjusted_RR

    from work.standardized_risks as a,
         work.standardized_risks as b

    where a.TRT01PN = 0
      and b.TRT01PN = 1;

quit;

proc print data=work.adjusted_effects noobs;
    format _numeric_ 10.6;
run;
/* 12. Generate stratified bootstrap samples */

proc sort data=work.primary
          out=work.bootstrap_input;
    by TRT01PN USUBJID;
run;

proc surveyselect data=work.bootstrap_input
    out=work.bootstrap
    method=urs
    samprate=1
    outhits
    reps=2000
    seed=20261130;

    strata TRT01PN;

run;

proc print data=work.bootstrap(obs=10) noobs;
run;
/* 13. QC of bootstrap sample sizes */

proc sql;

    create table work.boot_sizes as

    select Replicate,
           TRT01PN,
           count(*) as N

    from work.bootstrap

    group by Replicate, TRT01PN;


    select count(distinct Replicate) as N_Replicates,
           count(*) as N_Rows

    from work.bootstrap;


    select count(*) as N_Groups,
           min(N) as Min_N,
           max(N) as Max_N,
           sum(N ne 117) as Invalid_Groups

    from work.boot_sizes;

quit;
/* 14. Inspect centre-level separation conditions */

proc sql;

    create table work.boot_site as

    select Replicate,
           SITEID,
           count(*) as N,
           sum(HFS2PLUS=1) as Events,
           sum(HFS2PLUS=0) as Non_Events

    from work.bootstrap

    group by Replicate, SITEID;


    create table work.boot_diagnostics as

    select Replicate,
           count(*) as N_Sites,

           sum(Events=0 or Non_Events=0)
               as Single_Outcome_Sites

    from work.boot_site

    group by Replicate;

quit;


proc sql;

    select count(*) as N_Replicates,

           sum(Single_Outcome_Sites > 0)
               as Separation_Risk,

           100*mean(Single_Outcome_Sites > 0)
               as Separation_Pct format=6.2,

           sum(N_Sites < 7)
               as Missing_Site_Replicates

    from work.boot_diagnostics;

quit;
/* 15. Fit logistic regression in each bootstrap sample */

proc sort data=work.bootstrap;
    by Replicate;
run;

ods exclude all;

ods output
    ConvergenceStatus = work.boot_convergence
    ParameterEstimates = work.boot_parameters;

proc logistic data=work.bootstrap;

    by Replicate;

    class TRT01PN (ref='0')
          HRSTATN (ref=first)
          SITEID  (ref='1')
          / param=ref;

    model HFS2PLUS(event='1') =
        TRT01PN
        HRSTATN
        SITEID;

run;

ods output close;
ods exclude none;
/* 16. Summarize bootstrap convergence */

proc freq data=work.boot_convergence;
    tables Status * Reason / list missing;
run;

proc sql;
    select count(*) as N_Status_Records,
           count(distinct Replicate) as N_Replicates
    from work.boot_convergence;
quit;
/* 17. Combine separation and convergence diagnostics */

proc sql;

    create table work.boot_qc as

    select a.*,
           b.Status,
           b.Reason

    from work.boot_diagnostics as a

    left join work.boot_convergence as b
        on a.Replicate = b.Replicate
        and b.NullModel = 0;

quit;

data work.boot_qc;
    set work.boot_qc;

    Separation = (Single_Outcome_Sites > 0);
    Missing_Site = (N_Sites < 7);

    length Fit_Status $20;

    if missing(Status) then
        Fit_Status = 'No status returned';
    else if Status = 0 then
        Fit_Status = 'Converged';
    else
        Fit_Status = 'Nonzero status';
run;

proc freq data=work.boot_qc;
    tables Separation * Fit_Status
           Missing_Site * Fit_Status / missing;
run;

proc sql;
    select count(*) as N_Rows,
           count(distinct Replicate) as N_Replicates
    from work.boot_qc;
quit;

/* 18. Exploratory Firth logistic regression */

ods exclude all;

ods output
    ConvergenceStatus = work.firth_convergence
    ParameterEstimates = work.firth_parameters;

proc logistic data=work.primary;

    class TRT01PN (ref='0')
          HRSTATN (ref=first)
          SITEID (ref='1')
          / param=ref;

    model HFS2PLUS(event='1') =
        TRT01PN HRSTATN SITEID / firth;

    output out=work.firth_fitted
           p=PredRisk;

    score data=work.counterfactual
          out=work.firth_predicted;

run;

ods output close;
ods exclude none;


/* 19. Firth marginal standardization */

proc sql;

    create table work.firth_risks as
    select TRT01PN,
           count(*) as N,
           sum(missing(P_1)) as Missing,
           sum(not missing(P_1) and
               (P_1 < 0 or P_1 > 1)) as Invalid,
           mean(P_1) as Risk format=10.6
    from work.firth_predicted
    group by TRT01PN;

    create table work.firth_effects as
    select a.Risk as Risk_Placebo,
           b.Risk as Risk_Methyl,
           b.Risk - a.Risk as Adjusted_RD,
           b.Risk / a.Risk as Adjusted_RR
    from work.firth_risks as a,
         work.firth_risks as b
    where a.TRT01PN = 0
      and b.TRT01PN = 1;

quit;

proc print data=work.firth_risks noobs;
run;

proc print data=work.firth_effects noobs;
    format _numeric_ 10.6;
run;


/* 20. Check overall probability calibration */

proc sql;

    select count(*) as N,
           count(PredRisk) as N_Predicted,
           mean(HFS2PLUS) as Observed_Risk,
           mean(PredRisk) as Fitted_Risk,
           calculated Fitted_Risk -
           calculated Observed_Risk as Difference
    from work.firth_fitted;

quit;
/* 21. Firth intercept correction (FLIC) */

data work.flic_input;
    set work.firth_fitted;

    FirthLogit = log(PredRisk / (1-PredRisk));
run;

ods output
    ParameterEstimates = work.flic_correction
    ConvergenceStatus = work.flic_convergence;

proc logistic data=work.flic_input;

    model HFS2PLUS(event='1') =
        / offset=FirthLogit;

    output out=work.flic_fitted
           p=FLICRisk;

run;

ods output close;

proc print data=work.flic_correction noobs;
run;
/* 22. FLIC counterfactual predictions */

data work.flic_predicted;

    if _n_ = 1 then
        set work.flic_correction(
            keep=Estimate
            rename=(Estimate=Correction)
        );

    set work.firth_predicted;

    FirthLogit = log(P_1 / (1-P_1));

    FLICRisk = 1 /
        (1 + exp(-(FirthLogit + Correction)));

run;


/* 23. FLIC marginal standardization */

proc sql;

    create table work.flic_risks as
    select TRT01PN,
           count(*) as N,
           sum(missing(FLICRisk)) as Missing,
           mean(FLICRisk) as Risk format=10.6
    from work.flic_predicted
    group by TRT01PN;

    create table work.flic_effects as
    select a.Risk as Risk_Placebo,
           b.Risk as Risk_Methyl,
           b.Risk - a.Risk as Adjusted_RD,
           b.Risk / a.Risk as Adjusted_RR
    from work.flic_risks as a,
         work.flic_risks as b
    where a.TRT01PN = 0
      and b.TRT01PN = 1;

quit;

proc print data=work.flic_risks noobs;
run;

proc print data=work.flic_effects noobs;
    format _numeric_ 10.6;
run;


/* 24. Validate FLIC probability calibration */

proc sql;

    select count(*) as N,
           count(FLICRisk) as N_Predicted,
           mean(HFS2PLUS) as Observed_Risk,
           mean(FLICRisk) as Fitted_Risk,
           calculated Fitted_Risk -
           calculated Observed_Risk as Difference
    from work.flic_fitted;

quit;
/* 25. Prepare participant-level variance input */

proc sql;

    create table work.variance_input as
    select a.USUBJID,
           a.TRT01PN,
           a.HRSTATN,
           a.SITEID,
           a.HFS2PLUS,
           b.PredRisk as P0,
           c.PredRisk as P1

    from work.primary as a

    left join work.predicted as b
        on a.USUBJID = b.USUBJID
        and b.TRT01PN = 0

    left join work.predicted as c
        on a.USUBJID = c.USUBJID
        and c.TRT01PN = 1;

quit;


/* QC: One complete prediction pair per participant */

proc sql;

    select count(*) as N_Rows,
           count(distinct USUBJID) as N_Subjects,
           sum(missing(P0) or missing(P1))
               as Missing_Predictions
    from work.variance_input;

quit;


/* 26. Calculate participant-level influence functions */

data work.influence;

    if _n_=1 then set work.adjusted_effects;

    set work.variance_input;

    /* Randomization probability = 0.5 */

    IF0 = P0 - Risk_Placebo
          + 2*(1-TRT01PN)*(HFS2PLUS-P0);

    IF1 = P1 - Risk_Methyl
          + 2*TRT01PN*(HFS2PLUS-P1);

    /* Risk difference */

    IF_RD = IF1 - IF0;

    /* Delta method for log risk ratio */

    IF_LogRR = IF1/Risk_Methyl
               - IF0/Risk_Placebo;

    /* Components for stratification correction */

    Z_RD = (TRT01PN-0.5)*IF_RD;
    Z_LogRR = (TRT01PN-0.5)*IF_LogRR;

run;


/* QC: Influence functions should average near zero */

proc means data=work.influence
    n nmiss mean std min max maxdec=8;

    var IF0 IF1 IF_RD IF_LogRR;

run;
/* 27. Estimate robust variance components */

proc sql;

    create table work.robust_variance as

    select count(*) as N,
           mean(IF_RD**2) as V_RD,
           mean(IF_LogRR**2) as V_LogRR

    from work.influence;

quit;


/* 28. Robust 95% confidence intervals */

data work.robust_ci;

    set work.robust_variance;

    if _n_=1 then set work.adjusted_effects;

    Z = quantile('NORMAL', 0.975);

    /* Risk difference */

    SE_RD = sqrt(V_RD/N);

    RD_LCL = Adjusted_RD - Z*SE_RD;
    RD_UCL = Adjusted_RD + Z*SE_RD;

    /* Risk ratio on the log scale */

    SE_LogRR = sqrt(V_LogRR/N);

    RR_LCL = exp(log(Adjusted_RR)-Z*SE_LogRR);
    RR_UCL = exp(log(Adjusted_RR)+Z*SE_LogRR);

    keep N Adjusted_RD SE_RD RD_LCL RD_UCL
           Adjusted_RR SE_LogRR RR_LCL RR_UCL;

run;

proc print data=work.robust_ci noobs;
    format _numeric_ 12.6;
run;
/* 29. Estimate stratification correction */

proc sql;

    create table work.stratum_variance as

    select SITEID,
           HRSTATN,
           count(*) as N_Stratum,
           mean(Z_RD) as Mean_Z_RD,
           mean(Z_LogRR) as Mean_Z_LogRR

    from work.influence

    group by SITEID, HRSTATN;


    create table work.strat_correction as

    select
        4*sum(N_Stratum*Mean_Z_RD**2)
          /sum(N_Stratum) as Correction_RD,

        4*sum(N_Stratum*Mean_Z_LogRR**2)
          /sum(N_Stratum) as Correction_LogRR

    from work.stratum_variance;

quit;


/* 30. Stratification-corrected confidence intervals */

data work.stratified_ci;

    set work.robust_variance;

    if _n_=1 then set work.strat_correction;
    if _n_=1 then set work.adjusted_effects;

    Z = quantile('NORMAL', 0.975);

    V_RD_Corrected = V_RD - Correction_RD;
    V_LogRR_Corrected = V_LogRR - Correction_LogRR;

    /* Check that variance estimates are positive */

    if V_RD_Corrected > 0 and V_LogRR_Corrected > 0
    then do;

        SE_RD = sqrt(V_RD_Corrected/N);

        RD_LCL = Adjusted_RD - Z*SE_RD;
        RD_UCL = Adjusted_RD + Z*SE_RD;

        SE_LogRR = sqrt(V_LogRR_Corrected/N);

        RR_LCL = exp(log(Adjusted_RR)-Z*SE_LogRR);
        RR_UCL = exp(log(Adjusted_RR)+Z*SE_LogRR);

    end;

    else put "ERROR: Nonpositive corrected variance.";

    keep N Adjusted_RD SE_RD RD_LCL RD_UCL
           Adjusted_RR SE_LogRR RR_LCL RR_UCL;

run;

proc print data=work.stratified_ci noobs;
    format _numeric_ 12.6;
run;
/* 31. Calculate unadjusted event counts and risks */

proc sql;

    create table work.crude_risks as
    select TRT01PN,
           count(HFS2PLUS) as N,
           sum(HFS2PLUS=1) as Events,
           mean(HFS2PLUS) as Risk
    from work.primary
    group by TRT01PN;

    create table work.crude_input as
    select a.N as N0,
           b.N as N1,
           a.Events as E0,
           b.Events as E1,
           a.Risk as P0,
           b.Risk as P1
    from work.crude_risks as a,
         work.crude_risks as b
    where a.TRT01PN=0
      and b.TRT01PN=1;

quit;


/* 32. Calculate unadjusted effects and 95% CIs */

data work.crude_ci;
    set work.crude_input;

    Z = quantile('NORMAL', 0.975);

    /* Risk difference: Wald interval */

    RD = P1-P0;

    SE_RD = sqrt(P0*(1-P0)/N0
                + P1*(1-P1)/N1);

    RD_LCL = RD-Z*SE_RD;
    RD_UCL = RD+Z*SE_RD;

    /* Risk ratio: Katz log-scale interval */

    RR = P1/P0;

    SE_LogRR = sqrt(1/E1-1/N1
                   + 1/E0-1/N0);

    RR_LCL = exp(log(RR)-Z*SE_LogRR);
    RR_UCL = exp(log(RR)+Z*SE_LogRR);

run;

proc print data=work.crude_ci noobs;
    format _numeric_ 12.6;
run;
/* 33. Stratified CMH test */

proc freq data=work.primary;

    tables HRSTATN * SITEID *
           TRT01PN * HFS2PLUS / cmh;

run;
/* 34. Reproduce one-sided, continuity-corrected CMH */

proc sql;
    create table work.cmh_strata as
    select HRSTATN,
           SITEID,
           count(*) as N,
           sum(TRT01PN=0) as N0,
           sum(TRT01PN=1) as N1,
           sum(HFS2PLUS=1) as Events,
           sum(TRT01PN=1 and HFS2PLUS=1) as Observed
    from work.primary
    group by HRSTATN, SITEID;
quit;

data work.cmh_components;
    set work.cmh_strata;

    Expected = N1*Events/N;
    U = Observed-Expected;

    V = 0;

    if N > 1 then
        V = N0*N1*Events*(N-Events)
            /(N**2*(N-1));
run;

proc sql;
    create table work.cmh_final as
    select sum(U) as U,
           sum(V) as V
    from work.cmh_components;
quit;

data work.cmh_final;
    set work.cmh_final;

    if V > 0 then do;
        ChiSq = U**2/V;

        Z_Corrected = sign(U) *
            max(abs(U)-0.5, 0)/sqrt(V);

        P_OneSided = probnorm(Z_Corrected);
    end;
run;

proc print data=work.cmh_final noobs;
    format _numeric_ 12.6;
run;
/* 35. Summarize missing primary endpoints */

proc sql;
    create table work.primary_missing as
    select sum(TRT01PN=0 and missing(HFS2PLUS)) as M0,
           sum(TRT01PN=1 and missing(HFS2PLUS)) as M1
    from work.primary;
quit;


/* 36. Assemble primary efficacy reporting dataset */

data work.primary_final;

    set work.crude_ci;
    set work.adjusted_effects(keep=Risk_Placebo Risk_Methyl);

    set work.robust_ci(
        keep=Adjusted_RD Adjusted_RR
             RD_LCL RD_UCL RR_LCL RR_UCL
        rename=(RD_LCL=Adj_RD_LCL
                RD_UCL=Adj_RD_UCL
                RR_LCL=Adj_RR_LCL
                RR_UCL=Adj_RR_UCL)
    );

    set work.cmh_final(keep=P_OneSided);
    set work.primary_missing;

    length section $40 item $60
           arm0 arm1 $24 effect $60;

    /* Observed outcomes */

    section = 'Observed outcomes';

    rownum = 1;
    item = 'Grade 2 or higher HFS, n (%)';

    arm0 = catx(' ', put(E0, 8.),
           cats('(', put(100*P0, 5.1), ')'));

    arm1 = catx(' ', put(E1, 8.),
           cats('(', put(100*P1, 5.1), ')'));

    output;

    rownum = 2;
    item = 'Missing endpoint, n (%)';

    arm0 = catx(' ', put(M0, 8.),
           cats('(', put(100*M0/(N0+M0), 5.1), ')'));

    arm1 = catx(' ', put(M1, 8.),
           cats('(', put(100*M1/(N1+M1), 5.1), ')'));

    output;

    /* Adjusted analysis */

    section = 'Adjusted analysis';

    rownum = 3;
    item = 'Standardized risk (%)';

    arm0 = strip(put(100*Risk_Placebo, 6.2));
    arm1 = strip(put(100*Risk_Methyl, 6.2));

    output;

    call missing(arm0, arm1);

    rownum = 4;
    item = 'Risk difference (pp), primary';

    effect = catx(' ',
        put(100*Adjusted_RD, 7.2),
        cats('(', catx(', ',
            put(100*Adj_RD_LCL, 7.2),
            put(100*Adj_RD_UCL, 7.2)), ')'));

    output;

    rownum = 5;
    item = 'Risk ratio';

    effect = catx(' ',
        put(Adjusted_RR, 6.3),
        cats('(', catx(', ',
            put(Adj_RR_LCL, 6.3),
            put(Adj_RR_UCL, 6.3)), ')'));

    output;

    /* Unadjusted analysis */

    section = 'Unadjusted analysis';

    rownum = 6;
    item = 'Risk difference (pp)';

    effect = catx(' ',
        put(100*RD, 7.2),
        cats('(', catx(', ',
            put(100*RD_LCL, 7.2),
            put(100*RD_UCL, 7.2)), ')'));

    output;

    rownum = 7;
    item = 'Risk ratio';

    effect = catx(' ',
        put(RR, 6.3),
        cats('(', catx(', ',
            put(RR_LCL, 6.3),
            put(RR_UCL, 6.3)), ')'));

    output;

    /* Original inferential analysis */

    section = 'Reproduction of original analysis';

    rownum = 8;
    item = 'Stratified CMH p-value';

    effect = strip(put(P_OneSided, 7.4));

    output;

    keep section rownum item arm0 arm1 effect;

run;

proc print data=work.primary_final noobs;
run;
/* 37. Validate reporting structure */

proc sql;

    select count(*) as N_Rows,
           count(distinct rownum) as Unique_Rows,

           sum(rownum <= 3 and
               (missing(arm0) or missing(arm1)))
               as Missing_Risks,

           sum(rownum >= 4 and missing(effect))
               as Missing_Effects

    from work.primary_final;

quit;
/* 38. Generate T14.2.1 */

%glorious_open(
    outname=T14.2.1_Primary_Efficacy,
    tableid=Table 14.2.1,
    title=Occurrence of grade 2 or higher HFS,
    subtitle=ITT population,
    population=,
    foot1=Treatment effects compare methylcobalamin with placebo.,
    foot2=Effect estimates are presented with two-sided 95% CIs.,
    foot3=Adjusted estimates account for HR status and study centre.
);

footnote4 j=l
    "Adjusted CIs use robust analytical variance estimation (SAP deviation).";

footnote5 j=l
    "Unadjusted CIs use Wald (RD) and Katz (RR) methods.";

footnote6 j=l
    "CMH test is one-sided and continuity-corrected.";

proc report data=work.primary_final nowd
    split='|'
    style(report)=[cellpadding=2 cellspacing=0]
    style(column)=[fontsize=9pt]
    style(header)=[fontsize=9pt];

    column section rownum item arm0 arm1 effect;

    define section / order order=data noprint;

    define rownum / order order=internal noprint;

    define item / display "Endpoint / Statistic"
        style(column)=[cellwidth=1.85in just=l]
        style(header)=[just=l];

    define arm0 / display "Placebo|(N=117)"
        style(column)=[cellwidth=0.95in just=c];

    define arm1 / display "Methylcobalamin|(N=117)"
        style(column)=[cellwidth=1.20in just=c];

    define effect / display "Treatment effect|(95% CI)"
        style(column)=[cellwidth=1.60in just=c];

    /* Plum-tinted section headings */

    compute before section /
        style=[
            background=cxEDE3EA
            foreground=cx49263F
            fontweight=bold
            fontsize=9pt
            just=l
        ];

        line section $40.;

    endcomp;

    /* Emphasize primary treatment effect */

    compute effect;
        if rownum=4 then
            call define(_col_, 'style',
                'style=[fontweight=bold]');
    endcomp;

run;

%glorious_close();