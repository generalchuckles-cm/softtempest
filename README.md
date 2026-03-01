## What is this?

This is a one day project I made designed to use the Soft-TEMPEST exploit to use 0x80 on legacy x86 PCs to emit RF. This example demonstrates it with a simple keyboard synth.
Different motherboards will output on different frequencies, for example my Dell Inspiron 1525 outputs on 900KHz AM, though laptops and computers can range from 500KHz-1.5MHz

## Legality
This project is a legal grey area. Use at your own risk.

## How?

IO Port 0x80 is only used for POST and is otherwise safe to write too. By overloading the bus and decoupling the PIC from the ISRs you can effectively send in any kind of square wave. This can leak especially with high modulation.
This is also why you can hear garbage sound when a device before the UEFI era on the same KHz emits this. It is writing data like this utility does

## Why?

I was bored, wanted a funny way to output RF, and with the help of some AI, built this. This is a simple demonstration of Soft-TEMPEST.
