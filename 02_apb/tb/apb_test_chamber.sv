class apb_base_test extends uvm_test;
  `uvm_component_utils(apb_base_test)

  apb_env       env;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    `uvm_info(get_type_name(), "Executing build_phase: creating apb_env...", UVM_HIGH)
    env = apb_env::type_id::create("env", this);
  endfunction

  virtual function void end_of_elaboration_phase(uvm_phase phase);
    super.end_of_elaboration_phase(phase);
    `uvm_info(get_type_name(), "Testbench Topology:", UVM_LOW)
    uvm_top.print_topology();
  endfunction

  virtual task run_phase(uvm_phase phase);
    apb_base_sequence seq;

    super.run_phase(phase);

    `uvm_info(get_type_name(), "Starting run_phase...", UVM_LOW)
    phase.raise_objection(this, "Starting apb_base_sequence in apb_base_test");

    // Drain time lets the last read reach the scoreboard
    phase.phase_done.set_drain_time(this, 50ns);

    seq = apb_base_sequence::type_id::create("seq");
    `uvm_info(get_type_name(), "Executing default sequence on env.agt.sqr...", UVM_MEDIUM)
    seq.start(env.agt.sqr);

    `uvm_info(get_type_name(), "Sequence finished. Dropping objection...", UVM_LOW)
    phase.drop_objection(this, "Completed apb_base_sequence in apb_base_test");
  endtask : run_phase

endclass : apb_base_test
  
