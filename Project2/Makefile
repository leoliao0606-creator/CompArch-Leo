TOP      = top
PCF_FILE = iceBlinkPico.pcf
PROG    ?= programs/build/rv32i_test
EXPECT  ?=

CC_RV32      = clang --target=riscv32 -march=rv32i -mno-relax
OBJCOPY_RV32 = /usr/lib/llvm-19/bin/llvm-objcopy

TESTS = test_alu_r test_alu_i test_upper test_branch test_jump test_load_store test_cpp_bench test_fib

RTL_SRCS = \
	rtl/rv32i_pkg.sv \
	rtl/memory.sv \
	rtl/alu.sv \
	rtl/regfile.sv \
	rtl/imm_gen.sv \
	rtl/branch_cmp.sv \
	rtl/control.sv \
	rtl/cpu.sv \
	rtl/top.sv

.PHONY: sim_alu sim test asm build prog clean

programs/build/%0.txt: programs/%.s
	mkdir -p programs/build
	$(CC_RV32) -c $< -o programs/build/$*.o
	$(OBJCOPY_RV32) -O binary programs/build/$*.o programs/build/$*.bin
	python3 tools/bin2mem.py programs/build/$*.bin programs/build/$*
	rm -f programs/build/$*.o programs/build/$*.bin

asm: $(addprefix programs/build/,$(addsuffix 0.txt,$(TESTS)))

sim_alu:
	iverilog -g2012 -o alu_tb.vvp rtl/rv32i_pkg.sv rtl/alu.sv tb/alu_tb.sv
	vvp alu_tb.vvp

sim: $(PROG)0.txt
	iverilog -g2012 -o cpu_tb.vvp -P cpu_tb.PROG=\"$(PROG)\" $(RTL_SRCS) tb/cpu_tb.sv
	vvp cpu_tb.vvp $(if $(EXPECT),+EXPECT=$(EXPECT))

test: asm
	@for t in $(TESTS); do \
		echo "=== Running $$t ==="; \
		$(MAKE) --no-print-directory sim PROG=programs/build/$$t EXPECT=programs/$$t.expect || exit 1; \
	done

build: $(PROG)0.txt
	yosys -q -p "read_verilog -sv $(RTL_SRCS); chparam -set PROG \"$(PROG)\" $(TOP); synth_ice40 -top $(TOP) -json $(TOP).json"
	nextpnr-ice40 --up5k --package sg48 --json $(TOP).json --pcf $(PCF_FILE) --asc $(TOP).asc
	icepack $(TOP).asc $(TOP).bin

prog:
	dfu-util --device 1d50:6146 --alt 0 -D $(TOP).bin -R

clean:
	rm -f $(TOP).blif $(TOP).asc $(TOP).json $(TOP).bin *.vvp *.vcd a.out
	rm -f programs/build/*.o programs/build/*.bin
