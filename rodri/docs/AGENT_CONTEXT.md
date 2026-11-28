# PCS Health Verification Context

## Project objective

This verification project evaluates the receive health and recovery behavior of
the `taxi_eth_phy_10g` PCS/PHY RTL, with the active test scope constrained to
the 10GBASE-R receive PCS health functions:

- block-lock acquisition and loss
- SERDES bitslip requests
- High BER assertion and clearing
- receive link status
- watchdog reset requests
- recovery to a healthy locked link

The goal is evidence for nominal, degraded, failure, and recovery behavior. The
simulation is not a complete PHY qualification and does not claim exhaustive
IEEE 802.3 compliance.

## DUT boundary

- Top: `taxi_eth_phy_10g` in `src/eth/rtl/taxi_eth_phy_10g.sv`
- Active test configuration: 64-bit datapath, RX gearbox-valid gating enabled,
  scrambler disabled, PRBS31 disabled, no SERDES pipeline, short
  `COUNT_125US=16` simulation window.
- The testbench observes the top-level `rx_block_lock`, `rx_high_ber`,
  `rx_status`, `serdes_rx_bitslip`, and `serdes_rx_reset_req` outputs, as well
  as decoder bad-block and sequence-error status.
- TX/XGMII packet generation, PCS encoding, PRBS, gearbox, and MAC behavior are
  outside the active verification scope.

## Active verification architecture

`tests_eth_phy/tb_pcs_health.sv` selects a scenario. It instantiates one
`pcs_health_env`, which owns the single DUT instance and one instance of each
retained agent:

1. `serdes_rx_header_driver` — valid/invalid sync-header stimulus.
2. `serdes_rx_data_driver` — SERDES data/header block stimulus.
3. `rx_status_monitor` — counts lock, bitslip, BER, link-status, and reset
   request events.

The tests are selected with `+TEST=pcs_lock_validation`,
`+TEST=pcs_error_rate_validation`, `+TEST=pcs_link_health_validation`, or
`+TEST=pcs_health_verification`.

## Required execution

From the repository root:

```powershell
.\rodri\tests_eth_phy\run_pcs_health.ps1
```

The runner compiles the shared environment once and runs the four directed
scenarios. Existing tests and agents that do not contribute directly to these
health questions are preserved under `rodri/archive/` and are excluded from
the active run.

## Interpretation and known limitations

- `COUNT_125US=16` shortens the implementation's monitoring windows for
  simulation. It verifies threshold and state behavior, not physical 125 us
  timing.
- `serdes_rx_bitslip` is a pulse; tests use the monitor's event counter rather
  than requiring the pulse to be high at the end of a long fault interval.
- In the current RTL, the watchdog does not consume its `rx_high_ber` input.
  A reset request is therefore verified under persistent loss of lock / lack
  of valid control sync headers, not attributed to High BER alone.
- Clause 49 traceability is limited to observed PCS functions and is
  edition-sensitive. Do not interpret these tests as complete standards
  certification.
