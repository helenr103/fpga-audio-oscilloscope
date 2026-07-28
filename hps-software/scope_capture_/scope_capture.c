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



    // Open output file
    FILE *file = fopen("samples.txt", "w");

    if(file == NULL)
    {
        printf("ERROR opening samples.txt\n");
        return 1;
    }


    // Capture samples
    for(int i = 0; i < NUM_SAMPLES; i++)
    {
        // tell FPGA which sample address to read
        *ram_addr = i;


        // read 12-bit sample
        uint32_t sample = (*ram_data) & 0xFFF;


        // write one sample per line
        fprintf(file, "%d\n", sample);
    }


    fclose(file);


    munmap(virtual_base, HW_REGS_SPAN);
    close(fd);


    printf("Captured %d samples\n", NUM_SAMPLES);

    
    return 0;
}