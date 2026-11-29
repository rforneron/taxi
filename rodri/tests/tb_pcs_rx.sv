`timescale 1ns / 1ps
`default_nettype none

// ======================================================================
//                 PCS RX HEALTH TESTBENCH
// ======================================================================
// Validar la supervision y recuperacion de la  PCS en recepcion (RX).
// 
// Entrada:
//     SERDES RX
//
// Salidas observadas:
//     rx_block_lock
//     rx_high_ber
//     rx_status
//     serdes_rx_bitslip
//     serdes_rx_reset_req
//
// FUNCIONALIDADES VERIFICADAS
// --------------------------------------------------------------------
// [R02] Block Lock Acquisition
// [R03] Lock Recovery
// [M01] High BER Monitor
// [M02] BER Recovery
// [M03] Watchdog Healthy
// [M04] Watchdog Failure
// 
// mediante la utilización del entorno pcs_env.
// ======================================================================

module tb_pcs_health;

    timeunit 1ns;
    timeprecision 1ps;
    
    // Configuracion de pruebas
    localparam integer DATA_W = 64;
    localparam integer COUNT_125US = 16;
    localparam integer WINDOW_CYCLES = COUNT_125US + 1;
    localparam integer WATCHDOG_RECOVERY_WINDOWS = 20;

    // Señales y contadores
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

    // Define Clock 
    always #3.2ns clk = !clk;


// ===========================================================
//                 ENTORNO DE VERIFICACION
// ===========================================================
    pcs_env #(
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


// ===========================================================
//               UTILIDADES DEL TESTBENCH
// ===========================================================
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


// ===========================================================
//                 CHECKERS Y REPORTING
// ===========================================================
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


