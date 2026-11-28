`timescale 1ns / 1ps
`default_nettype none

module tb_pcs_health;

    timeunit 1ns;
    timeprecision 1ps;

    localparam integer DATA_W = 64;
    localparam integer COUNT_125US = 16;
    localparam integer WINDOW_CYCLES = COUNT_125US + 1;
    localparam integer WATCHDOG_RECOVERY_WINDOWS = 20;

    logic clk = 1'b0;
    logic rst = 1'b1;
    logic rx_bad_block;
    logic rx_sequence_error;
    logic rx_block_lock;
    logic rx_high_ber;
    logic rx_status;
    logic serdes_rx_bitslip;
    logic serdes_rx_reset_req;
    logic [31:0] lock_acquire_count;
    logic [31:0] lock_loss_count;
    logic [31:0] bitslip_count;
    logic [31:0] bad_block_count;
    logic [31:0] sequence_error_count;
    logic [31:0] high_ber_assert_count;
    logic [31:0] rx_status_up_count;
    logic [31:0] rx_status_down_count;
    logic [31:0] reset_request_count;
    string test_name;

    always #3.2ns clk = !clk;

    pcs_health_env #(
        .DATA_W(DATA_W),
        .COUNT_125US(COUNT_125US)
    )
    env (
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

    task automatic reset_environment;
        @(negedge clk);
        rst = 1'b1;
        repeat (4) begin
            @(posedge clk);
            #1ps;
        end
        @(negedge clk);
        rst = 1'b0;
        repeat (2) begin
            @(posedge clk);
            #1ps;
        end
    endtask


    task automatic settle_monitor;
        @(posedge clk);
        #1ps;
    endtask

    task automatic report_health;
        $display("Block Lock         : %0b", rx_block_lock);
        $display("High BER           : %0b", rx_high_ber);
        $display("RX Status          : %0b", rx_status);
        $display("Bitslip Requests   : %0d", bitslip_count);
        $display("Reset Requests     : %0d", reset_request_count);
    endtask

    task automatic check_nominal_link;
        if (rx_block_lock !== 1'b1 || rx_high_ber !== 1'b0 || rx_status !== 1'b1) begin
            $fatal(1, "Nominal PCS health mismatch: lock=%0b high_ber=%0b status=%0b",
                rx_block_lock, rx_high_ber, rx_status);
        end
    endtask

    task automatic test_pcs_lock_validation;
        $display("============================================================");
        $display("TEST: PCS LOCK VALIDATION");
        $display("============================================================");

        if (rx_block_lock !== 1'b0) begin
            $fatal(1, "PCS lock must be low during reset");
        end

        send_valid_blocks(63);
        if (rx_block_lock !== 1'b0) begin
            $fatal(1, "PCS acquired lock before 64 valid sync headers");
        end
        send_valid_blocks(1);
        if (rx_block_lock !== 1'b1) begin
            $fatal(1, "PCS did not acquire lock on the 64th valid sync header");
        end
        settle_monitor();

        send_invalid_headers(16);
        if (rx_block_lock !== 1'b0 || serdes_rx_bitslip !== 1'b1) begin
            $fatal(1, "PCS did not lose lock and request bitslip on invalid headers");
        end
        env.idle_headers(1);
        if (bitslip_count != 1) begin
            $fatal(1, "PCS monitor did not record the bitslip request");
        end
        env.idle_headers(10);
        if (serdes_rx_bitslip !== 1'b0) begin
            $fatal(1, "PCS bitslip request did not deassert");
        end

        send_valid_blocks(64);
        if (rx_block_lock !== 1'b1) begin
            $fatal(1, "PCS did not reacquire lock after valid headers resumed");
        end
        settle_monitor();
        if (lock_acquire_count != 2 || lock_loss_count != 1) begin
            $fatal(1, "Unexpected lock transitions: acquire=%0d loss=%0d",
                lock_acquire_count, lock_loss_count);
        end

        $display("Lock Acquisitions  : %0d", lock_acquire_count);
        $display("Lock Losses        : %0d", lock_loss_count);
        report_health();
    endtask

    task automatic test_pcs_error_rate_validation;
        $display("============================================================");
        $display("TEST: PCS ERROR RATE VALIDATION");
        $display("============================================================");

        send_valid_blocks(64);
        if (rx_block_lock !== 1'b1) begin
            $fatal(1, "PCS failed nominal block-lock acquisition");
        end

        send_invalid_headers(3*WINDOW_CYCLES);
        if (rx_high_ber !== 1'b1) begin
            $fatal(1, "High BER did not assert for sustained invalid sync headers");
        end
        settle_monitor();
        if (high_ber_assert_count == 0) begin
            $fatal(1, "PCS monitor did not record High BER assertion");
        end

        env.idle_headers(10);
        send_valid_blocks(64 + 3*WINDOW_CYCLES);
        if (rx_high_ber !== 1'b0) begin
            $fatal(1, "High BER did not clear after clean sync-header windows");
        end

        $display("Invalid Header Samples : %0d", 3*WINDOW_CYCLES);
        $display("High BER Assertions    : %0d", high_ber_assert_count);
        report_health();
    endtask

    task automatic test_pcs_link_health_validation;
        $display("============================================================");
        $display("TEST: PCS LINK HEALTH VALIDATION");
        $display("============================================================");

        send_valid_blocks(64);
        send_valid_blocks(WATCHDOG_RECOVERY_WINDOWS*WINDOW_CYCLES);
        settle_monitor();
        check_nominal_link();

        send_invalid_headers(WATCHDOG_RECOVERY_WINDOWS*WINDOW_CYCLES);
        env.idle_headers(1);
        if (rx_block_lock !== 1'b0 || rx_status !== 1'b0) begin
            $fatal(1, "Persistent sync failure did not take the link out of service");
        end
        if (serdes_rx_bitslip !== 1'b1 && bitslip_count == 0) begin
            $fatal(1, "Persistent sync failure did not generate bitslip");
        end
        if (reset_request_count == 0) begin
            $fatal(1, "Watchdog did not request reset during persistent link failure");
        end

        $display("RX Status Up Events : %0d", rx_status_up_count);
        $display("RX Status Down      : %0d", rx_status_down_count);
        $display("Reset Requests      : %0d", reset_request_count);
        report_health();
    endtask

    task automatic test_pcs_health_verification;
        $display("============================================================");
        $display("TEST: PCS HEALTH VERIFICATION");
        $display("============================================================");

        send_valid_blocks(64);
        send_valid_blocks(WATCHDOG_RECOVERY_WINDOWS*WINDOW_CYCLES);
        settle_monitor();
        check_nominal_link();
        $display("Scenario A - Nominal : PASS");

        send_invalid_headers(WATCHDOG_RECOVERY_WINDOWS*WINDOW_CYCLES);
        env.idle_headers(1);
        if (rx_block_lock !== 1'b0 || bitslip_count == 0 ||
                rx_high_ber !== 1'b1 || rx_status !== 1'b0) begin
            $fatal(1,
                "Scenario B/C failed: lock=%0b bitslip_events=%0d high_ber=%0b status=%0b",
                rx_block_lock, bitslip_count, rx_high_ber, rx_status);
        end
        if (reset_request_count == 0) begin
            $fatal(1, "Scenario E failed: watchdog did not request recovery");
        end
        $display("Scenarios B/C/E - Degraded link, BER and recovery request : PASS");

        env.idle_headers(12);
        send_valid_blocks(64);
        send_valid_blocks(WATCHDOG_RECOVERY_WINDOWS*WINDOW_CYCLES);
        settle_monitor();
        check_nominal_link();
        if (lock_acquire_count < 2 || lock_loss_count == 0 ||
                rx_status_up_count == 0 || rx_status_down_count == 0) begin
            $fatal(1, "Recovery evidence is incomplete");
        end
        $display("Scenario D - Recovery : PASS");

        report_health();
    endtask

    initial begin
        if (!$value$plusargs("TEST=%s", test_name)) begin
            test_name = "pcs_health_verification";
        end

        reset_environment();
        case (test_name)
            "pcs_lock_validation": test_pcs_lock_validation();
            "pcs_error_rate_validation": test_pcs_error_rate_validation();
            "pcs_link_health_validation": test_pcs_link_health_validation();
            "pcs_health_verification": test_pcs_health_verification();
            default: $fatal(1, "Unknown PCS health test: %s", test_name);
        endcase

        $display("============================================================");
        $display("RESULT : PASS");
        $display("============================================================");
        $finish;
    end

    initial begin
        #100us;
        $fatal(1, "PCS health testbench timeout");
    end

endmodule

`default_nettype wire
