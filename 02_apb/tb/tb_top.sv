`timescale 1ns/1ps 
module tb_top;
  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import apb_pkg::*;

  logic PCLK;
  logic PRESETn;

  //  clock
  initial begin
    PCLK = 0;
    forever #5 PCLK = ~PCLK;
  end

  // instantiate
  apb_if vif (
    .PCLK(PCLK),
    .PRESETn(PRESETn)
  );

  apb_slave_reg dut(
    .PCLK(PCLK),
    .PRESETn(PRESETn),
    .PSEL(vif.PSEL),
    .PENABLE(vif.PENABLE),
    .PWRITE(vif.PWRITE),
    .PADDR(vif.PADDR),
    .PWDATA(vif.PWDATA),
    .PRDATA(vif.PRDATA),
    .PREADY(vif.PREADY),
    .PSLVERR(vif.PSLVERR)
  );

  bind apb_slave_reg apb_sva sva_inst (.*);
  
  initial begin
    
    // Hold Reset for 5 cycles
    PRESETn = 0;
    repeat (5) @(posedge PCLK);

    // Release
    PRESETn = 1;
  end

  initial begin
    uvm_config_db #(virtual apb_if)::set(null, "*", "apb_vif", vif);

    // Waveform dump
    $dumpfile("apb_dump.vcd");
    $dumpvars(0, tb_top);

    // Test selected with +UVM_TESTNAME
    run_test();
  end

  
  initial begin
    uvm_event reset_req;

    reset_req = uvm_event_pool::get_global("apb_reset_req");
    
    wait (PRESETn === '1);
    forever begin
      reset_req.wait_trigger();

      `uvm_info("TB_TOP", $sformatf("Mid-run reset asserted at %0t", $time), UVM_LOW)
      PRESETn = '0;

      repeat (5) @(posedge PCLK);

      PRESETn = '1;

      `uvm_info("TB_TOP", $sformatf("Mid-run reset released at %0t", $time), UVM_LOW)

    end
  end


endmodule