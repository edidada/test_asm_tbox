# linux_gas - build with GNU as / gcc on Linux x86-64 (SysV AMD64 ABI)

CC      = gcc
CFLAGS  = -O2 -Wall -Wextra
BUILD   = build
TARGET  = $(BUILD)/test

all: test

$(BUILD):
	mkdir -p $(BUILD)

$(BUILD)/tbox.o: src/tbox.S | $(BUILD)
	$(CC) -c -o $@ src/tbox.S

$(TARGET): tests/test.c $(BUILD)/tbox.o include/tbox.h | $(BUILD)
	$(CC) $(CFLAGS) -no-pie -I include -o $@ tests/test.c $(BUILD)/tbox.o

test: $(TARGET)
	./$(TARGET)

clean:
	rm -rf $(BUILD)

.PHONY: all test clean
