(* =====================================================================
   TEMPLATE - HEX / ERV PAIR (UNIT A + UNIT B), COMMON DUCT PRESSURE PID
   Source project: HEX_0G_01AB.  For a new controller: copy the POU, then
   find/replace the object prefixes listed in README.md.
   Paste the PROGRAM/VAR part into the declaration editor and everything
   after END_VAR into the implementation editor.
   ===================================================================== *)
PROGRAM PRG_HEX_0G_01AB
VAR
    // --- Configuration (assigned every scan in Block 1) ---
    DP_SP_Default                    : REAL;
    DP_SP_Min                        : REAL;
    DP_SP_Max                        : REAL;
    Filter_Alarm_SP                  : REAL;
    Temp_High_SP                     : REAL;
    Temp_Low_SP                      : REAL;
    AI_Raw_Min                       : REAL;
    AI_Raw_Max                       : REAL;
    Duct_DP_Full_Scale               : REAL;
    Duct_DP_Low_Limit                : REAL;
    HEX_01A_SA_Filter_DP_Full_Scale  : REAL;
    HEX_01A_EA_Filter_DP_Full_Scale  : REAL;
    HEX_01B_SA_Filter_DP_Full_Scale  : REAL;
    HEX_01B_EA_Filter_DP_Full_Scale  : REAL;
    Temp_Raw_Divisor                 : REAL;
    Fan_Min_Speed                    : REAL;
    Fan_Max_Speed                    : REAL;
    Fan_Manual_Speed                 : REAL;
    Fan_Fallback_Speed               : REAL;
    PID_Kp                           : REAL;
    PID_Tn                           : REAL;
    PID_Tv                           : REAL;
    PID_Offset                       : REAL;
    Damper_Prove_Time                : TIME;
    Fan_Prove_Time                   : TIME;
    Fan_Loss_Delay                   : TIME;
    Filter_Alarm_Delay               : TIME;
    Sensor_Fault_Delay               : TIME;
    Temp_Alarm_Delay                 : TIME;

    // --- Reset / selector ---
    Reset_Request                    : BOOL;
    Reset_Edge                       : R_TRIG;
    Reset_Pulse                      : BOOL;
    Off_Mode                         : BOOL;
    Auto_Mode                        : BOOL;
    Manual_Mode                      : BOOL;
    Run_Request                      : BOOL;

    // --- Inputs ---
    SA_Damper_Open_Status            : BOOL;
    EA_Damper_Open_Status            : BOOL;
    HEX_01A_SA_Fan_Status            : BOOL;
    HEX_01A_EA_Fan_Status            : BOOL;
    HEX_01B_SA_Fan_Status            : BOOL;
    HEX_01B_EA_Fan_Status            : BOOL;
    Duct_DP_Raw                      : REAL;
    HEX_01A_SA_Filter_Raw            : REAL;
    HEX_01A_EA_Filter_Raw            : REAL;
    HEX_01B_SA_Filter_Raw            : REAL;
    HEX_01B_EA_Filter_Raw            : REAL;

    // --- Scaling / sensor health ---
    Scaling_Config_Fault             : BOOL;
    Duct_DP                          : REAL;
    Duct_DP_Healthy                  : BOOL;
    Duct_DP_Low_Timer                : TON;
    SA_Temp                          : REAL;
    EA_Temp                          : REAL;
    DP_SP                            : REAL;
    HEX_01A_SA_Filter_DP             : REAL;
    HEX_01A_EA_Filter_DP             : REAL;
    HEX_01B_SA_Filter_DP             : REAL;
    HEX_01B_EA_Filter_DP             : REAL;
    HEX_01A_SA_Filter_Healthy        : BOOL;
    HEX_01A_EA_Filter_Healthy        : BOOL;
    HEX_01B_SA_Filter_Healthy        : BOOL;
    HEX_01B_EA_Filter_Healthy        : BOOL;

    // --- Dampers ---
    Damper_Command                   : BOOL;
    Dampers_Open_Proven              : BOOL;
    SA_Damper_Open_Timer             : TON;
    EA_Damper_Open_Timer             : TON;
    SA_Damper_Close_Timer            : TON;
    EA_Damper_Close_Timer            : TON;
    SA_Damper_Fail_Open              : BOOL;
    EA_Damper_Fail_Open              : BOOL;
    SA_Damper_Open_Limit_On_When_Closed : BOOL;
    EA_Damper_Open_Limit_On_When_Closed : BOOL;
    Damper_Fault                     : BOOL;

    // --- Enable / PID ---
    Enable_Cmd                       : BOOL;
    PID_Manual                       : BOOL;
    PID_Reset                        : BOOL;
    PID_Manual_Value                 : REAL;
    PID_Min                          : REAL;
    Pressure_PID                     : PID;      // CODESYS Util library PID - same type as existing project
    Common_Supply_Speed              : REAL;
    Common_Exhaust_Speed             : REAL;

    // --- Fans (x4) ---
    HEX_01A_SA_Fan_Start_Timer       : TON;
    HEX_01A_SA_Fan_Loss_Timer        : TON;
    HEX_01A_SA_Fan_Has_Proven        : BOOL;
    HEX_01A_SA_Fan_Start_Fail        : BOOL;
    HEX_01A_SA_Fan_Run_Status_Loss   : BOOL;
    HEX_01A_SA_Fan_Fault             : BOOL;
    HEX_01A_EA_Fan_Start_Timer       : TON;
    HEX_01A_EA_Fan_Loss_Timer        : TON;
    HEX_01A_EA_Fan_Has_Proven        : BOOL;
    HEX_01A_EA_Fan_Start_Fail        : BOOL;
    HEX_01A_EA_Fan_Run_Status_Loss   : BOOL;
    HEX_01A_EA_Fan_Fault             : BOOL;
    HEX_01B_SA_Fan_Start_Timer       : TON;
    HEX_01B_SA_Fan_Loss_Timer        : TON;
    HEX_01B_SA_Fan_Has_Proven        : BOOL;
    HEX_01B_SA_Fan_Start_Fail        : BOOL;
    HEX_01B_SA_Fan_Run_Status_Loss   : BOOL;
    HEX_01B_SA_Fan_Fault             : BOOL;
    HEX_01B_EA_Fan_Start_Timer       : TON;
    HEX_01B_EA_Fan_Loss_Timer        : TON;
    HEX_01B_EA_Fan_Has_Proven        : BOOL;
    HEX_01B_EA_Fan_Start_Fail        : BOOL;
    HEX_01B_EA_Fan_Run_Status_Loss   : BOOL;
    HEX_01B_EA_Fan_Fault             : BOOL;
    Any_Fan_Fault                    : BOOL;

    // --- Filters (x4) + duct sensor ---
    HEX_01A_SA_Filter_Dirty_Timer    : TON;
    HEX_01A_SA_Filter_Sensor_Timer   : TON;
    HEX_01A_SA_Dirty_Filter_Alarm    : BOOL;
    HEX_01A_SA_Filter_Sensor_Fault   : BOOL;
    HEX_01A_EA_Filter_Dirty_Timer    : TON;
    HEX_01A_EA_Filter_Sensor_Timer   : TON;
    HEX_01A_EA_Dirty_Filter_Alarm    : BOOL;
    HEX_01A_EA_Filter_Sensor_Fault   : BOOL;
    HEX_01B_SA_Filter_Dirty_Timer    : TON;
    HEX_01B_SA_Filter_Sensor_Timer   : TON;
    HEX_01B_SA_Dirty_Filter_Alarm    : BOOL;
    HEX_01B_SA_Filter_Sensor_Fault   : BOOL;
    HEX_01B_EA_Filter_Dirty_Timer    : TON;
    HEX_01B_EA_Filter_Sensor_Timer   : TON;
    HEX_01B_EA_Dirty_Filter_Alarm    : BOOL;
    HEX_01B_EA_Filter_Sensor_Fault   : BOOL;
    Duct_Sensor_Timer                : TON;
    Duct_DP_Sensor_Fault             : BOOL;

    // --- Unit status / temperature alarms ---
    Unit_A_Running                   : BOOL;
    Unit_B_Running                   : BOOL;
    Unit_Running                     : BOOL;
    Unit_A_Fault                     : BOOL;
    Unit_B_Fault                     : BOOL;
    Unit_Fault                       : BOOL;
    Temp_High_Timer                  : TON;
    Temp_Low_Timer                   : TON;
    High_SA_Temp_Alarm               : BOOL;
    Low_SA_Temp_Alarm                : BOOL;
