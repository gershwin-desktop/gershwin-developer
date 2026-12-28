# brcmfmac (BCM43455 SDIO) findings

Verify against the current driver in nextbsd-kernel-extensions; some of this
may be merged.

- Under load the firmware sends RX **superframes** on SDPCM channel 3 (8 to
  16.5 KB, often after a 16-22 byte glom descriptor with flag 0x80 in the
  channel byte), even with `bus:rxglom` = 0. They must be split; dropping them
  caused most packet loss.
- A "bad header" may be a big frame: check `(len ^ ~len) == 0xffff` before
  calling it corrupt.
- Adaptive 2 ms / 50 ms blind F2 polling is stable. These hung the Pi hard
  under load (before superframes were handled): re-reading F2 three times with
  100 us gaps after each frame, and acking SD_REG_INTSTATUS every poll while
  card interrupts are enabled in CCCR but not in the SDHCI.
- sdiob has no SDIO card interrupt method.
- RX: one multi-block CMD53 per frame cuts bus time about 6x compared with
  64-byte commands. mmccam clocks SDIO at 25 MHz only (mmc_xpt.c
  SDIO_FULLSPEED_FREQ, no high speed).
- After a warm reboot the chip can stay wedged ("firmware too large (... >
  0)", "clock enable timeout (clkval=0x52)"); only another reboot or power
  cycle clears it.
