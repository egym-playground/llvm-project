#![no_std]
#![no_main]

use mcs51_rt::entry;

entry!(main);

fn main() -> ! {
    loop {}
}