END_VAR

// ======================= IMPLEMENTATION =======================
(* =====================================================================
   HEX-0G-01A / HEX-0G-01B  -  COMMON CONTROL BODY
   Changes from previous revision:
     - Block 6 : SA/EA temperature readbacks now written to separate HMI AVs
                 (previously overwrote the raw input objects every scan).
     - Block 5 : Duct DP plausibility check - sensor reading < Duct_DP_Low_Limit
                 with both SA fans proven in Auto = unhealthy -> fallback speed.
     - Block 9 : Reset pulse removed from PID reset (no speed dip on reset).
     - Block 5 : Setpoint limit comment corrected to 0-500 Pa.
   ===================================================================== *)


(* =====================================================================
   BLOCK 1 - CONFIGURATION VALUES (ASSIGNED EVERY PLC SCAN)
   Configure BACnet AV HEX_0G_01AB_DP_SP with Relinquish Default = 150 Pa.
   The PLC only reads this object; PcVue is the source of the PID setpoint.
   ===================================================================== *)
DP_SP_Default := 150.0;
DP_SP_Min := 0.0;
DP_SP_Max := 500.0;
Filter_Alarm_SP := 150.0;
Temp_High_SP := 35.0;
Temp_Low_SP := 10.0;
AI_Raw_Min := 0.0;
AI_Raw_Max := 32767.0;
Duct_DP_Full_Scale := 500.0;
Duct_DP_Low_Limit := 10.0;          // NEW - Pa, below this with fans proven = sensor implausible
HEX_01A_SA_Filter_DP_Full_Scale := 500.0;
HEX_01A_EA_Filter_DP_Full_Scale := 500.0;
HEX_01B_SA_Filter_DP_Full_Scale := 500.0;
HEX_01B_EA_Filter_DP_Full_Scale := 500.0;
Temp_Raw_Divisor := 10.0;
Fan_Min_Speed := 8192.0;
Fan_Max_Speed := 32767.0;
Fan_Manual_Speed := 32767.0;
Fan_Fallback_Speed := 16384.0;
PID_Kp := 3276.7;                   // = 10 Pa proportional band - expect to reduce at commissioning
PID_Tn := 20.0;
PID_Tv := 0.0;
PID_Offset := 8192.0;
Damper_Prove_Time := T#60S;
Fan_Prove_Time := T#60S;
Fan_Loss_Delay := T#30S;
Filter_Alarm_Delay := T#300S;
Sensor_Fault_Delay := T#60S;
Temp_Alarm_Delay := T#300S;


