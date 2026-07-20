#include <stdio.h>
#include <stdint.h>
#include <fcntl.h>
#include <sys/mman.h>
#include <unistd.h>

#define HW_REGS_BASE 0xFF200000
#define HW_REGS_SPAN 0x1000

int main()
{
    int fd;
    void *virtual_base;
    volatile uint32_t *simple_reg;

    fd = open("/dev/mem", O_RDWR | O_SYNC);

    if(fd == -1)
    {
        printf("ERROR opening /dev/mem\n");
        return 1;
    }

    virtual_base = mmap(NULL,
                        HW_REGS_SPAN,
                        PROT_READ | PROT_WRITE,
                        MAP_SHARED,
                        fd,
                        HW_REGS_BASE);

    if(virtual_base == MAP_FAILED)
    {
        printf("ERROR mmap failed\n");
        close(fd);
        return 1;
    }

    // simple_reg_0 is at offset 0x0 in the HPS lightweight bridge
    simple_reg = (uint32_t *)virtual_base;

    printf("simple_reg value = 0x%08X\n", *simple_reg);

    munmap(virtual_base, HW_REGS_SPAN);
    close(fd);

    return 0;
}
