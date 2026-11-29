`timescale 1ns / 1ps
`default_nettype none

module eth_phy_env #(
    parameter integer DATA_W = 64,
    parameter integer COUNT_125US = 16
) (
    input logic clk,
    input logic rst,

    output logic rx_bad_block,
    output logic rx_sequence_error,
    output logic rx_block_lock,
    output logic rx_high_ber,
    output logic rx_status,
    output logic serdes_rx_bitslip,
    output logic serdes_rx_reset_req,

    output logic [31:0]     lock_acquire_count,     
    output logic [31:0]     lock_loss_count,        
    output logic [31:0]     bitslip_count,          
    output logic [31:0]     bad_block_count,        
    output logic [31:0]     sequence_error_count,   
    output logic [31:0]     high_ber_assert_count,  
    output logic [31:0]     rx_status_up_count,     
    output logic [31:0]     rx_status_down_count,   
    output logic [31:0]     reset_request_count     
);


// ===========================================================
//                   PARAMETROS LOCALES
// ===========================================================
    localparam integer CTRL_W = DATA_W / 8;
    localparam integer MAX_SAMPLES = 512;

// ===========================================================
//                 SEÑALES RX INTERNAS
// ===========================================================

    // Seleccion de Sync Header
    logic use_header_driver = 1'b0;

    // Salida Data Driver
    logic [DATA_W-1:0] data_driver_data;
    logic              data_driver_valid;
    logic [1:0]        data_driver_header;
    logic              data_driver_header_valid;

    // Salida Header Driver
    logic [1:0]        header_driver_header;
    logic              header_driver_valid;

    // Entradas SERDES del DUT
    logic [DATA_W-1:0] serdes_rx_data;
    logic [1:0]        serdes_rx_hdr;

    assign serdes_rx_data = data_driver_data;

    assign serdes_rx_hdr =
        use_header_driver
        ? header_driver_header
        : data_driver_header;

    // Salidas XGMII RX del DUT
    logic [DATA_W-1:0] xgmii_rxd;
    logic [CTRL_W-1:0] xgmii_rxc;
    logic              xgmii_rx_valid;

    // Captura del monitor XGMII RX
    logic              clear_xgmii_capture  = 1'b0;
    logic              enable_xgmii_capture = 1'b0;

    integer unsigned   xgmii_sample_count;

    logic              xgmii_capture_overflow;

    logic [DATA_W-1:0]
        captured_xgmii_data [0:MAX_SAMPLES-1];

    logic [CTRL_W-1:0]
        captured_xgmii_control [0:MAX_SAMPLES-1];

    logic
        captured_bad_block [0:MAX_SAMPLES-1];

    logic
        captured_sequence_error [0:MAX_SAMPLES-1];


// ===========================================================
//                 SEÑALES TX INTERNAS
// ===========================================================

    // Salida del Driver XGMII TX
    logic [DATA_W-1:0] xgmii_txd;
    logic [CTRL_W-1:0] xgmii_txc;
    logic              xgmii_tx_valid;

    // Salida SERDES TX del DUT
    logic [DATA_W-1:0] serdes_tx_data;
    logic              serdes_tx_data_valid;
    logic [1:0]        serdes_tx_hdr;
    logic              serdes_tx_hdr_valid;



// ===========================================================
//                  AGENTES RX 
// ===========================================================

// Driver dedicado a la generación de Sync Headers.
    serdes_rx_header_driver header_driver_inst (
        .clk(clk),
        .serdes_rx_hdr(header_driver_header),
        .serdes_rx_hdr_valid(header_driver_valid)
    );

// Driver encargado de generar bloques completos de datos.
    serdes_rx_data_driver #(
        .DATA_W(DATA_W),
        .HDR_W(2)
    )
    data_driver_inst (
        .clk(clk),
        .serdes_rx_data(data_driver_data),
        .serdes_rx_data_valid(data_driver_valid),
        .serdes_rx_hdr(data_driver_header),
        .serdes_rx_hdr_valid(data_driver_header_valid)
    );

