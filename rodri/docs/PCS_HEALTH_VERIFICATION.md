# PCS Health Verification Baseline

## What this campaign demonstrates

The active target is the receive PCS health behavior integrated in the
`taxi_eth_phy_10g` top. The campaign answers whether the receiver:

- acquires and loses block lock at the expected sync-header boundaries
- requests SERDES bitslip after loss of synchronization
- asserts and clears High BER under invalid and clean sync-header windows
- reports the receive link as operational only after sustained healthy input
- requests SERDES recovery after persistent unhealthy input
- returns to locked, low-BER, operational status after clean traffic resumes

This is a focused Clause 49 PCS health campaign, not a complete PHY/MAC
verification or IEEE 802.3 certification.

## Structure

```text
Scenario test selection
          |
          v
pcs_health_env
   |         |          |
   v         v          v
 Header    Data      Health
 Driver   Driver     Monitor
      \      |       /
       \     v      /
       taxi_eth_phy_10g
```

There is one `taxi_eth_phy_10g` instance in the environment. The two RX
stimulus agents and the status monitor are each instantiated once. Scenario
tasks drive the environment; they do not create another DUT or copy its
connections.

## Agent audit

| Agent | Classification | Technical justification |
|---|---|---|
| `serdes_rx_header_driver.sv` | NECESARIO | Produces legal, invalid, and invalid-cycle-gated sync headers for lock, BER, and loss-of-link scenarios. |
| `serdes_rx_data_driver.sv` | NECESARIO | Drives data/header blocks and valid gating at the SERDES RX boundary of the integrated DUT. |
| `rx_status_monitor.sv` | NECESARIO | Counts lock acquire/loss, bitslip pulses, bad blocks, sequence errors, High BER, link transitions, and reset requests. |
| `xgmii_rx_monitor.sv` | REDUNDANTE para el alcance activo | Captures decoded XGMII words and per-cycle errors; the campaign only needs link-health event metrics. Retained in the legacy archive for decoder diagnostics. |
| `xgmii_tx_driver.sv` | ARCHIVAR | Stimulates the PCS transmit path, which is not part of this receive-health campaign. |
| `serdes_tx_monitor.sv` | ARCHIVAR | Observes SERDES TX output; it provides no evidence for the selected RX health functions. |
| `prbs31_agent.sv` | ARCHIVAR | Supports PRBS pattern tests, which are outside the current Block Lock/BER/Link Health scope. |
| `axi_frame_driver.sv` | ARCHIVAR | MAC AXI-Stream stimulus, unrelated to PCS health. |
| `mac_frame_pkg.sv` | ARCHIVAR | MAC frame/FCS reference functionality, unrelated to PCS health. |
| `mac_frame_scoreboard.sv` | ARCHIVAR | MAC packet scoreboard, unrelated to PCS health. |
| `xgmii_frame_monitor.sv` | ARCHIVAR | MAC XGMII frame reconstruction, unrelated to PCS health. |

Only the three agents classified NECESARIO remain in the active `agents/`
directory. The unused health-adjacent XGMII monitor and other historical
assets are preserved under `rodri/archive/`.

## Functional tests and evidence

| Test | Stimulus | Expected result | Current evidence |
|---|---|---|---|
| PCS Lock Validation | 63 then 1 valid sync headers; 16 invalid headers; resume valid headers. | No early lock; lock on the 64th valid header; lock loss and bitslip on the invalid run; lock reacquired after alignment and valid headers return. | PASS. Two lock acquisitions, one lock loss, and one bitslip request recorded. |
| PCS Error Rate Validation | Sustained invalid sync headers spanning complete short BER windows, then clean valid headers. | High BER asserts during the invalid interval and clears after clean windows. | PASS. One High BER assertion recorded; High BER cleared after recovery traffic. |
| PCS Link Health Validation | Establish lock and sustained valid control headers, then maintain invalid sync headers. | Link status reaches UP, falls when synchronization is lost, and watchdog issues a reset request during persistent failure. | PASS. One status-up event, one status-down event, and one reset request recorded. |
| PCS Health Verification | Nominal operation, sustained sync degradation, fault persistence, and clean recovery. | Nominal: lock/status UP and High BER clear. Degraded: lock lost, bitslip event, High BER, status DOWN. Persistent fault: reset request. Recovery: lock/status return and High BER clears. | PASS. Final lock/status UP, High BER clear, 33 bitslip events and one reset request observed. |

Command:

```powershell
.\rodri\tests_eth_phy\run_pcs_health.ps1
```

All tests use the full `taxi_eth_phy_10g` top with one shared environment.

## Test configuration and interpretation

- `DATA_W=64`, `RX_GBX_IF_EN=1`, `SCRAMBLER_DISABLE=1`,
  `PRBS31_EN=0`, and no RX SERDES pipeline.
- `COUNT_125US=16` is a deliberate simulation acceleration. Assertions target
  the RTL's count/window behavior; they do not prove that the configured
  hardware timing equals 125 us.
- Valid control sync headers are used for healthy-link/watchdog windows.
  Invalid `00`/`11` sync headers model sustained sync degradation.
- Bitslip is a pulse. Its occurrence is established by `bitslip_count`, not
  by sampling the level after a long error burst.
- `rx_high_ber` is currently an unused input to the watchdog RTL. This
  campaign verifies that sustained loss of lock/no control sync causes a reset
  request; it does not claim that High BER alone triggers one.
- Bad-block and sequence-error event counters are retained for health
  diagnostics, but this initial campaign does not inject exhaustive decoder
  error classes.

## IEEE 802.3 Clause 49 traceability

| Clause area | Related test evidence | Scope caveat |
|---|---|---|
| 64b/66b sync-header validity and block synchronization | PCS Lock Validation; PCS Health Verification | Directed sync-header sequences only; exact detailed subclause references must be checked against the adopted edition. |
| Loss of synchronization and alignment recovery / bitslip | PCS Lock Validation; PCS Health Verification | Models the SERDES bitslip request at the DUT boundary; does not model a vendor transceiver's physical bit-slip implementation. |
| High BER indication | PCS Error Rate Validation; PCS Health Verification | Exercises invalid sync-header threshold/window behavior with an accelerated simulation count. |
| Link health and reset request | PCS Link Health Validation; PCS Health Verification | Watchdog/status behavior is implementation-specific; it is not asserted as a standalone Clause 49 normative requirement. |

## Archived verification

Previous MAC packet tests, TX datapath tests, PRBS31 tests, gearbox checks,
pipeline tests, standalone block-level health tests, old runners, and the
previous broad PHY/MAC plans are preserved under `rodri/archive/`. They are not
part of the active PCS health campaign. See
[archive/README.md](../archive/README.md) for per-asset disposition.