(* =====================================================================
   BLOCK 2 - COMMON RESET
   Rising edge prevents a held button suppressing alarms.
   NOTE: confirm object name G_Resest_DI (spelling).
   ===================================================================== *)
Reset_Request := G_Resest_DI.xPresentValue OR HEX_0G_01AB_HMI_RESET.xPresentValue;
Reset_Edge(CLK := Reset_Request);
Reset_Pulse := Reset_Edge.Q;


(* =====================================================================
   BLOCK 3 - COMMON BACnet SELECTOR
   1 = OFF, 2 = AUTO (time schedule), 3 = MANUAL. Invalid value = OFF.
   ===================================================================== *)
Off_Mode := FALSE;
Auto_Mode := FALSE;
Manual_Mode := FALSE;
Run_Request := FALSE;
CASE HEX_0G_01AB_SELECTOR.udiPresentValue OF
    1:
        Off_Mode := TRUE;
    2:
        Auto_Mode := TRUE;
        Run_Request := HEX_0G_1AB_TIME_SCHEDULE.IPresentValue.IBOOL.xValue;
    3:
        Manual_Mode := TRUE;
        Run_Request := TRUE;
ELSE
    Off_Mode := TRUE;
END_CASE;


(* =====================================================================
   BLOCK 4 - INPUT MAPPING
   Common dampers / duct sensor, four separate fans and filters.
   ===================================================================== *)
// Damper end switches
SA_Damper_Open_Status := RF_HEX_G_01_DAMS_DI_POS.xPresentValue;
EA_Damper_Open_Status := RF_HEX_G_01_DAME_DI_POS.xPresentValue;

// Fan run status
HEX_01A_SA_Fan_Status := RF_HEX_G_01A_SAF_DI_Status.xPresentValue;
HEX_01A_EA_Fan_Status := RF_HEX_G_01A_EAF_DI_Status.xPresentValue;
HEX_01B_SA_Fan_Status := RF_HEX_G_01B_SAF_DI_Status.xPresentValue;
HEX_01B_EA_Fan_Status := RF_HEX_G_01B_EAF_DI_Status.xPresentValue;

// Raw analogue inputs (0-32767 counts)
Duct_DP_Raw := G_HEX_01_SDP_AI.rPresentValue;
HEX_01A_SA_Filter_Raw := G_HEX_01A_SA_FDP_AI.rPresentValue;
HEX_01A_EA_Filter_Raw := G_HEX_01A_EA_FDP_AI.rPresentValue;
HEX_01B_SA_Filter_Raw := G_HEX_01B_SA_FDP_AI.rPresentValue;
HEX_01B_EA_Filter_Raw := G_HEX_01B_EA_FDP_AI.rPresentValue;


(* =====================================================================
   BLOCK 5 - SCALING AND SENSOR HEALTH
   Raw bounds checked before scaling; overrange is not masked by clamping.
   A 0-10V sensor at 0 raw is indistinguishable from an open wire with
   range checks alone - the duct DP plausibility check below covers this.
   ===================================================================== *)
// 5.1 Configuration sanity check
Scaling_Config_Fault := (AI_Raw_Max <= AI_Raw_Min) OR
                        (Duct_DP_Full_Scale <= 0.0) OR
                        (Temp_Raw_Divisor <= 0.0) OR
                        (DP_SP_Max < DP_SP_Min) OR
                        (HEX_01A_SA_Filter_DP_Full_Scale <= 0.0) OR
                        (HEX_01A_EA_Filter_DP_Full_Scale <= 0.0) OR
                        (HEX_01B_SA_Filter_DP_Full_Scale <= 0.0) OR
                        (HEX_01B_EA_Filter_DP_Full_Scale <= 0.0);

