# BMS Controller Templates - CODESYS / WAGO BACnet

Reviewed and fixed 04-Dec-2026. Each `.st` file is a complete POU:
the `PROGRAM ... END_VAR` part goes in the declaration editor, everything
after the `IMPLEMENTATION` marker goes in the implementation editor.

| File | What it is |
|---|---|
| `HEX_ERV_Template.st` | HEX/ERV pair (unit A + B), common dampers, 4 fans, 4 filters, duct pressure PID |
| `AfterHours_Zone_Template.st` | After-hours push button for one FCU zone (one PROGRAM per zone) |
| `COMMS_Duty_Standby_Template.st` | Comms room duty/standby DX FCUs with rotation, assist/transfer, overlap |
| `TEF_Occupancy_Template.st` | Exhaust fan, schedule + motion off-delay, start/stop proving |
| `GVL_Template.st` | Shared after-hours flags |

## Reusing on a new controller

1. Import the POUs, then find/replace the object prefixes below to the new tags.
2. Create every BACnet object listed for that template.
3. Work through the commissioning checks.

---

## HEX_ERV_Template.st

**Prefixes to replace:** `HEX_0G_01AB_`, `HEX_0G_1AB_`, `RF_HEX_G_01*`, `L1_HEX_G_01_*`,
`G_HEX_01*`, `G0_HEX_0*`, `HMI_HEX_01*`, `HMI_G_HEX_01_SDP_AI`, `G_Resest_DI`.

**BACnet objects**

| Object | Type | Units | Notes |
|---|---|---|---|
| `HEX_0G_01AB_SELECTOR` | MSV | - | 1 OFF / 2 AUTO / 3 MANUAL |
| `HEX_0G_1AB_TIME_SCHEDULE` | Schedule | - | |
| `HEX_0G_01AB_DP_SP` | AV | pascals | Relinquish default 150 |
| `HEX_0G_01AB_HMI_RESET` | BV | - | PcVue button must pulse |
| `HMI_G_HEX_01_SDP_AI` | AV | pascals | Scaled duct DP |
| `HMI_HEX_01A/01B_SA/EA_Filter_DP` (x4) | AV | pascals | Scaled filter DP |
| `HMI_HEX_01_STemp`, `HMI_HEX_02_ETemp` | AV | degrees-Celsius | Scaled temps - point PcVue here, not at G0_..._AI |
| `HMI_HEX_01A_UNIT_FAULT`, `HMI_HEX_01B_UNIT_FAULT` | BV | - | Read-only |
| `HEX_0G_1AB_UNIT_FAULT` | BV | - | Common fault |

Physical `G_..._AI` / `G0_..._AI` objects stay raw counts and are never written.

**Behaviour to remember**
- PID controls only when `Enable_Cmd AND Auto_Mode AND Duct_DP_Healthy`; otherwise manual / fallback / 0.
- Duct DP < `Duct_DP_Low_Limit` (10 Pa) for 60 s with both SA fans proven = sensor unhealthy, fans to fallback.
- Fan faults are alarm-only (speed reference not removed); all four fans share one speed reference.
- To run on after-hours: `Run_Request := <schedule> OR GVL.G_AH_Active_n;` in the AUTO branch.

**Not yet published** (add BVs if PcVue needs them): dirty filter x4, filter sensor fault x4,
duct sensor fault, high/low SA temp, `Unit_Running`.

---

## AfterHours_Zone_Template.st

One PROGRAM per zone. For zone n change: `G_AH_Active_1` -> `G_AH_Active_n`, switch DI,
HMI BV, `G*_AH_Duration_AV`, `G*_AH_Remaining`, status light DO, FCU lines.

**BACnet objects**

| Object | Type | Units | Notes |
|---|---|---|---|
| `G_AFS_HMI` / `G2_AFS_HMI` | BV | - | PcVue button must pulse |
| `G_AH_Duration_AV` / `G2_...` | AV | minutes | Reseeded to 120 on restart |
| `G_AH_Remaining` / `G2_...` | AV | minutes | Countdown |
| `FCU_G_xx_TIME_SCHEDULE` | Schedule | - | One per FCU |

**Behaviour to remember**
- FCU start = schedule OR after-hours, written by the PLC only. PcVue edits the schedules
  but must not write the gateway start points (two writers = last write wins).
- Edge detector is primed on first scan, so a TRUE input at power-up does not start after-hours.

---

## COMMS_Duty_Standby_Template.st

**Prefixes to replace:** `FCU_0G_16*`, `FCU_0G_17*`, `COMMS_*`, `G_Resest_DI`.
Duty numbers 16/17 are hard-coded in the logic - replace them too.

**BACnet objects**

| Object | Type | Notes |
|---|---|---|
| `COMMS_Time_Schedule`, `COMMS_Weekly_Rotation` | Schedule | Keep rotation window short |
| `COMMS_TEMP_SP_AV` | AV, degrees-Celsius | Read only - not yet sent to FCUs |
| `COMMS_FCU_Reset`, `COMMS_CHANGE_OVER_BV` | BV | PcVue buttons must pulse |
| `COMMS_DUTY_UNIT_AV` | AV | 16 / 17 |
| `COMMS_UNIT_FAULT_BV` | BV | Physical + start-fail faults |
| `COMMS_TEMP_SENSOR_FAULT_BV`, `COMMS_HIGH_TEMP_ALARM_BV` | BV | Read-only |

**Behaviour to remember**
- `xHighTempAssistMode` is a fixed setting from the declaration: TRUE = assist, FALSE = transfer.
- A temperature sensor fault disables the high-temp alarm, so it is alarmed separately.
- `iDutyFCU` and `xRotationSeen` are RETAIN; `xInitDone` is not.
- Values marked CONFIRM in the declaration are suggested starting values - set them per project.

---

## TEF_Occupancy_Template.st

**Prefixes to replace:** `L1_TEF_RF_01_`, `T_L1_TEF_RF_01_`, `RF_TEF_01_`, `TEF_RF_01_`,
`G_TEF_01_DI_MS`, `L1_Resest_DI`.

**BACnet objects**

| Object | Type | Notes |
|---|---|---|
| `TEF_RF_01_Selector_MS` | MSV | 1 AUTO / 2 OFF / 3 MANUAL (differs from HEX order) |
| `L1_TEF_RF_01_Time_Schedule` | Schedule | |
| `L1_TEF_RF_01_HMI_Reset` | BV | PcVue button must pulse |
| `RF_TEF_01_Fault` | BV | Combined fault, read-only |

**Behaviour to remember**
- Auto: runs on motion while scheduled, stops `Motion_Off_Delay` (10 min) after motion is lost.
- At schedule start with no motion it runs for one delay period.
- Faults are alarm-only - the fan stays commanded.
- Reset is edge-triggered and restarts the prove timers.

---

## Commissioning checks (all templates)

- [ ] Every PcVue reset / changeover / after-hours button pulses (TRUE then FALSE).
- [ ] Init flags (`G_AH_InitDone`, `xInitDone`) are not RETAIN.
- [ ] No timer preset left at `T#0S` (especially `tProofTime`).
- [ ] Each gateway / output point has exactly one writer.
- [ ] Global flags declared once, in the GVL only.
- [ ] PID gain: `PID_Kp = 3276.7` is a 10 Pa proportional band - expect to reduce.
- [ ] Confirm `G_Resest_DI` object name spelling.
