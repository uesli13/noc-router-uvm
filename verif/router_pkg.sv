package router_pkg;

    import uvm_pkg::*;
    `include "uvm_macros.svh"
    import noc_params::*;
    import noc_params::BODY;   // BODY also exists in uvm_pkg; use the flit label

    typedef enum {MASTER_AGENT, SLAVE_AGENT} agent_mode_e;
    string PORT_NAMES[5] = '{"LOCAL", "NORTH", "SOUTH", "WEST", "EAST"};
    parameter int MAX_PACKET_LEN = 16;   // max flits per packet
    parameter time CLK_PERIOD = 10ns;

    `include "router_agent_config.sv"
    `include "router_seq_item.sv"
    // `include "router_sanity_seq.sv"
    `include "router_packet_seq.sv"
    `include "router_no_head_packet_seq.sv"
    `include "router_no_tail_packet_seq.sv"
    `include "router_multi_packet_seq.sv"
    `include "router_monitor.sv"
    `include "router_master_driver.sv"
    `include "router_slave_driver.sv"
    `include "router_agent.sv"
    `include "router_scoreboard.sv"
    `include "router_env.sv"
    `include "router_base_test.sv"
    `include "router_sanity_test.sv"
    `include "router_packet_test.sv"
    `include "router_multi_packet_test.sv"
    `include "router_contention_test.sv"
    `include "router_no_head_packet_test.sv"
    `include "router_no_tail_packet_test.sv"
    `include "router_vc_demotion_test.sv"
    `include "router_port_sweep_test.sv"
    `include "router_contention_sweep_test.sv"
    `include "router_vc_demotion_sweep_test.sv"
endpackage