// ======================================================================
//                 PCS TX FUNCTIONAL TESTBENCH
// ======================================================================
// Validar el correcto funcionamiento de transmision (TX) de la PCS Ethernet 10G.
//
// Entrada:
//     XGMII TX
//
// Salidas observadas:
//     serdes_tx_data
//     serdes_tx_hdr
//     tx_bad_block
//
// FUNCIONALIDADES VERIFICADAS
// ----------------------------------------------------------------------
// [T02] 64b/66b Data Block Encoding
// [T03] Control Blocks
// [T04] Frames & Payload
// [T05] Invalid XGMII Input
//
// FUNCIONALIDADES COMPLEMENTARIAS
// ----------------------------------------------------------------------
// [M05] PRBS31 TX/RX
// [P01] PRBS TX Nominal
// [P02] PRBS RX Nominal
// [P03] PRBS Error Injection
// [P04] PRBS Control & Reset
// [P05] PRBS Width & Valid
//
// mediante la utilizacion del entorno pcs_env.
// ======================================================================