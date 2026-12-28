#include <stdint.h>

int main(void)
{
    /* Fill the ULA attribute grid with bright green paper, black ink. */
    volatile uint8_t *attr = (volatile uint8_t *)0x5800;
    for (unsigned int i = 0; i < 32 * 24; ++i)
        attr[i] = 0x60;

    for (;;) {}
}