// 5.2 Duct static pressure and temperatures
Duct_DP_Healthy := FALSE;
IF NOT Scaling_Config_Fault THEN
    Duct_DP := (Duct_DP_Raw - AI_Raw_Min) * Duct_DP_Full_Scale / (AI_Raw_Max - AI_Raw_Min);
    Duct_DP_Healthy := (Duct_DP_Raw >= AI_Raw_Min) AND (Duct_DP_Raw <= AI_Raw_Max);
    SA_Temp := G0_HEX_01_STemp_AI.rPresentValue / Temp_Raw_Divisor;
    EA_Temp := G0_HEX_02_ETemp_AI.rPresentValue / Temp_Raw_Divisor;
ELSE
    Duct_DP := 0.0;
    SA_Temp := 0.0;
    EA_Temp := 0.0;
END_IF;

// 5.3 Duct DP plausibility (NEW)
// Both SA fans proven in Auto but DP stays below limit = sensor open / failed.
// PID falls back to Fan_Fallback_Speed. Self-clears if DP rises - no latch.
Duct_DP_Low_Timer(IN := Auto_Mode AND HEX_01A_SA_Fan_Status AND HEX_01B_SA_Fan_Status AND
                        (Duct_DP < Duct_DP_Low_Limit),
                  PT := Sensor_Fault_Delay);
Duct_DP_Healthy := Duct_DP_Healthy AND NOT Duct_DP_Low_Timer.Q;

// 5.4 Unit A supply filter
HEX_01A_SA_Filter_Healthy := FALSE;
HEX_01A_SA_Filter_DP := 0.0;
IF NOT Scaling_Config_Fault THEN
    HEX_01A_SA_Filter_DP := (HEX_01A_SA_Filter_Raw - AI_Raw_Min) * HEX_01A_SA_Filter_DP_Full_Scale /
                            (AI_Raw_Max - AI_Raw_Min);
    HEX_01A_SA_Filter_Healthy := (HEX_01A_SA_Filter_Raw >= AI_Raw_Min) AND (HEX_01A_SA_Filter_Raw <= AI_Raw_Max);
END_IF;

// 5.5 Unit A exhaust filter
HEX_01A_EA_Filter_Healthy := FALSE;
HEX_01A_EA_Filter_DP := 0.0;
IF NOT Scaling_Config_Fault THEN
    HEX_01A_EA_Filter_DP := (HEX_01A_EA_Filter_Raw - AI_Raw_Min) * HEX_01A_EA_Filter_DP_Full_Scale /
                            (AI_Raw_Max - AI_Raw_Min);
    HEX_01A_EA_Filter_Healthy := (HEX_01A_EA_Filter_Raw >= AI_Raw_Min) AND (HEX_01A_EA_Filter_Raw <= AI_Raw_Max);
END_IF;

// 5.6 Unit B supply filter
HEX_01B_SA_Filter_Healthy := FALSE;
HEX_01B_SA_Filter_DP := 0.0;
IF NOT Scaling_Config_Fault THEN
    HEX_01B_SA_Filter_DP := (HEX_01B_SA_Filter_Raw - AI_Raw_Min) * HEX_01B_SA_Filter_DP_Full_Scale /
                            (AI_Raw_Max - AI_Raw_Min);
    HEX_01B_SA_Filter_Healthy := (HEX_01B_SA_Filter_Raw >= AI_Raw_Min) AND (HEX_01B_SA_Filter_Raw <= AI_Raw_Max);
END_IF;

// 5.7 Unit B exhaust filter
HEX_01B_EA_Filter_Healthy := FALSE;
HEX_01B_EA_Filter_DP := 0.0;
IF NOT Scaling_Config_Fault THEN
    HEX_01B_EA_Filter_DP := (HEX_01B_EA_Filter_Raw - AI_Raw_Min) * HEX_01B_EA_Filter_DP_Full_Scale /
                            (AI_Raw_Max - AI_Raw_Min);
    HEX_01B_EA_Filter_Healthy := (HEX_01B_EA_Filter_Raw >= AI_Raw_Min) AND (HEX_01B_EA_Filter_Raw <= AI_Raw_Max);
END_IF;

// 5.8 PID setpoint from PcVue, limited to DP_SP_Min..DP_SP_Max (0-500 Pa)
DP_SP := LIMIT(DP_SP_Min, HEX_0G_01AB_DP_SP.rPresentValue, DP_SP_Max);


(* =====================================================================
   BLOCK 6 - COMMON DAMPERS
   Open on run request. Open-prove and close-prove timers.
   Reset restarts the prove timers for a fresh attempt.
   ===================================================================== *)