class apb_sanity_test extends apb_base_test;
  `uvm_component_utils(apb_sanity_test)

  function new(string name = "apb_sanity_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction : new

     apb_wr_rd_seq seq;

  virtual task run_phase(uvm_phase phase);
    `uvm_info(get_type_name(), "Starting run_phase: executing apb_sanity_test...", UVM_LOW)
    phase.raise_objection(this, "Starting apb_sanity_test");

    phase.phase_done.set_drain_time(this, 50ns);

    seq = apb_wr_rd_seq::type_id::create("seq");
    seq.start(env.agt.sqr);

    `uvm_info(get_type_name(), "Wr_rd sequence completed. Dropping objection...", UVM_LOW)
    phase.drop_objection(this, "Completed apb_sanity_test");
  endtask : run_phase
endclass

class apb_sweep_test extends apb_base_test;
  `uvm_component_utils(apb_sweep_test)

  function new(string name = "apb_sweep_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction : new

     apb_sweep_seq seq;

  virtual task run_phase(uvm_phase phase);
    `uvm_info(get_type_name(), "Starting run_phase: executing apb_sweep_test...", UVM_LOW)
    phase.raise_objection(this, "Starting apb_sweep_test");

    phase.phase_done.set_drain_time(this, 50ns);

    seq = apb_sweep_seq::type_id::create("seq");
    seq.start(env.agt.sqr);

    `uvm_info(get_type_name(), "Sweep sequence completed. Dropping objection...", UVM_LOW)
    phase.drop_objection(this, "Completed apb_sweep_test");
  endtask : run_phase
endclass

class apb_rand_test extends apb_base_test;
  `uvm_component_utils(apb_rand_test)

  // Default number of random transactions; override with +NUM_TRANS=<n>
  int unsigned num_trans = 200;

  function new(string name = "apb_rand_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction : new

  // Overrides apb_base_test::run_phase completely.
  // Do NOT call super.run_phase(): the base version would start its own sequence first.
  virtual task run_phase(uvm_phase phase);
    apb_base_sequence seq;

    void'($value$plusargs("NUM_TRANS=%d", num_trans));

    phase.raise_objection(this, "Starting apb_rand_test");
    phase.phase_done.set_drain_time(this, 50ns);

    seq = apb_base_sequence::type_id::create("seq");
    seq.num_transactions = num_trans;          // after create, before start
    `uvm_info(get_type_name(), $sformatf("Running %0d random transactions", num_trans), UVM_LOW)
    seq.start(env.agt.sqr);

    `uvm_info(get_type_name(), "Random sequence completed. Dropping objection...", UVM_LOW)
    phase.drop_objection(this, "Completed apb_rand_test");
  endtask : run_phase
endclass : apb_rand_test

class apb_err_test extends apb_base_test;
  `uvm_component_utils(apb_err_test)

  function new(string name = "apb_err_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction : new

  
  virtual task run_phase(uvm_phase phase);
    apb_err_seq seq;


    phase.raise_objection(this, "Starting apb_err_test");
    phase.phase_done.set_drain_time(this, 50ns);

    seq = apb_err_seq::type_id::create("seq");
    `uvm_info(get_type_name(), "Starting error sequences (0x02, 0x05, 0x20, 0x100)", UVM_LOW)
    seq.start(env.agt.sqr);

    `uvm_info(get_type_name(), "Sequence completed. Dropping objection...", UVM_LOW)
    phase.drop_objection(this, "Completed apb_err_test");
  endtask : run_phase
endclass : apb_err_test


class apb_boundary_test extends apb_base_test;
  `uvm_component_utils(apb_boundary_test)

  function new(string name = "apb_boundary_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction : new

  virtual task run_phase(uvm_phase phase);
    apb_boundary_seq seq;

    phase.raise_objection(this, "Starting apb_boundary_test");
    phase.phase_done.set_drain_time(this, 50ns);

    seq = apb_boundary_seq::type_id::create("seq");
    seq.start(env.agt.sqr);

    phase.drop_objection(this, "Completed apb_boundary_test");
  endtask : run_phase
endclass : apb_boundary_test

// -----------------------------------------------------------------------------
// apb_reset_test (T024): assert PRESETn in the middle of an ACCESS phase.
//   1. fill   : write A5A5_000i to all 8 registers.
//   2. fill2  : write 5A5A_000i to all 8 registers; while the write to CUT_ADDR
//               is in ACCESS, request a reset (tb_top drives PRESETn low).
//   3. chk    : read all 8 registers. Expected value per register:
//               fill2.landed[i] ? fill2.data[i] : 0
//               -> regs before CUT_ADDR: cleared by reset         (0)
//               -> reg at CUT_ADDR     : write cut by reset       (0)
//               -> regs after CUT_ADDR : rewritten after release  (5A5A_000i)
// Also checks that the driver recovers: the first transfer after reset must have
// a SETUP phase (a_R2 in apb_sva fires otherwise).
// -----------------------------------------------------------------------------
class apb_reset_test extends apb_base_test;
  `uvm_component_utils(apb_reset_test)

  localparam bit [31:0] CUT_ADDR = 'h0C;   // write index 3 is cut by the reset

  virtual apb_if vif;
  uvm_event      rst_ev;

  function new(string name = "apb_reset_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction : new

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db #(virtual apb_if)::get(this, "", "apb_vif", vif))
      `uvm_fatal("TEST_NOVIF", {"Virtual interface 'apb_vif' not found in config_db for: ", get_full_name()})
    rst_ev = uvm_event_pool::get_global("apb_reset_req");   // same name as tb_top
  endfunction

  virtual task run_phase(uvm_phase phase);
    apb_fill_seq       fill, fill2;
    apb_check_regs_seq chk;
    string             s;

    phase.raise_objection(this, "Starting apb_reset_test");
    phase.phase_done.set_drain_time(this, 50ns);

    // 1. fill all 8 registers
    fill = apb_fill_seq::type_id::create("fill");
    fill.start(env.agt.sqr);

    // 2. fill again, reset while the write to CUT_ADDR is in ACCESS
    fill2 = apb_fill_seq::type_id::create("fill2");
    fill2.data_base = 32'h5A5A_0000;
    fork
      fill2.start(env.agt.sqr);
      begin
        // Raw signals, not mon_cb: the driver raises PENABLE 1ns after the
        // posedge, so this wakes up inside the ACCESS cycle, before the edge
        // that would complete the transfer.
        wait (vif.PSEL === 1'b1 && vif.PENABLE === 1'b1 && vif.PADDR === CUT_ADDR);
        `uvm_info(get_type_name(), $sformatf("Requesting reset during ACCESS to 0x%02h", CUT_ADDR), UVM_LOW)
        rst_ev.trigger();
      end
    join

    if (!rst_ev.is_on())
      `uvm_error(get_type_name(), "Reset was never requested: test did not exercise mid-transfer reset")

    // 3. read back and compare
    chk = apb_check_regs_seq::type_id::create("chk");
    foreach (chk.exp[i]) begin
      chk.exp[i] = fill2.landed[i] ? fill2.data[i] : 32'h0;
      s = {s, $sformatf("\n  0x%02h landed=%0b exp=0x%08h", i*4, fill2.landed[i], chk.exp[i])};
    end
    `uvm_info(get_type_name(), {"Expected register state after reset:", s}, UVM_LOW)
    chk.start(env.agt.sqr);

    phase.drop_objection(this, "Completed apb_reset_test");
  endtask : run_phase
endclass : apb_reset_test

// -----------------------------------------------------------------------------
// apb_addr_walk_test: out-of-range addresses with one bit set, bits 5..31
// (vPlan L9). Toggles every PADDR bit and catches a partial address decode.
// -----------------------------------------------------------------------------
class apb_addr_walk_test extends apb_base_test;
  `uvm_component_utils(apb_addr_walk_test)

  function new(string name = "apb_addr_walk_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction : new

  virtual task run_phase(uvm_phase phase);
    apb_addr_walk_seq seq;

    phase.raise_objection(this, "Starting apb_addr_walk_test");
    phase.phase_done.set_drain_time(this, 50ns);

    seq = apb_addr_walk_seq::type_id::create("seq");
    `uvm_info(get_type_name(), "Walking-one out-of-range addresses, bits 5..31", UVM_LOW)
    seq.start(env.agt.sqr);

    phase.drop_objection(this, "Completed apb_addr_walk_test");
  endtask : run_phase
endclass : apb_addr_walk_test
