#include <stdio.h>
#include <stdint.h>
#include <fcntl.h>
#include <sys/mman.h>
#include <unistd.h>


#define HW_REGS_BASE 0xFF200000
#define HW_REGS_SPAN 0x00001000


// sample_ram_bridge offsets
#define SAMPLE_INDEX_OFFSET 0x10
#define SAMPLE_DATA_OFFSET  0x14


int main()
{
    int fd;
    void *virtual_base;


    // Open /dev/mem
    fd = open("/dev/mem", (O_RDWR | O_SYNC));

    if (fd == -1) {
        printf("ERROR: could not open /dev/mem\n");
        return 1;
    }


    // Map lightweight HPS-to-FPGA bridge
    virtual_base = mmap(NULL,
                        HW_REGS_SPAN,
                        (PROT_READ | PROT_WRITE),
                        MAP_SHARED,
                        fd,
                        HW_REGS_BASE);


    if (virtual_base == MAP_FAILED) {
        printf("ERROR: mmap failed\n");
        close(fd);
        return 1;
    }


    volatile uint32_t *sample_index =
        (volatile uint32_t *)(virtual_base + SAMPLE_INDEX_OFFSET);

    volatile uint32_t *sample_data =
        (volatile uint32_t *)(virtual_base + SAMPLE_DATA_OFFSET);



    printf("Sample RAM bridge test\n");
    printf("---------------------\n");


    // Test reading first few RAM locations
    for (uint32_t i = 0; i < 10; i++)
    {
        // Set RAM address
        *sample_index = i;


        // Read RAM data
        uint32_t value = *sample_data;


        printf("Address %u : Data = 0x%03X (%u)\n",
               i,
               value & 0xFFF,
               value & 0xFFF);
    }


    munmap(virtual_base, HW_REGS_SPAN);
    close(fd);


    return 0;
}