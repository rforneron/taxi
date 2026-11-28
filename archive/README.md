# Verification Archive

This directory preserves verification work that is not part of the active
10GBASE-R PCS health scope. Archived content is not compiled by the active
`tests_eth_phy/run_pcs_health.ps1` runner.

## Legacy PHY assets

- `legacy_phy/agents/`: PRBS31, TX-side, and XGMII datapath agents. These
  support transmitter/datapath validation, not the current receive health
  campaign.
- `legacy_phy/tests/`:
  - `tb_rx_frame_sync.sv`, `tb_rx_ber_mon.sv`, and `tb_rx_watchdog.sv` tested
    individual leaf blocks with separate DUTs or synthetic inputs. Their health
    objectives are superseded by the integrated top-level scenarios.
  - `tb_phy_reset.sv` included independent TX/RX reset and TX activity; it is
    not a current functional-health test.
  - `tb_eth_phy_10g_data.sv`, `tb_phy_configs.sv`, `tb_phy_rx_extended.sv`, and
    `tb_phy_tx_gbx.sv` focus packet datapath, configuration, pipeline, or
    gearbox behavior.
  - `tb_phy_prbs31.sv`, `tb_phy_prbs_loopback.sv`, and
    `tb_phy_prbs_width.sv` focus PRBS31 generation/checking and are outside the
    active scope.
- `legacy_phy/scripts/`: runners for the preceding tests, superseded by the
  single PCS health runner.

## Legacy MAC assets

- `legacy_mac/agents/` and `legacy_mac/tests/`: AXI/XGMII MAC packet stimulus,
  frame/FCS models, scoreboard, and the initial MAC smoke tests. The active
  project scope is the PHY receive PCS, not the MAC.

## Legacy documents

- `legacy_docs/`: the previous MAC overview, MAC plan, broad PHY plan, prior
  PHY overview, and pre-refocus project journal.
- These documents remain available as history and must not be interpreted as
  active scope or current verification status.

## Agent disposition

| Classification | Agents |
|---|---|
| NECESARIOS | `serdes_rx_header_driver`, `serdes_rx_data_driver`, `rx_status_monitor` |
| REDUNDANTE para alcance activo | `xgmii_rx_monitor`; its per-cycle capture is not needed for the health-event evidence collected by `rx_status_monitor`. |
| ARCHIVADOS | `xgmii_tx_driver`, `serdes_tx_monitor`, `prbs31_agent`, `axi_frame_driver`, `mac_frame_pkg`, `mac_frame_scoreboard`, `xgmii_frame_monitor` |
| ELIMINADOS permanentemente | None; superseded behavior was removed from the active tree and preserved here. |
