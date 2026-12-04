(* =====================================================================
   TEMPLATE - GVL ENTRIES SHARED BETWEEN PROGRAMS
   NOT RETAIN - a restart ends after-hours (the run timer also resets).
   Declare each flag here ONLY. A local with the same name in a program
   shadows this one and the other programs never see it change.
   With {attribute 'qualified_only'} every use is GVL.<name>.
   ===================================================================== *)
{attribute 'qualified_only'}
VAR_GLOBAL
    G_AH_Active_1 : BOOL;     // after-hours zone 1 active
    G_AH_Active_2 : BOOL;     // after-hours zone 2 active
END_VAR
