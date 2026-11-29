# SystemVerilog Interview Problem: Byte Escape Encoder

Design a synthesizable streaming encoder that replaces two reserved byte values with escape sequences. An ordinary input byte produces one output byte; a reserved input byte produces two output bytes. Both interfaces use valid/ready handshakes, and packet boundaries must be preserved.

## Interface

```systemverilog
module byte_escape_encoder (
    input  logic       clk,
    input  logic       rst_n,

    input  logic       in_valid,
    output logic       in_ready,
    input  logic [7:0] in_data,
    input  logic       in_last,

    output logic       out_valid,
    input  logic       out_ready,
    output logic [7:0] out_data,
    output logic       out_last
);
```

All inputs are synchronous to `clk`. No clock-domain crossing logic is required.

## Encoding Rules

Apply the following transformation independently to each accepted input byte. All byte values below are hexadecimal.

| Accepted input byte | Required output bytes, in order |
|---|---|
| 7E | 7D, 5E |
| 7D | 7D, 5D |
| Any other byte | The original byte |

- The two-byte sequences consist of the escape prefix `8'h7D`, followed by the original input byte XOR `8'h20`.
- Only input bytes 7E and 7D are escaped. Do not escape a prefix or transformed byte again.
- All 256 input byte values are legal. Preserve the order of accepted input bytes and the order of both bytes in each escape sequence.
- Do not insert packet delimiters, checksums, padding bytes, or any bytes other than those specified above.

## Packet Markers and Transfers

- Outside reset, an input byte is accepted at a rising edge when the **pre-edge** values satisfy `in_valid && in_ready`.
- An output byte transfers at a rising edge when the **pre-edge** values satisfy `out_valid && out_ready`.
- Every input packet has at least one byte. `in_last=1` marks its final byte and has meaning only when that byte is accepted.
- The first accepted input after reset or after an accepted final input byte starts the next packet. There is no separate start signal.
- For an ordinary byte, its output byte carries the accepted `in_last` value.
- For an escaped byte, the prefix always carries `out_last=0`. The second byte carries the accepted `in_last` value.
- `out_last` marks a packet boundary, not merely the end of an escape sequence. An escaped non-final input byte produces two output bytes with `out_last=0` on both.
- The upstream holds `in_valid`, `in_data`, and `in_last` stable while `in_valid && !in_ready`. Input gaps and continuous `in_valid=1` are legal.

For example, the input packet `11, 7E, 7D, 22`, with `in_last=1` only on 22, must produce:

```text
Output byte: 11  7D  5E  7D  5D  22
out_last:    0   0   0   0   0   1
```

A one-byte packet containing 7E produces `7D / last=0`, followed by `5E / last=1`.

## Reset, Storage, and Input Readiness

- Use an **active-low synchronous reset**. At a rising edge with `rst_n=0`, discard all pending output, including any remaining second byte of an escape sequence. After the edge, set `out_valid=0`, `out_data=0`, and `out_last=0`. Reset overrides both transfers on that edge.
- Provide storage for only **one accepted input byte's encoded representation**, which may contain one or two output bytes. Do not add a queue for subsequent input bytes. The internal encoding and storage layout are your choice.
- Outside reset, generate `in_ready` combinationally and independently of `in_valid`, `in_data`, and `in_last`.
- If no output bytes are pending, `in_ready` must be 1.
- If exactly one output byte remains pending, `in_ready` must equal `out_ready`. A new input may replace that final pending byte when it transfers.
- If two output bytes remain pending, `in_ready` must be 0, even when `out_ready=1`: transferring the prefix still leaves the second byte pending.
- No particular value of `in_ready` is required while `rst_n=0`.
- Capture everything needed for an accepted input on its acceptance edge. Later changes to input data or markers must not affect its encoded output.

## Output Timing and Simultaneous Operations

