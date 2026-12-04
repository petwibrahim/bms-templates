(* =====================================================================
   TEMPLATE - COMMS ROOM DUTY / STANDBY DX FCUs (2 UNITS)
   Source project: FCU_0G_16 / FCU_0G_17.
   Paste the PROGRAM/VAR part into the declaration editor and everything
   after END_VAR into the implementation editor.
   Values marked "CONFIRM" are suggested starting values only - set them
   to the project requirements before download.
   ===================================================================== *)
PROGRAM PRG_COMMS_FCU
VAR RETAIN
    iDutyFCU             : INT := 16;     // duty selection survives restart
    xRotationSeen        : BOOL;          // stops an extra swap if restarted inside rotation window
END_VAR
VAR
    // --- Configuration ---
    rTempDivisor         : REAL := 10.0;      // CONFIRM - raw to degC
    rTempMin             : REAL := 5.0;       // CONFIRM - below = sensor fault (keep > 0)
    rTempMax             : REAL := 50.0;      // CONFIRM - above = sensor fault
    rHighTempOn          : REAL := 28.0;      // CONFIRM
    rHighTempOff         : REAL := 26.0;      // CONFIRM - must be below rHighTempOn
    tHighTempDelay       : TIME := T#10M;     // CONFIRM
    tOverlapTime         : TIME := T#5M;      // CONFIRM
    tProofTime           : TIME := T#30S;     // as existing project - never T#0S
    xHighTempAssistMode  : BOOL := TRUE;      // TRUE = assist, FALSE = transfer

    // --- Init / edges ---
    xInitDone            : BOOL;              // NOT RETAIN
    xResetFaults         : BOOL;
    rtReset              : R_TRIG;
    rtManualChangeover   : R_TRIG;

    // --- Inputs / temperature ---
    xScheduleOn          : BOOL;
    xWeeklyRotationOn    : BOOL;
    xFCU_0G_16Fault      : BOOL;
    xFCU_0G_17Fault      : BOOL;
    rCommsTemp           : REAL;
    xTempValid           : BOOL;
    xTempSensorFault     : BOOL;
    rCommsTempSP         : REAL;
    xHighTempAlarm       : BOOL;

    // --- Duty / changeover ---
    xRotateEdge          : BOOL;
    iOverlapFCU          : INT;
    tOverlap             : TP;
    xTempTransferDone    : BOOL;
    xFCU_0G_16StartFail  : BOOL;
    xFCU_0G_17StartFail  : BOOL;
    xFCU_0G_16Unavailable : BOOL;
    xFCU_0G_17Unavailable : BOOL;
    xBothFCUsUnavailable : BOOL;
    xDutyRunning         : BOOL;
    tHighTemp            : TON;
    xAssistActive        : BOOL;

    // --- Run / start / proving ---
    xRun_0G_16Req        : BOOL;
    xRun_0G_17Req        : BOOL;
    xStart_0G_16         : BOOL;
    xStart_0G_17         : BOOL;
    tProof_0G_16         : TON;
    tProof_0G_17         : TON;
END_VAR

// ======================= IMPLEMENTATION =======================
// ============================================================
// COMMS ROOM FCU_0G_16 / FCU_0G_17 — DUTY / STANDBY
// ============================================================
// Changes from previous revision:
//   - Section 0  : init block primes the manual changeover edge.
//   - Section 1  : leftover debug line "check := ..." removed.
//   - Section 19 : temperature sensor fault and high-temperature
//                  alarm published to PcVue (two new BVs).
// Declare xRotationSeen as RETAIN (same as iDutyFCU) so a
// restart during the weekly rotation window does not swap again.
// ============================================================


// ------------------------------------------------------------
// 0. INIT - FIRST SCAN ONLY
// Prime the changeover edge so a BV already TRUE at power-up
// does not cause a swap on the first scan.
// xInitDone must NOT be RETAIN.
// ------------------------------------------------------------

IF NOT xInitDone THEN
    rtManualChangeover(
        CLK := COMMS_CHANGE_OVER_BV.xPresentValue
    );
    xInitDone := TRUE;
END_IF;


// ------------------------------------------------------------
// 1. READ SCHEDULES AND PHYSICAL FAULTS
// ------------------------------------------------------------

xScheduleOn :=
    COMMS_Time_Schedule.IPresentValue.IBOOL.xValue;

xWeeklyRotationOn :=
    COMMS_Weekly_Rotation.IPresentValue.IBOOL.xValue;

xFCU_0G_16Fault :=
    FCU_0G_16_FAULT.xPresentValue;

xFCU_0G_17Fault :=
    FCU_0G_17_FAULT.xPresentValue;

// Correct an invalid retained duty selection.
IF (iDutyFCU <> 16) AND (iDutyFCU <> 17) THEN
    iDutyFCU := 16;
END_IF;


