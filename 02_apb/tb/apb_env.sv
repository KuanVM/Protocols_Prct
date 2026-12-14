class apb_env extends uvm_env;
  `uvm_component_utils(apb_env)

  apb_agent               agt;
  apb_scoreboard          scb;
  apb_coverage            cov;

  function new(string name = "apb_env", uvm_component parent = null);
    super.new(name, parent);
  endfunction 

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    `uvm_info(get_type_name(), "Executing build_phase: creating sub-components...", UVM_HIGH)
    
    agt = apb_agent::type_id::create("agt", this);
    scb = apb_scoreboard::type_id::create("scb", this);
    cov = apb_coverage::type_id::create("cov", this);

  endfunction

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    `uvm_info(get_type_name(), "Executing connect_phase: connecting analysis ports...", UVM_HIGH)
    
    // connect monitor analysis port to scb's tlm analysis FIFO
    `uvm_info(get_type_name(), "Connecting agt.ap -> scb.mon_fifo.analysis_export", UVM_HIGH)
    agt.ap.connect(scb.mon_fifo.analysis_export);
    agt.ap.connect(cov.analysis_export);
    agt.rst_ap.connect(scb.rst_export);

    
  endfunction

endclass 