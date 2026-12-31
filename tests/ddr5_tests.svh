// Legal traffic with error reporting of the checker switched on
class ddr5_traffic_test extends ddr5_base_test;
    `uvm_component_utils(ddr5_traffic_test)
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction
    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        cfg.report_errors = 1'b1;
    endfunction
    virtual task run_sequences();
        run_traffic();
        run_random(0);
    endtask
endclass

class ddr5_limit_test extends ddr5_base_test;
    `uvm_component_utils(ddr5_limit_test)
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction
    virtual task run_sequences();
        run_limit();
    endtask
endclass

class ddr5_state_test extends ddr5_base_test;
    `uvm_component_utils(ddr5_state_test)
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction
    virtual task run_sequences();
        run_state();
    endtask
endclass

class ddr5_random_test extends ddr5_base_test;
    `uvm_component_utils(ddr5_random_test)
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction
    virtual task run_sequences();
        run_random(20);
    endtask
endclass

class ddr5_full_test extends ddr5_base_test;
    `uvm_component_utils(ddr5_full_test)
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction
    virtual task run_sequences();
        run_traffic();
        run_limit();
        run_state();
        run_random(0);
        run_random(20);
    endtask
endclass
