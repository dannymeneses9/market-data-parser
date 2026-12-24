# Market Data Parser

A market data parser in Verilog: it turns the stream of bytes an exchange sends into named values such as side, shares, stock and price.
It reads a subset of Nasdaq's [TotalView-ITCH 5.0](https://nasdaqtrader.com/content/technicalsupport/specifications/dataproducts/NQTVITCHspecification.pdf) format, received from a PC over the UART from my [Verilog projects](https://github.com/dannymeneses9/verilog-projects/tree/main/uart), and runs on a Basys 3 (100 MHz clock), showing the decoded price on the 7-segment display and the message type on the LEDs.

Built and tested one piece at a time:

| Piece | File | Status |
|---|---|---|
| UART receiver (reused) | `rtl/uart_rx.v` | Complete |
| Message framer | `rtl/framer.v` | Complete |
| Field extractor | `rtl/field_extractor.v` | Complete |
| Binary to decimal converter | `rtl/bin_to_bcd.v` | Complete |
| 7-segment display driver | `rtl/seven_seg.v` | Complete |
| Basys 3 top module | `fpga/parser_top.v` | Complete, running on the board |

## How it fits together

```
PC --serial--> uart_rx --bytes--> framer --bytes + position--> field_extractor --price--> bin_to_bcd --digits--> seven_seg
                                                                      \--message type--> LEDs
```

- **`uart_rx`** turns the serial line into bytes. It doesn't know what a message is.
- **Framer** finds where each message starts and ends, and numbers its bytes.
- **Field extractor** uses the message type and byte position to put each byte in the right register.
- **`bin_to_bcd`** turns the binary price into decimal digits.
- **`seven_seg`** shows four of those digits on the display.

## Message format

Every message is sent with a 2-byte length in front of it, high byte first, as in Nasdaq's [BinaryFILE](https://m.nasdaqtrader.com/content/technicalSupport/specifications/dataproducts/binaryfile.pdf) format. The length counts only the message bytes, not itself.

```
00 24   41 00 0D 00 00 ... 00 16 ED 24   00 17   58 00 15 ...
length  message (36 bytes)               length  next message (23 bytes)
```

The parser handles four message types:

| Type | Meaning | Length (bytes) |
|---|---|---|
| `A` | Add: a new order | 36 |
| `E` | Execute: some or all of an order traded | 31 |
| `X` | Cancel: some of an order's shares removed | 23 |
| `D` | Delete: the whole order removed | 19 |

Numbers are big-endian (most significant byte first), text is ASCII padded with spaces, and prices have 4 implied decimal places, so 1502500 means $150.2500.

## Message framer

`framer` is a 3-state FSM that moves only when `rx_valid` pulses:

```
LEN_HI --byte--> LEN_LO --byte, length > 0--> BODY (one byte at a time) --last byte--> LEN_HI
                    \--byte, length = 0--> LEN_HI
```

- **LEN_HI:** saves the high byte of the length.
- **LEN_LO:** saves the low byte and clears the byte counter. A zero length has no message, so it goes straight back to LEN_HI.
- **BODY:** passes each byte out with its position. On the last byte (`count == length - 1`) it raises `msg_last` and goes back to LEN_HI.

The length bytes never appear on the outputs. All outputs are registered, so each message byte comes out one clock after its `rx_valid` pulse.

### Interface

| Port | Direction | Description |
|---|---|---|
| `clk` | input | System clock (100 MHz on the Basys 3) |
| `rst` | input | Synchronous reset, active high |
| `rx_data[7:0]` | input | Byte from `uart_rx` |
| `rx_valid` | input | One-cycle pulse when `rx_data` is a new byte |
| `msg_data[7:0]` | output | Current message byte |
| `msg_pos[15:0]` | output | Position of that byte in the message, starting at 0 |
| `msg_valid` | output | One-cycle pulse for each message byte |
| `msg_last` | output | High together with `msg_valid` on the last byte |

### Tests

The self-checking testbench (`tb/tb_framer.v`) sends bytes with a `send_byte` task and checks the outputs right after each clock edge:
- A 3-byte message: `msg_valid` stays low for the length bytes, then data, position and `msg_last` are checked on every byte
- `msg_valid` and `msg_last` drop back to 0 when no new byte arrives
- A second message starts again at position 0
- A zero length is skipped and the next message is still framed correctly
- A 1-byte message, where the first byte is also the last
- Gaps in the middle of a message, because on the real UART there are thousands of clocks between bytes

The tests were confirmed to catch bugs by breaking the design (ending a byte late, removing the zero-length check, ignoring `rx_valid`, losing its place during a gap) and checking for FAILED output.