- After an edge accepts an input, present its first encoded output byte with `out_valid=1` after that same edge's register updates and combinational settling. Do not add another response cycle.
- There is no combinational input-to-output bypass. If input acceptance occurs at edge A, its first output byte cannot transfer before A+1, even if `out_ready=1` at A.
- When a prefix transfers, present the second byte immediately after that same edge and keep `out_valid=1`. Do not insert a bubble between the two bytes.
- Do not advance from a prefix to its second byte until the prefix actually transfers.
- While `out_valid && !out_ready`, hold `out_valid`, `out_data`, and `out_last` stable. This applies independently to a stalled prefix, second byte, or ordinary output byte.
- When the final pending byte transfers and a new input is accepted on the same edge, the downstream receives the old output byte. After the edge, present the first encoded byte of the new input and keep `out_valid=1`.
- The replacement input may be ordinary or reserved, and may belong to the same packet or the next packet.
- When the final pending byte transfers without a new input acceptance, clear `out_valid` after the edge.
- Whenever `out_valid=0`, drive `out_data=0` and `out_last=0`.
- With continuous `out_ready=1` and continuously offered inputs, produce one output byte per clock after the first acceptance, without bubbles. An escaped input requires two output transfers, so not every cycle can accept another input.

## Timing Example

Assume reset has completed and no bytes are pending. All byte values are hexadecimal. Input columns, `out_ready`, and `in_ready` show values **before the named rising edge**. The last three columns show output values **after that edge's register updates and combinational settling**. Transfers use the pre-edge output.

An input written as `7E / 1` means `in_valid=1`, `in_data=8'h7E`, and `in_last=1`. `--` means `in_valid=0`.

| Edge | Input before edge: data / last | `out_ready` | `in_ready` before edge | Transfers at edge | `out_valid` after edge | `out_data` after edge | `out_last` after edge |
|---|---|---|---|---|---|---|---|
| A | 7E / 1 | 1 | 1 | Accept one-byte packet 7E | 1 | 7D | 0 |
| A+1 | 11 / 0 | 0 | 0 | None; prefix is stalled | 1 | 7D | 0 |
| A+2 | 11 / 0 | 1 | 0 | Transfer prefix 7D; do not accept 11 | 1 | 5E | 1 |
| A+3 | 11 / 0 | 0 | 0 | None; second byte is stalled | 1 | 5E | 1 |
| A+4 | 11 / 0 | 1 | 1 | Transfer 5E; accept 11 of next packet | 1 | 11 | 0 |
| A+5 | 7D / 1 | 1 | 1 | Transfer 11; accept final input 7D | 1 | 7D | 0 |
| A+6 | 22 / 1 | 1 | 0 | Transfer prefix 7D; do not accept 22 | 1 | 5D | 1 |
| A+7 | 22 / 1 | 1 | 1 | Transfer 5D; accept one-byte packet 22 | 1 | 22 | 1 |
| A+8 | -- | 1 | 1 | Transfer 22 | 0 | 00 | 0 |

At A+2 and A+6, the prefix transfer does not free the entire representation, so the offered next input must wait. At A+4 and A+7, the final pending byte transfers and the next input is accepted together.

## Required Corner Cases

- Ordinary byte values including 00, 5D, 5E, and FF: none of these are reserved inputs.
- Reserved bytes 7E and 7D, both as packet-final and non-final inputs.
- Consecutive reserved inputs and consecutive ordinary inputs.
- One-byte packets, input gaps, and back-to-back packets.
- Output stalls at the prefix, at the second byte, and at an ordinary byte.
- Simultaneous final-output transfer and acceptance of an ordinary or reserved replacement input.
- Reset while idle, while a prefix is pending, and after a prefix has transferred but its second byte remains pending.

## Task

Implement the module. Be prepared to explain one-to-two-byte expansion, packet-marker placement, readiness based on remaining output bytes, stall preservation, and same-edge final-byte consumption and new-input replacement.
