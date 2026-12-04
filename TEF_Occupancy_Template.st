(* =====================================================================
   TEMPLATE - TOILET EXHAUST FAN, SCHEDULE + MOTION OCCUPANCY, PROVING
   Source project: TEF-RF-01 (L1 controller).
   Paste the PROGRAM/VAR part into the declaration editor and everything
   after END_VAR into the implementation editor.
   Changes from original:
     - Reset is a rising edge (a held button / HMI value left TRUE no
       longer suppresses faults) and restarts the prove timers, so a
       reset gives the fan a fresh attempt instead of re-latching.
     - Edge primed in init block (no false reset pulse at power-up).
     - Combined fault uses the local hard-fault copy.
   ===================================================================== *)
PROGRAM PRG_TEF_RF_01
VAR
    // --- Configuration (init block) ---
    L1_TEF_RF_01_InitDone            : BOOL;     // NOT RETAIN
    L1_TEF_RF_01_Motion_Off_Delay    : TIME;
    L1_TEF_RF_01_Start_Prove_Time    : TIME;
    L1_TEF_RF_01_Stop_Prove_Time     : TIME;

    // --- Reset ---
    L1_TEF_RF_01_Reset               : BOOL;
    L1_TEF_RF_01_Reset_Edge          : R_TRIG;
    L1_TEF_RF_01_Reset_Pulse         : BOOL;

    // --- Inputs ---
    L1_TEF_RF_01_Status              : BOOL;
    L1_TEF_RF_01_Hard_Fault          : BOOL;
    L1_TEF_RF_01_Motion_Sensor       : BOOL;

    // --- Selector / control ---
    L1_TEF_RF_01_Off_Mode            : BOOL;
    L1_TEF_RF_01_Auto_Mode           : BOOL;
    L1_TEF_RF_01_Manual_Mode         : BOOL;
    L1_TEF_RF_01_Run_Request         : BOOL;
    L1_TEF_RF_01_Start_Cmd           : BOOL;
    T_L1_TEF_RF_01_Motion_Off_Delay  : TON;

    // --- Proving / faults ---
    T_L1_TEF_RF_01_Start_Prove       : TON;
    T_L1_TEF_RF_01_Stop_Prove        : TON;
    L1_TEF_RF_01_Start_Prove_Fault   : BOOL;
    L1_TEF_RF_01_Stop_Prove_Fault    : BOOL;
    L1_TEF_RF_01_Unit_Fault          : BOOL;
END_VAR

// ======================= IMPLEMENTATION =======================

// =========================================================
// INIT BLOCK - ALL VALUES SET HERE ONLY
// =========================================================
IF NOT L1_TEF_RF_01_InitDone THEN
    L1_TEF_RF_01_Motion_Off_Delay := T#10M;   // occupancy off-delay after motion is lost
    L1_TEF_RF_01_Start_Prove_Time := T#60S;   // commanded ON, status must prove within this time
    L1_TEF_RF_01_Stop_Prove_Time  := T#60S;   // commanded OFF, status must drop within this time
    // Prime the reset edge so an input already TRUE at power-up
    // does not give a reset pulse on the first scan.
    L1_TEF_RF_01_Reset_Edge(CLK := L1_Resest_DI.xPresentValue OR L1_TEF_RF_01_HMI_Reset.xPresentValue);
    L1_TEF_RF_01_InitDone := TRUE;
END_IF

// =========================================================
// RESET - rising edge only
// HW button (BACnet BI, shared) OR HMI command (BACnet BV, PcVue pulse)
// =========================================================
L1_TEF_RF_01_Reset := L1_Resest_DI.xPresentValue OR L1_TEF_RF_01_HMI_Reset.xPresentValue;
L1_TEF_RF_01_Reset_Edge(CLK := L1_TEF_RF_01_Reset);
L1_TEF_RF_01_Reset_Pulse := L1_TEF_RF_01_Reset_Edge.Q;

// =========================================================
// INPUTS - real IO wrapped to BACnet BI
// =========================================================
L1_TEF_RF_01_Status        := RF_TEF_01_DI_Status.xPresentValue;
L1_TEF_RF_01_Hard_Fault    := RF_TEF_01_DI_Fault.xPresentValue;
L1_TEF_RF_01_Motion_Sensor := G_TEF_01_DI_MS.xPresentValue;