Damper_Command := Run_Request;
L1_HEX_G_01_DAMS_CMD_DO.xPresentValue := Damper_Command;
L1_HEX_G_01_DAME_CMD_DO.xPresentValue := Damper_Command;
Dampers_Open_Proven := SA_Damper_Open_Status AND EA_Damper_Open_Status;

// Fail to open
SA_Damper_Open_Timer(IN := Damper_Command AND NOT SA_Damper_Open_Status AND NOT Reset_Pulse,
                     PT := Damper_Prove_Time);
EA_Damper_Open_Timer(IN := Damper_Command AND NOT EA_Damper_Open_Status AND NOT Reset_Pulse,
                     PT := Damper_Prove_Time);

// Open limit still made when commanded closed
SA_Damper_Close_Timer(IN := NOT Damper_Command AND SA_Damper_Open_Status AND NOT Reset_Pulse,
                      PT := Damper_Prove_Time);
EA_Damper_Close_Timer(IN := NOT Damper_Command AND EA_Damper_Open_Status AND NOT Reset_Pulse,
                      PT := Damper_Prove_Time);

// Latched faults
SA_Damper_Fail_Open := (SA_Damper_Fail_Open OR SA_Damper_Open_Timer.Q) AND NOT Reset_Pulse;
EA_Damper_Fail_Open := (EA_Damper_Fail_Open OR EA_Damper_Open_Timer.Q) AND NOT Reset_Pulse;
SA_Damper_Open_Limit_On_When_Closed :=
    (SA_Damper_Open_Limit_On_When_Closed OR SA_Damper_Close_Timer.Q) AND NOT Reset_Pulse;
EA_Damper_Open_Limit_On_When_Closed :=
    (EA_Damper_Open_Limit_On_When_Closed OR EA_Damper_Close_Timer.Q) AND NOT Reset_Pulse;
Damper_Fault := SA_Damper_Fail_Open OR EA_Damper_Fail_Open;


(* =====================================================================
   BLOCK 7 - COMMON RESET OF ALL FOUR FAN FAULTS
   ===================================================================== *)
IF Reset_Pulse THEN
    HEX_01A_SA_Fan_Start_Fail := FALSE;
    HEX_01A_SA_Fan_Run_Status_Loss := FALSE;
    HEX_01A_SA_Fan_Has_Proven := FALSE;

    HEX_01A_EA_Fan_Start_Fail := FALSE;
    HEX_01A_EA_Fan_Run_Status_Loss := FALSE;
    HEX_01A_EA_Fan_Has_Proven := FALSE;

    HEX_01B_SA_Fan_Start_Fail := FALSE;
    HEX_01B_SA_Fan_Run_Status_Loss := FALSE;
    HEX_01B_SA_Fan_Has_Proven := FALSE;

    HEX_01B_EA_Fan_Start_Fail := FALSE;
    HEX_01B_EA_Fan_Run_Status_Loss := FALSE;
    HEX_01B_EA_Fan_Has_Proven := FALSE;
END_IF;


(* =====================================================================
   BLOCK 8 - ENABLE
   Fans enabled only after both dampers proven open, no damper fault,
   no scaling configuration fault.
   ===================================================================== *)
Enable_Cmd := Run_Request AND Dampers_Open_Proven AND NOT Damper_Fault AND
              NOT Scaling_Config_Fault;


(* =====================================================================
   BLOCK 9 - DUCT PRESSURE PID (CALLED EVERY SCAN)
   Auto + healthy sensor  -> PID
   Manual                 -> Fan_Manual_Speed
   Auto + sensor unhealthy-> Fan_Fallback_Speed
   Not enabled            -> 0, PID held in reset
   ===================================================================== *)
PID_Manual := TRUE;
PID_Reset := NOT Enable_Cmd;        // CHANGED - reset pulse removed, avoids speed dip on alarm reset
PID_Manual_Value := 0.0;
PID_Min := 0.0;
IF Enable_Cmd THEN
    PID_Min := Fan_Min_Speed;
    IF Manual_Mode THEN
        PID_Manual_Value := LIMIT(Fan_Min_Speed, Fan_Manual_Speed, Fan_Max_Speed);
    ELSIF Auto_Mode AND Duct_DP_Healthy THEN
        PID_Manual := FALSE;
    ELSE
        PID_Manual_Value := LIMIT(Fan_Min_Speed, Fan_Fallback_Speed, Fan_Max_Speed);
    END_IF;
END_IF;

Pressure_PID(
    ACTUAL := Duct_DP, SET_POINT := DP_SP,
    KP := PID_Kp, TN := PID_Tn, TV := PID_Tv,
    Y_MANUAL := PID_Manual_Value, Y_OFFSET := PID_Offset,
    Y_MIN := PID_Min, Y_MAX := Fan_Max_Speed,
    MANUAL := PID_Manual, RESET := PID_Reset);

