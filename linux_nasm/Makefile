NASM ?= nasm
CC   ?= gcc
CFLAGS ?= -O2 -Wall -Wextra
LDFLAGS ?= -no-pie

BUILD := build
TARGET := $(BUILD)/test
OBJ := $(BUILD)/tbox.o

all: $(TARGET)

$(BUILD):
	mkdir -p $(BUILD)

$(OBJ): src/tbox.asm | $(BUILD)
	$(NASM) -f elf64 -o $@ $<

$(TARGET): tests/test.c $(OBJ) include/tbox.h | $(BUILD)
	$(CC) $(CFLAGS) $(LDFLAGS) -I include -o $@ tests/test.c $(OBJ)

test: $(TARGET)
	./$(TARGET)

clean:
	rm -rf $(BUILD)

.PHONY: all test clean
