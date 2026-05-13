//! Default interrupt vector stubs for the classic 8051 vector table.
//!
//! These handlers are symbolic placeholders for the prototype BSP. They are
//! linked into the fixed interrupt slots, but they currently spin forever rather
//! than returning with `RETI`, so enabling interrupts on real hardware will hang
//! in the first unimplemented handler that fires.

macro_rules! vector_stub {
    ($name:ident, $section:expr, $doc:expr) => {
        #[doc = $doc]
        #[no_mangle]
        #[link_section = $section]
        pub unsafe extern "C" fn $name() {
            loop {}
        }
    };
}

vector_stub!(
    __mcs51_vector_int0,
    ".vectors.0003_int0",
    "INT0 vector at 0x0003."
);
vector_stub!(
    __mcs51_vector_timer0,
    ".vectors.000B_timer0",
    "Timer0 vector at 0x000B."
);
vector_stub!(
    __mcs51_vector_int1,
    ".vectors.0013_int1",
    "INT1 vector at 0x0013."
);
vector_stub!(
    __mcs51_vector_timer1,
    ".vectors.001B_timer1",
    "Timer1 vector at 0x001B."
);
vector_stub!(
    __mcs51_vector_uart0,
    ".vectors.0023_uart0",
    "UART0 vector at 0x0023."
);
vector_stub!(
    __mcs51_vector_timer2,
    ".vectors.002B_timer2",
    "Timer2 vector at 0x002B."
);