// Common speed - same reference to both units, exhaust tracks supply
Common_Supply_Speed := 0.0;
Common_Exhaust_Speed := 0.0;
IF Enable_Cmd THEN
    IF PID_Manual THEN
        Common_Supply_Speed := PID_Manual_Value;
    ELSE
        Common_Supply_Speed := LIMIT(Fan_Min_Speed, Pressure_PID.Y, Fan_Max_Speed);
    END_IF;
    Common_Exhaust_Speed := Common_Supply_Speed;
END_IF;


(* =====================================================================
   BLOCK 10 - FAN PROVING / STATUS LOSS (FOUR INDEPENDENT FANS)
   Timers start after dampers prove (Enable_Cmd), not at schedule ON.
   Fan faults are alarm-only - speed reference is not removed.
   ===================================================================== *)
// 10.1 Unit A supply fan
IF NOT Enable_Cmd OR Reset_Pulse THEN
    HEX_01A_SA_Fan_Has_Proven := FALSE;
ELSIF HEX_01A_SA_Fan_Status THEN
    HEX_01A_SA_Fan_Has_Proven := TRUE;
END_IF;
HEX_01A_SA_Fan_Start_Timer(IN := Enable_Cmd AND NOT HEX_01A_SA_Fan_Has_Proven AND
                                 NOT HEX_01A_SA_Fan_Status AND NOT Reset_Pulse, PT := Fan_Prove_Time);
HEX_01A_SA_Fan_Loss_Timer(IN := Enable_Cmd AND HEX_01A_SA_Fan_Has_Proven AND
                                NOT HEX_01A_SA_Fan_Status AND NOT Reset_Pulse, PT := Fan_Loss_Delay);
HEX_01A_SA_Fan_Start_Fail := (HEX_01A_SA_Fan_Start_Fail OR HEX_01A_SA_Fan_Start_Timer.Q) AND NOT Reset_Pulse;
HEX_01A_SA_Fan_Run_Status_Loss :=
    (HEX_01A_SA_Fan_Run_Status_Loss OR HEX_01A_SA_Fan_Loss_Timer.Q) AND NOT Reset_Pulse;
HEX_01A_SA_Fan_Fault := HEX_01A_SA_Fan_Start_Fail OR HEX_01A_SA_Fan_Run_Status_Loss;

// 10.2 Unit A exhaust fan
IF NOT Enable_Cmd OR Reset_Pulse THEN
    HEX_01A_EA_Fan_Has_Proven := FALSE;
ELSIF HEX_01A_EA_Fan_Status THEN
    HEX_01A_EA_Fan_Has_Proven := TRUE;
END_IF;
HEX_01A_EA_Fan_Start_Timer(IN := Enable_Cmd AND NOT HEX_01A_EA_Fan_Has_Proven AND
                                 NOT HEX_01A_EA_Fan_Status AND NOT Reset_Pulse, PT := Fan_Prove_Time);
HEX_01A_EA_Fan_Loss_Timer(IN := Enable_Cmd AND HEX_01A_EA_Fan_Has_Proven AND
                                NOT HEX_01A_EA_Fan_Status AND NOT Reset_Pulse, PT := Fan_Loss_Delay);
HEX_01A_EA_Fan_Start_Fail := (HEX_01A_EA_Fan_Start_Fail OR HEX_01A_EA_Fan_Start_Timer.Q) AND NOT Reset_Pulse;
HEX_01A_EA_Fan_Run_Status_Loss :=
    (HEX_01A_EA_Fan_Run_Status_Loss OR HEX_01A_EA_Fan_Loss_Timer.Q) AND NOT Reset_Pulse;
HEX_01A_EA_Fan_Fault := HEX_01A_EA_Fan_Start_Fail OR HEX_01A_EA_Fan_Run_Status_Loss;

// 10.3 Unit B supply fan
IF NOT Enable_Cmd OR Reset_Pulse THEN
    HEX_01B_SA_Fan_Has_Proven := FALSE;
ELSIF HEX_01B_SA_Fan_Status THEN
    HEX_01B_SA_Fan_Has_Proven := TRUE;
END_IF;
HEX_01B_SA_Fan_Start_Timer(IN := Enable_Cmd AND NOT HEX_01B_SA_Fan_Has_Proven AND
                                 NOT HEX_01B_SA_Fan_Status AND NOT Reset_Pulse, PT := Fan_Prove_Time);
HEX_01B_SA_Fan_Loss_Timer(IN := Enable_Cmd AND HEX_01B_SA_Fan_Has_Proven AND
                                NOT HEX_01B_SA_Fan_Status AND NOT Reset_Pulse, PT := Fan_Loss_Delay);
