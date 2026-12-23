BLOOD := $(if $(wildcard .blood/bin/blood),.blood/bin/blood,blood)

.PHONY: test
test:
	$(BLOOD) check
	$(BLOOD) test

.PHONY: lint
lint:
	$(BLOOD) lint $(patsubst %/package.blood,%,$(wildcard pkg/*/package.blood pkg/*/*/package.blood apps/*/package.blood examples/*/package.blood))
	@if command -v bandage >/dev/null; then bandage; else echo "skipped: bandage is not installed"; fi

.PHONY: test-graph
test-graph:
	$(BLOOD) check pkg/bloodgraph
	$(BLOOD) lint pkg/bloodgraph
	$(BLOOD) test pkg/bloodgraph

EXAMPLES := agent refund wordcount

# Blood can stop a build when another one starts, so all builds share one job.
.PHONY: build
build:
	mkdir -p bin
	$(BLOOD) build crash_test.main -o ./bin/crash-test
	for x in $(EXAMPLES); do $(BLOOD) build $$x.main -o ./bin/$$x || exit 1; done

# Kill a durable program at random moments on the real disk, then let several processes race on one run.
.PHONY: test-crash
test-crash: build
	./bin/crash-test kill file 5
	./bin/crash-test kill sqlite 5
	./bin/crash-test race file 5
	./bin/crash-test race sqlite 5

# Draw the graph of each example again after a change.
.PHONY: graphs $(EXAMPLES:%=graph-%)
graphs: $(EXAMPLES:%=graph-%)
$(EXAMPLES:%=graph-%): graph-%: build
	./bin/$* graph > ./bin/$*.svg
	mv ./bin/$*.svg examples/$*/graph.svg

# The saved graphs must be the current ones.
.PHONY: test-graphs
test-graphs: build
	for x in $(EXAMPLES); do ./bin/$$x graph > ./bin/$$x.svg && cmp ./bin/$$x.svg examples/$$x/graph.svg || exit 1; done

# Restart a program that hangs, and give up on a step that always hangs.
.PHONY: test-watch watch-file watch-sqlite
test-watch: watch-file watch-sqlite
watch-file watch-sqlite: watch-%: build
	./bin/crash-test watch $*

# Random workflows with failing saves, crashes and restarts, on every saver.
.PHONY: soak
soak:
	$(BLOOD) test apps/crash-test -k 'storm in memory' --seeds 0:1000
	$(BLOOD) test apps/crash-test -k 'storm in files' --seeds 0:150
	$(BLOOD) test apps/crash-test -k 'storm in SQLite' --seeds 0:12
	$(BLOOD) test pkg/bloodgraph -k 'saving and restoring' --seeds 0:64

# Blood stops a test run when another one starts, so all test runs share one job.
.PHONY: tests
tests:
	$(MAKE) test
	$(MAKE) soak

# `make -j3 verify` runs the parts at the same time.
.PHONY: verify
verify: lint tests test-crash test-watch test-graphs
