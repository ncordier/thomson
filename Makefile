OCAMLC ?= ocamlc
N ?= 20
STEPS ?= 1000
INIT ?= uniform
ARGS ?=

.PHONY: test build graphics-build run headless check test-js clean

test:
	$(OCAMLC) -o test_simulation.exe simulation.ml optimizer.ml test_simulation.ml
	./test_simulation.exe

build:
	$(OCAMLC) -o thomson-headless.exe simulation.ml optimizer.ml cli.ml main.ml

graphics-build:
	$(OCAMLC) -I +graphics -o thomson.exe graphics.cma simulation.ml optimizer.ml cli.ml thomson.ml graphics_main.ml

run: graphics-build
	./thomson.exe $(N) $(STEPS) $(INIT) $(ARGS)

headless: build
	./thomson-headless.exe $(N) $(STEPS) $(INIT) $(ARGS)

check: test build
	./thomson-headless.exe --seed 42 --format json 4 25 spiral > /dev/null
	./thomson-headless.exe --seed 42 --format csv --method multistart --restarts 2 4 25 uniform > /dev/null

test-js:
	node --check demo.js
	node --test test_demo.js

clean:
	rm -f *.cmi *.cmo *.exe