## Field extractor

`field_extractor` takes the numbered bytes from the framer and saves each one in the right register. It needs no state machine, because `msg_pos` already says where in the message each byte belongs.

Bytes 0-18 are laid out the same way in all four messages. After that, the type decides:

| Position | Add (`A`) | Execute (`E`) | Cancel (`X`) | Delete (`D`) |
|---|---|---|---|---|
| 0 | type | type | type | type |
| 11-18 | order reference | order reference | order reference | order reference |
| 19 | side | shares (19-22) | shares (19-22) | |
| 20-23 | shares | | | |
| 24-31 | stock | | | |
| 32-35 | price | | | |

- **Shift registers:** numbers arrive most significant byte first, so each new byte goes in at the bottom and moves the earlier ones up by 8 bits.
- **Clearing old values:** side, shares, stock and price are set to 0 at the start of every message. Otherwise a cancel would still show the price of the last add.
- **Bytes that aren't needed** (stock locate, tracking number, timestamp, match number) are ignored.
- **Unknown types** never pulse `fields_valid`.

`fields_valid` pulses two clocks after the `rx_valid` of the last byte: one clock in the framer and one in the extractor.

### Interface

| Port | Direction | Description |
|---|---|---|
| `clk` | input | System clock |
| `rst` | input | Synchronous reset, active high |
| `msg_data[7:0]`, `msg_pos[15:0]`, `msg_valid`, `msg_last` | input | From the framer |
| `msg_type[7:0]` | output | `A`, `E`, `X` or `D` in ASCII |
| `order_ref[63:0]` | output | Order reference number |
| `side[7:0]` | output | `B` (buy) or `S` (sell) in ASCII, 0 if the message has none |
| `shares[31:0]` | output | Shares added, executed or cancelled, 0 for a delete |
| `stock[63:0]` | output | 8 ASCII characters, 0 if the message has none |
| `price[31:0]` | output | Price in dollars x 10,000, 0 if the message has none |
| `fields_valid` | output | One-cycle pulse when a whole message has been read |

### Tests

The self-checking testbench (`tb/tb_field_extractor.v`) connects the framer to the extractor and sends whole messages, length bytes included, with a `send_field` task:
- Two add messages with different values, checking every field
- An execute, a cancel and a delete, checking that the fields they don't have are 0
- An unknown type, checking that `fields_valid` stays low
- `fields_valid` lasts exactly one clock

The tests were confirmed to catch bugs by breaking the design (not clearing old values, saving the match number as the stock, accepting unknown types, skipping the order reference in a cancel or delete) and checking for FAILED output.

## Binary to decimal converter

The price arrives as a binary number, but the display needs separate decimal digits. `bin_to_bcd` converts 32 bits into 10 decimal digits of 4 bits each (BCD) with the double dabble method, which needs no division:

1. Add 3 to every digit that is 5 or more.
2. Shift everything left by one, bringing in the next bit of the number.
3. Repeat for all 32 bits.

Shifting left doubles a digit, and doubling 5 or more gives a two-digit number. Four bits only roll over at 16, not 10, so adding 3 first (which doubles to 6) makes the carry land in the next digit.

A conversion takes 32 clocks after `start`, then `done` pulses for one clock. The result stays until the next `start`.

### Interface

| Port | Direction | Description |
|---|---|---|
| `clk` | input | System clock |
| `rst` | input | Synchronous reset, active high |
| `start` | input | One-cycle pulse that loads `bin` and starts a conversion |
| `bin[31:0]` | input | Number to convert |
| `bcd[39:0]` | output | 10 decimal digits, 4 bits each, valid once `done` pulses |
| `done` | output | One-cycle pulse when `bcd` is ready |

### Tests

The self-checking testbench (`tb/tb_bin_to_bcd.v`) converts five values: two prices from the examples, 13.0000, zero, and the largest 32-bit number (4294967295). For each one it checks that `done` is low one clock early, pulses for exactly one clock, and that the result stays afterwards.

## 7-segment display driver

The four digits on the Basys 3 share the same segment wires, so only one can be lit at a time. `seven_seg` shows each digit for 1 ms and moves to the next, which is fast enough to look like all four are on.

- `sel` counts through the digits and picks both the anode to turn on and the 4 bits to show.
- Segments, anodes and the decimal point are active low, so 0 means on.
- The decimal point is fixed after the third digit, so digits `1502` read as `150.2`.

### Interface

