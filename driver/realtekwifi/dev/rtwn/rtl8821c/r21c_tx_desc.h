/*-
 * SPDX-License-Identifier: BSD-3-Clause
 *
 * Copyright(c) 2018-2019  Realtek Corporation
 *
 * Tx descriptor of the RTL8821C (48 bytes), from the Linux rtw88 driver
 * (tx.h, dual-licensed GPL-2.0 OR BSD-3-Clause).
 */

#ifndef R21C_TX_DESC_H
#define R21C_TX_DESC_H

struct r21c_tx_desc {
	uint16_t	pktlen;
	uint8_t		offset;
	uint8_t		flags0;
#define R21C_FLAGS0_BMCAST	0x01
#define R21C_FLAGS0_LSG		0x04
#define R21C_FLAGS0_DISQSELSEQ	0x80

	uint32_t	txdw1;
#define R21C_TXDW1_MACID_M	0x0000007f
#define R21C_TXDW1_MACID_S	0
#define R21C_TXDW1_QSEL_M	0x00001f00
#define R21C_TXDW1_QSEL_S	8
#define R21C_TXDW1_QSEL_BEACON	0x10
#define R21C_TXDW1_QSEL_HIGH	0x11
#define R21C_TXDW1_QSEL_MGNT	0x12
#define R21C_TXDW1_QSEL_H2C	0x13
#define R21C_TXDW1_RAID_M	0x001f0000
#define R21C_TXDW1_RAID_S	16
#define R21C_TXDW1_CIPHER_M	0x00c00000
#define R21C_TXDW1_CIPHER_S	22
#define R21C_TXDW1_PKTOFF_M	0x1f000000
#define R21C_TXDW1_PKTOFF_S	24
#define R21C_TXDW1_MOREDATA	0x20000000

	uint32_t	txdw2;
	uint32_t	txdw3;
	uint32_t	txdw4;
	uint32_t	txdw5;
	uint32_t	txdw6;

	union txdw7_shared txdw7;
	uint16_t	txdw7_hi;

	uint32_t	txdw8;
	uint32_t	txdw9;
	uint32_t	txdw10;
	uint32_t	txdw11;
} __packed __attribute__((aligned(4)));

_Static_assert(sizeof(struct r21c_tx_desc) == 48, "Tx descriptor size");

#endif	/* R21C_TX_DESC_H */
