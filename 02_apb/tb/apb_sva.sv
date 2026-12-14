
module apb_sva #(parameter int MAX_WAIT = 16) (
  input logic         PCLK, PRESETn,
  input logic         PSEL, PENABLE, PWRITE, PREADY, PSLVERR, 
  input logic [31:0]  PADDR, PWDATA, PRDATA
);
  default clocking cb @(posedge PCLK);  endclocking
  default disable iff (!PRESETn);

  // R1
  property p_R1_setup_one_cycle;
    @(posedge PCLK) (PSEL && !PENABLE) |=> (PSEL && PENABLE);
  endproperty
  a_R1: assert property (p_R1_setup_one_cycle)
    else $error("FAILED: SETUP must go to ACCESS after 1 cycle");
    
  // R2
  property p_PENABLE_onwh_pre_SETUP;
    @(posedge PCLK) $rose(PENABLE) |-> $past(PSEL && !PENABLE);
  endproperty
  a_R2: assert property (p_PENABLE_onwh_pre_SETUP)
    else $error("FAILED: Before PENABLE = 1, pre-phase must be SETUP");

  // R3 
  property p_keep_data_SA;
    @(posedge PCLK) (PSEL && !PENABLE) |=> ($stable(PADDR) && $stable(PWRITE) && $stable(PWDATA)) throughout ##[0:MAX_WAIT] (PSEL && PENABLE);
  endproperty
  a_R3: assert property (p_keep_data_SA)
    else $error("FAILED: PADDR, PWRITE, PWDATA must be the same (SETUP -> ACCESS)");

  // R4
  property p_keep_data_R;
    @(posedge PCLK) (PSEL && PENABLE && !PREADY) |=> ($stable(PSEL) && $stable(PENABLE));
  endproperty
  a_R4: assert property (p_keep_data_R)
    else $error("FAILED: PSEL, PENABLE must be the same when PREADY = 0");

  // R5
  property p_no_PENABLE;
    @(posedge PCLK) (PSEL && PENABLE && PREADY) |=> (!PENABLE);
  endproperty 
  a_R5: assert property (p_no_PENABLE)
  else $error("FAILED: After PSEL&PENABLE&PREADY, PENABLE must be 0");

  // R6
  property p_PENABLE_PSEL_1;
    @(posedge PCLK) (PENABLE) |-> (PSEL);
  endproperty
  a_R6: assert property (p_PENABLE_PSEL_1)
  else $error("FAILED: After PENABLE = 1, PSEL must be 1");

  //R7
  property p_valid_PWDATA_ow;
    @(posedge PCLK) (PSEL && PWRITE) |-> (!$isunknown(PWDATA));
  endproperty
  a_R7: assert property (p_valid_PWDATA_ow)
  else $error("FAILED: After PSEL = 1, PWDATA must be valid");

  //R8
  property p_valid_PRDATA_or;
    @(posedge PCLK) (PSEL && PENABLE && PREADY && !PWRITE) |-> (!$isunknown(PRDATA));
  endproperty
  a_R8: assert property (p_valid_PRDATA_or)
  else $error("FAILED: After Read, PRDATA must be valid");

  //R9
  property p_unknown_checking;
    @(posedge PCLK) 
      (PSEL) |-> (!$isunknown(PENABLE) && !$isunknown(PADDR) && !$isunknown(PWRITE));
  endproperty
  a_R9: assert property (p_unknown_checking)
  else $error("FAILED: There are X,Z in control signals, PADDR, PWRITE");

  //R10
  property p_bounded_liveness;
    @(posedge PCLK) (PSEL && PENABLE) |-> ##[0:MAX_WAIT] PREADY;
  endproperty
  a_R10: assert property (p_bounded_liveness)
  else $error("FAILED: Once in ACCESS, PREADY must assert within MAX_WAIT cycles");

   //R11
  property p_valid_PSLVERR;
    @(posedge PCLK) (PSEL && PENABLE && PREADY) |-> (!$isunknown(PSLVERR));
  endproperty
  a_R11: assert property (p_valid_PSLVERR)
  else $error("FAILED: After PSEL, PENABLE & PREADY, PSLVERR must be valid");

  //R12
  property p_PSEL_checking;
    @(posedge PCLK) (!$isunknown(PSEL));
  endproperty
  a_R12: assert property (p_PSEL_checking)
  else $error("FAILED: PSEL can't be X,Z");

  //C1
  property p_err_write;
    @(posedge PCLK) (PSEL && PENABLE && PREADY && PWRITE && PSLVERR);
  endproperty
  c_err_write: cover property (p_err_write);

  //C2
  property p_err_read;
    @(posedge PCLK) (PSEL && PENABLE && PREADY && !PWRITE && PSLVERR);
  endproperty
  c_err_read: cover property (p_err_read);

  //C3
  property p_b2b;
    @(posedge PCLK) (PSEL && PENABLE && PREADY) |=> (PSEL && !PENABLE);
  endproperty
  c_back_to_back: cover property (p_b2b);

endmodule