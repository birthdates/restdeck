NIM ?= nim
NIM_FLAGS ?= --hints:off --warnings:on --path:src
RELEASE_FLAGS ?= -d:release --opt:speed --hints:off --path:src

.PHONY: all build release test bench run demo clean

all: build

build:
	@mkdir -p bin
	$(NIM) c $(NIM_FLAGS) -o:bin/restdeck src/restdeck.nim

release:
	@mkdir -p bin
	$(NIM) c $(RELEASE_FLAGS) -o:bin/restdeck src/restdeck.nim

test:
	@mkdir -p bin
	$(NIM) c $(NIM_FLAGS) -r tests/test_core.nim

bench: build
	./bin/restdeck bench

run: build
	./bin/restdeck

demo: build
	./bin/restdeck --demo-snapshot

clean:
	rm -rf bin nimcache