// ===========================================================
//                  IMPLEMENTACION DE TESTS
// ===========================================================
// -----------------------------------------------------------
//                 VALIDACION DE BLOCK LOCK
// -----------------------------------------------------------
// 1. Sin lock tras reset.
// 2. No adquirir lock anticipadamente.
// 3. Adquirir lock en el header 64.
// 4. Perder lock.
// 5. Generar Bitslip.
// 6. Registrar Bitslip.
// 7. Liberar Bitslip.
// 8. Recuperar lock.
// 9. Verificar estadísticas.
// -----------------------------------------------------------

    task automatic test_pcs_lock_validation;

        $display("============================================================");
        $display("TEST: VALIDACION DE BLOCK LOCK");
        $display("============================================================");

        // Verifica que la PCS permanezca sin Block Lock luego de la secuencia de reset.
        if (rx_block_lock !== 1'b0) begin
            $fatal(1,
                "El Block Lock de la PCS debe permanecer en cero durante el reset");
        end

        // Verifica que  NO adquiera Block Lock antes de alcanzar los 64 headers validos consecutivos.
        env.send_valid_blocks(63);

        if (rx_block_lock !== 1'b0) begin
            $fatal(1,
                "La PCS adquirio Block Lock antes de recibir 64 headers validos");
        end

        // Completa el header valido numero 64 y verifica la adquisicion de Block Lock.
        env.send_valid_blocks(1);

        if (rx_block_lock !== 1'b1) begin
            $fatal(1,
                "La PCS no adquirio Block Lock al recibir el header valido numero 64");
        end

        settle_monitor();

        // Inyecta headers invalidos para perder lock y solicitud de Bitslip.
        env.send_invalid_headers(16);

        if (rx_block_lock !== 1'b0 || serdes_rx_bitslip !== 1'b1) begin
            $fatal(1,
                "La PCS no perdio Block Lock ni solicito Bitslip ante headers invalidos");
        end

        // Permite que el monitor registrar Bitslip.
        env.idle_headers(1);

        if (bitslip_count != 1) begin
            $fatal(1,
                "El monitor no registro la solicitud de Bitslip");
        end

        // Permite que la PCS complete el proceso de recuperacion y libere la solicitud de Bitslip.
        env.idle_headers(10);

        if (serdes_rx_bitslip !== 1'b0) begin
            $fatal(1,
                "La solicitud de Bitslip no fue liberada correctamente");
        end

        // Restablece trafico valido para verificar larecuperacion de Block Lock.
        env.send_valid_blocks(64);

        if (rx_block_lock !== 1'b1) begin
            $fatal(1,
                "La PCS no recupero Block Lock luego de restablecer los headers validos");
        end

        settle_monitor();

        // Verifica las estadisticas acumuladas: dos adquisiciones y una perdida de Block Lock.
        if (lock_acquire_count != 2 || lock_loss_count != 1) begin
            $fatal(1,
                "Cantidad inesperada de transiciones de Lock: adquisiciones=%0d perdidas=%0d",
                lock_acquire_count,
                lock_loss_count
            );
        end

        $display("Adquisiciones de Lock : %0d", lock_acquire_count);
        $display("Perdidas de Lock      : %0d", lock_loss_count);

        report_health();

    endtask


// -----------------------------------------------------------
//                 VALIDACION DE ERROR RATE
// -----------------------------------------------------------
// 1. Adquirir Block Lock.
// 2. Forzar errores sostenidos de sincronización.
// 3. Verificar activación de High BER.
// 4. Verificar que el monitor lo detecte.
// 5. Restaurar tráfico válido.
// 6. Verificar liberación de High BER.
// -----------------------------------------------------------

task automatic test_pcs_error_rate_validation;

    $display("============================================================");
    $display("TEST: VALIDACION DE HIGH BER");
    $display("============================================================");

    // Fuerza la adquisicion de Block Lock antes de iniciar la evaluacion de la tasa de errores.
    env.send_valid_blocks(64);

    if (rx_block_lock !== 1'b1) begin
        $fatal(1,
            "La PCS no logro adquirir Block Lock en condiciones nominales");
    end

    // Genera multiples ventanas consecutivas de headers invalidos para provocar la condicion High BER.
    env.send_invalid_headers(3*WINDOW_CYCLES);

    if (rx_high_ber !== 1'b1) begin
        $fatal(1,
            "La condicion High BER no fue detectada ante errores sostenidos de sincronizacion");
    end

    settle_monitor();

    // Verifica que el monitor haya registrado el evento High BER.
    if (high_ber_assert_count == 0) begin
        $fatal(1,
            "El monitor no registro la activacion de High BER");
    end

    // Permite que la PCS procese y estabilice los eventos generados.
    env.idle_headers(10);

    // Genera una secuencia prolongada de trafico valido para verificar la limpieza de la condicion High BER.
    env.send_valid_blocks(64 + 3*WINDOW_CYCLES);

    if (rx_high_ber !== 1'b0) begin
        $fatal(1,
            "La condicion High BER no fue liberada luego de recuperar sincronizacion");
    end

    $display("Muestras de Headers Invalidos : %0d", 3*WINDOW_CYCLES);
    $display("Eventos High BER Detectados   : %0d", high_ber_assert_count);

    report_health();

endtask


// -----------------------------------------------------------
//                 VALIDACION DEL WATCHDOG
// -----------------------------------------------------------

task automatic test_pcs_link_health_validation;

    $display("============================================================");
    $display("TEST: VALIDACION DEL WATCHDOG");
    $display("============================================================");

    // Lleva la PCS a una condicion operativa nominal y mantieneel enlace estable durante multiples ventanas de observacion.
    env.send_valid_blocks(64);
    env.send_valid_blocks(WATCHDOG_RECOVERY_WINDOWS*WINDOW_CYCLES);

    settle_monitor();

    // Verifica que el enlace se encuentre completamente operativo antes de iniciar el escenario de falla persistente.
    check_nominal_link();

    // Mantiene una condicion sostenida de perdida de sincronizacion para forzar la actuacion del mecanismo de recuperacion.
    env.send_invalid_headers(
        WATCHDOG_RECOVERY_WINDOWS*WINDOW_CYCLES
    );

    // Permite que la PCS procese la condicion de falla generada.
    env.idle_headers(1);

    // Verifica que el enlace haya sido retirado de servicio debido a la perdida persistente de sincronizacion.
    if (rx_block_lock !== 1'b0 || rx_status !== 1'b0) begin
        $fatal(1,
            "La falla persistente de sincronizacion no retiro el enlace de servicio");
    end

    // Verifica la generacion de solicitudes de Bitslip duranteel proceso de recuperacion.
    if (serdes_rx_bitslip !== 1'b1 && bitslip_count == 0) begin
        $fatal(1,
            "La falla persistente de sincronizacion no genero Bitslip");
    end

    // Verifica que el Watchdog haya solicitado una accion de recuperacion ante la degradacion sostenida del enlace.
    if (reset_request_count == 0) begin
        $fatal(1,
            "El Watchdog no solicito Reset ante una falla persistente");
    end

    $display("Eventos RX Status Up  : %0d", rx_status_up_count);
    $display("Eventos RX Status Down: %0d", rx_status_down_count);
    $display("Solicitudes de Reset  : %0d", reset_request_count);

    report_health();

endtask

// -----------------------------------------------------------
//                 VERIFICACION INTEGRAL DE SANIDAD
// -----------------------------------------------------------
//  A. Operación nominal.
//  B. Pérdida de sincronización.
//  C. Detección de High BER.
//  D. Recuperación.
//  E. Actuación del Watchdog.
// -----------------------------------------------------------
task automatic test_pcs_health_verification;

    $display("============================================================");
    $display("TEST: VERIFICACION INTEGRAL DE SANIDAD");
    $display("============================================================");

    // Establece una condicion nominal de operacion y mantiene el enlace estable durante multiples ventanas de observacion.
    env.send_valid_blocks(64);
    env.send_valid_blocks(WATCHDOG_RECOVERY_WINDOWS*WINDOW_CYCLES);

    settle_monitor();

    // Verifica que la PCS opere en estado saludable antes decomenzar los escenarios de degradacion.
    check_nominal_link();

    $display("Escenario A - Operacion nominal : PASS");

    // Genera una condicion persistente de errores de sincronizacion para provocar perdida de Block Lock, High BER y degradacion operativa del enlace.
    env.send_invalid_headers(
        WATCHDOG_RECOVERY_WINDOWS*WINDOW_CYCLES
    );

    // Permite que la PCS procese la condicion de falla generada.
    env.idle_headers(1);

    // Verifica simultaneamente:
    //
    // - Perdida de Block Lock
    // - Generacion de Bitslip
    // - Activacion de High BER
    // - Retiro del enlace de servicio
    
    if (rx_block_lock !== 1'b0 ||
        bitslip_count == 0 ||
        rx_high_ber !== 1'b1 ||
        rx_status !== 1'b0) begin

        $fatal(1,
            "Escenarios B/C fallaron: lock=%0b bitslip=%0d high_ber=%0b status=%0b",
            rx_block_lock,
            bitslip_count,
            rx_high_ber,
            rx_status
        );
    end

    // Verifica la actuacion del Watchdog ante una condicion persistente de degradacion del enlace.
    if (reset_request_count == 0) begin
        $fatal(1,
            "Escenario E fallido: el Watchdog no solicito recuperacion");
    end

    $display(
        "Escenarios B/C/E - Degradacion, High BER y recuperacion : PASS"
    );

    // Permite que la condicion de falla desaparezca antes de iniciar la etapa de recuperacion.
    env.idle_headers(12);

    // Restablece trafico valido para verificar que la PCS pueda recuperar completamente el enlace.
    env.send_valid_blocks(64);
    env.send_valid_blocks(WATCHDOG_RECOVERY_WINDOWS*WINDOW_CYCLES);

    settle_monitor();

    // Verifica retorno al estado nominal.
    check_nominal_link();

    // Confirma evidencia observable de recuperacion:
    //
    // - Nueva adquisicion de Block Lock
    // - Perdida previa de Block Lock
    // - Recuperacion de RX Status
    // - Registro de degradacion de RX Status
    
    if (lock_acquire_count < 2 ||
        lock_loss_count == 0 ||
        rx_status_up_count == 0 ||
        rx_status_down_count == 0) begin

        $fatal(1,
            "La evidencia de recuperacion es insuficiente");
    end

    $display("Escenario D - Recuperacion : PASS");

    report_health();

endtask


// ===========================================================
//                  EJECUCION DEL TEST
// ===========================================================
    initial begin

    // Inicializa el entorno de verificacion
    reset_environment();

    // Selecciona el test por consola
    if ($value$plusargs("TEST=%s", test_name)) begin

        case (test_name)

            "pcs_lock_validation":
                test_pcs_lock_validation();

            "pcs_error_rate_validation":
                test_pcs_error_rate_validation();

            "pcs_link_health_validation":
                test_pcs_link_health_validation();

            "pcs_health_verification":
                test_pcs_health_verification();

            default:
                $fatal(1,
                    "Escenario PCS desconocido: %s",
                    test_name);

        endcase;

    end

    // Si no se especifica ningun test, ejecuta la verificacion completa.
    else begin

        $display("============================================================");
        $display("EJECUTANDO SUITE COMPLETA DE VERIFICACION PCS");
        $display("============================================================");

        test_pcs_lock_validation();

        reset_environment();
        test_pcs_error_rate_validation();

        reset_environment();
        test_pcs_link_health_validation();

        reset_environment();
        test_pcs_health_verification();

    end

    $display("============================================================");
    $display("RESULTADO FINAL : PASS");
    $display("============================================================");

    $finish;

end

endmodule

`default_nettype wire
