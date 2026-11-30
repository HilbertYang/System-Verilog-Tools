# SystemVerilog Interview Problem: Iterative Binary-to-BCD Converter

Design a synthesizable module that converts an unsigned 16-bit binary integer into five decimal digits encoded in packed BCD (binary-coded decimal). Perform the conversion iteratively over exactly sixteen processing cycles.

## Interface

```systemverilog
module bin16_to_bcd5 (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        start,
    input  logic [15:0] bin_in,

    output logic        busy,
    output logic        done,
    output logic [19:0] bcd_out
);
```

All inputs are synchronous to `clk`. The input is an unsigned integer in the range 0 through 65535.

## BCD Representation

Each decimal digit occupies four bits and must have a value from 0 through 9:

| Output bits | Decimal place |
|---|---|
| `bcd_out[19:16]` | Ten-thousands |
| `bcd_out[15:12]` | Thousands |
| `bcd_out[11:8]` | Hundreds |
| `bcd_out[7:4]` | Tens |
| `bcd_out[3:0]` | Ones |

- Include leading zero digits. For example, input 42 must produce `20'h00042`.
- These are digit encodings, not another ordinary binary representation of the input. For example, input `16'd16` must produce `20'h00016`, rather than `20'h00010`.
- For a completed result with digit values `D4` through `D0`, the accepted input must equal `10000*D4 + 1000*D3 + 100*D2 + 10*D1 + D0`. This equation defines the result; it is not a required implementation expression.

## Reset and Request Acceptance

- Use an **active-low synchronous reset**. At a rising edge with `rst_n=0`, set `busy=0`, `done=0`, and `bcd_out=0`, and cancel any conversion in progress.
- Reset overrides request acceptance and processing on that edge. A canceled operation must not produce a later completion pulse.
- Outside reset, accept a request at a rising edge when the **pre-edge** values satisfy `start && !busy`.
- Capture `bin_in` on acceptance and assert `busy` after that same edge. Later changes to `bin_in` must not affect the conversion.
- The acceptance edge initializes the operation and does **not** count as a processing cycle.
- Ignore requests sampled while `busy=1`; do not queue them.

## Conversion and Latency Requirements

- Process one bit of the captured binary input per processing cycle, from bit 15 down to bit 0. Preserve progress between cycles.
- Use a synthesizable iterative shift-and-add conversion architecture. Comparisons, shifts, additions, subtraction, bitwise operations, and ordinary control logic are allowed.
- Do not use division, modulus, multiplication, string formatting, floating-point types, or precomputed answer tables to perform the conversion.
- Do not convert all sixteen input bits through an unrolled combinational chain and then merely wait for a timer. Each processing edge must advance the iterative conversion by one input bit.
- Complete every request in **exactly sixteen processing cycles**, including inputs 0 and 65535. Do not finish early based on the input value.
- If a request is accepted at edge A, the processing edges are A+1 through A+16. Update `bcd_out`, assert `done`, and deassert `busy` after edge A+16.
- The result published at A+16 must include the final processing step for bit 0. Do not publish the intermediate value from before that step or wait for A+17.

## Completion and Idle Behavior

- Hold `bcd_out` unchanged on every non-reset edge that does not complete an operation. Keep the previous completed result visible during acceptance, processing, and idle cycles; internal partial digits must not appear on `bcd_out`.
- Assert `done` for exactly one clock cycle on completion. Clear it on the next rising edge, including when that edge accepts another request.
- Ignore a request on the completion edge because `busy` was still 1 before that edge. The earliest next acceptance after a request at A is A+17.
- Continuous `start=1` is legal. It causes a new request to be accepted at each eligible idle edge, using the input value present before that edge.
- Outputs are registered and must not change in response to input changes between rising edges.
- There is no output ready signal or result backpressure. `done` identifies a newly completed result; the result remains stored until a later completion or reset.

## Timing Example

Assume reset has completed. Request columns show inputs **before the named rising edge**. Output columns show values **after that edge's register updates**. Input values are unsigned decimal; output literals show the required packed BCD representation. `--` means the input value is irrelevant because no request is accepted.

| Edge | `start` before edge | `bin_in` before edge | Action at edge | `busy` after edge | `done` after edge | `bcd_out` after edge |
|---|---|---|---|---|---|---|
| A | 1 | 12345 | Accept first request | 1 | 0 | Previous result |
| A+1 through A+7 | 0 | -- | Processing steps 1 through 7 | 1 | 0 | Previous result |
| A+8 | 1 | 7 | Processing step 8; ignore request | 1 | 0 | Previous result |
| A+9 through A+15 | 0 | -- | Processing steps 9 through 15 | 1 | 0 | Previous result |
| A+16 | 1 | 7 | Final step; complete first request; ignore request | 0 | 1 | `20'h12345` |
| A+17 | 1 | 7 | Accept second request | 1 | 0 | `20'h12345` |
| A+18 through A+32 | 0 | -- | Processing steps 1 through 15 of second request | 1 | 0 | `20'h12345` |
| A+33 | 0 | -- | Complete second request | 0 | 1 | `20'h00007` |
| A+34 | 0 | -- | Idle | 0 | 0 | `20'h00007` |

## Required Results and Corner Cases

Every independent request below must use the same sixteen-processing-cycle latency.

| Accepted `bin_in` in decimal | Expected `bcd_out` |
|---|---|
| 0 | `20'h00000` |
| 1 | `20'h00001` |
| 9 | `20'h00009` |
| 10 | `20'h00010` |
| 16 | `20'h00016` |
| 42 | `20'h00042` |
| 99 | `20'h00099` |
| 100 | `20'h00100` |
| 255 | `20'h00255` |
| 999 | `20'h00999` |
| 1000 | `20'h01000` |
| 9999 | `20'h09999` |
| 10000 | `20'h10000` |
| 32768 | `20'h32768` |
| 65535 | `20'h65535` |

Also consider reset during processing, input changes while busy, a request on the completion edge, a request immediately after completion, and continuously asserted `start`.

## Task

Implement the module. Be prepared to explain the BCD digit format, how decimal digits are maintained while shifting in binary bits, intermediate widths, the sixteen-step boundary, and publication of the final step's result.