HEX_01B_SA_Fan_Start_Fail := (HEX_01B_SA_Fan_Start_Fail OR HEX_01B_SA_Fan_Start_Timer.Q) AND NOT Reset_Pulse;
HEX_01B_SA_Fan_Run_Status_Loss :=
    (HEX_01B_SA_Fan_Run_Status_Loss OR HEX_01B_SA_Fan_Loss_Timer.Q) AND NOT Reset_Pulse;
HEX_01B_SA_Fan_Fault := HEX_01B_SA_Fan_Start_Fail OR HEX_01B_SA_Fan_Run_Status_Loss;

// 10.4 Unit B exhaust fan
IF NOT Enable_Cmd OR Reset_Pulse THEN
    HEX_01B_EA_Fan_Has_Proven := FALSE;
ELSIF HEX_01B_EA_Fan_Status THEN
    HEX_01B_EA_Fan_Has_Proven := TRUE;
END_IF;
HEX_01B_EA_Fan_Start_Timer(IN := Enable_Cmd AND NOT HEX_01B_EA_Fan_Has_Proven AND
                                 NOT HEX_01B_EA_Fan_Status AND NOT Reset_Pulse, PT := Fan_Prove_Time);
HEX_01B_EA_Fan_Loss_Timer(IN := Enable_Cmd AND HEX_01B_EA_Fan_Has_Proven AND
                                NOT HEX_01B_EA_Fan_Status AND NOT Reset_Pulse, PT := Fan_Loss_Delay);
HEX_01B_EA_Fan_Start_Fail := (HEX_01B_EA_Fan_Start_Fail OR HEX_01B_EA_Fan_Start_Timer.Q) AND NOT Reset_Pulse;
HEX_01B_EA_Fan_Run_Status_Loss :=
    (HEX_01B_EA_Fan_Run_Status_Loss OR HEX_01B_EA_Fan_Loss_Timer.Q) AND NOT Reset_Pulse;
HEX_01B_EA_Fan_Fault := HEX_01B_EA_Fan_Start_Fail OR HEX_01B_EA_Fan_Run_Status_Loss;

Any_Fan_Fault := HEX_01A_SA_Fan_Fault OR HEX_01A_EA_Fan_Fault OR
                 HEX_01B_SA_Fan_Fault OR HEX_01B_EA_Fan_Fault;


(* =====================================================================
   BLOCK 11 - FAN SPEED OUTPUTS
   ===================================================================== *)
G_HEX_01A_SF_SPREF_AO.rPresentValue := Common_Supply_Speed;
G_HEX_01B_SF_SPREF_AO.rPresentValue := Common_Supply_Speed;
G_HEX_01A_EF_SPREF_AO.rPresentValue := Common_Exhaust_Speed;
G_HEX_01B_EF_SPREF_AO.rPresentValue := Common_Exhaust_Speed;


(* =====================================================================
   BLOCK 12 - FILTER ALARMS AND SENSOR FAULTS
   Each filter sensor has its own dirty TON and sensor-fault TON.
   ===================================================================== *)
// 12.1 Unit A supply filter
HEX_01A_SA_Filter_Dirty_Timer(IN := Enable_Cmd AND HEX_01A_SA_Fan_Status AND HEX_01A_SA_Filter_Healthy AND
                                    (HEX_01A_SA_Filter_DP > Filter_Alarm_SP), PT := Filter_Alarm_Delay);
HEX_01A_SA_Filter_Sensor_Timer(IN := NOT HEX_01A_SA_Filter_Healthy, PT := Sensor_Fault_Delay);
HEX_01A_SA_Dirty_Filter_Alarm := HEX_01A_SA_Filter_Dirty_Timer.Q;
HEX_01A_SA_Filter_Sensor_Fault := HEX_01A_SA_Filter_Sensor_Timer.Q;

// 12.2 Unit A exhaust filter
HEX_01A_EA_Filter_Dirty_Timer(IN := Enable_Cmd AND HEX_01A_EA_Fan_Status AND HEX_01A_EA_Filter_Healthy AND
                                    (HEX_01A_EA_Filter_DP > Filter_Alarm_SP), PT := Filter_Alarm_Delay);
HEX_01A_EA_Filter_Sensor_Timer(IN := NOT HEX_01A_EA_Filter_Healthy, PT := Sensor_Fault_Delay);
HEX_01A_EA_Dirty_Filter_Alarm := HEX_01A_EA_Filter_Dirty_Timer.Q;
HEX_01A_EA_Filter_Sensor_Fault := HEX_01A_EA_Filter_Sensor_Timer.Q;

// 12.3 Unit B supply filter
HEX_01B_SA_Filter_Dirty_Timer(IN := Enable_Cmd AND HEX_01B_SA_Fan_Status AND HEX_01B_SA_Filter_Healthy AND
                                    (HEX_01B_SA_Filter_DP > Filter_Alarm_SP), PT := Filter_Alarm_Delay);
