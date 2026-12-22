/*==============================================================*
 | File: 06_secondary_hfs.sas
 | Purpose: T14.2.3 - Secondary HFS endpoints
 | Input: ADHFS
 | SAP: Sections 13-14
 *==============================================================*/

%include "%sysget(HOME)/GLORIOUS/programs/00_setup.sas";
%include "&root./macros/glorious_style.sas";
%include "&root./macros/glorious_report.sas";


/* 1. Prepare secondary endpoint records */

data work.hfs_secondary;
    set adam.adhfs;

    where ITTFL='Y' and
        (PARAMCD in ('HFSFINAL','HFSMOD',
                     'HFSONSET','HFS2PLUS')
         or substr(PARAMCD,1,6)='HFSCYC');
run;


/* 2. Validate endpoint records */

proc sql;

    select PARAMCD,
           TRT01PN,
           count(*) as N_Records,
           count(distinct USUBJID) as N_Subjects,
           sum(missing(AVAL)) as Missing,
           min(AVAL) as Min_Value,
           max(AVAL) as Max_Value

    from work.hfs_secondary
    group by PARAMCD, TRT01PN;

quit;


/* 3. Verify onset records against primary events */

proc sql;

    select a.TRT01PN,
           sum(a.AVAL=1) as Events,
           sum(not missing(b.AVAL)) as Onset_Records,

           sum((a.AVAL=1) ne
               (not missing(b.AVAL))) as Mismatches

    from work.hfs_secondary as a

    left join work.hfs_secondary as b
        on a.USUBJID=b.USUBJID
        and b.PARAMCD='HFSONSET'

    where a.PARAMCD='HFS2PLUS'

    group by a.TRT01PN;

quit;
/* 4. Final HFS grade distribution */

proc freq data=work.hfs_secondary;

    where PARAMCD='HFSFINAL';

    tables TRT01PN*AVAL /
        nocol nopercent
        out=work.hfs_grade_counts
        outpct;

run;
/* 5. HFS-related modification distribution */

proc freq data=work.hfs_secondary;

    where PARAMCD='HFSMOD';

    tables TRT01PN*AVAL /
        nocol nopercent
        out=work.hfs_mod_counts
        outpct;

run;
/* 6. Descriptive onset times among cases */

proc means data=work.hfs_secondary
    nway n median q1 q3 min max
    qntldef=5 maxdec=1;

    where PARAMCD='HFSONSET';

    class TRT01PN;
    var AVAL;

    output out=work.hfs_onset_summary(
        drop=_TYPE_ _FREQ_)
        n=N
        median=Median
        q1=Q1
        q3=Q3
        min=Minimum
        max=Maximum;

run;
/* 7. Cycle-specific descriptive source counts */

/* Assessment availability is unknown.
   Report positive recorded grades only.
   Do not interpret these counts as cycle-specific incidence. */

proc sql;

    create table work.hfs_cycle_summary as

    select CYCLE,
           TRT01PN,
           count(*) as N_Records,
           count(distinct USUBJID) as N_Subjects,

           sum(AVAL in (1,2,3)) as Any_HFS,
           sum(AVAL in (2,3)) as Grade2Plus,
           sum(AVAL=2) as Grade2,
           sum(AVAL=3) as Grade3

    from work.hfs_secondary

    where PARAMCD in (
        'HFSCYC1','HFSCYC2','HFSCYC3','HFSCYC4',
        'HFSCYC5','HFSCYC6','HFSCYC7','HFSCYC8'
    )

    group by CYCLE, TRT01PN
    order by CYCLE, TRT01PN;

quit;

proc print data=work.hfs_cycle_summary noobs;
run;


/* 8. Validate cycle-specific summaries */

proc sql;

    select count(*) as N_Rows,

           sum(N_Records ne 117 or N_Subjects ne 117)
               as Population_Failures,

           sum(Grade2Plus ne Grade2+Grade3)
               as Grade_Mismatches,

           sum(Grade2Plus > Any_HFS or Any_HFS > N_Records)
               as Invalid_Counts

    from work.hfs_cycle_summary;

quit;
/* 9. Summarize any HFS-related modification */

proc sql;

    create table work.hfs_mod_any as

    select TRT01PN,
           sum(AVAL in (25,50,100)) as Count,
           100*calculated Count/count(*) as Pct_Row

    from work.hfs_secondary

    where PARAMCD='HFSMOD'
    group by TRT01PN;

quit;


/* 10. Assemble secondary endpoint reporting rows */