// ------------------------------------------------------------
// 2. READ ROOM TEMPERATURE
// Common room sensor, independent of the DX units.
// ------------------------------------------------------------

rCommsTemp :=
    FCU_0G_Temp_16.rPresentValue / rTempDivisor;

xTempValid :=
    (rCommsTemp >= rTempMin)
    AND (rCommsTemp <= rTempMax);

xTempSensorFault := NOT xTempValid;


// ------------------------------------------------------------
// 3. READ COOLING SETPOINT FROM PCVUE
//
// Set COMMS_TEMP_SP_AV default to the required setpoint.
// Actual FCU setpoint output mapping is still required.
// ------------------------------------------------------------

rCommsTempSP :=
    COMMS_TEMP_SP_AV.rPresentValue;


// ------------------------------------------------------------
// 4. HIGH-TEMPERATURE ALARM WITH HYSTERESIS
// ------------------------------------------------------------

IF NOT xTempValid THEN
    xHighTempAlarm := FALSE;

ELSIF rCommsTemp > rHighTempOn THEN
    xHighTempAlarm := TRUE;

ELSIF rCommsTemp < rHighTempOff THEN
    xHighTempAlarm := FALSE;
END_IF;


// ------------------------------------------------------------
// 5. FAULT RESET AND MANUAL CHANGEOVER EDGES
// ------------------------------------------------------------

xResetFaults :=
    COMMS_FCU_Reset.xPresentValue
    OR G_Resest_DI.xPresentValue;

rtReset(
    CLK := xResetFaults
);

rtManualChangeover(
    CLK := COMMS_CHANGE_OVER_BV.xPresentValue
);


// ------------------------------------------------------------
// 6. WEEKLY OR MANUAL DUTY CHANGEOVER
// ------------------------------------------------------------

xRotateEdge := FALSE;

// Weekly changeover: once per schedule activation.
IF NOT xWeeklyRotationOn THEN
    xRotationSeen := FALSE;

ELSIF NOT xRotationSeen THEN
    xRotateEdge := TRUE;
    xRotationSeen := TRUE;
END_IF;

// Simultaneous weekly/manual requests cause one swap.
IF rtManualChangeover.Q THEN
    xRotateEdge := TRUE;
END_IF;

// Store outgoing duty, then select the other unit.
IF xRotateEdge THEN
    iOverlapFCU := iDutyFCU;

    IF iDutyFCU = 16 THEN
        iDutyFCU := 17;
    ELSE
        iDutyFCU := 16;
    END_IF;
END_IF;


// ------------------------------------------------------------
// 7. CLEAR START-FAIL LOCKOUTS
// ------------------------------------------------------------

IF NOT xScheduleOn OR xRotateEdge OR rtReset.Q THEN
    xFCU_0G_16StartFail := FALSE;
    xFCU_0G_17StartFail := FALSE;
    xTempTransferDone := FALSE;
END_IF;


// ------------------------------------------------------------
// 8. FCU AVAILABILITY
// ------------------------------------------------------------

xFCU_0G_16Unavailable :=
    xFCU_0G_16Fault
    OR xFCU_0G_16StartFail;

xFCU_0G_17Unavailable :=
    xFCU_0G_17Fault
    OR xFCU_0G_17StartFail;

xBothFCUsUnavailable :=
    xScheduleOn
    AND xFCU_0G_16Unavailable
    AND xFCU_0G_17Unavailable;


// ------------------------------------------------------------
// 9. TRANSFER IF DUTY IS UNAVAILABLE
// No automatic return when the original unit recovers.
// ------------------------------------------------------------

IF (iDutyFCU = 16)
    AND xFCU_0G_16Unavailable
    AND NOT xFCU_0G_17Unavailable
THEN
    iDutyFCU := 17;
    xTempTransferDone := TRUE;

ELSIF (iDutyFCU = 17)
    AND xFCU_0G_17Unavailable
    AND NOT xFCU_0G_16Unavailable
THEN
    iDutyFCU := 16;
    xTempTransferDone := TRUE;
END_IF;


// ------------------------------------------------------------
// 10. DUTY RUN STATUS
// ------------------------------------------------------------

xDutyRunning :=
    (
        (iDutyFCU = 16)
        AND FCU_0G_16_DI_Status.xPresentValue
    )
    OR
    (
        (iDutyFCU = 17)
        AND FCU_0G_17_DI_Status.xPresentValue
    );


// ------------------------------------------------------------
// 11. HIGH-TEMPERATURE ASSIST OR DUTY TRANSFER
// ------------------------------------------------------------

IF xHighTempAssistMode THEN

    // Start available standby after sustained high
    // temperature with the duty unit proven running.
    tHighTemp(
        IN := xScheduleOn
            AND xHighTempAlarm
            AND xDutyRunning,
        PT := tHighTempDelay
    );

    IF tHighTemp.Q THEN
        xAssistActive := TRUE;
    END_IF;

    IF NOT xHighTempAlarm OR NOT xScheduleOn THEN
        xAssistActive := FALSE;
    END_IF;

