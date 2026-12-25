# ENDLESS LANDSCAPE (C64, Kick Assembler)
KICKASS ?= $(HOME)/KickAssembler/KickAss.jar
# personal settings (address of the Ultimate...): local.mk, not versioned
-include local.mk
ULTIMATE ?= c64-ultimate.local

build/landscape.prg: $(wildcard src/*.asm) build/landscape_data.asm
	java -jar $(KICKASS) src/landscape.asm -o $@ -odir ../build -vicesymbols -libdir build | tail -25
	@test -f $@

build/landscape_data.asm: tools/gen_data.py
	@mkdir -p build
	python3 tools/gen_data.py $@

vice: build/landscape.prg
	x64sc -autostartprgmode 1 -autostart $<

# Send the demo to the C64 Ultimate and run it
deploy: build/landscape.prg
	curl -sS -X POST --data-binary @$< http://$(ULTIMATE)/v1/runners:run_prg

d64: build/landscape.prg
	c1541 -format "landscape,ls" d64 build/landscape.d64 -write $< landscape

clean:
	rm -rf build
.PHONY: vice deploy d64 clean