// =========================================================
// SELECTOR SWITCH (BACnet MSV)
// 1 = AUTO, 2 = OFF, 3 = MANUAL. Invalid value = OFF.
// NOTE: order differs from the HEX template (1 OFF / 2 AUTO) -
// confirm against the MSV state text in PcVue.
// =========================================================
L1_TEF_RF_01_Off_Mode    := FALSE;
L1_TEF_RF_01_Auto_Mode   := FALSE;
L1_TEF_RF_01_Manual_Mode := FALSE;
CASE TEF_RF_01_Selector_MS.udiPresentValue OF
    2:
        L1_TEF_RF_01_Off_Mode    := TRUE;
        L1_TEF_RF_01_Run_Request := FALSE;
    1:
        L1_TEF_RF_01_Auto_Mode   := TRUE;
        L1_TEF_RF_01_Run_Request := L1_TEF_RF_01_Time_Schedule.IPresentValue.IBOOL.xValue;
    3:
        L1_TEF_RF_01_Manual_Mode := TRUE;
        L1_TEF_RF_01_Run_Request := TRUE;
ELSE
        L1_TEF_RF_01_Off_Mode    := TRUE;
        L1_TEF_RF_01_Run_Request := FALSE;
END_CASE

// =========================================================
// OCCUPANCY SEQUENCE (Auto only - schedule already gates Run_Request above)
// Off-delay timer only counts while motion is NOT present; any motion
// holds it reset. Result: fan runs immediately on motion, and on the
// motion falling edge it keeps running for the preset delay, then stops.
// At schedule start with no motion the fan also runs for one delay period.
// =========================================================
T_L1_TEF_RF_01_Motion_Off_Delay(
    IN := L1_TEF_RF_01_Auto_Mode AND L1_TEF_RF_01_Run_Request AND NOT L1_TEF_RF_01_Motion_Sensor,
    PT := L1_TEF_RF_01_Motion_Off_Delay);

IF L1_TEF_RF_01_Auto_Mode THEN
    L1_TEF_RF_01_Start_Cmd :=
        L1_TEF_RF_01_Run_Request AND
        (L1_TEF_RF_01_Motion_Sensor OR NOT T_L1_TEF_RF_01_Motion_Off_Delay.Q);
ELSE
    L1_TEF_RF_01_Start_Cmd := L1_TEF_RF_01_Run_Request;
END_IF

RF_TEF_01_DO_Start.xPresentValue := L1_TEF_RF_01_Start_Cmd;

// =========================================================
// FAN PROVING (latched faults - cleared by Reset)
// Faults are alarm-only: the start command is not removed.
// Reset pulse restarts the timers for a fresh prove attempt.
// =========================================================
T_L1_TEF_RF_01_Start_Prove(
    IN := L1_TEF_RF_01_Start_Cmd AND NOT L1_TEF_RF_01_Status AND NOT L1_TEF_RF_01_Reset_Pulse,
    PT := L1_TEF_RF_01_Start_Prove_Time);
T_L1_TEF_RF_01_Stop_Prove(
    IN := NOT L1_TEF_RF_01_Start_Cmd AND L1_TEF_RF_01_Status AND NOT L1_TEF_RF_01_Reset_Pulse,
    PT := L1_TEF_RF_01_Stop_Prove_Time);

L1_TEF_RF_01_Start_Prove_Fault := (L1_TEF_RF_01_Start_Prove_Fault OR T_L1_TEF_RF_01_Start_Prove.Q) AND NOT L1_TEF_RF_01_Reset_Pulse;
L1_TEF_RF_01_Stop_Prove_Fault  := (L1_TEF_RF_01_Stop_Prove_Fault  OR T_L1_TEF_RF_01_Stop_Prove.Q)  AND NOT L1_TEF_RF_01_Reset_Pulse;

// =========================================================
// COMBINED FAULT (BACnet BV - RF_TEF_01_Fault) sent to PcVue
// Hardwired fault contact OR fail-to-prove-start OR fail-to-prove-stop
// =========================================================
L1_TEF_RF_01_Unit_Fault :=
    L1_TEF_RF_01_Hard_Fault OR
    L1_TEF_RF_01_Start_Prove_Fault OR
    L1_TEF_RF_01_Stop_Prove_Fault;

RF_TEF_01_Fault.xPresentValue := L1_TEF_RF_01_Unit_Fault;
