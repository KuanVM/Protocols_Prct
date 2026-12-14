class apb_coverage extends uvm_subscriber#(apb_seq_item);
  `uvm_component_utils(apb_coverage)

  bit         prev_valid; // check if any previous transactions
  bit         prev_write; // direction of prev transaction
  bit [31:0]  prev_addr;  // of previous transaction

  covergroup apb_cg with function sample(apb_seq_item packet, bit wr_rd_same);
    option.per_instance = 1;
    option.name         = "apb_cg";
    option.comment      = "functional coverage metrics APB Transaction";
    
    // coverpoint
    // 1
    cp_dir: coverpoint packet.PWRITE {
      bins write        =  {1'b1};
      bins read         =  {1'b0}; 
    }

    // 2
    cp_addr: coverpoint packet.PADDR {
      bins valid_regs[] = {8'h00, 8'h04, 8'h08, 8'h0C, 8'h10, 8'h14, 8'h18, 8'h1C};
      // addresses not aligned to 4 bytes
      bins unaligned    = {[0:'h1F]} with (item % 4 != 0);
      bins out_of_range = {['h20:$]};
    }
    
    // 3
    cx_dir_addr: cross cp_dir, cp_addr {
      ignore_bins not_valid = binsof(cp_addr.unaligned) || binsof(cp_addr.out_of_range);
    }
    
    // 4
    cp_err: coverpoint packet.PSLVERR {
      bins no_error     = {1'b0};
      bins error        = {1'b1};
    }

    // 5
    cx_addr_err: cross cp_err, cp_addr, cp_dir {
      ignore_bins ig_valid = binsof(cp_addr.valid_regs);
      ignore_bins ig_noerr = binsof(cp_err.no_error);

    }
    
    // 6
    cp_wdata: coverpoint packet.PWDATA iff (packet.PWRITE == 1'b1)  {
      bins min_value    = {32'h0000_0000};
      bins max_value    = {32'hFFFF_FFFF};
      bins others       = {[32'h1 : 32'hFFFF_FFFE]};
    }

    // 7
    cp_dir_transition: coverpoint packet.PWRITE {
      bins read_2_read    = (1'b0 => 1'b0); // Read after read
      bins write_2_read   = (1'b1 => 1'b0); // Read after write
      bins read_2_write   = (1'b0 => 1'b1); // Write after read
      bins write_2_write  = (1'b1 => 1'b1); // Write after write
    }

    // 8
    cp_gap: coverpoint packet.gap_cycles {
      bins back_to_back = {0};
      bins one_idle     = {1};
      bins multi_idle    = {[2:$]};
    }

    // 9
    cp_wr_rd_same: coverpoint wr_rd_same {
      bins wr_then_rd = {'1};
    }

  endgroup

  function new(string name = "apb_coverage", uvm_component parent = null);
    super.new(name, parent);
    apb_cg = new();    
  endfunction

  function void write(apb_seq_item t);   
    bit wr_rd_same;
    // wr_rd_same logic
    wr_rd_same = prev_valid && prev_write && !t.PWRITE && (t.PADDR == prev_addr) && !t.PSLVERR;

    // sample
    apb_cg.sample(t, wr_rd_same);

    // update "prev_transaction" for next time
    prev_valid = '1;
    prev_write = t.PWRITE;
    prev_addr  = t.PADDR;
  endfunction
endclass