# DDR5 Command and Timing Checker VIP

A UVM 1.2 verification component for the command bus of DDR5 memory. It decodes the commands on the CA pins, follows the state of 32 banks, and reports commands that break a bank state or timing rule.

This is a part of a DDR5 VIP, not a complete one. It covers the commands for normal operation of one 16Gb x8 device. Data pins, mode registers, initialization, training and power-down are not covered.

## What Is Checked

| Area | Rules |
|---|---|
| Bank state | ACT to an open bank, RD or WR to a closed bank, refresh of an open bank |
| Row timing | tRCD, tRP, tRAS, tRC, tRRD_S, tRRD_L, tFAW |
| Column timing | tCCD_S, tCCD_L, tCCD_L_WR, read to write, tWTR_S, tWTR_L |
| Precharge | tRTP, tWR, tPPD, automatic precharge of RDA and WRA |
| Refresh | tRFC, tRFCsb, tREFSBRD, longest time without refresh |
| Pins | Unknown values, reset level, command codes, second clock of a command |

Commands: ACT, RD, RDA, WR, WRA, PREpb, PREsb, PREab, REFsb and REFab. Speeds: DDR5-4800, 5600 and 6400.

The [verification plan](docs/VERIFICATION_PLAN.md) lists every rule with its value and its test.

## Architecture

```text
ddr5_*_test
  sequences -> plan (places each command on the time axis)
  ddr5_env
    ddr5_agent
      sequencer -> driver -> ddr5_if (CK, CS_n, CA[13:0])
      monitor  <------------ ddr5_if
        +-> timing checker -> coverage
                 |
    scoreboard <-+   compares with the reference model and the plan
  ddr5_sva
```

- The checker keeps the time of past commands and looks back from each new one.
- The reference model describes the same rules the other way round: each command moves the earliest legal time of the next ones.
- The scoreboard compares both for every command, so the checker itself is verified.
- In passive mode the agent only watches the bus, to check the commands of a real memory controller.

## Files

```text
vip/     interface, command item, driver, monitor, timing checker, coverage, agent
env/     reference model, plan, scoreboard, environment
seq/     sequences: legal traffic, timing limits, bank state, random
tests/   base test and five tests
tb/      tb_top.sv, ddr5_sva.sv
sim/     filelist.f, run_xrun.sh, eda_testbench.sv
docs/    VERIFICATION_PLAN.md
```

## Tests

| Test | Purpose |
|---|---|
| `ddr5_traffic_test` | Legal traffic, all pairs of commands, random legal commands; nothing may be reported |
| `ddr5_limit_test` | Each timing rule exactly at the limit and one clock below |
| `ddr5_state_test` | Commands that do not fit the bank state, postponed refresh |
| `ddr5_random_test` | Random commands, a part of them too early, number set by `+NUM_ITEMS=<n>` (5000) |
| `ddr5_full_test` | All of the above in one run (default) |

## Run

With Cadence Xcelium:

```bash
cd sim
bash run_xrun.sh full 1 4800
```

On EDA Playground: select UVM 1.2 and Xcelium, paste `sim/eda_testbench.sv` into `testbench.sv`, upload the other `.sv` and `.svh` files as tabs, and use the run options `-access +rw -coverage functional +UVM_TESTNAME=ddr5_full_test +SPEED=4800`.

## Results

Cadence Xcelium 25.03 on EDA Playground, December 31, 2026:

| Test | Speed | Seeds | Commands per run | UVM errors | Functional coverage |
|---|---:|---|---:|---:|---:|
| full | 4800 | 1, 2, 3 | about 11600 | 0 | 100% |
| full | 5600 | 1, 2, 3 | about 11600 | 0 | 100% |
| full | 6400 | 1, 2, 3 | about 11600 | 0 | 100% |
| random, 40000 items | 4800 | 7 | 40902 | 0 | 100%, except bank state (66.7%) |

In each full run, 53 commands break a planned rule and about 700 random commands come too early. The other tests also passed alone. The random test does not send commands in the wrong bank state.

### Injected Faults

Fourteen faults were put into a copy of the checker, one at a time. The full test failed for each one.

| # | Fault in the checker | First found by |
|---:|---|---|
| 1 | A command at the limit is reported | Reference model |
| 2 | One clock too early is accepted | Reference model, limit test |
| 3 | tCCD_L replaced by tCCD_S | Reference model, limit test |
| 4 | tFAW counts three activates | Reference model |
| 5 | Automatic precharge ignores tRAS | Limit test |
| 6 | Automatic precharge ignores tWR | Reference model, limit test |
| 7 | REFsb recorded for one bank group only | Reference model, limit test |
| 8 | Read to write checked in one bank group only | Reference model, limit test |
| 9 | Burst length missing in tWR | Reference model, limit test |
| 10 | RDA leaves the bank open | Reference model |
| 11 | A second precharge shortens tRP | Reference model, limit test |
| 12 | One REFsb counts as a complete refresh | State test |
| 13 | tWR not checked for RDA | Reference model, limit test |
| 14 | tWTR_S replaced by tWTR_L | Reference model |

Fault 12 was missed at first. A test with an incomplete round of REFsb was added to find it.

## Sources of the Rules

The JEDEC standard JESD79-5 has to be bought and was not used directly. The rules and values come from open sources:

- Timing rules and values: [Ramulator 2](https://github.com/CMU-SAFARI/ramulator2), which refers to tables of JESD79-5C.
- Command codes: [LiteDRAM](https://github.com/antmicro/litedram/tree/ddr5-support) and the command table in [DDR5 SDRAM](https://en.wikipedia.org/wiki/DDR5_SDRAM) on Wikipedia.

Before use in a real project, compare `vip/ddr5_cfg.svh` with the data sheet of the memory device.
