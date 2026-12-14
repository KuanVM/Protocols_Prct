class apb_base_sequence extends uvm_sequence #(apb_seq_item);
  `uvm_object_utils(apb_base_sequence)

  int num_transactions = 100;

  function new(string name = "apb_base_sequence");
    super.new(name);
  endfunction

  virtual task body();
    `uvm_info(get_type_name(), $sformatf("Starting sequence execution with %0d transactions...", num_transactions), UVM_MEDIUM)

    repeat (num_transactions) begin
      req = apb_seq_item::type_id::create("req");

      start_item(req);

      if (!req.randomize()) begin
        `uvm_fatal("RND_FAIL", "Randomization failed in apb_base_sequence!")
      end

      finish_item(req);
    end

    `uvm_info(get_type_name(), "Completed sequence execution.", UVM_MEDIUM)
  endtask: body

  task do_write(bit [31:0] addrs, bit [31:0] data);
    req = apb_seq_item::type_id::create("req");
    start_item(req);

    if (!req.randomize() with {
      PWRITE == 1;
      PADDR == local::addrs;
      PWDATA == local::data;
    }) begin
      `uvm_fatal("RND_FAIL", "Randomization failed in do_write()!")
      end

    finish_item(req);
  endtask

  task do_read (bit [31:0] addrs, output bit [31:0] data, output bit err); 
      req = apb_seq_item::type_id::create("req");
      start_item(req);

      if (!req.randomize() with {
      PWRITE == 0;
      PADDR == local::addrs;
    }) begin
      `uvm_fatal("RND_FAIL", "Randomization failed in do_read()!")
      end
      
      finish_item(req);
      data = req.PRDATA;
      err  = req.PSLVERR;
  endtask

endclass: apb_base_sequence

class apb_wr_rd_seq extends apb_base_sequence;
  `uvm_object_utils(apb_wr_rd_seq)

  rand int unsigned num_trans;
  rand bit [31:0]   addrs; 
  rand bit [31:0]   wdata;  

  constraint c_rules {
    num_trans inside {[5:20]};
    addrs inside {[32'h0000_0000:32'h0000_001C]};
    addrs[1:0] == 2'b00;
  }

  function new(string name = "apb_wr_rd_seq");
    super.new(name);
  endfunction

  virtual task body();
    bit [31:0] rdata;
    bit err;
  
    if (!this.randomize(num_trans)) begin
      `uvm_fatal(get_type_name(), "Randomize num_trans failed!")
      end

    `uvm_info(get_type_name(), $sformatf("Starting %0d sequential Write-Read operations...", num_trans), UVM_LOW)      

    repeat (num_trans) begin
      if (!this.randomize(addrs, wdata)) begin
      `uvm_fatal(get_type_name(), "Randomize addrs & wdata failed!")
      end

      do_write(addrs, wdata);

      do_read(addrs, rdata, err);

      if (rdata !== wdata) begin
        `uvm_error(get_type_name(), $sformatf("MISMATCH at addrs=0x%08h | Expected=0x%08h | Actual=0x%08h", addrs, wdata, rdata))
      end else begin
        `uvm_info(get_type_name(), $sformatf("MATCH at addrs=0x%08h | Data=0x%08h", addrs, rdata), UVM_HIGH)
      end
    end
  endtask
endclass