ELSE

    // One temperature transfer per lockout reset.
    xAssistActive := FALSE;

    tHighTemp(
        IN := xScheduleOn
            AND xHighTempAlarm
            AND xDutyRunning
            AND NOT xTempTransferDone,
        PT := tHighTempDelay
    );

    IF tHighTemp.Q THEN

        IF (iDutyFCU = 16)
            AND NOT xFCU_0G_17Unavailable
        THEN
            iDutyFCU := 17;
            xTempTransferDone := TRUE;

        ELSIF (iDutyFCU = 17)
            AND NOT xFCU_0G_16Unavailable
        THEN
            iDutyFCU := 16;
            xTempTransferDone := TRUE;
        END_IF;

    END_IF;

END_IF;


// ------------------------------------------------------------
// 12. WEEKLY / MANUAL CHANGEOVER OVERLAP
// Additional presses do not restart an active TP.
// ------------------------------------------------------------

tOverlap(
    IN := xRotateEdge,
    PT := tOverlapTime
);


// ------------------------------------------------------------
// 13. RUN REQUESTS
// ------------------------------------------------------------

xRun_0G_16Req :=
    (iDutyFCU = 16)
    OR xAssistActive
    OR
    (
        tOverlap.Q
        AND (iOverlapFCU = 16)
    );

xRun_0G_17Req :=
    (iDutyFCU = 17)
    OR xAssistActive
    OR
    (
        tOverlap.Q
        AND (iOverlapFCU = 17)
    );


// ------------------------------------------------------------
// 14. START COMMANDS
//
// Existing fallback retained:
// If both units are unavailable, command a unit without
// physical fault, preferring the selected duty.
// A start-failed unit can therefore remain commanded ON.
// ------------------------------------------------------------

xStart_0G_16 :=
    xScheduleOn
    AND
    (
        (
            xRun_0G_16Req
            AND NOT xFCU_0G_16Unavailable
        )
        OR
        (
            xBothFCUsUnavailable
            AND NOT xFCU_0G_16Fault
            AND
            (
                (iDutyFCU = 16)
                OR xFCU_0G_17Fault
            )
        )
    );

xStart_0G_17 :=
    xScheduleOn
    AND
    (
        (
            xRun_0G_17Req
            AND NOT xFCU_0G_17Unavailable
        )
        OR
        (
            xBothFCUsUnavailable
            AND NOT xFCU_0G_17Fault
            AND
            (
                (iDutyFCU = 17)
                OR xFCU_0G_16Fault
            )
        )
    );


// ------------------------------------------------------------
// 15. WRITE FCU START OUTPUTS
// ------------------------------------------------------------

FCU_0G_16_DO_Start.xPresentValue :=
    xStart_0G_16;

FCU_0G_17_DO_Start.xPresentValue :=
    xStart_0G_17;


// ------------------------------------------------------------
// 16. START / RUN-STATUS PROVING
// Transfer occurs on the following scan.
// ------------------------------------------------------------

tProof_0G_16(
    IN := xStart_0G_16
        AND NOT FCU_0G_16_DI_Status.xPresentValue,
    PT := tProofTime
);

tProof_0G_17(
    IN := xStart_0G_17
        AND NOT FCU_0G_17_DI_Status.xPresentValue,
    PT := tProofTime
);

IF tProof_0G_16.Q THEN
    xFCU_0G_16StartFail := TRUE;
END_IF;

IF tProof_0G_17.Q THEN
    xFCU_0G_17StartFail := TRUE;
END_IF;


// ------------------------------------------------------------
// 17. PUBLISH DUTY UNIT TO PCVUE
// ------------------------------------------------------------

COMMS_DUTY_UNIT_AV.rPresentValue :=
    INT_TO_REAL(iDutyFCU);


// ------------------------------------------------------------
// 18. PUBLISH COMBINED UNIT FAULT TO PCVUE
// ------------------------------------------------------------

COMMS_UNIT_FAULT_BV.xPresentValue :=
    xFCU_0G_16Fault
    OR xFCU_0G_17Fault
    OR xFCU_0G_16StartFail
    OR xFCU_0G_17StartFail;


// ------------------------------------------------------------
// 19. PUBLISH ROOM TEMPERATURE ALARMS TO PCVUE (NEW)
// Create both as BACnet Binary Values, read-only from PcVue.
// A sensor fault disables high-temperature assist/transfer,
// so it must be alarmed separately.
// ------------------------------------------------------------

COMMS_TEMP_SENSOR_FAULT_BV.xPresentValue :=
    xTempSensorFault;

COMMS_HIGH_TEMP_ALARM_BV.xPresentValue :=
    xHighTempAlarm;