// ===========================================================
//                  MONITORES RX
// ===========================================================
// Monitor de estado del receptor.
    rx_status_monitor status_monitor_inst (
        .clk(clk),
        .rst(rst),
        .rx_bad_block(rx_bad_block),
        .rx_sequence_error(rx_sequence_error),
        .rx_block_lock(rx_block_lock),
        .rx_high_ber(rx_high_ber),
        .rx_status(rx_status),
        .serdes_rx_bitslip(serdes_rx_bitslip),
        .serdes_rx_reset_req(serdes_rx_reset_req),
        .lock_acquire_count(lock_acquire_count),
        .lock_loss_count(lock_loss_count),
        .bitslip_count(bitslip_count),
        .bad_block_count(bad_block_count),
        .sequence_error_count(sequence_error_count),
        .high_ber_assert_count(high_ber_assert_count),
        .rx_status_up_count(rx_status_up_count),
        .rx_status_down_count(rx_status_down_count),
        .reset_request_count(reset_request_count)
    );

// Captura los datos reconstruidos por RX.
   xgmii_rx_monitor #(
    .DATA_W(DATA_W),
    .CTRL_W(CTRL_W),
    .MAX_SAMPLES(MAX_SAMPLES)
    )
    xgmii_rx_monitor_inst (
        .clk(clk),

        .capture_enable(enable_xgmii_capture),
        .clear(clear_xgmii_capture),

        .xgmii_rxd(xgmii_rxd),
        .xgmii_rxc(xgmii_rxc),
        .xgmii_rx_valid(xgmii_rx_valid),

        .rx_bad_block(rx_bad_block),
        .rx_sequence_error(rx_sequence_error),

        .sample_count(xgmii_sample_count),
        .overflow(xgmii_capture_overflow),

        .sample_data(captured_xgmii_data),
        .sample_control(captured_xgmii_control),

        .sample_bad_block(captured_bad_block),
        .sample_sequence_error(captured_sequence_error)
    );

// ===========================================================
//                    AGENTES TX
// ===========================================================

