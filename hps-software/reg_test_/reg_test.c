#include <stdio.h>
#include <stdint.h>
#include <fcntl.h>
#include <sys/mman.h>
#include <unistd.h>

#define HW_REGS_BASE        0xFF200000
#define HW_REGS_SPAN        0x00001000

#define REG_ID_OFFSET       0x00
#define REG_CTRL_OFFSET     0x04
#define REG_STATUS_OFFSET   0x08
#define REG_TRIGLV_OFFSET   0x0C

int main() {

    int fd;
    void *virtual_base;

    // Open /dev/mem
    fd = open("/dev/mem", (O_RDWR | O_SYNC));
    if (fd == -1) {
        printf("ERROR: could not open /dev/mem\n");
        return 1;
    }

    // Map the FPGA registers
    virtual_base = mmap(NULL, HW_REGS_SPAN, (PROT_READ | PROT_WRITE),
                        MAP_SHARED, fd, HW_REGS_BASE);

    if (virtual_base == MAP_FAILED) {
        printf("ERROR: mmap() failed\n");
        close(fd);
        return 1;
    }

    // Pointers to each register
    volatile uint32_t *reg_id      = (volatile uint32_t *)(virtual_base + REG_ID_OFFSET);
    volatile uint32_t *reg_ctrl    = (volatile uint32_t *)(virtual_base + REG_CTRL_OFFSET);
    volatile uint32_t *reg_status  = (volatile uint32_t *)(virtual_base + REG_STATUS_OFFSET);
    volatile uint32_t *reg_triglv  = (volatile uint32_t *)(virtual_base + REG_TRIGLV_OFFSET);

    // -----------------------------
    // TEST 1: Read ID register
    // -----------------------------
    printf("ID Register      = 0x%08X\n", *reg_id);

    // -----------------------------
    // TEST 2: Write + read Control
    // -----------------------------
    *reg_ctrl = 0xA5A5A5A5;
    printf("Control Register = 0x%08X\n", *reg_ctrl);

    // -----------------------------
    // TEST 3: Read Status
    // -----------------------------
    printf("Status Register  = 0x%08X\n", *reg_status);

    // -----------------------------
    // TEST 4: Write + read Trigger Level
    // -----------------------------
    *reg_triglv = 512;
    printf("Trigger Level    = %u\n", *reg_triglv);

    // Cleanup
    munmap(virtual_base, HW_REGS_SPAN);
    close(fd);

    return 0;
}
