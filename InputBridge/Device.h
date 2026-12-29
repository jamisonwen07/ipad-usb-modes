#pragma once
#include <stdint.h>
#include <stddef.h>

// One registered target per helper process. No device IDs on the command line.
int usb_bind(const char *id, int wireless);
int usb_enable_wifi(void);
int usb_next_frame(uint8_t *output, size_t capacity);
int usb_lock(void);  // 0 unlocked, 1 locked, -1 unknown
int usb_check_image(void); // 1 mounted, 2 needs preparation, 3 developer mode off
typedef size_t (*SignImage)(const uint8_t *, size_t, uint8_t *, size_t);
int usb_prepare(const uint8_t *manifest, size_t manifest_size, const uint8_t *image, size_t image_size,
                const uint8_t *trust, size_t trust_size, SignImage post);
int usb_input(void);
int usb_orientation(void);
int usb_touch(uint16_t x, uint16_t y, int pressed);
int usb_key(uint16_t usage);
int usb_open_receiver(void);
int usb_valid_file(int index, const uint8_t *bytes, size_t size);
int usb_reveal_developer_setting(void);
int usb_home(void);
