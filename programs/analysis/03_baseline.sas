/*==============================================================*
 | File: 03_baseline.sas
 | Purpose: T14.1.2 - Demographic and baseline characteristics
 | Study: GLORIOUS
 | Input: ADSL
 | Population: ITT
 | Output: PDF, RTF, PNG
 | Style: GLORIOUS v1.0
 *==============================================================*/

/* Reset previous reporting destinations */

ods pdf close;
ods rtf close;
ods printer close;

options nodate nonumber;

title;
footnote;


/* 1. Project setup and reporting template */

%include "%sysget(HOME)/GLORIOUS/programs/00_setup.sas";

%include "&root./macros/glorious_style.sas";
%include "&root./macros/glorious_report.sas";


/* 2. Validate continuous baseline statistics */

proc means data=adam.adsl
    n mean std median q1 q3 min max maxdec=2;

    where ITTFL = 'Y';
    class TRT01PN;
    var AGE CAPDOSE;

run;


/* 3. Validate categorical baseline statistics */

proc freq data=adam.adsl;

    where ITTFL = 'Y';

    tables TRT01PN * (
        AGEGR1
        MENOSTAT
        TNMSTAGE
        HRSTAT
        CHEMOGRP
        SITEID
        CAPGR1
    ) / nocol nopercent;

run;


/* 4. Prepare ITT population and overall reporting group */

data work.base_input;
    set adam.adsl;
    where ITTFL = 'Y';

    grp = TRT01PN;
    output;

    grp = 2;
    output;

run;


/* 5. Summarize continuous baseline variables */

%macro continuous(var, section, label);

    proc means data=work.base_input nway noprint;

        class grp;
        var &var.;

        output out=work.stats(drop=_TYPE_ _FREQ_)
            n=n mean=mean std=sd median=median
            q1=q1 q3=q3 min=min max=max;

    run;

    data work.sum_&var.;
        set work.stats;

        length characteristic $50 item $40 cell $40;

        section = &section.;
        characteristic = "&label.";

        /* Nonmissing observations */

        rownum = 1;
        item = 'n';
        cell = strip(put(n, 8.));
        output;

        /* Mean and standard deviation */

        rownum = 2;
        item = 'Mean (SD)';

        cell = catx(' ',
                    put(mean, 8.2),
                    cats('(', put(sd, 8.2), ')'));

        output;

        /* Median and quartiles */

        rownum = 3;
        item = 'Median (Q1, Q3)';

        cell = catx(' ',
                    put(median, 8.1),
                    cats('(',
                         catx(', ', put(q1, 8.1),
                              put(q3, 8.1)),
                         ')'));

        output;

        /* Minimum and maximum */

        rownum = 4;
        item = 'Min, Max';

        cell = catx(', ',
                    put(min, 8.1),
                    put(max, 8.1));

        output;

        keep section characteristic rownum item grp cell;

    run;

%mend continuous;


%continuous(AGE, 1, Age (years));
%continuous(CAPDOSE, 8, Capecitabine dose (mg/day));


/* 6. Reshape categorical characteristics */

data work.cat_input;
    set work.base_input;

    length characteristic $50 item $40;

    array vars[7] $ AGEGR1 MENOSTAT TNMSTAGE
                    HRSTAT CHEMOGRP SITEID CAPGR1;

    array labels[7] $50 _temporary_
        ('Age group',
         'Menopausal status',
         'TNM stage',
         'Hormone receptor status',
         'Previous chemotherapy',
         'Study centre',
         'Capecitabine dose category (mg/day)');

    do i = 1 to 7;

        section = i + 1;

        if i = 7 then section = 9;

        characteristic = labels[i];
        item = vars[i];

        output;

    end;

    keep grp section characteristic item;

run;


proc sort data=work.cat_input;
    by grp section characteristic;
run;


/* 7. Calculate categorical frequencies and percentages */

proc freq data=work.cat_input noprint;

    where not missing(item);

    by grp section characteristic;

    tables item / out=work.cat_freq;

run;


data work.cat_summary;
    set work.cat_freq;

    length cell $40;

    rownum = 1;

    cell = catx(' ',
                put(count, 8.),
                cats('(', put(percent, 5.1), ')'));

    keep section characteristic rownum item grp cell;

run;


/* 8. Assemble continuous and categorical statistics */

data work.baseline_long;

    set work.sum_AGE
        work.cat_summary
        work.sum_CAPDOSE;

run;


proc sort data=work.baseline_long;
    by section characteristic rownum item;
run;


proc transpose data=work.baseline_long
    out=work.baseline_final(drop=_NAME_)
    prefix=arm;

    by section characteristic rownum item;
    id grp;
    var cell;

run;


/* Inspect the reporting dataset */

proc print data=work.baseline_final noobs;
run;


/* 9. Reporting dataset QC */

proc sql;

    select count(*) as N_Rows,
           count(distinct section) as N_Sections,
           sum(missing(arm0)) as Missing_Placebo,
           sum(missing(arm1)) as Missing_Methyl,
           sum(missing(arm2)) as Missing_Total

    from work.baseline_final;

quit;


/* 10. Open final reporting destinations */

/* Preserve previous orientation */

%let previous_orientation =
    %sysfunc(getoption(orientation, keyword));

options orientation=portrait;


%glorious_open(
    outname=T14.1.2_Baseline,
    tableid=Table 14.1.2,
    title=Demographic and baseline characteristics,
    subtitle=ITT population,
    population=,
    foot1=Categorical variables are presented as n (%).,
    foot2=Percentages use nonmissing denominators.,
    foot3=No baseline hypothesis tests were performed.
);


/* 11. Generate final styled table */

proc report data=work.baseline_final nowd

    split='|'

    style(report)=[
        outputwidth=95%
        cellpadding=1pt
    ]

    style(column)=[
        fontsize=9pt
    ]

    style(header)=[
        fontsize=9pt
    ];

    column section characteristic rownum item
           arm0 arm1 arm2;


    define section / order order=internal noprint;

    define characteristic / order order=data noprint;

    define rownum / order order=internal noprint;


    define item / display "Characteristic / Statistic"
        style(column)=[just=l]
        style(header)=[just=l];


    define arm0 / display "Placebo|(N=117)"
        style(column)=[just=c]
        style(header)=[just=c];


    define arm1 / display "Methylcobalamin|(N=117)"
        style(column)=[just=c]
        style(header)=[just=c];


    define arm2 / display "Total|(N=234)"
        style(column)=[just=c]
        style(header)=[just=c];


    /* Plum-tinted characteristic headings */

    compute before characteristic /

        style=[
            background=cxEDE3EA
            foreground=cx49263F
            fontweight=bold
            fontstyle=roman
            fontsize=9pt
            just=l
        ];

        line characteristic $50.;

    endcomp;

run;


/* 12. Close reporting destinations */

%glorious_close();


/* Restore previous orientation */

options &previous_orientation.;