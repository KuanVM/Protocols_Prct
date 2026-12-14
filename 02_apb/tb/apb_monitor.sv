class apb_monitor extends uvm_monitor;
  `uvm_component_utils(apb_monitor)

  virtual apb_if vif;

  // analysis port to broadcast captured items to scoreboard/ coverage
  uvm_analysis_port #(apb_seq_item) ap;
  uvm_analysis_port #(bit) rst_ap;

  function new(string name = "apb_monitor", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);

    `uvm_info(get_type_name(), "Executing build_phase: fetching virtual interface...", UVM_HIGH)
    if (!uvm_config_db #(virtual apb_if)::get(this, "", "apb_vif", vif)) begin
        `uvm_fatal("MON_NOVIF", {"Virtual interface 'apb_vif' not found in config_db for: ", get_full_name()})
    end

    ap      = new("ap", this);
    rst_ap  = new("rst_ap", this);
  endfunction : build_phase

  virtual task run_phase(uvm_phase phase);
    apb_seq_item item;
    int gap = 0;
    super.run_phase(phase);
    
    forever begin
    wait (vif.PRESETn === '1); @(vif.mon_cb);
      gap = 0;

    fork
      begin : sample_thread
        forever begin
          @(vif.mon_cb);
          if (!vif.mon_cb.PSEL) gap++;
          if (vif.mon_cb.PREADY && vif.mon_cb.PSEL && vif.mon_cb.PENABLE) begin
            item = apb_seq_item::type_id::create("item");
            item.PWRITE         = vif.mon_cb.PWRITE;
            item.PADDR          = vif.mon_cb.PADDR;
            item.PWDATA         = vif.mon_cb.PWDATA;
            item.PRDATA         = vif.mon_cb.PRDATA;
            item.PSLVERR        = vif.mon_cb.PSLVERR;
            item.gap_cycles = gap;
            gap = 0;
            ap.write(item);
            `uvm_info(get_type_name(),
            $sformatf("Sampled transaction: %s", item.sprint()), UVM_HIGH)
          end
        end
      end

      begin : reset_watchdog
        @(negedge vif.PRESETn);
      end
    join_any
    disable fork;
    
    `uvm_info(get_type_name(), "Reset seen: notify scoreboard", UVM_LOW)
    rst_ap.write('1);
  end
  endtask : run_phase

endclass : apb_monitor