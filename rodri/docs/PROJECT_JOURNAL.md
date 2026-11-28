# Project Journal — PCS Health Verification

## 2026-11-27 — PCS health refocus

Refocused active verification of `taxi_eth_phy_10g` on receive PCS health:
Block Lock, Loss of Lock, bitslip, High BER, link status, recovery, and reset
request.

- Added one `pcs_health_env` containing one DUT and one instance each of the
  retained RX header driver, RX data driver, and health status monitor.
- Replaced independent leaf-level health testing in the active runner with
  four functional scenarios: lock, error rate, link health, and an integrated
  PCS health campaign.
- Archived previous PHY/MAC agents, tests, runners, documents, and broader test
  plans that do not contribute to the active scope.
- Removed the PRBS error-count delta counter from the active health monitor;
  PRBS is disabled for this campaign.
- Added `docs/AGENT_CONTEXT.md` and `docs/PCS_HEALTH_VERIFICATION.md` to define
  scope, architecture, agent disposition, test evidence, Clause 49 mapping, and
  known limitations.

Validation command:

```powershell
.\rodri\tests_eth_phy\run_pcs_health.ps1
```

Result: all four directed scenarios passed with Verilator 5.032. The integrated
campaign observed nominal lock/status, loss of synchronization, bitslip,
High BER, a watchdog reset request, and recovery to lock/status UP with High
BER clear.

Limitations: the simulation accelerates the monitor window with
`COUNT_125US=16`; the watchdog's `rx_high_ber` input is currently unused by its
RTL logic; error-class injection and real-time 125 us timing remain outside
this baseline.

Earlier project work is retained in
[`archive/legacy_docs/PROJECT_JOURNAL_PRE_HEALTH.md`](../archive/legacy_docs/PROJECT_JOURNAL_PRE_HEALTH.md)
for historical traceability only.
