// =============================================================================
// File: apb_if.sv
// Description: AMBA APB (Advanced Peripheral Bus) Interface
// =============================================================================

interface apb_if #(
  parameter int ADDR_WIDTH = 32,
  parameter int DATA_WIDTH = 32
)(
  input logic PCLK,
  input logic PRESETn
);

  // ==========================================================================
  // APB Signals
  // ==========================================================================
  logic                    PSEL;      // Selects the slave
  logic                    PENABLE;   // Indicates the 2nd cycle of an APB transfer
  logic                    PWRITE;    // HIGH for Write, LOW for Read
  logic [ADDR_WIDTH-1:0]   PADDR;     // Address bus
  logic [DATA_WIDTH-1:0]   PWDATA;    // Write data bus
  logic [DATA_WIDTH-1:0]   PRDATA;    // Read data bus
  logic                    PREADY;    // Slave ready signal to extend the transfer
  logic                    PSLVERR;   // Slave error signal

  // ==========================================================================
  // Master Driver Clocking Block
  // ==========================================================================
  clocking drv_cb @(posedge PCLK);
    default input #1ns output #1ns;
    output PSEL, PENABLE, PWRITE, PADDR, PWDATA;
    input  PRDATA, PREADY, PSLVERR;
  endclocking

  // ==========================================================================
  // Monitor Clocking Block
  // ==========================================================================
  clocking mon_cb @(posedge PCLK);
    default input #1ns output #1ns;
    input PSEL, PENABLE, PWRITE, PADDR, PWDATA, PRDATA, PREADY, PSLVERR;
  endclocking

  // ==========================================================================
  // Modports
  // ==========================================================================
  modport MASTER (
    clocking drv_cb
  );

  modport MON (
    clocking mon_cb
  );

endinterface : apb_if

