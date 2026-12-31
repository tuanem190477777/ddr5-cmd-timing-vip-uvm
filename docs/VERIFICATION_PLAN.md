# Verification Plan

Unit under test: `ddr5_timing_checker`, the part of the VIP that decides if a DDR5 command is legal. A checker can fail in two ways, and both are tested: it can miss a broken rule, or report one that is not broken.

## Scope

| Area | Status |
|---|---|
| ACT, RD, RDA, WR, WRA, PREpb, PREsb, PREab, REFsb, REFab | Verified |
| One rank, 16Gb x8 device, 32 banks, 16-beat burst | Verified |
| DDR5-4800, 5600 and 6400, "B" speed bins | Verified |
| Data pins, DQS, ECC, CRC | Not covered |
| Mode registers, initialization, training, ZQ calibration | Not covered |
| Power-down, self-refresh, refresh management (RFM) | Not covered |
| x4 and x16 devices, several ranks, speeds above 6400 | Not covered |

## Rules

Times are counted from the last clock of a command to the last clock of the next one. Values are clocks at 4800 / 5600 / 6400 MT/s.

| Rule | Meaning | Clocks | Tested in `ddr5_limit_seq` |
|---|---|---|---|
| `R_RCD` | ACT to RD or WR, same bank | 39 / 45 / 52 | `row_rules` |
| `R_RP` | Precharge to ACT or refresh | 39 / 45 / 52 | `row_rules`, `precharge_rules`, `refresh_rules` |
| `R_RAS` | ACT to precharge | 77 / 90 / 103 | `row_rules` |
| `R_RC` | ACT to ACT, same bank | 116 / 135 / 155 | `row_rules`, `precharge_rules` |
| `R_RRD_S` | ACT to ACT, other bank group | 8 / 8 / 8 | `row_rules` |
| `R_RRD_L` | ACT to ACT, same bank group | 12 / 14 / 16 | `row_rules`, `refresh_rules` |
| `R_FAW` | Window of four activates | 32 / 32 / 32 | `row_rules` |
| `R_CCD_S` | RD to RD or WR to WR, other bank group | 8 / 8 / 8 | `column_rules` |
| `R_CCD_L` | RD to RD, same bank group | 12 / 14 / 16 | `column_rules` |
| `R_CCD_L_WR` | WR to WR, same bank group | 24 / 28 / 32 | `column_rules` |
| `R_RTW` | RD to WR | 14 / 16 / 16 | `column_rules` |
| `R_WTR_S` | End of write data to RD, other bank group | 6 / 7 / 8 | `column_rules` |
| `R_WTR_L` | End of write data to RD, same bank group | 24 / 28 / 32 | `column_rules` |
| `R_RTP` | RD to precharge | 18 / 21 / 24 | `precharge_rules` |
| `R_WR` | End of write data to precharge | 72 / 84 / 96 | `column_rules`, `precharge_rules` |
| `R_PPD` | Precharge to precharge | 2 / 2 / 2 | `precharge_rules` |
| `R_RFC` | REFab to any command | 708 / 824 / 943 | `refresh_rules` |
| `R_RFCSB` | REFsb to the same bank, or to a refresh | 312 / 364 / 416 | `refresh_rules` |
| `R_REFSBRD` | REFsb to ACT of another bank | 72 / 84 / 96 | `refresh_rules` |

| Rule | Meaning | Tested in `ddr5_state_seq` |
|---|---|---|
| `R_ACT_OPEN` | ACT to a bank with an open row | yes |
| `R_RDWR_CLOSED` | RD or WR to a closed bank, also after RDA and WRA | yes |
| `R_REF_OPEN` | Refresh of a bank with an open row | REFab and REFsb |
| `R_REFI` | More than five tREFI without refresh | at the limit, one clock above, and after an incomplete round of REFsb |

## Method

1. **Limits.** Each scenario of `ddr5_limit_seq` runs twice. The last command comes exactly at the minimum distance, and nothing may be reported. Then it comes one clock earlier, and exactly the named rule must be reported.
2. **Second model.** `ddr5_ref_model` describes the same rules in a different way: it moves the earliest legal time forward after each command, while the checker looks back at past commands. The scoreboard compares both for every command.
3. **Random.** Commands go to random banks, most of them as early as possible. In a second run, a part of them is sent one to six clocks too early.
4. **Legal traffic.** Opening, access, automatic precharge, same-bank refresh, and every pair of bank commands. Nothing may be reported.
5. **Fault injection.** Faults are put into the checker; the test must fail for each one.

Two limits cannot be reached alone with these values, because tRC = tRAS + tRP and tFAW = 4 x tRRD_S. There the smaller rule is broken first, as a planned step, so that the larger one is seen alone.

## Checks

| Name in the log | What is compared |
|---|---|
| `SCB_STATE` | Bank state verdict of the checker against the reference model |
| `SCB_TIME` | Timing verdict of the checker against the reference model |
| `SCB_RULE` | Reported rules against the rules planned by the test |
| `SCB_PLAN` | A command planned as too early must really be too early |
| `SCB_COUNT` | Every command sent was checked |
| `SVA_DDR5` | Unknown values, reset level, second clock of a command, command codes |

## Coverage

| Group | Content |
|---|---|
| `cg_cmd` | Every command; ACT, read, write and precharge of each of the 32 banks |
| `cg_pair` | Every two bank commands in a row, for the same bank, same group and other group |
| `cg_margin` | Every timing rule at the limit, one clock below, and above |
| `cg_state` | Every state rule kept and broken |

## Known Limits

- Both models take their numbers from the same `ddr5_cfg`. A wrong number there is not found by the scoreboard, so the numbers are compared with an outside source (see the README).
- Both models were written from the same understanding of the rules.
