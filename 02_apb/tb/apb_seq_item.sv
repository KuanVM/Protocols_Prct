class apb_seq_item extends uvm_sequence_item;

   // Stim Fields (rand)
  rand bit [31:0] PADDR;
  rand bit        PWRITE;
  rand bit [31:0] PWDATA;

  // to prevent b2b setup <-> access (idle never reach)
  rand int unsigned idle_cycles;

  // Resp Field (non-rand)
  bit [31:0] PRDATA;
  bit        PSLVERR;
  int        gap_cycles;

  `uvm_object_utils_begin(apb_seq_item)
    `uvm_field_int(PADDR,   UVM_ALL_ON | UVM_HEX)
    `uvm_field_int(PWRITE,  UVM_ALL_ON)
    `uvm_field_int(PWDATA,  UVM_ALL_ON | UVM_HEX)
    `uvm_field_int(PRDATA,  UVM_ALL_ON | UVM_HEX)
    `uvm_field_int(PSLVERR,  UVM_ALL_ON)
    `uvm_field_int(idle_cycles, UVM_ALL_ON)
    `uvm_field_int(gap_cycles, UVM_ALL_ON) 
  `uvm_object_utils_end

  function new(string name = "apb_seq_item");
    super.new(name);
  endfunction
  
 constraint c_addr {
  soft PADDR <= 'h1C;
  soft PADDR[1:0] == '0;
}

 constraint c_idle_cycles {
  idle_cycles inside {[0:3]};
}

endclass