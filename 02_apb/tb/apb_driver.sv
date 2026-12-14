class apb_driver extends uvm_driver #(apb_seq_item);
  `uvm_component_utils(apb_driver)

  virtual apb_if vif;
  

  function new (string name = "apb_driver", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  //build phase
  function void build_phase (uvm_phase phase);
    super.build_phase(phase);

    `uvm_info(get_type_name(), "Executing build_phase: fetching virtual interface...", UVM_HIGH)
    if (!uvm_config_db #(virtual apb_if)::get(this, "", "apb_vif", vif)) begin
        `uvm_fatal("DRV_NOVIF", {"Virtual interface 'apb_vif' not found in config_db for: ", get_full_name()})
    end
  endfunction : build_phase

  virtual task drive_item(apb_seq_item item);
    int timeout_cnt;
    `uvm_info("Starting items driving", $sformatf("Driving items to -> PADDR = %02h, PWRITE = %02h, PWDATA = %02h", item.PADDR, item.PWRITE, item.PWDATA), UVM_HIGH)

    // state 1: SETUP phase
        vif.drv_cb.PSEL         <=   '1;
        vif.drv_cb.PENABLE      <=   '0;

        vif.drv_cb.PADDR        <=    item.PADDR;
        vif.drv_cb.PWRITE       <=    item.PWRITE;
     
      // guard PWDATA 
      if (item.PWRITE) begin
        vif.drv_cb.PWDATA       <=    item.PWDATA;
      end else begin
        vif.drv_cb.PWDATA       <=    '0;
      end

    @(vif.drv_cb); // clk edge! (transition from SETUP -> ACCESS)

    // state 2: ACCESS phase
      vif.drv_cb.PENABLE      <=   '1;

    @(vif.drv_cb); // clk edge!

      // wait for PREADY; watchdog stops the test if a slave holds it low for 1000 cycles
      timeout_cnt = 0;
      while (!vif.drv_cb.PREADY) begin
        @(vif.drv_cb);
        timeout_cnt = timeout_cnt +1; 
        if (timeout_cnt > 1000) begin
          `uvm_fatal("TIMEOUT", "PREADY has stayed 0 for 1000 cycles")
        end
      end

    // capture signals

    if (!item.PWRITE) begin // capture PRDATA only when PWRITE = 0 
      item.PRDATA           =    vif.drv_cb.PRDATA;
    end

      item.PSLVERR          =    vif.drv_cb.PSLVERR;

    // state 3: Back to IDLE phase
      vif.drv_cb.PSEL        <=    '0;
      vif.drv_cb.PENABLE     <=    '0;

      repeat (item.idle_cycles) @(vif.drv_cb);


    `uvm_info(get_type_name(),
      $sformatf("Driven transaction completed: %s", item.sprint()), UVM_HIGH)


  endtask : drive_item

  virtual task run_phase(uvm_phase phase);
    bit item_active;

    super.run_phase(phase);
    `uvm_info(get_type_name(), "Starting driver run_phase...", UVM_MEDIUM)

  // Init bus to 0 (clean state)
    vif.drv_cb.PSEL         <= '0;
    vif.drv_cb.PENABLE      <= '0;
    vif.drv_cb.PWRITE       <= '0;
    vif.drv_cb.PADDR        <= '0;
    vif.drv_cb.PWDATA       <= '0;

  // wait for reset to complete
    @(vif.drv_cb);
    if ($isunknown(vif.PRESETn)) begin
      `uvm_fatal("APB_DRIVER", $sformatf("PRESETn must be valid"))
    end
    
    forever begin 

    // wait for reset release
    wait (vif.PRESETn === '1);
    @(vif.drv_cb);

    // parallel threads: item_drive_thread && reset watchdog
    fork 
      begin : item_drive_thread
        forever begin
          seq_item_port.get_next_item(req);
          item_active = '1;
          drive_item(req);
          item_active = '0;
          seq_item_port.item_done();
        end
      end

      begin : reset_watchdog
        @(negedge vif.PRESETn);
      end
    join_any
    disable fork;

    // when reset happened
    `uvm_info(get_type_name(), "Reset during run: bus to IDLE", UVM_LOW)
      if (item_active) begin
        seq_item_port.item_done();
        item_active = '0;
      end
      // state to IDLE
      vif.drv_cb.PSEL     <= '0;
      vif.drv_cb.PENABLE  <= '0;
    
    end
    endtask: run_phase

endclass