#include <stdio.h>
#include <stdint.h>
#include <fcntl.h>
#include <sys/mman.h>
#include <unistd.h>


#define HW_REGS_BASE 0xFF200000
#define HW_REGS_SPAN 0x00001000


// sample_ram_bridge offset
#define RAM_ADDR_OFFSET 0x10
#define RAM_DATA_OFFSET 0x14


#define NUM_SAMPLES 1024


int main()
{
    int fd;
    void *virtual_base;


    fd = open("/dev/mem", (O_RDWR | O_SYNC));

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


    volatile uint32_t *ram_addr =
        (volatile uint32_t *)(virtual_base + RAM_ADDR_OFFSET);


    volatile uint32_t *ram_data =
        (volatile uint32_t *)(virtual_base + RAM_DATA_OFFSET);



    // Output CSV format for Python
    for(int i=0;i<NUM_SAMPLES;i++)
    {
        *ram_addr = i;

        printf("%d", *ram_data & 0xFFF);

        if(i != NUM_SAMPLES-1)
            printf(",");

    }


    printf("\n");


    munmap(virtual_base, HW_REGS_SPAN);
    close(fd);


    return 0;
}