class apb_agent extends uvm_agent;
  `uvm_component_utils(apb_agent)

  apb_driver    drv;
  apb_monitor   mon;
  apb_sequencer sqr;

  uvm_analysis_port #(apb_seq_item) ap;
  uvm_analysis_port #(bit) rst_ap;

  function new(string name = "apb_agent", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);

    ap  = new("ap", this);
    mon = apb_monitor::type_id::create("mon", this);
    rst_ap = new("rst_ap", this);

    if (get_is_active() == UVM_ACTIVE) begin
      `uvm_info(get_type_name(), "Agent configured as UVM_ACTIVE: creating sequencer and driver", UVM_MEDIUM)
      sqr = apb_sequencer::type_id::create("sqr", this);
      drv = apb_driver::type_id::create("drv", this);
    end else begin
      `uvm_info(get_type_name(), "Agent configured as UVM_PASSIVE: skipping sequencer and driver", UVM_MEDIUM)
    end
  endfunction

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    if (get_is_active() == UVM_ACTIVE) begin
      `uvm_info(get_type_name(), "Connecting drv.seq_item_port -> sqr.seq_item_export", UVM_HIGH)
      drv.seq_item_port.connect(sqr.seq_item_export);
    end  
    mon.ap.connect(this.ap);
    mon.rst_ap.connect(this.rst_ap);
  endfunction

  
endclass