| Port | Direction | Description |
|---|---|---|
| `clk` | input | System clock |
| `rst` | input | Synchronous reset, active high |
| `digits[15:0]` | input | Four BCD digits, leftmost digit in the top 4 bits |
| `seg[6:0]` | output | Segments g to a, active low |
| `dp` | output | Decimal point, active low |
| `an[3:0]` | output | Digit select, active low |

`CLKS_PER_DIGIT` (default 100,000) sets how long each digit stays on.

### Tests

The self-checking testbench (`tb/tb_seven_seg.v`) uses `CLKS_PER_DIGIT = 4` to keep the simulation short. It checks the anode, segments and decimal point through full passes over the display, and covers all ten digits.

Both testbenches were confirmed to catch bugs by breaking the designs (a wrong segment pattern, digits in reverse order, skipping the add-3 step, stopping a shift early) and checking for FAILED output.

## Running it

Requires [Icarus Verilog](https://steveicarus.github.io/iverilog/) and [GTKWave](https://gtkwave.sourceforge.net/).

```bash
make sim                          # framer testbench (default), prints PASS or FAILED
make sim TOP=tb_field_extractor   # field extractor testbench
make sim TOP=tb_bin_to_bcd        # binary to decimal testbench
make sim TOP=tb_seven_seg         # display testbench
make wave                         # open the waveforms in GTKWave
make clean
```

## Running on the Basys 3

[![Market data parser running on the Basys 3](docs/basys3_demo.gif)](https://dannymeneses9.github.io/assets/parser-basys3-demo.mp4)

The PC sends five messages, one per press of Enter, and the board shows each result. The center button then resets it. [Full-quality video](https://dannymeneses9.github.io/assets/parser-basys3-demo.mp4).

`fpga/parser_top.v` connects the whole chain. The center button is a debounced reset, the LEDs hold the ASCII code of the last message type, and the display holds the price of the last add message, since the other types have no price.

The display has four digits, so it shows prices up to 999.9 and cuts off the rest instead of rounding: $150.25 shows as `150.2`.

1. In Vivado, create an RTL project for the Basys 3 (`xc7a35tcpg236-1`) with everything in `rtl/`, plus `fpga/parser_top.v` and `fpga/basys3.xdc`. Set `parser_top` as the top module, generate the bitstream and program the board.
2. On the PC, install pyserial and run the script with the board's COM port:

```bash
python -m pip install pyserial
python scripts/send_messages.py COM4
```

`scripts/send_messages.py` builds ITCH messages from the specification and sends one each time you press Enter. `--dry-run` prints the bytes without a board.

| Message sent | Display | LEDs |
|---|---|---|
| Add: buy 100 AAPL at $150.25 | `150.2` | `01000001` (A) |
| Add: sell 250 MSFT at $410.05 | `410.0` | `01000001` (A) |
| Execute 100 shares | `410.0` | `01000101` (E) |
| Cancel 50 shares | `410.0` | `01011000` (X) |
| Delete | `410.0` | `01000100` (D) |

All five messages gave these results on the board.

## Repo layout

```
rtl/        synthesizable design
tb/         self-checking testbenches
fpga/       Basys 3 top module and pin constraints
scripts/    PC script that sends example messages
docs/       demo GIF
Makefile
```

## What I learned

- **A register still has its old value on the clock edge that updates it.** My framer first checked `length == 0` on the same clock that saved the low byte, so it saw the old length and missed the first message after reset. Checking `{length[15:8], rx_data}` uses the byte that is arriving.
- **Off-by-one errors, again.** I compared the byte counter to `length`, but it starts at 0, so the last byte is at `length - 1`. It's the same mistake I made in my UART's `baud_gen`.
- **Tests should look like the real hardware.** My first testbench only left gaps between messages. On the board there is a gap after every byte, so I added a test with gaps inside a message.
- **`=` and `<=` don't mix in a clocked block.** I wrote `fields_valid = 1` below a default of `fields_valid <= 0`, and the pulse never appeared. The `<=` takes effect at the end of the clock step, so the 0 landed last and won.
- **`stock[55]` is one bit, `stock[55:0]` is 56.** My shift registers for stock and price kept only a single old bit, so a price of 1502500 came out as 36, the value of its last byte.
- **Reusing test values can hide bugs.** My execute, cancel and delete tests all used the same order number, so an extractor that never updated it would still have passed. Now each one is different.
- **A register that is too narrow fails quietly.** I declared the current digit in the display driver as 1 bit instead of 4. It still compiled, but it could only ever be 0 or 1.
- **State belongs in the clocked block.** I first tried to move to the next digit inside the combinational block that decodes it. Combinational logic has no memory, so the digit counter has to be a register that changes on the clock.
