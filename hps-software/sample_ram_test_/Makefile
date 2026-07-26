# Cross-compiler
CC = arm-linux-gnueabihf-gcc

# Source file
SRC = sample_ram_test.c

# Output executable
TARGET = sample_ram_test

# Compiler flags
CFLAGS = -Wall -O2 -std=gnu99

all: $(TARGET)

$(TARGET): $(SRC)
	$(CC) $(CFLAGS) $(SRC) -o $(TARGET)

clean:
	rm -f $(TARGET)