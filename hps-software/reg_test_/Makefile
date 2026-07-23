CC = arm-linux-gnueabihf-gcc
CFLAGS = -Wall -O2
TARGET = reg_test
SRC = reg_test.c

all: $(TARGET)

$(TARGET): $(SRC)
	$(CC) $(CFLAGS) -o $(TARGET) $(SRC)

clean:
	rm -f $(TARGET)
