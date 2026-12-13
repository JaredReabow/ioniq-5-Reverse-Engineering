# Gen5W live eMMC capture: limits and verification

A live backup to a separate USB device can preserve the head unit's current storage for later recovery work. A running head unit cannot provide an atomic image of writable filesystems: sectors may change during a sequential read. Treat a live image as recovery evidence, not as a proven bootable clone. A consistent restore image requires a verified offline reader or rescue environment.

## Capture scope

The eMMC user area contains the partition table, active and alternate application and navigation slots, and writable state. The eMMC boot0 and boot1 areas are separate block devices and must be read separately. RPMB is hardware controlled and is not captured by an ordinary block read. Device identifiers and secure state may prevent transplanting an image to another unit.

Before capture, identify the source by block-device geometry and partition table, verify that the destination is a different physical device with enough free space, and record the boot ID, mount table, root and navigation pointers. Use a filesystem that supports an image larger than the source. Write to a new directory without overwriting prior backups. Run the copy at low CPU and disk priority and monitor the Home and navigation processes and available memory.

For each image, require the exact expected byte count, flush the destination, and save a full SHA-256 digest computed by reading the saved image. Mark an interrupted or failed image as incomplete. Verify the saved digest again before any restore. A hash of the saved file proves its readability and identity; it does not make live writable filesystem data atomic.

## Restore gate

Never write a raw image to the head unit while its source filesystem is mounted. First establish a tested offline or rescue environment, confirm the same unit and device geometry, and retain the original images and receipts. After an offline restore, verify partition layout, boot selection, navigation pointer, and application startup.

The 2026-12-14 physical-unit capture is documented in the private repository. At publication of this note, its full eMMC image was still copying and had not passed final size and hash checks.