HEX_01B_SA_Filter_Sensor_Timer(IN := NOT HEX_01B_SA_Filter_Healthy, PT := Sensor_Fault_Delay);
HEX_01B_SA_Dirty_Filter_Alarm := HEX_01B_SA_Filter_Dirty_Timer.Q;
HEX_01B_SA_Filter_Sensor_Fault := HEX_01B_SA_Filter_Sensor_Timer.Q;

// 12.4 Unit B exhaust filter
HEX_01B_EA_Filter_Dirty_Timer(IN := Enable_Cmd AND HEX_01B_EA_Fan_Status AND HEX_01B_EA_Filter_Healthy AND
                                    (HEX_01B_EA_Filter_DP > Filter_Alarm_SP), PT := Filter_Alarm_Delay);
HEX_01B_EA_Filter_Sensor_Timer(IN := NOT HEX_01B_EA_Filter_Healthy, PT := Sensor_Fault_Delay);
HEX_01B_EA_Dirty_Filter_Alarm := HEX_01B_EA_Filter_Dirty_Timer.Q;
HEX_01B_EA_Filter_Sensor_Fault := HEX_01B_EA_Filter_Sensor_Timer.Q;

// 12.5 Duct DP sensor fault (includes plausibility check from Block 5.3)
Duct_Sensor_Timer(IN := NOT Duct_DP_Healthy, PT := Sensor_Fault_Delay);
Duct_DP_Sensor_Fault := Duct_Sensor_Timer.Q;


(* =====================================================================
   BLOCK 13 - UNIT STATUS, UNIT FAULTS, TEMPERATURE ALARMS
   ===================================================================== *)
// 13.1 Running status
Unit_A_Running := Enable_Cmd AND HEX_01A_SA_Fan_Status AND HEX_01A_EA_Fan_Status;
Unit_B_Running := Enable_Cmd AND HEX_01B_SA_Fan_Status AND HEX_01B_EA_Fan_Status;
Unit_Running := Unit_A_Running AND Unit_B_Running;

// 13.2 Unit faults
Unit_A_Fault := HEX_01A_SA_Fan_Fault OR HEX_01A_EA_Fan_Fault OR Damper_Fault;
Unit_B_Fault := HEX_01B_SA_Fan_Fault OR HEX_01B_EA_Fan_Fault OR Damper_Fault;
Unit_Fault := Unit_A_Fault OR Unit_B_Fault OR Scaling_Config_Fault OR
              SA_Damper_Open_Limit_On_When_Closed OR EA_Damper_Open_Limit_On_When_Closed;

// 13.3 Common supply air temperature alarms
Temp_High_Timer(IN := (Unit_A_Running OR Unit_B_Running) AND (SA_Temp > Temp_High_SP),
                PT := Temp_Alarm_Delay);
Temp_Low_Timer(IN := (Unit_A_Running OR Unit_B_Running) AND (SA_Temp < Temp_Low_SP),
               PT := Temp_Alarm_Delay);
High_SA_Temp_Alarm := Temp_High_Timer.Q;
Low_SA_Temp_Alarm := Temp_Low_Timer.Q;


(* =====================================================================
   BLOCK 14 - BACnet READBACKS TO PCVUE (SCALED VALUES)
   Physical G_... / G0_... AI objects remain raw counts - never written.
   ===================================================================== *)
// 14.1 Filter DP - BACnet AVs, engineering units = Pa
HMI_HEX_01A_SA_Filter_DP.rPresentValue := HEX_01A_SA_Filter_DP;
HMI_HEX_01A_EA_Filter_DP.rPresentValue := HEX_01A_EA_Filter_DP;
HMI_HEX_01B_SA_Filter_DP.rPresentValue := HEX_01B_SA_Filter_DP;
HMI_HEX_01B_EA_Filter_DP.rPresentValue := HEX_01B_EA_Filter_DP;

// 14.2 Supply duct static pressure - BACnet AV, engineering units = Pa
HMI_G_HEX_01_SDP_AI.rPresentValue := Duct_DP;

// 14.3 Temperatures - NEW BACnet AVs, engineering units = degC
// (replaces writing back into G0_HEX_01_STemp_AI / G0_HEX_02_ETemp_AI)
HMI_HEX_01_STemp.rPresentValue := SA_Temp;
HMI_HEX_02_ETemp.rPresentValue := EA_Temp;


(* =====================================================================
   BLOCK 15 - BACnet FAULT OUTPUTS TO PCVUE
   ===================================================================== *)
// 15.1 Separate unit faults - BACnet Binary Values, read-only from PcVue
HMI_HEX_01A_UNIT_FAULT.xPresentValue := Unit_A_Fault;
HMI_HEX_01B_UNIT_FAULT.xPresentValue := Unit_B_Fault;

// 15.2 Existing common unit A/B fault
HEX_0G_1AB_UNIT_FAULT.xPresentValue := Unit_Fault;
