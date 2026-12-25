OCAMLC ?= ocamlc
N ?= 20
STEPS ?= 1000
INIT ?= uniform

.PHONY: test run clean

test:
	$(OCAMLC) -o test_simulation.exe simulation.ml test_simulation.ml
	./test_simulation.exe

run:
	$(OCAMLC) -I +graphics -o thomson.exe graphics.cma simulation.ml thomson.ml main.ml
	./thomson.exe $(N) $(STEPS) $(INIT)

clean:
	rm -f *.cmi *.cmo *.exe
