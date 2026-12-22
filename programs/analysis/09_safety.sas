/* 0. Initialization */

%let data=/home/u64578214/GLORIOUS/data;

proc import datafile="&data./fa.csv"
    out=work.fa
    dbms=csv replace;
    guessingrows=max;
run;

proc import datafile="&data./adsl.csv"
    out=work.adsl
    dbms=csv replace;
    guessingrows=max;
run;

/* 1. Prepare safety data */

proc sql;
    create table work.safety_base as
    select
        f.USUBJID,
        a.TRT01PN,
        a.TRT01P,
        f.FASEQ,
        f.FAOBJ as toxicity,
        input(strip(f.FASTRESN), best32.) as grade
    from work.fa as f
    left join work.adsl as a
        on f.USUBJID = a.USUBJID
    where f.FACAT = "TOXICITY ASSESSMENT"
      and f.FASCAT = "RELEASED SUMMARY"
      and f.FATESTCD = "TOXGR"
      and f.FAOBJ ne "HAND-FOOT SYNDROME";
quit;

/* 2.1. Structure and completeness */

proc sql;
    select TRT01PN,
           count(*) as records,
           count(distinct USUBJID) as participants,
           count(distinct toxicity) as categories,
           sum(missing(grade)) as missing_grades,
           min(grade) as min_grade,
           max(grade) as max_grade
    from work.safety_base
    group by TRT01PN;
quit;

/* 2.2. Duplicate check */

proc sql;
    select USUBJID, toxicity, count(*) as n
    from work.safety_base
    group by USUBJID, toxicity
    having count(*) > 1;
quit;

/* 2.3. Toxicity grade distribution */

proc freq data=work.safety_base;
    tables TRT01PN*grade / missing;
run;

/* 3. Toxicity category summaries */

proc sql;
    create table work.safety_summary as
    select toxicity,
           TRT01PN,
           count(grade) as n,
           sum(grade > 0) as n_any,
           sum(grade = 0) as n_g0,
           sum(grade = 1) as n_g1,
           sum(grade = 2) as n_g2,
           sum(grade = 3) as n_g3,
           sum(grade = 4) as n_g4,
           sum(grade >= 3) as n_ge3,
           100 * calculated n_any /
                 calculated n as pct_any format=6.2,
           100 * calculated n_ge3 /
                 calculated n as pct_ge3 format=6.2
    from work.safety_base
    group by toxicity, TRT01PN;
quit;

proc print data=work.safety_summary noobs;
run;
/* 4.1. Prepare display dataset */

proc sql;
    create table work.safety_final as
    select a.toxicity,

        catx(' ', put(a.n_any,3.),
            cats('(',put(a.pct_any,6.2),')'))
            as any0 length=16,

        catx(' ', put(a.n_ge3,3.),
            cats('(',put(a.pct_ge3,6.2),')'))
            as ge30 length=16,

        catx(' ', put(b.n_any,3.),
            cats('(',put(b.pct_any,6.2),')'))
            as any1 length=16,

        catx(' ', put(b.n_ge3,3.),
            cats('(',put(b.pct_ge3,6.2),')'))
            as ge31 length=16

    from work.safety_summary as a
    inner join work.safety_summary as b
        on a.toxicity = b.toxicity
    where a.TRT01PN = 0
      and b.TRT01PN = 1
    order by a.toxicity;
quit;

proc print data=work.safety_final noobs;
run;
/* 4.2. Generate Table 14.3.1 */

%glorious_open(
    outname=T14.3.1_Safety_Category,
    tableid=Table 14.3.1,
    title=Recorded non-HFS toxicities by category,
    subtitle=By randomized treatment,
    population=Participants with available safety data,
    foot1=Values are participant counts and percentages.,
    foot2=Severity is based on maximum recorded CTCAE grades.,
    foot3=Treatment-emergent timing cannot be established.
);

proc report data=work.safety_final nowd
    style(report)=[cellpadding=2 cellspacing=0]
    style(column)=[fontsize=9pt]
    style(header)=[fontsize=9pt];

    column toxicity
        ("Placebo (N=117)" any0 ge30)
        ("Methylcobalamin (N=117)" any1 ge31);

    define toxicity / display "Toxicity category"
        style(column)=[cellwidth=2.2in just=l]
        style(header)=[just=l];

    define any0 / display "Any grade"
        style(column)=[cellwidth=0.9in just=c];

    define ge30 / display "Grade >=3"
        style(column)=[cellwidth=0.9in just=c];

    define any1 / display "Any grade"
        style(column)=[cellwidth=0.9in just=c];

    define ge31 / display "Grade >=3"
        style(column)=[cellwidth=0.9in just=c];

run;

%glorious_close();
/* 5.1. Overall maximum grade per participant */

proc sql;
    create table work.safety_max as
    select USUBJID,
           TRT01PN,
           max(grade) as maxgrade
    from work.safety_base
    group by USUBJID, TRT01PN;
quit;

proc freq data=work.safety_max;
    tables TRT01PN*maxgrade / missing;
run;
/* 5.2. Overall severity summary */

