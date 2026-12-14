`uvm_analysis_imp_decl(_rst)

class apb_scoreboard extends uvm_scoreboard;
  `uvm_component_utils(apb_scoreboard)

  // Port to receive seq_items from monitor
  uvm_tlm_analysis_fifo #(apb_seq_item) mon_fifo;
  uvm_analysis_imp_rst #(bit, apb_scoreboard) rst_export;


  // Decl reference model (an associative arr to mimic the registers)
  bit [31:0] ref_memory [bit [31:0]];

  // counters
  int match_cnt     = 0;
  int mismatch_cnt  = 0;
  int write_cnt     = 0;
  int read_cnt      = 0;
  int reset_cnt = 0;

  function new(string name = "apb_scoreboard", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    mon_fifo  = new("mon_fifo", this);
    rst_export = new("rst_export", this);
  endfunction

  // whenever monitor is written into rst_ap, this function is called
  function void write_rst(bit b);
    ref_memory.delete();               // the DUT clears every register on reset
    reset_cnt++;
    `uvm_info("SCB_RESET", $sformatf("Reset #%0d: reference model cleared", reset_cnt), UVM_LOW)
  endfunction

  virtual task run_phase(uvm_phase phase);
    apb_seq_item item;
    bit [31:0] expected_data;
    bit        expected_error;

    forever begin
      mon_fifo.get(item);

      // check address legality
      // PSLVERR logic check
      expected_error = ((item.PADDR > 'h1C) || (item.PADDR[1:0] != 2'b00));

      if (item.PSLVERR !== expected_error) begin
        `uvm_error("SCB_ERR_MISMATCH", $sformatf("Addr 0x%0h: Expected PSLVERR=%0b, got %0b", 
              item.PADDR, expected_error, item.PSLVERR))
      end

      // handle illegal address, write, read
      if (expected_error) begin
        continue; // skipping transaction 
      end else begin
        if (item.PWRITE) begin
        ref_memory[item.PADDR]  = item.PWDATA;
        write_cnt++;
        `uvm_info("SCB_WRITE", $sformatf("Wrote 0x%08h to Addr 0x%02h", item.PWDATA, item.PADDR), UVM_HIGH)
      end else begin
        if (ref_memory.exists(item.PADDR)) begin
            expected_data = ref_memory[item.PADDR];
          end else begin
            expected_data = 32'h0; // Reset default
          end
          read_cnt++;
          if (item.PRDATA === expected_data) begin
            match_cnt++;
            `uvm_info("SCB_MATCH", $sformatf("Read Addr 0x%02h: Data matched 0x%08h", item.PADDR, item.PRDATA), UVM_HIGH)
          end else begin
             mismatch_cnt++;
            `uvm_error("SCB_MISMATCH", $sformatf("Read Addr 0x%02h: Expected 0x%08h, got 0x%08h", item.PADDR, expected_data, item.PRDATA))
          end
        end
      end
      end
  endtask

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);


    `uvm_info(get_type_name(), "==================================================", UVM_LOW)
    `uvm_info(get_type_name(), "              APB SCOREBOARD SUMMARY              ", UVM_LOW)
    `uvm_info(get_type_name(), "==================================================", UVM_LOW)
    `uvm_info(get_type_name(), $sformatf("  Total Writes Processed : %0d", write_cnt), UVM_LOW)
    `uvm_info(get_type_name(), $sformatf("  Total Reads Verified   : %0d", read_cnt), UVM_LOW)
    `uvm_info(get_type_name(), $sformatf("  Data Matches           : %0d", match_cnt), UVM_LOW)
    `uvm_info(get_type_name(), $sformatf("  Data Mismatches        : %0d", mismatch_cnt), UVM_LOW)
    `uvm_info(get_type_name(), "==================================================", UVM_LOW)

    if (mismatch_cnt > 0) begin
      `uvm_error(get_type_name(), $sformatf("SCOREBOARD CHECK FAILED: %0d mismatches detected!", mismatch_cnt))
    end else begin
      `uvm_info(get_type_name(), "SCOREBOARD CHECK PASSED: Zero mismatches detected.", UVM_LOW)
    end
  endfunction
endclass