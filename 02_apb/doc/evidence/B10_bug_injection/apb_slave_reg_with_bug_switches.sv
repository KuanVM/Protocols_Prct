// =============================================================================
// File: apb_slave_reg.sv
// Description: APB Slave - 8x32-bit Register Bank
// =============================================================================

module apb_slave_reg #(
  parameter int ADDR_WIDTH = 32,
  parameter int DATA_WIDTH = 32
)(
  input  logic                    PCLK,
  input  logic                    PRESETn,
  input  logic                    PSEL,
  input  logic                    PENABLE,
  input  logic                    PWRITE,
  input  logic [ADDR_WIDTH-1:0]   PADDR,
  input  logic [DATA_WIDTH-1:0]   PWDATA,
  output logic [DATA_WIDTH-1:0]   PRDATA,
  output logic                    PREADY,
  output logic                    PSLVERR
);

  // ==========================================================================
  // Internal Registers and Wires
  // ==========================================================================
  // The actual 8x32 memory array
  logic [DATA_WIDTH-1:0] reg_bank [0:7];

  // Helpful internal wires to decode the APB state
  logic apb_setup_phase;
  logic apb_access_phase;
  logic apb_write_en;
  logic apb_read_en;
  
  // Wire to hold the converted array index (e.g., Address 0x04 -> Index 1)
  logic [2:0] reg_index;

  // ==========================================================================
  // 1. APB Phase Decoding (Combinational)
  // ==========================================================================
  // Define the phases based on PSEL and PENABLE.
  // SETUP phase is when PSEL is high but PENABLE is low.
  // ACCESS phase is when both are high.


  assign apb_setup_phase  = (PSEL == 1'b1 && PENABLE == 1'b0);
  assign apb_access_phase = (PSEL == 1'b1 && PENABLE == 1'b1);

  assign apb_write_en = apb_access_phase && PWRITE; 
  assign apb_read_en  = (apb_setup_phase || apb_access_phase) && !PWRITE;

  // ==========================================================================
  // 2. Address Decoding
  // ==========================================================================
  // Since addresses are byte-aligned (0x00, 0x04, 0x08...), we need to shift
  // the address by 2 to get the array index (0, 1, 2...).
  assign reg_index = PADDR[4:2];

  // Create a signal that goes HIGH if the master asks for an address > 0x1C
  // or if the address is not aligned to a 4-byte boundary.
  logic invalid_addr;
  assign invalid_addr = (PADDR > 'h1C || PADDR[1:0] != 1'b0);

  // ==========================================================================
  // 3. Ready and Error Generation (Combinational)
  // ==========================================================================
  // hardcode PREADY to 1 for zero wait-states (Must Have)
  assign PREADY = 1'b1;

  // PSLVERR should go high during the ACCESS phase if invalid_addr is true.
  // Bug switches (B10): each is OFF by default, so the default RTL is unchanged.
  logic err_addr_chk;
`ifdef BUG_NO_ERR_UNALIGNED
  assign err_addr_chk = (PADDR > 'h1C);          // BUG: unaligned address not flagged
`else
  assign err_addr_chk = invalid_addr;
`endif

`ifdef BUG_PSLVERR_SETUP
  assign PSLVERR = (err_addr_chk && PSEL) ? 1 : 0;         // BUG: error already in SETUP
`else
  assign PSLVERR = (err_addr_chk && apb_access_phase) ? 1 : 0;
`endif

  // ==========================================================================
  // 4. Read Logic (Combinational)
  // ==========================================================================
  always_comb begin
    // Default to 0 to prevent latches
    PRDATA = 1'b0;
    
    if (apb_read_en && !invalid_addr) begin
      // Drive PRDATA with the data from the correct reg_bank index
        PRDATA = reg_bank[reg_index];
      
      // T017 negative test: remove the "//" on the next line to make every read
      // return register 0. The scoreboard must report SCB_MISMATCH. Restore after.
      // PRDATA = reg_bank[0];
    end
  end

  // ==========================================================================
  // 5. Write Logic (Sequential)
  // ==========================================================================
  always_ff @(posedge PCLK or negedge PRESETn) begin
    if (!PRESETn) begin
      // Reset all 8 registers in reg_bank to 0
      // Hint: You can use a for-loop inside the always_ff block
            for (int i = 0; i < 8; i++) begin
              reg_bank[i] <= 1'b0;
            end

    end else if ((apb_write_en && PREADY
`ifndef BUG_WRITE_ON_ERR
                 && !invalid_addr
`endif
                 )) begin
      // Valid write: PWDATA goes into the addressed register.
      // BUG_WRITE_ON_ERR (B10) removes the !invalid_addr term above.

      // If it's a valid write (apb_write_en && !invalid_addr && PREADY), 
      // write PWDATA into the correct reg_bank index.
          reg_bank[reg_index] <= PWDATA ;
`ifdef BUG_REG_ALIAS
      // BUG_REG_ALIAS (B10): a write to 0x04 also lands in 0x08.
      if (reg_index == 3'd1) reg_bank[3'd2] <= PWDATA;
`endif
    end
  end

endmodule