proc sql;
    create table work.safety_overall as
    select TRT01PN,
           count(maxgrade) as n,
           sum(maxgrade = 0) as n_g0,
           sum(maxgrade = 1) as n_g1,
           sum(maxgrade = 2) as n_g2,
           sum(maxgrade = 3) as n_g3,
           sum(maxgrade = 4) as n_g4
    from work.safety_max
    group by TRT01PN;
quit;

/* Combine overall and category-specific summaries */

data work.severity_final;
    set work.safety_summary
        work.safety_overall(in=overall);

    roword=1;

    if overall then do;
        toxicity="OVERALL MAXIMUM";
        roword=0;
    end;

    array counts[5] n_g0-n_g4;
    array cells[5] $16 g0-g4;

    do i=1 to 5;
        cells[i]=catx(' ',put(counts[i],3.),
            cats('(',put(100*counts[i]/n,6.2),')'));
    end;

    keep TRT01PN roword toxicity g0-g4;
run;

proc sort data=work.severity_final;
    by TRT01PN roword toxicity;
run;
/* 5.3. Final severity table */

proc format;
    value safarm
        0="Placebo (N=117)"
        1="Methylcobalamin (N=117)";
run;

%glorious_open(
    outname=T14.3.2_Safety_Severity,
    tableid=Table 14.3.2,
    title=Maximum recorded non-HFS toxicity severity,
    subtitle=By randomized treatment,
    population=Participants with available safety data,
    foot1=Values are participant counts and percentages.,
    foot2=Overall maximum is the highest grade across the 15 recorded non-HFS categories.,
    foot3=Treatment-emergent timing cannot be established.
);

proc report data=work.severity_final nowd
    style(report)=[cellpadding=2 cellspacing=0]
    style(column)=[fontsize=8pt]
    style(header)=[fontsize=8pt];

    column TRT01PN roword toxicity g0 g1 g2 g3 g4;

    define TRT01PN / order order=internal noprint;
    define roword / order order=internal noprint;

    define toxicity / display "Toxicity category"
        style(column)=[cellwidth=2.2in just=l]
        style(header)=[just=l];

    define g0 / display "Grade 0"
        style(column)=[cellwidth=0.72in just=c];

    define g1 / display "Grade 1"
        style(column)=[cellwidth=0.72in just=c];

    define g2 / display "Grade 2"
        style(column)=[cellwidth=0.72in just=c];

    define g3 / display "Grade 3"
        style(column)=[cellwidth=0.72in just=c];

    define g4 / display "Grade 4"
        style(column)=[cellwidth=0.72in just=c];

    compute before TRT01PN /
        style=[
            background=cxEDE3EA
            foreground=cx49263F
            fontweight=bold
            just=l
        ];
        line TRT01PN safarm.;
    endcomp;

    break after TRT01PN / page;

run;

%glorious_close();
/* 5.4. Export separate PNGs by treatment arm */

%let pngdir=/home/u64578214/GLORIOUS;

%macro severity_png(arm=, suffix=);

    ods printer printer=png300
        file="&pngdir./T14.3.2_Safety_Severity_&suffix..png"
        style=journal;

    title1 color=cx49263F bold "Table 14.3.2";
    title2 color=cx49263F bold
        "Maximum recorded non-HFS toxicity severity";
    title3 "By randomized treatment";
    title4 "Participants with available safety data";

    footnote1 j=l
        "Values are participant counts and percentages.";
    footnote2 j=l
        "Overall maximum is the highest grade across the 15 recorded non-HFS categories.";
    footnote3 j=l
        "Treatment-emergent timing cannot be established.";

    proc report data=work.severity_final nowd
        style(report)=[cellpadding=2 cellspacing=0]
        style(column)=[fontsize=8pt]
        style(header)=[
            fontsize=8pt
            background=cx542C45
            foreground=white
        ];

        where TRT01PN=&arm.;

        column TRT01PN roword toxicity g0 g1 g2 g3 g4;

        define TRT01PN / order noprint;
        define roword / order noprint;

        define toxicity / display "Toxicity category"
            style(column)=[cellwidth=2.2in just=l];

        define g0 / display "Grade 0"
            style(column)=[cellwidth=0.72in just=c];

        define g1 / display "Grade 1"
            style(column)=[cellwidth=0.72in just=c];

        define g2 / display "Grade 2"
            style(column)=[cellwidth=0.72in just=c];

        define g3 / display "Grade 3"
            style(column)=[cellwidth=0.72in just=c];

        define g4 / display "Grade 4"
            style(column)=[cellwidth=0.72in just=c];

        compute before TRT01PN /
            style=[
                background=cxEDE3EA
                foreground=cx49263F
                fontweight=bold
                just=l
            ];
            line TRT01PN safarm.;
        endcomp;

    run;

    ods printer close;

    title;
    footnote;

%mend;

%severity_png(arm=0, suffix=Placebo);
%severity_png(arm=1, suffix=Methylcobalamin);
/* 5.5. Verify PNG exports */

%let pngdir=/home/u64578214/GLORIOUS;

%put NOTE: Severity dataset exists =
    %sysfunc(exist(work.severity_final));

%put NOTE: Placebo PNG exists =
    %sysfunc(fileexist(&pngdir./T14.3.2_Safety_Severity_Placebo.png));

%put NOTE: Methylcobalamin PNG exists =
    %sysfunc(fileexist(&pngdir./T14.3.2_Safety_Severity_Methylcobalamin.png));