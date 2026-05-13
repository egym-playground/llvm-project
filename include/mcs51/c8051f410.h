/**
 * @file c8051f410.h
 * @brief Silicon Labs C8051F410 SFR definitions.
 *
 * Maps all Special Function Registers for the C8051F410 (25 MHz, 8KB SRAM,
 * 64KB Flash). Compatible with Keil C51 and SDCC naming conventions.
 *
 * @see Silicon Labs C8051F41x Reference Manual Rev 1.4
 */
#ifndef MCS51_C8051F410_H
#define MCS51_C8051F410_H

/* Standard 8051 SFRs */
#define ACC     (*((volatile unsigned char *)0xE0))  /**< Accumulator */
#define B       (*((volatile unsigned char *)0xF0))  /**< B register */
#define PSW     (*((volatile unsigned char *)0xD0))  /**< Program Status Word */
#define SP      (*((volatile unsigned char *)0x81))  /**< Stack Pointer */
#define DPL     (*((volatile unsigned char *)0x82))  /**< DPTR Low */
#define DPH     (*((volatile unsigned char *)0x83))  /**< DPTR High */

/* Port I/O */
#define P0      (*((volatile unsigned char *)0x80))  /**< Port 0 */
#define P1      (*((volatile unsigned char *)0x90))  /**< Port 1 */
#define P2      (*((volatile unsigned char *)0xA0))  /**< Port 2 */
#define P3      (*((volatile unsigned char *)0xB0))  /**< Port 3 */

/* UART */
#define SCON    (*((volatile unsigned char *)0x98))  /**< Serial Control */
#define SBUF    (*((volatile unsigned char *)0x99))  /**< Serial Buffer */

/* Timers */
#define TCON    (*((volatile unsigned char *)0x88))  /**< Timer Control */
#define TMOD    (*((volatile unsigned char *)0x89))  /**< Timer Mode */
#define TL0     (*((volatile unsigned char *)0x8A))  /**< Timer 0 Low */
#define TH0     (*((volatile unsigned char *)0x8C))  /**< Timer 0 High */
#define TL1     (*((volatile unsigned char *)0x8B))  /**< Timer 1 Low */
#define TH1     (*((volatile unsigned char *)0x8D))  /**< Timer 1 High */

/* Interrupts */
#define IE      (*((volatile unsigned char *)0xA8))  /**< Interrupt Enable */
#define IP      (*((volatile unsigned char *)0xB8))  /**< Interrupt Priority */

/* C8051F410-specific SFRs */
#define CLKSEL  (*((volatile unsigned char *)0xA9))  /**< Clock Select */
#define OSCICN  (*((volatile unsigned char *)0xB2))  /**< Internal Oscillator Control */
#define FLSCL   (*((volatile unsigned char *)0xB6))  /**< Flash Scale */
#define FLKEY   (*((volatile unsigned char *)0xB7))  /**< Flash Lock and Key */
#define VDM0CN  (*((volatile unsigned char *)0xFF))  /**< VDD Monitor Control */
#define RSTSRC  (*((volatile unsigned char *)0xEF))  /**< Reset Source */
#define XBR0    (*((volatile unsigned char *)0xE1))  /**< Port I/O Crossbar 0 */
#define XBR1    (*((volatile unsigned char *)0xE2))  /**< Port I/O Crossbar 1 */
#define P0MDIN  (*((volatile unsigned char *)0xF1))  /**< Port 0 Input Mode */
#define P1MDIN  (*((volatile unsigned char *)0xF2))  /**< Port 1 Input Mode */
#define P0MDOUT (*((volatile unsigned char *)0xA4))  /**< Port 0 Output Mode */
#define P1MDOUT (*((volatile unsigned char *)0xA5))  /**< Port 1 Output Mode */
#define P0SKIP  (*((volatile unsigned char *)0xD4))  /**< Port 0 Skip */
#define P1SKIP  (*((volatile unsigned char *)0xD5))  /**< Port 1 Skip */
#define REF0CN  (*((volatile unsigned char *)0xD1))  /**< Voltage Reference Control */
#define AMX0P   (*((volatile unsigned char *)0xBB))  /**< ADC Mux Positive */
#define ADC0CN  (*((volatile unsigned char *)0xE8))  /**< ADC0 Control */
#define ADC0H   (*((volatile unsigned char *)0xBE))  /**< ADC0 Data High */
#define ADC0L   (*((volatile unsigned char *)0xBD))  /**< ADC0 Data Low */
#define SMB0CF  (*((volatile unsigned char *)0xC1))  /**< SMBus Configuration */
#define SMB0CN  (*((volatile unsigned char *)0xC0))  /**< SMBus Control */
#define TMR2CN  (*((volatile unsigned char *)0xC8))  /**< Timer 2 Control */
#define TMR2H   (*((volatile unsigned char *)0xCD))  /**< Timer 2 High */
#define TMR2L   (*((volatile unsigned char *)0xCC))  /**< Timer 2 Low */
#define PCA0CN  (*((volatile unsigned char *)0xD8))  /**< PCA Control */
#define PCA0MD  (*((volatile unsigned char *)0xD9))  /**< PCA Mode */
#define PCA0CPM0 (*((volatile unsigned char *)0xDA)) /**< PCA Module 0 Mode */

/* PSW bit positions */
#define CY      (1u << 7)  /**< Carry Flag */
#define AC      (1u << 6)  /**< Auxiliary Carry */
#define F0      (1u << 5)  /**< User Flag 0 */
#define RS1     (1u << 4)  /**< Register Bank Select bit 1 */
#define RS0     (1u << 3)  /**< Register Bank Select bit 0 */
#define OV      (1u << 2)  /**< Overflow Flag */
#define P_BIT   (1u << 0)  /**< Parity Flag */

/* SCON bit positions */
#define TI_BIT  (1u << 1)  /**< Transmit Interrupt Flag */
#define RI_BIT  (1u << 0)  /**< Receive Interrupt Flag */

#endif /* MCS51_C8051F410_H */
