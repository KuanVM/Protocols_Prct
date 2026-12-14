
module tb_sva_proof;
  logic PCLK     ='0;
  logic PRESETn  ='0;
  always #5 PCLK = ~PCLK;

// local apb bus 
  logic        PSEL    ='0;
  logic        PENABLE ='0;
  logic        PWRITE  ='0;
  logic        PREADY  ='1;
  logic        PSLVERR ='0;
  logic [31:0] PADDR   ='0;
  logic [31:0] PWDATA  ='0;
  logic [31:0] PRDATA  ='0;

// rule under test
int unsigned rule = 0;

// checker under test: instantiate
apb_sva sva_inst (
  .PCLK(PCLK),
  .PRESETn(PRESETn),
  .PSEL(PSEL),
  .PENABLE(PENABLE),
  .PWRITE(PWRITE),
  .PREADY(PREADY),
  .PSLVERR(PSLVERR),
  .PADDR(PADDR),
  .PWDATA(PWDATA),
  .PRDATA(PRDATA)
  );

// ---------------------------------
// 1. 1 bus cycle, drive at posedge clk, checker will never samples a value that is changing
task automatic cyc(
  input logic        psel,
  input logic        penable,
  input logic        pwrite,
  input logic        pready,
  input logic [31:0] paddr,
  input logic [31:0] pwdata
);

@(posedge PCLK);
#1;
  PSEL    = psel;
  PENABLE = penable;
  PWRITE  = pwrite;
  PREADY  = pready;
  PADDR   = paddr;
  PWDATA  = pwdata;
endtask

// legal transfers 
task automatic legal_write(input logic [31:0] addr, input [31:0] data);
  cyc('1,'0,'1,'1,addr,data); // SETUP
  cyc('1,'1,'1,'1,addr,data); // ACCESS
  cyc('0,'0,'0,'1,'0,'0);     // IDLE 
endtask


task automatic legal_read(input logic [31:0] addr);
  cyc('1,'0,'0,'1,addr,'0); // SETUP
  cyc('1,'1,'0,'1,addr,'0); // ACCESS
  cyc('0,'0,'0,'1,'0,'0);   // IDLE
endtask

// Rules violation, each case break 1 rule, other rules're fine
localparam logic [31:0] A = 32'h0000_0004; //fixed addr that used thruout every violations
localparam logic [31:0] D = 32'h1234_5678; //same meaning as above

task automatic violate(input int unsigned n);
  case (n)
    1: begin
    // R1:  SETUP -> ACCESS in 1 cycle
    // VIO: SETUP -> IDLE
      cyc('1,'0,'1,'1,A,D); // SETUP
      cyc('0,'0,'1,'1,A,D); // IDLE
    end

    2: begin
    // R2:  Before PENABLE = 1, pre-phase must be SETUP
    // VIO: pre-phase = IDLE
      cyc('0,'0,'0,'1,'0,'0); // IDLE
      cyc('1,'1,'0,'1,A,D); // ACCESS
      cyc('0,'0,'0,'1,'0,'0); //
    end

    3: begin
    // R3: PADDR, PWRITE, PWDATA/, PSTRB, PPROT/ must be the same (SETUP -> ACCESS)
    // VIO: PADDR changes during ACCESS
      cyc('1,'0,'1,'1,A,D); // SETUP
      cyc('1,'1,'0,'1,A+4,D); // ACCESS
      cyc('0,'0,'0,'1,'0,'0); // IDLE
    end

    4: begin
    // R4: PSEL, PENABLE must be the same when PREADY = 0
    // VIO: them changes
      cyc('1,'0,'1,'1,A,D); // SETUP
      cyc('1,'1,'1,'0,A,D); // ACCESS, PREADY low
      cyc('0,'0,'1,'1,A,D); //both drop 
    end

    5: begin
    // R5: after ACCESS with PREADY high, PENABLE must drop on the next cycle
    // VIO: PENABLE stays high
      cyc('1,'0,'1,'1,A,D); // SETUP
      cyc('1,'1,'1,'1,A,D); // ACCESS, transfer done
      cyc('1,'1,'1,'1,A,D); // PENABLE still high
      cyc('0,'0,'0,'1,'0,'0); 
    end

    6: begin
    // R6: PENABLE must not be high without PSEL
    // VIO: PENABLE high without PSEL
      cyc('1,'0,'1,'1,A,D); // SETUP
      cyc('0,'1,'1,'1,A,D); // ACCESS, !PSEL && PENABLE
      cyc('0,'0,'1,'1,A,D);    // fields held
    end
      
    7: begin
    // R7: PWDATA must not be X during a write
    // VIO: PWDATA is X in SETUP & ACCESS
      cyc('1,'0,'1,'1,A,'x); // SETUP
      cyc('1,'1,'1,'1,A,'x); // ACCESS
      cyc('0,'0,'0,'1,'0,'0); 
    end

    8: begin
    // R8: PRDATA must not be X when a read done
    // VIO: PRDATA is X 
      PRDATA = 'x;
      cyc('1,'0,'0,'1,A,'0); // SETUP (read)
      cyc('1,'1,'0,'1,A,'0); // ACCESS (read), read done
      cyc('0,'0,'0,'1,'0,'0); // full end
      PRDATA ='0;
    end

    9: begin
    //R9: PADDR, PWRITE and PENABLE must not be X while PSEL is high
    //VIO: PADDR is X in SETUP & ACCESS
      cyc('1,'0,'1,'1,'x,D);   // SETUP PADDR = X
      cyc('1,'1,'1,'1,'x,D);   // ACCESS PADDR = X
      cyc('0,'0,'0,'1,'0,'0);
    end

    10: begin
    //R10: PREADY must rise within MAX_WAIT (16) cycles of ACCESS
    //VIO: increase MAX_WAIT(18)
      cyc('1,'0,'1,'1,A,D);   // SETUP
      cyc('1,'1,'1,'0,A,D);   // ACCESS, PREADY low
      repeat (18) cyc('1,'1,'1,'0,A,D);
      cyc('1,'1,'1,'1,A,D);
      cyc('0,'0,'0,'1,'0,'0);
    end

    11: begin
    //R11: PSLVERR must not be X when a transfer done
    //VIO: PSLVERR = 'x        
      PSLVERR = 'x;    // PSLVERR = X at completion
      cyc('1,'0,'1,'1, A, D);    // SETUP
      cyc('1,'1,'1,'1, A, D);    // ACCESS, transfer done
      cyc('0,'0,'0,'1,'0,'0);
      PSLVERR ='0;
    end

    12: begin
      //R12: PSEL must not be X
      //VIO: PSEL = 'x
      cyc('x,'0,'0,'1,'0,'0);
      cyc('0,'0,'0,'1,'0,'0);
    end

    default: ;// legal traffic only
  endcase
endtask

//----------------
//Main sequence
  initial begin
    if (!$value$plusargs("RULE=%d", rule)) rule = 0;

    PRESETn = '0;
    repeat (3) @(posedge PCLK);
    PRESETn = '1;
    @(posedge PCLK);

    legal_write(A, D);
    legal_read (A);

    violate(rule);

    repeat (5) @(posedge PCLK);   // time for the assertion to report
    $finish;
  end

endmodule