// Driver dedicado a la generación de bloques de datos 
    xgmii_tx_driver #(
        .DATA_W(DATA_W),
        .CTRL_W(CTRL_W)
    )
    xgmii_driver_inst (
        .clk(clk),
        .xgmii_txd(xgmii_txd),
        .xgmii_txc(xgmii_txc),
        .xgmii_tx_valid(xgmii_tx_valid)
    );


    serdes_tx_monitor #(
        .DATA_W(DATA_W),
        .HDR_W(2)
    )
    serdes_tx_monitor_inst (
        .clk(clk),
        .capture_enable(1'b1),
        .clear(rst),

        .serdes_tx_data(serdes_tx_data),
        .serdes_tx_data_valid(serdes_tx_data_valid),

        .serdes_tx_hdr(serdes_tx_hdr),
        .serdes_tx_hdr_valid(serdes_tx_hdr_valid),

        .sample_count(),
        .overflow(),
        .sample_data(),
        .sample_hdr()
    );

// ===========================================================
//                     DUT ETH_PHY_10G
// ===========================================================
    taxi_eth_phy_10g #(
        .DATA_W(DATA_W),
        .CTRL_W(CTRL_W),
        .HDR_W(2),
        .TX_GBX_IF_EN(1'b0),
        .RX_GBX_IF_EN(1'b1),
        .SCRAMBLER_DISABLE(1'b1),
        .PRBS31_EN(1'b0),
        .TX_SERDES_PIPELINE(0),
        .RX_SERDES_PIPELINE(0),
        .COUNT_125US(COUNT_125US)
    )
    dut (
        .rx_clk(clk),
        .rx_rst(rst),
        .tx_clk(clk),
        .tx_rst(rst),
        .xgmii_txd(xgmii_txd),
        .xgmii_txc(xgmii_txc),
        .xgmii_tx_valid(xgmii_tx_valid),
        .xgmii_rxd(xgmii_rxd),
        .xgmii_rxc(xgmii_rxc),
        .xgmii_rx_valid(xgmii_rx_valid),
        .tx_gbx_req_sync(),
        .tx_gbx_req_stall(),
        .tx_gbx_sync(),
        .rx_gbx_sync(),
        .serdes_tx_data(serdes_tx_data),
        .serdes_tx_data_valid(serdes_tx_data_valid),
        .serdes_tx_hdr(serdes_tx_hdr),
        .serdes_tx_hdr_valid(serdes_tx_hdr_valid),
        .serdes_tx_gbx_req_sync(1'b0),
        .serdes_tx_gbx_req_stall(1'b0),
        .serdes_tx_gbx_sync(),
        .serdes_rx_data(serdes_rx_data),
        .serdes_rx_data_valid(data_driver_valid),
        .serdes_rx_hdr(serdes_rx_hdr),
        .serdes_rx_hdr_valid(use_header_driver ? header_driver_valid : data_driver_header_valid),
        .serdes_rx_gbx_sync(1'b0),
        .serdes_rx_bitslip(serdes_rx_bitslip),
        .serdes_rx_reset_req(serdes_rx_reset_req),
        .tx_bad_block(),
        .rx_error_count(),
        .rx_bad_block(rx_bad_block),
        .rx_sequence_error(rx_sequence_error),
        .rx_block_lock(rx_block_lock),
        .rx_high_ber(rx_high_ber),
        .rx_status(rx_status),
        .cfg_tx_prbs31_enable(1'b0),
        .cfg_rx_prbs31_enable(1'b0)
    );




// ===========================================================
//                 API PUBLICA DEL ENTORNO RX
// ===========================================================

    
    task automatic send_header(
        input logic [1:0] header,
        input logic header_valid
    );
        use_header_driver = 1'b1;
        header_driver_inst.send_header(header, header_valid);
    endtask


    task automatic send_block(
        input logic [DATA_W-1:0] data,
        input logic [1:0] header,
        input logic data_valid,
        input logic header_valid
    );
        use_header_driver = 1'b0;
        data_driver_inst.send_block(data, header, data_valid, header_valid);
    endtask



    task automatic idle_headers(input integer unsigned cycle_count);
        use_header_driver = 1'b1;
        header_driver_inst.idle_cycles(cycle_count);
    endtask



    task automatic send_valid_blocks(input integer unsigned count);
        for (integer unsigned i = 0; i < count; i = i + 1) begin
            send_block(
                64'hA500_0000_0000_0000 ^ 64'(i),
                2'b01,
                1'b1,
                1'b1
            );
        end
    endtask



    task automatic send_invalid_headers(input integer unsigned count);
        for (integer unsigned i = 0; i < count; i = i + 1) begin
            send_header(
                i[0] ? 2'b11 : 2'b00,
                1'b1
            );
        end
    endtask

    
    // Habilita la captura del monitor XGMII RX.
    task automatic enable_rx_capture();
        enable_xgmii_capture = 1'b1;
    endtask


    // Deshabilita la captura del monitor XGMII RX.
    task automatic disable_rx_capture();
        enable_xgmii_capture = 1'b0;
    endtask


    // Limpia el contenido almacenado por el monitor XGMII RX.
    task automatic clear_rx_capture();

        clear_xgmii_capture = 1'b1;

        @(posedge clk);
        #1ps;

        clear_xgmii_capture = 1'b0;

    endtask
    

// ===========================================================
//                API PUBLICA TX
// ===========================================================
    task automatic send_xgmii_word(
        input logic [DATA_W-1:0] data,
        input logic [CTRL_W-1:0] control
    );
        xgmii_driver_inst.send_word(
            data,
            control
        );
    endtask

    task automatic send_idle_words(
        input integer unsigned count
    );
        xgmii_driver_inst.send_idle_words(
            count
        );
    endtask

endmodule

`default_nettype wire
