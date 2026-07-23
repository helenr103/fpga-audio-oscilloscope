TARGET = simple_reg_test

CC = arm-linux-gnueabihf-gcc

CFLAGS = -Wall -g

all: $(TARGET)

$(TARGET): simple_reg_test.o
	$(CC) $(CFLAGS) $^ -o $@

simple_reg_test.o: simple_reg_test.c
	$(CC) $(CFLAGS) -c $< -o $@

clean:
	rm -f $(TARGET) *.o