module cpu (
    input  logic        clk,
    input  logic        startup_reset,
    output logic [31:0] imem_address,
    input  logic [31:0] imem_data_out,
    output logic [31:0] dmem_address,
    output logic [31:0] dmem_data_in,
    output logic        dmem_wren,
    output logic [2:0]  funct3,
    input  logic [31:0] dmem_data_out
);

    // Architectural and internal registers (posedge clk only)
    rv32i_pkg::state_t state      = rv32i_pkg::ST_FETCH;
    rv32i_pkg::state_t next_state;

    logic [31:0] PC     = 32'h00001000;
    logic [31:0] IR     = 32'd0;
    logic [31:0] ALUOut = 32'd0;

    // Instruction fields
    logic [6:0] opcode;
    logic [4:0] rd;
    logic [2:0] funct3_ir;
    logic [4:0] rs1;
    logic [4:0] rs2;
    logic       funct7_5;

    assign opcode    = IR[6:0];
    assign rd        = IR[11:7];
    assign funct3_ir = IR[14:12];
    assign rs1       = IR[19:15];
    assign rs2       = IR[24:20];
    assign funct7_5  = IR[30];

    // Control signals
    rv32i_pkg::alu_src_a_t alu_src_a;
    rv32i_pkg::alu_src_b_t alu_src_b;
    logic [3:0]            alu_op;
    logic                  rf_we;
    rv32i_pkg::wb_sel_t    wb_sel;
    logic                  mem_we;
    rv32i_pkg::pc_sel_t    pc_sel;
    logic [2:0]            imm_src;
    logic                  illegal_op;

    // Datapath wires
    logic [31:0] rs1_val;
    logic [31:0] rs2_val;
    logic [31:0] imm_ext;
    logic [31:0] alu_a;
    logic [31:0] alu_b;
    logic [31:0] alu_y;
    logic        br_taken;
    logic [31:0] wb_data;
    logic [31:0] pc_plus4;
    logic [31:0] next_pc;
    logic        rf_wen;

    // Submodule instantiations
    control u_ctrl (
        .opcode     (opcode),
        .funct3     (funct3_ir),
        .funct7_5   (funct7_5),
        .alu_src_a  (alu_src_a),
        .alu_src_b  (alu_src_b),
        .alu_op     (alu_op),
        .rf_we      (rf_we),
        .wb_sel     (wb_sel),
        .mem_we     (mem_we),
        .pc_sel     (pc_sel),
        .imm_src    (imm_src),
        .illegal_op (illegal_op)
    );

    regfile u_rf (
        .clk (clk),
        .we  (rf_wen),
        .rs1 (rs1),
        .rs2 (rs2),
        .rd  (rd),
        .wd  (wb_data),
        .rd1 (rs1_val),
        .rd2 (rs2_val)
    );

    imm_gen u_imm (
        .inst    (IR),
        .imm_src (imm_src),
        .imm_ext (imm_ext)
    );

    alu u_alu (
        .a  (alu_a),
        .b  (alu_b),
        .op (alu_op),
        .y  (alu_y)
    );

    branch_cmp u_cmp (
        .a        (rs1_val),
        .b        (rs2_val),
        .br_type  (funct3_ir),
        .br_taken (br_taken)
    );

    // ALU input multiplexers
    assign alu_a = (alu_src_a == rv32i_pkg::ALU_A_PC)  ? PC      : rs1_val;
    assign alu_b = (alu_src_b == rv32i_pkg::ALU_B_IMM) ? imm_ext : rs2_val;

    // Writeback multiplexer
    always_comb begin
        case (wb_sel)
            rv32i_pkg::WB_ALU: wb_data = ALUOut;
            rv32i_pkg::WB_MEM: wb_data = dmem_data_out;
            rv32i_pkg::WB_PC4: wb_data = pc_plus4;
            rv32i_pkg::WB_IMM: wb_data = imm_ext;
            default:           wb_data = ALUOut;
        endcase
    end

    // Next PC logic
    assign pc_plus4 = PC + 32'd4;
    always_comb begin
        case (pc_sel)
            rv32i_pkg::PC_PC4:    next_pc = pc_plus4;
            rv32i_pkg::PC_BRANCH: next_pc = br_taken ? (PC + imm_ext) : pc_plus4;
            rv32i_pkg::PC_JAL:    next_pc = PC + imm_ext;
            rv32i_pkg::PC_JALR:   next_pc = ALUOut & 32'hFFFFFFFE;
            default:              next_pc = pc_plus4;
        endcase
    end

    // Memory access signals
    assign imem_address = PC;
    assign dmem_address = ALUOut;
    assign dmem_data_in = rs2_val;
    assign funct3       = funct3_ir;
    assign dmem_wren    = !startup_reset && (state == rv32i_pkg::ST_MEM) && mem_we;

    // Register file write enable gated by WB state
    assign rf_wen = !startup_reset && (state == rv32i_pkg::ST_WB) && rf_we;

    // Next-state logic (5-stage multicycle + HALT)
    always_comb begin
        case (state)
            rv32i_pkg::ST_FETCH:   next_state = rv32i_pkg::ST_DECODE;
            rv32i_pkg::ST_DECODE:  next_state = rv32i_pkg::ST_EXECUTE;
            rv32i_pkg::ST_EXECUTE: begin
                if (illegal_op) next_state = rv32i_pkg::ST_HALT;
                else            next_state = rv32i_pkg::ST_MEM;
            end
            rv32i_pkg::ST_MEM:     next_state = rv32i_pkg::ST_WB;
            rv32i_pkg::ST_WB:      next_state = rv32i_pkg::ST_FETCH;
            rv32i_pkg::ST_HALT:    next_state = rv32i_pkg::ST_HALT;
            default:               next_state = rv32i_pkg::ST_HALT;
        endcase
    end

    // Sequential state and datapath registers
    always_ff @(posedge clk) begin
        if (startup_reset) begin
            state  <= rv32i_pkg::ST_FETCH;
            PC     <= 32'h00001000;
            IR     <= 32'd0;
            ALUOut <= 32'd0;
        end else begin
            state <= next_state;

            case (state)
                rv32i_pkg::ST_DECODE: begin
                    IR <= imem_data_out;
                end
                rv32i_pkg::ST_EXECUTE: begin
                    ALUOut <= alu_y;
                end
                rv32i_pkg::ST_WB: begin
                    PC <= next_pc;
                end
                default: begin
                end
            endcase
        end
    end

endmodule
