`timescale 1ns/1ps
module final_validation_tb;
  localparam integer N=131072, DB=5;
  logic clk=0, rst=1;
  logic [3:0] buttons=0;
  logic [15:0] sw=0;
  logic [7:0] din=0;
  wire tx;
  wire [15:0] led;
  basys3_top #(.DEBOUNCE_CYCLES(DB)) dut(
    .clk(clk), .btn_reset(rst), .btn_capture(buttons[0]),
    .btn_offload(buttons[1]), .btn_pre_trigger(buttons[2]),
    .btn_auto(buttons[3]), .sw(sw), .signal_in(din),
    .uart_tx_pin(tx), .led(led));
  always #5 clk=~clk;
  wire [3:0] presses={dut.auto_press,dut.pre_press,dut.offload_press,dut.capture_press};
  wire [16:0] ptr=dut.analyzer.current_write_address;
  wire en=dut.analyzer.sample_enable;
  wire wr=dut.analyzer.capture_enable;
  wire [1:0] state_id=dut.capture_state;
  integer active_clocks, active_bits;
  integer starts=0, sends=0, completions=0, frames=0;
  integer phase=0, baud_errors=0;
  logic [16:0] frozen;
  logic [7:0] expected [0:N-1];

  initial begin
    #1800000000;
    $fatal(1,"FAIL timeout phase=%0d starts=%0d transfers=%0d frames=%0d",phase,starts,sends,frames);
  end
  always @(posedge clk) if (!rst) begin
    if (dut.capture_start) starts=starts+1;
    if (dut.offload_start) begin
      sends=sends+1;
      frozen=ptr;
      assert (dut.capture_done && !wr && !dut.offload_busy)
        else $fatal(1,"FAIL unsafe offload start");
    end
    if (dut.offload_busy || dut.transfer_pending || dut.offload_done)
      assert ({wr,dut.capture_start,state_id,ptr} === {2'b00,2'b11,frozen})
        else $fatal(1,"FAIL offload interference ptr=%d expected=%d state=%b wr=%b start=%b",
                    ptr,frozen,state_id,wr,dut.capture_start);
    if (dut.offload_done) completions=completions+1;
  end

  task automatic reset_board(input integer rate_id,input integer kind);
    rst=1; buttons=0;
    active_clocks=0; active_bits=0;
    sw={8'ha5,kind==2,kind==1,3'd3,rate_id[2:0]};
    din=(kind==1)?8'h08:0;
    repeat(5) @(negedge clk);
    rst=0;
    assert ({led[15:11],tx}===6'b010001) else $fatal(1,"FAIL reset led=%h tx=%b",led,tx);
  endtask

  // Two synchronizer stages precede the consecutive stable samples.
  task automatic press(input integer key);
    buttons[key]=1;
    repeat(DB-1) begin
      @(negedge clk);
      assert (presses===0) else $fatal(1,"FAIL bounce key=%d",key);
    end
    buttons=0;
    repeat(DB+3) begin
      @(negedge clk);
      assert (presses===0) else $fatal(1,"FAIL short press key=%d",key);
    end
    buttons[key]=1;
    repeat(DB+1) begin
      @(negedge clk);
      assert (presses===0) else $fatal(1,"FAIL premature press key=%d",key);
    end
    @(negedge clk);
    assert (presses===(4'b1<<key)) else $fatal(1,"FAIL key=%d pulses=%b",key,presses);
    repeat(2*DB+3) begin
      @(negedge clk);
      assert (presses===0) else $fatal(1,"FAIL held key repeated key=%d",key);
    end
    buttons=0;
    repeat(DB+4) begin
      @(negedge clk);
      assert (presses===0) else $fatal(1,"FAIL release key=%d",key);
    end
  endtask

  task automatic check_rate(input integer code,input integer divisor);
    integer i;
    reset_board(code,0);
    for(i=1;i<=32*divisor;i=i+1) begin
      @(negedge clk);
      assert (en===(i%divisor==0))
        else $fatal(1,"FAIL divisor=%d cycle=%d enable=%b",divisor,i,en);
    end
    $display("PASS %0d MS/s 32 intervals of %0d clocks",100/divisor,divisor);
  endtask

  // Enter on the falling edge before the first possible write.
  // kind 0 rising, 1 falling, 2 exact pattern. Inject a rejected hit
  // three samples before the threshold and delay some legal hits to wrap.
  task automatic capture(input integer pre,input integer extra,input integer kind,input integer seed);
    integer i,j,target,base,addr;
    logic hit;
    logic [7:0] value;
    base=ptr;
    target=pre+extra;
    assert (dut.pre_trigger_count===pre[16:0]) else $fatal(1,"FAIL pre=%d got=%d",pre,dut.pre_trigger_count);
    for(i=0;i<N+extra;i=i+1) begin
      while(en===0) begin
        assert (wr===0) else $fatal(1,"FAIL write between samples");
        din=8'ha5;
        @(negedge clk);
      end
      addr=(base+i)%N;
      hit=(i==target || (pre>=3 && i==pre-3));
      value=(i*73)^(i>>7)^(i>>15)^(seed*41);
      if(i<=target) begin
        if(kind==2) value=hit?8'ha5:(value==8'ha5 ?8'ha4:value);
        else value[3]=(kind==1)^hit;
      end
      din=value;
      if(i>=extra) expected[i-extra]=value;
      @(posedge clk);
      assert (wr===1 && ptr===addr[16:0] && state_id===(i<=target?2'd1:2'd2))
        else $fatal(1,"FAIL sample=%d expected addr=%d got=%d wr=%b state=%b",i,addr,ptr,wr,state_id);
      if(i<=target)
        assert (dut.analyzer.trigger_hit===hit)
          else $fatal(1,"FAIL sample=%d expected hit=%b got=%b",i,hit,dut.analyzer.trigger_hit);
      @(negedge clk);
      assert (led[7:0]===value && dut.analyzer.buffer.buffer[addr]===value)
        else $fatal(1,"FAIL sample=%d expected=%h led=%h ram=%h",i,value,led[7:0],dut.analyzer.buffer.buffer[addr]);
      if(i<target) assert (state_id===1) else $fatal(1,"FAIL early trigger sample=%d",i);
      if(i==target)
        assert (state_id===2 && dut.analyzer.trigger_address===addr[16:0])
          else $fatal(1,"FAIL trigger expected=%d actual=%d state=%d",addr,dut.analyzer.trigger_address,state_id);
    end
    @(negedge clk);
    assert (state_id===3 && dut.capture_done===1 && wr===0 && ptr===(base+extra)%N &&
            ((dut.analyzer.trigger_address+N-ptr)%N)==pre)
      else $fatal(1,"FAIL completion expected pre=%d actual ptr=%d trigger=%d state=%d",pre,ptr,dut.analyzer.trigger_address,state_id);
    for(j=0;j<N;j=j+1)
      assert (dut.analyzer.buffer.buffer[(ptr+j)%N]===expected[j])
        else $fatal(1,"FAIL chronological index=%d expected=%h got=%h",j,expected[j],dut.analyzer.buffer.buffer[(ptr+j)%N]);
    $display("PASS capture rate_code=%d pre=%0d actual=%0d kind=%0d writes=%0d oldest=%0d verified=%0d",sw[2:0],pre,(dut.analyzer.trigger_address+N-ptr)%N,kind,N+extra,ptr,N);
  endtask

  task automatic run_capture(input integer pre,input integer extra,input integer kind,input integer seed);
    while(state_id!==1) @(negedge clk);
    capture(pre,extra,kind,seed);
  endtask

  // Sample the boundary at the edge that drives the final clock of a bit.
  logic boundary;
  always @(posedge clk)
    boundary <= dut.analyzer.transmitter.bit_tick;

  task automatic receive_all;
    integer width_clks, error_thirds, short_bits, long_bits;
    real baud;
    time bit_start;
    integer b,k,c;
    logic [7:0] rx;
    logic [9:0] bits;
    time t0,total_ns;
    total_ns=0; short_bits=0; long_bits=0;
    while(dut.offload_busy!==1) @(negedge clk);
    for(b=0;b<N;b=b+1) begin
      while(tx===1) begin
        assert (dut.offload_busy===1) else $fatal(1,"FAIL short transfer bytes=%d",b);
        @(negedge clk);
      end
      bits={1'b1,expected[b],1'b0};
      t0=$time;
      for(k=0;k<10;k=k+1) begin
        // Independent reference: ceiling of cumulative ideal clock count.
        width_clks=((active_bits+1)*100+2)/3-active_clocks;
        bit_start=$time;
        for(c=0;c<width_clks;c=c+1) begin
          assert (boundary===(c==width_clks-1))
            else $fatal(1,"FAIL bit=%d clock=%d expected width=%d tick=%b",active_bits,c,width_clks,boundary);
          assert (tx===bits[k] && dut.offload_busy===1)
            else $fatal(1,"FAIL byte=%d field=%d clock=%d expected=%b tx=%b busy=%b",b,k,c,bits[k],tx,dut.offload_busy);
          assert (dut.analyzer.uart_done===(k==9 && c==width_clks-1))
            else $fatal(1,"FAIL frame duration byte=%d field=%d clock=%d",b,k,c);
          if(c==16 && k>=1 && k<=8) rx[k-1]=tx;
          @(negedge clk);
        end
        width_clks=($time-bit_start)/10;
        assert (width_clks==33 || width_clks==34)
          else $fatal(1,"FAIL bit length %d",width_clks);
        if(width_clks==33) short_bits++; else long_bits++;
        active_clocks+=width_clks;
        active_bits++;
        error_thirds=3*active_clocks-100*active_bits;
        assert (error_thirds>=-3 && error_thirds<=3)
          else $fatal(1,"FAIL cumulative timing bit=%d error=%d thirds",active_bits,error_thirds);
      end
      assert (rx===expected[b] && tx===1 && dut.analyzer.uart_done===0)
        else $fatal(1,"FAIL byte=%d expected=%h rx=%h idle=%b",b,expected[b],rx,tx);
      // UART done is asserted on the last stop clock. Check the
      // observed implementation independently of the exact baud target.
      total_ns=total_ns+($time-t0);
      frames=frames+1;
    end
    while(dut.offload_done!==1) begin
      assert (tx===1) else $fatal(1,"FAIL extra frame");
      @(negedge clk);
    end
    assert (dut.offload_busy===0) else $fatal(1,"FAIL busy at done");
    baud=1.0e10*N/total_ns;
    $display("Active ns=%0d baud=%0.9f error=%0.9f%% 33 clocks=%0d 34 clocks=%0d cumulative error=%0d/3 clocks",total_ns,baud,(baud-3.0e6)/3.0e4,short_bits,long_bits,error_thirds);
    // Compare accumulated active time to ideal, allowing one clock
    // of endpoint quantization over the entire transfer.
    assert (total_ns*3>=N*10000-30 && total_ns*3<=N*10000+30)
      else begin
        baud_errors=baud_errors+1;
        $display("FAIL exact baud expected 3000000 actual %0.3f bps active_ns=%0d",1.0e10*N/total_ns,total_ns);
      end
    $display("PASS transfer %0d all %0d bytes, 8N1, 33/34 clocks/bit, cumulative=%0d",sends,N,frames);
  endtask

  integer rate_idx,q,m,prior;
  initial begin
    @(negedge clk);
    check_rate(0,1); check_rate(1,2); check_rate(2,4);
    check_rate(3,10); check_rate(4,20); check_rate(5,100);
    phase=1;
    for(rate_idx=0;rate_idx<=3;rate_idx=rate_idx+3)
      for(q=0;q<4;q=q+1) begin
        reset_board(rate_idx,q%3);
        for(m=0;m<((q+3)%4);m=m+1) press(2);
        prior=starts;
        fork
          press(0);
          run_capture(q*32768,0,q%3,q+rate_idx);
        join
        repeat(15) @(negedge clk);
        assert (starts==prior+1 && sends==0 && state_id===3)
          else $fatal(1,"FAIL manual single action");
      end
    phase=2;
    reset_board(0,2);
    fork
      press(0);
      run_capture(32768,37,2,10);
    join
    fork
      begin
        press(1); press(0); press(2); press(1);
        assert (led[15:14]===1) else $fatal(1,"FAIL selection changed during transfer");
      end
      receive_all();
    join
    repeat(20) @(negedge clk);
    assert (starts==9 && sends==1 && completions==1 && state_id===3)
      else $fatal(1,"FAIL manual counts %d %d %d",starts,sends,completions);
    $display("PASS manual capture/offload, button bounce, hold, release and busy interlock");
    phase=3;
    reset_board(0,0);
    fork
      press(3);
      run_capture(32768,71,0,11);
    join
    receive_all();
    run_capture(32768,131,0,12);
    receive_all();
    while(state_id!==1) @(negedge clk);
    assert (starts==12 && sends==3 && completions==3 && frames==3*N && dut.auto_mode===1)
      else $fatal(1,"FAIL auto totals starts=%d sends=%d done=%d frames=%d",starts,sends,completions,frames);
    $display("PASS auto two complete transfers and third arm, no writes or restarts during offload");
    if(baud_errors) $fatal(1,"FAIL exact baud in %0d transfers; all other checks passed",baud_errors);
    $display("PASS final validation");
    $finish;
  end
endmodule
