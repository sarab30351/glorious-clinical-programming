/*==============================================================*
 | File: 02_disposition.sas
 | Purpose: T14.1.1 - Participant disposition
 | Study: GLORIOUS
 | Input: ADSL, ADHFS
 | Output: PDF, RTF, PNG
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


/* 2. Validate analysis population counts */

proc sql;
    create table work.disposition as
    select TRT01PN,
           count(*) as Randomized,
           sum(ITTFL = 'Y') as ITT,
           sum(PPFL = 'Y') as PP,
           sum(PPFL = 'N') as Excluded_PP,
           count(COMPLPCT) as Compliance_N,
           sum(not missing(COMPLPCT)
               and COMPLPCT < 80) as Low_Compliance
    from adam.adsl
    group by TRT01PN;
quit;

proc print data=work.disposition noobs;
run;


/* 3. Validate treatment modification counts */

proc sql;
    select PARAMCD,
           TRT01PN,
           count(*) as N,
           sum(not missing(AVAL)
               and AVAL > 0) as Modified
    from adam.adhfs
    where PARAMCD in ('HFSMOD', 'NHFSMOD')
    group by PARAMCD, TRT01PN;
quit;


/* 4. Create overall reporting group */

data work.disp_input;
    set adam.adsl;

    grp = TRT01PN;
    output;

    grp = 2;
    output;
run;

data work.mod_input;
    set adam.adhfs;
    where PARAMCD in ('HFSMOD', 'NHFSMOD');

    grp = TRT01PN;
    output;

    grp = 2;
    output;
run;


/* 5. Calculate summary statistics */

proc sql;

    create table work.pop_summary as
    select grp,
           count(*) as Randomized,
           sum(ITTFL='Y') as ITT,
           sum(PPFL='Y') as PP,
           sum(PPFL='N') as Excluded_PP,
           count(COMPLPCT) as Compliance_N,
           sum(not missing(COMPLPCT)
               and COMPLPCT < 80) as Low_Compliance,
           mean(COMPLPCT) as Mean_Comp,
           std(COMPLPCT) as SD_Comp
    from work.disp_input
    group by grp;

    create table work.mod_summary as
    select grp,
           sum(PARAMCD='HFSMOD' and AVAL > 0) as HFS,
           sum(PARAMCD='NHFSMOD' and AVAL > 0) as NonHFS
    from work.mod_input
    group by grp;

    create table work.disp_summary as
    select a.*, b.HFS, b.NonHFS
    from work.pop_summary as a
    left join work.mod_summary as b
        on a.grp = b.grp;

quit;

proc print data=work.disp_summary noobs;
run;


/* 6. Construct reporting rows */

data work.disp_long;
    set work.disp_summary;

    length item $50 cell $32 section $30;

    array counts[8] Randomized ITT PP Excluded_PP
                    Compliance_N Low_Compliance HFS NonHFS;

    array labels[8] $50 _temporary_
        ('Randomized',
         'ITT population',
         'Reconstructed PP',
         'Excluded from PP',
         'Compliance recorded',
         'Compliance below 80%',
         'HFS-related modification',
         'Non-HFS-related modification');

    do i = 1 to 8;

        item = labels[i];

        if i <= 4 then do;
            section = 'Analysis populations';
            rownum = i;
        end;

        else if i <= 6 then do;
            section = 'Treatment compliance';
            rownum = i;
        end;

        else do;
            section = 'Treatment modification';
            rownum = i + 1;
        end;

        cell = catx(' ',
                    put(counts[i], 8.),
                    cats('(',
                         put(100*counts[i]/Randomized, 5.1),
                         ')'));

        output;
    end;

    /* Mean compliance within the compliance section */

    section = 'Treatment compliance';
    rownum = 7;
    item = 'Mean compliance (SD), %';

    cell = catx(' ',
                put(Mean_Comp, 6.2),
                cats('(', put(SD_Comp, 6.2), ')'));

    output;

    keep section rownum item grp cell;
run;


/* 7. Reshape into final reporting structure */

proc sort data=work.disp_long;
    by rownum section item;
run;

proc transpose data=work.disp_long
               out=work.disp_final(drop=_NAME_)
               prefix=arm;

    by rownum section item;
    id grp;
    var cell;

run;


/* 8. Reporting dataset QC */

proc sql;
    select count(*) as N_Rows,
           sum(missing(arm0)) as Missing_Placebo,
           sum(missing(arm1)) as Missing_Methyl,
           sum(missing(arm2)) as Missing_Total
    from work.disp_final;
quit;


/* 9. Open final reporting destinations */

%glorious_open(
    outname=T14.1.1_Disposition,
    tableid=Table 14.1.1,
    title=Participant disposition,
    subtitle=By randomized treatment,
    population=,
    foot1=Values are n (%) unless otherwise specified.,
    foot2=Percentages use randomized group denominators.,
    foot3=PP population is reconstructed from available data.
);

footnote4 j=l
    "Protocol-defined safety population cannot be verified.";


/* 10. Generate final styled table */

proc report data=work.disp_final nowd
    split='|'
    style(report)=[outputwidth=95%];

    column section rownum item arm0 arm1 arm2;

    define section / order order=data noprint;

    define rownum / order order=internal noprint;

    define item / display "Participant status"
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

    /* Plum-tinted section headings */

    compute before section /
        style=[
            background=cxEDE3EA
            foreground=cx49263F
            fontweight=bold
            fontstyle=roman
            just=l
        ];

        line section $30.;

    endcomp;

run;


/* 11. Close reporting destinations */

%glorious_close();