/* GLORIOUS: Project environment setup */

%let root = %sysget(HOME)/GLORIOUS;

libname adam "&root./adam";
libname sdtm "&root./sdtm";
options validvarname=v7;

/* Verify configuration */
%put &=root;
libname adam list;
libname sdtm list;