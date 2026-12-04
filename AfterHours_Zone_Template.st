(* =====================================================================
   TEMPLATE - AFTER-HOURS PUSH BUTTON ZONE (ONE PROGRAM PER ZONE)
   Source project: zone 1 = FCU-G.01..07, zone 2 = FCU-G.08..15.
   For each zone: copy this POU, change the _1 flag to _n, the switch /
   HMI / AV / status light objects, and the FCU lines.
   Each zone MUST be its own PROGRAM so the locals are not shared.
   Paste the PROGRAM/VAR part into the declaration editor and everything
   after END_VAR into the implementation editor.
   ===================================================================== *)
PROGRAM PRG_AfterHours_1
VAR
    G_AH_InitDone            : BOOL;     // NOT RETAIN - AV reseeded on every restart
    G_AH_Duration_Default    : REAL;
    G_AH_Duration_Min_Valid  : REAL;
    G_AH_Duration_Max_Valid  : REAL;
    G_AH_Duration_Min        : REAL;
    G_AH_Run_Time            : TIME;
    G_AH_Press               : R_TRIG;
    G_L1_AH_Run_Timer        : TON;
    G_AH_Time_Remaining      : TIME;
END_VAR
// G_AH_Active_1 is declared in the GVL (see GVL_Template.st).
// If the GVL has {attribute 'qualified_only'}, write GVL.G_AH_Active_1.

// ======================= IMPLEMENTATION =======================
// =========================================================
// INIT BLOCK - ALL VALUES SET HERE ONLY
// G_AH_InitDone must NOT be RETAIN/PERSISTENT, otherwise the
// AV is not reseeded on restart.
// =========================================================
IF NOT G_AH_InitDone THEN
    G_AH_Duration_Default   := 120.0;     // minutes
    G_AH_Duration_Min_Valid := 1.0;       // minutes
    G_AH_Duration_Max_Valid := 1440.0;    // minutes (24 h)
    // Reseed the BACnet AV with the coded default on every restart
    // (same "sticks until restart" behaviour as HEX_RF_01_SA_DP_SP).
    G_AH_Duration_AV.rPresentValue := G_AH_Duration_Default;
    // Prime the edge detector so a switch/HMI already TRUE at
    // power-up does not start after-hours on the first scan.
    G_AH_Press(CLK := G_AFS_01_DI.xPresentValue OR G_AFS_HMI.xPresentValue);
    G_AH_InitDone := TRUE;
END_IF

// =========================================================
// SWITCH - rising edge only (one scan pulse per press)
// A held or stuck switch cannot keep restarting the timer.
// =========================================================
G_AH_Press(CLK := G_AFS_01_DI.xPresentValue OR G_AFS_HMI.xPresentValue);

// =========================================================
// DURATION FROM BMS (minutes -> TIME), clamped to a sane range
// =========================================================
G_AH_Duration_Min := LIMIT(G_AH_Duration_Min_Valid,
                           G_AH_Duration_AV.rPresentValue,
                           G_AH_Duration_Max_Valid);
G_AH_Run_Time := REAL_TO_TIME(G_AH_Duration_Min * 60000.0);   // REAL_TO_TIME = ms

// =========================================================
// RUN TIMER
// IN is forced FALSE on the scan a press is seen, which resets
// ET to zero (= restart). It counts again from the next scan.
// The TON must be called every scan, so it sits outside any IF.
// =========================================================
G_L1_AH_Run_Timer(
    IN := G_AH_Active_1 AND NOT G_AH_Press.Q,
    PT := G_AH_Run_Time);

// =========================================================
// AFTER-HOURS STATE
// Press wins over expiry (they cannot occur on the same scan
// anyway, because IN is FALSE on a press scan).
// =========================================================
IF G_AH_Press.Q THEN
    G_AH_Active_1 := TRUE;
ELSIF G_L1_AH_Run_Timer.Q THEN
    G_AH_Active_1 := FALSE;
END_IF

// =========================================================
// TIME REMAINING FOR PCVUE (minutes)
// Guarded - PT can be shortened from the BMS mid-run.
// =========================================================
IF G_AH_Active_1 AND (G_L1_AH_Run_Timer.ET < G_AH_Run_Time) THEN
    G_AH_Time_Remaining := G_AH_Run_Time - G_L1_AH_Run_Timer.ET;
ELSE
    G_AH_Time_Remaining := T#0S;
END_IF
G_AH_Remaining.rPresentValue := TIME_TO_REAL(G_AH_Time_Remaining) / 60000.0;

// =========================================================
// OUTPUTS
// =========================================================
L1_AFS_01_Status_Light_DO.xPresentValue := G_AH_Active_1;

// FCU start = time schedule OR after-hours.
// Single writer per FCU - remove any other line in the project
// that writes FCU_G_xx.xPresentValue from the schedule.
// Replace FCU_G_TIME_SCHEDULE with the actual schedule object
// (or one schedule per FCU if each has its own).
// Written every scan, so a gateway that reboots picks the
// state straight back up.
FCU_G_01.xPresentValue := FCU_G_01_TIME_SCHEDULE.IPresentValue.IBOOL.xValue OR G_AH_Active_1;   // FCU-G.01
FCU_G_02.xPresentValue := FCU_G_02_TIME_SCHEDULE.IPresentValue.IBOOL.xValue OR G_AH_Active_1;   // FCU-G.02
FCU_G_03.xPresentValue := FCU_G_03_TIME_SCHEDULE.IPresentValue.IBOOL.xValue OR G_AH_Active_1;   // FCU-G.03
FCU_G_04.xPresentValue := FCU_G_04_TIME_SCHEDULE.IPresentValue.IBOOL.xValue OR G_AH_Active_1;   // FCU-G.04
FCU_G_05.xPresentValue := FCU_G_05_TIME_SCHEDULE.IPresentValue.IBOOL.xValue OR G_AH_Active_1;   // FCU-G.05
FCU_G_06.xPresentValue := FCU_G_06_TIME_SCHEDULE.IPresentValue.IBOOL.xValue OR G_AH_Active_1;   // FCU-G.06
FCU_G_07.xPresentValue := FCU_G_07_TIME_SCHEDULE.IPresentValue.IBOOL.xValue OR G_AH_Active_1;   // FCU-G.07

// =========================================================
// ERV: no code here. The ERV program reads G_AH_Active_1 in
// its AUTO branch:
//   Run_Request := <ERV schedule> OR G_AH_Active_1;
// =========================================================