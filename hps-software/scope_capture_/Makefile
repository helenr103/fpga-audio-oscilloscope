# Cross-compiler
CC = arm-linux-gnueabihf-gcc

# Source file
SRC = scope_capture.c

# Output executable
TARGET = scope_capture

# Compiler flags (C99 required for for(int i=...))
CFLAGS = -Wall -O2 -std=gnu99

all: $(TARGET)

$(TARGET): $(SRC)
	$(CC) $(CFLAGS) $(SRC) -o $(TARGET)

clean:
	rm -f $(TARGET)