data work.hfs_report_long;

    set work.hfs_grade_counts(in=g)
        work.hfs_mod_counts(in=m)
        work.hfs_mod_any(in=a)
        work.hfs_onset_summary(in=o)
        work.hfs_cycle_summary(in=c);

    length section $60 item $65 value $45;

    /* Final HFS grades */

    if g then do;

        section='Final HFS grade';
        rownum=AVAL+1;

        item=catx(' ','Grade',AVAL);

        value=catx(' ',put(Count,8.),
            cats('(',put(Pct_Row,5.1),')'));

        output;

    end;

    /* Any HFS-related modification */

    else if a then do;

        section='HFS-related capecitabine modification';
        rownum=5;
        item='Any modification';

        value=catx(' ',put(Count,8.),
            cats('(',put(Pct_Row,5.1),')'));

        output;

    end;

    /* Modification categories */

    else if m then do;

        section='HFS-related capecitabine modification';

        select(AVAL);

            when(0) do;
                rownum=6;
                item='No modification';
            end;

            when(25) do;
                rownum=7;
                item='25% dose reduction';
            end;

            when(50) do;
                rownum=8;
                item='50% dose reduction';
            end;

            when(100) do;
                rownum=9;
                item='Discontinuation';
            end;

            otherwise do;
                rownum=.;
                item='Unexpected category';
            end;

        end;

        value=catx(' ',put(Count,8.),
            cats('(',put(Pct_Row,5.1),')'));

        output;

    end;

    /* Time to grade 2+ HFS among cases */

    else if o then do;

        section='Observed onset time among grade 2+ HFS cases';

        rownum=10;
        item='Number of cases';
        value=strip(put(N,8.));
        output;

        rownum=11;
        item='Median (Q1, Q3), days';

        value=catx(' ',put(Median,6.1),
            cats('(',catx(', ',
                put(Q1,6.1),
                put(Q3,6.1)),')'));

        output;

        rownum=12;
        item='Minimum, maximum (days)';

        value=catx(', ',
            put(Minimum,8.),
            put(Maximum,8.));

        output;

    end;

    /* Cycle-specific positive source counts */

    else if c then do;

        section='Cycle-specific recorded HFS counts';

        rownum=12+CYCLE;
        item=catx(' ','Cycle',CYCLE);

        value=catx(' / ',
            Any_HFS,
            Grade2Plus,
            Grade2,
            Grade3);

        output;

    end;

    keep section rownum item TRT01PN value;

run;


/* 11. Convert treatment arms into reporting columns */

proc sort data=work.hfs_report_long;
    by rownum section item TRT01PN;
run;

proc transpose data=work.hfs_report_long
    out=work.hfs_final(drop=_NAME_)
    prefix=arm;

    by rownum section item;
    id TRT01PN;
    var value;

run;

proc print data=work.hfs_final noobs;
run;
/* 12. Validate reporting dataset */

proc sql;

    select count(*) as N_Rows,
           count(distinct rownum) as Unique_Rows,

           sum(missing(arm0) or missing(arm1))
               as Missing_Arm_Values,

           sum(missing(rownum) or
               rownum < 1 or rownum > 20)
               as Invalid_Rows

    from work.hfs_final;

quit;
/* 13. Generate T14.2.3 */

/* Save current system options */
proc optsave out=work.hfs_saved_options;
run;


/* Open standard reporting destinations */
%glorious_open(
    outname=T14.2.3_Secondary_HFS,
    tableid=Table 14.2.3,
    title=Secondary HFS endpoints,
    subtitle=ITT population,
    population=,
    foot1=Grade and modification results are n (%).,
    foot2=Percentages use randomized treatment arm denominators.,
    foot3=Onset summaries include grade 2+ HFS cases only.
);


/* Reopen PNG with a taller page */
ods printer close;

options orientation=portrait
        papersize=(9in 12in);

ods printer printer=png300
    file="&root./outputs/T14.2.3_Secondary_HFS.png"
    style=styles.glorious_plum;


/* Additional footnotes */
footnote4 j=l
    "Cycle cells: any HFS / grade 2+ / grade 2 / grade 3.";

footnote5 j=l
    "Cycle counts are not incidence rates. Assessment availability is unknown.";

footnote6 j=l
    "Recorded zeros do not establish absence of HFS.";

footnote7 j=l
    "Participants may contribute to multiple cycles.";


/* Generate table */
proc report data=work.hfs_final nowd
    split='|'
    style(report)=[cellpadding=2 cellspacing=0]
    style(column)=[fontsize=9pt]
    style(header)=[fontsize=9pt];

    column section rownum item arm0 arm1;

    define section / order order=data noprint;

    define rownum / order order=internal noprint;

    define item / display "Endpoint / Statistic"
        style(column)=[cellwidth=2.60in just=l]
        style(header)=[just=l];

    define arm0 / display "Placebo|(N=117)"
        style(column)=[cellwidth=1.50in just=c];

    define arm1 / display "Methylcobalamin|(N=117)"
        style(column)=[cellwidth=1.50in just=c];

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


/* Restore original system options */
proc optload data=work.hfs_saved_options;
run;