class apb_sweep_seq extends apb_base_sequence;
  `uvm_object_utils(apb_sweep_seq)

  localparam int NUM_REGS = 8;

  rand int unsigned num_trans;
  constraint c_rules {
    num_trans inside {[5:20]};
  }

  function new(string name = "apb_sweep_seq");
    super.new(name);
  endfunction

  function bit [31:0] reg_pattern(int sweep, int idx);
    return (sweep * NUM_REGS + idx + 1) * 32'h0101_0101;
  endfunction

  virtual task body();
    bit [31:0] exp_data [NUM_REGS];
    bit [31:0] addr;
    bit [31:0] rdata;
    bit        err;

    if (!this.randomize(num_trans)) begin
      `uvm_fatal(get_type_name(), "Randomize num_trans failed!")
    end

    `uvm_info(get_type_name(), $sformatf("Starting %0d sweep operations...", num_trans), UVM_LOW)

    for (int s = 0; s < num_trans; s++) begin
      // Write phase: every register gets its own value for this sweep
      for (int i = 0; i < NUM_REGS; i++) begin
        addr        = i * 4;
        exp_data[i] = reg_pattern(s, i);
        do_write(addr, exp_data[i]);
      end

      // Read phase: compare each register with its own expected value
      for (int i = 0; i < NUM_REGS; i++) begin
        addr = i * 4;
        do_read(addr, rdata, err);
        if (rdata !== exp_data[i]) begin
          `uvm_error(get_type_name(), $sformatf("MISMATCH at addr=0x%08h | Expected=0x%08h | Actual=0x%08h", addr, exp_data[i], rdata))
        end else begin
          `uvm_info(get_type_name(), $sformatf("MATCH at addr=0x%08h | Data=0x%08h", addr, rdata), UVM_HIGH)
        end
      end
    end
  endtask
endclass

class apb_err_seq extends apb_base_sequence;
  `uvm_object_utils(apb_err_seq)

    rand bit [31:0]   wdata; 

  function new(string name = "apb_err_seq");
    super.new(name);
  endfunction

  virtual task body();
    bit [31:0] rdata;
    bit err;
  
     if (!this.randomize(wdata)) begin
      `uvm_fatal(get_type_name(), "Randomize addrs & wdata failed!")
      end

    `uvm_info(get_type_name(), $sformatf("Starting error sequence operations..."), UVM_LOW)      
      
      // unaligned addrs (0x02; 0x05)
      // do_write into a a valid address
      do_write('h00, wdata);

      do_write('h02, ~wdata);

      do_read('h02, rdata, err);

      if (rdata !== 0 || err !== 1) begin
        `uvm_error(get_type_name(), $sformatf("MISMATCH at addrs=0x02 | Expected rdata=0, PSLVERR=1 | Actual rdata=0x%08h PSLVERR=%0b", rdata, err))
      end else begin
        `uvm_info(get_type_name(), $sformatf("Error found at addrs=0x02 | Data=0x%08h | PSLVERR=%0b", rdata, err), UVM_HIGH)
      end

      do_read('h00, rdata, err);
      if (rdata !== wdata) begin
        `uvm_error(get_type_name(), $sformatf("MISMATCH at addrs=0x00 | Expected=0x%08h | Actual=0x%08h", wdata, rdata))
      end else begin
        `uvm_info(get_type_name(), $sformatf("MATCH at addrs=0x00 | Data=0x%08h", rdata), UVM_HIGH)
      end

      //-----------------
      do_write('h04, wdata);

      do_write('h05, ~wdata);

      do_read('h05, rdata, err);

      if (rdata !== 0 || err !== 1) begin
        `uvm_error(get_type_name(), $sformatf("MISMATCH at addrs=0x05 | Expected rdata=0, PSLVERR=1 | Actual rdata=0x%08h PSLVERR=%0b", rdata, err))
      end else begin
        `uvm_info(get_type_name(), $sformatf("Error found at addrs=0x05 | Data=0x%08h | PSLVERR=%0b", rdata, err), UVM_HIGH)
      end

      do_read('h04, rdata, err);
      if (rdata !== wdata) begin
        `uvm_error(get_type_name(), $sformatf("MISMATCH at addrs=0x04 | Expected=0x%08h | Actual=0x%08h", wdata, rdata))
      end else begin
        `uvm_info(get_type_name(), $sformatf("MATCH at addrs=0x04 | Data=0x%08h", rdata), UVM_HIGH)
      end

      //-----------------------------------------
      // out_of_range (0x20, 0x100)
      do_write('h10, wdata);

      do_write('h20, ~wdata);

      do_read('h20, rdata, err);

      if (rdata !== 0 || err !== 1) begin
        `uvm_error(get_type_name(), $sformatf("MISMATCH at addrs=0x20 | Expected rdata=0, PSLVERR=1 | Actual rdata=0x%08h PSLVERR=%0b", rdata, err))
      end else begin
        `uvm_info(get_type_name(), $sformatf("Error found at addrs=0x20 | Data=0x%08h | PSLVERR=%0b", rdata, err), UVM_HIGH)
      end

      do_read('h00, rdata, err);
      if (rdata !== wdata) begin
        `uvm_error(get_type_name(), $sformatf("MISMATCH at addrs=0x00 | Expected=0x%08h | Actual=0x%08h", wdata, rdata))
      end else begin
        `uvm_info(get_type_name(), $sformatf("MATCH at addrs=0x00 | Data=0x%08h", rdata), UVM_HIGH)
      end

      //----------------------------------------------------
      do_write('h18, wdata);

      do_write('h100, ~wdata);

      do_read('h100, rdata, err);

      if (rdata !== 0 || err !== 1) begin
        `uvm_error(get_type_name(), $sformatf("MISMATCH at addrs=0x100 | Expected rdata=0, PSLVERR=1 | Actual rdata=0x%08h PSLVERR=%0b", rdata, err))
      end else begin
        `uvm_info(get_type_name(), $sformatf("Error found at addrs=0x100 | Data=0x%08h | PSLVERR=%0b", rdata, err), UVM_HIGH)
      end

      do_read('h00, rdata, err);
      if (rdata !== wdata) begin
        `uvm_error(get_type_name(), $sformatf("MISMATCH at addrs=0x00 | Expected=0x%08h | Actual=0x%08h", wdata, rdata))
      end else begin
        `uvm_info(get_type_name(), $sformatf("MATCH at addrs=0x00 | Data=0x%08h", rdata), UVM_HIGH)
      end
  endtask
endclass 

// Boundary data: writes 0x00000000 and 0xFFFFFFFF, which random data almost never hits.
// Covers cp_wdata.min_value and cp_wdata.max_value.
class apb_boundary_seq extends apb_base_sequence;
  `uvm_object_utils(apb_boundary_seq)

  function new(string name = "apb_boundary_seq");
    super.new(name);
  endfunction

  virtual task body();
    bit [31:0] rdata;
    bit        err;
    bit [31:0] values[2] = '{32'h0000_0000, 32'hFFFF_FFFF};

    `uvm_info(get_type_name(), "Starting boundary data writes (0x00000000, 0xFFFFFFFF)...", UVM_LOW)

    foreach (values[i]) begin
      do_write('h04, values[i]);
      do_read ('h04, rdata, err);

      if (rdata !== values[i] || err !== 0) begin
        `uvm_error(get_type_name(), $sformatf("MISMATCH at addr=0x04 | Expected=0x%08h | Actual=0x%08h | PSLVERR=%0b",
                   values[i], rdata, err))
      end else begin
        `uvm_info(get_type_name(), $sformatf("MATCH at addr=0x04 | Data=0x%08h", rdata), UVM_HIGH)
      end
    end
  endtask : body
endclass : apb_boundary_seq

// -----------------------------------------------------------------------------
// apb_fill_seq: write a non-zero value to all 8 registers (0x00..0x1C).
// For each write it records whether the value survives a mid-run reset:
//   landed[i] = 1 : the write started after the reset was requested, so the
//                   driver issues it only after PRESETn is released -> it sticks.
//   landed[i] = 0 : the write finished before the reset (then got cleared) or
//                   was cut by the reset -> the register reads 0.
// -----------------------------------------------------------------------------
class apb_fill_seq extends apb_base_sequence;
  `uvm_object_utils(apb_fill_seq)

  bit [31:0] data_base = 32'hA5A5_0000;   // data[i] = data_base | i
  bit [31:0] data  [8];
  bit        landed[8];
  uvm_event  rst_ev;

  function new(string name = "apb_fill_seq");
    super.new(name);
  endfunction

  virtual task body();
    rst_ev = uvm_event_pool::get_global("apb_reset_req");
    for (int i = 0; i < 8; i++) begin
      data[i]   = data_base | i;
      landed[i] = rst_ev.is_on();          // sample BEFORE the write is issued
      do_write(i*4, data[i]);
    end
  endtask
endclass : apb_fill_seq

// -----------------------------------------------------------------------------
// apb_check_regs_seq: read all 8 registers and compare with exp[] (set by the
// test before start). The scoreboard checks the same reads independently.
// -----------------------------------------------------------------------------
class apb_check_regs_seq extends apb_base_sequence;
  `uvm_object_utils(apb_check_regs_seq)

  bit [31:0] exp[8];

  function new(string name = "apb_check_regs_seq");
    super.new(name);
  endfunction

  virtual task body();
    bit [31:0] rdata;
    bit        err;
    for (int i = 0; i < 8; i++) begin
      do_read(i*4, rdata, err);
      if (rdata !== exp[i] || err !== 0)
        `uvm_error(get_type_name(), $sformatf("MISMATCH at addr=0x%02h | Expected=0x%08h | Actual=0x%08h | PSLVERR=%0b",
                   i*4, exp[i], rdata, err))
      else
        `uvm_info(get_type_name(), $sformatf("MATCH at addr=0x%02h | Data=0x%08h", i*4, rdata), UVM_LOW)
    end
  endtask
endclass : apb_check_regs_seq

// -----------------------------------------------------------------------------
// apb_addr_walk_seq: walking-one out-of-range addresses (vPlan L9).
// For each bit k in 5..31, address 1 << k is out of range and must return
// PSLVERR = 1. PADDR[4:2] of these addresses is 0, so a decoder that ignores
// bit k would alias the access to register 0x00. The sequence writes a known
// value to 0x00, sends an error write with the inverted value to 1 << k, reads
// 1 << k (expect PSLVERR = 1, data 0), then reads 0x00 (expect the known value).
// -----------------------------------------------------------------------------
class apb_addr_walk_seq extends apb_base_sequence;
  `uvm_object_utils(apb_addr_walk_seq)

  function new(string name = "apb_addr_walk_seq");
    super.new(name);
  endfunction

  virtual task body();
    bit [31:0] addr, rdata;
    bit [31:0] wdata = 32'hC0DE_0000;
    bit        err;

    do_write('h00, wdata);                     // victim register

    for (int k = 5; k < 32; k++) begin
      addr = 32'h1 << k;

      do_write(addr, ~wdata);                  // error write, must be ignored
      do_read (addr, rdata, err);
      if (err !== 1'b1 || rdata !== 32'h0)
        `uvm_error(get_type_name(), $sformatf("Bit %0d: read 0x%08h returned PSLVERR=%0b data=0x%08h, expected PSLVERR=1 data=0",
                   k, addr, err, rdata))

      do_read ('h00, rdata, err);
      if (err !== 1'b0 || rdata !== wdata)
        `uvm_error(get_type_name(), $sformatf("Bit %0d: write to 0x%08h changed register 0x00: got 0x%08h, expected 0x%08h",
                   k, addr, rdata, wdata))
      else
        `uvm_info(get_type_name(), $sformatf("Bit %0d: 0x%08h rejected, register 0x00 intact", k, addr), UVM_HIGH)
    end
  endtask : body
endclass : apb_addr_walk_seq
