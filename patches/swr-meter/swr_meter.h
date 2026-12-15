/* Host reference for meter.s. Inputs are synthetic detector bytes. */
#ifndef FT891_SWR_METER_H
#define FT891_SWR_METER_H

#include <stdbool.h>
#include <stdint.h>

enum { SWR_HIGH = 254, SWR_INVALID = 255 };

struct swr_tenths {
    uint8_t floor, ceiling;
};

/* Both inputs in the same units: corrected bytes or Q7 counts. */
static inline struct swr_tenths swr_ratio(uint16_t f, uint16_t r)
{
    uint32_t n = 10u * ((uint32_t)f + r);
    if (r >= f || n > 99u * (uint32_t)(f - r))
        return (struct swr_tenths){ SWR_HIGH, SWR_HIGH };
    uint16_t d = f - r;
    return (struct swr_tenths){ n / d, (n + d - 1u) / d };
}

/* Preserve the ATAS coarse floor, settled ceiling and high clamp. */
static inline struct swr_tenths swr_corrected(uint8_t f, uint8_t r)
{
    if (f < 10u) return (struct swr_tenths){ SWR_INVALID, SWR_INVALID };
    struct swr_tenths value = swr_ratio(f, r);
    if (value.floor == SWR_HIGH) return (struct swr_tenths){ 99, 99 };
    return value;
}

/* Qualification is the producer's responsibility, not inferred from bytes. */
static inline struct swr_tenths swr_sample(uint8_t f, uint8_t r, uint8_t scale,
                                           uint8_t qualified)
{
    if (qualified != 1 || f < 10 || f == 255 || r == 255 || !scale || scale == 255)
        return (struct swr_tenths){ SWR_INVALID, SWR_INVALID };
    return swr_ratio(f * 128u, r * (uint16_t)scale);
}

#endif
