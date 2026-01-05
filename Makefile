CXX = clang++
CXXFLAGS = -std=c++20 -Ofast -DNDEBUG -fPIC -march=native -ggdb3 -pthread -Wno-deprecated-declarations -I./src/
LDFLAGS = -pthread -laio -lssl -lcrypto

ifndef PROJECT_DIR
$(error PROJECT_DIR is not set)
endif

ifndef BINDIR
BINDIR = $(PROJECT_DIR)/mage/bin
endif

# Uncomment for tfhe support
CXXFLAGS += -I$(PROJECT_DIR)/install/tfhe/include -DTFHE -I$(PROJECT_DIR)/osprey
LDFLAGS += -L$(PROJECT_DIR)/install/tfhe/lib -ltfhe-spqlios-fma -L$(PROJECT_DIR)/linux/tools/lib/bpf -l:libbpf.so -L$(PROJECT_DIR)/osprey/bin -l:libosprey.so -luring

# Uncomment for ckks support
CXXFLAGS += -DCKKS -I$(PROJECT_DIR)/install/oblivious-SEAL/include/SEAL-4.1 -I$(PROJECT_DIR)/osprey -I$(PROJECT_DIR)/install/yaml-cpp/include
LDFLAGS += -L$(PROJECT_DIR)/install/oblivious-SEAL/lib -l:libseal.so.4.1.1 -L$(PROJECT_DIR)/osprey/bin -l:libosprey.so -L$(PROJECT_DIR)/install/yaml-cpp/lib -lyaml-cpp -lboost_random

MAGE_DIRS = src src/dsl src/platform src/crypto src/crypto/ot src/memprog src/engine src/programs src/protocols src/util
MAGE_CPP_SOURCES = $(foreach dir,$(MAGE_DIRS),$(wildcard $(dir)/*.cpp))
MAGE_HEADERS = $(foreach dir,$(MAGE_DIRS),$(wildcard $(dir)/*.hpp))

MAGE_TEST_SOURCES = $(wildcard tests/*.cpp)
MAGE_EXECUTABLE_SOURCES = $(wildcard src/executables/*.cpp)
MAGE_EXECUTABLE_NAMES = $(foreach file,$(MAGE_EXECUTABLE_SOURCES),$(notdir $(basename $(file))))

MAGE_OBJECTS = $(addprefix $(BINDIR)/,$(MAGE_CPP_SOURCES:.cpp=.o))
TEST_OBJECTS = $(addprefix $(BINDIR)/,$(MAGE_TEST_SOURCES:.cpp=.o))
EXECUTABLES = $(addprefix $(BINDIR)/,$(MAGE_EXECUTABLE_NAMES))

LD_LIBRARY_PATH := $(shell $(PROJECT_DIR)/mage/setup_osprey_library_path.sh)
export LD_LIBRARY_PATH

.PHONY: clean

default: $(EXECUTABLES)

all: $(EXECUTABLES) lib tests

tests: $(BINDIR)/test

$(BINDIR)/test: $(MAGE_OBJECTS) $(TEST_OBJECTS)
	$(CXX) $(LDFLAGS) $+ -lboost_unit_test_framework -o $@

$(BINDIR)/tests/%.o: tests/%.cpp $(MAGE_HEADERS)
	mkdir -p $(dir $@)
	$(CXX) $(CXXFLAGS) -c $< -o $@

$(BINDIR)/%: $(MAGE_OBJECTS) $(BINDIR)/src/executables/%.o
	$(CXX) $(LDFLAGS) $+ -o $@

$(BINDIR)/src/%.o: src/%.cpp $(MAGE_HEADERS)
	mkdir -p $(dir $@)
	$(CXX) $(CXXFLAGS) -c $< -o $@

lib: $(MAGE_OBJECTS)
	mkdir -p $(BINDIR)/lib
	$(CXX) $(LDFLAGS) -shared $+ -o $(BINDIR)/lib/libmage.so
	ar rcs $(BINDIR)/lib/libmage.a $+

clean:
	rm -rf $(BINDIR) 2>/dev/null || true

image: $(BINDIR)/ubuntu-base-22.04-base-amd64.tar.gz $(BINDIR)/rootfs $(PROJECT_DIR)/osprey/bin $(EXECUTABLES)
	tar -xzf $< -C $(BINDIR)/rootfs
	cp $(PROJECT_DIR)/osprey/bin/osprey $(BINDIR)/rootfs/usr/bin
	cp $(EXECUTABLES) $(BINDIR)/rootfs/usr/bin
	$(shell $(PROJECT_DIR)/mage/setup_osprey_library.sh $(EXECUTABLES) $(PROJECT_DIR)/osprey/bin/osprey)
	cp $(PROJECT_DIR)/mage/real_statistics.sh $(BINDIR)/rootfs/usr/bin/real_statistics
	tar -czf $(BINDIR)/mage-ubuntu-22.04.tar -C $(BINDIR)/rootfs .

$(BINDIR)/ubuntu-base-22.04-base-amd64.tar.gz:
	cd $(BINDIR) && wget https://cdimage.ubuntu.com/ubuntu-base/releases/22.04.5/release/ubuntu-base-22.04-base-amd64.tar.gz

$(BINDIR)/rootfs:
	mkdir -p $@
